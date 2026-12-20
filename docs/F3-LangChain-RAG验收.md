# F3 · LangChain + RAG 检索 验收

> 日期：2026-12-16　范围：Python AI 服务（`kexiaomiao/ai`）
> 验收口径（计划 §8）：20 题评测有 Recall@5；答案带 `[n]` 可回溯；跨课程不串答；无检索时明确"课件未涉及"。

## 1. 做了什么

| 文件 | 作用 |
|---|---|
| `ai/app/rag/splitter.py` | LangChain `RecursiveCharacterTextSplitter`，中文标点分隔符层级，滑窗 `chunk_size=400 / overlap=80` |
| `ai/app/rag/embeddings.py` | 把本机 Ollama `qwen3-embedding:4b` 包装成 LangChain `Embeddings`（`embed_documents / embed_query`） |
| `ai/app/rag/store.py` | `langchain-qdrant` 的 `QdrantVectorStore`：建集合（dim 2560 / COSINE）、按 `metadata.course_id` 过滤检索、uuid5 确定性点 ID、按 `doc_id` 删除 |
| `ai/app/rag/indexer.py` | `/v1/index` 落库流程：切分 → 向量化 → 写 Qdrant，同 `doc_id` 重复索引幂等（先删旧点再写） |
| `ai/app/rag/qa.py` | `/v1/qa`：按课程检索 → Top1 < 阈值 0.45 拒答 → 编号上下文 → LLM → 服务端引用一致性校验 → 多轮指代性追问改写 |
| `ai/app/llm.py` | 模型调用层从 httpx 手写改为 **langchain-openai `ChatOpenAI` + LCEL**（`model \| StrOutputParser()`），cloud / local / mock 三档与云端失败降级本机逻辑不变；每次调用用独立异步连接池并在 `finally` 显式关闭 |
| `ai/app/main.py` | `/v1/qa` 真接 RAG；`/v1/index` 真执行；新增 `POST /v1/rag/search`（只检索不调 LLM，评测/调试用）、`DELETE /v1/index/{doc_id}`；`/health` 增加 `collection / kb_points / rag` 字段 |
| `ai/app/config.py` | 新增 `qdrant_collection="kxm_kb" / embed_dim=2560 / rag_top_k=5 / rag_score_threshold=0.45 / rag_chunk_size=400 / rag_chunk_overlap=80 / local_timeout=180 / llm_proxy`；启动时把内网段写入 `NO_PROXY` |
| `ai/.env` | 新增 `LLM_PROXY=http://127.0.0.1:7897`（本机 Clash 混合端口）：云端出网显式走代理 |
| `ai/requirements.txt` | 增 `langchain-core 0.3.x / langchain-text-splitters 0.3.x / langchain-qdrant 0.2.x / langchain-openai 0.3.x / qdrant-client 1.12.1 / pytest / pytest-asyncio` |
| `ai/tests/test_f3_rag.py` | 17 个 pytest 用例（切分 / 写入 / 检索 / 隔离 / 拒答 / 引用 / 多轮 / 幂等） |
| `ai/tests/test_f3_langchain_llm.py` | 6 个 pytest 用例：L1 源码不再手写 HTTP 而用 langchain_openai；L2 两个 profile 都返回 ChatOpenAI；L3 云端真调用 provider=cloud；L4 云端失败降级 local-fallback；L5 连续调用不因连接池被关而失败；L6 云端连接池显式挂代理 |
| `ai/eval/f3_eval.py` | 20 题 Recall@5 评测脚本（10 篇数据库课件语料，course_id=9900，跑完自清理） |
| `docs/F3-check.ps1` | 21 项接口验收（经网关 `:8899/api/ai` 调用） |

### 数据流

```
POST /api/ai/v1/index  {doc_id, course_id, title, text}
   └─ splitter(400/80) → Ollama qwen3-embedding:4b (2560) → Qdrant collection kxm_kb
        payload: { page_content, metadata: {doc_id, course_id, title, chunk_index} }
        id: uuid5("kxm:kb:{doc_id}:{i}")

POST /api/ai/v1/qa  {question, course_id, history}
   ├─ 若为指代性追问（含"其中/它/这/上述…"或很短且以"呢/吗/吧"结尾）→ 用上一轮用户提问做改写查询
   ├─ Qdrant 过滤 metadata.course_id == course_id，top_k=5
   ├─ Top1 相似度 < 0.45 或无结果 → 直接返回"课件中未涉及相关内容…"，不调 LLM，citations=[]
   └─ 拼编号片段 [1]..[n] → LLM → 服务端 [n] 校验（越界编号删除）→ citations 逐条可回溯 {index, chunk_id, doc_id, title, chunk_index, score, text}
```

## 2. 验收结果（全部绿灯）

