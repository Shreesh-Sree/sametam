# Prepared parent-language examples and verification

This is a text-only, synthetic shared-reading preview. The ten rows below
are exact **AI-assisted prepared drafts**, not live translations, validated
language proficiency, or fully localized interfaces. The original story is
Tamil; the examples use fictional names and events.

## What each language displays

The same first supporting Tamil line is retained by all ten fixture choices:
“மீனா மூன்று விதைகளை நட்டாள்.” The selected parent language changes the prepared
question and meaning, not that source quotation. For the Tamil parent choice,
the prepared meaning is the unchanged original Tamil sentence, not a
translation. The original quotation and separate meaning appear after the
server-controlled reveal; they are not shown in the Asking/Waiting phase in
this version.

| Parent-language choice | Locale | Prepared question (first turn) | Prepared meaning (after reveal) | Fixture coverage |
|---|---|---|---|---|
| Hindi | `hi-IN` | मीना ने कितने बीज बोए? | मीना ने तीन बीज बोए। | 3 prepared text turns |
| Tamil | `ta-IN` | மீனா எத்தனை விதைகளை நட்டாள்? | மீனா மூன்று விதைகளை நட்டாள். | 3 prepared text turns |
| Telugu | `te-IN` | మీనా ఎన్ని విత్తనాలు నాటింది? | మీనా మూడు విత్తనాలు నాటింది. | 3 prepared text turns |
| Malayalam | `ml-IN` | മീന എത്ര വിത്തുകൾ നട്ടു? | മീന മൂന്ന് വിത്തുകൾ നട്ടു. | 3 prepared text turns |
| Kannada | `kn-IN` | ಮೀನಾ ಎಷ್ಟು ಬೀಜಗಳನ್ನು ನೆಟ್ಟಳು? | ಮೀನಾ ಮೂರು ಬೀಜಗಳನ್ನು ನೆಟ್ಟಳು. | 3 prepared text turns |
| Bengali | `bn-IN` | মীনা কতটি বীজ রোপণ করেছিল? | মীনা তিনটি বীজ রোপণ করেছিল। | 3 prepared text turns |
| Marathi | `mr-IN` | मीनाने किती बिया लावल्या? | मीनाने तीन बिया लावल्या. | 3 prepared text turns |
| Gujarati | `gu-IN` | મીનાએ કેટલાં બીજ વાવ્યાં? | મીનાએ ત્રણ બીજ વાવ્યાં. | 3 prepared text turns |
| Punjabi (Gurmukhi) | `pa-IN` | ਮੀਨਾ ਨੇ ਕਿੰਨੇ ਬੀਜ ਬੀਜੇ? | ਮੀਨਾ ਨੇ ਤਿੰਨ ਬੀਜ ਬੀਜੇ। | 3 prepared text turns |
| Odia | `or-IN` | ମୀନା କେତୋଟି ମଞ୍ଜି ପୋତିଲା? | ମୀନା ତିନୋଟି ମଞ୍ଜି ପୋତିଲା। | 3 prepared text turns |

## How to verify the prepared interaction

Follow the README's local reproduction steps. Select one of these parent
languages, start the synthetic story, read the prepared question, have the
child answer aloud, confirm the response, and reveal the original source
quotation and prepared meaning. The quotation is not displayed before reveal.
Finish all three turns, then end and delete the session. Changing the parent
language selects a different prepared question/meaning set for a new story;
it does not request a new translation from a provider.

The source of the table is `gateway/src/lib.rs` (the prepared fixture).
The existing test
`gateway/tests/http.rs::multilingual_fixture_three_turns_exact_source_and_language_gate`
defines checks across ten locales × three turns (30 prepared turns):
advertised supported languages, exact question and reveal wording, fixed
source quotation, no reveal in Asking/Waiting, rejection of premature
answer actions, session completion and confirmed deletion. The separate
Hindi audio test limits optional prepared playback to Hindi. These are source
level test assertions; this documentation-only change does not rerun them or
establish independent fluent-speaker assessment, real-user learning outcomes,
or live language inference.

## Boundaries

- English, Hindi and Tamil are the separate navigation settings. English is
  not an eleventh prepared parent-language choice in this fixture.
- The source-only preview contains no speech clips; only separately supplied
  compatible Hindi clips can enable prepared playback. No audio is included
  here, and the guest preview makes no provider calls.
- No child recording, grading, live photo upload, or live translation is
  provided by this guest preview.
- Prepared wording has not been independently reviewed by fluent speakers.
- See the repository's existing attribution and licensing documentation for
  AI-assisted authorship and synthetic story material.
