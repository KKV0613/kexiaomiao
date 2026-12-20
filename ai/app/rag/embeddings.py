"""把本机 Ollama 的 /api/embed 包装成 LangChain 的 Embeddings 接口（供 QdrantVectorStore 使用）。"""
from __future__ import annotations

import httpx
from langchain_core.embeddings import Embeddings

from ..config import settings


def embed_sync(texts: list[str]) -> list[list[float]]:
    """同步调用 Ollama /api/embed（langchain 的向量库接口是同步的）。"""
    if not texts:
        return []
    url = settings.embed_base_url.rstrip("/") + "/api/embed"
    with httpx.Client(timeout=settings.embed_timeout) as client:
        resp = client.post(url, json={"model": settings.embed_model, "input": texts})
        resp.raise_for_status()
        return resp.json().get("embeddings") or []


class OllamaEmbeddings(Embeddings):
    """ langchain_core.embeddings.Embeddings 的本机实现（qwen3-embedding:4b，2560 维）。"""

    def embed_documents(self, texts: list[str]) -> list[list[float]]:
        return embed_sync(list(texts))

    def embed_query(self, text: str) -> list[float]:
        return embed_sync([text])[0]