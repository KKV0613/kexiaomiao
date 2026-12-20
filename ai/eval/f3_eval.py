"""F3 检索评测：20 题 Recall@5（中文课程知识库，10 篇文档 × 2 题）。

跑法（在 ai 目录下）：
    .\.venv\Scripts\python.exe eval\f3_eval.py

口径：
- 语料：10 篇「数据库系统」课件片段，每篇 1 个 chunk，写入 Qdrant 的独立评测课程 course_id=9900
- 题目：20 个自然语言问题，每题标注「应命中文档」(expected doc_id)
- Recall@5：检索 top5 里包含应命中文档的题目数 / 20
- 通过线：>= 0.85（计划里 F3 的验收口径「20 题评测有 Recall@5」）
- 跑完自动清理评测课程的点，不污染正式知识库
"""
from __future__ import annotations

import json
import sys
import time
from pathlib import Path

AI_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AI_DIR))

from app.rag import indexer, store  # noqa: E402

EVAL_COURSE = 9900
DOC_PREFIX = "f3-eval-"

DOCS = [
    ("f3-eval-txn", "事务与 ACID",
     "数据库事务是指作为单个逻辑工作单元执行的一系列操作。事务具有四个特性：原子性、一致性、隔离性、持久性，简称 ACID。"
     "原子性指事务中的操作要么全部完成，要么全部不做。一致性指事务执行前后数据库都处于一致状态。"
     "隔离性指并发执行的事务之间互不干扰。持久性指事务一旦提交，对数据库的修改就是永久的。"),
    ("f3-eval-isolation", "事务隔离级别",
     "事务隔离级别包括读未提交、读已提交、可重复读和串行化四种。读未提交可能产生脏读；读已提交可以避免脏读，但可能出现不可重复读；"
     "可重复读可以避免不可重复读，但可能出现幻读；串行化是最高级别，可以避免幻读，但并发性能最低。"
     "MySQL InnoDB 的默认隔离级别是可重复读，通过多版本并发控制 MVCC 实现非锁定读。"),
    ("f3-eval-index", "索引与 B+ 树",
     "索引是帮助数据库高效获取数据的数据结构。B+ 树索引把所有数据都存放在叶子结点，非叶子结点只存索引键，因此树高更低、磁盘 I/O 更少；"
     "叶子结点之间用指针连成链表，天然支持范围查询和排序。InnoDB 的聚簇索引叶子结点直接存放整行数据，二级索引叶子结点存放主键值，需要回表查询。"),
    ("f3-eval-nf", "关系范式",
     "第一范式要求每个字段都是不可再分的原子值。第二范式要求非主属性完全函数依赖于候选键，消除部分函数依赖。"
     "第三范式要求非主属性不传递依赖于候选键，消除传递函数依赖。BCNF 要求每一个决定因素都包含候选键。"
     "范式的目的是减少数据冗余、避免插入异常、删除异常和更新异常，但过度范式化会增加连接查询的开销，实际设计常做适度反范式化。"),
    ("f3-eval-lock", "封锁与两阶段封锁",
     "共享锁 S 锁允许事务读取数据，多个事务可以同时持有同一数据的共享锁；排他锁 X 锁允许事务修改数据，排他锁与任何其他锁都不兼容。"
     "两阶段封锁协议要求每个事务分两个阶段提出加锁和解锁申请：扩展阶段只加锁不解锁，收缩阶段只解锁不加锁，满足该协议的事务调度是可串行化的。"),
    ("f3-eval-log", "日志与恢复",
     "数据库通过 redo 日志保证持久性：事务提交时先写 redo 日志再修改数据页，系统崩溃恢复时重放已提交事务的 redo 日志，把未落盘的数据恢复出来。"
     "undo 日志用于回滚：记录数据修改前的旧值，事务回滚或崩溃恢复时撤销未提交事务的修改。检查点技术可以减少崩溃恢复时需要重放的日志量。"),
    ("f3-eval-optimizer", "查询优化与执行计划",
     "查询优化器负责把 SQL 转换成执行计划，并基于代价估算选择代价最小的计划。代价估算会参考表的行数、列的基数、选择率以及索引是否可用。"
     "常见的优化手段包括谓词下推、连接顺序重排、用索引扫描代替全表扫描、覆盖索引避免回表。使用 EXPLAIN 可以查看执行计划，观察是否命中索引以及扫描行数。"),
    ("f3-eval-view", "视图与存储过程",
     "视图是从一个或多个表导出的虚拟表，本身不存储数据，查询视图时才会执行其定义的查询语句。视图可以简化复杂查询、提供逻辑数据独立性，并可用于隐藏敏感列实现权限控制。"
     "存储过程是预先编译并保存在数据库中的一组 SQL 语句，可以减少网络往返、提高执行效率，但可移植性较差、调试不如应用层代码方便。"),
    ("f3-eval-algebra", "关系代数",
     "关系代数是关系数据库查询语言的理论基础，基本运算包括选择、投影、并、差、笛卡尔积，以及由它们导出的交、连接和除法。"
     "选择运算按条件筛选行，投影运算选取指定的列并去除重复元组。自然连接要求两个关系在相同属性上取值相等，并且结果中同名的属性列只保留一列；等值连接则不要求去掉重复的属性列。"),
    ("f3-eval-cap", "CAP 与 BASE",
     "CAP 理论指出分布式系统无法同时满足一致性 Consistency、可用性 Availability 和分区容错性 Partition tolerance 三者，网络分区不可避免，因此只能在一致性和可用性之间取舍。"
     "BASE 理论是对 CAP 中 AP 方案的延伸，包括基本可用、软状态和最终一致性，强调通过最终一致性换取系统的高可用。"),
]

