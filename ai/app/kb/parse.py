"""课件文本抽取：PDF / DOCX / PPTX / TXT / MD。

职责边界（依据任务书「触发 AI 服务自动执行文档解析、文本清洗、语义切分与向量化」）：
- 本模块只做「文件 → 纯文本」，不做切分与向量化（那是 rag.splitter / rag.store 的事）。
- 不接触 MinIO 的密钥：Java 侧给的是短时效预签名 URL。
"""
from __future__ import annotations

import io
import logging
import zipfile

import httpx

logger = logging.getLogger(__name__)

SUPPORTED = {"pdf", "docx", "pptx", "txt", "md"}


class ParseError(ValueError):
    """文件本身不可解析（损坏、加密、扫描件无文字层等），与"参数错"区分开。"""


def sniff_ext(data: bytes, hint: str | None = None) -> str:
    """先看文件头，再看扩展名提示，避免 a.pdf.exe 这类伪装。"""
    if data[:4] == b"%PDF":
        return "pdf"
    if data[:2] == b"PK":
        try:
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                names = z.namelist()
            if any(n.startswith("word/") for n in names):
                return "docx"
            if any(n.startswith("ppt/") for n in names):
                return "pptx"
        except zipfile.BadZipFile:
            raise ParseError("文件是压缩包但已损坏，无法识别为 Word/PPT")
    if data[:4] == b"\xd0\xcf\x11\xe0":
        raise ParseError("这是旧版 Office 二进制格式（.doc/.ppt），请另存为 docx/pptx 后重新上传")
    hint = (hint or "").lower().lstrip(".")
    if hint in {"txt", "md"}:
        return hint
    raise ParseError("无法识别的文件内容，仅支持 PDF / DOCX / PPTX / TXT / MD")


def _extract_pdf(data: bytes) -> tuple[str, int]:
    import fitz  # PyMuPDF

    try:
        doc = fitz.open(stream=data, filetype="pdf")
    except Exception as e:  # 损坏 / 非 PDF
        raise ParseError(f"PDF 打开失败：{e}")
    try:
        if doc.needs_pass:
            raise ParseError("PDF 已加密，请解密后再上传")
        pages = doc.page_count
        if pages <= 0:
            raise ParseError("PDF 没有页面")
        texts = []
        for i in range(pages):
            texts.append(doc.load_page(i).get_text("text") or "")
        return "\n\n".join(texts), pages
    finally:
        doc.close()


def _extract_docx(data: bytes) -> tuple[str, int]:
    from docx import Document

    try:
        d = Document(io.BytesIO(data))
    except Exception as e:
        raise ParseError(f"DOCX 打开失败：{e}")
    parts = [p.text for p in d.paragraphs if p.text and p.text.strip()]
    for table in d.tables:
        for row in table.rows:
            cells = [c.text.strip() for c in row.cells if c.text and c.text.strip()]
            if cells:
                parts.append(" | ".join(cells))
    return "\n".join(parts), max(1, len(d.sections))


def _extract_pptx(data: bytes) -> tuple[str, int]:
    from pptx import Presentation

    try:
        prs = Presentation(io.BytesIO(data))
    except Exception as e:
        raise ParseError(f"PPTX 打开失败：{e}")
    parts: list[str] = []
    slides = 0
    for slide in prs.slides:
        slides += 1
        for shape in slide.shapes:
            if getattr(shape, "has_text_frame", False) and shape.text_frame is not None:
                txt = shape.text_frame.text
                if txt and txt.strip():
                    parts.append(txt.strip())
            if getattr(shape, "has_table", False):
                for row in shape.table.rows:
                    cells = [c.text.strip() for c in row.cells if c.text and c.text.strip()]
                    if cells:
                        parts.append(" | ".join(cells))
    return "\n".join(parts), max(1, slides)


def _extract_text(data: bytes) -> tuple[str, int]:
    for enc in ("utf-8", "utf-8-sig", "gb18030"):
        try:
            return data.decode(enc), 1
        except UnicodeDecodeError:
            continue
    raise ParseError("文本文件编码无法识别（支持 UTF-8 / GB18030）")


def extract(data: bytes, hint_ext: str | None = None, min_chars: int = 20) -> dict:
    """文件字节 → {ext, text, pages, chars}。抽不到有效文字一律 ParseError。"""
    if not data:
        raise ParseError("文件内容为空")
    ext = sniff_ext(data, hint_ext)
    if ext == "pdf":
        text, pages = _extract_pdf(data)
    elif ext == "docx":
        text, pages = _extract_docx(data)
    elif ext == "pptx":
        text, pages = _extract_pptx(data)
    else:
        text, pages = _extract_text(data)

    text = _clean(text)
    if len(text) < min_chars:
        raise ParseError(f"未抽取到有效文本（{len(text)} 字符，可能是扫描件或纯图片课件）")
    return {"ext": ext, "text": text, "pages": pages, "chars": len(text)}


def _clean(text: str) -> str:
    """轻量清洗：统一换行、压缩空行与行内多余空格、去掉控制字符。"""
    if not text:
        return ""
    out_lines = []
    for raw in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        line = "".join(ch for ch in raw if ch == "\t" or ord(ch) >= 32).strip()
        line = " ".join(line.split())
        out_lines.append(line)
    cleaned = "\n".join(out_lines)
    while "\n\n\n" in cleaned:
        cleaned = cleaned.replace("\n\n\n", "\n\n")
    return cleaned.strip()


def fetch_object(url: str, max_bytes: int, timeout: float = 120.0) -> bytes:
    """按预签名 URL 拉取对象；超限立即中断，避免把 VM 内存打满。"""
    if not url.lower().startswith(("http://", "https://")):
        raise ParseError("url 不是合法的 http(s) 预签名地址")
    try:
        with httpx.Client(timeout=timeout, trust_env=False, follow_redirects=True) as client:
            with client.stream("GET", url) as resp:
                if resp.status_code != 200:
                    raise ParseError(f"拉取课件失败：HTTP {resp.status_code}")
                buf = bytearray()
                for chunk in resp.iter_bytes(64 * 1024):
                    buf.extend(chunk)
                    if len(buf) > max_bytes:
                        raise ParseError(f"文件超过 {max_bytes // (1024 * 1024)}MB 上限")
                return bytes(buf)
    except ParseError:
        raise
    except httpx.HTTPError as e:
        raise ParseError(f"拉取课件失败：{e.__class__.__name__}")