| 闸 | 脚本 | 结果 |
|---|---|---|
| 单元测试（TDD 红灯先行） | `cd ai; .\.venv\Scripts\python.exe -m pytest -q` | **23 passed**（RAG 17 + LangChain LLM 6），exit 0 |
| 接口验收 | `docs\F3-check.ps1` | **21 passed, 0 failed** |
| 20 题 Recall@5 评测 | `cd ai; .\.venv\Scripts\python.exe eval\f3_eval.py` | **Recall@5 = 20/20 = 100%**（线 85%）；Recall@1 也 = 20/20 |
| 全量回归 | `smoke / auth / F2b / F2c / F2c-boundary / F2c-consistency` | 15 / 22 / 19 / 21 / 38 / 12 全绿 |
| 边界与越权 | `docs\F3-boundary.ps1` | **33 passed, 0 failed**（修前 20/33；详见 `F3-边界与容灾验收.md`） |
| 依赖宕机容灾 | `docs\F3-fault.ps1` | **21 passed, 0 failed**（AI 进程 / Qdrant / Ollama 依次打挂并恢复） |

### 2.1 pytest 17 项

| 组 | 用例 | 断言要点 |
|---|---|---|
| A 切分 | A1–A3 | 长文本多 chunk、相邻 chunk 有重叠、块长 ≤ 400+60、短文本 1 块、空白返回空 |
| B 写入 | B1–B2 | 集合 dim=2560；索引后点 payload 带 `course_id / title` |
| C 隔离 | C1–C3 | 同课程命中；另一课程查不到本课文档；无文档课程返回空 |
| D 拒答 | D1–D2 | 无关问题 / 无文档课程 → `课件中未涉及`，**不调用 LLM**（monkeypatch 断言） |
| E 引用 | E1–E3 | 带 `[1]` 回溯到 chunk；越界 `[7][9][0]` 被清掉；prompt 含编号片段 |
| F 多轮 | F0–F1 | 完整问题不被历史污染（午饭问题仍拒答）；指代性追问被改写后命中，history 进 prompt |
| G 幂等 | G1–G2 | 重复索引点数不变；删除后点清空 |

### 2.1.1 LangChain LLM 6 项（`test_f3_langchain_llm.py`）

| 用例 | 锁定的事实 |
|---|---|
| L1 源码 | `llm.py` 引 `langchain_openai`、不含手写 HTTP 客户端字样、用了 LCEL 管道 |
| L2 构造 | `build_chat_model` 对 cloud / local 两个 profile 都返回 `ChatOpenAI` |
| L3 云端 | 真实 `llm.chat()` 返回 `provider=cloud`、内容非空、`degraded != true` |
| L4 降级 | monkeypatch `_invoke_cloud` 抛错 → `provider=local-fallback`、`degraded=true`、`degraded_reason` 含原因、内容非空 |
| L5 连续调用 | 同一进程里连续两次 `chat()` 都成功（回归：曾因误关共享连接池第二次即报 client has been closed） |
| L6 代理 | 配了 `LLM_PROXY` 时，云端异步连接池必须挂上代理路由（回归：NO_PROXY 让 httpx 不读系统代理 → 直连 bigmodel 超时） |

### 2.2 F3-check 21 项

| 组 | 通过数 | 关键输出 |
|---|---|---|
| A 健康/基线 | 3 | threshold=0.45 top_k=5 collection=kxm_kb baseline_points=0 |
| B 索引/检索 | 5 | 315 字课件 → chunks=2；同课 top=f3-check-txn score=0.637；跨课 hits=0；第二课程 top=f3-check-tree |
| C 幂等/删除 | 2 | 重复索引 chunks=2 不变；删除后 hits=0 |
| D RAG 问答 | 7 | D1 hits=2 score=0.637；D2 答案含 `[1]`；D3 引用 chunk=f3-check-txn#0；D5 午饭问题 score=0.165 拒答；D7 改写命中 0.590 |
| E 回归 | 3 | embedding 2560 维；云端 glm-4-flash 可用；清理后 points=0 |

### 2.3 20 题评测（`ai/eval/f3_eval_result.json`）

语料：10 篇「数据库系统」课件片段（事务/隔离级别/B+树/范式/封锁/日志/优化器/视图/关系代数/CAP）。
每题标注应命中文档，检索 top5 含应命中文档记命中。

- Recall@1 = 20/20 = 100%，Recall@5 = 20/20 = 100%
- 最低 top1 相似度 0.462（Q02「原子性指的是什么」），最高 0.783（Q05）
- 清理后 Qdrant 点数 = 0（不污染正式知识库）

## 3. 本轮查出并修掉的真问题

