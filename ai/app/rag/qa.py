"""「问小喵」RAG 问答：按 course_id 检索 → 低分拒答 → 拼编号上下文 → LLM 作答 → 服务端引用校验。"""
from __future__ import annotations

import asyncio
import json
import re
import time
from typing import Any, AsyncIterator

from ..config import settings
from ..llm import chat, stream_chat
from . import store

REFUSAL_TEXT = "课件中未涉及相关内容：当前课程知识库中没有检索到足够相关的资料，建议换个问法，或请老师补充对应课件。"

_CITE_RE = re.compile(r"\[(\d{1,2})\]")
_COMBINED_CITE_RE = re.compile(r"\[(\d{1,2}(?:\s*[,，、]\s*\d{1,2})+)\]")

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
        "2) 每条结论句末用方括号数字标注它依据的片段编号，例如 [1] 或 [2]（编号只能是下面出现过的）；\n"
        "3) 如果这些片段里确实没有答案，直接回答「课件中未涉及」，不要硬答；\n"
        "4) 用纯文本回答，不要使用 Markdown（不要 **、#、列表符号）或 LaTeX 定界符（不要 $、\\frac），"
        "上下标写成 ^ 和 _ 的形式，例如 O(n^2)；\n"
        "5) 回答简洁，先给结论再补要点，控制在 3-5 句以内。\n"
        f"【课件片段】\n{blocks}"
    )


def _to_plain_text(answer: str) -> str:
    """本地小模型常输出 Markdown/LaTeX；前端按纯文本展示，这里做温和清洗。"""
    text = (answer or "").replace("\r\n", "\n")
    text = re.sub(r"\*\*(.+?)\*\*", r"\1", text)
    text = re.sub(r"__(.+?)__", r"\1", text)
    text = re.sub(r"`([^`]+)`", r"\1", text)
    text = text.replace("$", "")
    text = text.replace("\\times", "×")
    text = re.sub(r"^[ \t]*[*\-][ \t]+", "", text, flags=re.M)
    text = re.sub(r"[ \t]{2,}", " ", text).strip()
    return text


def _validate_citations(answer: str, hits: list[dict[str, Any]]) -> tuple[str, list[int]]:
    """引用一致性校验：越界编号（[0]、[9]…）从答案里清掉，只保留指向真实片段的编号。

    小模型偶尔写成合并引用 `[1, 2]`，这里统一拆成 `[1][2]`，前端才能逐个点击溯源。
    """
    kept: set[int] = set()

    def _expand(m: re.Match) -> str:
        nums = re.findall(r"\d{1,2}", m.group(1))
        return "".join(f"[{n}]" for n in nums if 1 <= int(n) <= len(hits))

    answer = _COMBINED_CITE_RE.sub(_expand, answer)
    # 个别模型会把示例占位符 "[n]" 原样抄出来；删掉占位符，避免前端出现假引用
    answer = re.sub(r"\[n\]", "", answer)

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


async def _prepare(question: str, course_id: int | None,
                   history: list[dict[str, Any]],
                   doc_ids: list[str] | None = None) -> tuple[list[dict[str, Any]], str, dict[str, Any]]:
    query, rewritten = _build_query(question, history)
    ids = [str(x).strip() for x in (doc_ids or []) if str(x).strip()]
    if ids:
        hits = await asyncio.to_thread(store.search, query, course_id, settings.rag_top_k, doc_ids=ids)
    else:
        hits = await asyncio.to_thread(store.search, query, course_id, settings.rag_top_k)
    top = hits[0]["score"] if hits else 0.0
    retrieval: dict[str, Any] = {
        "hits": len(hits),
        "top_score": round(top, 4),
        "threshold": settings.rag_score_threshold,
        "course_id": course_id,
        "query": query,
        "rewritten_query": rewritten,
        "doc_ids": ids,
        "refused": False,
    }
    return hits, question, retrieval


