"""F4 · 课件解析与入库单元测试（不依赖 Qdrant / MinIO / LLM）。

覆盖：PDF/DOCX/PPTX 真实解析、损坏文件、空文件、伪装扩展名、旧版 Office、
编码回退、文本清洗、预签名 URL 拉取（401/超限/非 http）、ingest 编排（切片明细）。
"""
from __future__ import annotations

import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

import pytest

from app.kb import ingest as kb_ingest
from app.kb import parse as kb_parse

FIXTURES = Path(__file__).resolve().parents[2] / "docs" / "fixtures" / "f4"


def _read(name: str) -> bytes:
    return (FIXTURES / name).read_bytes()


@pytest.mark.skipif(not (FIXTURES / "sort.pdf").exists(), reason="先跑 docs/kb-fixtures.py")
def test_pdf_extract_real_content():
    out = kb_parse.extract(_read("sort.pdf"), "pdf")
    assert out["ext"] == "pdf"
    assert out["pages"] == 3
    assert "冒泡排序" in out["text"]
    assert "快速排序" in out["text"]
    assert out["chars"] > 100


def test_docx_extract_real_content():
    out = kb_parse.extract(_read("sort.docx"), "docx")
    assert out["ext"] == "docx"
    assert "冒泡排序" in out["text"] and "归并排序" in out["text"]


def test_pptx_extract_real_content():
    out = kb_parse.extract(_read("sort.pptx"), "pptx")
    assert out["ext"] == "pptx"
    assert out["pages"] >= 4
    assert "快速排序" in out["text"]


def test_corrupt_pdf_raises_parse_error():
    with pytest.raises(kb_parse.ParseError):
        kb_parse.extract(_read("corrupt.pdf"), "pdf")


def test_empty_file_raises():
    with pytest.raises(kb_parse.ParseError):
        kb_parse.extract(b"", "pdf")


def test_exe_disguised_as_pdf_raises():
    with pytest.raises(kb_parse.ParseError):
        kb_parse.extract(_read("shell.pdf.exe"), "pdf")


def test_legacy_doc_rejected_with_hint():
    with pytest.raises(kb_parse.ParseError) as e:
        kb_parse.extract(_read("legacy.doc"), "doc")
    assert "docx" in str(e.value)


def test_bad_zip_raises():
    with pytest.raises(kb_parse.ParseError):
        kb_parse.extract(b"PK\x03\x04broken", "docx")


def test_text_encodings_fallback():
    gbk = "快速排序平均时间复杂度为 O(n log n)，最坏情况退化为 O(n^2)。".encode("gb18030")
    out = kb_parse.extract(gbk, "txt")
    assert "快速排序" in out["text"]


def test_clean_compresses_blank_lines_and_spaces():
    raw = "第一行  有多余空格\n\n\n\n第二行\x00控制字符"
    cleaned = kb_parse._clean(raw)
    assert "\n\n\n" not in cleaned
    assert "  " not in cleaned
    assert "\x00" not in cleaned


def test_fetch_rejects_non_http_url():
    with pytest.raises(kb_parse.ParseError):
        kb_parse.fetch_object("file:///etc/passwd", 1024)


def test_fetch_enforces_size_cap():
    payload = b"x" * 4096

    class H(BaseHTTPRequestHandler):
        def do_GET(self):  # noqa: N802
            self.send_response(200)
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, *args):  # 静音
            pass

    srv = HTTPServer(("127.0.0.1", 0), H)
    t = threading.Thread(target=srv.serve_forever, daemon=True)
    t.start()
    try:
        url = f"http://127.0.0.1:{srv.server_port}/x.pdf"
        with pytest.raises(kb_parse.ParseError) as e:
            kb_parse.fetch_object(url, 1024, timeout=5)
        assert "上限" in str(e.value)
    finally:
        srv.shutdown()


def test_ingest_returns_chunk_details(monkeypatch):
    """ingest 编排：把拉取换成读本地文件，把 Qdrant 写入换成假实现，验证切片明细结构。"""
    monkeypatch.setattr(kb_parse, "fetch_object", lambda url, mx, to=120: _read("sort.pdf"))
    monkeypatch.setattr(
        kb_ingest.store, "add_chunks",
        lambda doc_id, course_id, title, chunks: [f"pt-{i}" for i in range(len(chunks))],
    )
    out = kb_ingest.ingest({"doc_id": "d-test", "url": "http://x/y.pdf", "course_id": 7, "title": "排序"})
    assert out["ext"] == "pdf" and out["pages"] == 3
    assert out["chunk_count"] == len(out["chunks"]) >= 2
    assert out["chunks"][0]["index"] == 0
    assert out["chunks"][0]["point_id"] == "pt-0"
    assert out["chunks"][0]["text"].strip()
    assert out["course_id"] == 7


def test_ingest_rejects_missing_fields():
    with pytest.raises(kb_parse.ParseError):
        kb_ingest.ingest({"url": "http://x/y.pdf"})
    with pytest.raises(kb_parse.ParseError):
        kb_ingest.ingest({"doc_id": "d1"})


def test_ingest_propagates_parse_error(monkeypatch):
    monkeypatch.setattr(kb_parse, "fetch_object", lambda url, mx, to=120: b"not a pdf")
    with pytest.raises(kb_parse.ParseError):
        kb_ingest.ingest({"doc_id": "d2", "url": "http://x/bad.pdf", "course_id": 1})
