# ADR-0003: DeepSeek as an opt-in second AI provider

- **Status:** Accepted. DeepSeek is an opt-in switch, not the default. It amends invariant 3 ("Anthropic is the only external
  processor") and extends ADR-0002 (keys in the Keychain).
- **Date:** 2026-09-26

## Context
The app should work with the DeepSeek API as well as Anthropic. The app sends only redacted text
(the `RedactedText` wall, ADR-0002 §3), but a second processor changes where that text goes. The facts that
matter, from DeepSeek's own docs and policies (checked 2026-09-26):
- **API:** `POST https://api.deepseek.com/chat/completions`, `Authorization: Bearer`. Models `deepseek-flash`
  (cheap) and `deepseek-v4-pro`. Thinking is on by default. JSON mode (`response_format: json_object`), but
  **no JSON-schema output**. An Anthropic-compatible endpoint exists, but it doesn't list structured outputs.
- **Data:** DeepSeek's privacy policy says data is stored in the People's Republic of China, that inputs
  may be used to train and improve its models (opt out by emailing privacy@deepseek.com), and that retention
  has no fixed period. Its platform terms are governed by PRC law.

## Decision
1. **A provider picker in Settings:** Anthropic (the default) or DeepSeek (opt-in). Stored as
   `AppSettings.aiProvider` (nil = Anthropic, so older files decode unchanged).
2. **One Keychain key per provider** (`anthropic-api-key` unchanged, `deepseek-api-key` new). Both are
   this-device-only and never logged, as in ADR-0002.
3. **Acknowledgements are per provider.** Each `Acknowledgement` records its provider. `AIGate` refuses
   unless the latest acknowledgement is for the selected provider and is within 30 days. Choosing DeepSeek
   opens a fresh acknowledgement whose first line states the facts above. Switching back to Anthropic reuses
   Anthropic's still-valid acknowledgement.
4. **Transport:** `DeepSeekClient` calls chat completions in JSON mode with `deepseek-flash`, thinking off,
   and the output schema written into the system prompt. It retries once on 429/5xx or empty content, and
   scrubs the key from errors. `ProviderRouter` sits inside `AIGate` and picks the client per request.
5. **Nothing else changes:** redaction runs before any call, the grounding wall and every decode check apply
   to DeepSeek's output exactly as to Anthropic's, and aliases never leave the phone.

## Rationale
- **User choice:** some users want DeepSeek; opt-in means each user chooses it knowing about the China storage.
- **Opt-in keeps the safer default:** a fresh install still sends nothing outside Anthropic's terms.
- **Per-provider acknowledgement** means the recurring 30-day acknowledgement always names the processor
  that actually receives the text.
- **The OpenAI-style endpoint gives JSON mode;** the Anthropic-compatible one might silently ignore our
  schema. Losing schema enforcement is acceptable because the grounding wall and decoders are the real
  wall, and bad output is discarded.

## Rejected alternatives
- **DeepSeek as the default:** it would move the default processor to
  China-hosted, training-permitted terms.
- **Reuse `AnthropicClient` against `api.deepseek.com/anthropic`:** less code, but that endpoint doesn't
  document structured outputs, so our `output_config` could be silently ignored.
- **One shared key slot:** switching provider would overwrite the other key, and the masked-key display
  couldn't say whose key it is.
- **One acknowledgement for any provider:** an Anthropic acknowledgement would silently cover DeepSeek's
  very different terms.

## Consequences
- **Invariant 3 now reads:** the selected provider (Anthropic by default, DeepSeek opt-in) is the only
  external processor.
- **Output quality on DeepSeek is untested live.** More items may fail the grounding wall and be discarded
  (never shown), and grading may fall back to self-grading more often.
- **Live smoke tests** (`AILiveTests`) still cover Anthropic only.
