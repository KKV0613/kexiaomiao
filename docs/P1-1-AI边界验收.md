# P1-1 AI 边界验收：/v1/score、/debug/net 收敛、真实断网降级、AI 宕机网关错误体

- 日期：2026-12-16
- 测试脚本：`docs/ai-p1.ps1`（测试先行，先红后绿）
- 结果：**PASS=40 FAIL=0**
- 全量回归：smoke / auth-check / auth-edge / rbac-matrix / course-paper-boundary / gateway-isolation / F2b / F2c（check/boundary/consistency）/ F3（check/boundary/fault）/ fault-java 全部 0 FAIL

## 1. 测试覆盖（40 项）

| 组 | 编号 | 验证点 |
|---|---|---|
| A 正常评分 | A1~A5（5） | 教师调用 `/v1/score` 返回 200 且含 raw/provider/model/human_review_required；`data.score` 为数值且 0≤score≤满分；`dimensions` 含 知识准确/逻辑完整/表达规范；comment/suggestion 非空；答“不知道”得分 0（≤满分一半） |
| B 入参校验 | B1~B11（11） | 空串学生答案 / 纯空白学生答案 / 缺 student_answer / 缺 question / 纯空白 question / total_score=0 / -5 / 101 / "abc" / question 超 2000 字 / 非法 JSON 体 → 全部 `HTTP 422 + {code:422,msg}` |
| C 权限与诊断端点 | C0~C5（6） | admin 可调、student 403、无 token 401；`/debug/net` 默认直连 404、经网关 admin 也 404、经网关无 token 401 |
| D 真实断网降级 | D0~D10（11） | 主实例正常 provider=cloud 非降级；备用实例(8001) 云端代理指向不可达端口 `127.0.0.1:9` → `/v1/qa` 仍 200、`provider=local-fallback`、`model=qwen3:4b`、`degraded=true`、正文 1141 字非 mock 非拒答且 citations=1；`DEBUG_ENDPOINTS_ENABLED=true` 时 `/debug/net` 200（开关有效）；空白 question 400；测试课件清理后无残留 |
| E AI 宕机兜底 | E0~E6（7） | 杀掉 8000 端口 AI 进程后：`/v1/score`、`/v1/qa`、`/api/ai/health` 经网关均为 `HTTP 503 + {code:503,msg:"AI 服务暂不可用，请稍后重试",data:null}`（HTTP 状态码与 code 一致、三字段齐全、无 Spring 默认错误体/堆栈）；重启后恢复 200 |

## 2. 红灯暴露的问题与修复

| # | 问题（红） | 修复（绿） |
|---|---|---|
| 1 | `/v1/score` 不校验入参：空串/纯空白、`total_score=0/-5/101`、超长题目都会送去调模型 | `ScoreRequest` 增加 `Field(max_length=2000/5000/5000)`、`total_score ge=1 le=100`，三个文本字段加去空白非空校验 → 统一 422 |
| 2 | `/v1/score` 只回 `raw` 字符串（模型还会包 ```` ```json ```` 代码块），调用方无法直接用 | 新增 `_parse_score_json()` 剥离代码块并提取 JSON；返回 `score`（收敛到 [0,满分]）、`dimensions`、`comment`、`suggestion`，保留 `raw`；解析失败返回 `code=500「评分模型返回格式异常，请稍后重试」` |
| 3 | `/debug/net` 无任何保护：直连 8000 就能看进程环境变量，经网关 admin/teacher 也能调 | 新增配置 `DEBUG_ENDPOINTS_ENABLED`（默认 `false`），关闭时返回 `HTTP 404 + {code:404,msg:"接口不存在",data:null}`；仅在排障时用环境变量临时打开 |
| 4 | AI 服务宕机时网关返回 Spring 默认错误体 `{timestamp,path,status,error,requestId}`（HTTP 500），与其他接口 `{code,msg,data}` 风格不一致 | 新增 `GatewayErrorHandler`（`ErrorWebExceptionHandler`, `@Order(-2)`）：`/api/ai/**` 不可用 → 503「AI 服务暂不可用，请稍后重试」；其他下游 → 503「服务暂不可用，请稍后重试」；404「接口不存在」；其余 4xx「请求无效」 |
| 5 | **真实断网降级不可用**：本机 `qwen3:4b` 是思考型模型，在 CPU 上 1024 token 要 171 秒且全被 `reasoning` 占满、`content` 为空；超过 `local_timeout=180` 后 `/v1/qa` 返回 500「云端失败…本地降级也失败：APITimeoutError」 | `llm.py` 对本机/降级档调用传 `extra_body={"reasoning_effort":"none"}`（Ollama OpenAI 兼容层支持：思考并入正文、不再单独占 reasoning 预算）；`local_timeout` 180→240（`.env` 增 `LOCAL_TIMEOUT=240`）。实测断网降级 116 秒返回 200，正文 1141 字并带 [1] 引用 |
| 6 | `qa.py` 引用校验误伤：回答里只要**包含**“课件中未涉及”子串就清空 citations，本地降级模型话多、顺带提到该词导致 citations=0 | 改为仅当回答**以拒答文本开头**才清空引用（`cleaned.strip().startswith("课件中未涉及")`） |
| 7 | `/v1/qa` 响应没有降级标记，调用方无法知道当前是本机模型兜底 | `qa.answer` 返回增加 `degraded` 布尔（拒答路径为 false） |

## 3. 实测数据（断网降级）

- 注入方式：另起一个 AI 实例（8001），`LLM_PROVIDER=cloud`、`LLM_PROXY=http://127.0.0.1:9`（连接拒绝=真实网络不可达）、`LLM_FALLBACK_LOCAL=true`，不修改主实例，不影响正常服务。
- 时间线：22:57:15 云端失败（重试 2 次后报 APIConnectionError）→ 降级本机 Ollama → 22:59:11 返回 200，约 **116 秒**。
- 返回：`provider=local-fallback`、`model=qwen3:4b`、`degraded=true`、`retrieval.refused=false`、`answer` 1141 字、`citations` 1 条。

## 4. 已知边界（不在 P1-1 范围、后续处理）

- `/v1/score` 接口本身可用性已验收，但**尚未接入交卷自动评分流程**（简答题交卷 `markStatus=0` 待判，自动评分属 F5 功能）。
- 本机 CPU 无 GPU，降级作答约 2 分钟（116 秒），属于“断网保可用”的兜底，质量与速度均弱于云端 `glm-4-flash`。
- `DEBUG_ENDPOINTS_ENABLED=true` 时 `/debug/net` 仍可直接被 8000 端口访问（排障临时用，生产保持默认关闭）。

## 5. 变更文件

- `ai/app/main.py`：`ScoreRequest` 校验、`_parse_score_json`、`/v1/score` 结构化返回、`/debug/net` 开关
- `ai/app/config.py`：`debug_endpoints_enabled`、`local_timeout` 默认 240
- `ai/app/llm.py`：本机模型 `extra_body={"reasoning_effort":"none"}`
- `ai/app/rag/qa.py`：`degraded` 字段、拒答清引用条件改 startswith
- `ai/.env`：`LOCAL_TIMEOUT=240`
- `backend/kxm-gateway/src/main/java/com/kexiaomiao/gateway/config/GatewayErrorHandler.java`（新增）
- `docs/ai-p1.ps1`（新增，40 项）