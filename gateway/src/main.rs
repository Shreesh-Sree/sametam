use sametam_gateway::{App, router};
#[tokio::main]
async fn main() {
    let mut app = App::default();
    let sample_only = std::env::var("SAMETAM_SAMPLE_ONLY").as_deref() == Ok("1");
    if !sample_only {
        if let (Ok(url), Ok(token)) = (std::env::var("WORKER_URL"), std::env::var("WORKER_TOKEN")) {
            app = app.with_worker(url, token).expect("worker configuration");
        }
        if let Ok(code) = std::env::var("PHOTO_ACCESS_CODE") {
            app = app
                .with_photo_code(code)
                .expect("photo access code configuration");
        }
    }
    if let Ok(dir) = std::env::var("FIXTURE_AUDIO_DIR") {
        app = app
            .with_fixture_audio(dir.into())
            .expect("fixture audio configuration");
    }
    let sweeper = app.clone();
    tokio::spawn(async move {
        let mut timer = tokio::time::interval(std::time::Duration::from_secs(30));
        loop {
            timer.tick().await;
            sweeper.purge().await;
        }
    });
    let bind = std::env::var("SAMETAM_BIND").unwrap_or_else(|_| "127.0.0.1:8080".into());
    let listener = tokio::net::TcpListener::bind(bind).await.expect("listen");
    axum::serve(listener, router(app)).await.expect("serve");
}
