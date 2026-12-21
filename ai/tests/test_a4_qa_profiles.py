"""A4 本地模型分场景（2026-12-20 拍板）的回归测试。

锁定四件事：
  1) 问小喵走本机 LM Studio，主观题评分保留云端 GLM；
  2) 本地问答失败时可反向切云端兜底，并返回 fallback_to=cloud；
  3) 问小喵回答做纯文本清洗（Markdown/LaTeX 定界符不外露）；
  4) qa.answer 调用 chat 时带上 scene="qa" 并把 fallback_to 透传给前端。
"""
from __future__ import annotations

from app import llm
from app.config import settings
from app.rag import qa


def test_qa_and_grading_use_separate_profiles():
    assert settings.qa_llm_provider == "local"
    assert settings.grading_llm_provider == "cloud"
    assert llm.active_profile("qa")["provider"] == "local"
    assert llm.active_profile("qa")["timeout"] == settings.qa_local_timeout
    assert settings.qa_local_timeout == 60
    assert settings.qa_local_min_free_mb == 10240
    assert llm.active_profile("grading")["provider"] == "cloud"
    assert llm.active_profile()["provider"] == settings.llm_provider


async def test_local_qa_failure_falls_back_to_cloud(monkeypatch):
    calls = []

    async def fake_invoke(profile, messages, temperature, max_tokens):
        calls.append(profile["provider"])
        if profile["provider"] == "local":
            raise llm.LLMError("本地 LM Studio 未启动")
        return {"content": "云端兜底回答", "provider": profile["provider"], "model": profile["model"], "usage": {}}

    monkeypatch.setattr(llm, "_available_memory_mb", lambda: 16000)
    monkeypatch.setattr(llm, "_invoke", fake_invoke)
    result = await llm.chat([{"role": "user", "content": "好"}], scene="qa")
    assert calls == ["local", "cloud-fallback"]
    assert result["provider"] == "cloud-fallback"
    assert result["degraded"] is True
    assert result["fallback_to"] == "cloud"
    assert "本地 LM Studio 未启动" in result["degraded_reason"]


async def test_low_memory_skips_local_and_falls_back_to_cloud(monkeypatch):
    calls = []

    async def fake_invoke(profile, messages, temperature, max_tokens):
        calls.append(profile["provider"])
        return {"content": "云端回答", "provider": profile["provider"], "model": profile["model"], "usage": {}}

    monkeypatch.setattr(llm, "_available_memory_mb", lambda: 6000)
    monkeypatch.setattr(llm, "_invoke", fake_invoke)
    result = await llm.chat([{"role": "user", "content": "好"}], scene="qa")
    assert calls == ["cloud-fallback"]  # 本地模型一次都不应尝试
    assert result["provider"] == "cloud-fallback"
    assert result["degraded"] is True
    assert result["fallback_to"] == "cloud"
    assert "内存" in result["degraded_reason"]


async def test_low_memory_stream_skips_local_and_falls_back_to_cloud(monkeypatch):
    calls = []

    async def fake_stream_once(profile, messages, temperature, max_tokens):
        calls.append(profile["provider"])
        yield {"type": "delta", "content": "云端"}
        yield {"type": "done", "content": "云端兜底", "provider": profile["provider"],
               "model": profile["model"], "usage": {}}

    monkeypatch.setattr(llm, "_available_memory_mb", lambda: 6000)
    monkeypatch.setattr(llm, "_stream_once", fake_stream_once)
    events = [ev async for ev in llm.stream_chat([{"role": "user", "content": "好"}], scene="qa")]
    assert calls == ["cloud-fallback"]
    assert events[-1]["provider"] == "cloud-fallback"
    assert events[-1]["degraded"] is True
    assert events[-1]["fallback_to"] == "cloud"
    assert "内存" in events[-1]["degraded_reason"]


def test_available_memory_reader_returns_value_or_none():
    value = llm._available_memory_mb()
    assert value is None or value > 0


