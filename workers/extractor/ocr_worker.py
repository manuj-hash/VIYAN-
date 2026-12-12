import hashlib
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone
from io import BytesIO

import fitz
import pytesseract
from PIL import Image

SUPABASE_URL = os.environ["VIYAN_SUPABASE_URL"].rstrip("/")
SERVICE_KEY = os.environ["VIYAN_SUPABASE_SERVICE_ROLE_KEY"]
MAX_PAGES = int(os.getenv("VIYAN_OCR_MAX_PAGES", "120"))
MAX_TEXT_CHARS = int(os.getenv("VIYAN_OCR_MAX_TEXT_CHARS", "1200000"))
MAX_PIXELS = int(os.getenv("VIYAN_OCR_MAX_PIXELS_PER_PAGE", "18000000"))
BATCH_SIZE = int(os.getenv("VIYAN_OCR_BATCH_SIZE", "2"))
DPI = int(os.getenv("VIYAN_OCR_DPI", "180"))
LANGUAGES = os.getenv("VIYAN_OCR_LANGUAGES", "eng+tam")
MAX_ATTEMPTS = 5
HEADERS = {
    "apikey": SERVICE_KEY,
    "Authorization": f"Bearer {SERVICE_KEY}",
    "Content-Type": "application/json",
}


def request(path, method="GET", payload=None, extra_headers=None, binary=None):
    headers = {**HEADERS, **(extra_headers or {})}
    body = binary if binary is not None else (json.dumps(payload).encode() if payload is not None else None)
    req = urllib.request.Request(f"{SUPABASE_URL}{path}", data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as response:
            data = response.read()
            if not data:
                return None
            content_type = response.headers.get("content-type", "")
            return data if "application/json" not in content_type else json.loads(data)
    except urllib.error.HTTPError as exc:
        detail = exc.read(1000).decode("utf-8", "replace")
        raise RuntimeError(f"Supabase HTTP {exc.code}: {detail}") from exc


def rest(table, query=""):
    return request(f"/rest/v1/{table}{query}")


def patch(table, query, payload, returning=True):
    prefer = "return=representation" if returning else "return=minimal"
    return request(f"/rest/v1/{table}{query}", "PATCH", payload, {"Prefer": prefer})


def upload(path, data, mime):
    encoded = "/".join(urllib.parse.quote(part, safe="") for part in path.split("/"))
    request(f"/storage/v1/object/source-originals/{encoded}", "POST", extra_headers={
        "Content-Type": mime,
        "x-upsert": "true",
        "Prefer": "return=minimal",
    }, binary=data)


def ocr_page(page, dpi, languages):
    scale = dpi / 72
    width = page.rect.width * scale
    height = page.rect.height * scale
    if width <= 0 or height <= 0 or width * height > MAX_PIXELS:
        raise RuntimeError("Page dimensions exceed the configured pixel limit.")
    pixmap = page.get_pixmap(matrix=fitz.Matrix(scale, scale), alpha=False)
    image = Image.frombytes("RGB", (pixmap.width, pixmap.height), pixmap.samples)
    return pytesseract.image_to_string(image, lang=languages, config="--psm 3")


def record_failure(job, message):
    job_id = job["id"]
    attempts = int(job.get("attempts") or 1)
    request("/rest/v1/collection_failures", "POST", {
        "job_id": job_id,
        "failure_type": "pdf_ocr",
        "message": message[:1000],
    }, {"Prefer": "return=minimal"})
    terminal = attempts >= MAX_ATTEMPTS
    delay_minutes = min(360, 5 * (2 ** max(0, attempts - 1)))
    patch("collection_jobs", f"?id=eq.{job_id}", {
        "status": "dead_letter" if terminal else "queued",
        "available_at": (datetime.now(timezone.utc) + timedelta(minutes=delay_minutes)).isoformat(),
        "last_error": message[:1000],
        "locked_at": None,
        "completed_at": datetime.now(timezone.utc).isoformat() if terminal else None,
    }, returning=False)


def process(job):
    job_id = job["id"]
    payload = job.get("payload") or {}
    document_id = job.get("source_document_id") or payload.get("document_id")
    raw_path = payload.get("raw_storage_path")
    if not document_id or not raw_path:
        raise RuntimeError("OCR job is missing source_document_id or raw_storage_path.")

    encoded = "/".join(urllib.parse.quote(part, safe="") for part in raw_path.split("/"))
    pdf_bytes = request(f"/storage/v1/object/source-originals/{encoded}")
    if not isinstance(pdf_bytes, bytes) or not pdf_bytes.startswith(b"%PDF"):
        raise RuntimeError("Original source object is not a valid PDF.")
    pdf = fitz.open(stream=pdf_bytes, filetype="pdf")
    try:
        if pdf.page_count == 0 or pdf.page_count > MAX_PAGES:
            raise RuntimeError(f"PDF page count {pdf.page_count} is outside the configured range.")
        page_texts = []
        total = 0
        for page_number, page in enumerate(pdf, start=1):
            page_text = ocr_page(page, DPI, LANGUAGES).strip()
            if page_text:
                page_texts.append(f"[Page {page_number}]\n{page_text}")
                total += len(page_text)
            if total > MAX_TEXT_CHARS:
                raise RuntimeError("OCR text exceeds the configured character limit.")
        page_count = pdf.page_count
    finally:
        pdf.close()

    extracted = "\n\n".join(page_texts).strip()
    if not extracted:
        raise RuntimeError("OCR produced no readable text; document remains unclassified for manual inspection.")
    digest = hashlib.sha256(extracted.encode("utf-8")).hexdigest()
    text_path = f"{raw_path.rsplit('/', 1)[0]}/{digest}.ocr.txt"
    upload(text_path, extracted.encode("utf-8"), "text/plain; charset=utf-8")

    current = rest("source_documents", f"?id=eq.{document_id}&select=metadata")
    metadata = (current[0].get("metadata") or {}) if current else {}
    metadata.update({
        "ocr_page_count": page_count,
        "ocr_characters": len(extracted),
        "ocr_text_hash": digest,
        "ocr_engine": "Tesseract",
        "ocr_languages": LANGUAGES,
        "ocr_dpi": DPI,
        "ocr_completed_at": datetime.now(timezone.utc).isoformat(),
        "text_excerpt": extracted[:80000],
        "text_truncated": len(extracted) > 80000,
        "human_review_required": True,
    })
    patch("source_documents", f"?id=eq.{document_id}", {
        "extraction_status": "text_extracted",
        "extracted_text_location": text_path,
        "metadata": metadata,
    }, returning=False)

    request("/rest/v1/collection_jobs", "POST", {
        "source_document_id": document_id,
        "job_type": "classify_document",
        "status": "queued",
        "payload": {"document_id": document_id, "ocr_text_location": text_path},
    }, {"Prefer": "return=minimal"})
    patch("collection_jobs", f"?id=eq.{job_id}", {
        "status": "completed",
        "completed_at": datetime.now(timezone.utc).isoformat(),
        "last_error": None,
        "locked_at": None,
    }, returning=False)
    return {"job_id": job_id, "document_id": document_id, "pages": page_count,
            "characters": len(extracted), "status": "text_extracted"}


def main():
    if not all([SUPABASE_URL, SERVICE_KEY]):
        raise RuntimeError("Set VIYAN_SUPABASE_URL and VIYAN_SUPABASE_SERVICE_ROLE_KEY.")
    if DPI < 100 or DPI > 300:
        raise RuntimeError("VIYAN_OCR_DPI must be between 100 and 300.")
    pytesseract.get_languages(config="")
    available = set(pytesseract.get_languages(config=""))
    required = set(LANGUAGES.split("+"))
    if not required.issubset(available):
        raise RuntimeError(f"Missing Tesseract language data: {sorted(required - available)}")

    now = urllib.parse.quote(datetime.now(timezone.utc).isoformat(), safe=":")
    jobs = rest("collection_jobs", f"?select=id,source_document_id,job_type,attempts,payload&status=eq.queued&job_type=eq.ocr_pdf&available_at=lte.{now}&order=created_at.asc&limit={BATCH_SIZE}")
    results = []
    for job in jobs or []:
        job_id = job["id"]
        claimed = patch("collection_jobs", f"?id=eq.{job_id}&status=eq.queued", {
            "status": "processing",
            "locked_at": datetime.now(timezone.utc).isoformat(),
            "attempts": int(job.get("attempts") or 0) + 1,
        })
        if not claimed:
            continue
        job["attempts"] = int(job.get("attempts") or 0) + 1
        try:
            results.append(process(job))
        except Exception as exc:
            message = str(exc)
            try:
                record_failure(job, message)
            except Exception as record_exc:
                message += f"; failure logging also failed: {record_exc}"
            results.append({"job_id": job_id, "status": "failed", "error": message})
    print(json.dumps({"claimed": len(results), "results": results}, indent=2))
    return 1 if any(item.get("status") == "failed" for item in results) else 0


if __name__ == "__main__":
    sys.exit(main())
