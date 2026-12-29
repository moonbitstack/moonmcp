///|
/// `initialize` result: capabilities and server description.
#derive(Debug, Eq)
pub(all) struct InitializeResult {
  protocol_version : String
  capabilities : ServerCapabilities
  server_info : Implementation
  instructions : String?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for InitializeResult with fn to_json(self : InitializeResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "protocolVersion", self.protocol_version)
  put_opt_json(obj, "capabilities", Some(self.capabilities.to_json()))
  put_opt_json(obj, "serverInfo", Some(self.server_info.to_json()))
  put_opt_str(obj, "instructions", self.instructions)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for InitializeResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> InitializeResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "InitializeResult")
  {
    protocol_version: req_str(obj, path, "InitializeResult", "protocolVersion"),
    capabilities: @json.from_json(
      obj.get("capabilities").unwrap_or(Json::null()),
    ),
    server_info: @json.from_json(obj.get("serverInfo").unwrap_or(Json::null())),
    instructions: opt_str(obj, path, "instructions"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// The result of a `prompts/list` call.
#derive(Debug, Eq)
pub(all) struct ListPromptsResult {
  prompts : Array[Prompt]
  next_cursor : String?
  ttl_ms : Int32?
  cache_scope : CacheScope?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ListPromptsResult with fn to_json(self : ListPromptsResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(obj, "prompts", Some(self.prompts.map(Prompt::to_json)))
  put_opt_str(obj, "nextCursor", self.next_cursor)
  put_opt_int(obj, "ttlMs", self.ttl_ms)
  put_opt_cache_scope(obj, "cacheScope", self.cache_scope)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ListPromptsResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ListPromptsResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ListPromptsResult")
  {
    prompts: req_array(obj, path, "ListPromptsResult", "prompts").map(value => {
      @json.from_json(value)
    }),
    next_cursor: opt_str(obj, path, "nextCursor"),
    ttl_ms: opt_int(obj, path, "ttlMs"),
    cache_scope: opt_cache_scope(obj, path, "cacheScope"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// One message in a rendered prompt.
#derive(Debug, Eq)
pub(all) struct PromptMessage {
  role : Role
  content : ContentBlock
}

///|
pub impl ToJson for PromptMessage with fn to_json(self : PromptMessage) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "role", self.role.to_wire())
  put_opt_json(obj, "content", Some(ContentBlock::to_json(self.content)))
  Json(obj)
}

///|
pub impl FromJson for PromptMessage with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> PromptMessage raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "PromptMessage")
  let role = match role_from_wire(req_str(obj, path, "PromptMessage", "role")) {
    Some(r) => r
    None => raise decode_error(path, "PromptMessage: invalid role")
  }
  {
    role,
    content: @json.from_json(obj.get("content").unwrap_or(Json::null())),
  }
}

///|
/// The result of a `prompts/get` call.
#derive(Debug, Eq)
pub(all) struct GetPromptResult {
  description : String?
  messages : Array[PromptMessage]
  meta : Map[String, Json]?
}

///|
pub impl ToJson for GetPromptResult with fn to_json(self : GetPromptResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_str(obj, "description", self.description)
  put_opt_array(
    obj,
    "messages",
    Some(self.messages.map(PromptMessage::to_json)),
  )
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for GetPromptResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> GetPromptResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "GetPromptResult")
  {
    description: opt_str(obj, path, "description"),
    messages: req_array(obj, path, "GetPromptResult", "messages").map(value => {
      @json.from_json(value)
    }),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// Completion values returned by `completion/complete`.
#derive(Debug, Eq)
pub(all) struct Completion {
  values : Array[String]
  total : Int32?
  has_more : Bool?
}

///|
pub impl ToJson for Completion with fn to_json(self : Completion) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(obj, "values", Some(self.values.map(Json::string)))
  put_opt_int(obj, "total", self.total)
  put_opt_bool(obj, "hasMore", self.has_more)
  Json(obj)
}

///|
pub impl FromJson for Completion with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> Completion raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "Completion")
  {
    values: opt_str_array(obj, path, "values").unwrap_or([]),
    total: opt_int(obj, path, "total"),
    has_more: opt_bool(obj, path, "hasMore"),
  }
}