def _build_citations(answer: str, cited: list[int], hits: list[dict[str, Any]]) -> list[dict[str, Any]]:
    # 只有“整篇回答就是拒答”才清空引用；本机降级模型话多，常在正常作答里顺带提到“课件中未涉及”
    # 之类的字眼，不能因为包含该子串就把溯源引用清掉（会变成有正文无来源）。
    if answer.strip().startswith("课件中未涉及"):
        return []
    if cited:
        return [_citation(i, hits[i - 1]) for i in cited]
    # 模型没写引用号：把检索到的片段作为可回溯来源一并返回（不伪造 [n]）
    return [_citation(i, h) for i, h in enumerate(hits, 1)]


def _build_messages(question: str, history: list[dict[str, Any]], hits: list[dict[str, Any]]) -> list[dict[str, str]]:
    messages: list[dict[str, str]] = [{"role": "system", "content": _build_system_prompt(hits)}]
    for m in history[-settings.rag_history_limit:]:
        messages.append({"role": m.get("role", "user"), "content": m.get("content", "")})
    messages.append({"role": "user", "content": question})
    return messages


async def answer(question: str, course_id: int | None = None,
                 history: list[dict[str, Any]] | None = None,
                 doc_ids: list[str] | None = None) -> dict[str, Any]:
    history = history or []
    hits, question, retrieval = await _prepare(question, course_id, history, doc_ids)
    top = hits[0]["score"] if hits else 0.0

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

    messages = _build_messages(question, history, hits)
    result = await chat(messages, temperature=0.2, max_tokens=1024, scene="qa")
    cleaned, cited = _validate_citations(_to_plain_text(result["content"]), hits)
    citations = _build_citations(cleaned, cited, hits)

    return {
        "answer": cleaned,
        "citations": citations,
        "retrieval": retrieval,
        "retrieval_ready": True,
        "provider": result.get("provider"),
        "model": result.get("model"),
        "usage": result.get("usage", {}),
        # 云端失败降级到本机、或本机失败切换云端时为 True，调用方/前端可据此提示实际使用的模型
        "degraded": bool(result.get("degraded", False)),
        "fallback_to": result.get("fallback_to"),
    }


async def answer_stream(question: str, course_id: int | None = None,
                        history: list[dict[str, Any]] | None = None,
                        doc_ids: list[str] | None = None) -> AsyncIterator[dict[str, Any]]:
    """流式问答事件：meta（检索结果）→ delta（增量文本，若干）→ done（清洗+引用校验后的完整结果）。"""
    history = history or []
    hits, question, retrieval = await _prepare(question, course_id, history, doc_ids)
    top = hits[0]["score"] if hits else 0.0

    if not hits or top < settings.rag_score_threshold:
        retrieval["refused"] = True
        yield {"type": "meta", "retrieval": retrieval, "retrieval_ready": True}
        yield {
            "type": "done",
            "answer": REFUSAL_TEXT,
            "citations": [],
            "retrieval": retrieval,
            "retrieval_ready": True,
            "provider": None,
            "model": None,
            "usage": {},
            "degraded": False,
            "fallback_to": None,
        }
        return

    yield {"type": "meta", "retrieval": retrieval, "retrieval_ready": True}
    messages = _build_messages(question, history, hits)
    async for ev in stream_chat(messages, temperature=0.2, max_tokens=1024, scene="qa"):
        if ev["type"] == "delta":
            yield {"type": "delta", "content": ev["content"]}
        elif ev["type"] == "done":
            cleaned, cited = _validate_citations(_to_plain_text(ev["content"]), hits)
            citations = _build_citations(cleaned, cited, hits)
            yield {
                "type": "done",
                "answer": cleaned,
                "citations": citations,
                "retrieval": retrieval,
                "retrieval_ready": True,
                "provider": ev.get("provider"),
                "model": ev.get("model"),
                "usage": ev.get("usage", {}),
                "degraded": bool(ev.get("degraded", False)),
                "fallback_to": ev.get("fallback_to"),
            }


# ---------------------------------------------------------------- A4 学情诊断

def _diagnosis_query(facts: dict[str, Any], question: str = "") -> str:
    """构造课件检索词：错题追问优先用这道题的题干，整体诊断用薄弱题主题；都没有时返回空串。"""
    focus = facts.get("focus_question")
    if isinstance(focus, dict):
        parts: list[str] = []
        for raw in (focus.get("subject_name"), focus.get("type"), question):
            text = str(raw or "").strip()
            if text:
                parts.append(text[:180])
        query = " ".join(parts)
        if query:
            return query[:360]
    weak = facts.get("weak_top3") or []
    parts = []
    for w in weak[:3]:
        if not isinstance(w, dict):
            continue
        text = str(w.get("subject_name") or "").strip()
        if text:
            parts.append(text[:180])
        qtype = str(w.get("type") or "").strip()
        if qtype:
            parts.append(qtype)
    return " ".join(parts)


