# Sametam · Cross-language shared reading

Sametam helps parents and children read together across school-language boundaries. A parent selects a prepared question in Tamil, Hindi, Telugu, Malayalam, Kannada, Bengali, Marathi, Gujarati, Punjabi (Gurmukhi) or Odia (Hindi-only audio can be played if all six compatible speech clips are supplied separately), listens to the child's answer, and reveals a supporting line from an original Tamil story. The parent decides whether to continue; there is no grading or child recording. An opaque silk cover keeps the evidence hidden until the parent confirms the child's response. Lift with two fingers or use the equally accessible single-tap control; both follow the same server reveal gate.

## Guest preview

The login-first welcome screen marks Google sign-in unavailable in this build. The credential-free guest path is a synthetic preview, not the live application. It includes a prepared-story library and separate English/Hindi/Tamil navigation settings; the source remains Tamil and the selected prepared parent language is independent. The ten prepared question and meaning sets are draft AI-assisted wording awaiting independent fluent-speaker review. Ten draft question sets, not ten fully translated app interfaces: reading buttons appear in the chosen parent language with English beside them, as unchecked drafts, and navigation/settings are English/Hindi/Tamil. The core English, Hindi and Tamil UI fonts are registered at startup. Other prepared-language fonts are local assets loaded only when a parent selects that language; the picker initially uses the interface-language name, then displays the selected native-script name. A failed or timed-out font load offers retry and keeps the previous loaded language available to start; an unfinished selection cannot create a session. Fonts successfully loaded remain available for the app session; no external font service is required. Only these server-advertised languages work; other languages and live translation are unavailable in the preview. The guest shell reads these capabilities in a single bounded request. If discovery fails, the library shows an explicit retry rather than silently claiming only Hindi is available. The source-only preview uses text and an in-memory Rust session engine. Speech clips are not included; compatible prepared audio can be played only if supplied separately and legitimately. No Sarvam API calls, sign-in, photo uploads, child recordings, analytics or user data collection are made by the preview. A live application would require authentication and separate operational, privacy and language-quality validation. The sample wording (all ten parent languages) and AI-generated Hindi voice have not been independently reviewed by fluent speakers; do not use this preview for educational assessment.

### Reproduce locally

Prerequisites: Flutter 3.50.4 (Dart 3.14.4), Rust 1.95+, Python 3.11+, and internet for the initial dependency/toolchain setup. No provider credentials are needed. This local development server is not intended for internet exposure.

```sh
(cd gateway && cargo test --locked && cargo build --locked)
(cd mobile && flutter pub get --enforce-lockfile && flutter test && flutter build web --no-web-resources-cdn)
python3 scripts/serve_sample.py
```

Open http://127.0.0.1:8000. The server serves the local Flutter assets and proxies only explicitly permitted guest session operations to the loopback gateway. The sample cannot activate the worker even if the shell has live credentials. Press Ctrl-C to stop it. The source-only distribution intentionally omits all six WAVs: the same commands run the full three-turn text preview in any of the ten mapped parent languages without audio buttons or provider calls. If you separately and legitimately obtain all six expected WAVs, verify them with `(cd fixtures/audio && sha256sum -c SHA256SUMS)` and run the same command for local playback. A partial set, unexpected filenames (including case variants), or empty WAV files fails closed at startup with a clear message. Do not run the checksum command in the source-only copy: the expected audio hashes are retained for verification of separately obtained assets, but the WAVs are not part of that distribution.

Backend regression tests:
```sh
(cd worker && uv sync --locked && uv run python -m pytest -q)
python3 -m unittest discover -s scripts -p 'test_*.py'
(cd worker && PYTHONPATH=. uv run python tests/e2e_process.py --gateway ../gateway/target/debug/sametam-gateway)
```

## What is implemented

Rust owns session state, idempotent event IDs, stale-turn rejection, expiry, and reveal gating. Explicit end-and-delete waits for server confirmation. If a session creation is not confirmed, the client cancels the request and retries retirement once if a usable late reply arrives. Otherwise the abandoned session becomes inaccessible after 30 minutes of inactivity and is subsequently purged by the gateway; immediate deletion is not guaranteed in that case. The Flutter guest client uses locally bundled fonts and has no photo controls. The internal experimental Python worker contains structured translation/evidence checks and persistent paid-call budgeting; it is not invoked by the guest preview. None of this is a claim of clinical or educational efficacy, translation accuracy, or production deployment readiness.

See [architecture](docs/ARCHITECTURE.md) and [attribution](docs/ATTRIBUTION.md).

## Licensing and attribution

Copyright 2026 Sreesanth R.

- **Original application code and tests:** [Apache License 2.0](LICENSE), SPDX `Apache-2.0`.
- **Original synthetic story text, AI-assisted draft questions and evidence wording:** [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), SPDX `CC-BY-4.0`, credited to Sreesanth R. (2026). See [fixture attribution](fixtures/README.md).
- **Generated speech:** the six Sarvam-generated WAVs are **not** covered by either license. See [audio rights](fixtures/audio/RIGHTS.md) for the applicable provider terms and standalone-publication boundary.
- **Third-party materials:** bundled Anek and Tiro fonts are `OFL-1.1`; dependencies and generated upstream tooling retain their own licenses.

See [NOTICE](NOTICE) and [attribution and scope](docs/ATTRIBUTION.md).
