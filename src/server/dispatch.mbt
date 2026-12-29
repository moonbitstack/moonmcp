///|
async fn Server::answer(
  self : Server,
  message : Json,
  channel~ : Channel,
) -> (Int32?, Json)? {
  if is_reply(message) {
    self.settle(message)
    return None
  }
  guard message is Object(m) &&
    m.get("jsonrpc") is Some(String("2.0")) &&
    m.get("method") is Some(String(op)) else {
    return Some(refusal(Json::null(), fail(invalid_request, "Invalid Request")))
  }
  let params = match m.get("params") {
    Some(Object(p)) => p
    None | Some(Null) => Map([])
    Some(_) =>
      return Some(
        refusal(
          m.get("id").unwrap_or(Json::null()),
          fail(invalid_params, "params must be an object"),
        ),
      )
  }
  guard m.get("id") is Some(id) else {
    // Notifications are acknowledged by silence; none of them changes what a
    // stateless server does next.
    return None
  }
  guard id is (String(_) | Number(_, ..)) else {
    return Some(
      refusal(
        Json::null(),
        fail(invalid_request, "id must be a string or a number"),
      ),
    )
  }
  let era = era_of(params)
  let log = self.request_logger(op, id)
  let result = self.legs(op, id, params, era, channel, log) catch {
    Fail(_) as f => {
      log_failure(log, op, f.code, f.message)
      return Some(refusal(id, f))
    }
    e => {
      log_failure(log, op, internal_error, "\{e}")
      return Some(refusal(id, fail(internal_error, "\{e}")))
    }
  }
  let result = match era {
    Modern(_) => self.stamp(result, op)
    Legacy => result
  }
  log_served(log, op)
  Some((None, { "jsonrpc": "2.0", "id": id, "result": result }))
}

///|
/// Serve a request. A handler that needs something from the client ends its leg with an ask; a
/// 2026-07-28 client answers it and sends the call again, while a client of the revisions before
/// knows nothing of that, so the server asks in its place and runs the next leg itself. The handler
/// is written the same way for both.
async fn Server::legs(
  self : Server,
  op : String,
  id : Json,
  params : Map[String, Json],
  era : Era,
  channel : Channel,
  log : @moonlog.Logger?,
) -> Json {
  let mut params = params
  let mut result = self.dispatch(
    op,
    params,
    era,
    self.context_of(op, id, params, channel, log),
  )
  guard era is Legacy else { return result }
  let mut round = 0
  while is_input_ask(result) {
    if round >= self.ask_rounds {
      raise fail(
        internal_error,
        "a handler asked the client for input \{round} times",
      )
    }
    round += 1
    params = self.asked_again(params, result, channel)
    result = self.dispatch(
      op,
      params,
      era,
      self.context_of(op, id, params, channel, log),
    )
  }
  result
}

///|
/// The request's facts, as its handler will see them.
async fn Server::dispatch(
  self : Server,
  op : String,
  params : Map[String, Json],
  era : Era,
  context : @context.Context,
) -> Json {
  if era is Modern(version) && !modern_versions.contains(version) {
    raise fail(unsupported_version, "Unsupported protocol version", data={
      "supported": Json(
        [..modern_versions, ..legacy_versions].map(Json::string),
      ),
      "requested": Json(version),
    })
  }
  match (op, era) {
    ("server/discover", _) => self.discover()
    ("initialize", _) => self.initialize(params)
    ("ping", Legacy) => Json::object(Map([]))
    ("logging/setLevel", Legacy) => {
      guard params.get("level") is Some(String(word)) &&
        @types.logging_level_from_wire(word) is Some(level) else {
        raise fail(invalid_params, "logging/setLevel needs a known level")
      }
      self.log_level = Some(level)
      Json::object(Map([]))
    }
    ("resources/subscribe", Legacy) => {
      self.subscribed[uri_of(params)] = ()
      Json::object(Map([]))
    }
    ("resources/unsubscribe", Legacy) => {
      self.subscribed.remove(uri_of(params))
      Json::object(Map([]))
    }
    ("completion/complete", _) => {
      guard self.completer is Some(run) else {
        raise fail(method_not_found, "Method not found: \{op}")
      }
      let request : @types.CompleteRequestParams = @json.from_json(Json(params)) catch {
        e => raise fail(invalid_params, "\{e}")
      }
      let completion = run(request, context) catch { e => raise as_fail(e) }
      ({ completion, meta: None, } : @types.CompleteResult).to_json()
    }
    ("tools/list", _) => {
      no_cursor(params)
      self.through_listing(@layers.ListTools, params, context, fn() {
        {
          "tools": Json(
            self.offered_tools().map(t => t.to_mcp_tool().to_json()),
          ),
        }
      })
    }
    ("tools/call", _) => {
      let name = match params.get("name") {
        Some(String(name)) => name
        _ => ""
      }
      self.through_call(@layers.CallTool, name, params, context, async fn() -> Json {
        self.call_tool(params, context)
      })
    }
    ("resources/list", _) => {
      no_cursor(params)
      self.through_listing(@layers.ListResources, params, context, fn() {
        {
          "resources": Json(
            self.offered_resources().map(r => r.to_mcp_resource().to_json()),
          ),
        }
      })
    }
    ("resources/templates/list", _) => {
      no_cursor(params)
      self.through_listing(@layers.ListTemplates, params, context, fn() {
        {
          "resourceTemplates": Json(
            self.offered_templates().map(t => t.to_mcp_template().to_json()),
          ),
        }
      })
    }
    ("resources/read", _) => {
      let uri = match params.get("uri") {
        Some(String(uri)) => uri
        _ => ""
      }
      self.through_call(@layers.ReadResource, uri, params, context, async fn() -> Json {
        self.read_resource(params, era, context)
      })
    }
    ("prompts/list", _) => {
      no_cursor(params)
      self.through_listing(@layers.ListPrompts, params, context, fn() {
        {
          "prompts": Json(
            self.offered_prompts().map(p => p.to_mcp_prompt().to_json()),
          ),
        }
      })
    }
    ("prompts/get", _) => {
      let name = match params.get("name") {
        Some(String(name)) => name
        _ => ""
      }
      self.through_call(@layers.GetPrompt, name, params, context, async fn() -> Json {
        self.get_prompt(params, context)
      })
    }
    _ => raise fail(method_not_found, "Method not found: \{op}")
  }
}