def _build_diagnosis_system_prompt(facts: dict[str, Any], hits: list[dict[str, Any]]) -> str:
    facts_json = json.dumps(facts, ensure_ascii=False, separators=(",", ":"))
    if hits:
        blocks = "\n".join(
            f"[{i}]《{h.get('title') or '课件'}》{h['text']}" for i, h in enumerate(hits, 1)
        )
    else:
        blocks = "（本次没有检索到可直接引用的课件片段）"
    focus = facts.get("focus_question")
    if isinstance(focus, dict):
        task = (
            "学生正在追问某一道题为什么错。\n"
            "规则：\n"
            "1) 成绩结论只能依据【成绩事实】里的 focus_question，不得改动分数、得分率、题号，不得编造排名、班级对比或事实里没有的数据；\n"
            "2) 先说明这道题的得分情况，再对照【你的答案】与【正确答案】指出错在哪里；如果两答案相同（如主观题被扣分），就围绕老师评语、得分点和缺失的关键词解释，不要硬编错误原因；如果事实里没有提供你的答案或正确答案，就明确说明无法判断具体错因，只讲这道题涉及的知识点，不要猜测；\n"
            "2.1) 若 focus_question 提供了 options，必须严格按 options 原文把选项字母对应到内容（例如学生选 A、正确 D 时，分别说清 A 和 D 各是什么），再判断为什么错，不得把字母对应关系说反或编造选项；若没有提供 options，就不要猜测某个字母对应什么选项内容；\n"
            "3) 最后给出 1-2 句具体可执行的改正建议；可结合【课件片段】讲解知识点；\n"
            "4) 只有引用了【课件片段】时才在对应句末用方括号数字标来源，例如 [1] 或 [2]（编号只能是下面出现过的）；没有对应片段就不要标，不准编造；\n"
            "5) 用纯文本回答，不要使用 Markdown（不要 **、#、列表符号）或 LaTeX 定界符（不要 $、\\frac），"
            "上下标写成 ^ 和 _ 的形式，例如 O(n^2)；\n"
            "6) 控制在 3-5 句、200 字以内，语气像认真的助教，直接讲题，不要空泛套话。\n"
        )
    else:
        task = (
            "规则：\n"
            "1) 成绩结论只能依据【成绩事实】，不得改动分数、得分率、题号，不得编造排名、班级对比或事实里没有的数据；\n"
            "2) 先概括整体表现，再点出【成绩事实】里最需要补的薄弱题（weak_top3），最后给 2-3 条具体可执行的复习建议；如果 weak_top3 为空，明确说明本次没有得分率低于 60% 的薄弱题并肯定表现，不要编造薄弱点或「粗心」「审题」等没依据的猜测；\n"
            "3) 只有引用了【课件片段】时才在对应句末用方括号数字标来源，例如 [1] 或 [2]（编号只能是下面出现过的）；没有对应片段就不要标，不准编造；\n"
            "4) 用纯文本回答，不要使用 Markdown（不要 **、#、列表符号）或 LaTeX 定界符（不要 $、\\frac），"
            "上下标写成 ^ 和 _ 的形式，例如 O(n^2)；\n"
            "5) 控制在 2-3 句、120 字以内，语气像认真的助教：先肯定做得好的地方，再指出要补的点，不要空泛套话。\n"
        )
    return (
        "你是课程学习助手「问小喵」，正在做「我的学情」考试诊断。\n"
        "【成绩事实】由系统根据学生最近一次已发布考试计算，是唯一可信的成绩数据；【课件片段】来自当前课程已选课件。\n"
        + task
        + f"【成绩事实】\n{facts_json}\n"
        + f"【课件片段】\n{blocks}"
    )


