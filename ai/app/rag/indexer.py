"""课件索引流程：原文 → 切分 → 向量化 → 写 Qdrant（F4 起由 RocketMQ / HTTP 触发）。"""
from __future__ import annotations

from typing import Any

from ..config import settings
from . import splitter, store


def index_document(payload: dict[str, Any]) -> dict[str, Any]:
    """把一篇课件文档写进向量库。

    payload: {doc_id, course_id, title, text}
    返回    : {doc_id, course_id, title, chunks, point_ids, collection}
    """
    doc_id = str(payload.get("doc_id") or "").strip()
    if not doc_id:
        raise ValueError("doc_id 不能为空")
    text = payload.get("text") or ""
    if not text.strip():
        raise ValueError("text 不能为空")
    course_id = payload.get("course_id")
    title = payload.get("title") or ""

    chunks = splitter.split_text(text)
    ids = store.add_chunks(doc_id, course_id, title, chunks)
    return {
        "doc_id": doc_id,
        "course_id": course_id,
        "title": title,
        "chunks": len(chunks),
        "point_ids": ids,
        "collection": settings.qdrant_collection,
    }