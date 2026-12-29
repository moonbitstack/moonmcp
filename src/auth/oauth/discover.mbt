///|
async fn Oauth::discover(
  self : Oauth,
  hinted : String?,
) -> (@auth.Resource?, @auth.Server) raise @auth.Refused {
  let resource = match self.resource {
    Some(resource) => Some(resource)
    None => {
      let found = discover_resource(self.resource_url, hinted)
      self.resource = found
      found
    }
  }
  let authorization_server = match resource {
    Some(resource) if !resource.authorization_servers.is_empty() =>
      resource.authorization_servers[0]
    _ => @auth.origin_of(self.resource_url)
  }
  match self.server {
    Some(server) => (resource, server)
    None => {
      let server = match discover_server(authorization_server) {
        Some(server) => server
        None =>
          if resource is None {
            // Nothing published anywhere: the endpoints MCP named before it
            // pointed at RFC 8414.
            @auth.Server::at_root(authorization_server)
          } else {
            raise @auth.Refused(
              message="\{authorization_server} publishes no authorization server metadata",
            )
          }
      }
      self.server = Some(server)
      (resource, server)
    }
  }
}

///|
/// The protected resource metadata, if the resource publishes one: the first
/// document that answers with success.
#warnings("-unused_error_type")
async fn discover_resource(
  resource_url : String,
  hinted : String?,
) -> @auth.Resource? raise @auth.Refused {
  for probe in @auth.Resource::probes(resource_url, hinted?) {
    let json = fetch_json(probe)
    guard json is Some(json) else { continue }
    let resource : @auth.Resource? = try @auth.Resource::parse(json) catch {
      _ => None
    } noraise {
      resource => Some(resource)
    }
    guard resource is Some(resource) else { continue }
    return Some(resource)
  }
  None
}

///|
/// The authorization server metadata, if it publishes one: RFC 8414 first, then
/// the two OpenID Connect spellings.
#warnings("-unused_error_type")
async fn discover_server(
  authorization_server : String,
) -> @auth.Server? raise @auth.Refused {
  for probe in @auth.Server::probes(authorization_server) {
    let json = fetch_json(probe)
    guard json is Some(json) else { continue }
    let server : @auth.Server? = try @auth.Server::parse(json) catch {
      _ => None
    } noraise {
      server => Some(server)
    }
    guard server is Some(server) else { continue }
    return Some(server)
  }
  None
}

///|
/// The JSON `url` answers with, or nothing: a document that does not load is
/// one to skip, not one to stop for.
#warnings("-unused_error_type")
async fn fetch_json(url : String) -> Json? raise @auth.Refused {
  let reply : Reply? = try get(url) catch {
    _ => None
  } noraise {
    reply => Some(reply)
  }
  guard reply is Some(reply) && reply.ok() else { return None }
  try json_of(reply) catch {
    _ => None
  } noraise {
    json => Some(json)
  }
}

///|
/// The registration to use: the configured one, a URL client identifier when
/// the server offers them, else a registration made now.
async fn Oauth::establish(
  self : Oauth,
  server : @auth.Server,
) -> @auth.Registration raise @auth.Refused {
  match self.registration {
    Some(registration) => registration
    None => {
      let registration = match self.pre_registered {
        Some(registration) => registration
        None =>
          match
            (server.client_id_metadata_document_supported, self.metadata_url) {
            (true, Some(url)) =>
              // SEP-991: the identifier is the document itself, and the server
              // reads what it needs from it.
              (
                {
                  client_id: url,
                  client_secret: None,
                  token_endpoint_auth_method: Some("none"),
                } : @auth.Registration)
            _ => self.register(server)
          }
      }
      self.registration = Some(registration)
      registration
    }
  }
}

///|
/// Register with `server`, asking for `scope` so that the registration covers
/// it.
async fn Oauth::register(
  self : Oauth,
  server : @auth.Server,
) -> @auth.Registration raise @auth.Refused {
  guard server.registration_endpoint is Some(endpoint) else {
    raise @auth.Refused(
      message="the authorization server offers no registration endpoint, and no credentials were configured",
    )
  }
  let body = @moonjson.dumps(Json(self.metadata.body()))
  let reply = post(endpoint, body, kind="application/json")
  if !reply.ok() {
    raise @auth.Refused(
      message="registration failed: HTTP \{reply.code}: \{reply.body}",
    )
  }
  @auth.Registration::parse(json_of(reply))
}

///|
/// Ask the token endpoint for a token, authenticating the client the way the
/// server and the registration agree on.
async fn tokens_of(
  server : @auth.Server,
  registration : @auth.Registration,
  form : Array[(String, String)],
  assertion : Assertion?,
  now : Int64,
) -> @auth.Tokens raise @auth.Refused {
  // A client that holds a signing key says so with an assertion; one that holds
  // a secret says so with HTTP Basic, a body field, or nothing at all.
  let credentials = @auth.Credentials::select(
    registration,
    server.token_endpoint_auth_methods_supported,
  )
  let pairs = match assertion {
    Some(assertion) => [..form, ..assertion.form(audience=server.issuer, now~)]
    None => [..form, ..@auth.Credentials::form(credentials, registration)]
  }
  let authorization = match assertion {
    Some(_) => None
    None => @auth.Credentials::authorization(credentials, registration)
  }
  let reply = post(
    server.token_endpoint,
    @auth.form_encode(pairs),
    authorization?,
  )
  if !reply.ok() {
    raise @auth.Refused(
      message="the token endpoint answered HTTP \{reply.code}: \{reply.body}",
    )
  }
  @auth.Tokens::parse(json_of(reply))
}