| # | 问题 | 现象 | 根因 | 修复 |
|---|---|---|---|---|
| 1 | **内网地址被系统代理拦成 502** | 服务进程访问 `192.168.100.128:6333` 返回 502，`/health` 卡 11.5s 报 `unreachable`；shell 里 curl 同一地址只要 7ms | httpx / qdrant-client 默认 `trust_env=True`，命中系统代理 | `config.py` 启动时把 `192.168.100.128,127.0.0.1,localhost,::1` 写入 `NO_PROXY`；`count_points` 用 `httpx.Client(trust_env=False)`；healthy 从 11.5s→2.9s |
| 2 | **多轮追问被误拒答** | 「其中持久性是什么意思」单独检索 0.36 < 0.45 → 明明有课件却答"课件中未涉及" | 追问句省略主语，向量语义不完整 | `qa._build_query`：仅指代性追问（含"其中/它/这/上述…"或很短且以"呢/吗/吧"结尾）时用上一轮用户提问拼接改写；完整问题不改写（实测无脑拼接会把"午饭吃什么"从 0.13 拉到 0.72 造成假命中，所以必须有门槛） |
| 3 | **Qdrant 点数不准** | 删除后 `collection.points_count` 仍显示旧值；`client.count(exact=True)` 偶发 14s 卡顿 | 近似计数 + 客户端连接状态 | `/health` 改用 httpx 直连 REST `/points/count {exact:true}`，5s 超时 |
| 4 | **pytest 退出时 0xC0000005 崩溃** | 用例全过，但进程退出码 `-1073741819`：faulthandler 栈指向 `asyncio/proactor_events.py __del__`（Garbage-collecting） | langchain-openai 的默认异步连接池是 `@lru_cache` 全局共享的 `_AsyncHttpxClientWrapper`，连接不关要等到解释器退出才 GC，在已关闭的 Proactor 循环上析构就崩 | 每次调用用 `openai.DefaultAsyncHttpxClient` 新建独立连接池传给 `ChatOpenAI(http_async_client=...)`，在 `_invoke` 的 `finally` 里 `await root_async_client.close()` 显式关（L5 锁住） |
| 5 | **switch 成 ChatOpenAI 后云端频繁 APIConnectionError** | 云端偶发/频发 `APIConnectionError: Connection error.`（真实 cause：`ConnectError: All connection attempts failed ← OSError [WinError 121] 信号灯超时时间已到`）；curl 走代理却 3/3 秒回 | `config.py` 设了 `NO_PROXY` 环境变量后，`urllib.getproxies()` 只返回 `{'no': ...}` 不再读 Windows 注册表系统代理（127.0.0.1:7897）→ httpx 变成直连 bigmodel，而本机直连不通 | `.env` 加 `LLM_PROXY=http://127.0.0.1:7897`，cloud profile 的 `DefaultAsyncHttpxClient(proxy=llm_proxy)` 显式走代理；SDK 层 `max_retries=2` 兜抖动（L6 锁住） |
| 6 | **误关共享连接池导致第二次调用必挂** | 先试过在 `finally` 里 `root_async_client.close()`，结果同一进程第二次 `chat()` 报 `Cannot send a request, as the client has been closed` | `ChatOpenAI` 默认连接池按 `(base_url, timeout)` 全局 `lru_cache`，多个实例共享同一个底层 client，关一次全体作废 | 同 #4：独立连接池后关的是本次调用自己的，不再影响别人 |

### 3.1 测试脚本自身修的问题（非产品 bug）

- `$d1 = $qa1.data` 覆盖了文档 ID 变量 `$D1`（PowerShell 变量名**不分大小写**）→ 删除请求变成 `DELETE /v1/index/` 405 → 文档 ID 变量统一改名 `$ID1 / $ID2`
- `/api/ai/health` 是平铺字段（无 `{code,data}` 包装），脚本原先多取了一层 `.data`
- 课件太短（316 字 < 400）只切出 1 块 → 拉长到 600+ 字验证多块切分
- curl 偶发不落盘 → `ReqJson` 没落盘时重试一次；DELETE 改走 `Invoke-RestMethod`

## 4. 临时状况记录（不影响验收）

- 环境连接两次短暂掉线，命令被中断；恢复后重跑全部脚本，结果以上表为准
- 云端 glm-4-flash 有一次 ConnectTimeout（网络瞬时抖动），服务自动降级到本机 `qwen3:4b`（`degraded=true`），稍后恢复；降级链路顺带被验证了一次
- **启动脚本改成"脱离控制台"启动**（`docs/start-all.ps1` 的 `Start-Detached`）：早先 java 服务挂在当前控制台，工具命令超时被强杀时 Ctrl+C 顺着控制台把 6 个服务一起打死（日志只剩 `^C`）。现在统一 WMI 拉起隐藏 powershell 再 `Start-Process -WindowStyle Hidden`，全量 stop → start → smoke 15/15 通过
- 建议把 pytest 以 `-p no:cacheprovider` 运行（无影响，仅避免缓存目录）

## 5. 没做 / 留给后续

- **F4**：MinIO 上传、`course_material / kb_document / kb_chunk / kb_task` 表、RocketMQ `kb.index`、PDF/PPTX 解析 → 调用本轮的 `/v1/index`
- `/v1/qa` 流式输出（SSE）未做，当前一次性返回
- 混合检索（BM25 + 向量 + RRF + Rerank）未做，当前纯向量
- 前端未动（F3 是后端能力）