# (问题, 应命中文档)
QUESTIONS = [
    ("数据库事务的四个特性是什么", "f3-eval-txn"),
    ("原子性指的是什么", "f3-eval-txn"),
    ("事务有哪四种隔离级别", "f3-eval-isolation"),
    ("MySQL InnoDB 默认的隔离级别是什么", "f3-eval-isolation"),
    ("B+ 树为什么适合做数据库索引", "f3-eval-index"),
    ("InnoDB 的聚簇索引和二级索引有什么区别", "f3-eval-index"),
    ("第三范式的要求是什么", "f3-eval-nf"),
    ("第二范式如何消除部分函数依赖", "f3-eval-nf"),
    ("共享锁和排他锁的区别", "f3-eval-lock"),
    ("两阶段封锁协议的加锁解锁规则", "f3-eval-lock"),
    ("redo 日志在崩溃恢复中起什么作用", "f3-eval-log"),
    ("undo 日志如何回滚事务", "f3-eval-log"),
    ("什么是执行计划，用 EXPLAIN 看什么", "f3-eval-optimizer"),
    ("查询优化器怎么估算代价", "f3-eval-optimizer"),
    ("视图是什么，有什么作用", "f3-eval-view"),
    ("存储过程和普通 SQL 有什么区别", "f3-eval-view"),
    ("关系代数里的投影运算是什么", "f3-eval-algebra"),
    ("自然连接和等值连接有什么区别", "f3-eval-algebra"),
    ("CAP 理论的三要素是什么", "f3-eval-cap"),
    ("BASE 理论的含义是什么", "f3-eval-cap"),
]

PASS_LINE = 0.85


def main() -> int:
    started = time.time()
    # 清掉上次可能残留的评测点
    for doc_id, _, _ in DOCS:
        store.delete_document(doc_id)

    for doc_id, title, text in DOCS:
        indexer.index_document({"doc_id": doc_id, "course_id": EVAL_COURSE, "title": title, "text": text})

    rows = []
    hits5 = 0
    hits1 = 0
    for i, (q, expect) in enumerate(QUESTIONS, 1):
        results = store.search(q, course_id=EVAL_COURSE, k=5)
        top_ids = [r["doc_id"] for r in results]
        rank = top_ids.index(expect) + 1 if expect in top_ids else 0
        in5 = rank > 0
        if in5:
            hits5 += 1
        if rank == 1:
            hits1 += 1
        rows.append({"no": i, "question": q, "expect": expect, "rank": rank,
                     "top1": top_ids[0] if top_ids else None,
                     "top1_score": round(results[0]["score"], 3) if results else 0.0})

    total = len(QUESTIONS)
    recall5 = hits5 / total
    recall1 = hits1 / total
    for r in rows:
        mark = "OK " if r["rank"] else "MISS"
        print(f"[{mark}] Q{r['no']:02d} rank={r['rank'] or '-'} score={r['top1_score']:.3f} {r['question']}  ({r['expect']})")

    print()
    print(f"Recall@1 = {hits1}/{total} = {recall1:.2%}")
    print(f"Recall@5 = {hits5}/{total} = {recall5:.2%}")
    print(f"通过线   = {PASS_LINE:.0%}")
    print(f"耗时     = {time.time() - started:.1f}s")

    out_path = AI_DIR / "eval" / "f3_eval_result.json"
    out_path.write_text(json.dumps({"recall1": recall1, "recall5": recall5, "pass_line": PASS_LINE,
                                    "total": total, "rows": rows}, ensure_ascii=False, indent=2),
                        encoding="utf-8")

    # 清理评测数据
    for doc_id, _, _ in DOCS:
        store.delete_document(doc_id)
    leftover = store.count_points()
    print(f"清理后 Qdrant 点数 = {leftover}")

    ok = recall5 >= PASS_LINE
    print("RESULT:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())