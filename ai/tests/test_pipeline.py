import os

import pymupdf
import pytest
from dotenv import load_dotenv
from qdrant_client import QdrantClient
from sample import sample

from extract import InvalidPDF, extract
from rag import MISSING, ask, grounded, verified_quote
from vectors import Index

load_dotenv()


def test_page_numbers_and_overlap():
    with pymupdf.open() as pdf:
        pdf.new_page()
        page = pdf.new_page(width=640, height=1400)
        page.insert_text(
            (12, 25), "\n".join(f"Line {i} contains the field observations." for i in range(60))
        )
        pages, chunks = extract(pdf.tobytes())
    assert pages == 2 and len(chunks) > 1
    assert all(c["page"] == 2 and len(c["text"]) <= 750 for c in chunks)
    assert chunks[1]["offset"] < len(chunks[0]["text"])


def test_invalid_and_image_only():
    with pymupdf.open() as pdf:
        pdf.new_page()
        with pytest.raises(InvalidPDF, match="OCR"):
            extract(pdf.tobytes())
    with pytest.raises(InvalidPDF):
        extract(b"%PDF-broken")


@pytest.fixture(scope="module")
def index():
    store = Index(QdrantClient(":memory:"))
    _, chunks = extract(sample())
    list(store.add("cedar", "Cedar.pdf", chunks))
    list(
        store.add(
            "other", "Other.pdf", [dict(page=1, chunk=0, text="The Cedar expedition departs tomorrow.")]
        )
    )
    yield store
    store.db.close()


def test_real_semantic_search_and_filter(index):
    hits = index.search(["cedar"], "When does the Cedar expedition leave?")
    assert hits[0]["page"] == 2
    assert all(h["documentId"] == "cedar" for h in hits)
    index.remove("other")
    assert not index.search(["other"], "Cedar expedition")


def test_quote_restoration():
    text = "Ships sail. Birds sing. Waves break."
    assert verified_quote("Ships sail. Waves break.", text) == text
    assert not verified_quote("Waves break. Ships sail.", text)
    assert not verified_quote("Ships sail. Invented claim.", text)


def test_grounding():
    hits = [dict(documentId="x", filename="truth.pdf", page=3, text="There are six birds.")]
    for sources in ([], [{"id": 2, "quote": "six"}], [{"id": 1, "quote": "nine"}]):
        assert grounded(dict(answer="nine", sources=sources), hits) == dict(answer=MISSING, citations=[])
    result = grounded(dict(answer="six", sources=[dict(id=1, quote="six birds", page=9)]), hits)
    assert result["citations"][0]["page"] == 3


@pytest.mark.skipif(os.getenv("LIVE_LLM") != "1", reason="requires configured LLM")
def test_answer_and_abstention(index):
    response = ask(index, ["cedar"], "When does the Cedar expedition depart?", [])
    assert "2031" in response["answer"] and response["citations"][0]["page"] == 2
    history = [dict(question="When does the Cedar expedition depart?", answer=response["answer"])]
    followup = ask(index, ["cedar"], "What is the ship called?", history)
    assert "Silver Finch" in followup["answer"] and followup["citations"][0]["page"] == 2
    assert ask(index, ["cedar"], "Summarize the main points", [])["citations"]
    assert ask(index, ["cedar"], "What is the price of a cinema ticket?", [])["answer"] == MISSING


def test_vector_audit_and_replacement(index):
    report = index.inspect("cedar")
    assert report["valid"] and report["count"] == 3
    assert report["pages"] == [1, 2, 3]
    assert report["filename"] == "Cedar.pdf"
    _, chunks = extract(sample())
    # Force a second page of results, then re-index the same ID with fewer chunks.
    large = [dict(chunks[i % 3], chunk=i) for i in range(66)]
    assert list(index.add("large", "Long.pdf", large)) == [32, 64, 66]
    assert index.inspect("large")["valid"]
    list(index.add("large", "Short.pdf", chunks))
    assert index.inspect("large")["count"] == 3
    index.remove("large")
    assert index.inspect("large")["count"] == 0
    assert index.inspect("cedar")["count"] == 3
