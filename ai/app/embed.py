"""向量化适配层：默认走本机 Ollama 的 qwen3-embedding:4b。

设计取舍（写论文可引用）：
- 向量化是"每份课件都要跑一遍"的批量活，走云端按 token 计费成本高，且课件内容外发有隐私顾虑；
- 本机 4B 嵌入模型在 CPU 上单条约 0.3–1s，课件批量处理可以离线慢慢跑，不影响在线问答体验；
- 因此：**对话走云端、向量化走本地**，这也正是开题报告"混合部署"的具体落点。
"""
from __future__ import annotations

import logging
from typing import Any

import httpx

from .config import settings

logger = logging.getLogger(__name__)


class EmbedError(Exception):
    pass


async def embed(texts: list[str]) -> dict[str, Any]:
    """调用 Ollama 原生 /api/embed（qwen3-embedding 系列）。"""
    if not texts:
        return {"vectors": [], "dim": 0, "model": settings.embed_model}
    url = settings.embed_base_url.rstrip("/") + "/api/embed"
    payload = {"model": settings.embed_model, "input": texts}
    try:
        async with httpx.AsyncClient(timeout=settings.embed_timeout) as client:
            resp = await client.post(url, json=payload)
    except httpx.HTTPError as e:
        raise EmbedError(f"嵌入服务不可达（确认 ollama serve 已启动）：{e}") from e

    if resp.status_code >= 400:
        raise EmbedError(f"嵌入服务返回 {resp.status_code}: {resp.text[:300]}")

    data = resp.json()
    vectors = data.get("embeddings") or []
    return {
        "vectors": vectors,
        "dim": len(vectors[0]) if vectors else 0,
        "model": data.get("model", settings.embed_model),
    }