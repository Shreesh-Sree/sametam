# Checkpoint 2 · It's Alive!

**December 26, 2026 · Sarvam Year-End Hackathon · Read More Books**

[Watch the 15-second Sametam demonstration (video, with sound).](https://drive.google.com/file/d/1CkuVdX91ZTnkk1YvrkziUkV0Fud5Mj7J/view)

This is a recorded interaction with the actual local Flutter guest preview and Rust session gateway, using the original synthetic Tamil garden story and prepared Hindi question and meaning. It is not a mockup, a live production deployment, or a new call to the Sarvam API.

## What the recording demonstrates

- A parent hears a prepared question in Hindi, using speech generated with Sarvam **Bulbul v3**.
- The parent confirms that the child has responded. The shared-reading reveal then exposes the corresponding Tamil source line and its prepared Hindi meaning; the server controls when the reveal is available.
- The parent plays the prepared meaning. The UI is a shared-reading aid, not a grading or speech-recording system.

The two clips heard in the recording were obtained through authorized earlier Bulbul v3 testing of the six Hindi sample clips. The recording uses the actual app playback flow and prepared local media served through the scoped gateway endpoints. It did not make fresh model requests; no child voice, photo or personal data was used. The video is the user-visible demonstration, with no standalone source WAVs published.

## Reproduce the public text-only reading flow

The public source used for this demonstration is the guest preview at commit `b90d685bbdec6a2d1a1b39077bbb91658de24546` (with separately supplied, non-public prepared speech assets for the recording).

Follow the prerequisites and commands in the [guest preview README](../README.md): Flutter 3.50.4 (Dart 3.14.4), Rust 1.95+, and Python 3.11+. Initial toolchain and dependency setup may require internet access. No Sarvam credentials are necessary for the source-only guest preview.

```sh
(cd gateway && cargo test --locked && cargo build --locked)
(cd mobile && flutter pub get --enforce-lockfile && flutter test && flutter build web --no-web-resources-cdn)
python3 scripts/serve_sample.py
```

Open [http://127.0.0.1:8000](http://127.0.0.1:8000) on the same computer. Start the synthetic sample, read the text question, confirm the child's response, use the accessible reveal control or shared two-finger lift, and advance through the three reading turns. End and delete the session when finished. The sample server is intended for local development, not exposure to the public internet. Stop it with Ctrl-C.

The source-only distribution deliberately contains no speech WAV files. It runs without audio controls or provider calls. If separately and legitimately supplied, the exact six compatible clips can be verified using [their checksums](../fixtures/audio/SHA256SUMS) and played by the same preview. See [generated audio rights](../fixtures/audio/RIGHTS.md) before obtaining or distributing those assets; the application-code and story-text licenses do not cover them.

## Scope and limitations

This checkpoint demonstrates the functioning prepared-speech integration and shared-reading interaction. It does **not** establish fresh inference, production readiness, authentication, OCR, measured learning outcomes or fluent-speaker-reviewed translation quality. The synthetic question and meaning and generated pronunciation are not independently reviewed for educational assessment. No Sarvam endorsement is implied.

## Attribution

Sametam is an AI-assisted project by Sreesanth R. The source, synthetic sample, prepared wording, integration and demonstration were developed with AI coding and review assistance. Speech in the recording was generated using Sarvam Bulbul v3. See [project attribution](ATTRIBUTION.md) and the [fixture attribution](../fixtures/README.md) for licensing and scope.
