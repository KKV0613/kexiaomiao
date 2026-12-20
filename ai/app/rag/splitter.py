"""课件文本切分：LangChain RecursiveCharacterTextSplitter + 中文标点分隔 + 滑窗 overlap。"""
from __future__ import annotations

from langchain_text_splitters import RecursiveCharacterTextSplitter

from ..config import settings

# 中文优先的分隔符层级：先按段落，再按句号/问号/叹号/分号，最后退到逗号与空格
_SEPARATORS = ["\n\n", "\n", "。", "！", "？", "；", "，", ". ", " ", ""]


def split_text(text: str, chunk_size: int | None = None, chunk_overlap: int | None = None) -> list[str]:
    """把一段课件原文切成若干带重叠的片段。空白文本返回空列表。"""
    if not text or not text.strip():
        return []
    size = chunk_size or settings.rag_chunk_size
    overlap = chunk_overlap if chunk_overlap is not None else settings.rag_chunk_overlap
    splitter = RecursiveCharacterTextSplitter(
        chunk_size=size,
        chunk_overlap=overlap,
        separators=_SEPARATORS,
        keep_separator=True,
        strip_whitespace=True,
    )
    chunks = [c.strip() for c in splitter.split_text(text)]
    return [c for c in chunks if c]