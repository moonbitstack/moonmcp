///|
/// The credentials a scenario hands to the client through the environment.
fn registration_of(context : Map[String, Json]) -> @auth.Registration {
  {
    client_id: text_in(context, "client_id"),
    client_secret: match context.get("client_secret") {
      Some(String(secret)) => Some(secret)
      _ => None
    },
    token_endpoint_auth_method: None,
  }
}

///|
/// A field of the conformance context.
fn text_in(context : Map[String, Json], key : String) -> String {
  match context.get(key) {
    Some(String(value)) => value
    _ => abort("the scenario's context has no \{key}")
  }
}

///|
/// Fetch the authorization URL without following it, and give back where it
/// points: the redirect that carries the code. A browser does this by hand; a
/// conformance run has nobody to ask.
async fn authorize_and_take_code(url : String) -> String {
  let client = @net.Client::Client(@auth.origin_of(url)) catch {
    _ => return ""
  }
  defer client.close()
  let response = client.get(@auth.target_of(url), extra_headers={
    "accept": "text/html",
  }) catch {
    _ => return ""
  }
  match header_of(response.headers, "location") {
    Some(location) => location
    None => ""
  }
}

///|
/// One header of a reply, whatever its case.
fn header_of(headers : @net.Headers, name : String) -> String? {
  for pair in headers {
    if pair.0.to_string().to_lower() == name.to_lower() {
      return Some(pair.1)
    }
  }
  None
}

///|
/// Connect as a client that holds credentials, listing the tools and calling
/// the suite's tool; the transport asks for a token whenever the server says
/// it needs one.
async fn authorized(url : String, oauth : @oauth.Oauth) -> Unit {
  let client = @client.Client::connect(
    @http.Http::new(
      url,
      version=protocol_version,
      token=fn() { oauth.bearer() },
      renew=async fn(status, header) {
        ignore(status)
        oauth.renew(challenge?=@auth.Challenge::parse(header))
      },
    ),
    name=client_name,
    version="1.0.0",
    protocol_version~,
    handlers=handlers(),
  )
  ignore(client.list_tools())
  ignore(client.call_tool("test-tool", arguments=Map([])))
  client.close()
}

///|
/// The client-credentials scenario, authenticating with a signed assertion.
async fn client_credentials_jwt(
  url : String,
  context : Map[String, Json],
) -> Unit {
  let assertion = @oauth.Assertion::es256(
    client_id=text_in(context, "client_id"),
    private_key=text_in(context, "private_key_pem"),
  ) catch {
    @auth.Refused(message~) => abort(message)
  }
  let oauth = @oauth.Oauth::new(
    resource_url=url,
    client_name~,
    redirect_uri~,
    grant=ClientCredentials,
    assertion~,
    pre_registered={
      client_id: text_in(context, "client_id"),
      client_secret: None,
      token_endpoint_auth_method: Some("private_key_jwt"),
    },
    present=authorize_and_take_code,
  )
  ignore(oauth.authorize())
  with_token(url, oauth)
}

///|
/// The client-credentials scenario, authenticating with a shared secret.
async fn client_credentials_basic(
  url : String,
  context : Map[String, Json],
) -> Unit {
  let oauth = @oauth.Oauth::new(
    resource_url=url,
    client_name~,
    redirect_uri~,
    grant=ClientCredentials,
    pre_registered={
      client_id: text_in(context, "client_id"),
      client_secret: Some(text_in(context, "client_secret")),
      token_endpoint_auth_method: Some("client_secret_basic"),
    },
    present=authorize_and_take_code,
  )
  ignore(oauth.authorize())
  with_token(url, oauth)
}

///|
/// Connect with the token a non-interactive flow already obtained.
async fn with_token(url : String, oauth : @oauth.Oauth) -> Unit {
  let client = @client.Client::connect(
    @http.Http::new(url, version=protocol_version, token=fn() { oauth.bearer() }),
    name=client_name,
    version="1.0.0",
    protocol_version~,
    handlers=handlers(),
  )
  ignore(client.list_tools())
  ignore(client.call_tool("test-tool", arguments=Map([])))
  client.close()
}

///|
/// SEP-990: an identity provider's ID token becomes an authorization grant at
/// the authorization server, and that grant becomes the access token the MCP
/// server takes.
async fn cross_app(url : String, context : Map[String, Json]) -> Unit {
  // The resource and the authorization server, from the protected resource
  // metadata both sides agree on.
  let prm_url = @auth.origin_of(url) +
    "/.well-known/oauth-protected-resource/mcp"
  let prm = @auth.Resource::parse(@oauth.json_of(@oauth.get(prm_url)))
  let authorization_server = prm.authorization_servers[0]
  let server = @auth.Server::parse(
    @oauth.json_of(
      @oauth.get(
        authorization_server + "/.well-known/oauth-authorization-server",
      ),
    ),
  )
  // The ID token is exchanged at the identity provider for an ID-JAG, and the
  // ID-JAG for an access token at the authorization server.
  let exchange = @oauth.post(
    text_in(context, "idp_token_endpoint"),
    @auth.form_encode([
      ("grant_type", "urn:ietf:params:oauth:grant-type:token-exchange"),
      ("requested_token_type", "urn:ietf:params:oauth:token-type:id-jag"),
      // The grant is for the authorization server, which is what the identity
      // provider addresses it to.
      ("audience", server.issuer),
      ("resource", prm.resource),
      ("subject_token", text_in(context, "idp_id_token")),
      ("subject_token_type", "urn:ietf:params:oauth:token-type:id_token"),
      ("client_id", text_in(context, "idp_client_id")),
    ]),
  )
  let exchange_body = @oauth.json_of(exchange)
  let id_jag = match field_of(exchange_body, "access_token") {
    Some(token) => token
    _ => abort("the identity provider returned no ID-JAG: \{exchange.body}")
  }
  let client_id = text_in(context, "client_id")
  let client_secret = text_in(context, "client_secret")
  let pair = "\{@auth.percent_encode(client_id)}:\{@auth.percent_encode(client_secret)}"
  let access = @oauth.post(
    authorization_server + "/token",
    @auth.form_encode([
      ("grant_type", "urn:ietf:params:oauth:grant-type:jwt-bearer"),
      ("assertion", id_jag),
    ]),
    authorization="Basic " +
      @base64.encode(@utf8.encode(pair)[:], kind=Std, padding=true),
  )
  let access_body = @oauth.json_of(access)
  let token = match field_of(access_body, "access_token") {
    Some(token) => token
    _ => abort("the authorization server returned no token: \{access.body}")
  }
  let client = @client.Client::connect(
    @http.Http::new(url, version=protocol_version, token=fn() { Some(token) }),
    name=client_name,
    version="1.0.0",
    protocol_version~,
    handlers=handlers(),
  )
  ignore(client.list_tools())
  ignore(client.call_tool("test-tool", arguments=Map([])))
  client.close()
}
