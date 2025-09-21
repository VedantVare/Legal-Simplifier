# syntax=docker/dockerfile:1
FROM python:3.10-slim

# Install system dependencies (Poppler for pdf2image, Tesseract for OCR)
RUN apt-get update && apt-get install -y --no-install-recommends \
    tesseract-ocr \
    libtesseract-dev \
    poppler-utils \
 && rm -rf /var/lib/apt/lists/*

# Set working dir
WORKDIR /app

# Install Python deps first (better cache)
COPY backend/requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir -r /app/requirements.txt

# Copy source (both backend and frontend must be under build context)
COPY backend/ /app/
COPY frontend/ /app/frontend/

# Default port environment hint (optional)
# ENV PORT=8080

# Start app
CMD ["python", "app.py"]
