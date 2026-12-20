"""F4 验收夹具生成器：造真实可解析的 PDF / DOCX / PPTX，以及各类坏文件。

用法：ai\.venv\Scripts\python.exe docs\kb-fixtures.py
输出：docs\fixtures\f4\  （可重复执行，覆盖同名文件）
"""
from __future__ import annotations

import os
import random
from pathlib import Path

import fitz  # PyMuPDF
from docx import Document
from pptx import Presentation

OUT = Path(__file__).resolve().parent / "fixtures" / "f4"
OUT.mkdir(parents=True, exist_ok=True)

# 三页内容都围绕「排序算法」，方便后续用同一门课提问验证召回
PAGES = [
    ("第一章 冒泡排序", [
        "冒泡排序通过相邻元素两两比较并交换，把较大的元素逐步移动到序列末尾。",
        "每一轮结束后，未排序区间的最大值已经就位，因此第 i 轮只需比较 n-i 次。",
        "最坏与平均时间复杂度均为 O(n^2)，最好情况（已有序）为 O(n)，空间复杂度 O(1)。",
        "冒泡排序是稳定排序：相等元素不会因为交换而改变相对次序。",
    ]),
    ("第二章 快速排序", [
        "快速排序选取基准元素 pivot，把序列划分成小于基准与大于基准两部分，再递归处理。",
        "平均时间复杂度 O(n log n)，最坏情况（每次划分极不均衡）退化为 O(n^2)。",
        "快速排序不是稳定排序，原地划分时相等元素的相对次序可能改变。",
        "工程实现常用三数取中或随机化基准来降低退化概率。",
    ]),
    ("第三章 复杂度对比", [
        "插入排序、冒泡排序、选择排序的平均复杂度都是 O(n^2)，适合小规模或近乎有序的数据。",
        "归并排序稳定且最坏也是 O(n log n)，但需要 O(n) 额外空间。",
        "快速排序常数小、缓存友好，是通用场景下的默认选择。",
        "选择排序不稳定：交换会把远处的相等元素跨过其它元素。",
    ]),
]


def build_pdf(path: Path, pages=PAGES) -> None:
    doc = fitz.open()
    for title, lines in pages:
        page = doc.new_page()
        y = 72
        page.insert_text((72, y), title, fontsize=18, fontname="china-s")
        y += 36
        for line in lines:
            page.insert_text((72, y), line, fontsize=12, fontname="china-s")
            y += 26
    doc.save(str(path))
    doc.close()


def build_docx(path: Path) -> None:
    d = Document()
    d.add_heading("课小喵课件样例（DOCX）", level=1)
    for title, lines in PAGES:
        d.add_heading(title, level=2)
        for line in lines:
            d.add_paragraph(line)
    d.save(str(path))


def build_pptx(path: Path) -> None:
    prs = Presentation()
    cover = prs.slides.add_slide(prs.slide_layouts[0])
    cover.shapes.title.text = "课小喵课件样例（PPTX）"
    cover.placeholders[1].text = "排序算法 · 三章要点"
    for title, lines in PAGES:
        slide = prs.slides.add_slide(prs.slide_layouts[1])
        slide.shapes.title.text = title
        body = slide.placeholders[1].text_frame
        body.text = lines[0]
        for line in lines[1:]:
            body.add_paragraph().text = line
    prs.save(str(path))


def main() -> None:
    build_pdf(OUT / "sort.pdf")
    build_docx(OUT / "sort.docx")
    build_pptx(OUT / "sort.pptx")

    # 损坏的 PDF：扩展名对、内容不是 PDF
    (OUT / "corrupt.pdf").write_bytes(b"this is not a real pdf at all\n" * 20)
    # 空文件
    (OUT / "empty.pdf").write_bytes(b"")
    # 不支持的格式
    (OUT / "payload.exe").write_bytes(b"MZ\x90\x00fake")
    (OUT / "shell.pdf.exe").write_bytes(b"MZ\x90\x00fake")
    # 旧版 Word（应被明确拒绝，提示转 docx）
    (OUT / "legacy.doc").write_bytes(b"\xd0\xcf\x11\xe0fake-old-doc")

    # 51MB：超过 50MB 限制
    big = OUT / "big.pdf"
    if not big.exists() or big.stat().st_size != 51 * 1024 * 1024:
        with big.open("wb") as f:
            f.write(b"%PDF-1.4\n")
            chunk = bytes(random.getrandbits(8) for _ in range(1024 * 1024))
            for _ in range(51):
                f.write(chunk)

    for p in sorted(OUT.iterdir()):
        print(f"{p.name}\t{p.stat().st_size}")


if __name__ == "__main__":
    main()
