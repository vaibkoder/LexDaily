# Scope (Canonical)

The in/out boundary for LexDaily: what v1 does, what is deferred, and what is deliberately never built (with
the reason). When in doubt, this file and the ADRs win. Some rows point to planning documents and task IDs that
are not published; the row itself is the decision.

Status legend: ✅ in scope (v1) · 🔜 deferred (vN+1) · ❌ cut (do not build)

v1 = **a single user per install**, **native SwiftUI iOS app** (ADR-0001), on-device data with no backend
(ADR-0002, accepted).

## ✅ In scope — v1
| # | Feature / capability | Spec / notes |
|---|---|---|
| 0 | Starter question bank, checked by `scripts/check_questions.py` | Done: 39 questions (PDPA, PDPC guidelines, ETA, Copyright Act 2021, TMA, PA) grounded in official text, 0 failing the wall. |
| 1 | Source upload: PDF (text layer), DOCX, txt/md, paste, paged-jsonl packs from `scripts/extract_textbook.py`. All parsed on-device | PLAN §7; L1 |
| 2 | Local redaction pass with user review, *before* storage or any API call | PLAN §7, §11.3 |
| 3 | Source tagging: domain, jurisdiction, as-at date, type, client-derived, licence note | Required fields |
| 4 | Structural chunking with stable passage IDs and locators | PLAN §7 |
| 5 | Concept extraction + triage (accept / edit / reject) | Nothing is scheduled until accepted |
| 6 | Question formats in v1: rule, framework, distinguish (MCQ), issue-spot, clause clinic, explain-it (all served from the seed bank). Generated from your sources: rule/framework + issue-spot (+ clause clinic for precedents); from nuggets: issue-spot + rule | PLAN §6; C4, L2a, K1 |
| 7 | Grounding wall (verbatim quote-match) + LLM verifier; failures never shown | PLAN §7, §11.1 |
| 8 | Daily 15-min session: warm-up, scenario, clause clinic, explain-it, recap; hard stop | PLAN §5 |
| 9 | Confidence-before-reveal; checklist grading with visible working; override, dispute, flag | PLAN §6 |
| 10 | FSRS (swift-fsrs, FSRS-6 weights) per concept; rubric points update several concepts | PLAN §4; C2 |
| 11 | Append-only, hash-chained review event log + full data model | PLAN §13 |
| 12 | Freshness map (Law × Practice), coverage, confidently-wrong list, 12-week private activity strip | PLAN §9 |
| 13 | Weekly target + streak-of-weeks, freeze, deal mode. **A day counts when a session reaches recap**, a deliberate simplification of "due reviews cleared" (the 15-minute hard stop makes "cleared" undefined) | PLAN §9; architecture §11 |
| 14 | Sprint mode (focus a domain until a date) | PLAN §5 |
| 15 | **Post-session prefetch generation** (replaces the nightly batch); seed and previous questions are the fallback | ADR-0002; L2a |
| 16 | **One daily local notification** at a user-chosen time (plus the opt-in weekly debrief nudge) | ADR-0001; S1 |
| 17 | Seed taxonomy (core + opt-in specialist + practice axis), user-editable | PLAN §8 |
| 18 | Staleness: an as-at horizon or superseding upload pauses affected concepts | PLAN §7 |
| 19 | **30-day acknowledgement** (AI processing permitted · copyright-compliant uploads · client identifiers redacted); timestamped; a lapse pauses uploads and AI generation/grading, while self-graded reviews continue | PLAN §16; screen A4 |
| 21 | **Knowhow notebook:** log a nugget (matter codename, what happened, what worked, wording, tags) with user-chosen anonymisation (names → placeholders, amounts → ranges, dates → months, sector hiding) and a stored-text preview; nuggets are sources that generate practice questions citing them | PLAN §8a; lane C |
| 22 | **Matters + scheduled debriefs:** codename-only matters; device-only alias list; local-notification nudges on a cadence and/or after N quiet days; text/dictation capture; AI follow-up prompts; extraction to quote-grounded nuggets; to-check list; transcript deleted by default | PLAN §8a, §11.5; lane D |
| 23 | **Duolingo-style UI kit:** path with freshness-cracked nodes, chunky buttons, feedback banners, mascot, weekly streak flame, celebration screen, weekly quests (reward = streak freeze) | PLAN §9; lanes B, F |
| 24 | **AI provider choice:** Anthropic (default) or DeepSeek (opt-in), one Keychain key each; the 30-day acknowledgement is per provider and names its terms | ADR-0003; Settings |

