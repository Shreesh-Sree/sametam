# Sametam · Cross-language shared reading

Sametam helps parents and children read together across school-language boundaries. A parent reads a question in Hindi (or hears it when the private audio assets are present), listens to the child's answer, and reveals a supporting line from an original Tamil story. The parent decides whether to continue; there is no grading or child recording.

## Guest preview

This credential-free, synthetic sample is a preview and not the live application. The source-only preview uses text and an in-memory Rust session engine. A separately authorized private copy containing all six speech clips can optionally play the prepared audio. No Sarvam API calls, sign-in, photo uploads, child recordings, analytics or user data collection are made by the preview. A live application would require authentication and separate operational, privacy and language-quality validation. The sample wording and AI-generated voice have not been independently reviewed by fluent speakers; do not use this preview for educational assessment.

### Reproduce locally

Prerequisites: Flutter 3.50.4 (Dart 3.14.4), Rust 1.95+, Python 3.11+, and internet for the initial dependency/toolchain setup. No provider credentials are needed. This local development server is not intended for internet exposure.

```sh
(cd gateway && cargo test --locked && cargo build --locked)
(cd mobile && flutter pub get --enforce-lockfile && flutter test && flutter build web --no-web-resources-cdn)
python3 scripts/serve_sample.py
```

Open http://127.0.0.1:8000. The server serves the local Flutter assets and proxies only explicitly permitted guest session operations to the loopback gateway. The sample cannot activate the worker even if the shell has live credentials. Press Ctrl-C to stop it. The source-only distribution intentionally omits all six WAVs: the same commands run the full three-turn text preview without audio buttons or provider calls. If you have a separate authorized private copy containing all six expected WAVs, verify them with `(cd fixtures/audio && sha256sum -c SHA256SUMS)` and run the same command for local playback. A partial set (one to five, or unexpected filenames) fails closed at startup with a clear message. Do not run the checksum command in the source-only copy: the expected audio hashes are retained for private-copy verification, but the WAVs are not part of that distribution.

Backend regression tests:
```sh
(cd worker && uv sync --locked && uv run python -m pytest -q)
python3 -m unittest discover -s scripts -p 'test_*.py'
```

## What is implemented

Rust owns session state, idempotent event IDs, stale-turn rejection, expiry, and reveal gating. The Flutter guest client uses locally bundled fonts and has no photo controls. The internal experimental Python worker contains structured translation/evidence checks and persistent paid-call budgeting; it is not invoked by the guest preview. None of this is a claim of clinical or educational efficacy, translation accuracy, or production deployment readiness.

See [architecture](docs/ARCHITECTURE.md) and [attribution](docs/ATTRIBUTION.md).

## Licensing and attribution

Copyright 2026 Sreesanth R.

- **Original application code and tests:** [Apache License 2.0](LICENSE), SPDX `Apache-2.0`.
- **Original synthetic story text, questions and evidence wording:** [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), SPDX `CC-BY-4.0`, credited to Sreesanth R. (2026). See [fixture attribution](fixtures/README.md).
- **Generated speech:** the six Sarvam-generated WAVs are **not** covered by either license. See [audio rights](fixtures/audio/RIGHTS.md) for the applicable provider terms and standalone-publication boundary.
- **Third-party materials:** bundled Noto fonts are `OFL-1.1`; dependencies and generated upstream tooling retain their own licenses.

See [NOTICE](NOTICE) and [attribution and scope](docs/ATTRIBUTION.md).
