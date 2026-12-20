"""F3 · LangChain + RAG 检索 的红灯测试（先写测试 → 再写实现 → 再跑绿）。

覆盖：
  A 切分器（LongChain text-splitter，滑窗 overlap）
  B Qdrant 集合与写入（payload 含 course_id）
  C 检索（按 course_id 过滤；跨课程不串答）
  D 低分拒答（不调 LLM 直接答"课件中未涉及"）
  E 引用校验（[n] 可回溯；越界引用号被清洗）
  F 多轮（history 进 prompt）
  G 重复索引幂等
"""
from __future__ import annotations

import pytest

from app.config import settings
from app.rag import indexer, qa, splitter, store

DOC_A = (
    "数据库事务是指作为单个逻辑工作单元执行的一系列操作。事务具有四个特性：原子性、一致性、隔离性、持久性，简称 ACID。\n"
    "原子性指事务中的操作要么全部完成，要么全部不做。一致性指事务执行前后数据库都处于一致状态。\n"
    "隔离性指并发执行的事务之间互不干扰。持久性指事务一旦提交，对数据库的修改就是永久的。"
)

DOC_B = (
    "二叉树是一种树形结构，每个结点最多有两个子结点。满二叉树每一层的结点数都是最大结点数。\n"
    "完全二叉树只有最后一层可能不满，且最后一层的结点都集中在左侧。二叉搜索树左子树小于根，右子树大于根。"
)

DOC_C = (
    "TCP 是面向连接的可靠传输协议，提供三次握手建立连接、四次挥手释放连接。\n"
    "UDP 是无连接的不可靠传输协议，首部只有 8 个字节。TCP 首部最少 20 个字节。"
)

TEST_COURSE = 9901      # 事务 / 数据库
TEST_COURSE_2 = 9902    # 二叉树
TEST_COURSE_3 = 9903    # 网络
TEST_DOCS = ["f3-test-txn", "f3-test-tree", "f3-test-net"]


# ---------------------------------------------------------------- A 切分器
def test_A1_split_long_text_into_multiple_chunks_with_overlap():
    text = "".join(f"第{i}条：这是用于测试切分器的中文句子，内容编号{i}。" for i in range(60))
    chunks = splitter.split_text(text)
    assert len(chunks) >= 3
    assert all(c.strip() for c in chunks)
    assert max(len(c) for c in chunks) <= settings.rag_chunk_size + 60
    overlap_found = any(chunks[i][-20:] in chunks[i + 1] for i in range(len(chunks) - 1))
    assert overlap_found, "相邻 chunk 之间应有滑窗重叠"


def test_A2_split_short_text_returns_single_chunk():
    assert splitter.split_text("这是一段很短的文字。") == ["这是一段很短的文字。"]


def test_A3_split_blank_text_returns_empty():
    assert splitter.split_text("   \n\t  ") == []


# ---------------------------------------------------------------- B Qdrant 写入
def test_B1_collection_created_with_2560_dim_and_cosine():
    client = store.get_client()
    store.ensure_collection(client)
    info = client.get_collection(settings.qdrant_collection)
    vec = info.config.params.vectors
    size = vec.size if hasattr(vec, "size") else list(vec.values())[0].size
    assert size == 2560, f"qwen3-embedding:4b 维度应为 2560，实际 {size}"


def test_B2_index_document_writes_points_with_course_id():
    res = indexer.index_document(
        {"doc_id": TEST_DOCS[0], "course_id": TEST_COURSE, "title": "数据库事务", "text": DOC_A}
    )
    assert res["chunks"] >= 1
    assert res["course_id"] == TEST_COURSE
    pts = store.list_document_points(TEST_DOCS[0])
    assert len(pts) == res["chunks"]
    for p in pts:
        assert str(p["course_id"]) == str(TEST_COURSE)
        assert p["title"] == "数据库事务"


# ---------------------------------------------------------------- C 检索与隔离
def test_C1_retrieve_returns_own_course_chunks():
    hits = store.search("数据库事务的 ACID 四个特性是什么", course_id=TEST_COURSE, k=5)
    assert hits, "同课程检索应有结果"
    assert hits[0]["doc_id"] == TEST_DOCS[0]
    assert hits[0]["score"] > 0.3
    assert "ACID" in hits[0]["text"]


def test_C2_cross_course_not_leaking():
    indexer.index_document(
        {"doc_id": TEST_DOCS[1], "course_id": TEST_COURSE_2, "title": "二叉树", "text": DOC_B}
    )
    hits = store.search("二叉树完全二叉树二叉搜索树", course_id=TEST_COURSE_2, k=5)
    assert hits and hits[0]["doc_id"] == TEST_DOCS[1]
    # 在课程 1 里问二叉树：不能把课程 2 的文档检出来
    hits_other = store.search("二叉树完全二叉树二叉搜索树", course_id=TEST_COURSE, k=5)
    assert all(h["doc_id"] != TEST_DOCS[1] for h in hits_other)


def test_C3_course_without_docs_returns_empty():
    hits = store.search("数据库事务 ACID", course_id=987654, k=5)
    assert hits == []


# ---------------------------------------------------------------- D 低分拒答
async def test_D1_low_score_refuses_without_calling_llm(monkeypatch):
    async def boom(*a, **k):
        raise AssertionError("低分拒答时不应调用 LLM")

    monkeypatch.setattr(qa, "chat", boom)
    out = await qa.answer("今天午饭吃什么比较好呢", course_id=TEST_COURSE, history=[])
    assert "课件中未涉及" in out["answer"]
    assert out["citations"] == []
    assert out["retrieval"]["refused"] is True


