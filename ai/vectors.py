import math
import os
import re
import uuid
from threading import Lock

from qdrant_client import models
from sentence_transformers import SentenceTransformer

from qdrant_store import COLLECTION, DIMENSIONS, connect, prepare_collection, settings

BATCH = 32


def scope(ids):
    return models.Filter(must=[models.FieldCondition(key="documentId", match=models.MatchAny(any=ids))])


class Index:
    def __init__(self, client=None):
        if client is None:
            self.db = connect()
            self.cloud = bool(settings()[1])
        else:
            self.db = client
            self.cloud = False
            prepare_collection(client, in_memory=True)
        self.model = SentenceTransformer(
            os.getenv("MINILM_PATH", "sentence-transformers/all-MiniLM-L6-v2"), device="cpu"
        )
        self.write_lock = Lock()

    def encode(self, texts):
        return self.model.encode(texts, normalize_embeddings=True, show_progress_bar=False).tolist()

    def remove(self, doc_id):
        with self.write_lock:
            self._clear(doc_id)

    def _clear(self, doc_id):
        self.db.delete(
            COLLECTION, points_selector=models.FilterSelector(filter=scope([doc_id])), wait=True
        )

    def add(self, doc_id, name, chunks):
        # The caller consumes this iterator to report real batch progress.
        with self.write_lock:
            self._clear(doc_id)
            for start in range(0, len(chunks), BATCH):
                batch = chunks[start : start + BATCH]
                vectors = self.encode([c["text"] for c in batch])
                points = [
                    models.PointStruct(
                        id=str(uuid.uuid5(uuid.NAMESPACE_URL, f"{doc_id}/{chunk['chunk']}")),
                        vector=vector,
                        payload=dict(chunk, documentId=doc_id, filename=name),
                    )
                    for chunk, vector in zip(batch, vectors, strict=True)
                ]
                self.db.upsert(COLLECTION, points=points, wait=True)
                yield start + len(batch)
            count = self.db.count(COLLECTION, count_filter=scope([doc_id]), exact=True).count
            if count != len(chunks):
                raise RuntimeError("Stored embedding count did not match the PDF chunk count.")

    def overview(self):
        return dict(
            cloud=self.cloud,
            collection=COLLECTION,
            dimensions=DIMENSIONS,
            count=self.db.count(COLLECTION, exact=True).count,
        )

    def inspect(self, doc_id):
        """Read real points in bounded pages for a storage audit, without returning PDF text."""
        offset = None
        chunks, pages, filenames = set(), set(), set()
        valid = True
        total = 0
        while True:
            points, offset = self.db.scroll(
                COLLECTION,
                scroll_filter=scope([doc_id]),
                offset=offset,
                limit=64,
                with_payload=True,
                with_vectors=True,
            )
            for point in points:
                data, vector = point.payload, point.vector
                total += 1
                if (
                    data.get("documentId") != doc_id
                    or not data.get("filename")
                    or not data.get("text", "").strip()
                    or not isinstance(data.get("chunk"), int)
                    or not isinstance(data.get("page"), int)
                    or data["page"] < 1
                    or not isinstance(data.get("offset"), int)
                    or data["offset"] < 0
                    or not isinstance(vector, list)
                    or len(vector) != DIMENSIONS
                    or not math.isclose(math.hypot(*vector), 1.0, abs_tol=0.001)
                ):
                    valid = False
                    continue
                chunks.add(data["chunk"])
                pages.add(data["page"])
                filenames.add(data["filename"])
            if offset is None:
                break
        return dict(
            cloud=self.cloud,
            collection=COLLECTION,
            count=total,
            valid=valid and chunks == set(range(total)) and len(filenames) == 1,
            filename=next(iter(filenames), None),
            pages=sorted(pages),
        )

    def search(self, ids, question, previous=""):
        queries = [question]
        if previous:
            queries.append(f"{question}\nEarlier question: {previous[:500]}")
        best = {}
        for vector in self.encode(queries):
            results = self.db.query_points(
                COLLECTION, query=vector, query_filter=scope(ids), limit=6, with_payload=True
            ).points
            for hit in results:
                if hit.payload["documentId"] in ids and hit.score > best.get(hit.id, (-1,))[0]:
                    best[hit.id] = (hit.score, hit.payload)
        ranked = sorted(best.values(), key=lambda hit: hit[0], reverse=True)
        # Broad requests have little vocabulary in common with the actual content.
        overview = re.search(
            r"\b(summari[sz]e|summary|overview|main (?:points|concept)|key (?:findings|takeaways))\b",
            question,
            re.I,
        )
        return [payload for score, payload in ranked[:6] if overview or score >= 0.26]
