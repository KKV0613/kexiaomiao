"""Qdrant 向量库读写：langchain-qdrant 的 QdrantVectorStore + qdrant-client 管理集合。

payload 结构（langchain_qdrant 默认写两个字段）：
    page_content : 片段文本
    metadata     : {doc_id, course_id, title, chunk_index}
过滤条件走 metadata.course_id（建了 payload 索引，整型），从而保证「跨课程不串答」。
"""
from __future__ import annotations

import logging
import uuid
from typing import Any

import httpx
from langchain_qdrant import QdrantVectorStore
from qdrant_client import QdrantClient
from qdrant_client.http import models as qm

from ..config import settings
from .embeddings import OllamaEmbeddings

_client: QdrantClient | None = None

logger = logging.getLogger(__name__)


def get_client() -> QdrantClient:
    global _client
    if _client is None:
        _client = QdrantClient(url=settings.qdrant_url, timeout=15)
    return _client


def point_id(doc_id: str, idx: int) -> str:
    """确定性点 ID：同一文档重复入库会覆盖同一个点，天然幂等。"""
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"kxm:kb:{doc_id}:{idx}"))


def ensure_collection(client: QdrantClient | None = None) -> None:
    client = client or get_client()
    name = settings.qdrant_collection
    if not client.collection_exists(name):
        client.create_collection(
            collection_name=name,
            vectors_config=qm.VectorParams(size=settings.embed_dim, distance=qm.Distance.COSINE),
        )
    # payload 索引：不建也能过滤，建了过滤更快（Qdrant 官方建议对过滤字段建索引）
    for field, schema in (("metadata.course_id", "integer"), ("metadata.doc_id", "keyword")):
        try:
            client.create_payload_index(collection_name=name, field_name=field, field_schema=schema)
        except Exception:
            pass  # 已存在则忽略


def get_vectorstore(client: QdrantClient | None = None) -> QdrantVectorStore:
    client = client or get_client()
    ensure_collection(client)
    return QdrantVectorStore(
        client=client,
        collection_name=settings.qdrant_collection,
        embedding=OllamaEmbeddings(),
    )


def add_chunks(doc_id: str, course_id: int | None, title: str, chunks: list[str]) -> list[str]:
    """写入一篇文档的全部片段（先删旧点再写，保证重复索引不膨胀）。"""
    client = get_client()
    vs = get_vectorstore(client)
    delete_document(doc_id, client)
    if not chunks:
        return []
    metadatas = [
        {"doc_id": str(doc_id), "course_id": int(course_id) if course_id is not None else -1,
         "title": title or "", "chunk_index": i}
        for i in range(len(chunks))
    ]
    ids = [point_id(str(doc_id), i) for i in range(len(chunks))]
    vs.add_texts(texts=chunks, metadatas=metadatas, ids=ids)
    return ids


def delete_document(doc_id: str, client: QdrantClient | None = None) -> None:
    client = client or get_client()
    if not client.collection_exists(settings.qdrant_collection):
        return
    before = count_points(client)
    res = client.delete(
        collection_name=settings.qdrant_collection,
        points_selector=qm.FilterSelector(filter=qm.Filter(must=[
            qm.FieldCondition(key="metadata.doc_id", match=qm.MatchValue(value=str(doc_id)))
        ])),
        wait=True,
    )
    logger.info("delete_document doc_id=%s before=%s op=%s", doc_id, before, res.status if res else None)


def list_document_points(doc_id: str, limit: int = 200) -> list[dict[str, Any]]:
    client = get_client()
    if not client.collection_exists(settings.qdrant_collection):
        return []
    points, _ = client.scroll(
        collection_name=settings.qdrant_collection,
        scroll_filter=qm.Filter(must=[
            qm.FieldCondition(key="metadata.doc_id", match=qm.MatchValue(value=str(doc_id)))
        ]),
        limit=limit,
        with_payload=True,
    )
    out: list[dict[str, Any]] = []
    for p in points:
        payload = p.payload or {}
        md = payload.get("metadata") or {}
        out.append({"id": str(p.id), "text": payload.get("page_content", ""), **md})
    return out


def count_points(client: QdrantClient | None = None) -> int:
    """精确点数。

    用 httpx 直调 Qdrant REST（不用 qdrant-client）：验收时发现同一个 client 在
    服务进程里偶尔会出现 14 秒级卡顿（直连 REST 只要 19ms），健康检查不能被它拖死；
    另外 collection.points_count 在删除后是延迟/近似值，也不能用来断言"无残留"。
    """
    with httpx.Client(timeout=5, trust_env=False) as c:
        r = c.post(f"{settings.qdrant_url.rstrip('/')}/collections/{settings.qdrant_collection}/points/count",
                   json={"exact": True})
        if r.status_code == 404:
            return 0
        r.raise_for_status()
        return int(r.json()["result"]["count"])