///|
/// The `uri` a subscription names.
async fn Server::call_tool(
  self : Server,
  params : Map[String, Json],
  context : @context.Context,
) -> Json {
  guard params.get("name") is Some(String(name)) else {
    raise fail(invalid_params, "tools/call needs a name")
  }
  let mut found : @tools.Tool? = None
  for candidate in self.offered_tools() {
    if candidate.component.name == name {
      found = Some(candidate)
      break
    }
  }
  guard found is Some(tool) else {
    raise fail(invalid_params, "Unknown tool: \{name}")
  }
  let args = match params.get("arguments") {
    Some(Object(a)) => a
    None | Some(Null) => Map([])
    Some(_) => raise fail(invalid_params, "arguments must be an object")
  }
  if self.check_of(tool) is Some(check) {
    let faults = check.faults(Json(args))
    if !faults.is_empty() {
      let lines = faults.map(f => {
        let at = if f.at == "" { "/" } else { f.at }
        "\{at}: \{f.message}"
      })
      return tool_error(
        "Invalid arguments for tool '\{name}': " + lines.join("; "),
      )
    }
  }
  let result = tool.run_with(args, context) catch {
    @exceptions.Mcp(data) =>
      raise fail(data.code, data.message, data?=data.data)
    e => return tool_error(text_of(e))
  }
  match result.input_required {
    Some(ask) => ask.to_json()
    None => result.to_mcp_result().to_json()
  }
}

///|
async fn Server::read_resource(
  self : Server,
  params : Map[String, Json],
  era : Era,
  context : @context.Context,
) -> Json {
  guard params.get("uri") is Some(String(uri)) else {
    raise fail(invalid_params, "resources/read needs a uri")
  }
  let mut offered : @resources.Resource? = None
  for candidate in self.offered_resources() {
    if candidate.uri == uri {
      offered = Some(candidate)
      break
    }
  }
  let result : @resources.ResourceResult = if offered is Some(resource) {
    let raw = resource.read_with(context) catch { e => raise as_fail(e) }
    resource.convert_result(raw)
  } else {
    let mut found : (@resources.ResourceTemplate, Map[String, Json])? = None
    for template in self.offered_templates() {
      let matched = template.matches(uri, None) catch {
        e => raise fail(invalid_params, text_of(e))
      }
      if matched is Some(args) {
        found = Some((template, args))
        break
      }
    }
    guard found is Some((template, args)) else {
      let code = match era {
        Modern(_) => invalid_params
        Legacy => legacy_not_found
      }
      raise fail(code, "Resource not found", data={ "uri": Json(uri) })
    }
    let raw = template.read_with(args, context) catch { e => raise as_fail(e) }
    template.convert_result(raw)
  }
  match result.input_required {
    Some(ask) => ask.to_json()
    None => result.to_mcp_result(uri).to_json()
  }
}

///|
async fn Server::get_prompt(
  self : Server,
  params : Map[String, Json],
  context : @context.Context,
) -> Json {
  guard params.get("name") is Some(String(name)) else {
    raise fail(invalid_params, "prompts/get needs a name")
  }
  let mut found : @prompts.Prompt? = None
  for candidate in self.offered_prompts() {
    if candidate.component.name == name {
      found = Some(candidate)
      break
    }
  }
  guard found is Some(prompt) else {
    raise fail(invalid_params, "Unknown prompt: \{name}")
  }
  let args = match params.get("arguments") {
    Some(Object(a)) => a
    None | Some(Null) => Map([])
    Some(_) => raise fail(invalid_params, "arguments must be an object")
  }
  let rendered = prompt.render_with(args, context) catch {
    e => raise as_fail(e)
  }
  let result = prompt.convert_result(rendered)
  match result.input_required {
    Some(ask) => ask.to_json()
    None => result.to_mcp_prompt_result().to_json()
  }
}

///|
/// The layer chain around a call that runs a component. `end` answers as the
/// server would; a layer may answer instead, or refuse the request.
