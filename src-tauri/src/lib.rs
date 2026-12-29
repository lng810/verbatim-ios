#[cfg(target_os = "ios")]
fn dispatch_deep_link(app: &tauri::AppHandle, raw_url: &str) {
    use tauri::Manager;
    if let Some(window) = app.get_webview_window("main") {
        let json_url = serde_json::to_string(raw_url).unwrap_or_else(|_| "\"\"".to_string());
        let js = format!(
            "window.dispatchEvent(new CustomEvent('verbatim-oauth-callback', {{ detail: {} }}));",
            json_url
        );
        let _ = window.eval(&js);
    }
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let builder = tauri::Builder::default().plugin(tauri_plugin_opener::init());

    #[cfg(target_os = "ios")]
    let builder = builder
        .plugin(tauri_plugin_deep_link::init())
        .setup(|app| {
            use tauri_plugin_deep_link::DeepLinkExt;

            let handle = app.handle().clone();
            if let Ok(Some(urls)) = app.deep_link().get_current() {
                for url in urls {
                    let s = url.to_string();
                    if s.starts_with("verbatim://") {
                        dispatch_deep_link(&handle, &s);
                    }
                }
            }

            let handle = app.handle().clone();
            app.deep_link().on_open_url(move |event| {
                for url in event.urls() {
                    let s = url.to_string();
                    if s.starts_with("verbatim://") {
                        dispatch_deep_link(&handle, &s);
                    }
                }
            });

            Ok(())
        });

    builder
        .run(tauri::generate_context!())
        .expect("error while running Verbatim mobile");
}
