"""A4 学情诊断（问小喵 · 我的学情）的回归测试。

锁定三件事：
  1) 成绩事实由后端传入，模型只做解释，检索词来自薄弱题；
  2) 课件片段低于阈值不交给模型，引用编号越界会被清理；
  3) 无薄弱题时不做无意义课件检索，模型没写引用时把已检索片段作为可复习来源返回。
"""
from __future__ import annotations

from app.rag import qa

FACTS = {
    "exam_name": "数据结构·第一章随堂测验",
    "score": 77,
    "total_score": 100,
    "score_rate_pct": 77,
    "correct_number": 4,
    "incorrect_number": 3,
    "weak_top3": [
        {
            "question_no": 5,
            "type": "单选",
            "subject_name": "栈和队列的基本特征",
            "score": 0,
            "full_score": 5,
            "score_rate_pct": 0,
            "lost_score": 5,
            "teacher_comment": None,
        }
    ],
    "all_questions": [],
}


async def test_diagnosis_passes_facts_and_returns_citations(monkeypatch):
    captured = {}

    async def fake_chat(messages, **kw):
        captured["messages"] = messages
        captured.update(kw)
        return {
            "content": "**整体不错**，总分 77/100 [1]。建议重点复习栈和队列。",
            "provider": "local",
            "model": "gemma-4-e4b-it",
            "usage": {},
            "degraded": False,
            "fallback_to": None,
        }

    searched = {}

    def fake_search(query, course_id, k=5):
        searched.update(query=query, course_id=course_id, k=k)
        return [{"score": 0.81, "doc_id": "d1", "chunk_id": "c1", "title": "sort.pdf",
                 "chunk_index": 0, "text": "栈是后进先出的线性表", "course_id": course_id}]

    monkeypatch.setattr(qa, "chat", fake_chat)
    monkeypatch.setattr(qa.store, "search", fake_search)
    out = await qa.diagnose(FACTS, course_id=2898, question="")

    assert "栈和队列的基本特征" in searched["query"]
    assert searched["course_id"] == 2898
    assert captured["scene"] == "qa"
    system = captured["messages"][0]["content"]
    assert "成绩事实" in system and "77" in system and "栈和队列" in system
    assert "课件片段" in system and "sort.pdf" in system
    assert "[n]" not in system and "[1]" in system
    assert "不要编造薄弱点" in system
    assert "**" not in out["summary"] and "[1]" in out["summary"]
    assert out["provider"] == "local"
    assert len(out["course_citations"]) == 1
    assert out["course_citations"][0]["title"] == "sort.pdf"
    assert out["course_citations"][0]["index"] == 1
    assert out["retrieval"]["hits"] == 1


async def test_diagnosis_filters_low_score_courseware(monkeypatch):
    async def fake_chat(messages, **kw):
        return {"content": "建议先复盘错题，再回到课件复习。", "provider": "local",
                "model": "m", "usage": {}, "degraded": False, "fallback_to": None}

    def fake_search(query, course_id, k=5):
        return [{"score": 0.21, "doc_id": "d1", "chunk_id": "c1", "title": "sort.pdf",
                 "chunk_index": 0, "text": "不相关片段", "course_id": course_id}]

    monkeypatch.setattr(qa, "chat", fake_chat)
    monkeypatch.setattr(qa.store, "search", fake_search)
    out = await qa.diagnose(FACTS, course_id=2898)
    assert out["course_citations"] == []
    assert out["retrieval"]["top_score"] == 0.21
    assert out["retrieval"]["hits"] == 0


async def test_diagnosis_without_weak_skips_retrieval(monkeypatch):
    called = {"search": False}

    async def fake_chat(messages, **kw):
        # 没有课件片段时，模型即使误写 [1] 也会被清理
        return {"content": "这次整体掌握不错 [1]，可以继续巩固。", "provider": "local",
                "model": "m", "usage": {}, "degraded": False, "fallback_to": None}

    def fake_search(*args, **kwargs):
        called["search"] = True
        return []

    monkeypatch.setattr(qa, "chat", fake_chat)
    monkeypatch.setattr(qa.store, "search", fake_search)
    facts = {**FACTS, "score": 91, "score_rate_pct": 91, "weak_top3": []}
    out = await qa.diagnose(facts, course_id=2898)
    assert called["search"] is False
    assert out["course_citations"] == []
    assert "[1]" not in out["summary"]


