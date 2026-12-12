# Viyan PDF extraction and OCR workers

This directory contains two separate stages:

- `worker.py` extracts selectable text from PDFs and queues OCR when the PDF appears scanned.
- `ocr_worker.py` processes `ocr_pdf` jobs using Tesseract, with English and Tamil enabled by default. It stores extracted text privately and queues document classification.

## Runtime requirements

- Python 3.11+
- Tesseract OCR binary and language packs for every configured language (default: `eng`, `tam`)
- `VIYAN_SUPABASE_URL`
- `VIYAN_SUPABASE_SERVICE_ROLE_KEY` — server-side secret only

Install Python dependencies with `python -m pip install -r requirements.txt`.

Run selectable-text extraction with `python worker.py`; run OCR with `python ocr_worker.py`.

## OCR limits and safety

- Defaults to 120 pages, 180 DPI, 18 million rendered pixels per page, 1.2 million output characters and batches of 2 PDFs.
- Configurable via `VIYAN_OCR_MAX_PAGES`, `VIYAN_OCR_MAX_TEXT_CHARS`, `VIYAN_OCR_MAX_PIXELS_PER_PAGE`, `VIYAN_OCR_BATCH_SIZE`, `VIYAN_OCR_DPI` and `VIYAN_OCR_LANGUAGES`.
- Failed OCR jobs retry with exponential delay; jobs reaching five attempts move to `dead_letter`.
- OCR output is machine-generated evidence, not verified facts. It never creates or publishes opportunities. Every resulting candidate still requires review against the original official source.
- This change does not schedule, deploy or run the worker against the live Supabase project.
