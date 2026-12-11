# Viyan PDF extraction worker

This worker processes queued `extract_pdf_text` jobs. It downloads the original PDF from the private `source-originals` bucket, extracts selectable text with PyMuPDF, stores extracted text privately, updates source-document metadata, and queues `ocr_pdf` when the file appears to be scanned/image-only.

It does **not** run OCR, identify or publish schemes, verify claims, or create public opportunities. Those are separate stages.

## Environment

- `VIYAN_SUPABASE_URL`
- `VIYAN_SUPABASE_SERVICE_ROLE_KEY` — server-side secret only
- Optional: `VIYAN_PDF_MAX_PAGES` (default 500)
- Optional: `VIYAN_PDF_MAX_TEXT_CHARS` (default 2,000,000)
- Optional: `VIYAN_EXTRACT_BATCH_SIZE` (default 5)

Install dependencies with `python -m pip install -r requirements.txt`, then run `python worker.py`. Run it on a trusted server/worker host, never in the browser.

Jobs are claimed using a conditional queued-to-processing update so concurrent workers do not normally process the same job. Failed jobs are logged to `collection_failures`; retry/dead-letter policy is a separate worker concern.