async def test_diagnosis_survives_retrieval_failure(monkeypatch):
    async def fake_chat(messages, **kw):
        return {"content": "整体掌握尚可，建议重点复习薄弱题。", "provider": "local",
                "model": "m", "usage": {}, "degraded": False, "fallback_to": None}

    def fake_search(*args, **kwargs):
        raise RuntimeError("Ollama embed 500")

    monkeypatch.setattr(qa, "chat", fake_chat)
    monkeypatch.setattr(qa.store, "search", fake_search)
    out = await qa.diagnose(FACTS, course_id=2898)
    assert "薄弱题" in out["summary"]
    assert out["course_citations"] == []
    assert "retrieval_error" in out["retrieval"]


def test_diagnosis_query_uses_only_weak_topics():
    assert qa._diagnosis_query({"weak_top3": []}) == ""
    q = qa._diagnosis_query({"weak_top3": [{"subject_name": "二叉树遍历", "type": "简答"}]})
    assert "二叉树遍历" in q and "简答" in q


def test_diagnosis_query_prefers_focus_question():
    facts = {
        "weak_top3": [{"subject_name": "别的薄弱题", "type": "单选"}],
        "focus_question": {"subject_name": "稳定排序", "type": "单选"},
    }
    q = qa._diagnosis_query(facts, "为什么选错了")
    assert "稳定排序" in q and "为什么选错了" in q
    assert "别的薄弱题" not in q


async def test_diagnosis_focus_question_passes_answers_history_and_scope(monkeypatch):
    captured = {}
    searched = {}

    async def fake_chat(messages, **kw):
        captured["messages"] = messages
        captured.update(kw)
        return {
            "content": "你选的是不稳定的快速排序，稳定排序应选归并排序 [1]。",
            "provider": "local",
            "model": "gemma-4-e4b-it",
            "usage": {},
            "degraded": False,
            "fallback_to": None,
        }

    def fake_search(query, course_id, k=5, doc_ids=None):
        searched.update(query=query, course_id=course_id, k=k, doc_ids=doc_ids)
        return [{"score": 0.88, "doc_id": "d1", "chunk_id": "c1", "title": "sort.pdf",
                 "chunk_index": 0, "text": "归并排序是稳定排序", "course_id": course_id}]

    monkeypatch.setattr(qa, "chat", fake_chat)
    monkeypatch.setattr(qa.store, "search", fake_search)
    facts = {
        **FACTS,
        "focus_question": {
            "question_no": 5,
            "type": "单选",
            "subject_name": "下列排序算法中，属于稳定排序的是（ ）",
            "student_answer": "A",
            "right_answer": "D",
            "score": 0,
            "full_score": 5,
            "score_rate_pct": 0,
            "lost_score": 5,
            "teacher_comment": None,
        },
    }
    history = [
        {"role": "user", "content": "第 5 题我为什么错？"},
        {"role": "assistant", "content": "先看稳定排序的定义。"},
    ]
    out = await qa.diagnose(facts, course_id=2898, question="稳定排序是什么？",
                            history=history, doc_ids=["d1", "d2"])

    assert searched["doc_ids"] == ["d1", "d2"]
    assert "稳定排序" in searched["query"]
    system = captured["messages"][0]["content"]
    assert "focus_question" in system and "你的答案" in system and "正确答案" in system
    assert "不要硬编错误原因" in system
    # history 在 system 之后、当前问题之前
    assert captured["messages"][1]["content"] == "第 5 题我为什么错？"
    assert captured["messages"][2]["role"] == "assistant"
    assert captured["messages"][-1]["content"] == "稳定排序是什么？"
    assert captured["max_tokens"] == 600
    assert out["retrieval"]["doc_ids"] == ["d1", "d2"]
    assert out["summary"].startswith("你选的是不稳定的快速排序")
    assert len(out["course_citations"]) == 1