def sample_chunks(course_id: int, doc_ids: list[str] | None = None,
                  max_chunks: int = 12, max_chars: int = 420) -> list[dict[str, Any]]:
    """抽取若干有代表性的课件片段（按所选课件范围），供「推荐问题」生成使用。

    不走向量检索（没有现成 query），直接 scroll 出课程/所选课件的片段，按文档分组、
    每份文档尽量均匀抽样，避免推荐问题只覆盖第一章或只剩一份课件。
    """
    client = get_client()
    if not client.collection_exists(settings.qdrant_collection):
        return []
    must: list[qm.Condition] = [
        qm.FieldCondition(key="metadata.course_id", match=qm.MatchValue(value=int(course_id)))
    ]
    ids = [str(x).strip() for x in (doc_ids or []) if str(x).strip()]
    if ids:
        must.append(qm.FieldCondition(key="metadata.doc_id", match=qm.MatchAny(any=ids)))
    points, _ = client.scroll(
        collection_name=settings.qdrant_collection,
        scroll_filter=qm.Filter(must=must),
        limit=300,
        with_payload=True,
    )
    by_doc: dict[str, list[dict[str, Any]]] = {}
    for p in points:
        payload = p.payload or {}
        md = payload.get("metadata") or {}
        text = (payload.get("page_content") or "").strip()
        if len(text) < 20:
            continue
        doc_id = str(md.get("doc_id") or "")
        by_doc.setdefault(doc_id, []).append({
            "doc_id": doc_id,
            "title": md.get("title") or "课件",
            "chunk_index": md.get("chunk_index"),
            "text": text[:max_chars],
        })
    for items in by_doc.values():
        items.sort(key=lambda x: (x.get("chunk_index") is None, x.get("chunk_index") or 0))

    docs = sorted(by_doc.items(), key=lambda kv: kv[0])
    if not docs:
        return []
    per_doc = max(1, min(4, max_chunks // len(docs)))
    picked: list[list[dict[str, Any]]] = []
    for _, items in docs:
        n = min(per_doc, len(items))
        if n <= 0:
            picked.append([])
            continue
        # 均匀抽样：首片 + 中间 + 末片优先，片段少时自然去重
        if n == 1:
            idxs = [0]
        else:
            idxs = sorted({round(i * (len(items) - 1) / (n - 1)) for i in range(n)})
        picked.append([items[i] for i in idxs])
    out: list[dict[str, Any]] = []
    round_no = 0
    while len(out) < max_chunks:
        added = False
        for group in picked:
            if round_no < len(group) and len(out) < max_chunks:
                out.append(group[round_no])
                added = True
        if not added:
            break
        round_no += 1
    return out


def search(query: str, course_id: int | None = None, k: int | None = None,
           score_threshold: float | None = None,
           doc_ids: list[str] | None = None) -> list[dict[str, Any]]:
    """按课程 + 可选课件范围过滤的向量检索；返回按相似度降序的片段（含 score 与出处元数据）。

    doc_ids 为空表示整门课程；非空时只在这些已选课件（metadata.doc_id）里检索。
    """
    client = get_client()
    if not client.collection_exists(settings.qdrant_collection):
        return []
    vs = get_vectorstore(client)
    must: list[qm.Condition] = []
    if course_id is not None:
        must.append(qm.FieldCondition(key="metadata.course_id", match=qm.MatchValue(value=int(course_id))))
    ids = [str(x).strip() for x in (doc_ids or []) if str(x).strip()]
    if ids:
        # 同一课程内用户自己指定的课件范围：用 MatchAny 精确命中 doc_id
        must.append(qm.FieldCondition(key="metadata.doc_id", match=qm.MatchAny(any=ids)))
    flt = qm.Filter(must=must) if must else None
    pairs = vs.similarity_search_with_score(query, k=k or settings.rag_top_k, filter=flt)
    out: list[dict[str, Any]] = []
    for doc, score in pairs:
        md = doc.metadata or {}
        out.append({
            "text": doc.page_content,
            "score": float(score),
            "doc_id": md.get("doc_id"),
            "course_id": md.get("course_id"),
            "title": md.get("title"),
            "chunk_index": md.get("chunk_index"),
            "chunk_id": f"{md.get('doc_id')}#{md.get('chunk_index')}",
            "point_id": str(doc.id) if hasattr(doc, "id") and doc.id is not None else None,
        })
    if score_threshold is not None:
        out = [h for h in out if h["score"] >= score_threshold]
    return out