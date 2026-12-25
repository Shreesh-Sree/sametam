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
