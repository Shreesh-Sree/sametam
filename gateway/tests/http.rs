use axum::{
    Json, Router,
    body::{Body, to_bytes},
    http::{Request, StatusCode},
    routing::post,
};
use sametam_gateway::{App, router};
use serde_json::{Value, json};
use std::sync::{
    Arc,
    atomic::{AtomicUsize, Ordering},
};
use tower::ServiceExt;
use uuid::Uuid;

async fn request(
    app: &Router,
    method: &str,
    path: &str,
    body: Option<Value>,
) -> (StatusCode, Value) {
    let req = Request::builder()
        .method(method)
        .uri(path)
        .header("content-type", "application/json")
        .body(
            body.map(|v| Body::from(v.to_string()))
                .unwrap_or_else(Body::empty),
        )
        .unwrap();
    let res = app.clone().oneshot(req).await.unwrap();
    assert_eq!(res.headers().get("cache-control").unwrap(), "no-store");
    let status = res.status();
    let bytes = to_bytes(res.into_body(), 1_000_000).await.unwrap();
    (
        status,
        serde_json::from_slice(&bytes).unwrap_or(Value::Null),
    )
}
#[tokio::test]
async fn text_preview_health_reports_audio_unavailable() {
    let app = router(App::default());
    let (status, reply) = request(&app, "GET", "/health", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(reply["fixture_audio_available"], false);
    assert_eq!(reply["photo_enabled"], false);
}
#[tokio::test]
async fn full_http_flow_and_delete() {
    let app = router(App::default());
    let (status, mut reply) = request(
        &app,
        "POST",
        "/sessions",
        Some(json!({"fixture_id":"garden","page_lang":"ta-IN","parent_lang":"hi-IN"})),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert!(reply.get("reveal").is_none());
    let path = format!("/sessions/{}", reply["session_id"].as_str().unwrap());
    let events = format!("{path}/events");
    let turn = reply["turn"]["turn_id"].clone();
    let eid = Uuid::new_v4();
    assert_eq!(
        request(
            &app,
            "POST",
            &events,
            Some(json!({"event_id":eid,"turn_id":turn,"kind":"answered"}))
        )
        .await
        .0,
        StatusCode::CONFLICT
    );
    assert_eq!(
        request(
            &app,
            "GET",
            &format!("{path}/turns/{}/audio/evidence", turn.as_str().unwrap()),
            None
        )
        .await
        .0,
        StatusCode::NOT_FOUND
    );
    reply = request(
        &app,
        "POST",
        &events,
        Some(json!({"event_id":Uuid::new_v4(),"turn_id":turn,"kind":"question_played"})),
    )
    .await
    .1;
    assert_eq!(reply["phase"], "waiting");
    assert!(reply.get("reveal").is_none());
    reply = request(
        &app,
        "POST",
        &events,
        Some(json!({"event_id":Uuid::new_v4(),"turn_id":turn,"kind":"answered"})),
    )
    .await
    .1;
    assert_eq!(reply["phase"], "revealed");
    assert!(reply["reveal"]["source_quote"].is_string());
    assert_eq!(
        request(&app, "POST", &format!("{path}/recording"), None)
            .await
            .0,
        StatusCode::FORBIDDEN
    );
    assert_eq!(
        request(&app, "DELETE", &path, None).await.0,
        StatusCode::NO_CONTENT
    );
    assert_eq!(
        request(&app, "GET", &path, None).await.0,
        StatusCode::NOT_FOUND
    );
}
#[tokio::test]
async fn malformed_body_is_not_echoed() {
    let app = router(App::default());
    let (status,body)=request(&app,"POST","/sessions",Some(json!({"fixture_id":"CHILD_SECRET_7","page_lang":"ta-IN","parent_lang":"hi-IN","extra":"CHILD_SECRET_7"}))).await;
    assert_eq!(status, StatusCode::BAD_REQUEST);
    assert!(!body.to_string().contains("CHILD_SECRET"));
}

#[tokio::test]
async fn mocked_worker_photo_and_audio_end_to_end() {
    let calls = Arc::new(AtomicUsize::new(0));
    let c = calls.clone();
    let worker=Router::new().route("/v1/page",post(||async{Json(json!({"paragraphs":[{"id":"p1","order":1,"text":"Mina planted three seeds.","box":[0.1,0.1,0.9,0.2]}]}))}))
 .route("/v1/questions",post(||async{Json(json!({"questions":[{"id":"q1","kind":"number","spoken":"How many?","evidence":[{"paragraphId":"p1","quote":"Mina planted three seeds.","translated":"Three seeds."}]}],"dropped":[]}))}))
 .route("/v1/speak",post(move||{let c=c.clone();async move{c.fetch_add(1,Ordering::Relaxed);([("content-type","audio/wav")],b"RIFF\0\0\0\0WAVE".to_vec())}}));
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    let handle = tokio::spawn(async move { axum::serve(listener, worker).await.unwrap() });
    let app = router(
        App::default()
            .with_worker(
                format!("http://{addr}"),
                "test-token-24-characters-long".into(),
            )
            .unwrap()
            .with_photo_code("test-photo-code-123456".into())
            .unwrap(),
    );
    let mut jpeg = Vec::new();
    let img = image::RgbImage::new(800, 600);
    image::codecs::jpeg::JpegEncoder::new(&mut jpeg)
        .encode_image(&img)
        .unwrap();
    let req = Request::builder()
        .method("POST")
        .uri("/sessions/photo?page_lang=en-IN&parent_lang=hi-IN")
        .header("x-story-consent", "authorized-nonpersonal-page")
        .header("x-photo-access-code", "test-photo-code-123456")
        .header("content-type", "image/jpeg")
        .body(Body::from(jpeg))
        .unwrap();
    let res = app.clone().oneshot(req).await.unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    let reply: Value =
        serde_json::from_slice(&to_bytes(res.into_body(), 100_000).await.unwrap()).unwrap();
    let path = format!("/sessions/{}", reply["session_id"].as_str().unwrap());
    let turn = reply["turn"]["turn_id"].clone();
    let audio = format!("{path}/turns/{}/audio/evidence", turn.as_str().unwrap());
    assert!(reply.get("reveal").is_none());
    assert_eq!(
        request(&app, "GET", &audio, None).await.0,
        StatusCode::NOT_FOUND
    );
    assert_eq!(calls.load(Ordering::Relaxed), 0);
    for kind in ["question_played", "answered"] {
        assert_eq!(
            request(
                &app,
                "POST",
                &format!("{path}/events"),
                Some(json!({"event_id":Uuid::new_v4(),"turn_id":turn,"kind":kind}))
            )
            .await
            .0,
            StatusCode::OK
        );
    }
    let res = app
        .clone()
        .oneshot(Request::builder().uri(audio).body(Body::empty()).unwrap())
        .await
        .unwrap();
    assert_eq!(res.status(), StatusCode::OK);
    assert_eq!(res.headers()["content-type"], "audio/wav");
    assert_eq!(calls.load(Ordering::Relaxed), 1);
    handle.abort();
}

#[tokio::test]
async fn public_photo_disabled_by_default() {
    let app = router(App::default());
    let response = app
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/sessions/photo?page_lang=en-IN&parent_lang=hi-IN")
                .header("x-story-consent", "authorized-nonpersonal-page")
                .body(Body::from("fake"))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(response.status(), StatusCode::FORBIDDEN);
}

#[tokio::test]
async fn multilingual_fixture_three_turns_exact_source_and_language_gate() {
    let app = router(App::default());
    let source = [
        "மீனா மூன்று விதைகளை நட்டாள்.",
        "மழைக்குப் பிறகு மீனா செடிகளுக்குத் தண்ணீர் ஊற்றவில்லை.",
        "மீனா தன் நண்பன் அருணுடன் செடிகளைப் பகிர்ந்தாள்.",
    ];
    let cases = [
        ("hi-IN", ["मीना ने कितने बीज बोए?", "बारिश के बाद मीना ने क्या नहीं किया?", "मीना ने किसके साथ पौधे बाँटे?"], ["मीना ने तीन बीज बोए।", "बारिश के बाद मीना ने पौधों को पानी नहीं दिया।", "मीना ने अपने दोस्त अरुण के साथ पौधे बाँटे।"]),
        ("ta-IN", ["மீனா எத்தனை விதைகளை நட்டாள்?", "மழைக்குப் பிறகு மீனா என்ன செய்யவில்லை?", "மீனா யாருடன் செடிகளைப் பகிர்ந்தாள்?"], source),
        ("te-IN", ["మీనా ఎన్ని విత్తనాలు నాటింది?", "వర్షం తర్వాత మీనా ఏమి చేయలేదు?", "మీనా ఎవరితో మొక్కలను పంచుకుంది?"], ["మీనా మూడు విత్తనాలు నాటింది.", "వర్షం తర్వాత మీనా మొక్కలకు నీళ్లు పోయలేదు.", "మీనా తన స్నేహితుడు అరుణ్‌తో మొక్కలను పంచుకుంది."]),
        ("ml-IN", ["മീന എത്ര വിത്തുകൾ നട്ടു?", "മഴയ്ക്കുശേഷം മീന എന്താണ് ചെയ്യാതിരുന്നത്?", "മീന ആരുമായാണ് ചെടികൾ പങ്കിട്ടത്?"], ["മീന മൂന്ന് വിത്തുകൾ നട്ടു.", "മഴയ്ക്കുശേഷം മീന ചെടികൾക്ക് വെള്ളം ഒഴിച്ചില്ല.", "മീന തന്റെ സുഹൃത്ത് അരുണുമായി ചെടികൾ പങ്കിട്ടു."]),
        ("kn-IN", ["ಮೀನಾ ಎಷ್ಟು ಬೀಜಗಳನ್ನು ನೆಟ್ಟಳು?", "ಮಳೆಯ ನಂತರ ಮೀನಾ ಏನು ಮಾಡಲಿಲ್ಲ?", "ಮೀನಾ ಯಾರೊಂದಿಗೆ ಗಿಡಗಳನ್ನು ಹಂಚಿಕೊಂಡಳು?"], ["ಮೀನಾ ಮೂರು ಬೀಜಗಳನ್ನು ನೆಟ್ಟಳು.", "ಮಳೆಯ ನಂತರ ಮೀನಾ ಗಿಡಗಳಿಗೆ ನೀರು ಹಾಕಲಿಲ್ಲ.", "ಮೀನಾ ತನ್ನ ಗೆಳೆಯ ಅರುಣ್ ಜೊತೆ ಗಿಡಗಳನ್ನು ಹಂಚಿಕೊಂಡಳು."]),
        ("bn-IN", ["মীনা কতটি বীজ রোপণ করেছিল?", "বৃষ্টির পরে মীনা কী করেনি?", "মীনা কার সঙ্গে গাছগুলি ভাগ করে নিয়েছিল?"], ["মীনা তিনটি বীজ রোপণ করেছিল।", "বৃষ্টির পরে মীনা গাছগুলিতে জল দেয়নি।", "মীনা তার বন্ধু অরুণের সঙ্গে গাছগুলি ভাগ করে নিয়েছিল।"]),
        ("mr-IN", ["मीनाने किती बिया लावल्या?", "पाऊस पडल्यानंतर मीनाने काय केले नाही?", "मीनाने कोणासोबत रोपे वाटून घेतली?"], ["मीनाने तीन बिया लावल्या.", "पाऊस पडल्यानंतर मीनाने रोपांना पाणी घातले नाही.", "मीनाने तिचा मित्र अरुण याच्यासोबत रोपे वाटून घेतली."]),
        ("gu-IN", ["મીનાએ કેટલાં બીજ વાવ્યાં?", "વરસાદ પછી મીનાએ શું ન કર્યું?", "મીનાએ કોની સાથે છોડ વહેંચ્યા?"], ["મીનાએ ત્રણ બીજ વાવ્યાં.", "વરસાદ પછી મીનાએ છોડને પાણી આપ્યું નહીં.", "મીનાએ તેના મિત્ર અરુણ સાથે છોડ વહેંચ્યા."]),
        ("pa-IN", ["ਮੀਨਾ ਨੇ ਕਿੰਨੇ ਬੀਜ ਬੀਜੇ?", "ਮੀਂਹ ਪੈਣ ਤੋਂ ਬਾਅਦ ਮੀਨਾ ਨੇ ਕੀ ਨਹੀਂ ਕੀਤਾ?", "ਮੀਨਾ ਨੇ ਕਿਸ ਨਾਲ ਪੌਦੇ ਵੰਡੇ?"], ["ਮੀਨਾ ਨੇ ਤਿੰਨ ਬੀਜ ਬੀਜੇ।", "ਮੀਂਹ ਪੈਣ ਤੋਂ ਬਾਅਦ ਮੀਨਾ ਨੇ ਪੌਦਿਆਂ ਨੂੰ ਪਾਣੀ ਨਹੀਂ ਦਿੱਤਾ।", "ਮੀਨਾ ਨੇ ਆਪਣੇ ਦੋਸਤ ਅਰੁਣ ਨਾਲ ਪੌਦੇ ਵੰਡੇ।"]),
        ("or-IN", ["ମୀନା କେତୋଟି ମଞ୍ଜି ପୋତିଲା?", "ବର୍ଷା ପରେ ମୀନା କ’ଣ କଲା ନାହିଁ?", "ମୀନା କାହା ସହିତ ଗଛଗୁଡ଼ିକ ବାଣ୍ଟିଲା?"], ["ମୀନା ତିନୋଟି ମଞ୍ଜି ପୋତିଲା।", "ବର୍ଷା ପରେ ମୀନା ଗଛଗୁଡ଼ିକୁ ପାଣି ଦେଲା ନାହିଁ।", "ମୀନା ତା’ର ବନ୍ଧୁ ଅରୁଣ ସହିତ ଗଛଗୁଡ଼ିକ ବାଣ୍ଟିଲା।"]),
    ];
    let (_, health) = request(&app, "GET", "/health", None).await;
    assert_eq!(health["fixture_parent_languages"], json!(["hi-IN","ta-IN","te-IN","ml-IN","kn-IN","bn-IN","mr-IN","gu-IN","pa-IN","or-IN"]));
    assert_eq!(health["fixture_audio_languages"], json!([]));
    for (language, questions, meanings) in cases {
        let (status, mut reply) = request(&app, "POST", "/sessions", Some(json!({"fixture_id":"garden","page_lang":"ta-IN","parent_lang":language}))).await;
        assert_eq!(status, StatusCode::OK);
        let path = format!("/sessions/{}", reply["session_id"].as_str().unwrap());
        let event_path = format!("{path}/events");
        for i in 0..3 {
            assert_eq!(reply["parent_lang"], language);
            assert_eq!(reply["turn"]["question"], questions[i]);
            assert_eq!(reply["phase"], "asking");
            assert!(reply.get("reveal").is_none());
            let turn = reply["turn"]["turn_id"].clone();
            for quote in source { assert!(!reply.to_string().contains(quote)); }
            assert_eq!(request(&app,"GET",&format!("{path}/turns/{}/audio/question",turn.as_str().unwrap()),None).await.0,StatusCode::SERVICE_UNAVAILABLE);
            assert_eq!(request(&app,"POST",&event_path,Some(json!({"event_id":Uuid::new_v4(),"turn_id":turn,"kind":"answered"}))).await.0,StatusCode::CONFLICT);
            reply=request(&app,"POST",&event_path,Some(json!({"event_id":Uuid::new_v4(),"turn_id":turn,"kind":"question_played"}))).await.1;
            assert_eq!(reply["phase"],"waiting");assert!(reply.get("reveal").is_none());
            reply=request(&app,"POST",&event_path,Some(json!({"event_id":Uuid::new_v4(),"turn_id":turn,"kind":"answered"}))).await.1;
            assert_eq!(reply["parent_lang"],language);
            assert_eq!(reply["reveal"]["source_quote"],source[i]);
            assert_eq!(reply["reveal"]["evidence"],meanings[i]);
            for j in 0..3 { if j != i { assert!(!reply.to_string().contains(source[j])); } }
            reply=request(&app,"POST",&event_path,Some(json!({"event_id":Uuid::new_v4(),"turn_id":turn,"kind":"agree"}))).await.1;
        }
        assert_eq!(reply["phase"],"done");
        assert_eq!(request(&app,"DELETE",&path,None).await.0,StatusCode::NO_CONTENT);
        assert_eq!(request(&app,"GET",&path,None).await.0,StatusCode::NOT_FOUND);
    }
    for language in ["as-IN","ur-IN","od-IN","en-IN","xx-IN","HI-IN"] {
        assert_eq!(request(&app,"POST","/sessions",Some(json!({"fixture_id":"garden","page_lang":"ta-IN","parent_lang":language}))).await.0,StatusCode::BAD_REQUEST);
    }
    assert_eq!(request(&app,"POST","/sessions",Some(json!({"fixture_id":"garden","page_lang":"te-IN","parent_lang":"te-IN"}))).await.0,StatusCode::BAD_REQUEST);
}


#[tokio::test]
async fn hindi_fixture_clips_never_return_for_other_parent_languages() {
    let directory=std::env::temp_dir().join(format!("sametam-mock-clips-{}",Uuid::new_v4()));
    std::fs::create_dir(&directory).unwrap();
    for i in 1..=3 {
        for kind in ["question","evidence"] {
            std::fs::write(directory.join(format!("{i}-{kind}.wav")), b"RIFF\0\0\0\0WAVE").unwrap();
        }
    }
    let app=router(App::default().with_fixture_audio(directory.clone()).unwrap());
    std::fs::remove_dir_all(directory).unwrap();
    let (_, health)=request(&app,"GET","/health",None).await;
    assert_eq!(health["fixture_audio_languages"],json!(["hi-IN"]));
    for language in ["hi-IN","ta-IN","te-IN","ml-IN","kn-IN","bn-IN","mr-IN","gu-IN","pa-IN","or-IN"] {
        let (_, reply)=request(&app,"POST","/sessions",Some(json!({"fixture_id":"garden","page_lang":"ta-IN","parent_lang":language}))).await;
        let path=format!("/sessions/{}/turns/{}/audio/question",reply["session_id"].as_str().unwrap(),reply["turn"]["turn_id"].as_str().unwrap());
        assert_eq!(request(&app,"GET",&path,None).await.0,if language=="hi-IN" {StatusCode::OK} else {StatusCode::SERVICE_UNAVAILABLE});
    }
}