def test_to_plain_text_strips_markdown_and_latex():
    raw = "**最坏与平均时间复杂度：** 均为 $O(n^2)$ [2]\n- `O(n)` 最好"
    plain = qa._to_plain_text(raw)
    assert "**" not in plain
    assert "$" not in plain
    assert "`" not in plain
    assert "O(n^2)" in plain
    assert "O(n) 最好" in plain


async def test_stream_chat_local_failure_falls_back_to_cloud(monkeypatch):
    monkeypatch.setattr(llm, "_available_memory_mb", lambda: 16000)

    async def fake_stream_once(profile, messages, temperature, max_tokens):
        if profile["provider"] == "local":
            raise llm.LLMError("本地未启动")
        yield {"type": "delta", "content": "云端"}
        yield {"type": "done", "content": "云端兜底", "provider": profile["provider"],
               "model": profile["model"], "usage": {}}

    monkeypatch.setattr(llm, "_stream_once", fake_stream_once)
    events = [ev async for ev in llm.stream_chat([{"role": "user", "content": "好"}], scene="qa")]
    assert [e["type"] for e in events] == ["delta", "done"]
    assert events[-1]["provider"] == "cloud-fallback"
    assert events[-1]["degraded"] is True
    assert events[-1]["fallback_to"] == "cloud"


def test_combined_citation_markers_are_split_and_validated():
    hits = [{"chunk_id": "c1"}, {"chunk_id": "c2"}, {"chunk_id": "c3"}]
    cleaned, kept = qa._validate_citations("复杂度为 O(n^2) [1, 2]，另见 [9]。", hits)
    assert "[1][2]" in cleaned
    assert "[9]" not in cleaned
    assert kept == [1, 2]


async def test_qa_passes_scene_and_returns_fallback_to(monkeypatch):
    captured = {}

    async def fake_chat(messages, **kw):
        captured.update(kw)
        return {
            "content": "**答案** 是 $O(n^2)$ [1]",
            "provider": "cloud-fallback",
            "model": "glm-4-flash",
            "usage": {},
            "degraded": True,
            "fallback_to": "cloud",
        }

    def fake_search(query, course_id, k=5):
        return [{"score": 0.9, "doc_id": "d1", "chunk_id": "c1", "title": "t", "page": 1,
                 "text": "冒泡排序最坏时间复杂度 O(n^2)", "course_id": course_id}]

    monkeypatch.setattr(qa, "chat", fake_chat)
    monkeypatch.setattr(qa.store, "search", fake_search)
    out = await qa.answer("冒泡排序时间复杂度", course_id=2898, history=[])
    assert captured["scene"] == "qa"
    assert out["fallback_to"] == "cloud"
    assert out["degraded"] is True
    assert "**" not in out["answer"] and "$" not in out["answer"]
    assert "O(n^2)" in out["answer"]


async def test_qa_passes_selected_doc_ids_to_retrieval(monkeypatch):
    searched = {}

    async def fake_chat(messages, **kw):
        return {"content": "归并排序是稳定的 [1]", "provider": "local", "model": "m",
                "usage": {}, "degraded": False, "fallback_to": None}

    def fake_search(query, course_id, k=5, doc_ids=None):
        searched.update(course_id=course_id, doc_ids=doc_ids)
        return [{"score": 0.9, "doc_id": "d1", "chunk_id": "c1", "title": "sort.pdf",
                 "chunk_index": 0, "text": "归并排序稳定", "course_id": course_id}]

    monkeypatch.setattr(qa, "chat", fake_chat)
    monkeypatch.setattr(qa.store, "search", fake_search)
    out = await qa.answer("归并排序稳定吗", course_id=2898, history=[], doc_ids=["d1", "d2"])
    assert searched["course_id"] == 2898
    assert searched["doc_ids"] == ["d1", "d2"]
    assert out["retrieval"]["doc_ids"] == ["d1", "d2"]