def _diagnosis_citation(index: int, h: dict[str, Any]) -> dict[str, Any]:
    return {
        "index": index,
        "title": h.get("title") or "课件",
        "chunk_index": h.get("chunk_index"),
        "score": round(h.get("score", 0.0), 4),
        "text": h.get("text", ""),
    }


async def diagnose(facts: dict[str, Any], course_id: int, question: str = "",
                   history: list[dict[str, Any]] | None = None,
                   doc_ids: list[str] | None = None) -> dict[str, Any]:
    """学习诊断 / 错题追问：成绩事实由 Java 后端算好传入，这里只做「检索课件依据 + 模型解释」。

    - 不接收也不判断学生身份；不修改 facts；
    - doc_ids 为空检索整门课程，非空时只检索学生指定的课件范围；
    - 仅当课件检索分数达到阈值才把片段交给模型，避免拿不相关课件硬凑依据；
    - 引用越界编号会被清理；模型没写引用号时把已检索片段作为可复习来源返回。
    """
    weak_query = _diagnosis_query(facts, question)
    ids = [str(x).strip() for x in (doc_ids or []) if str(x).strip()]
    hits: list[dict[str, Any]] = []
    retrieval: dict[str, Any] = {
        "course_id": course_id,
        "query": weak_query,
        "doc_ids": ids,
        "hits": 0,
        "top_score": 0.0,
        "threshold": settings.rag_score_threshold,
    }
    if weak_query:
        try:
            if ids:
                raw_hits = await asyncio.to_thread(store.search, weak_query, course_id, 3, doc_ids=ids)
            else:
                raw_hits = await asyncio.to_thread(store.search, weak_query, course_id, 3)
        except Exception as e:  # embedding/Qdrant 暂时不可用时仍用成绩事实生成解释，不让整份诊断失败
            raw_hits = []
            retrieval["retrieval_error"] = f"{type(e).__name__}: {str(e)[:120]}"
        hits = [h for h in raw_hits if h.get("score", 0.0) >= settings.rag_score_threshold]
        retrieval["hits"] = len(hits)
        retrieval["top_score"] = round(raw_hits[0].get("score", 0.0), 4) if raw_hits else 0.0

    prompt_question = (question or "").strip() or (
        "请分析我最近一次已发布考试：先概述整体表现，再指出最需要补的薄弱点，并给出 2-3 条复习建议。"
    )
    messages: list[dict[str, str]] = [{"role": "system", "content": _build_diagnosis_system_prompt(facts, hits)}]
    for m in (history or [])[-settings.rag_history_limit:]:
        role = m.get("role", "user")
        content = str(m.get("content") or "").strip()
        if role in ("user", "assistant") and content:
            messages.append({"role": role, "content": content})
    messages.append({"role": "user", "content": prompt_question})
    max_tokens = 600 if isinstance(facts.get("focus_question"), dict) else 400
    result = await chat(messages, temperature=0.2, max_tokens=max_tokens, scene="qa")
    cleaned, cited = _validate_citations(_to_plain_text(result["content"]), hits)
    if hits:
        if cited:
            course_citations = [_diagnosis_citation(i, hits[i - 1]) for i in cited]
        else:
            course_citations = [_diagnosis_citation(i, h) for i, h in enumerate(hits, 1)]
    else:
        course_citations = []

    return {
        "summary": cleaned,
        "course_citations": course_citations,
        "retrieval": retrieval,
        "provider": result.get("provider"),
        "model": result.get("model"),
        "usage": result.get("usage", {}),
        "degraded": bool(result.get("degraded", False)),
        "fallback_to": result.get("fallback_to"),
    }


# ---------------- 推荐问题：根据所选参考课件内容生成 ----------------
_SUGGESTION_CACHE: dict[str, tuple[float, list[str]]] = {}
_SUGGESTION_TTL = 600.0
_SUGGESTION_LINE_RE = re.compile(r"^\s*(?:\d+\s*[\.、\)）:：]|[-*•·])\s*")


