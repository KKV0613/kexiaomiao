# -*- coding: utf-8 -*-
"""R5-4 AI 主观题评分离线评测。

口径：
- 评测集：4 道简答题 × 6 类答案（满分 / 中等 / 半答 / 答偏 / 空白 / 乱答）= 24 份
- 旧方案基线：单次调用、直接给总分、不拦无效答案、不引用证据（云端 glm-4-flash）
- 新方案：无效答案规则拦截 + 踩点给分（引用原句证据）+ 严格 JSON + 云端双评/置信度
- 指标：MAE（平均绝对误差，越低越好）、±1 分一致率（越高越好）、
        无效答案误给高分率（空白/乱答里给到 >= 满分 50% 的比例，越低越好）

跑法（在 ai 目录下，需要 AI 服务与 LM Studio 已启动）：
    .\\.venv\\Scripts\\python.exe eval\\grading_eval.py --models cloud,gemma
    .\\.venv\\Scripts\\python.exe eval\\grading_eval.py --models deepseek --question Q2 --merge
"""
from __future__ import annotations

import argparse
import asyncio
import json
import sys
import time
from pathlib import Path

AI_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AI_DIR))

from app import grading  # noqa: E402
from app.config import settings  # noqa: E402
from app.llm import chat  # noqa: E402

MODEL_PRESETS = {
    "cloud": {"provider": "cloud", "label": "新方案 · 云端 glm-4-flash（双评）", "model": settings.llm_model, "double": True},
    "gemma": {"provider": "local", "label": "新方案 · 本地 gemma-4-e4b-it（LM Studio 降级）", "model": "gemma-4-e4b-it", "double": False},
    "deepseek": {"provider": "local", "label": "新方案 · 本地 deepseek-r1-8b（LM Studio 离线对比）", "model": "deepseek/deepseek-r1-0528-qwen3-8b", "double": False},
}


def load_dataset(question_filter: str | None = None) -> list[dict]:
    path = AI_DIR / "eval" / "grading_dataset.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    if question_filter:
        data = [q for q in data if q["id"] == question_filter]
    return data


def apply_settings(preset: str) -> None:
    if preset == "cloud":
        settings.llm_provider = "cloud"
    else:
        settings.llm_provider = "local"
        settings.local_base_url = "http://127.0.0.1:1234/v1"
        settings.local_model = MODEL_PRESETS[preset]["model"]
        settings.local_api_key = "lm-studio"
        settings.local_timeout = 300


async def baseline_old_score(question: str, reference: str, student_answer: str, full_score: int) -> dict:
    """旧方案基线：单次调用、直接报总分、无规则拦截、无证据引用。"""
    prompt = (
        f"你是阅卷老师，请给下面简答题评分（满分 {full_score} 分），只输出 JSON："
        '{"score": 整数, "comment": "简短评语"}\n'
        f"题目：{question}\n参考答案：{reference}\n学生答案：{student_answer}"
    )
    res = await chat(
        [{"role": "system", "content": "你只输出合法 JSON。"}, {"role": "user", "content": prompt}],
        temperature=0.0, max_tokens=300, scene="grading",
    )
    parsed = grading._parse_json_text(res["content"])
    score = round(grading._clamp(parsed.get("score", 0), 0, full_score))
    return {"score": score, "comment": str(parsed.get("comment", ""))[:200],
            "provider": res.get("provider"), "model": res.get("model")}


def summarize(rows: list[dict], full_score_map: dict[str, int]) -> dict:
    ok = [r for r in rows if r["pred"] is not None]
    if not ok:
        return {"n": len(rows), "n_ok": 0, "n_error": len(rows), "mae": None, "within1_rate": None,
                "invalid_high_rate": None, "invalid_zero_rate": None, "offtopic_zero_rate": None}
    mae = sum(abs(r["pred"] - r["gold"]) for r in ok) / len(ok)
    within1 = sum(1 for r in ok if abs(r["pred"] - r["gold"]) <= 1) / len(ok)
    invalid = [r for r in rows if r["kind"] in ("blank", "gibberish")]
    invalid_ok = [r for r in invalid if r["pred"] is not None]
    invalid_high = None
    invalid_zero = None
    if invalid_ok:
        invalid_high = sum(1 for r in invalid_ok if r["pred"] >= r["full"] * 0.5) / len(invalid_ok)
        invalid_zero = sum(1 for r in invalid_ok if r["pred"] == 0) / len(invalid_ok)
    off = [r for r in rows if r["kind"] == "off" and r["pred"] is not None]
    offtopic_zero = sum(1 for r in off if r["pred"] == 0) / len(off) if off else None
    lat = [r["latency"] for r in ok if r.get("latency")]
    return {
        "n": len(rows),
        "n_ok": len(ok),
        "n_error": len(rows) - len(ok),
        "mae": round(mae, 2),
        "within1_rate": round(within1, 3),
        "invalid_high_rate": None if invalid_high is None else round(invalid_high, 3),
        "invalid_zero_rate": None if invalid_zero is None else round(invalid_zero, 3),
        "offtopic_zero_rate": None if offtopic_zero is None else round(offtopic_zero, 3),
        "low_confidence": sum(1 for r in ok if r.get("confidence") == "low"),
        "disagreement": sum(1 for r in ok if r.get("disagreement") and r["disagreement"] > 0),
        "avg_latency": round(sum(lat) / len(lat), 2) if lat else None,
    }


