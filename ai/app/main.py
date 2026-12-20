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
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, field_validator

from .config import settings
from .embed import EmbedError, embed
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


@app.post("/v1/qa")
async def v1_qa(req: QARequest) -> dict[str, Any]:
    """「问小喵」RAG 问答：检索本课程课件 → 阈值拒答 → 带 [n] 引用 → 引用一致性校验。"""
    if not (req.question or "").strip():
        return {"code": 400, "msg": "question 不能为空", "data": None}
    try:
        data = await qa.answer(req.question.strip(), course_id=req.course_id,
                               history=[m.model_dump() for m in req.history])
    except LLMError as e:
        return {"code": 500, "msg": str(e), "data": None}
    except Exception as e:  # 向量库不可达等
        return {"code": 500, "msg": f"检索失败：{e}", "data": None}
    return {"code": 200, "msg": "ok", "data": data}


@app.post("/v1/score")
async def v1_score(req: ScoreRequest) -> dict[str, Any]:
    """主观题评分（rubric 结构化输出）。P3 接异步队列 + 教师复批。"""
    rubric_prompt = (
        "你是严谨的课程阅卷老师。请按以下维度给学生答案打分，并只输出 JSON：\n"
        '{"score": 数字, "dimensions": {"知识准确": 数字, "逻辑完整": 数字, "表达规范": 数字}, '
        '"comment": "评语", "suggestion": "改进建议"}\n'
        f"满分：{req.total_score} 分。\n"
        f"题目：{req.question}\n参考答案：{req.reference_answer}\n学生答案：{req.student_answer}"
    )
    try:
        result = await chat(
            [{"role": "system", "content": "你只输出合法 JSON，不要任何解释性文字。"},
             {"role": "user", "content": rubric_prompt}],
            temperature=0.0,
            max_tokens=800,
        )
    except LLMError as e:
        return {"code": 500, "msg": str(e), "data": None}

    try:
        parsed = _parse_score_json(result["content"])
        raw_score = float(parsed.get("score"))
    except Exception as e:
        logger.warning("v1_score 解析评分结果失败: %s raw=%r", e, (result.get("content") or "")[:300])
        return {"code": 500, "msg": "评分模型返回格式异常，请稍后重试", "data": None}

    # 分数兜底收敛到 [0, total_score]，不让模型越界分数落到调用方
    score = max(0.0, min(float(req.total_score), raw_score))
    score = int(score) if score == int(score) else round(score, 1)
    dims = parsed.get("dimensions") if isinstance(parsed.get("dimensions"), dict) else {}
    return {"code": 200, "msg": "ok", "data": {
        "raw": result["content"],
        "score": score,
        "dimensions": dims,
        "comment": str(parsed.get("comment") or "").strip(),
        "suggestion": str(parsed.get("suggestion") or "").strip(),
        "provider": result["provider"],
        "model": result["model"],
        "human_review_required": True,
    }}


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


@app.post("/v1/rag/search")
async def v1_rag_search(req: SearchRequest) -> dict[str, Any]:
    """调试用：只看检索结果，不调 LLM（验收 Recall@5 时用）。"""
    if not (req.query or "").strip():
        return {"code": 400, "msg": "query 不能为空", "data": None}
    try:
        hits = await asyncio.to_thread(store.search, req.query, req.course_id, req.k)
    except Exception as e:
        return {"code": 500, "msg": f"检索失败：{e}", "data": None}
    return {"code": 200, "msg": "ok", "data": {"query": req.query, "course_id": req.course_id, "hits": hits}}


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