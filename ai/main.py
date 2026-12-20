import json
import logging
import os
import secrets
from contextlib import asynccontextmanager
from typing import Annotated

from dotenv import load_dotenv
from fastapi import Depends, FastAPI, File, Form, Header, HTTPException
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field

from extract import InvalidPDF, extract
from rag import ask
from vectors import Index

load_dotenv()
secret = os.environ["AI_SECRET"]
if not secret:
    raise RuntimeError("Run node setup.mjs from the project root.")


def authorize(x_ai_secret: str = Header("")):
    if not secrets.compare_digest(x_ai_secret, secret):
        raise HTTPException(403, "Unauthorized")


@asynccontextmanager
async def lifespan(app):
    app.state.index = Index()
    yield
    app.state.index.db.close()


app = FastAPI(lifespan=lifespan, dependencies=[Depends(authorize)])
DocID = Annotated[str, Field(pattern=r"^[a-f0-9]{24}$")]


class Turn(BaseModel):
    question: str = Field(max_length=1500)
    answer: str = Field(max_length=1000)


class Chat(BaseModel):
    documentIds: list[DocID] = Field(min_length=1, max_length=10)
    question: str = Field(min_length=1, max_length=1500)
    history: list[Turn] = Field(default_factory=list, max_length=4)


def event(**fields):
    return json.dumps(fields) + "\n"


@app.post("/index")
def index_pdf(
    documentId: Annotated[DocID, Form()],
    filename: Annotated[str, Form(max_length=255)],
    file: Annotated[bytes, File()],
):
    if len(file) > 20 * 1024 * 1024:
        raise HTTPException(413, "PDF too large")

    def stream():
        try:
            yield event(progress=10)
            pages, chunks = extract(file)
            yield event(progress=25, pages=pages)
            for count in app.state.index.add(documentId, filename, chunks):
                yield event(progress=25 + int(70 * count / len(chunks)))
            yield event(progress=100, pages=pages, chunks=len(chunks))
        except InvalidPDF as exc:
            yield event(error=str(exc))
        except Exception:
            logging.exception("Indexing failed for %s", documentId)
            yield event(error="Indexing failed. Check the AI service and Qdrant.")

    return StreamingResponse(stream(), media_type="application/x-ndjson")


@app.delete("/index/{document_id}")
def remove(document_id: DocID):
    app.state.index.remove(document_id)
    return {"ok": True}


@app.get("/index/{document_id}")
def inspect_document(document_id: DocID):
    return app.state.index.inspect(document_id)


@app.get("/index")
def inspect_collection():
    return app.state.index.overview()


@app.post("/chat")
def chat(body: Chat):
    try:
        return ask(
            app.state.index, body.documentIds, body.question, [t.model_dump() for t in body.history]
        )
    except Exception as exc:
        logging.error("Retrieval or generation failed (%s)", type(exc).__name__)
        raise HTTPException(502, "Check the model and Qdrant configuration.") from exc
