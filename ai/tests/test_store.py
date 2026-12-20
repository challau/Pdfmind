import pytest
from qdrant_client import QdrantClient, models

from qdrant_store import COLLECTION, prepare_collection, settings


def test_cloud_settings(monkeypatch):
    url = "https://example.region.gcp.cloud.qdrant.io:6333"
    monkeypatch.setenv("QDRANT_URL", url + "/")
    monkeypatch.setenv("QDRANT_API_KEY", "test-only")
    assert settings() == (url, "test-only")
    monkeypatch.delenv("QDRANT_API_KEY")
    with pytest.raises(ValueError, match="QDRANT_API_KEY"):
        settings()


@pytest.mark.parametrize(
    "url",
    [
        "",
        "http://example.cloud.qdrant.io",
        "https://cloud.qdrant.io",
        "https://example.cloud.qdrant.io.example.org",
        "http://127.0.0.1:6333",
    ],
)
def test_dont_send_cloud_key_to_wrong_endpoint(url, monkeypatch):
    monkeypatch.setenv("QDRANT_URL", url)
    monkeypatch.setenv("QDRANT_API_KEY", "test-only")
    with pytest.raises(ValueError):
        settings()


def test_local_is_explicit(monkeypatch):
    monkeypatch.setenv("QDRANT_URL", "http://127.0.0.1:6333")
    monkeypatch.delenv("QDRANT_API_KEY", raising=False)
    assert settings() == ("http://127.0.0.1:6333", None)


def test_incompatible_collection_left_untouched():
    db = QdrantClient(":memory:")
    try:
        db.create_collection(
            COLLECTION, vectors_config=models.VectorParams(size=128, distance=models.Distance.DOT)
        )
        with pytest.raises(ValueError, match="Incompatible"):
            prepare_collection(db)
        assert db.get_collection(COLLECTION).config.params.vectors.size == 128
    finally:
        db.close()
