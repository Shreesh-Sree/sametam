# Sarvam integration and evidence

The guest preview lets a parent choose a prepared question language, listen
to the child's spoken answer, and confirm that response before deliberately
revealing the corresponding original Tamil quotation and prepared parent-language
meaning. No original source text is shown to the child before reveal in this
version. A parent can repeat
the question or progress through the three-turn synthetic story. No child
voice is captured or graded.

The guest has ten prepared language choices (see the prepared language
examples linked from the README). They are AI-assisted drafts; navigation
settings are English, Hindi and Tamil. The guest does not invoke the
experimental worker or make live provider requests.

## Source-to-proof matrix

| Sarvam product family | Source implementation | Demonstrated scope and limitations |
|---|---|---|
| Bulbul v3 | `worker/provider.py::Sarvam.speak`; scoped question/evidence audio via `gateway/src/lib.rs` | The [Checkpoint 2 record](checkpoint-2.md) dated December 26, 2026 documents local app playback of two earlier authorized Bulbul v3 Hindi clips. The original source-only guest contains none of the six compatible prepared clips; optional playback is Hindi-only when legitimately supplied. The worker speech request also has mocked coverage. The checkpoint was not fresh inference, live speech generation or child recording. |
| Document AI | `worker/provider.py::Sarvam.parse_page` and the internal page route in `worker/app.py` | Experimental printed-page extraction accepts Tamil or English as source and Hindi as parent language in the gateway photo route. A private access code and sender declaration of authorized nonpersonal material are required; the declaration is not a personal-data detector. The mock transport exercises page parsing, status and completed results with a fake English page result and Hindi output in the subprocess test, not real OCR or Tamil photo quality. It is not accessible from the guest preview. |
| Sarvam 105B | `worker/provider.py::Sarvam.propose` and `semantic_veto`; `worker/questions.py` | The experimental worker proposes candidate questions, checks that evidence is an exact quotation of the source paragraph, requires an anchored answer, and performs a separate second call to the same 105B model for a structured bilingual audit that rejects uncertainty or mismatches. Mock tests exercise candidate acceptance and vetoes. These screens are not proof of live semantic correctness or child comprehension. |
| Sarvam Translate / Mayura | `worker/provider.py::Sarvam.translate`; `worker/questions.py` and `worker/app.py` | Experimental primary translation uses the Sarvam Translate model and Mayura is a distinct model on the same translation endpoint. Independent Mayura English-pivot checks screen numbers, names and negation. A separate direct Tamil-to-Hindi comparison checks selected distinctions only. The internal translation-verification route (not called by the gateway) checks a Mayura back-translation for numbers, names and negation only, not semantic proof. There is no fresh guest translation, independent fluent-speaker verification or guarantee that the checks preserve all meaning. |

## Reproduction and limitations

The worker tests use synthetic material and mocked Sarvam HTTP responses.
Existing tests for the quote/answer anchor, uncertain semantic audit, and
unreadable page are in `worker/tests/test_questions.py`; the existing mock
transport for the provider routes is in `worker/tests/mock_sarvam_process.py`.
Follow the README's local reproduction commands for the guest preview and
worker tests. The prepared-language evidence document describes the existing
gateway assertions across 30 fixture turns. A separate AI-assisted review
(Claude Duet) of public base `1ae66ea` reported 12 gateway tests, 27 worker tests and four script
tests passing (43 in total; one gateway test covers all 30 fixture turns).
That review also reported the existing subprocess mock test passed: 2,000
anonymous gateway requests with zero dummy provider spend, then the private
fake English-to-Hindi page path and scoped audio replay/deletion checks.
No Flutter or live provider test was reported for that review; this
documentation-only revision does not rerun any of those tests.

An earlier Checkpoint 2 demonstration and its scope are documented in the
repository. It shows prepared Hindi audio playback and shared reading using
synthetic material, not a live photo extraction or translation session.

No human family pilot, measured learning outcome, fluent-speaker assessment,
live provider quality or production readiness is established by these
artifacts. The experimental worker requires separate operational,
authentication, privacy and language-quality review before deployment. AI-assisted
authorship and synthetic material follow the repository's existing attribution
and licensing documentation.