def _clean_suggestion_lines(raw: str, count: int) -> list[str]:
    text = (raw or "").replace("\r\n", "\n").strip()
    candidates: list[str] = []
    # 部分模型会输出 JSON 数组，兼容一下
    if text.startswith("["):
        try:
            arr = json.loads(text)
            if isinstance(arr, list):
                candidates = [str(x) for x in arr]
        except Exception:
            candidates = []
    if not candidates:
        candidates = text.split("\n")
    out: list[str] = []
    for line in candidates:
        # 先去掉 Markdown 加粗再剥列表符号，避免把 "**问题**" 开头的第一个 * 当成列表符号
        s = re.sub(r"\*\*(.+?)\*\*", r"\1", str(line))
        s = _SUGGESTION_LINE_RE.sub("", s).strip()
        s = s.strip("\"'“”‘’「」『』 ")
        s = re.sub(r"^(?:问题\s*\d+\s*[:：]\s*)", "", s)
        if not s or len(s) < 6 or len(s) > 45:
            continue
        if any(bad in s for bad in ("以下是", "这些问题", "根据课件片段", "【课件片段】")):
            continue
        if s[-1] in "。.":
            s = s[:-1] + "？"
        elif s[-1] not in "？?":
            s += "？"
        if s not in out:
            out.append(s)
        if len(out) >= count:
            break
    return out


async def generate_suggestions(course_id: int, doc_ids: list[str] | None = None,
                               count: int = 3) -> dict[str, Any]:
    """按所选参考课件内容生成欢迎页推荐问题（带 TTL 缓存，模型失败返回空列表由前端兜底）。"""
    ids = [str(x).strip() for x in (doc_ids or []) if str(x).strip()]
    cache_key = f"{int(course_id)}|{','.join(sorted(ids))}|{int(count)}"
    now = time.time()
    cached = _SUGGESTION_CACHE.get(cache_key)
    if cached and now - cached[0] < _SUGGESTION_TTL:
        return {"questions": cached[1], "cached": True, "sources": [], "chunks": 0,
                "provider": "cache", "model": None, "degraded": False, "fallback_to": None}

    chunks = await asyncio.to_thread(store.sample_chunks, course_id, ids, 12, 420)
    if not chunks:
        return {"questions": [], "cached": False, "sources": [], "chunks": 0,
                "provider": None, "model": None, "degraded": False, "fallback_to": None}
    sources: list[str] = []
    blocks: list[str] = []
    for i, c in enumerate(chunks, 1):
        title = c.get("title") or "课件"
        if title not in sources:
            sources.append(title)
        blocks.append(f"[{i}]《{title}》{c['text']}")
    system = (
        "你是课程学习助手「问小喵」。请根据下面提供的课件片段，为学生拟 "
        f"{int(count)} 个可以在「问小喵」里点击直接提问的问题。\n"
        "规则：\n"
        "1) 每个问题必须针对片段中真实出现的知识点，不能编造课件没有的内容；\n"
        f"2) {int(count)} 个问题尽量覆盖不同知识点或不同课件，不要互相重复；\n"
        "3) 每个问题 8~22 个汉字，口语自然，像学生真的会问的，优先问「是什么、为什么、有什么区别、怎么用、复杂度、易错点」；\n"
        "4) 不要出现「根据课件」「片段」字样，不要问「这份课件讲了什么」这类笼统问题；\n"
        f"5) 只输出 {int(count)} 行，每行一个问题，不要编号、不要解释、不要 Markdown。\n"
        f"【课件片段】\n" + "\n".join(blocks)
    )
    result = await chat(
        [
            {"role": "system", "content": system},
            {"role": "user", "content": f"请为这些课件内容拟 {int(count)} 个推荐问题。"},
        ],
        temperature=0.4,
        max_tokens=220,
        scene="qa",
    )
    questions = _clean_suggestion_lines(result.get("content", ""), count)
    if questions:
        _SUGGESTION_CACHE[cache_key] = (now, questions)
        # 简单控制缓存规模，避免长期运行无限增长
        if len(_SUGGESTION_CACHE) > 128:
            oldest = sorted(_SUGGESTION_CACHE.items(), key=lambda kv: kv[1][0])[:32]
            for k, _ in oldest:
                _SUGGESTION_CACHE.pop(k, None)
    return {
        "questions": questions,
        "cached": False,
        "sources": sources,
        "chunks": len(chunks),
        "provider": result.get("provider"),
        "model": result.get("model"),
        "degraded": bool(result.get("degraded", False)),
        "fallback_to": result.get("fallback_to"),
    }