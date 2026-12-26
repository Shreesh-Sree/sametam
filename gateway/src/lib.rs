use axum::{
    Json, Router,
    body::Bytes,
    extract::{DefaultBodyLimit, Path, Query, State},
    http::{HeaderMap, HeaderValue, StatusCode},
    response::{IntoResponse, Response},
    routing::{get, post},
};
use serde::{Deserialize, Serialize};
use std::{
    collections::HashMap,
    path::PathBuf,
    sync::{
        Arc,
        atomic::{AtomicUsize, Ordering},
    },
    time::{Duration, Instant},
};
use subtle::ConstantTimeEq;
use tokio::sync::{Mutex, OnceCell, Semaphore};
use uuid::Uuid;

const TTL: Duration = Duration::from_secs(1800);
const MAX_FIXTURE_SESSIONS: usize = 256;
const MAX_PILOT_SESSIONS: usize = 64;
const MAX_AUDIO_BYTES: usize = 2_000_000;
type AudioCell = Arc<OnceCell<Arc<Vec<u8>>>>;
#[derive(Debug, Clone, Copy, Serialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum Phase {
    Asking,
    Waiting,
    Revealed,
    Done,
}
#[derive(Debug, Clone, Copy, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum EventKind {
    QuestionPlayed,
    Answered,
    Skip,
    Agree,
    ReadAgain,
    NotSure,
}
#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Event {
    pub event_id: Uuid,
    pub turn_id: Uuid,
    pub kind: EventKind,
}
#[derive(Debug, Clone)]
struct Fact {
    question: String,
    quote: String,
    evidence: String,
    boxes: Vec<[f64; 4]>,
}
fn fixture_facts() -> Vec<Fact> {
    vec![
        Fact {
            question: "मीना ने कितने बीज बोए?".into(),
            quote: "மீனா மூன்று விதைகளை நட்டாள்.".into(),
            evidence: "मीना ने तीन बीज बोए।".into(),
            boxes: vec![],
        },
        Fact {
            question: "बारिश के बाद मीना ने क्या नहीं किया?".into(),
            quote: "மழைக்குப் பிறகு மீனா செடிகளுக்குத் தண்ணீர் ஊற்றவில்லை.".into(),
            evidence: "बारिश के बाद मीना ने पौधों को पानी नहीं दिया।".into(),
            boxes: vec![],
        },
        Fact {
            question: "मीना ने किसके साथ पौधे बाँटे?".into(),
            quote: "மீனா தன் நண்பன் அருணுடன் செடிகளைப் பகிர்ந்தாள்.".into(),
            evidence: "मीना ने अपने दोस्त अरुण के साथ पौधे बाँटे।".into(),
            boxes: vec![],
        },
    ]
}
// Prepared draft text only. Tamil source quotes stay byte-for-byte identical.
const FIXTURE_PARENT_LANGUAGES: &[&str] = &["hi-IN", "ta-IN", "te-IN", "ml-IN", "kn-IN", "bn-IN", "mr-IN", "gu-IN", "pa-IN", "or-IN"];
fn fixture_for(parent: &str) -> Option<Vec<Fact>> {
    let wording = match parent {
        "hi-IN" => return Some(fixture_facts()),
        "ta-IN" => [
            ("மீனா எத்தனை விதைகளை நட்டாள்?", "மீனா மூன்று விதைகளை நட்டாள்."),
            ("மழைக்குப் பிறகு மீனா என்ன செய்யவில்லை?", "மழைக்குப் பிறகு மீனா செடிகளுக்குத் தண்ணீர் ஊற்றவில்லை."),
            ("மீனா யாருடன் செடிகளைப் பகிர்ந்தாள்?", "மீனா தன் நண்பன் அருணுடன் செடிகளைப் பகிர்ந்தாள்."),
        ],
        "te-IN" => [
            ("మీనా ఎన్ని విత్తనాలు నాటింది?", "మీనా మూడు విత్తనాలు నాటింది."),
            ("వర్షం తర్వాత మీనా ఏమి చేయలేదు?", "వర్షం తర్వాత మీనా మొక్కలకు నీళ్లు పోయలేదు."),
            ("మీనా ఎవరితో మొక్కలను పంచుకుంది?", "మీనా తన స్నేహితుడు అరుణ్‌తో మొక్కలను పంచుకుంది."),
        ],
        "ml-IN" => [
            ("മീന എത്ര വിത്തുകൾ നട്ടു?", "മീന മൂന്ന് വിത്തുകൾ നട്ടു."),
            ("മഴയ്ക്കുശേഷം മീന എന്താണ് ചെയ്യാതിരുന്നത്?", "മഴയ്ക്കുശേഷം മീന ചെടികൾക്ക് വെള്ളം ഒഴിച്ചില്ല."),
            ("മീന ആരുമായാണ് ചെടികൾ പങ്കിട്ടത്?", "മീന തന്റെ സുഹൃത്ത് അരുണുമായി ചെടികൾ പങ്കിട്ടു."),
        ],
        "kn-IN" => [
            ("ಮೀನಾ ಎಷ್ಟು ಬೀಜಗಳನ್ನು ನೆಟ್ಟಳು?", "ಮೀನಾ ಮೂರು ಬೀಜಗಳನ್ನು ನೆಟ್ಟಳು."),
            ("ಮಳೆಯ ನಂತರ ಮೀನಾ ಏನು ಮಾಡಲಿಲ್ಲ?", "ಮಳೆಯ ನಂತರ ಮೀನಾ ಗಿಡಗಳಿಗೆ ನೀರು ಹಾಕಲಿಲ್ಲ."),
            ("ಮೀನಾ ಯಾರೊಂದಿಗೆ ಗಿಡಗಳನ್ನು ಹಂಚಿಕೊಂಡಳು?", "ಮೀನಾ ತನ್ನ ಗೆಳೆಯ ಅರುಣ್ ಜೊತೆ ಗಿಡಗಳನ್ನು ಹಂಚಿಕೊಂಡಳು."),
        ],
        "bn-IN" => [
            ("মীনা কতটি বীজ রোপণ করেছিল?", "মীনা তিনটি বীজ রোপণ করেছিল।"),
            ("বৃষ্টির পরে মীনা কী করেনি?", "বৃষ্টির পরে মীনা গাছগুলিতে জল দেয়নি।"),
            ("মীনা কার সঙ্গে গাছগুলি ভাগ করে নিয়েছিল?", "মীনা তার বন্ধু অরুণের সঙ্গে গাছগুলি ভাগ করে নিয়েছিল।"),
        ],
        "mr-IN" => [
            ("मीनाने किती बिया लावल्या?", "मीनाने तीन बिया लावल्या."),
            ("पाऊस पडल्यानंतर मीनाने काय केले नाही?", "पाऊस पडल्यानंतर मीनाने रोपांना पाणी घातले नाही."),
            ("मीनाने कोणासोबत रोपे वाटून घेतली?", "मीनाने तिचा मित्र अरुण याच्यासोबत रोपे वाटून घेतली."),
        ],
        "gu-IN" => [
            ("મીનાએ કેટલાં બીજ વાવ્યાં?", "મીનાએ ત્રણ બીજ વાવ્યાં."),
            ("વરસાદ પછી મીનાએ શું ન કર્યું?", "વરસાદ પછી મીનાએ છોડને પાણી આપ્યું નહીં."),
            ("મીનાએ કોની સાથે છોડ વહેંચ્યા?", "મીનાએ તેના મિત્ર અરુણ સાથે છોડ વહેંચ્યા."),
        ],
        "pa-IN" => [
            ("ਮੀਨਾ ਨੇ ਕਿੰਨੇ ਬੀਜ ਬੀਜੇ?", "ਮੀਨਾ ਨੇ ਤਿੰਨ ਬੀਜ ਬੀਜੇ।"),
            ("ਮੀਂਹ ਪੈਣ ਤੋਂ ਬਾਅਦ ਮੀਨਾ ਨੇ ਕੀ ਨਹੀਂ ਕੀਤਾ?", "ਮੀਂਹ ਪੈਣ ਤੋਂ ਬਾਅਦ ਮੀਨਾ ਨੇ ਪੌਦਿਆਂ ਨੂੰ ਪਾਣੀ ਨਹੀਂ ਦਿੱਤਾ।"),
            ("ਮੀਨਾ ਨੇ ਕਿਸ ਨਾਲ ਪੌਦੇ ਵੰਡੇ?", "ਮੀਨਾ ਨੇ ਆਪਣੇ ਦੋਸਤ ਅਰੁਣ ਨਾਲ ਪੌਦੇ ਵੰਡੇ।"),
        ],
        "or-IN" => [
            ("ମୀନା କେତୋଟି ମଞ୍ଜି ପୋତିଲା?", "ମୀନା ତିନୋଟି ମଞ୍ଜି ପୋତିଲା।"),
            ("ବର୍ଷା ପରେ ମୀନା କ’ଣ କଲା ନାହିଁ?", "ବର୍ଷା ପରେ ମୀନା ଗଛଗୁଡ଼ିକୁ ପାଣି ଦେଲା ନାହିଁ।"),
            ("ମୀନା କାହା ସହିତ ଗଛଗୁଡ଼ିକ ବାଣ୍ଟିଲା?", "ମୀନା ତା’ର ବନ୍ଧୁ ଅରୁଣ ସହିତ ଗଛଗୁଡ଼ିକ ବାଣ୍ଟିଲା।"),
        ],
        _ => return None,
    };
    Some(fixture_facts().into_iter().zip(wording).map(|(mut fact, (question, evidence))| {
        fact.question = question.into();
        fact.evidence = evidence.into();
        fact
    }).collect())
}
#[derive(Debug, Clone, Serialize)]
pub struct PublicTurn {
    turn_id: Uuid,
    question: String,
    attempt: u8,
}
#[derive(Debug, Clone, Serialize)]
pub struct Reveal {
    source_quote: String,
    evidence: String,
    boxes: Vec<[f64; 4]>,
    signal: &'static str,
}
#[derive(Debug, Clone, Serialize)]
pub struct Reply {
    session_id: Uuid,
    parent_lang: String,
    phase: Phase,
    position: usize,
    #[serde(skip_serializing_if = "Option::is_none")]
    turn: Option<PublicTurn>,
    #[serde(skip_serializing_if = "Option::is_none")]
    reveal: Option<Reveal>,
}
#[derive(Clone)]
struct Receipt {
    event: Event,
    reply: Reply,
}
struct Session {
    id: Uuid,
    turn: Uuid,
    phase: Phase,
    index: usize,
    attempt: u8,
    last: Instant,
    receipts: HashMap<Uuid, Receipt>,
    audio_calls: u8,
    live: bool,
    cached_audio: HashMap<(usize, String), AudioCell>,
    facts: Vec<Fact>,
    parent_lang: String,
}
impl Session {
    #[cfg(test)]
    fn new() -> Self {
        Self::from_facts(fixture_facts(), "hi-IN".into(), false)
    }
    fn from_facts(facts: Vec<Fact>, parent_lang: String, live: bool) -> Self {
        Self {
            id: Uuid::new_v4(),
            turn: Uuid::new_v4(),
            phase: Phase::Asking,
            index: 0,
            attempt: 0,
            last: Instant::now(),
            receipts: HashMap::new(),
            audio_calls: 0,
            live,
            cached_audio: HashMap::new(),
            facts,
            parent_lang,
        }
    }
    fn reply(&self) -> Reply {
        let fact = self.facts.get(self.index);
        Reply {
            session_id: self.id,
            parent_lang: self.parent_lang.clone(),
            phase: self.phase,
            position: (self.index + 1).min(self.facts.len()),
            turn: fact.map(|f| PublicTurn {
                turn_id: self.turn,
                question: f.question.clone(),
                attempt: self.attempt,
            }),
            reveal: if self.phase == Phase::Revealed {
                fact.map(|f| Reveal {
                    source_quote: f.quote.clone(),
                    evidence: f.evidence.clone(),
                    boxes: f.boxes.clone(),
                    signal: "not_checked",
                })
            } else {
                None
            },
        }
    }
    fn next(&mut self) {
        self.index += 1;
        self.attempt = 0;
        self.turn = Uuid::new_v4();
        self.phase = if self.index == self.facts.len() {
            Phase::Done
        } else {
            Phase::Asking
        };
    }
    fn apply(&mut self, event: Event) -> Result<Reply, ApiError> {
        if let Some(r) = self.receipts.get(&event.event_id) {
            if r.event.turn_id == event.turn_id && r.event.kind == event.kind {
                return Ok(r.reply.clone());
            }
            return Err(ApiError::Conflict);
        }
        if event.turn_id != self.turn || self.receipts.len() >= 64 {
            return Err(ApiError::Conflict);
        }
        match (self.phase, event.kind) {
            (Phase::Asking, EventKind::QuestionPlayed) => self.phase = Phase::Waiting,
            (Phase::Waiting, EventKind::Answered) => self.phase = Phase::Revealed,
            (Phase::Waiting | Phase::Revealed, EventKind::Skip)
            | (Phase::Revealed, EventKind::Agree) => self.next(),
            (Phase::Revealed, EventKind::ReadAgain) if self.attempt == 0 => {
                self.attempt = 1;
                self.turn = Uuid::new_v4();
                self.phase = Phase::Asking;
            }
            (Phase::Revealed, EventKind::NotSure) => {}
            _ => return Err(ApiError::Conflict),
        }
        self.last = Instant::now();
        let reply = self.reply();
        self.receipts.insert(
            event.event_id,
            Receipt {
                event,
                reply: reply.clone(),
            },
        );
        Ok(reply)
    }
}
#[derive(Debug)]
enum ApiError {
    Missing,
    Conflict,
    Capacity,
    Invalid,
    Provider,
    AudioLimit,
    UnsupportedImage,
    Forbidden,
}
impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        let (status, code) = match self {
            Self::Forbidden => (StatusCode::FORBIDDEN, "photo_access_required"),
            Self::Missing => (StatusCode::NOT_FOUND, "session_not_found"),
            Self::Conflict => (StatusCode::CONFLICT, "invalid_transition"),
            Self::Capacity => (StatusCode::SERVICE_UNAVAILABLE, "capacity"),
            Self::Invalid => (StatusCode::BAD_REQUEST, "invalid_request"),
            Self::Provider => (StatusCode::SERVICE_UNAVAILABLE, "audio_unavailable"),
            Self::AudioLimit => (StatusCode::TOO_MANY_REQUESTS, "audio_limit"),
            Self::UnsupportedImage => (StatusCode::UNSUPPORTED_MEDIA_TYPE, "unsupported_image"),
        };
        (status, Json(serde_json::json!({"error":code}))).into_response()
    }
}
#[derive(Clone)]
pub struct App {
    sessions: Arc<Mutex<HashMap<Uuid, Session>>>,
    worker: Option<Arc<Worker>>,
    photo_code: Option<Arc<str>>,
    fixture_audio: Arc<HashMap<(usize, String), Arc<Vec<u8>>>>,
    audio_slots: Arc<Semaphore>,
    page_slots: Arc<Semaphore>,
    page_attempts: Arc<AtomicUsize>,
    total_audio: Arc<AtomicUsize>,
}
struct Worker {
    client: reqwest::Client,
    url: String,
    token: String,
}
impl Default for App {
    fn default() -> Self {
        Self {
            sessions: Arc::new(Mutex::new(HashMap::new())),
            worker: None,
            photo_code: None,
            fixture_audio: Arc::new(HashMap::new()),
            audio_slots: Arc::new(Semaphore::new(4)),
            page_slots: Arc::new(Semaphore::new(2)),
            page_attempts: Arc::new(AtomicUsize::new(0)),
            total_audio: Arc::new(AtomicUsize::new(0)),
        }
    }
}
impl App {
    pub fn with_worker(mut self, url: String, token: String) -> Result<Self, &'static str> {
        let parsed = reqwest::Url::parse(&url).map_err(|_| "invalid worker URL")?;
        if parsed.scheme() != "http" && parsed.scheme() != "https" {
            return Err("invalid worker scheme");
        }
        if token.len() < 24 {
            return Err("worker token too short");
        }
        let client = reqwest::Client::builder()
            .timeout(Duration::from_secs(65))
            .connect_timeout(Duration::from_secs(3))
            .redirect(reqwest::redirect::Policy::none())
            .build()
            .map_err(|_| "worker client")?;
        self.worker = Some(Arc::new(Worker {
            client,
            url: url.trim_end_matches('/').to_owned(),
            token,
        }));
        Ok(self)
    }
    pub fn with_photo_code(mut self, code: String) -> Result<Self, &'static str> {
        if code.len() < 16 || code.len() > 128 {
            return Err("invalid photo access code length");
        }
        self.photo_code = Some(Arc::from(code));
        Ok(self)
    }
    pub fn with_fixture_audio(mut self, dir: PathBuf) -> Result<Self, &'static str> {
        let mut clips = HashMap::new();
        for i in 0..fixture_facts().len() {
            for kind in ["question", "evidence"] {
                let file = dir.join(format!("{}-{}.wav", i + 1, kind));
                let metadata = std::fs::metadata(&file).map_err(|_| "missing fixture audio")?;
                if metadata.len() > MAX_AUDIO_BYTES as u64 {
                    return Err("fixture audio too large");
                }
                let bytes = std::fs::read(file).map_err(|_| "invalid fixture audio")?;
                if !valid_audio(&bytes) {
                    return Err("invalid fixture audio");
                }
                clips.insert((i, kind.to_owned()), Arc::new(bytes));
            }
        }
        self.fixture_audio = Arc::new(clips);
        Ok(self)
    }
    pub async fn purge(&self) {
        self.sessions
            .lock()
            .await
            .retain(|_, s| s.last.elapsed() < TTL);
    }
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Start {
    fixture_id: String,
    page_lang: String,
    parent_lang: String,
}
async fn start(
    State(app): State<App>,
    input: Result<Json<Start>, axum::extract::rejection::JsonRejection>,
) -> Result<Json<Reply>, ApiError> {
    let Json(data) = input.map_err(|_| ApiError::Invalid)?;
    if data.fixture_id != "garden" || data.page_lang != "ta-IN" {
        return Err(ApiError::Invalid);
    }
    let facts = fixture_for(&data.parent_lang).ok_or(ApiError::Invalid)?;
    let mut sessions = app.sessions.lock().await;
    sessions.retain(|_, s| s.last.elapsed() < TTL);
    if sessions.values().filter(|s| !s.live).count() >= MAX_FIXTURE_SESSIONS {
        return Err(ApiError::Capacity);
    }
    let s = Session::from_facts(facts, data.parent_lang, false);
    let reply = s.reply();
    sessions.insert(s.id, s);
    Ok(Json(reply))
}
async fn current(State(app): State<App>, Path(id): Path<Uuid>) -> Result<Json<Reply>, ApiError> {
    let mut m = app.sessions.lock().await;
    m.retain(|_, s| s.last.elapsed() < TTL);
    let s = m.get(&id).ok_or(ApiError::Missing)?;
    Ok(Json(s.reply()))
}
async fn event(
    State(app): State<App>,
    Path(id): Path<Uuid>,
    input: Result<Json<Event>, axum::extract::rejection::JsonRejection>,
) -> Result<Json<Reply>, ApiError> {
    let Json(e) = input.map_err(|_| ApiError::Invalid)?;
    let mut m = app.sessions.lock().await;
    m.retain(|_, s| s.last.elapsed() < TTL);
    Ok(Json(m.get_mut(&id).ok_or(ApiError::Missing)?.apply(e)?))
}
async fn remove(State(app): State<App>, Path(id): Path<Uuid>) -> StatusCode {
    app.sessions.lock().await.remove(&id);
    StatusCode::NO_CONTENT
}
fn valid_audio(bytes: &[u8]) -> bool {
    bytes.len() <= MAX_AUDIO_BYTES
        && bytes.starts_with(b"RIFF")
        && bytes.get(8..12) == Some(b"WAVE")
}
fn audio_response(bytes: &Arc<Vec<u8>>) -> Response {
    ([("content-type", "audio/wav")], bytes.as_ref().clone()).into_response()
}
// An anonymous sample can only return an already-generated clip. It never reaches Sarvam.
async fn audio(
    State(app): State<App>,
    Path((id, turn, kind)): Path<(Uuid, Uuid, String)>,
) -> Result<Response, ApiError> {
    let (text, language, cell) = {
        let mut sessions = app.sessions.lock().await;
        sessions.retain(|_, s| s.last.elapsed() < TTL);
        let s = sessions.get_mut(&id).ok_or(ApiError::Missing)?;
        if s.turn != turn {
            return Err(ApiError::Missing);
        }
        let f = s.facts.get(s.index).ok_or(ApiError::Missing)?;
        let text = match (kind.as_str(), s.phase) {
            ("question", Phase::Asking | Phase::Waiting | Phase::Revealed) => f.question.clone(),
            ("evidence", Phase::Revealed) => f.evidence.clone(),
            _ => return Err(ApiError::Missing),
        };
        let key = (s.index, kind.clone());
        if !s.live {
            // Existing optional clips are Hindi only; never return them for another language.
            if s.parent_lang != "hi-IN" { return Err(ApiError::Provider); }
            return app
                .fixture_audio
                .get(&key)
                .map(audio_response)
                .ok_or(ApiError::Provider);
        }
        let cell = s
            .cached_audio
            .entry(key)
            .or_insert_with(|| Arc::new(OnceCell::new()))
            .clone();
        (text, s.parent_lang.clone(), cell)
    };
    let bytes = cell
        .get_or_try_init(|| async {
            {
                let mut m = app.sessions.lock().await;
                let s = m
                    .get_mut(&id)
                    .filter(|s| s.last.elapsed() < TTL && s.turn == turn)
                    .ok_or(ApiError::Missing)?;
                if s.audio_calls >= 18 {
                    return Err(ApiError::AudioLimit);
                }
                s.audio_calls += 1;
            }
            let worker = app.worker.as_ref().ok_or(ApiError::Provider)?;
            let _permit = app
                .audio_slots
                .try_acquire()
                .map_err(|_| ApiError::AudioLimit)?;
            if app
                .total_audio
                .fetch_update(Ordering::Relaxed, Ordering::Relaxed, |n| {
                    (n < 180).then_some(n + 1)
                })
                .is_err()
            {
                return Err(ApiError::AudioLimit);
            }
            let mut response = worker
                .client
                .post(format!("{}/v1/speak", worker.url))
                .header("x-worker-token", &worker.token)
                .json(&serde_json::json!({"text":text,"language":language}))
                .send()
                .await
                .map_err(|_| ApiError::Provider)?;
            if !response.status().is_success()
                || response
                    .content_length()
                    .is_some_and(|n| n > MAX_AUDIO_BYTES as u64)
            {
                return Err(ApiError::Provider);
            }
            let mut bytes = Vec::new();
            while let Some(chunk) = response.chunk().await.map_err(|_| ApiError::Provider)? {
                if bytes.len() + chunk.len() > MAX_AUDIO_BYTES {
                    return Err(ApiError::Provider);
                }
                bytes.extend_from_slice(&chunk);
            }
            if !valid_audio(&bytes) {
                return Err(ApiError::Provider);
            }
            Ok(Arc::new(bytes))
        })
        .await?;
    // Revalidate every delivery, including cache hits waiting for an in-flight synthesis.
    let sessions = app.sessions.lock().await;
    let s = sessions
        .get(&id)
        .filter(|s| s.last.elapsed() < TTL && s.turn == turn)
        .ok_or(ApiError::Missing)?;
    if kind == "evidence" && s.phase != Phase::Revealed {
        return Err(ApiError::Missing);
    }
    Ok(audio_response(bytes))
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct PhotoLang {
    page_lang: String,
    parent_lang: String,
}
#[derive(Clone, Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct Paragraph {
    id: String,
    order: usize,
    text: String,
    #[serde(rename = "box")]
    bounding_box: [f64; 4],
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct PageReply {
    paragraphs: Vec<Paragraph>,
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct SourceEvidence {
    paragraph_id: String,
    quote: String,
    translated: String,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Candidate {
    id: String,
    kind: String,
    spoken: String,
    evidence: Vec<SourceEvidence>,
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct QuestionsReply {
    questions: Vec<Candidate>,
    dropped: Vec<serde_json::Value>,
}
fn clean_photo(data: &[u8]) -> Result<Vec<u8>, ApiError> {
    use image::{DynamicImage, ImageDecoder, ImageFormat, ImageReader};
    let mut reader = ImageReader::new(std::io::Cursor::new(data))
        .with_guessed_format()
        .map_err(|_| ApiError::UnsupportedImage)?;
    if !matches!(reader.format(), Some(ImageFormat::Jpeg | ImageFormat::Png)) {
        return Err(ApiError::UnsupportedImage);
    }
    let mut limits = image::Limits::default();
    limits.max_image_width = Some(8000);
    limits.max_image_height = Some(8000);
    limits.max_alloc = Some(128_000_000);
    reader.limits(limits);
    let mut decoder = reader
        .into_decoder()
        .map_err(|_| ApiError::UnsupportedImage)?;
    let (w, h) = decoder.dimensions();
    if u64::from(w) * u64::from(h) > 16_000_000 {
        return Err(ApiError::UnsupportedImage);
    }
    let orientation = decoder
        .orientation()
        .map_err(|_| ApiError::UnsupportedImage)?;
    let mut image = DynamicImage::from_decoder(decoder).map_err(|_| ApiError::UnsupportedImage)?;
    image.apply_orientation(orientation);
    let image = image.thumbnail(2000, 2000).to_rgb8();
    let mut out = Vec::new();
    image::codecs::jpeg::JpegEncoder::new_with_quality(&mut out, 85)
        .encode_image(&image)
        .map_err(|_| ApiError::UnsupportedImage)?;
    if out.len() > 4_000_000 {
        return Err(ApiError::UnsupportedImage);
    }
    Ok(out)
}
fn validate_questions(
    paragraphs: &[Paragraph],
    reply: QuestionsReply,
) -> Result<Vec<Fact>, ApiError> {
    if !(1..=3).contains(&reply.questions.len()) || reply.dropped.len() > 20 {
        return Err(ApiError::Provider);
    }
    let mut out = Vec::new();
    let mut seen = std::collections::HashSet::new();
    for q in reply.questions {
        if !seen.insert(q.id)
            || !["number", "name", "yes_no", "thing"].contains(&q.kind.as_str())
            || q.spoken.trim().is_empty()
            || q.spoken.chars().count() > 300
            || !(1..=2).contains(&q.evidence.len())
        {
            return Err(ApiError::Provider);
        }
        let mut quotes = Vec::new();
        let mut translations = Vec::new();
        let mut boxes = Vec::new();
        for e in q.evidence {
            let p = paragraphs
                .iter()
                .find(|p| p.id == e.paragraph_id)
                .ok_or(ApiError::Provider)?;
            if e.quote.is_empty()
                || !p.text.contains(&e.quote)
                || e.quote.chars().count() > 300
                || e.translated.trim().is_empty()
                || e.translated.chars().count() > 600
            {
                return Err(ApiError::Provider);
            }
            let b = p.bounding_box;
            if b.iter().any(|n| !n.is_finite() || *n < 0.0 || *n > 1.0)
                || b[0] >= b[2]
                || b[1] >= b[3]
            {
                return Err(ApiError::Provider);
            }
            quotes.push(e.quote);
            translations.push(e.translated);
            boxes.push(b);
        }
        out.push(Fact {
            question: q.spoken,
            quote: quotes.join("\n"),
            evidence: translations.join(" "),
            boxes,
        });
    }
    Ok(out)
}
async fn bounded_json<T: serde::de::DeserializeOwned>(
    mut resp: reqwest::Response,
) -> Result<T, ApiError> {
    if !resp.status().is_success() {
        return Err(ApiError::Provider);
    }
    let mut out = Vec::new();
    while let Some(chunk) = resp.chunk().await.map_err(|_| ApiError::Provider)? {
        if out.len() + chunk.len() > 128_000 {
            return Err(ApiError::Provider);
        }
        out.extend_from_slice(&chunk);
    }
    serde_json::from_slice(&out).map_err(|_| ApiError::Provider)
}
async fn photo(
    State(app): State<App>,
    query: Result<Query<PhotoLang>, axum::extract::rejection::QueryRejection>,
    headers: HeaderMap,
    body: Bytes,
) -> Result<Json<Reply>, ApiError> {
    let supplied = headers
        .get("x-photo-access-code")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    let allowed = app
        .photo_code
        .as_deref()
        .is_some_and(|code| bool::from(code.as_bytes().ct_eq(supplied.as_bytes())));
    if !allowed {
        return Err(ApiError::Forbidden);
    }
    let Query(lang) = query.map_err(|_| ApiError::Invalid)?;
    if !["ta-IN", "en-IN"].contains(&lang.page_lang.as_str())
        || lang.parent_lang != "hi-IN"
        || headers.get("x-story-consent").and_then(|v| v.to_str().ok())
            != Some("authorized-nonpersonal-page")
    {
        return Err(ApiError::Invalid);
    }
    let worker = app.worker.as_ref().ok_or(ApiError::Provider)?;
    let _permit = app
        .page_slots
        .try_acquire()
        .map_err(|_| ApiError::Capacity)?;
    {
        let mut sessions = app.sessions.lock().await;
        sessions.retain(|_, s| s.last.elapsed() < TTL);
        if sessions.values().filter(|s| s.live).count() >= MAX_PILOT_SESSIONS {
            return Err(ApiError::Capacity);
        }
    }
    let cleaned = tokio::task::spawn_blocking(move || clean_photo(&body))
        .await
        .map_err(|_| ApiError::UnsupportedImage)??;
    if app
        .page_attempts
        .fetch_update(Ordering::Relaxed, Ordering::Relaxed, |v| {
            if v < 30 { Some(v + 1) } else { None }
        })
        .is_err()
    {
        return Err(ApiError::AudioLimit);
    }
    let response = worker
        .client
        .post(format!("{}/v1/page", worker.url))
        .query(&[("lang", &lang.page_lang)])
        .header("x-worker-token", &worker.token)
        .header("content-type", "image/jpeg")
        .body(cleaned)
        .send()
        .await
        .map_err(|_| ApiError::Provider)?;
    let page: PageReply = bounded_json(response).await?;
    if !(1..=20).contains(&page.paragraphs.len())
        || page
            .paragraphs
            .iter()
            .any(|p| p.text.is_empty() || p.text.chars().count() > 600)
    {
        return Err(ApiError::Provider);
    }
    let response=worker.client.post(format!("{}/v1/questions",worker.url)).header("x-worker-token",&worker.token).json(&serde_json::json!({"page_lang":lang.page_lang,"parent_lang":lang.parent_lang,"paragraphs":page.paragraphs,"max_questions":3})).send().await.map_err(|_|ApiError::Provider)?;
    let reply: QuestionsReply = bounded_json(response).await?;
    let facts = validate_questions(&page.paragraphs, reply)?;
    let mut sessions = app.sessions.lock().await;
    sessions.retain(|_, s| s.last.elapsed() < TTL);
    if sessions.values().filter(|s| s.live).count() >= MAX_PILOT_SESSIONS {
        return Err(ApiError::Capacity);
    }
    let session = Session::from_facts(facts, lang.parent_lang, true);
    let reply = session.reply();
    sessions.insert(session.id, session);
    Ok(Json(reply))
}
async fn forbidden() -> StatusCode {
    StatusCode::FORBIDDEN
}
async fn health(State(app): State<App>) -> Json<serde_json::Value> {
    Json(
        serde_json::json!({"status":"ok","mode":if app.worker.is_some() {"worker_configured"} else {"fixture"},"child_recording":false,"fixture_audio_available":!app.fixture_audio.is_empty(),"fixture_parent_languages":FIXTURE_PARENT_LANGUAGES,"fixture_audio_languages":if app.fixture_audio.is_empty(){vec![]}else{vec!["hi-IN"]},"photo_enabled":app.worker.is_some() && app.photo_code.is_some()}),
    )
}
pub fn router(app: App) -> Router {
    Router::new()
        .route("/health", get(health))
        .route("/sessions", post(start))
        .route(
            "/sessions/photo",
            post(photo).layer(DefaultBodyLimit::max(4_000_000)),
        )
        .route("/sessions/{id}", get(current).delete(remove))
        .route("/sessions/{id}/events", post(event))
        .route("/sessions/{id}/recording", post(forbidden))
        .route("/sessions/{id}/turns/{turn}/audio/{kind}", get(audio))
        .with_state(app)
        .layer(DefaultBodyLimit::max(8192))
        .layer(axum::middleware::from_fn(
            |req, next: axum::middleware::Next| async move {
                let mut response = next.run(req).await;
                response
                    .headers_mut()
                    .insert("cache-control", HeaderValue::from_static("no-store"));
                response.headers_mut().insert(
                    "x-content-type-options",
                    HeaderValue::from_static("nosniff"),
                );
                response
            },
        ))
}
#[cfg(test)]
mod tests {
    use super::*;
    fn ev(s: &Session, k: EventKind) -> Event {
        Event {
            event_id: Uuid::new_v4(),
            turn_id: s.turn,
            kind: k,
        }
    }
    #[test]
    fn gates_reveal() {
        let mut s = Session::new();
        assert!(s.reply().reveal.is_none());
        assert!(s.apply(ev(&s, EventKind::Answered)).is_err());
        s.apply(ev(&s, EventKind::QuestionPlayed)).unwrap();
        assert!(s.reply().reveal.is_none());
        s.apply(ev(&s, EventKind::Answered)).unwrap();
        assert!(s.reply().reveal.is_some());
        s.apply(ev(&s, EventKind::ReadAgain)).unwrap();
        assert!(s.reply().reveal.is_none());
    }
    #[test]
    fn duplicate_is_idempotent() {
        let mut s = Session::new();
        let e = ev(&s, EventKind::QuestionPlayed);
        s.apply(e.clone()).unwrap();
        assert_eq!(s.apply(e).unwrap().phase, Phase::Waiting);
        let skip = ev(&s, EventKind::Skip);
        s.apply(skip.clone()).unwrap();
        s.apply(skip).unwrap();
        assert_eq!(s.index, 1);
    }
    #[test]
    fn stale_turn_fails() {
        let mut s = Session::new();
        let old = ev(&s, EventKind::Answered);
        s.apply(ev(&s, EventKind::QuestionPlayed)).unwrap();
        s.apply(ev(&s, EventKind::Skip)).unwrap();
        assert!(s.apply(old).is_err());
    }
    #[test]
    fn full_flow() {
        let mut s = Session::new();
        for _ in 0..3 {
            s.apply(ev(&s, EventKind::QuestionPlayed)).unwrap();
            s.apply(ev(&s, EventKind::Answered)).unwrap();
            s.apply(ev(&s, EventKind::Agree)).unwrap();
        }
        assert_eq!(s.phase, Phase::Done);
        assert!(s.reply().turn.is_none());
    }
    #[test]
    fn encoded_reply_hides_evidence() {
        let s = Session::new();
        let json = serde_json::to_string(&s.reply()).unwrap();
        assert!(!json.contains(&s.facts[0].quote));
        assert!(!json.contains(&s.facts[0].evidence));
        assert!(!json.contains("source_quote"));
    }
}
