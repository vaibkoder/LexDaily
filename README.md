# LexDaily

> **View only.** This repository is published for reading and evaluation. It is not open source: you may
> not build, run, install, copy, modify or redistribute it. See [LICENSE](LICENSE).

<p align="center">
  <img src="docs/demo.gif" width="300" alt="LexDaily walkthrough: welcome, Learn path, a recall question, a multiple-choice question, session complete, weekly streak, Knowhow, Debrief and the freshness map">
</p>

An iPhone app that gives a practising lawyer about 15 minutes a day of practice on **their own sources**:
spaced repetition, AI-graded hypotheticals, a knowhow notebook and matter debriefs.

**LexDaily is never itself a source of law.** Every question, model answer and rubric point cites a passage
in material you loaded, and anything that fails that check is thrown away rather than shown. It is a study
aid, not legal advice. AI grading is approximate, and you can override any grade.

## What's in the box
- A daily session: warm-up recall, multiple choice, issue-spotting hypotheticals, clause clinic and
  "explain it", with a confidence check before each reveal and FSRS scheduling.
- A library: import PDF (text layer), DOCX, text or pasted material. A redaction pass runs on the device
  before anything is stored, and you tag every source with a jurisdiction and an as-at date.
- A knowhow notebook and matter debriefs. Matters use codenames, and real names stay in an alias list on
  the device.
- A freshness map, a weekly streak, sprint mode and deal mode.
- **Starter questions (39):** Singapore PDPA and its regulations, PDPC Advisory Guidelines, Electronic
  Transactions Act, Copyright Act 2021, Trade Marks Act and Patents Act. Each is grounded in the official
  text as at September 2026. Check currency before relying on any of them.

## Privacy model
- **No backend.** Your data stays on your iPhone. Backups are a file you export yourself.
- **You bring your own AI key.** Anthropic by default; DeepSeek is opt-in. The key lives only in the iPhone
  Keychain. The app talks to the provider you choose and nothing else: no analytics, no telemetry.
- Before you first use the AI, the app asks you to acknowledge that provider's terms. The DeepSeek
  acknowledgement states that data is stored in China and may be used for training unless you opt out.
- No sharing, public profile, leaderboard or export of activity.
- Without a key, everything still works with self-grading.

## Invariants
Code comments refer to these by number.
1. **Grounding.** Nothing reaches the user unless every claim cites a passage in the user's own library and
   passes the grounding wall (`GroundingWall`; `scripts/check_questions.py` for seed banks). Failing items
   are discarded, never shown.
2. **Jurisdiction and currency.** Every source and concept carries a jurisdiction and an as-at date. Stale
   material is paused or flagged "check", never served as current.
3. **Confidentiality.** Redaction runs before anything is stored or sent to the AI. The provider the user
   selects is the only external processor. The API key lives only in the Keychain, never in the repo,
   the app bundle or logs.
4. **Private by default.** No sharing, public profile, leaderboard or activity export.
5. **Matters are codenames only.** Real names live only in the on-device alias list and are never sent to
   the AI. Notifications show codenames. Debrief transcripts are deleted after extraction unless kept.

## How it's put together
- `App/`: the SwiftUI app (iOS 18+), with design tokens in `App/DesignSystem`.
- `Packages/LexCore/`: pure logic and its unit tests: grounding, redaction, FSRS scheduling, streaks,
  the on-device store and AI-response decoding.
- `data/`: the starter question banks and their source registry. The question-format rules are in
  [data/questions/SCHEMA.md](data/questions/SCHEMA.md).
- `scripts/`: the seed-bank grounding check, and a tool that turns a textbook PDF into a page-by-page pack
  kept under the git-ignored `.private/`, so licensed source text is never committed.
- `project.yml` is an [XcodeGen](https://github.com/yonaskolb/XcodeGen) spec; the Xcode project is
  generated, not committed.

## Design decisions
[docs/scope.md](docs/scope.md) lists what is in, what is deferred and what is deliberately never built, with
the reasons. Architecture decisions are in [docs/adr/](docs/adr/). They mention planning documents that
aren't published here.

## Licence
Proprietary, view only. See [LICENSE](LICENSE). Quoted statutory text and regulator guidance belong to
their owners.
