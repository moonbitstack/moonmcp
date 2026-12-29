///|
/// moonmcp settings, mirroring fastmcp/settings.py.
fn to_upper_ascii(value : String) -> String {
  let buf = StringBuilder::StringBuilder()
  for ch in value {
    buf.write_char(ch.to_ascii_uppercase())
  }
  buf.to_string()
}

///|
fn to_lower_ascii(value : String) -> String {
  let buf = StringBuilder::StringBuilder()
  for ch in value {
    buf.write_char(ch.to_ascii_lowercase())
  }
  buf.to_string()
}

///|
/// The largest inline content this library accepts: ten mebibytes.
pub let ten_mb_in_bytes : Int32 = 1024 * 1024 * 10

///|
/// How much a server says about its own work, from debug to critical.
#derive(Debug, Eq)
pub(all) enum LogLevel {
  Debug
  Info
  Warning
  Error
  Critical
}

///|
pub fn LogLevel::to_wire(self : LogLevel) -> String {
  match self {
    Debug => "DEBUG"
    Info => "INFO"
    Warning => "WARNING"
    Error => "ERROR"
    Critical => "CRITICAL"
  }
}

///|
/// The log level a settings file names, or `None` for an unknown one.
pub fn log_level_from_wire(value : String) -> LogLevel? {
  match to_upper_ascii(value) {
    "DEBUG" => Some(Debug)
    "INFO" => Some(Info)
    "WARNING" => Some(Warning)
    "ERROR" => Some(Error)
    "CRITICAL" => Some(Critical)
    _ => None
  }
}

///|
/// How moonmcp's native telemetry behaves.
#derive(Debug, Eq)
pub(all) enum TelemetryMode {
  Native
  PropagationOnly
  Off
}

///|
pub fn TelemetryMode::to_wire(self : TelemetryMode) -> String {
  match self {
    Native => "native"
    PropagationOnly => "propagation_only"
    Off => "off"
  }
}

///|
/// The telemetry mode a settings file names, or `None` for an unknown one.
pub fn telemetry_mode_from_wire(value : String) -> TelemetryMode? {
  match value {
    "native" => Some(Native)
    "propagation_only" => Some(PropagationOnly)
    "off" => Some(Off)
    _ => None
  }
}

///|
/// The transport a client configuration names for a server.
#derive(Debug, Eq)
pub(all) enum TransportKind {
  Stdio
  Http
  Sse
  StreamableHttp
}

///|
pub fn TransportKind::to_wire(self : TransportKind) -> String {
  match self {
    Stdio => "stdio"
    Http => "http"
    Sse => "sse"
    StreamableHttp => "streamable-http"
  }
}

///|
/// The transport a settings file or a client configuration names, or `None`
/// for one this library does not speak.
pub fn transport_kind_from_wire(value : String) -> TransportKind? {
  match value {
    "stdio" => Some(Stdio)
    "http" => Some(Http)
    "sse" => Some(Sse)
    "streamable-http" => Some(StreamableHttp)
    _ => None
  }
}

///|
/// When the tool looks for a newer version of itself.
#derive(Debug, Eq)
pub(all) enum CheckForUpdates {
  Stable
  Prerelease
  Off
}

///|
/// How long an idle session is kept: the server's choice, never, or a number of seconds.
#derive(Debug, Eq)
pub(all) enum SessionIdleTimeout {
  Auto
  Never
  Seconds(Double)
}

///|
/// The `http_session_idle_timeout` wire forms: `"auto"`, `"none"`, or a number.
pub fn SessionIdleTimeout::to_wire(self : SessionIdleTimeout) -> String {
  match self {
    Auto => "auto"
    Never => "none"
    Seconds(s) => s.to_string()
  }
}

///|
/// The idle timeout a settings file names: a number of seconds, or the
/// words this library knows.
pub fn session_idle_timeout_from_wire(value : String) -> SessionIdleTimeout? {
  match to_lower_ascii(value) {
    "auto" => Some(Auto)
    "none" => Some(Never)
    _ => {
      let parsed = Ok(@string.parse_double(value)) catch { _ => Err(()) }
      if parsed is Ok(seconds) {
        Some(Seconds(seconds))
      } else {
        None
      }
    }
  }
}

///|
/// Everything the framework reads from `FASTMCP_*` environment variables.
#derive(Debug, Eq)
pub(all) struct Settings {
  home : String
  oauth_encryption_key : String?
  test_mode : Bool
  log_enabled : Bool
  log_level : LogLevel
  enable_rich_logging : Bool
  enable_rich_tracebacks : Bool
  deprecation_warnings : Bool
  telemetry_mode : TelemetryMode
  client_init_timeout : Double?
  client_disconnect_timeout : Double
  transport : TransportKind
  host : String
  port : Int32
  sse_path : String
  message_path : String
  streamable_http_path : String
  debug : Bool
  mask_error_details : Bool
  client_log_level : @types.LoggingLevel?
  strict_input_validation : Bool
  ssrf_trust_proxy : Bool
  server_dependencies : Array[String]
  json_response : Bool
  stateless_http : Bool
  http_host_origin_protection : Bool
  http_allowed_hosts : Array[String]?
  http_allowed_origins : Array[String]?
  http_session_idle_timeout : SessionIdleTimeout
  mounted_components_raise_on_load_error : Bool
  show_server_banner : Bool
  check_for_updates : CheckForUpdates
}

///|
pub fn Settings::new() -> Settings {
  {
    home: ".moonmcp",
    oauth_encryption_key: None,
    test_mode: false,
    log_enabled: true,
    log_level: Info,
    enable_rich_logging: true,
    enable_rich_tracebacks: true,
    deprecation_warnings: true,
    telemetry_mode: Native,
    client_init_timeout: None,
    client_disconnect_timeout: 5,
    transport: Stdio,
    host: "127.0.0.1",
    port: 8000,
    sse_path: "/sse",
    message_path: "/messages/",
    streamable_http_path: "/mcp",
    debug: false,
    mask_error_details: false,
    client_log_level: None,
    strict_input_validation: false,
    ssrf_trust_proxy: false,
    server_dependencies: [],
    json_response: false,
    stateless_http: false,
    http_host_origin_protection: false,
    http_allowed_hosts: None,
    http_allowed_origins: None,
    http_session_idle_timeout: Auto,
    mounted_components_raise_on_load_error: false,
    show_server_banner: true,
    check_for_updates: Stable,
  }
}
