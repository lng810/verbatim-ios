#[cfg(target_os = "ios")]
unsafe extern "C" {
    fn verbatim_ios_sync_state(
        token: *const std::ffi::c_char,
        device_id: *const std::ffi::c_char,
        manual_terms_json: *const std::ffi::c_char,
        is_dark: bool,
        trailing_space: bool,
        haptics_enabled: bool,
        translate_language: *const std::ffi::c_char,
    );
    fn verbatim_ios_clear_token();
    fn verbatim_ios_open_settings();
    fn verbatim_ios_start_mic_session();
    fn verbatim_ios_get_token() -> *mut std::ffi::c_char;
    fn verbatim_ios_free_string(ptr: *mut std::ffi::c_char);
}

#[tauri::command]
fn get_ios_session_token() -> String {
    #[cfg(target_os = "ios")]
    unsafe {
        let ptr = verbatim_ios_get_token();
        if ptr.is_null() {
            return String::new();
        }
        let s = std::ffi::CStr::from_ptr(ptr).to_string_lossy().into_owned();
        verbatim_ios_free_string(ptr);
        return s;
    }
    #[cfg(not(target_os = "ios"))]
    String::new()
}

#[tauri::command]
fn sync_ios_state(
    token: String,
    device_id: String,
    manual_terms_json: String,
    is_dark: bool,
    trailing_space: bool,
    clear_token: Option<bool>,
    haptics_enabled: Option<bool>,
    translate_language: Option<String>,
) {
    #[cfg(target_os = "ios")]
    unsafe {
        if clear_token.unwrap_or(false) {
            verbatim_ios_clear_token();
        }
        let c_token = std::ffi::CString::new(token).unwrap_or_default();
        let c_device = std::ffi::CString::new(device_id).unwrap_or_default();
        let c_terms = std::ffi::CString::new(manual_terms_json).unwrap_or_default();
        let c_language = std::ffi::CString::new(translate_language.unwrap_or_default()).unwrap_or_default();
        verbatim_ios_sync_state(
            c_token.as_ptr(),
            c_device.as_ptr(),
            c_terms.as_ptr(),
            is_dark,
            trailing_space,
            haptics_enabled.unwrap_or(true),
            c_language.as_ptr(),
        );
    }
    #[cfg(not(target_os = "ios"))]
    let _ = (token, device_id, manual_terms_json, is_dark, trailing_space, clear_token, haptics_enabled, translate_language);
}

#[tauri::command]
fn open_ios_settings() {
    #[cfg(target_os = "ios")]
    unsafe {
        verbatim_ios_open_settings();
    }
}

#[cfg(target_os = "ios")]
fn dispatch_deep_link(app: &tauri::AppHandle, raw_url: &str) {
    use tauri::Manager;
    if raw_url.starts_with("verbatim://dictate/start") {
        unsafe {
            verbatim_ios_start_mic_session();
        }
        return;
    }
    if let Some(window) = app.get_webview_window("main") {
        if raw_url.starts_with("verbatim://signin") {
            let _ = window.eval("window.dispatchEvent(new CustomEvent('verbatim-open-signin'));");
            return;
        }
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
    let builder = tauri::Builder::default()
        .plugin(tauri_plugin_opener::init())
        .invoke_handler(tauri::generate_handler![sync_ios_state, get_ios_session_token, open_ios_settings]);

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
