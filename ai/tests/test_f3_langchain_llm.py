"""F3 · 把 llm.py 的 httpx 手写调用换成 LangChain（ChatOpenAI + LCEL）的红灯测试。

背景：论文/开题写的是「基于 LangChain 的 RAG」，此前 llm.py 仍是 httpx 手写
OpenAI 兼容协议。这里先写测试锁定三件事：
  1) 模型构造走 langchain_openai.ChatOpenAI（cloud 与 local 两个 profile 都是）；
  2) 真实云端调用返回 provider=cloud、content 非空；
  3) 云端失败仍自动降级本机 Ollama（degraded=true，provider=local-fallback）。
"""
from __future__ import annotations

import inspect

from app import llm
from app.config import settings


def test_L1_source_uses_langchain_not_httpx():
    src = inspect.getsource(llm)
    assert "langchain_openai" in src, "llm.py 应使用 langchain_openai.ChatOpenAI"
    assert "httpx" not in src, "llm.py 不应再有 httpx 手写调用"
    assert "StrOutputParser" in src or "|" in src, "应使用 LCEL 管道"


def test_L2_build_chat_model_returns_chatopenai_for_both_profiles():
    from langchain_openai import ChatOpenAI

    cloud = llm.build_chat_model(llm.active_profile())
    assert isinstance(cloud, ChatOpenAI)
    local = llm.build_chat_model({
        "provider": "local",
        "base_url": settings.local_base_url,
        "model": settings.local_model,
        "api_key": settings.local_api_key,
    })
    assert isinstance(local, ChatOpenAI)


async def test_L3_cloud_call_returns_provider_cloud():
    result = await llm.chat([{"role": "user", "content": "用一句话解释什么是数据库事务"}], max_tokens=64)
    assert result["provider"] == "cloud"
    assert result["content"].strip()
    assert result.get("degraded") is not True


async def test_L4_cloud_failure_falls_back_to_local(monkeypatch):
    async def boom(*a, **k):
        raise llm.LLMError("模拟云端不可达")

    monkeypatch.setattr(llm, "_invoke_cloud", boom)
    result = await llm.chat([{"role": "user", "content": "回答一个字：好"}], max_tokens=8)
    assert result["provider"] == "local-fallback"
    assert result["degraded"] is True
    assert "模拟云端不可达" in result.get("degraded_reason", "")
    assert result["content"].strip()


async def test_L5_consecutive_calls_still_work():
    """回归：早先误关了 langchain-openai 的全局共享连接池，进程内第二次调用就报
    "client has been closed"；现在每次调用用独立连接池并自关，连续调用必须都成功。"""
    for _ in range(2):
        result = await llm.chat([{"role": "user", "content": "回答一个字：好"}], max_tokens=8)
        assert result["provider"] == "cloud"
        assert result.get("degraded") is not True


def test_L6_cloud_client_uses_explicit_proxy():
    """回归：config 顶部设置了 NO_PROXY 环境变量后，httpx 的 trust_env 不再读 Windows 系统代理，
    云端会变成直连 bigmodel（本机直连不通 → WinError 121）。所以云端连接池必须显式带上 LLM_PROXY。"""
    assert settings.llm_proxy, "云端需要在 .env 配置 LLM_PROXY（如 http://127.0.0.1:7897）"
    m = llm.build_chat_model(llm.active_profile())
    assert getattr(m.http_async_client, "_mounts", {}), "配置了 LLM_PROXY 时，异步连接池应挂载代理路由"