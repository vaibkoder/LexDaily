# Question bank schema (Phase 0)

Each bank file is a JSON **array** of question objects. `scripts/check_questions.py` enforces the rules below.
A question that fails the check is never served (invariant 1 in the README).

```jsonc
{
  "id": "ip-07",                       // "<bank>-NN", unique
  "domain": "Intellectual property",   // or "Data protection"
  "topic": "Trade marks · parallel imports",
  "category": "hypothetical",          // "hypothetical" | "operative"
  "format": "issue-spot",              // hypothetical: issue-spot | clause-clinic | explain-it
                                       // operative:    rule | framework | distinguish
  "practice_context": "Distribution / grey-market goods",   // commercial setting where this comes up
  "prompt": "…",                       // what the user sees. Hypotheticals: ≤ 110 words of facts + the ask
  "clause": "…",                       // clause-clinic only: the (invented) clause text to critique
  "options": ["…", "…", "…", "…"],     // distinguish only (optional): MCQ options
  "answer_index": 2,                   // with options
  "model_answer": "…",                 // ≤ 170 words, practitioner register, cites sections/paras inline
  "rubric": [                          // 3–5 checkable key points; each cites ≥1 citation id
    { "point": "Identifies s 29(1) TMA exhaustion defence", "cites": ["c1"] }
  ],
  "citations": [
    { "id": "c1", "source": "tma-act", "locator": "s 29(1)",
      "anchor": "verbatim 6–15 words copied from the source text" }
  ],
  "confusable_with": "ip-12",          // optional: a concept this is easily mixed up with
  "time_sec": 150,                     // realistic answer time
  "difficulty": 2,                     // 1 junior associate · 2 mid-level · 3 senior
  "currency": { "status": "current", "note": "" },   // current | check | stale
  "why_it_matters": "One line: when this bites in real deal work."
}
```

## Anchor rules (the grounding wall)
- `anchor` is **copied verbatim** from the extracted source text: 6–15 words, OCR errors and all. The
  checker ignores case, whitespace and punctuation, so `tothe` and `to the` both match `to the`.
- For a `paged-jsonl` source (a textbook pack made by `scripts/extract_textbook.py` from your own copy),
  `locator` must be `p NNN` (printed page) and the anchor must appear on that page or the next (to allow for
  page breaks). Page text lives under `.private/sources/` (never committed): one JSON record per page,
  `{"id":"p398","printed_page":398,"text":…}`.
- For other sources, the anchor must appear anywhere in the source's files. `locator` is the human pin cite
  (`s 26D(1)`, `reg 5`, `para 12.5`).
- Keep anchors short. They are pointers, not reproductions. Copyrighted textbook text must never be copied
  at length.

## Content rules
- **No theoretical or academic questions.** Nothing on justifications, history, policy or "discuss". Every
  question is either:
  - **hypothetical:** a realistic commercial fact pattern, clause or client ask, or
  - **operative:** a rule, threshold, deadline, formality or step-by-step framework that practitioners navigate
    often in commercial work.
- Every legal proposition in `model_answer` must be supported by a rubric point's citation. Don't add law
  from memory. If you know the law has moved since the source's as-at date, set `currency.status` to
  `check` or `stale` and say what to verify in `note`. Never put the newer law into the answer.
