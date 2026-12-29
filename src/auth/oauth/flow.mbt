// The client side of MCP's authorization section: find the resource's
// metadata, find its authorization server, register, send the user to
// authorize, and exchange what comes back for a token.
//
// The flow is written as one call — `Oauth::renew` — because that is how a
// transport uses it: a request comes back `401` or `403`, and the transport
// asks for a token and sends the request again. Everything a caller may want to
// see afterwards is a method on the same object.

///|
/// A client of one protected resource: what it is called, where the browser
/// comes back to, and how it presents the authorization URL to whoever is
/// sitting in front of it.
///
/// One object holds the flow's whole state — the documents it discovered, the
/// registration it obtained, the token it was given — so a second `renew` after
/// a `403` only asks for what the new challenge names.
pub struct Oauth {
  resource_url : String
  metadata : @auth.Metadata
  redirect_uri : String
  scope : String?
  pre_registered : @auth.Registration?
  metadata_url : String?
  grant : @auth.Grant
  assertion : Assertion?
  present : async (String) -> String
  clock : () -> Int64
  priv mut resource : @auth.Resource?
  priv mut server : @auth.Server?
  priv mut registration : @auth.Registration?
  priv mut tokens : @auth.Tokens?
  // What the token in hand was granted, which is the ceiling a refresh may not
  // go over: the response's own `scope`, or what the authorization asked for
  // when the response names none.
  priv mut granted_scope : String?
  priv mut good_until : Int64?
  priv mut rounds : Int32
}

///|
/// A client for `resource_url`. `present` is handed the authorization URL and
/// answers with the URL the browser was sent back to, or the empty string when
/// the user gave up; opening a browser and listening on a loopback port for the
/// redirect is the caller's business, because only the caller knows whether
/// there is a person there at all.
///
/// `metadata_url` is the HTTPS document a URL client identifier points at; it
/// is used when the authorization server advertises
/// `client_id_metadata_document_supported`, and dynamic registration is used
/// otherwise. `pre_registered` is what a deployment hands out instead: when it
/// is set, nothing is registered.
pub fn Oauth::new(
  resource_url~ : String,
  client_name~ : String = "moonmcp",
  redirect_uri~ : String = "http://127.0.0.1:53682/callback",
  scope? : String,
  pre_registered? : @auth.Registration,
  metadata_url? : String,
  grant~ : @auth.Grant = AuthorizationCode,
  assertion? : Assertion,
  present~ : async (String) -> String,
  clock~ : () -> Int64 = fn() { @async.now() / 1_000L },
) -> Oauth {
  {
    resource_url,
    metadata: @auth.Metadata::new(
      client_name~,
      redirect_uris=[redirect_uri],
      scope?,
      token_endpoint_auth_method=if pre_registered is Some(_) {
        "client_secret_basic"
      } else {
        "none"
      },
    ),
    redirect_uri,
    scope,
    pre_registered,
    metadata_url,
    grant,
    assertion,
    present,
    clock,
    resource: None,
    server: None,
    registration: None,
    tokens: None,
    granted_scope: None,
    good_until: None,
    rounds: 0,
  }
}

///|
/// The token to send as a bearer, if one has been obtained.
pub fn Oauth::bearer(self : Oauth) -> String? {
  self.tokens.map(tokens => tokens.access_token)
}

///|
/// The registration in force: issued by the server, or the one configured.
pub fn Oauth::registration(self : Oauth) -> @auth.Registration? {
  self.registration
}

///|
/// The authorization server's metadata, once discovered.
pub fn Oauth::server(self : Oauth) -> @auth.Server? {
  self.server
}

///|
/// When the token stops being good, seconds since the epoch, if it said.
pub fn Oauth::good_until(self : Oauth) -> Int64? {
  self.good_until
}

///|
/// The scope the last authorization request asked for.
pub fn Oauth::scope(self : Oauth) -> String? {
  self.scope
}

///|
/// How many authorization requests this client has made: the number a retry
/// limit is set against.
pub fn Oauth::rounds(self : Oauth) -> Int32 {
  self.rounds
}

///|
/// Get a token for what `challenge` asks for, replacing any token held. False
/// when the flow did not finish — the caller then sends what it has, or gives
/// up, rather than looping.
///
/// Three rounds is the ceiling: a server that keeps refusing with a new scope
/// would otherwise be asked forever.
pub async fn Oauth::renew(self : Oauth, challenge? : @auth.Challenge) -> Bool {
  if self.rounds >= 3 {
    return false
  }
  // A token that can be refreshed is refreshed: one request, no browser, no
  // person. Anything a refresh cannot do — there is no refresh token, the
  // server refused it, or the challenge asks for a scope this token never had
  // — falls through to the full flow.
  if self.refresh(challenge?) {
    return true
  }
  self.authorize(challenge?) catch {
    _ => return false
  }
  true
}

