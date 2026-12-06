# ADR-0002: No backend for v1: on-device data, API key in the Keychain

- **Status:** Accepted. It amends invariant 3 ("the Anthropic key is server-only").
- **Date:** 2026-09-25 (proposed) · 2026-09-26 (accepted)

## Context
The original plan assumed a server that holds the Anthropic key, with Supabase (Singapore) holding the data. With a
native app for a single user (ADR-0001), a server would exist only to hide a key from its own owner. It would
also add an account system, hosting, a deploy pipeline and a second place where client-adjacent text rests.

## Decision
For v1 (n = 1):
1. **There is no backend.** All data lives on the device as JSON files in Application Support, owned by
   `FileStore`.
2. **Direct API calls.** The app calls the Anthropic Messages API directly over HTTPS. **The user pastes their
   own API key into Settings**, and it is stored in the iOS Keychain (this-device-only). It is never in the
   repo, the app bundle, logs, or exports.
3. **All AI traffic goes through `AIGate` → `LLMClient`.** The gate enforces the 30-day acknowledgement.
   Redaction is enforced by the `RedactedText` type (LLM requests accept only redacted text) and by `Redactor`
   calls at every entry point (architecture §8). The transport is behind a protocol, so a proxy can replace it
   later without touching features.
4. **iCloud backup is off by default.** The data folder is excluded from iCloud Backup, so Anthropic stays the
   only external processor. The user can switch backup on in Settings and can always export a backup file to
   the Files app.
5. **"Nightly batch generation" becomes "prefetch after each session".** When a session ends and the app is in
   the foreground, it generates the next session's new questions with live calls. The seed bank and previously
   generated questions are the fallback. Batch API: not used in v1.
6. **"Web Push" becomes local notifications,** covering the daily reminder, the debrief cadence and quiet-day
   nudges.

## Rationale
- **The same key-owner boundary.** At n=1 the key owner is the only user. A Keychain entry on their own phone
  has the same trust boundary as a server secret, minus a whole service.
- **Stronger data residency.** Data rests on the user's own phone instead of a cloud database.
- **Speed.** It removes auth, hosting and deploys: the fastest path to a usable app.

## Rejected alternatives
- **A thin proxy (Supabase Edge Function / Cloudflare Worker) holding the key.** Rejected for v1: the app would
  still need a secret to call the proxy, so at n=1 it moves the secret rather than removing it. It becomes
  **mandatory** at the multi-user gate (scope: Deferred → Multi-user).
- **Supabase SG as the data store.** Rejected for v1: it adds auth and sync, and puts a second copy of
  client-adjacent text in the cloud, for no n=1 benefit.
- **The key in a build setting or bundled plist.** Rejected: it would be readable from the built app bundle,
  and one careless commit would expose it.
- **iCloud backup on by default.** Rejected: it adds Apple as a second processor of study material without
  the user choosing it. Kept as an opt-in toggle.

## Consequences
- **Invariant 3's wording changes** (in the README and the scope doc) once this is accepted.
- **Losing the phone without a backup loses the history.** The Settings screen says so next to the backup
  toggle and the export button.
- **Multi-user needs a server first.** It remains Deferred, with "server-side key + auth" as a prerequisite.
- **Builds and tests never hold a key.** They use `FakeLLM`. Live smoke tests run only when a developer exports
  `ANTHROPIC_API_KEY` and `LEX_LIVE_AI=1` in their own shell.
