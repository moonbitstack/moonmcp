///|
/// Custom errors for moonmcp, mirroring fastmcp/exceptions.py.
#derive(Debug, Eq)
pub(all) suberror McpError {
  /// A wire-format protocol error, already carrying a JSON-RPC code.
  Mcp(@types.ErrorData)
  /// Error in validating parameters or return values.
  Validation(String)
  /// Error in resource operations.
  Resource(String)
  /// Error in tool operations.
  Tool(String)
  /// Error in prompt operations.
  Prompt(String)
  /// Invalid signature for use with moonmcp.
  InvalidSignature(String)
  /// Error in client operations.
  Client(String)
  /// Object not found.
  NotFound(String)
  /// Object is disabled.
  Disabled(String)
  /// A templated resource parameter failed path-security screening.
  ///
  /// Surfaced to the client as an ordinary "not found" so a traversal
  /// attempt is indistinguishable from a request for a missing resource.
  ResourceSecurity(String)
  /// Error when an authorisation check fails.
  Authorisation(String)
  /// Authorisation failed because the token is missing required scopes.
  InsufficientScope(required_scopes~ : Array[String], message~ : String)
}

///|
/// Construct an `InsufficientScope` error with the standard message.
pub fn insufficient_scope(required_scopes : Array[String]) -> McpError {
  let named = if required_scopes.is_empty() {
    "(unknown)"
  } else {
    required_scopes.join(", ")
  }
  InsufficientScope(
    required_scopes~,
    message="Insufficient scope. Required: \{named}",
  )
}

///|
/// Translate a moonmcp error into a wire-format error payload.
///
/// `NotFound`, `Disabled` and `Validation` map to `invalid_params` (-32602);
/// an existing `Mcp` payload is returned unchanged so an explicit code chosen
/// upstream survives translation; everything else falls back to
/// `default_code` (`internal_error` by default).
pub fn to_mcp_error(
  exc : McpError,
  default_code~ : Int32 = @types.internal_error,
) -> @types.ErrorData {
  match exc {
    Mcp(data) => data
    NotFound(message) | Disabled(message) | Validation(message) =>
      { code: @types.invalid_params, message, data: None, }
    ResourceSecurity(message) =>
      { code: @types.invalid_params, message, data: None, }
    _ => { code: default_code, message: exc.message(), data: None, }
  }
}

///|
/// Map a moonmcp error to its wire-format JSON-RPC error code.
pub fn McpError::code(
  self : McpError,
  default_code~ : Int32 = @types.internal_error,
) -> Int32 {
  to_mcp_error(self, default_code~).code
}

///|
/// Render the human-readable message carried by the error.
pub fn McpError::message(self : McpError) -> String {
  match self {
    Mcp(data) => data.message
    Validation(message)
    | Resource(message)
    | Tool(message)
    | Prompt(message)
    | InvalidSignature(message)
    | Client(message)
    | NotFound(message)
    | Disabled(message)
    | ResourceSecurity(message)
    | Authorisation(message) => message
    InsufficientScope(message~, ..) => message
  }
}

///|
/// The message alone, as a person reads it.
pub impl Show for McpError with fn output(self, logger) {
  logger.write_string(self.message())
}

///|
pub extend McpError with Show::{to_string, output}

///|
pub extend McpError with Debug::{to_repr}

///|
pub impl @moonward.ErrorClassified for McpError with fn error_class(self) -> @moonward.ErrorClass {
  match self {
    Mcp(data) =>
      if data.code == -32000 {
        Exceeded
      } else if data.code == @types.invalid_params ||
        data.code == @types.invalid_request ||
        data.code == @types.parse_error {
        Refused
      } else {
        Broken
      }
    Validation(_)
    | InvalidSignature(_)
    | NotFound(_)
    | Disabled(_)
    | ResourceSecurity(_)
    | Authorisation(_)
    | InsufficientScope(..) => Refused
    Resource(_) | Tool(_) | Prompt(_) | Client(_) => Broken
  }
}

///|
pub extend McpError with Eq::{not_equal, equal}