async def test_D2_course_without_docs_refuses(monkeypatch):
    async def boom(*a, **k):
        raise AssertionError("无检索结果时不应调用 LLM")

    monkeypatch.setattr(qa, "chat", boom)
    out = await qa.answer("数据库事务是什么", course_id=987654, history=[])
    assert "课件中未涉及" in out["answer"]
    assert out["retrieval"]["hits"] == 0
    assert out["retrieval"]["refused"] is True


# ---------------------------------------------------------------- E 引用校验
async def test_E1_answer_with_citation_is_traceable(monkeypatch):
    async def fake_chat(messages, **kw):
        return {"content": "事务具有原子性、一致性、隔离性、持久性 [1]。",
                "provider": "stub", "model": "stub", "usage": {"total_tokens": 12}}

    monkeypatch.setattr(qa, "chat", fake_chat)
    out = await qa.answer("数据库事务的 ACID 四个特性是什么", course_id=TEST_COURSE, history=[])
    assert "[1]" in out["answer"]
    assert len(out["citations"]) == 1
    c = out["citations"][0]
    assert c["index"] == 1
    assert c["doc_id"] == TEST_DOCS[0]
    assert c["chunk_id"]
    assert c["text"]
    assert out["retrieval"]["refused"] is False
    assert out["retrieval_ready"] is True


async def test_E2_out_of_range_citation_markers_are_stripped(monkeypatch):
    async def fake_chat(messages, **kw):
        return {"content": "事务有四大特性 [1]，另外参考了 [7] 和 [0]，还有 [9]。",
                "provider": "stub", "model": "stub", "usage": {"total_tokens": 12}}

    monkeypatch.setattr(qa, "chat", fake_chat)
    out = await qa.answer("数据库事务的 ACID 四个特性是什么", course_id=TEST_COURSE, history=[])
    assert "[1]" in out["answer"]
    assert "[7]" not in out["answer"]
    assert "[9]" not in out["answer"]
    assert "[0]" not in out["answer"]


async def test_E3_prompt_contains_numbered_context(monkeypatch):
    captured = {}

    async def fake_chat(messages, **kw):
        captured["messages"] = messages
        return {"content": "事务具有 ACID 特性 [1]。", "provider": "stub", "model": "stub", "usage": {}}

    monkeypatch.setattr(qa, "chat", fake_chat)
    await qa.answer("数据库事务的 ACID 四个特性是什么", course_id=TEST_COURSE, history=[])
    sys_msg = captured["messages"][0]["content"]
    assert "[1]" in sys_msg and "ACID" in sys_msg
    assert "课件中未涉及" in sys_msg


# ---------------------------------------------------------------- F 多轮
async def test_F0_followup_needs_no_rewrite_when_self_contained(monkeypatch):
    """自带主语的完整问题不该被上一轮污染（防止无关问题借历史误命中）。"""
    async def boom(*a, **k):
        raise AssertionError("午饭问题与课程无关，应直接拒答，不应调 LLM")

    monkeypatch.setattr(qa, "chat", boom)
    history = [
        {"role": "user", "content": "数据库事务有哪四个特性？"},
        {"role": "assistant", "content": "原子性、一致性、隔离性、持久性。"},
    ]
    out = await qa.answer("今天午饭吃什么比较好呢", course_id=TEST_COURSE, history=history)
    assert "课件中未涉及" in out["answer"]
    assert out["retrieval"]["refused"] is True
    assert out["retrieval"]["rewritten_query"] is None


async def test_F1_history_is_passed_to_llm(monkeypatch):
    captured = {}

    async def fake_chat(messages, **kw):
        captured["messages"] = messages
        return {"content": "事务的持久性指提交后修改是永久的 [1]。", "provider": "stub", "model": "stub", "usage": {}}

    monkeypatch.setattr(qa, "chat", fake_chat)
    history = [
        {"role": "user", "content": "数据库事务有哪四个特性？"},
        {"role": "assistant", "content": "原子性、一致性、隔离性、持久性。"},
    ]
    out = await qa.answer("其中持久性是什么意思", course_id=TEST_COURSE, history=history)
    assert out["retrieval"]["refused"] is False, "指代性追问应结合上一轮改写检索，而不是拒答"
    assert out["retrieval"]["rewritten_query"] and "数据库事务" in out["retrieval"]["rewritten_query"]
    msgs = captured["messages"]
    roles = [m["role"] for m in msgs]
    assert "user" in roles and "assistant" in roles
    assert any("持久性是什么意思" in m["content"] for m in msgs)
    assert msgs[-1]["role"] == "user"


# ---------------------------------------------------------------- G 幂等
def test_G1_reindex_same_doc_does_not_duplicate():
    n1 = len(store.list_document_points(TEST_DOCS[0]))
    indexer.index_document(
        {"doc_id": TEST_DOCS[0], "course_id": TEST_COURSE, "title": "数据库事务", "text": DOC_A}
    )
    n2 = len(store.list_document_points(TEST_DOCS[0]))
    assert n1 == n2


def test_G2_delete_document_removes_points():
    indexer.index_document(
        {"doc_id": TEST_DOCS[2], "course_id": TEST_COURSE_3, "title": "TCP 与 UDP", "text": DOC_C}
    )
    assert len(store.list_document_points(TEST_DOCS[2])) >= 1
    store.delete_document(TEST_DOCS[2])
    assert store.list_document_points(TEST_DOCS[2]) == []


@pytest.fixture(scope="session", autouse=True)
def _cleanup_test_docs():
    yield
    client = store.get_client()
    for d in TEST_DOCS:
        try:
            store.delete_document(d)
        except Exception:
            pass