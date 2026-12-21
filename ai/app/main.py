from __future__ import annotations

import asyncio
import json
import logging
import re
import time
from typing import Any

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, StreamingResponse
from pydantic import BaseModel, Field, field_validator

from .config import settings
from .embed import EmbedError, embed
from .grading import RUBRIC_VERSION, _extract_score_json
from .grading import score_answer as reliable_score_answer
from .kb import ingest as kb_ingest
from .kb import parse as kb_parse
from .llm import LLMError, active_profile, chat
from .rag import indexer, qa, store

app = FastAPI(title="课小喵 AI 服务", version="0.2.0",
              description="RAG 问答（LangChain + Qdrant）/ AI 评分 / 知识库构建")

logger = logging.getLogger(__name__)
logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")

app.add_middleware(
    CORSMiddleware,
    allow_origin_regex=".*",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request: Request, exc: RequestValidationError) -> JSONResponse:
    """入参校验失败（缺字段 / 类型不对 / 非法 JSON）统一成 {code,msg,data}，
    与业务错误体保持一致，前端不用区分两套错误结构。HTTP 状态仍保留 422。"""
    parts: list[str] = []
    for err in exc.errors()[:3]:
        loc = ".".join(str(x) for x in err.get("loc", ()) if x != "body")
        parts.append(f"{loc}: {err.get('msg', '')}" if loc else str(err.get("msg", "")))
    return JSONResponse(status_code=422, content={
        "code": 422, "msg": "参数校验失败：" + "；".join(parts), "data": None,
    })


class Message(BaseModel):
    role: str = Field(default="user", description="system / user / assistant")
    content: str


class ChatRequest(BaseModel):
    messages: list[Message]
    temperature: float = 0.3
    max_tokens: int = 1024


class QARequest(BaseModel):
    question: str
    # 必填：不传课程号就会在全库检索，可能把别的课程的课件答出来（跨课程串答），所以不允许缺省
    course_id: int
    history: list[Message] = Field(default_factory=list)
    # 可选：学生自己勾选的课件范围（Qdrant metadata.doc_id）；为空表示整门课程全部课件
    doc_ids: list[str] = Field(default_factory=list)
    # true 时返回 SSE 流（meta → delta → done）；默认 false 保持原 JSON 响应兼容旧调用方
    stream: bool = False


class SuggestionRequest(BaseModel):
    """欢迎页推荐问题：根据所选参考课件的片段内容生成，doc_ids 为空表示整门课程。"""
    course_id: int = Field(gt=0)
    doc_ids: list[str] = Field(default_factory=list)
    count: int = Field(default=3, ge=1, le=5)


class DiagnosisRequest(BaseModel):
    """A4 学情诊断 / 错题追问：facts 由 Java 成绩服务按本人已发布考试计算好后传入，AI 只做解释。"""
    course_id: int = Field(gt=0)
    facts: dict[str, Any]
    question: str = ""
    history: list[Message] = Field(default_factory=list)
    doc_ids: list[str] = Field(default_factory=list)


class ScoreRequest(BaseModel):
    question: str = Field(max_length=2000)
    reference_answer: str = Field(max_length=5000)
    student_answer: str = Field(max_length=5000)
    total_score: int = Field(default=10, ge=1, le=100)

    @field_validator("question", "reference_answer", "student_answer")
    @classmethod
    def _non_blank(cls, v: str) -> str:
        v = (v or "").strip()
        if not v:
            raise ValueError("不能为空")
        return v


def _parse_score_json(raw: str) -> dict[str, Any]:
    """从模型输出里抠出 JSON 对象（兼容 ```json 代码块 / 前后带解释文字）。"""
    text = (raw or "").strip()
    if text.startswith("```"):
        text = re.sub(r"^```[a-zA-Z0-9_-]*\s*", "", text)
        text = re.sub(r"\s*```$", "", text)
    start, end = text.find("{"), text.rfind("}")
    if start == -1 or end <= start:
        raise ValueError("模型输出中未找到 JSON 对象")
    obj = json.loads(text[start:end + 1])
    if not isinstance(obj, dict):
        raise ValueError("模型输出 JSON 不是对象")
    return obj


