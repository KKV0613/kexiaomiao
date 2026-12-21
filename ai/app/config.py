import os
from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict

# 内网地址必须绕过系统代理：httpx / qdrant-client 默认 trust_env=True，
# 命中系统代理后访问 192.168.100.128 会返回 502 并卡 10 秒（实测），
# 这里在进程启动时把内网段写进 NO_PROXY，一次解决所有 HTTP 客户端。
_NO_PROXY_HOSTS = "192.168.100.128,127.0.0.1,localhost,::1"
for _k in ("NO_PROXY", "no_proxy"):
    _v = os.environ.get(_k, "")
    os.environ[_k] = f"{_v},{_NO_PROXY_HOSTS}" if _v else _NO_PROXY_HOSTS


class Settings(BaseSettings):
    """所有可切换项都走环境变量，密钥不落库、不进代码。"""

    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "kexiaomiao-ai"
    # cloud | local | mock（默认/未指定场景时使用）
    llm_provider: str = "mock"

    # 分场景模型（2026-12-20 拍板）：空 = 跟随 llm_provider
    # 问小喵优先本机 LM Studio（快、课件不外发）；主观题评分保留云端 GLM（JSON/踩点更稳）
    qa_llm_provider: str = ""
    grading_llm_provider: str = ""
    # 问小喵本地失败时是否自动切云端兜底（前端会提示“已切换云端模型”）
    qa_fallback_cloud: bool = False

    # 云端（OpenAI 兼容协议）
    llm_base_url: str = "https://open.bigmodel.cn/api/paas/v4"
    llm_model: str = "glm-4-flash"
    llm_api_key: str = ""
    # 云端出网代理：config 顶部设了 NO_PROXY 后 httpx 不再读 Windows 系统代理，
    # 云端必须显式指定（本机 Clash 的 HTTP 端口，如 http://127.0.0.1:7897）；留空 = 直连
    llm_proxy: str = ""

    # 本地 Ollama（OpenAI 兼容端点）
    local_base_url: str = "http://127.0.0.1:11434/v1"
    local_model: str = "qwen3:4b"
    local_api_key: str = "ollama"
    # 云端失败时是否自动降级到本机 Ollama（混合部署的"可用性兜底"）
    llm_fallback_local: bool = False
    # 本机模型走 CPU，首次加载 + 生成耗时长，给足超时（云端仍用 request_timeout=60）
    # 实测 qwen3:4b 走 reasoning_effort=none 生成 1024 token 约 110~150s，留余量到 240s
    local_timeout: int = 240
    # 问小喵本地 QA 保护：可用物理内存低于阈值时跳过本地直接走云端（<=0 关闭检查）；
    # 本地问答单次超时单独收紧到 60s，避免本地卡住要等 240s 才兜底
    qa_local_min_free_mb: int = 10240
    qa_local_timeout: int = 60

    # ---- R5-4 · AI 评分可靠性 ----
    # 云端评分做二次复评（分差 >= max(1, 满分20%) 标 low confidence 交教师重点复核）
    score_double_check: bool = True
    # 本地降级模型（轻薄本 CPU）单次评分即可，避免一次批改等太久
    score_local_double_check: bool = False

    # 向量化：本机 Ollama 原生接口
    embed_base_url: str = "http://127.0.0.1:11434"
    embed_model: str = "qwen3-embedding:4b"
    embed_timeout: int = 120

    # 向量库与缓存（F3 启用）
    qdrant_url: str = "http://192.168.100.128:6333"
    redis_url: str = "redis://127.0.0.1:6379/0"

    # ---- F3 · RAG ----
    qdrant_collection: str = "kxm_kb"
    embed_dim: int = 2560            # qwen3-embedding:4b
    rag_top_k: int = 5
    rag_score_threshold: float = 0.45  # Top1 相似度低于该值 → 拒答「课件中未涉及」
    rag_chunk_size: int = 400          # 滑窗切分：块长（字符）
    rag_chunk_overlap: int = 80        # 滑窗切分：重叠（字符）
    rag_history_limit: int = 10

    request_timeout: int = 60

    # ---- F4 · 课件知识库 ----
    kb_max_bytes: int = 50 * 1024 * 1024   # 与 Java 侧上传上限保持一致
    kb_fetch_timeout: int = 120            # 预签名 URL 拉取超时（VM 内网，正常 < 1s）
    kb_min_chars: int = 20                 # 抽不出这么多个字符就判失败（扫描件/空壳）

    # 诊断端点（/debug/net 等）默认关闭，仅排障时通过环境变量 DEBUG_ENDPOINTS_ENABLED=true 临时打开
    debug_endpoints_enabled: bool = False


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()