## 🔜 Deferred — later (do not build now; do not block v1 on these)
- **CPD / competence ledger export** (SRA reflect-plan-act-record format; SILE record fields; external CPD register). The data is captured in v1; the export UI waits until the Phase 3 gate proves use.
- **Credential-prep tracks** (SAL Specialist Accreditation — Data & Digital Economy Law; IAPP CIPP). Needs syllabus mapping; after the gate.
- **Appraisal breadth memo** (user-generated PDF, topic-level, accuracy hidden). After the ledger.
- **Private milestones** ("all core domains ≥ 80% fresh for 30 days", "full sweep"; PLAN §9.3). Weekly quests cover motivation in v1.
- **Counter-argument and "what changed" question formats** (PLAN §6). v1 ships the six formats in `SCHEMA.md`.
- **Native voice recording and transcription** (for debriefs and "explain it out loud"). v1 uses iOS keyboard dictation into text fields, which needs no engineering. Native recording waits until debriefs prove useful.
- **App Store / TestFlight distribution.** Needs a paid Apple Developer account; Distribution is not planned.
- **OCR for scanned PDFs** (Vision). v1 imports PDFs with a text layer only, plus the paged-jsonl packs made on the Mac.
- **"What changed" feeds** (auto-ingesting amendments and regulator decisions). v1 handles this manually: upload the client alert as a source.
- **Multi-user / SaaS.** Needs a server-side key proxy + auth (ADR-0002), a firm-vettable DPA, a sub-processor list, a deletion SLA and a PDPA data-intermediary posture. Decision at the Phase 3 gate.
- **Firm-authored question sets for trainees and juniors; opt-in team heatmap** (aggregate, n ≥ 5). Only if firms ask.
- **pgvector / embeddings.** Only if the library outgrows full-text search and prompts.
- **FSRS parameter re-tuning** on your own logs. Once a few thousand reviews exist.

## ❌ Cut — do not build
| Cut item | Why (one line; link an ADR for anything contested) |
|---|---|
| Public profile, public activity calendar, LinkedIn share, badges for display | A deliberate product line; no audience trusts self-generated study data; makes the product look gimmicky to the profession |
| Leaderboards (colleague or global) | Evidence shows they reduce motivation over time; surveillance and perception risk |
| Employer or firm dashboards with individual-level data | Visible weakness is a career liability; surveillance kills adoption |
| "Earn CPD points" claims or implied accreditation | Untrue: the SILE 2026 guide excludes quiz time and reading; would mislead |
| AI "competency scores" or certificates | The app has no standing to assess competence; AI grading agrees with experts only at about r≈0.7 |
| Legal research / Q&A chatbot | That's Practical Law, LawNet AI and Harvey's market; turns the app into an unverified source of law |
| Drafting assistant | Same: scope creep into legal AI tooling |
| Shared or public decks; content marketplace | Outside both copyright exceptions (Copyright Act 2021 s.194 study, s.244 data analysis); confidentiality risk |
| Bar / SQE / exam prep | Crowded market that optimises for exams, not practice fluency |
| Holistic 1–10 AI grades | Unreliable (length bias, low agreement); checklist grading only |
| Daily-streak punishment, guilt notifications | Punishes deal-heavy weeks, i.e. the target user; produces hollow activity (GitHub streak evidence) |
| XP for easy items | Invites farming; rewards taps, not knowledge |
| Ungrounded questions (no verified source passage) | Violates invariant 1: a wrong "fact" drilled daily is worse than nothing |


## Changing scope
To move anything off ❌/🔜 into ✅: write (or supersede) the relevant ADR with the new rationale, then update
this file **in the same change**. Do not build first and document later.
