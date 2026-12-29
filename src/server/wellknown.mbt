// RFC 9728 OAuth 2.0 Protected Resource Metadata endpoint.

///|
/// Standard well-known path for OAuth 2.0 Protected Resource Metadata.
pub let protected_resource_path : String = "/.well-known/oauth-protected-resource"

///|
/// RFC 9728 metadata document advertised by an MCP HTTP server.
#derive(Debug, Eq)
pub(all) struct ProtectedResourceMetadata {
  resource : String
  authorization_servers : Array[String]
  scopes_supported : Array[String]
  bearer_methods_supported : Array[String]
  dpop_signing_alg_values_supported : Array[String]
}

///|
/// Construct metadata for a protected MCP resource server.
pub fn ProtectedResourceMetadata::new(
  resource~ : String,
  authorization_servers~ : Array[String],
  scopes_supported~ : Array[String] = [],
  bearer_methods_supported~ : Array[String] = ["header"],
  dpop_signing_alg_values_supported~ : Array[String] = ["ES256", "RS256"],
) -> ProtectedResourceMetadata {
  {
    resource,
    authorization_servers,
    scopes_supported,
    bearer_methods_supported,
    dpop_signing_alg_values_supported,
  }
}

///|
/// Serialize RFC 9728 metadata to JSON.
pub fn ProtectedResourceMetadata::to_json(
  self : ProtectedResourceMetadata,
) -> Json {
  let obj : Map[String, Json] = Map([
    ("resource", Json::string(self.resource)),
    (
      "authorization_servers",
      Json::array(self.authorization_servers.map(Json::string)),
    ),
    (
      "bearer_methods_supported",
      Json::array(self.bearer_methods_supported.map(Json::string)),
    ),
  ])
  if !self.scopes_supported.is_empty() {
    obj["scopes_supported"] = Json::array(
      self.scopes_supported.map(Json::string),
    )
  }
  if !self.dpop_signing_alg_values_supported.is_empty() {
    obj["dpop_signing_alg_values_supported"] = Json::array(
      self.dpop_signing_alg_values_supported.map(Json::string),
    )
  }
  Json(obj)
}

///|
/// Answer `GET /.well-known/oauth-protected-resource` over ASGI.
pub async fn serve_protected_resource(
  metadata : ProtectedResourceMetadata,
  send : @moonasgi.Send,
) -> Unit {
  let body = @utf8.encode(@moonjson.dumps(metadata.to_json()))
  send(
    HttpResponseStart(
      status=200,
      headers=[
        ("content-type", "application/json"),
        ("cache-control", "no-store"),
      ],
      trailers=false,
    ),
  )
  send(HttpResponseBody(body~, more_body=false))
}

///|
pub extend ProtectedResourceMetadata with Debug::{to_repr}

///|
pub extend ProtectedResourceMetadata with Eq::{not_equal, equal}
