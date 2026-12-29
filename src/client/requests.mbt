///|
/// Call `name` with `arguments`; notifications sent before the answer go to
/// `on_notification`.
pub async fn Client::call_tool(
  self : Client,
  name : String,
  arguments~ : Map[String, Json] = Map([]),
  on_notification~ : async (Json) -> Unit = fn(_) { () },
  progress_token? : Json,
) -> @types.CallToolResult {
  let result = self.exchange(
    @types.method_tools_call,
    params={ "name": Json::string(name), "arguments": Json(arguments) },
    on_notification~,
    progress_token?,
  )
  @json.from_json(Json(result))
}

///|
/// The resources the server offers, every page of them.
pub async fn Client::list_resources(self : Client) -> Array[@types.Resource] {
  self
  .pages(@types.method_resources_list, "resources")
  .map(resource => @json.from_json(resource))
}

///|
/// Read the resource at `uri`.
pub async fn Client::read_resource(
  self : Client,
  uri : String,
) -> @types.ReadResourceResult {
  let result = self.request(@types.method_resources_read, params={
    "uri": Json::string(uri),
  })
  @json.from_json(Json(result))
}

///|
/// The prompts the server offers, every page of them.
pub async fn Client::list_prompts(self : Client) -> Array[@types.Prompt] {
  self
  .pages(@types.method_prompts_list, "prompts")
  .map(prompt => @json.from_json(prompt))
}

///|
/// Render the prompt `name` with `arguments`.
pub async fn Client::get_prompt(
  self : Client,
  name : String,
  arguments~ : Map[String, Json] = Map([]),
) -> @types.GetPromptResult {
  let result = self.request(@types.method_prompts_get, params={
    "name": Json::string(name),
    "arguments": Json(arguments),
  })
  @json.from_json(Json(result))
}

///|
/// The result of a reply, or the error it carries as `Refused`.
fn result_of(reply : Json) -> Map[String, Json] raise {
  guard reply is Object(obj) else {
    raise Refused(
      code=@types.internal_error,
      message="Reply is not an object",
      data=None,
    )
  }
  match obj.get("error") {
    Some(Object(error)) =>
      raise Refused(
        code=match error.get("code") {
          Some(Number(value, ..)) => value.to_int()
          _ => @types.internal_error
        },
        message=match error.get("message") {
          Some(String(text)) => text
          _ => "The server refused"
        },
        data=error.get("data"),
      )
    _ => ()
  }
  match obj.get("result") {
    Some(Object(result)) => result
    Some(_) =>
      raise Refused(
        code=@types.internal_error,
        message="Reply carries no result object",
        data=None,
      )
    None =>
      raise Refused(
        code=@types.internal_error,
        message="Reply carries no result",
        data=None,
      )
  }
}

///|
/// One notification message.
fn notification(operation : String, params : Map[String, Json]) -> Json {
  {
    "jsonrpc": "2.0",
    "method": Json::string(operation),
    "params": Json(params),
  }
}
