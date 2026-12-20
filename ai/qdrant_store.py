"""Connection and collection setup shared by the launcher and the AI service."""

import os
from urllib.parse import urlsplit

from dotenv import load_dotenv

COLLECTION = "pdfmind_minilm_v1"
DIMENSIONS = 384


def settings():
    url = os.getenv("QDRANT_URL", "").strip().rstrip("/")
    key = os.getenv("QDRANT_API_KEY", "").strip()
    if not url:
        raise ValueError("Set QDRANT_URL and QDRANT_API_KEY in ai/.env.")
    if url in ("http://127.0.0.1:6333", "http://localhost:6333"):
        if key:
            raise ValueError("Remove QDRANT_API_KEY before using local Qdrant.")
        return url, None
    parts = urlsplit(url)
    if (
        parts.scheme != "https"
        or not (parts.hostname or "").endswith(".cloud.qdrant.io")
        or parts.username is not None
        or parts.path
        or parts.query
        or parts.fragment
        or parts.port not in (None, 443, 6333)
    ):
        raise ValueError("QDRANT_URL must be the HTTPS cluster endpoint from Qdrant Cloud.")
    if not key:
        raise ValueError("Set QDRANT_API_KEY to a Qdrant Database API key in ai/.env.")
    return url, key


def connect():
    from qdrant_client import QdrantClient

    url, key = settings()
    db = QdrantClient(url=url, api_key=key, timeout=30)
    try:
        prepare_collection(db)
    except Exception as exc:
        db.close()
        status = getattr(exc, "status_code", type(exc).__name__)
        raise RuntimeError(
            f"Cannot initialize Qdrant ({status}). Check the endpoint, database key, "
            "collection permissions and 384-dimensional cosine schema."
        ) from None
    print(f"Connected to {'Qdrant Cloud' if key else 'local Qdrant'} / {COLLECTION}", flush=True)
    return db


def prepare_collection(db, *, in_memory=False):
    from qdrant_client import models

    if not db.collection_exists(COLLECTION):
        db.create_collection(
            COLLECTION,
            vectors_config=models.VectorParams(size=DIMENSIONS, distance=models.Distance.COSINE),
        )
    info = db.get_collection(COLLECTION)
    vectors = info.config.params.vectors
    if (
        not isinstance(vectors, models.VectorParams)
        or vectors.size != DIMENSIONS
        or vectors.distance != models.Distance.COSINE
    ):
        raise ValueError("Incompatible vector schema. Existing collection left intact.")
    # Cloud strict mode requires an index on fields used in filters.
    field = info.payload_schema.get("documentId")
    if field and field.data_type != models.PayloadSchemaType.KEYWORD:
        raise ValueError("The documentId index must use keyword values.")
    if not field and not in_memory:
        db.create_payload_index(
            COLLECTION, field_name="documentId", field_schema=models.PayloadSchemaType.KEYWORD, wait=True
        )


if __name__ == "__main__":
    load_dotenv()
    try:
        _, key = settings()
        print("cloud" if key else "local")
    except ValueError as exc:
        raise SystemExit(str(exc)) from None
