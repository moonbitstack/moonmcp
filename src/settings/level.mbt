///|
fn env_str(key : String) -> String? {
  @env.get_env_var("FASTMCP_\{to_upper_ascii(key)}")
}

///|
fn env_bool(key : String) -> Bool? {
  match env_str(key) {
    Some(value) =>
      match to_lower_ascii(value) {
        "true" | "1" | "yes" | "on" => Some(true)
        "false" | "0" | "no" | "off" => Some(false)
        _ => None
      }
    None => None
  }
}

///|
fn env_int(key : String) -> Int32? {
  match env_str(key) {
    Some(value) => {
      let parsed = Ok(@string.parse_int(value)) catch { _ => Err(()) }
      if parsed is Ok(v) {
        Some(v)
      } else {
        None
      }
    }
    None => None
  }
}

///|
fn env_double(key : String) -> Double? {
  match env_str(key) {
    Some(value) => {
      let parsed = Ok(@string.parse_double(value)) catch { _ => Err(()) }
      if parsed is Ok(v) {
        Some(v)
      } else {
        None
      }
    }
    None => None
  }
}

///|
fn env_str_array(key : String) -> Array[String]? {
  match env_str(key) {
    Some(value) =>
      Some(value.split(",").map(fn(part) { part.to_owned() }).collect())
    None => None
  }
}

///|
/// Load settings, applying `FASTMCP_*` environment overrides.
pub fn Settings::from_env() -> Settings {
  let settings = Settings::new()
  {
    home: env_str("HOME").unwrap_or(settings.home),
    oauth_encryption_key: env_str("OAUTH_ENCRYPTION_KEY"),
    test_mode: env_bool("TEST_MODE").unwrap_or(false),
    log_enabled: env_bool("LOG_ENABLED").unwrap_or(true),
    log_level: match env_str("LOG_LEVEL").map(log_level_from_wire) {
      Some(Some(level)) => level
      _ => Info
    },
    enable_rich_logging: env_bool("ENABLE_RICH_LOGGING").unwrap_or(true),
    enable_rich_tracebacks: env_bool("ENABLE_RICH_TRACEBACKS").unwrap_or(true),
    deprecation_warnings: env_bool("DEPRECATION_WARNINGS").unwrap_or(true),
    telemetry_mode: match
      env_str("TELEMETRY_MODE").map(telemetry_mode_from_wire) {
      Some(Some(mode)) => mode
      _ => Native
    },
    client_init_timeout: match env_double("CLIENT_INIT_TIMEOUT") {
      Some(0) => None
      timeout => timeout
    },
    client_disconnect_timeout: env_double("CLIENT_DISCONNECT_TIMEOUT").unwrap_or(
      5,
    ),
    transport: match env_str("TRANSPORT").map(transport_kind_from_wire) {
      Some(Some(kind)) => kind
      _ => Stdio
    },
    host: env_str("HOST").unwrap_or("127.0.0.1"),
    port: env_int("PORT").unwrap_or(8000),
    sse_path: env_str("SSE_PATH").unwrap_or("/sse"),
    message_path: env_str("MESSAGE_PATH").unwrap_or("/messages/"),
    streamable_http_path: env_str("STREAMABLE_HTTP_PATH").unwrap_or("/mcp"),
    debug: env_bool("DEBUG").unwrap_or(false),
    mask_error_details: env_bool("MASK_ERROR_DETAILS").unwrap_or(false),
    client_log_level: match
      env_str("CLIENT_LOG_LEVEL").map(@types.logging_level_from_wire) {
      Some(Some(level)) => Some(level)
      _ => None
    },
    strict_input_validation: env_bool("STRICT_INPUT_VALIDATION").unwrap_or(
      false,
    ),
    ssrf_trust_proxy: env_bool("SSRF_TRUST_PROXY").unwrap_or(false),
    server_dependencies: env_str_array("SERVER_DEPENDENCIES").unwrap_or([]),
    json_response: env_bool("JSON_RESPONSE").unwrap_or(false),
    stateless_http: env_bool("STATELESS_HTTP").unwrap_or(false),
    http_host_origin_protection: env_bool("HTTP_HOST_ORIGIN_PROTECTION").unwrap_or(
      false,
    ),
    http_allowed_hosts: env_str_array("HTTP_ALLOWED_HOSTS"),
    http_allowed_origins: env_str_array("HTTP_ALLOWED_ORIGINS"),
    http_session_idle_timeout: match
      env_str("HTTP_SESSION_IDLE_TIMEOUT").map(session_idle_timeout_from_wire) {
      Some(Some(timeout)) => timeout
      _ => Auto
    },
    mounted_components_raise_on_load_error: env_bool(
      "MOUNTED_COMPONENTS_RAISE_ON_LOAD_ERROR",
    ).unwrap_or(false),
    show_server_banner: env_bool("SHOW_SERVER_BANNER").unwrap_or(true),
    check_for_updates: match env_str("CHECK_FOR_UPDATES") {
      Some("prerelease") => Prerelease
      Some("off") => Off
      _ => Stable
    },
  }
}

///|
pub extend CheckForUpdates with Debug::{to_repr}

///|
pub extend CheckForUpdates with Eq::{not_equal, equal}

///|
pub extend LogLevel with Debug::{to_repr}

///|
pub extend LogLevel with Eq::{not_equal, equal}

///|
pub extend SessionIdleTimeout with Debug::{to_repr}

///|
pub extend SessionIdleTimeout with Eq::{not_equal, equal}

///|
pub extend Settings with Debug::{to_repr}

///|
pub extend Settings with Eq::{not_equal, equal}

///|
/// Default server settings preset.
pub let settings : Settings = Settings::new()

///|
pub extend TelemetryMode with Debug::{to_repr}

///|
pub extend TelemetryMode with Eq::{not_equal, equal}

///|
pub extend TransportKind with Debug::{to_repr}

///|
pub extend TransportKind with Eq::{not_equal, equal}
