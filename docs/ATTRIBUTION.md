# Attribution and licensing

Product direction and acceptance criteria: Sreesanth R. Implementation, research, and review are AI-assisted with ChatGPT Dot and Claude Duet. No claim of solely human authorship is made.

| Material | License or rights boundary |
| --- | --- |
| Original Sametam application source code and tests | Copyright 2026 Sreesanth R. — [Apache License 2.0](../LICENSE) (SPDX: `Apache-2.0`) |
| Original synthetic garden story, questions, Tamil source quotations and prepared Tamil, Hindi, Telugu, Malayalam, Kannada, Bengali, Marathi, Gujarati, Punjabi (Gurmukhi) and Odia wording | Copyright 2026 Sreesanth R. — [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/) (SPDX: `CC-BY-4.0`); see [sample attribution](../fixtures/README.md) |
| Six Sarvam Bulbul v3 generated WAV clips (not included) | **Excluded** from Apache and CC grants; [separate generated audio rights](../fixtures/audio/RIGHTS.md) |
| Bundled Anek fonts (Latin, Devanagari, Tamil, Telugu, Malayalam, Kannada, Bangla, Gujarati, Gurmukhi and Odia), Tiro Devanagari Hindi and Tiro Tamil | SIL Open Font License 1.1 (SPDX: `OFL-1.1`); copyright the Anek Project Authors (Ek Type) and the Indigo Project Authors (Tiro Typeworks). Full OFL texts are bundled in each font folder |
| Printed flower, silk and book cover drawings in `mobile/lib/design` and `mobile/lib/silk.dart` | Original to Sametam, drawn in code with AI assistance; Apache-2.0 with the rest of the application source |
| Dart/Flutter, Rust and Python dependencies; generated Flutter platform boilerplate and Gradle tooling | Their respective upstream licenses and copyright notices, not newly licensed under Sametam's declaration |

The story-text grant applies to the original sample wording even where contained in code files: the software instructions remain Apache-2.0, but the story questions and evidence text are CC-BY-4.0. This does not imply a license to any external textbook, third-party asset, underlying model, voice, trademark or user content. No additional copyright or license is asserted over upstream dependency or tooling materials.

The fonts come from [Google Fonts revision ba5b6e57](https://github.com/google/fonts/tree/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl). The Tiro files are unmodified. The Anek files are **modified**: width is fixed at 100 and weight limited to 400–700. The seven files in `mobile/fonts/names` are smaller still and hold only the letters of each language's own name. `mobile/tool/build_fonts.py` rebuilds them all. Neither family declares a Reserved Font Name.

Suggested attribution for the original story: “Sametam garden story — Sreesanth R. (2026), CC BY 4.0”, with the [license link](https://creativecommons.org/licenses/by/4.0/) and indication of any modifications. See [NOTICE](../NOTICE).
