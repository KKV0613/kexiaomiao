"""F3 · LangChain + RAG 检索模块。

- splitter.py   langchain-text-splitters 的切分器（滑窗 + 中文标点层级）
- embeddings.py langchain-core Embeddings 适配本机 Ollama qwen3-embedding:4b
- store.py      Qdrant 集合/写入/检索（langchain-qdrant 的 QdrantVectorStore，payload 带 course_id）
- indexer.py    /v1/index 的落库流程（切分 → 向量化 → 写 Qdrant，幂等）
- qa.py         /v1/qa 的检索增强问答（过滤 course_id → 阈值拒答 → 带 [n] 引用 → 引用一致性校验）
"""