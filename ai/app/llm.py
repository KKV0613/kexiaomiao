"""模型适配层：一个开关在 cloud / local / mock 三档之间切换。

- cloud：云端 OpenAI 兼容协议（默认智谱 GLM-4-Flash），走 LangChain 的 ChatOpenAI
- local：本机 Ollama 的 OpenAI 兼容端点（127.0.0.1:11434/v1），同一个 ChatOpenAI 只换 base_url
- mock ：不联网，保证骨架、联调与冒烟测试随时可跑

对应开题报告"混合部署方案"：开发调试走云端保体验，断网/降级走本地保可用。
F3 起不再手写 HTTP 客户端调 OpenAI 协议，统一用 langchain-openai 的 ChatOpenAI +
LCEL 管道（model | StrOutputParser）。
"""
from __future__ import annotations

import logging
from typing import Any

from langchain_core.output_parsers import StrOutputParser
from langchain_openai import ChatOpenAI
from openai import DefaultAsyncHttpxClient

from .config import settings

logger = logging.getLogger(__name__)


class LLMError(Exception):
    pass


def active_profile() -> dict[str, Any]:
    if settings.llm_provider == "local":
        return {
            "provider": "local",
            "base_url": settings.local_base_url,
            "model": settings.local_model,
            "api_key": settings.local_api_key,
        }
    if settings.llm_provider == "cloud":
        return {
            "provider": "cloud",
            "base_url": settings.llm_base_url,
            "model": settings.llm_model,
            "api_key": settings.llm_api_key,
        }
    return {"provider": "mock", "base_url": "", "model": "mock", "api_key": ""}


def _mock_answer(messages: list[dict[str, str]]) -> str:
    question = ""
    for m in reversed(messages):
        if m.get("role") == "user":
            question = m.get("content", "")
            break
    return (
        "【mock 模式】链路已打通，暂未接入真实模型。\n"
        f"收到的问题：{question[:200]}\n"
        "把 LLM_PROVIDER 改成 cloud（并配置 LLM_API_KEY）或 local（本机 Ollama）即可返回真实答案。"
    )


def build_chat_model(profile: dict[str, Any], temperature: float = 0.3,
                     max_tokens: int = 1024) -> ChatOpenAI:
    """按 profile 造一个 LangChain ChatOpenAI（cloud 与 local 都是 OpenAI 兼容协议）。

    每次新建一个独立异步连接池传给 ChatOpenAI：langchain-openai 默认的连接池是
    lru_cache 全局共享的——不能关（关掉会把后续所有调用一起弄坏），不关又会把连接
    留到进程退出时才被 GC，在 Windows 上于已关闭的事件循环里析构会触发 0xC0000005。
    独立连接池由 _invoke 的 finally 显式关闭，两边都不得罪。
    """
    timeout = settings.local_timeout if str(profile.get("provider", "")).startswith("local") else settings.request_timeout
    # 云端走系统代理（Clash 127.0.0.1:7897）偶发 WinError 121 连接超时，SDK 层重试 2 次兜住抖动
    retries = 2 if profile.get("provider") == "cloud" else 0
    # 云端显式走 LLM_PROXY：config 顶部设了 NO_PROXY 后，连接池不再读 Windows 系统代理，
    # 不指定 proxy 会直连 bigmodel（本机直连不通）。本地 Ollama 在 NO_PROXY 名单里，直连即可。
    client_kwargs: dict[str, Any] = {"timeout": timeout}
    if profile.get("provider") == "cloud" and settings.llm_proxy:
        client_kwargs["proxy"] = settings.llm_proxy
    async_client = DefaultAsyncHttpxClient(**client_kwargs)
    extra_body: dict[str, Any] | None = None
    if not str(profile.get("provider", "")).startswith("cloud") and profile.get("base_url"):
        # 本机模型（Ollama 的 qwen3:4b / LM Studio 的 gemma-4-e4b-it、deepseek-r1 等）多为思考型模型：
        # 默认会先长篇“思考”(reasoning) 再出正文，既慢又可能把 max_tokens 耗光导致正文为空。
        # 实测 Ollama 与 LM Studio(127.0.0.1:1234) 的 OpenAI 兼容层都支持 reasoning_effort=none 关闭思考。
        extra_body = {"reasoning_effort": "none"}
    return ChatOpenAI(
        model=profile["model"],
        base_url=profile["base_url"].rstrip("/"),
        api_key=profile["api_key"] or "not-needed",
        temperature=temperature,
        max_tokens=max_tokens,
        timeout=timeout,
        max_retries=retries,
        http_async_client=async_client,
        extra_body=extra_body,
    )


def _to_lc_messages(messages: list[dict[str, str]]) -> list[tuple[str, str]]:
    out: list[tuple[str, str]] = []
    for m in messages:
        role = m.get("role", "user")
        if role == "system":
            out.append(("system", m.get("content", "")))
        elif role == "assistant":
            out.append(("assistant", m.get("content", "")))
        else:
            out.append(("human", m.get("content", "")))
    return out


async def _invoke(profile: dict[str, Any], messages: list[dict[str, str]],
                  temperature: float, max_tokens: int) -> dict[str, Any]:
    """LCEL：ChatOpenAI | StrOutputParser。"""
    model = build_chat_model(profile, temperature=temperature, max_tokens=max_tokens)
    try:
        chain = model | StrOutputParser()
        content = await chain.ainvoke(_to_lc_messages(messages))
    except Exception as e:  # langchain / openai / 网络层异常统一转 LLMError
        raise LLMError(f"模型服务不可达：{type(e).__name__}: {str(e)[:200]}") from e
    finally:
        # 每次调用后显式关闭异步连接池。否则连接对象要等 GC 才释放，
        # Windows 上 Proactor 传输对象会在已关闭的事件循环上 __del__ → 进程退出 0xC0000005
        client = getattr(model, "root_async_client", None)
        if client is not None:
            try:
                await client.close()
            except Exception:
                pass

    return {
        "content": content,
        "model": profile["model"],
        "provider": profile["provider"],
        "usage": {},
    }


async def _invoke_cloud(messages: list[dict[str, str]], temperature: float,
                        max_tokens: int) -> dict[str, Any]:
    return await _invoke(active_profile(), messages, temperature, max_tokens)


async def chat(messages: list[dict[str, str]],
               temperature: float = 0.3,
               max_tokens: int = 1024) -> dict[str, Any]:
    profile = active_profile()
    if profile["provider"] == "mock":
        return {
            "content": _mock_answer(messages),
            "model": "mock",
            "provider": "mock",
            "usage": {"prompt_tokens": 0, "completion_tokens": 0},
        }

    if profile["provider"] == "cloud" and not profile["api_key"]:
        raise LLMError("cloud 模式缺少 LLM_API_KEY，请配置后重试，或改用 local / mock")

    try:
        return await _invoke_cloud(messages, temperature, max_tokens)
    except LLMError as e:
        # 云端不可用（断网 / 欠费 / 限流）时降级到本机 Ollama，保证服务不整体挂掉
        if profile["provider"] == "cloud" and settings.llm_fallback_local:
            logger.warning("cloud 调用失败，降级到本地 ollama：%s", e)
            local = {
                "provider": "local-fallback",
                "base_url": settings.local_base_url,
                "model": settings.local_model,
                "api_key": settings.local_api_key,
            }
            try:
                result = await _invoke(local, messages, temperature, max_tokens)
            except LLMError as e2:
                raise LLMError(f"云端失败（{e}），本地降级也失败（{e2}）") from e2
            result["degraded"] = True
            result["degraded_reason"] = str(e)[:200]
            return result
        raise