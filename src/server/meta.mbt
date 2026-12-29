///|
fn Server::context_of(
  self : Server,
  op : String,
  id : Json,
  params : Map[String, Json],
  channel : Channel,
  logger : @moonlog.Logger?,
) -> @context.Context {
  let meta = match params.get("_meta") {
    Some(Object(meta)) => meta
    _ => Map([])
  }
  let protocol_version = match meta.get(version_key) {
    Some(String(version)) => version
    _ => @types.latest_protocol_version
  }
  let client_info : @types.Implementation? = match meta.get(client_info_key) {
    Some(value) => @json.from_json(value) catch { _ => None }
    None => None
  }
  let client_capabilities : @types.ClientCapabilities? = match
    meta.get(client_capabilities_key) {
    Some(value) => @json.from_json(value) catch { _ => None }
    None => None
  }
  let input_responses = match params.get("inputResponses") {
    Some(Object(responses)) => responses
    _ => Map([])
  }
  let request_state = match params.get("requestState") {
    Some(String(state)) => Some(state)
    _ => None
  }
  @context.Context::new(
    facts=@context.Facts::new(
      operation=op,
      request_id=id,
      protocol_version~,
      client_info?,
      client_capabilities?,
      progress_token?=meta.get("progressToken"),
      headers=channel.headers,
      meta~,
      input_responses~,
      request_state?,
      subject?=channel.subject,
      claims=channel.claims,
    ),
    emit=channel.emit,
    gone=channel.gone,
    logger?,
    level=fn() { self.log_level },
  )
}

///|
/// The server's log for one request: the target stays `moonmcp`, and the
/// request's method and id are bound so every line says which one it was.
/// `None` when the server was given no logger.
fn Server::request_logger(
  self : Server,
  op : String,
  id : Json,
) -> @moonlog.Logger? {
  match self.logger {
    Some(log) =>
      Some(
        log
        .under("request")
        .bound("method", @moonlog.Value::of_str(op))
        .bound("id", @moonlog.Value::of_str(@moonjson.dumps(id))),
      )
    None => None
  }
}

///|
/// One line for a request that was answered.
fn log_served(log : @moonlog.Logger?, op : String) -> Unit {
  match log {
    Some(log) => log.debug("served \{op}")
    None => ()
  }
}

///|
/// One line for a request that was refused, at the severity its code deserves.
fn log_failure(
  log : @moonlog.Logger?,
  op : String,
  code : Int32,
  message : String,
) -> Unit {
  match log {
    Some(log) =>
      log.log(@moonlog.warn, "refused \{op}", fields=[
        ("code", @moonlog.Value::of_int(code)),
        ("why", @moonlog.Value::of_str(message)),
      ])
    None => ()
  }
}

///|
fn uri_of(params : Map[String, Json]) -> String raise {
  guard params.get("uri") is Some(String(uri)) else {
    raise fail(invalid_params, "needs a uri")
  }
  uri
}

///|
/// Every list comes back whole, so no cursor is ever issued and one sent
/// back is not one of ours.
fn no_cursor(params : Map[String, Json]) -> Unit raise {
  if params.get("cursor") is Some(String(_)) {
    raise fail(invalid_params, "Invalid cursor")
  }
}

///|
fn tool_error(text : String) -> Json {
  { "content": [{ "type": "text", "text": Json(text) }], "isError": true }
}

///|
/// The text of an error, without the constructor around a framework one.
fn text_of(e : Error) -> String {
  match e {
    @exceptions.Mcp(data) => data.message
    @exceptions.Validation(m)
    | @exceptions.Resource(m)
    | @exceptions.Tool(m)
    | @exceptions.Prompt(m)
    | @exceptions.InvalidSignature(m)
    | @exceptions.Client(m)
    | @exceptions.NotFound(m)
    | @exceptions.Disabled(m)
    | @exceptions.ResourceSecurity(m)
    | @exceptions.Authorisation(m) => m
    @exceptions.InsufficientScope(message~, ..) => message
    _ => "\{e}"
  }
}

///|
/// An error a resource or a prompt raised, as the JSON-RPC error it stands for.
fn as_fail(e : Error) -> Fail {
  match e {
    @exceptions.Mcp(data) => fail(data.code, data.message, data?=data.data)
    @exceptions.NotFound(m) | @exceptions.Validation(m) =>
      fail(invalid_params, m)
    _ => fail(internal_error, text_of(e))
  }
}

///|
async fn Server::through_call(
  self : Server,
  operation : @layers.Operation,
  name : String,
  params : Map[String, Json],
  context : @context.Context,
  end : async () -> Json,
) -> Json {
  if self.layers.is_empty() {
    return end()
  }
  let call = @layers.Call::new(
    operation~,
    name~,
    arguments=arguments_of(params),
    context~,
  )
  @layers.chain(self.layers, call, async fn(
    _call,
  ) -> Json raise @exceptions.McpError {
    carried(end)
  }) catch {
    e => raise as_fail(e)
  }
}

///|
/// The layer chain around a listing, which has no failure of its own.
async fn Server::through_listing(
  self : Server,
  operation : @layers.Operation,
  params : Map[String, Json],
  context : @context.Context,
  end : () -> Json,
) -> Json {
  if self.layers.is_empty() {
    return end()
  }
  let call = @layers.Call::new(
    operation~,
    name="",
    arguments=arguments_of(params),
    context~,
  )
  @layers.chain(self.layers, call, async fn(
    _call,
  ) -> Json raise @exceptions.McpError {
    listed(end)
  }) catch {
    e => raise as_fail(e)
  }
}

///|
/// The innermost step of a call: the server's own answer, its refusal carried
/// across as the error the chain speaks.
async fn carried(end : async () -> Json) -> Json raise @exceptions.McpError {
  end() catch {
    Fail(code~, message~, data~) =>
      raise @exceptions.Mcp({ code, message, data, })
    e =>
      raise @exceptions.Mcp({
        code: internal_error,
        message: "\{e}",
        data: None,
      })
  }
}

///|
/// The innermost step of a listing: assembling one cannot fail, so the only
/// error that can reach it is the chain's own refusal above.
#warnings("-unused_async-unused_error_type")
async fn listed(end : () -> Json) -> Json raise @exceptions.McpError {
  end()
}

///|
/// The arguments of a request, as a layer sees them.
fn arguments_of(params : Map[String, Json]) -> Map[String, Json] {
  match params.get("arguments") {
    Some(Object(arguments)) => arguments
    _ => Map([])
  }
}
