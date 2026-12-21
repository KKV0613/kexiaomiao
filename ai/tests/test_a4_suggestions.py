"""A4 推荐问题（按所选参考课件内容生成）的单元测试。"""
from __future__ import annotations

from app.rag import qa


def test_clean_suggestion_lines_strips_numbering_and_dupes():
    raw = "1. 冒泡排序的时间复杂度是什么\n2、归并排序为什么稳定？\n- 冒泡排序的时间复杂度是什么\n**堆排序怎么建堆**\n4. 这一行明显超过四十五个汉字的限制所以应该被丢掉不应该作为推荐问题展示给同学们看才对呀对吧"
    out = qa._clean_suggestion_lines(raw, 3)
    assert out == ["冒泡排序的时间复杂度是什么？", "归并排序为什么稳定？", "堆排序怎么建堆？"]


def test_clean_suggestion_lines_accepts_json_array():
    out = qa._clean_suggestion_lines('["快速排序最坏复杂度是多少？", "希尔排序为什么不稳定？", "什么是稳定排序？"]', 3)
    assert out == ["快速排序最坏复杂度是多少？", "希尔排序为什么不稳定？", "什么是稳定排序？"]


async def test_generate_suggestions_uses_selected_docs_and_caches(monkeypatch):
    qa._SUGGESTION_CACHE.clear()
    calls = []

    def fake_sample(course_id, doc_ids, max_chunks, max_chars):
        calls.append(("sample", course_id, list(doc_ids or [])))
        return [
            {"doc_id": "d1", "title": "sort.pdf", "chunk_index": 0, "text": "冒泡排序是稳定的排序算法"},
            {"doc_id": "d2", "title": "stack.pptx", "chunk_index": 1, "text": "栈是一种后进先出的线性表"},
        ]

    async def fake_chat(messages, temperature=0.3, max_tokens=1024, scene=None):
        calls.append(("chat", scene))
        assert "sort.pdf" in messages[0]["content"] and "stack.pptx" in messages[0]["content"]
        return {"content": "1. 冒泡排序为什么是稳定的\n2. 栈和队列有什么区别\n3. 堆排序怎么调整堆", "provider": "mock", "model": "mock", "usage": {}}

    monkeypatch.setattr(qa.store, "sample_chunks", fake_sample)
    monkeypatch.setattr(qa, "chat", fake_chat)

    data = await qa.generate_suggestions(2898, ["d2", "d1"], 3)
    assert data["questions"] == ["冒泡排序为什么是稳定的？", "栈和队列有什么区别？", "堆排序怎么调整堆？"]
    assert data["sources"] == ["sort.pdf", "stack.pptx"]
    assert data["chunks"] == 2
    assert data["provider"] == "mock"

    again = await qa.generate_suggestions(2898, ["d1", "d2"], 3)
    assert again["cached"] is True
    assert again["questions"] == data["questions"]
    assert [c[0] for c in calls] == ["sample", "chat"]


async def test_generate_suggestions_without_chunks_skips_llm(monkeypatch):
    qa._SUGGESTION_CACHE.clear()
    called = []

    def fake_sample(course_id, doc_ids, max_chunks, max_chars):
        return []

    async def fake_chat(*args, **kwargs):
        called.append(1)
        return {"content": "不该被调用"}

    monkeypatch.setattr(qa.store, "sample_chunks", fake_sample)
    monkeypatch.setattr(qa, "chat", fake_chat)
    data = await qa.generate_suggestions(1, [], 3)
    assert data["questions"] == []
    assert called == []