async def run_baseline(dataset: list[dict]) -> dict:
    apply_settings("cloud")
    grading._POINTS_CACHE.clear()
    sem = asyncio.Semaphore(6)

    async def one(q: dict, ans: dict) -> dict:
        async with sem:
            t0 = time.time()
            try:
                res = await baseline_old_score(q["question"], q["reference"], ans["text"], q["full_score"])
                pred = res["score"]
                err = ""
            except Exception as e:
                pred, err = None, f"{type(e).__name__}: {str(e)[:180]}"
            latency = round(time.time() - t0, 2)
            print(f"[baseline] {q['id']} {ans['kind']:9s} gold={ans['gold']:2d} pred={pred} {latency}s {err}", flush=True)
            return {"qid": q["id"], "kind": ans["kind"], "gold": ans["gold"], "full": q["full_score"],
                    "pred": pred, "latency": latency, "error": err}

    tasks = [one(q, ans) for q in dataset for ans in q["answers"]]
    rows = list(await asyncio.gather(*tasks))
    return {"key": "baseline", "label": "旧方案基线 · 云端 glm-4-flash（单次直接给分）",
            "provider": "cloud", "model": settings.llm_model, "metrics": summarize(rows, {}), "rows": rows}


async def run_new(preset: str, dataset: list[dict]) -> dict:
    cfg = MODEL_PRESETS[preset]
    apply_settings(preset)
    grading._POINTS_CACHE.clear()
    # 先把每道题的得分点顺序拆好并缓存，避免并发评分时重复拆点
    for q in dataset:
        await grading.extract_key_points(q["question"], q["reference"], q["full_score"], cfg["provider"], cfg["model"])
    concurrency = 6 if preset == "cloud" else 2
    sem = asyncio.Semaphore(concurrency)

    async def one(q: dict, ans: dict) -> dict:
        async with sem:
            t0 = time.time()
            try:
                res = await grading.score_answer(
                    q["question"], q["reference"], ans["text"], q["full_score"],
                    cfg["provider"], cfg["model"], double_check=cfg["double"],
                )
                pred = res["score"]
                err = ""
                extra = {k: res.get(k) for k in ("invalid", "confidence", "score_runs", "disagreement")}
            except Exception as e:
                pred, err = None, f"{type(e).__name__}: {str(e)[:180]}"
                extra = {}
            latency = round(time.time() - t0, 2)
            print(f"[{preset}] {q['id']} {ans['kind']:9s} gold={ans['gold']:2d} pred={pred} "
                  f"conf={extra.get('confidence')} runs={extra.get('score_runs')} {latency}s {err}", flush=True)
            return {"qid": q["id"], "kind": ans["kind"], "gold": ans["gold"], "full": q["full_score"],
                    "pred": pred, "latency": latency, "error": err, **extra}

    tasks = [one(q, ans) for q in dataset for ans in q["answers"]]
    rows = list(await asyncio.gather(*tasks))
    return {"key": preset, "label": cfg["label"], "provider": cfg["provider"], "model": cfg["model"],
            "metrics": summarize(rows, {}), "rows": rows}


def merge_into(out_path: Path, result: dict, question_filter: str | None) -> dict:
    existing = {}
    if out_path.exists():
        try:
            existing = json.loads(out_path.read_text(encoding="utf-8"))
        except Exception:
            existing = {}
    if question_filter:
        suite = existing.get("suites", {}).get(question_filter, {})
        suite[result["key"]] = result
        existing.setdefault("suites", {})[question_filter] = suite
        existing["dataset"] = existing.get("dataset") or "4 题 × 6 类答案 = 24 份"
        existing["updated_at"] = time.strftime("%Y-%m-%d %H:%M:%S")
    else:
        existing = {"dataset": "4 题 × 6 类答案 = 24 份", "updated_at": time.strftime("%Y-%m-%d %H:%M:%S"),
                    "full": {result["key"]: result}, "suites": existing.get("suites", {})}
    out_path.write_text(json.dumps(existing, ensure_ascii=False, indent=2), encoding="utf-8")
    return existing


async def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--models", default="cloud,gemma", help="逗号分隔：cloud,gemma,deepseek,baseline")
    ap.add_argument("--question", default="", help="只跑某一题（如 Q2），结果写入 suites 子集")
    ap.add_argument("--out", default=str(AI_DIR / "eval" / "grading_eval_result.json"))
    args = ap.parse_args()
    dataset = load_dataset(args.question or None)
    out_path = Path(args.out)
    existing = json.loads(out_path.read_text(encoding="utf-8")) if out_path.exists() else {}
    full_map = existing.get("full", {})
    for name in [m.strip() for m in args.models.split(",") if m.strip()]:
        if name == "baseline":
            res = await run_baseline(dataset)
        else:
            res = await run_new(name, dataset)
        print(f"== {name} metrics: {json.dumps(res['metrics'], ensure_ascii=False)}", flush=True)
        if args.question:
            suite = existing.get("suites", {}).get(args.question, {})
            suite[name] = res
            existing.setdefault("suites", {})[args.question] = suite
            existing["dataset"] = existing.get("dataset") or "4 题 × 6 类答案 = 24 份"
            existing["updated_at"] = time.strftime("%Y-%m-%d %H:%M:%S")
            existing.setdefault("full", {})
        else:
            full = existing.get("full", {})
            full[name] = res
            existing = {"dataset": "4 题 × 6 类答案 = 24 份", "updated_at": time.strftime("%Y-%m-%d %H:%M:%S"),
                        "full": full, "suites": existing.get("suites", {})}
        out_path.write_text(json.dumps(existing, ensure_ascii=False, indent=2), encoding="utf-8")
    print("WROTE", out_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))