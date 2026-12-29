// Server-side strong-typed elicitation helpers (`form` and `url` modes).

///|
/// Request a structured user form conforming to a `@moonmodel.Model` schema,
/// decoding an accepted response into a typed value via `decode`.
pub async fn[T] Server::elicit_form(
  self : Server,
  channel : Channel,
  message : String,
  model : @moonmodel.Model,
  decode : (Map[String, Json]) -> T raise @json.JsonDecodeError,
) -> @types.ElicitOutcome[T] raise @exceptions.McpError {
  let schema_map : Map[String, Json] = match
    @tools.tool_schema_of_model(model) {
    Object(obj) => obj
    _ => Map([])
  }
  let params = @types.elicit_form_params(message, schema_map)
  let request : Json = {
    "method": Json::string(@types.method_elicitation_create),
    "params": params.to_json(),
  }
  let reply = self.ask_client(request, channel) catch {
    e => raise @exceptions.Client("elicitation failed: \{e}")
  }
  let result : @types.ElicitResult = @json.from_json(reply) catch {
    e => raise @exceptions.Validation("Invalid elicitation result: \{e}")
  }
  @types.decode_elicit_outcome(result, decode) catch {
    e => raise @exceptions.Validation("Invalid elicitation response: \{e}")
  }
}

///|
/// Request an out-of-band URL elicitation (`mode: "url"`) so sensitive
/// credentials never pass through the host model's context.
pub async fn Server::elicit_url(
  self : Server,
  channel : Channel,
  message : String,
  url~ : String,
  elicitation_id~ : String,
) -> @types.ElicitResult raise @exceptions.McpError {
  let params = @types.elicit_url_params(message, url, elicitation_id)
  let request : Json = {
    "method": Json::string(@types.method_elicitation_create),
    "params": params.to_json(),
  }
  let reply = self.ask_client(request, channel) catch {
    e => raise @exceptions.Client("url elicitation failed: \{e}")
  }
  @json.from_json(reply) catch {
    e => raise @exceptions.Validation("Invalid elicitation result: \{e}")
  }
}
