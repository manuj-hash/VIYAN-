import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone

import fitz

SUPABASE_URL = os.environ["VIYAN_SUPABASE_URL"].rstrip("/")
SERVICE_KEY = os.environ["VIYAN_SUPABASE_SERVICE_ROLE_KEY"]
MAX_PAGES = int(os.getenv("VIYAN_PDF_MAX_PAGES", "500"))
MAX_TEXT_CHARS = int(os.getenv("VIYAN_PDF_MAX_TEXT_CHARS", "2000000"))
BATCH_SIZE = int(os.getenv("VIYAN_EXTRACT_BATCH_SIZE", "5"))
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
        with urllib.request.urlopen(req, timeout=45) as response:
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

def record_failure(job_id, document_id, message):
    request("/rest/v1/collection_failures", "POST", {
        "job_id": job_id,
        "failure_type": "pdf_extraction",
        "message": message[:1000],
    }, {"Prefer": "return=minimal"})
    patch("collection_jobs", f"?id=eq.{job_id}", {
        "status": "failed",
        "last_error": message[:1000],
        "completed_at": datetime.now(timezone.utc).isoformat(),
    }, returning=False)

def process(job):
    job_id = job["id"]
    payload = job.get("payload") or {}
    document_id = job.get("source_document_id") or payload.get("document_id")
    raw_path = payload.get("raw_storage_path")
    if not document_id or not raw_path:
        raise RuntimeError("PDF job is missing source_document_id or raw_storage_path.")
    encoded = "/".join(urllib.parse.quote(part, safe="") for part in raw_path.split("/"))
    pdf_bytes = request(f"/storage/v1/object/source-originals/{encoded}")
    if not isinstance(pdf_bytes, bytes):
        raise RuntimeError("Original PDF download did not return binary data.")
    doc = fitz.open(stream=pdf_bytes, filetype="pdf")
    if doc.page_count == 0 or doc.page_count > MAX_PAGES:
        raise RuntimeError(f"PDF page count {doc.page_count} is outside the configured range.")
    pages = []
    for page in doc:
        pages.append(page.get_text("text"))
        if sum(map(len, pages)) > MAX_TEXT_CHARS:
            raise RuntimeError("Extracted PDF text exceeds configured character limit.")
    text = "\n\n".join(pages).strip()
    page_count = doc.page_count
    doc.close()
    if not text:
        text_status = "needs_ocr"
    else:
        text_status = "needs_ocr" if len(text) / max(page_count, 1) < 35 else "extracted"
    digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
    text_path = f"{raw_path.rsplit('/', 1)[0]}/{digest}.txt"
    if text:
        upload(text_path, text.encode("utf-8"), "text/plain; charset=utf-8")
    current = rest("source_documents", f"?id=eq.{document_id}&select=metadata")
    metadata = (current[0].get("metadata") or {}) if current else {}
    metadata.update({
        "pdf_page_count": page_count,
        "extracted_characters": len(text),
        "extracted_text_hash": digest,
        "ocr_recommended": text_status == "needs_ocr",
        "extractor": "PyMuPDF",
        "text_excerpt": text[:80000],
        "text_truncated": len(text) > 80000,
    })
    patch("source_documents", f"?id=eq.{document_id}", {
        "extraction_status": text_status,
        "extracted_text_location": text_path if text else None,
        "metadata": metadata,
    }, returning=False)
    patch("collection_jobs", f"?id=eq.{job_id}", {
        "status": "completed",
        "completed_at": datetime.now(timezone.utc).isoformat(),
        "last_error": None,
    }, returning=False)
    if text_status == "needs_ocr":
        request("/rest/v1/collection_jobs", "POST", {
            "source_document_id": document_id,
            "job_type": "ocr_pdf",
            "status": "queued",
            "payload": {"document_id": document_id, "raw_storage_path": raw_path},
        }, {"Prefer": "return=minimal"})
    else:
        request("/rest/v1/collection_jobs", "POST", {
            "source_document_id": document_id,
            "job_type": "classify_document",
            "status": "queued",
            "payload": {"document_id": document_id, "pdf_text_location": text_path},
        }, {"Prefer": "return=minimal"})
    return {"job_id": job_id, "document_id": document_id, "pages": page_count,
            "characters": len(text), "status": text_status}

def main():
    now = urllib.parse.quote(datetime.now(timezone.utc).isoformat(), safe=":")
    jobs = rest("collection_jobs", f"?select=id,source_document_id,job_type,attempts,payload&status=eq.queued&job_type=eq.extract_pdf_text&available_at=lte.{now}&order=created_at.asc&limit={BATCH_SIZE}")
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
        try:
            results.append(process(job))
        except Exception as exc:
            message = str(exc)
            try:
                record_failure(job_id, job.get("source_document_id"), message)
            except Exception as record_exc:
                message += f"; failure logging also failed: {record_exc}"
            results.append({"job_id": job_id, "status": "failed", "error": message})
    print(json.dumps({"claimed": len(results), "results": results}, indent=2))
    return 1 if any(item.get("status") == "failed" for item in results) else 0

if __name__ == "__main__":
    sys.exit(main())