@app.get("/health")
def health() -> dict[str, Any]:
    profile = active_profile()
    qa_profile = active_profile("qa")
    grading_profile = active_profile("grading")
    kb_points = None
    try:
        kb_points = store.count_points()
    except Exception as e:
        logger.warning("health: 统计 Qdrant 点数失败 %s", e)
        kb_points = "unreachable"
    return {
        "status": "UP",
        "service": settings.app_name,
        "provider": profile["provider"],
        "model": profile["model"],
        "base_url": profile["base_url"],
        "profiles": {
            "qa": {"provider": qa_profile["provider"], "model": qa_profile["model"], "base_url": qa_profile["base_url"]},
            "grading": {"provider": grading_profile["provider"], "model": grading_profile["model"], "base_url": grading_profile["base_url"]},
        },
        "fallbacks": {"cloud_to_local": settings.llm_fallback_local, "qa_to_cloud": settings.qa_fallback_cloud},
        "qdrant": settings.qdrant_url,
        "collection": settings.qdrant_collection,
        "kb_points": kb_points,
        "rag": {"top_k": settings.rag_top_k, "threshold": settings.rag_score_threshold,
                "chunk_size": settings.rag_chunk_size, "chunk_overlap": settings.rag_chunk_overlap},
    }


@app.get("/debug/net")
def debug_net() -> Any:
    """临时诊断：确认服务进程访问 Qdrant 的网络路径（含代理env）。
    默认关闭（DEBUG_ENDPOINTS_ENABLED=true 才开放），避免线上暴露环境变量与内网探测能力。"""
    if not settings.debug_endpoints_enabled:
        return JSONResponse(status_code=404, content={"code": 404, "msg": "接口不存在", "data": None})
    import os

    import httpx

    env = {k: v for k, v in os.environ.items() if "proxy" in k.lower()}
    out: dict[str, Any] = {"env": env, "target": settings.qdrant_url}
    for label, kw in (("trust_env_true", {}), ("trust_env_false", {"trust_env": False})):
        started = time.time()
        try:
            with httpx.Client(timeout=10, **kw) as c:
                r = c.get(settings.qdrant_url.rstrip("/") + "/collections")
                out[label] = {"status": r.status_code, "ms": int((time.time() - started) * 1000),
                              "body": r.text[:80]}
        except Exception as e:
            out[label] = {"error": f"{type(e).__name__}: {e}",
                          "ms": int((time.time() - started) * 1000)}
    return out


@app.post("/v1/chat")
async def v1_chat(req: ChatRequest) -> dict[str, Any]:
    started = time.time()
    try:
        result = await chat([m.model_dump() for m in req.messages],
                            temperature=req.temperature,
                            max_tokens=req.max_tokens)
    except LLMError as e:
        return {"code": 500, "msg": str(e), "data": None}
    result["latency_ms"] = int((time.time() - started) * 1000)
    return {"code": 200, "msg": "ok", "data": result}


def _sse(payload: dict[str, Any]) -> str:
    return f"data: {json.dumps(payload, ensure_ascii=False)}\n\n"


async def _qa_sse(req: QARequest):
    try:
        async for ev in qa.answer_stream(
            req.question.strip(), course_id=req.course_id,
            history=[m.model_dump() for m in req.history],
            doc_ids=req.doc_ids,
        ):
            yield _sse(ev)
    except asyncio.CancelledError:
        # 前端点“停止生成”/断开连接：直接结束流，不再继续写
        raise
    except LLMError as e:
        yield _sse({"type": "error", "message": str(e)})
    except Exception as e:  # 向量库不可达等
        yield _sse({"type": "error", "message": f"检索失败：{e}"})