///|
/// Get a new access token from the refresh token, without a person in front of
/// the client. False when there is nothing to refresh with or the server
/// refused, which is the caller's cue to authorize again.
///
/// A refresh keeps the scope it was granted (RFC 6749 §6), so a challenge that
/// asks for a larger one is not answered here: the caller is sent through
/// authorization instead, where a scope can be widened.
pub async fn Oauth::refresh(self : Oauth, challenge? : @auth.Challenge) -> Bool {
  let fresh : @auth.Tokens? = try self.refresh_once(challenge) catch {
    _ => None
  } noraise {
    tokens => Some(tokens)
  }
  guard fresh is Some(fresh) else { return false }
  let renewed = match self.tokens {
    Some(held) => held.renewed(fresh)
    None => fresh
  }
  self.tokens = Some(renewed)
  self.granted_scope = match renewed.scope {
    Some(scope) => Some(scope)
    None => self.granted_scope
  }
  self.good_until = renewed.good_until((self.clock)())
  true
}

///|
/// The refresh request itself, or a refusal: no token held, no refresh token in
/// it, no authorization server discovered yet, or a scope the challenge asks for
/// that this token cannot give.
async fn Oauth::refresh_once(
  self : Oauth,
  challenge : @auth.Challenge?,
) -> @auth.Tokens raise @auth.Refused {
  let held = match self.tokens {
    Some(tokens) => tokens
    None => raise @auth.Refused(message="no token to refresh")
  }
  let refresh_token = match held.refresh_token {
    Some(token) => token
    None => raise @auth.Refused(message="the token carries no refresh token")
  }
  if !@auth.scope_within(
      @auth.scope_for(challenge, self.resource, self.scope),
      self.granted_scope,
    ) {
    raise @auth.Refused(
      message="the challenge asks for a scope this token was not granted",
    )
  }
  let server = match self.server {
    Some(server) => server
    None =>
      raise @auth.Refused(message="no authorization server discovered yet")
  }
  let registration = match self.registration {
    Some(registration) => registration
    None => raise @auth.Refused(message="no registration to refresh with")
  }
  tokens_of(
    server,
    registration,
    @auth.refresh_form(
      refresh_token~,
      resource?=self.resource_indicator(self.resource),
    ),
    self.assertion,
    (self.clock)(),
  )
}

///|
/// Run the flow once. `challenge` is what the server said when it refused, when
/// it said anything.
pub async fn Oauth::authorize(
  self : Oauth,
  challenge? : @auth.Challenge,
) -> Unit raise @auth.Refused {
  self.rounds += 1
  let (resource, server) = self.discover(
    match challenge {
      Some(challenge) => challenge.resource_metadata
      None => None
    },
  )
  match resource {
    Some(resource) =>
      // RFC 8707: a resource that names another origin is not this resource,
      // and a token minted for it would be handed to the wrong server.
      if !@auth.same_origin(resource.resource, self.resource_url) {
        raise @auth.Refused(
          message="the protected resource metadata names \{resource.resource}, not \{self.resource_url}",
        )
      }
    None => ()
  }
  let scope = @auth.with_offline_access(
    @auth.scope_for(challenge, resource, self.scope),
    server,
    self.grant,
  )
  let registration = self.establish(server)
  let tokens = match self.grant {
    ClientCredentials =>
      tokens_of(
        server,
        registration,
        @auth.client_credentials_form(
          resource?=self.resource_indicator(resource),
          scope?,
        ),
        self.assertion,
        (self.clock)(),
      )
    AuthorizationCode => {
      let pkce = @auth.Pkce::new()
      let state = @auth.new_state()
      let url = @auth.authorize_url(
        server,
        registration,
        self.redirect_uri,
        state,
        pkce,
        scope?,
        resource?=self.resource_indicator(resource),
      )
      let redirected = (self.present)(url) catch { _ => "" }
      if redirected.is_empty() {
        raise @auth.Refused(message="the authorization was not completed")
      }
      let redirect = @auth.Redirect::parse(redirected)
      match redirect.state {
        Some(got) =>
          if got != state {
            raise @auth.Refused(
              message="the redirect carried state \{got}, not the \{state} that was sent",
            )
          }
        None => ()
      }
      tokens_of(
        server,
        registration,
        @auth.authorization_code_form(
          code=redirect.code,
          redirect_uri=self.redirect_uri,
          verifier=pkce.verifier,
          resource?=self.resource_indicator(resource),
          scope?,
        ),
        self.assertion,
        (self.clock)(),
      )
    }
  }
  self.tokens = Some(tokens)
  self.granted_scope = match tokens.scope {
    Some(scope) => Some(scope)
    None => scope
  }
  self.good_until = tokens.good_until((self.clock)())
}

///|
/// The resource indicator to send: what the metadata calls the resource, which
/// is the identifier the server will check the token against.
fn Oauth::resource_indicator(
  self : Oauth,
  resource : @auth.Resource?,
) -> String? {
  ignore(self)
  match resource {
    Some(resource) => Some(resource.resource)
    None => None
  }
}

///|
/// Find the resource's metadata and the authorization server's. The resource's
/// may be absent — a 2025-03-26 server has none — and then the server's own
/// origin is the authorization server.
