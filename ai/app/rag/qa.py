"""「问小喵」RAG 问答：按 course_id 检索 → 低分拒答 → 拼编号上下文 → LLM 作答 → 服务端引用校验。"""
from __future__ import annotations

import asyncio
import re
from typing import Any

from ..config import settings
from ..llm import chat
from . import store

REFUSAL_TEXT = "课件中未涉及相关内容：当前课程知识库中没有检索到足够相关的资料，建议换个问法，或请老师补充对应课件。"

_CITE_RE = re.compile(r"\[(\d{1,2})\]")

# 指代/省略标记：出现这些词说明问题离开了上一轮上下文就说不清楚（"其中持久性是什么意思"）
_REFERENTIAL = ("其中", "它", "其", "这", "那", "该", "上述", "上面", "此前", "刚才", "这个", "那个", "这种", "那种")


def _needs_rewrite(question: str) -> bool:
    q = (question or "").strip()
    if not q:
        return False
    if any(tok in q for tok in _REFERENTIAL):
        return True
    # 省略式追问："完全二叉树呢" —— 很短且以语气词收尾
    return len(q) <= 10 and q.endswith(("呢", "吗", "吧"))


def _last_user_turn(history: list[dict[str, Any]]) -> str:
    for m in reversed(history or []):
        if m.get("role", "user") == "user" and (m.get("content") or "").strip():
            return m["content"].strip()
    return ""


def _build_query(question: str, history: list[dict[str, Any]]) -> tuple[str, str | None]:
    """多轮查询改写：只在"指代性追问"时把上一轮用户问题拼进来。

    反例（必须不改写）：历史在聊事务，用户突然问"今天午饭吃什么"——
    直接拼接会让无关问题借历史的语义命中课件（实测相似度 0.13 → 0.72），
    从而产生"答得很像、其实答错题"的假命中。所以改写要有门槛，而不是无脑拼接。
    """
    if not _needs_rewrite(question):
        return question, None
    prev = _last_user_turn(history)
    if not prev or prev == question:
        return question, None
    return f"{prev} {question}", f"{prev} {question}"


def _build_system_prompt(hits: list[dict[str, Any]]) -> str:
    blocks = "\n".join(
        f"[{i}]《{h.get('title') or '课件'}》{h['text']}" for i, h in enumerate(hits, 1)
    )
    return (
        "你是课程学习助手「问小喵」。\n"
        "规则：\n"
        "1) 只依据下面编号的课件片段回答，不得使用片段之外的知识，不得编造课件内容；\n"
        "2) 每条结论句末用 [n] 标注它依据的片段编号（n 只能是下面出现过的编号）；\n"
        "3) 如果这些片段里确实没有答案，直接回答「课件中未涉及」，不要硬答。\n"
        f"【课件片段】\n{blocks}"
    )


def _validate_citations(answer: str, hits: list[dict[str, Any]]) -> tuple[str, list[int]]:
    """引用一致性校验：越界编号（[0]、[9]…）从答案里清掉，只保留指向真实片段的编号。"""
    kept: set[int] = set()

    def _repl(m: re.Match) -> str:
        n = int(m.group(1))
        if 1 <= n <= len(hits):
            kept.add(n)
            return m.group(0)
        return ""

    cleaned = _CITE_RE.sub(_repl, answer)
    cleaned = re.sub(r"[ \t]{2,}", " ", cleaned).strip()
    return cleaned, sorted(kept)


def _citation(index: int, h: dict[str, Any]) -> dict[str, Any]:
    return {
        "index": index,
        "chunk_id": h.get("chunk_id"),
        "doc_id": h.get("doc_id"),
        "title": h.get("title"),
        "chunk_index": h.get("chunk_index"),
        "score": round(h.get("score", 0.0), 4),
        "text": h.get("text", ""),
    }


async def answer(question: str, course_id: int | None = None,
                 history: list[dict[str, Any]] | None = None) -> dict[str, Any]:
    history = history or []
    query, rewritten = _build_query(question, history)
    hits = await asyncio.to_thread(store.search, query, course_id, settings.rag_top_k)
    top = hits[0]["score"] if hits else 0.0
    retrieval: dict[str, Any] = {
        "hits": len(hits),
        "top_score": round(top, 4),
        "threshold": settings.rag_score_threshold,
        "course_id": course_id,
        "query": query,
        "rewritten_query": rewritten,
        "refused": False,
    }

    # 低分拒答：最高相似度低于阈值（或根本没检索到）时不调 LLM，直接答"课件中未涉及"
    if not hits or top < settings.rag_score_threshold:
        retrieval["refused"] = True
        return {
            "answer": REFUSAL_TEXT,
            "citations": [],
            "retrieval": retrieval,
            "retrieval_ready": True,
            "provider": None,
            "model": None,
            "usage": {},
            "degraded": False,
        }

    messages: list[dict[str, str]] = [{"role": "system", "content": _build_system_prompt(hits)}]
    for m in history[-settings.rag_history_limit:]:
        messages.append({"role": m.get("role", "user"), "content": m.get("content", "")})
    messages.append({"role": "user", "content": question})

    result = await chat(messages, temperature=0.2, max_tokens=1024)
    cleaned, cited = _validate_citations(result["content"], hits)

    # 只有“整篇回答就是拒答”才清空引用；本机降级模型话多，常在正常作答里顺带提到“课件中未涉及”
    # 之类的字眼，不能因为包含该子串就把溯源引用清掉（会变成有正文无来源）。
    if cleaned.strip().startswith("课件中未涉及"):
        citations: list[dict[str, Any]] = []
    elif cited:
        citations = [_citation(i, hits[i - 1]) for i in cited]
    else:
        # 模型没写引用号：把检索到的片段作为可回溯来源一并返回（不伪造 [n]）
        citations = [_citation(i, h) for i, h in enumerate(hits, 1)]

    return {
        "answer": cleaned,
        "citations": citations,
        "retrieval": retrieval,
        "retrieval_ready": True,
        "provider": result.get("provider"),
        "model": result.get("model"),
        "usage": result.get("usage", {}),
        # 云端失败降级到本机 Ollama 时为 True，调用方/前端可据此提示"当前为本机模型降级作答"
        "degraded": bool(result.get("degraded", False)),
    }