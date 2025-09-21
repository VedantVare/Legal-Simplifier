from flask import Flask, request, jsonify, send_from_directory
import os
import pytesseract
from PyPDF2 import PdfReader
from pdf2image import convert_from_path
import tempfile

# Serve frontend from ../frontend
app = Flask(__name__, static_folder='../frontend', static_url_path='/')

@app.route("/ocr", methods=["POST"])
def ocr_pdf():
    if "file" not in request.files:
        return jsonify({"error": "No file uploaded"}), 400

    file = request.files["file"]

    # Save temp PDF
    with tempfile.NamedTemporaryFile(delete=False, suffix=".pdf") as tmp:
        file.save(tmp.name)
        pdf_path = tmp.name

    text_output = []

    try:
        # Try PyPDF2 first (text-selectable PDFs)
        reader = PdfReader(pdf_path)
        for page in reader.pages:
            text = page.extract_text()
            if text:
                text_output.append(text)

        # Fallback to OCR if no text extracted
        if not "".join(text_output).strip():
            images = convert_from_path(pdf_path)
            for img in images:
                text_output.append(pytesseract.image_to_string(img))
    finally:
        os.remove(pdf_path)

    return jsonify({"extracted_text": "\n".join(text_output)})

# Serve frontend
@app.route("/")
def index():
    return send_from_directory(app.static_folder, 'index.html')

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", 8080)))