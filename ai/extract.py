"""Keep chunks on one page so a citation always has one destination."""
from threading import Lock

import pymupdf
from langchain_text_splitters import RecursiveCharacterTextSplitter

pdf_lock = Lock()  # PyMuPDF does not support concurrent use.
splitter = RecursiveCharacterTextSplitter(
    chunk_size=750, chunk_overlap=120, separators=["\n\n", "\n", ". ", " ", ""],
    add_start_index=True,
)


class InvalidPDF(ValueError):
    pass


def extract(data: bytes):
    with pdf_lock:
        try:
            with pymupdf.open(stream=data, filetype="pdf") as pdf:
                if not pdf.is_pdf or pdf.needs_pass:
                    raise InvalidPDF("Choose an unlocked PDF.")
                if len(pdf) > 500:
                    raise InvalidPDF("Please split the PDF into files of up to 500 pages.")
                chunks = []
                for page in pdf:
                    text = page.get_text("text", sort=True).replace("\x00", "").strip()
                    for part in splitter.create_documents([text]):
                        chunks.append(dict(page=page.number + 1, chunk=len(chunks),
                                           offset=part.metadata["start_index"], text=part.page_content))
                        if len(chunks) > 5000:
                            raise InvalidPDF("Too much text. Please split the document.")
                if not chunks:
                    raise InvalidPDF("No readable text. Run OCR on scanned pages before uploading.")
                return len(pdf), chunks
        except (pymupdf.FileDataError, RuntimeError) as exc:
            raise InvalidPDF("Cannot read this PDF. Check for damage or encryption.") from exc