@app.post("/v1/qa")
async def v1_qa(req: QARequest) -> Any:
    """「问小喵」RAG 问答：检索本课程课件 → 阈值拒答 → 带 [n] 引用 → 引用一致性校验。

    `stream=true` 时返回 text/event-stream（meta/delta/done/error），否则保持原 JSON 响应。
    """
    if not (req.question or "").strip():
        return {"code": 400, "msg": "question 不能为空", "data": None}
    if req.stream:
        return StreamingResponse(
            _qa_sse(req),
            media_type="text/event-stream",
            headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
        )
    try:
        data = await qa.answer(req.question.strip(), course_id=req.course_id,
                               history=[m.model_dump() for m in req.history],
                               doc_ids=req.doc_ids)
    except LLMError as e:
        return {"code": 500, "msg": str(e), "data": None}
    except Exception as e:  # 向量库不可达等
        return {"code": 500, "msg": f"检索失败：{e}", "data": None}
    return {"code": 200, "msg": "ok", "data": data}


@app.post("/v1/suggestions")
async def v1_suggestions(req: SuggestionRequest) -> dict[str, Any]:
    """根据所选参考课件的真实片段生成欢迎页推荐问题（学生/教师均可经网关调用）。"""
    try:
        data = await qa.generate_suggestions(req.course_id, req.doc_ids, req.count)
    except LLMError as e:
        return {"code": 500, "msg": str(e), "data": None}
    except Exception as e:
        logger.exception("v1_suggestions 推荐问题生成异常: %s", e)
        return {"code": 500, "msg": f"生成推荐问题失败：{type(e).__name__}: {str(e)[:160]}", "data": None}
    return {"code": 200, "msg": "ok", "data": data}


@app.post("/v1/diagnosis")
async def v1_diagnosis(req: DiagnosisRequest) -> dict[str, Any]:
    """A4 学情诊断（内部接口，由 kxm-score 调用，不走网关）：后端给事实，AI 做解释 + 课件依据。"""
    if not req.facts:
        return {"code": 400, "msg": "facts 不能为空", "data": None}
    try:
        data = await qa.diagnose(
            req.facts, req.course_id, req.question.strip(),
            history=[m.model_dump() for m in req.history],
            doc_ids=req.doc_ids,
        )
    except LLMError as e:
        return {"code": 500, "msg": str(e), "data": None}
    except Exception as e:
        logger.exception("v1_diagnosis 学情诊断异常: %s", e)
        return {"code": 500, "msg": f"诊断失败：{type(e).__name__}: {str(e)[:160]}", "data": None}
    return {"code": 200, "msg": "ok", "data": data}


@app.post("/v1/score")
async def v1_score(req: ScoreRequest) -> dict[str, Any]:
    """主观题可靠评分：无效答案拦截 + 踩点给分（证据引用）+ 结构化 JSON + 置信度/双评。"""
    profile = active_profile("grading")
    provider = str(profile.get("provider", ""))
    if provider == "mock":
        return {"code": 500, "msg": "AI 服务处于 mock 模式，未接入真实模型，无法评分", "data": None}
    double_check = bool(settings.score_double_check) and "local" not in provider
    if "local" in provider:
        double_check = bool(settings.score_local_double_check)
    try:
        data = await reliable_score_answer(
            req.question, req.reference_answer, req.student_answer, req.total_score,
            provider=provider, model=str(profile.get("model", "")), double_check=double_check,
        )
    except LLMError as e:
        return {"code": 500, "msg": str(e), "data": None}
    except Exception as e:
        logger.exception("v1_score 评分异常: %s", e)
        return {"code": 500, "msg": f"评分失败：{type(e).__name__}: {str(e)[:160]}", "data": None}
    data["rubric_version"] = RUBRIC_VERSION
    data["human_review_required"] = True
    return {"code": 200, "msg": "ok", "data": data}


class EmbedRequest(BaseModel):
    texts: list[str] = Field(min_length=1, max_length=64)


