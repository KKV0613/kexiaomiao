"""把本机 Ollama 的 /api/embed 包装成 LangChain 的 Embeddings 接口（供 QdrantVectorStore 使用）。"""
from __future__ import annotations

import httpx
from langchain_core.embeddings import Embeddings

from ..config import settings


# 本机 embedding 走 CPU：一次塞几十个切片会长时间无响应甚至超时（实测 33 片 PDF 单请求 timed out），
# 改为小批量发送，每批单独计时与超时，整份课件入库更稳。
_EMBED_BATCH_SIZE = 8


def embed_sync(texts: list[str]) -> list[list[float]]:
    """同步调用 Ollama /api/embed（LangChain 的向量库接口是同步的）；大批量自动分批。"""
    if not texts:
        return []
    url = settings.embed_base_url.rstrip("/") + "/api/embed"
    out: list[list[float]] = []
    with httpx.Client(timeout=settings.embed_timeout) as client:
        for i in range(0, len(texts), _EMBED_BATCH_SIZE):
            batch = texts[i:i + _EMBED_BATCH_SIZE]
            resp = client.post(url, json={"model": settings.embed_model, "input": batch})
            resp.raise_for_status()
            vectors = resp.json().get("embeddings") or []
            if len(vectors) != len(batch):
                raise RuntimeError(f"embedding 返回条数不匹配：期望 {len(batch)}，实际 {len(vectors)}")
            out.extend(vectors)
    return out


class OllamaEmbeddings(Embeddings):
    """ langchain_core.embeddings.Embeddings 的本机实现（qwen3-embedding:4b，2560 维）。"""

    def embed_documents(self, texts: list[str]) -> list[list[float]]:
        return embed_sync(list(texts))

    def embed_query(self, text: str) -> list[float]:
        return embed_sync([text])[0]