"""知识库入库编排：拉对象 → 解析 → 切分 → 写 Qdrant → 返回切片明细。

Java 侧（kxm-course 的 MQ 消费者）拿到明细后写 kb_chunk、更新 kb_task 状态，
所以这里必须把「每个切片的文本 / 序号 / 向量点 ID」一并返回，而不是只给个数。
"""
from __future__ import annotations

import logging
from typing import Any

from ..config import settings
from ..rag import splitter, store
from . import parse

logger = logging.getLogger(__name__)


def ingest(payload: dict[str, Any]) -> dict[str, Any]:
    doc_id = str(payload.get("doc_id") or "").strip()
    if not doc_id:
        raise parse.ParseError("doc_id 不能为空")
    url = str(payload.get("url") or "").strip()
    if not url:
        raise parse.ParseError("url 不能为空")
    course_id = payload.get("course_id")
    title = str(payload.get("title") or "")

    data = parse.fetch_object(url, settings.kb_max_bytes, settings.kb_fetch_timeout)
    parsed = parse.extract(data, payload.get("ext"), settings.kb_min_chars)

    chunks = splitter.split_text(parsed["text"])
    if not chunks:
        raise parse.ParseError("切分后没有有效片段")

    ids = store.add_chunks(doc_id, course_id, title, chunks)
    details = [
        {"index": i, "text": c, "chars": len(c), "point_id": ids[i] if i < len(ids) else None}
        for i, c in enumerate(chunks)
    ]
    logger.info("kb.ingest doc_id=%s course=%s ext=%s pages=%s chars=%s chunks=%s",
                doc_id, course_id, parsed["ext"], parsed["pages"], parsed["chars"], len(chunks))
    return {
        "doc_id": doc_id,
        "course_id": course_id,
        "title": title,
        "ext": parsed["ext"],
        "pages": parsed["pages"],
        "chars": parsed["chars"],
        "chunk_count": len(chunks),
        "chunks": details,
        "collection": settings.qdrant_collection,
    }
