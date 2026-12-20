"""课件知识库（F4）：解析、入库编排。

- parse.py   文件 → 纯文本（PDF/DOCX/PPTX/TXT/MD）
- ingest.py  预签名 URL → 拉取 → 解析 → 切分 → Qdrant → 返回切片明细
"""
from . import ingest, parse

__all__ = ["ingest", "parse"]
