"""Grounding wall + schema check for question banks.

Usage: python3 scripts/check_questions.py data/questions/*.json
Exit 1 if any question fails. A failing question must never be served (invariant 1 in the README, invariant 1).
"""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_TOTAL = 80
FORMATS = {"hypothetical": {"issue-spot", "clause-clinic", "explain-it"},
           "operative": {"rule", "framework", "distinguish"}}
REQUIRED = ["id", "domain", "topic", "category", "format", "practice_context", "prompt",
            "model_answer", "rubric", "citations", "time_sec", "difficulty", "currency", "why_it_matters"]
BANNED = re.compile(r"\b(justif\w*|historical origins?|rationale for|policy reasons?|discuss\b|critically)\b", re.I)


def norm(s):
    return re.sub(r"[^a-z0-9]", "", s.lower())


def load_sources():
    reg = json.loads((ROOT / "data/sources.json").read_text())
    for sid, s in reg.items():
        if s["format"] == "paged-jsonl":
            pages = {}
            for line in (ROOT / s["paths"][0]).read_text().splitlines():
                r = json.loads(line)
                if r.get("printed_page"):
                    pages[r["printed_page"]] = norm(r["text"])
            s["_pages"] = pages
        else:
            s["_text"] = "".join(norm((ROOT / p).read_text(errors="ignore")) for p in s["paths"])
    return reg


def check(q, reg):
    errs = []
    for k in REQUIRED:
        if k not in q or q[k] in ("", None, []):
            errs.append(f"missing {k}")
    if errs:
        return errs
    if q["category"] not in FORMATS or q["format"] not in FORMATS[q["category"]]:
        errs.append(f"format {q['format']!r} not allowed for category {q['category']!r}")
    if q["format"] == "clause-clinic" and not q.get("clause"):
        errs.append("clause-clinic needs a clause")
    if "options" in q and not (isinstance(q.get("answer_index"), int) and 0 <= q["answer_index"] < len(q["options"])):
        errs.append("options without a valid answer_index")
    if BANNED.search(q["prompt"]):
        errs.append("prompt looks academic/theoretical")
    if q["category"] == "hypothetical" and len(q["prompt"].split()) > 110:
        errs.append(f"hypothetical prompt too long ({len(q['prompt'].split())} words > 110)")
    if len(q["model_answer"].split()) > 170:
        errs.append(f"model_answer too long ({len(q['model_answer'].split())} words > 170)")
    if q["currency"].get("status") not in {"current", "check", "stale"}:
        errs.append("currency.status must be current|check|stale")
    if not 3 <= len(q["rubric"]) <= 5:
        errs.append(f"rubric must have 3–5 points (has {len(q['rubric'])})")
    cids = {c.get("id") for c in q["citations"]}
    for rp in q["rubric"]:
        if not rp.get("cites") or not set(rp["cites"]) <= cids:
            errs.append(f"rubric point without valid citation: {rp.get('point', '')[:50]!r}")
    for c in q["citations"]:
        s = reg.get(c.get("source"))
        if not s:
            errs.append(f"{c.get('id')}: unknown source {c.get('source')!r}")
            continue
        words = len(c.get("anchor", "").split())
        if not 6 <= words <= 15:
            errs.append(f"{c['id']}: anchor must be 6–15 words (has {words})")
        a = norm(c.get("anchor", ""))
        if len(a) < 20:
            errs.append(f"{c['id']}: anchor too short to be distinctive")
            continue
        if s["format"] == "paged-jsonl":
            m = re.fullmatch(r"p\s*(\d+)", c.get("locator", "").strip())
            if not m:
                errs.append(f"{c['id']}: locator must be 'p NNN' for {c['source']}")
                continue
            p = int(m.group(1))
            if not any(a in s["_pages"].get(pp, "") for pp in (p, p + 1)):
                where = [pp for pp, t in s["_pages"].items() if a in t]
                errs.append(f"{c['id']}: anchor not on p {p}" + (f" (found on p {where[:3]})" if where else " (not found anywhere)"))
        elif a not in s["_text"]:
            errs.append(f"{c['id']}: anchor not found in {c['source']}")
    return errs


def main(paths):
    reg = load_sources()
    total, bad, seen = 0, 0, set()
    for path in paths:
        qs = json.loads(Path(path).read_text())
        for q in qs:
            total += 1
            errs = check(q, reg)
            if q.get("id") in seen:
                errs.append("duplicate id")
            seen.add(q.get("id"))
            if errs:
                bad += 1
                print(f"FAIL {q.get('id')}: " + "; ".join(errs))
    by = {}
    for path in paths:
        for q in json.loads(Path(path).read_text()):
            by[(q.get("domain"), q.get("category"))] = by.get((q.get("domain"), q.get("category")), 0) + 1
    for k, v in sorted(by.items(), key=str):
        print(f"  {k[0]} · {k[1]}: {v}")
    if total > MAX_TOTAL:
        print(f"FAIL: {total} questions > cap of {MAX_TOTAL}")
        bad += 1
    print(f"{total} questions, {bad} failing")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main(sys.argv[1:])