///|
/// The result of a `completion/complete` call.
#derive(Debug, Eq)
pub(all) struct CompleteResult {
  completion : Completion
  meta : Map[String, Json]?
}

///|
pub impl ToJson for CompleteResult with fn to_json(self : CompleteResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_json(obj, "completion", Some(self.completion.to_json()))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for CompleteResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CompleteResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CompleteResult")
  {
    completion: @json.from_json(obj.get("completion").unwrap_or(Json::null())),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// A bare result with no payload.
#derive(Debug, Eq)
pub(all) struct EmptyResult {
  meta : Map[String, Json]?
}

///|
pub impl ToJson for EmptyResult with fn to_json(self : EmptyResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for EmptyResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> EmptyResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "EmptyResult")
  { meta: opt_obj(obj, path, "_meta"), }
}

///|
/// The result of a `sampling/createMessage` call.
#derive(Debug, Eq)
pub(all) struct CreateMessageResult {
  model : String
  stop_reason : String?
  role : Role
  content : ContentBlock
  meta : Map[String, Json]?
}

///|
pub impl ToJson for CreateMessageResult with fn to_json(
  self : CreateMessageResult,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "model", self.model)
  put_opt_str(obj, "stopReason", self.stop_reason)
  put_str(obj, "role", self.role.to_wire())
  put_opt_json(obj, "content", Some(ContentBlock::to_json(self.content)))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for CreateMessageResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CreateMessageResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CreateMessageResult")
  let role = match
    role_from_wire(req_str(obj, path, "CreateMessageResult", "role")) {
    Some(r) => r
    None => raise decode_error(path, "CreateMessageResult: invalid role")
  }
  {
    model: req_str(obj, path, "CreateMessageResult", "model"),
    stop_reason: opt_str(obj, path, "stopReason"),
    role,
    content: @json.from_json(obj.get("content").unwrap_or(Json::null())),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
pub extend CompleteResult with @json.FromJson::{from_json}

///|
pub extend CompleteResult with Debug::{to_repr}

///|
pub extend CompleteResult with Eq::{not_equal, equal}

///|
pub extend CompleteResult with ToJson::{to_json}

///|
pub extend Completion with @json.FromJson::{from_json}

///|
pub extend Completion with Debug::{to_repr}

///|
pub extend Completion with Eq::{not_equal, equal}

///|
pub extend Completion with ToJson::{to_json}

///|
pub extend CreateMessageResult with @json.FromJson::{from_json}

///|
pub extend CreateMessageResult with Debug::{to_repr}

///|
pub extend CreateMessageResult with Eq::{not_equal, equal}

///|
pub extend CreateMessageResult with ToJson::{to_json}

///|
pub extend EmptyResult with @json.FromJson::{from_json}

///|
pub extend EmptyResult with Debug::{to_repr}

///|
pub extend EmptyResult with Eq::{not_equal, equal}

///|
pub extend EmptyResult with ToJson::{to_json}

///|
pub extend GetPromptResult with @json.FromJson::{from_json}

///|
pub extend GetPromptResult with Debug::{to_repr}

///|
pub extend GetPromptResult with Eq::{not_equal, equal}

///|
pub extend GetPromptResult with ToJson::{to_json}

///|
pub extend InitializeResult with @json.FromJson::{from_json}

///|
pub extend InitializeResult with Debug::{to_repr}

///|
pub extend InitializeResult with Eq::{not_equal, equal}

///|
pub extend InitializeResult with ToJson::{to_json}

///|
pub extend ListPromptsResult with @json.FromJson::{from_json}

///|
pub extend ListPromptsResult with Debug::{to_repr}

///|
pub extend ListPromptsResult with Eq::{not_equal, equal}

///|
pub extend ListPromptsResult with ToJson::{to_json}

///|
pub extend PromptMessage with @json.FromJson::{from_json}

///|
pub extend PromptMessage with Debug::{to_repr}

///|
pub extend PromptMessage with Eq::{not_equal, equal}

///|
pub extend PromptMessage with ToJson::{to_json}
