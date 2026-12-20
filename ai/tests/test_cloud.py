"""Opt-in check against the configured cluster. Never targets an existing document."""

import os
from uuid import uuid4

import pytest
from dotenv import load_dotenv
from qdrant_client import QdrantClient, models
from sample import sample

from extract import extract
from qdrant_store import COLLECTION, settings
from vectors import Index, scope

load_dotenv()


@pytest.mark.skipif(os.getenv("LIVE_QDRANT") != "1", reason="requires Qdrant Cloud")
def test_cloud_vectors_and_filtered_search():
    url, key = settings()
    if not key:
        pytest.fail("Set the Qdrant Cloud URL and database key before running LIVE_QDRANT.")
    store = Index()
    reader = QdrantClient(url=url, api_key=key, timeout=30)
    doc, other = (uuid4().hex[:24] for _ in range(2))
    try:
        info = reader.get_collection(COLLECTION)
        assert info.payload_schema["documentId"].data_type == models.PayloadSchemaType.KEYWORD
        _, chunks = extract(sample())
        list(store.add(doc, "Field notes.pdf", chunks))
        # A passage with a conflicting fact must not appear in this PDF's search.
        collision = dict(page=1, offset=0, chunk=0, text="The Cedar vessel is called Red Kite.")
        list(store.add(other, "Alternate.pdf", [collision]))
        records, cursor = reader.scroll(
            COLLECTION, scroll_filter=scope([doc]), with_vectors=True, with_payload=True
        )
        assert cursor is None and len(records) == len(chunks)
        expected = store.encode([c["text"] for c in chunks])
        for point in records:
            i = point.payload["chunk"]
            assert point.payload == dict(chunks[i], filename="Field notes.pdf", documentId=doc)
            assert len(point.vector) == 384
            similarity = sum(a * b for a, b in zip(point.vector, expected[i], strict=True))
            assert similarity > 0.9999
        hits = store.search([doc], "When does the research team set sail?", "The Cedar expedition")
        assert hits[0]["page"] == 2 and "Silver Finch" in hits[0]["text"]
        assert all(hit["documentId"] == doc for hit in hits)
        assert store.search([other], "What is the Cedar vessel called?")[0]["text"] == collision["text"]
    finally:
        try:
            for doc_id in (doc, other):
                store.remove(doc_id)
            assert reader.count(COLLECTION, count_filter=scope([doc, other]), exact=True).count == 0
        finally:
            reader.close()
            store.db.close()