@app.post("/v1/embed")
async def v1_embed(req: EmbedRequest) -> dict[str, Any]:
    """向量化（本机 qwen3-embedding:4b）。返回向量维度和预览，避免整包刷屏。"""
    started = time.time()
    try:
        result = await embed(req.texts)
    except EmbedError as e:
        return {"code": 500, "msg": str(e), "data": None}
    return {"code": 200, "msg": "ok", "data": {
        "model": result["model"],
        "count": len(result["vectors"]),
        "dim": result["dim"],
        "preview": [round(v, 5) for v in (result["vectors"][0][:5] if result["vectors"] else [])],
        "latency_ms": int((time.time() - started) * 1000),
    }}


class IndexRequest(BaseModel):
    doc_id: str
    course_id: int | None = None
    title: str = ""
    text: str


@app.post("/v1/index")
async def v1_index(req: IndexRequest) -> dict[str, Any]:
    """课件向量化入口：切分 → 本机 embedding → 写 Qdrant（同 doc_id 重复索引幂等）。"""
    try:
        data = await asyncio.to_thread(indexer.index_document, req.model_dump())
    except ValueError as e:
        return {"code": 400, "msg": str(e), "data": None}
    except Exception as e:
        return {"code": 500, "msg": f"索引失败：{e}", "data": None}
    return {"code": 200, "msg": "ok", "data": data}


class SearchRequest(BaseModel):
    query: str
    course_id: int | None = None
    k: int = Field(default=5, ge=1, le=50)   # 越界（0 / 负数 / 过大）直接 422，别再传给 Qdrant 报原始错误
    doc_ids: list[str] = Field(default_factory=list)


@app.post("/v1/rag/search")
async def v1_rag_search(req: SearchRequest) -> dict[str, Any]:
    """调试用：只看检索结果，不调 LLM（验收 Recall@5 时用）。"""
    if not (req.query or "").strip():
        return {"code": 400, "msg": "query 不能为空", "data": None}
    try:
        if req.doc_ids:
            hits = await asyncio.to_thread(store.search, req.query, req.course_id, req.k, doc_ids=req.doc_ids)
        else:
            hits = await asyncio.to_thread(store.search, req.query, req.course_id, req.k)
    except Exception as e:
        return {"code": 500, "msg": f"检索失败：{e}", "data": None}
    return {"code": 200, "msg": "ok", "data": {"query": req.query, "course_id": req.course_id,
                                               "doc_ids": req.doc_ids, "hits": hits}}


@app.delete("/v1/index/{doc_id}")
async def v1_index_delete(doc_id: str) -> dict[str, Any]:
    try:
        await asyncio.to_thread(store.delete_document, doc_id)
    except Exception as e:
        return {"code": 500, "msg": f"删除失败：{e}", "data": None}
    return {"code": 200, "msg": "ok", "data": {"doc_id": doc_id, "deleted": True}}


class KbIngestRequest(BaseModel):
    """Java 侧（MQ 消费者）给的是 MinIO 预签名 URL，Python 不持有任何对象存储密钥。"""
    doc_id: str
    url: str
    course_id: int | None = None
    title: str = ""
    ext: str | None = None


@app.post("/v1/kb/ingest")
async def v1_kb_ingest(req: KbIngestRequest) -> dict[str, Any]:
    """课件入库：拉对象 → 解析（PDF/DOCX/PPTX）→ 切分 → 写 Qdrant，返回切片明细。"""
    if not (req.doc_id or "").strip():
        return {"code": 400, "msg": "doc_id 不能为空", "data": None}
    if not (req.url or "").strip():
        return {"code": 400, "msg": "url 不能为空", "data": None}
    started = time.time()
    try:
        data = await asyncio.to_thread(kb_ingest.ingest, req.model_dump())
    except kb_parse.ParseError as e:
        return {"code": 400, "msg": str(e), "data": None}
    except Exception as e:
        logger.exception("kb.ingest failed doc_id=%s", req.doc_id)
        return {"code": 500, "msg": f"入库失败：{e}", "data": None}
    data["latency_ms"] = int((time.time() - started) * 1000)
    return {"code": 200, "msg": "ok", "data": data}