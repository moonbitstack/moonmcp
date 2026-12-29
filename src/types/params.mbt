///|
/// Parameters common to every request; `_meta.progressToken` drives progress.
#derive(Debug, Eq)
pub(all) struct RequestParamsMeta {
  meta : Map[String, Json]?
}

///|
pub fn RequestParamsMeta::progress_token(self : RequestParamsMeta) -> String? {
  progress_token_of(self.meta)
}

///|
pub impl ToJson for RequestParamsMeta with fn to_json(self : RequestParamsMeta) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for RequestParamsMeta with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> RequestParamsMeta raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "RequestParamsMeta")
  { meta: opt_obj(obj, path, "_meta"), }
}

///|
/// `initialize` request parameters.
#derive(Debug, Eq)
pub(all) struct InitializeRequestParams {
  protocol_version : String
  capabilities : ClientCapabilities
  client_info : Implementation
  meta : Map[String, Json]?
}

///|
pub impl ToJson for InitializeRequestParams with fn to_json(
  self : InitializeRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "protocolVersion", self.protocol_version)
  put_opt_json(obj, "capabilities", Some(self.capabilities.to_json()))
  put_opt_json(obj, "clientInfo", Some(self.client_info.to_json()))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for InitializeRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> InitializeRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "InitializeRequestParams")
  {
    protocol_version: req_str(
      obj, path, "InitializeRequestParams", "protocolVersion",
    ),
    capabilities: @json.from_json(
      obj.get("capabilities").unwrap_or(Json::null()),
    ),
    client_info: @json.from_json(obj.get("clientInfo").unwrap_or(Json::null())),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// List requests with cursor-based pagination.
#derive(Debug, Eq)
pub(all) struct PaginatedRequestParams {
  cursor : String?
  meta : Map[String, Json]?
}

///|
pub fn PaginatedRequestParams::progress_token(
  self : PaginatedRequestParams,
) -> String? {
  progress_token_of(self.meta)
}

///|
pub impl ToJson for PaginatedRequestParams with fn to_json(
  self : PaginatedRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_str(obj, "cursor", self.cursor)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for PaginatedRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> PaginatedRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "PaginatedRequestParams")
  { cursor: opt_str(obj, path, "cursor"), meta: opt_obj(obj, path, "_meta"), }
}

///|
/// `logging/setLevel` request parameters.
#derive(Debug, Eq)
pub(all) struct SetLevelRequestParams {
  level : LoggingLevel
  meta : Map[String, Json]?
}

///|
pub impl ToJson for SetLevelRequestParams with fn to_json(
  self : SetLevelRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "level", self.level.to_wire())
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for SetLevelRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> SetLevelRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "SetLevelRequestParams")
  let level = match
    logging_level_from_wire(
      req_str(obj, path, "SetLevelRequestParams", "level"),
    ) {
    Some(level) => level
    None => raise decode_error(path, "SetLevelRequestParams: invalid level")
  }
  { level, meta: opt_obj(obj, path, "_meta"), }
}

///|
/// `sampling/createMessage` request parameters.
#derive(Debug, Eq)
pub(all) struct CreateMessageRequestParams {
  messages : Array[SamplingMessage]
  system_message : String?
  include_context : String?
  max_tokens : Int32
  temperature : Double?
  stop_sequences : Array[String]?
  model_preferences : ModelPreferences?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for CreateMessageRequestParams with fn to_json(
  self : CreateMessageRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(
    obj,
    "messages",
    Some(self.messages.map(SamplingMessage::to_json)),
  )
  put_opt_str(obj, "systemMessage", self.system_message)
  put_opt_str(obj, "includeContext", self.include_context)
  put_opt_int(obj, "maxTokens", Some(self.max_tokens))
  if self.temperature is Some(t) {
    put_opt_double(obj, "temperature", t)
  }
  put_opt_str_array(obj, "stopSequences", self.stop_sequences)
  put_opt_json(
    obj,
    "modelPreferences",
    self.model_preferences.map(ModelPreferences::to_json),
  )
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for CreateMessageRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CreateMessageRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CreateMessageRequestParams")
  {
    messages: req_array(obj, path, "CreateMessageRequestParams", "messages").map(value => {
        @json.from_json(value)
      },
    ),
    system_message: opt_str(obj, path, "systemMessage"),
    include_context: opt_str(obj, path, "includeContext"),
    max_tokens: opt_int(obj, path, "maxTokens").unwrap_or(0),
    temperature: opt_double(obj, path, "temperature"),
    stop_sequences: opt_str_array(obj, path, "stopSequences"),
    model_preferences: match obj.get("modelPreferences") {
      Some(value) => Some(@json.from_json(value))
      None => None
    },
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// `elicitation/create` request parameters, covering both the form- and
/// URL-based variants.
#derive(Debug, Eq)
pub(all) struct ElicitRequestParams {
  message : String
  requested_schema : Map[String, Json]?
  url : String?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ElicitRequestParams with fn to_json(
  self : ElicitRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "message", self.message)
  put_opt_map(obj, "requestedSchema", self.requested_schema)
  put_opt_str(obj, "url", self.url)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ElicitRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ElicitRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ElicitRequestParams")
  {
    message: req_str(obj, path, "ElicitRequestParams", "message"),
    requested_schema: opt_obj(obj, path, "requestedSchema"),
    url: opt_str(obj, path, "url"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// A client answer to a guard-channel input request (SEP-2322).
#derive(Debug, Eq)
pub(all) struct InputResponse {
  request_id : String
  action : String
  content : Map[String, Json]?
}

///|
pub impl ToJson for InputResponse with fn to_json(self : InputResponse) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "requestId", self.request_id)
  put_str(obj, "action", self.action)
  put_opt_map(obj, "content", self.content)
  Json(obj)
}

///|
pub impl FromJson for InputResponse with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> InputResponse raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "InputResponse")
  {
    request_id: req_str(obj, path, "InputResponse", "requestId"),
    action: req_str(obj, path, "InputResponse", "action"),
    content: opt_obj(obj, path, "content"),
  }
}

///|
/// `input/response` request parameters: answers keyed by request id.
#derive(Debug, Eq)
pub(all) struct InputResponseRequestParams {
  input_responses : Map[String, Json]
  request_state : String?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for InputResponseRequestParams with fn to_json(
  self : InputResponseRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_map(obj, "inputResponses", Some(self.input_responses))
  put_opt_str(obj, "requestState", self.request_state)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for InputResponseRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> InputResponseRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "InputResponseRequestParams")
  {
    input_responses: opt_obj(obj, path, "inputResponses").unwrap_or({}),
    request_state: opt_str(obj, path, "requestState"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
pub extend CreateMessageRequestParams with @json.FromJson::{from_json}

///|
pub extend CreateMessageRequestParams with Debug::{to_repr}

///|
pub extend CreateMessageRequestParams with Eq::{not_equal, equal}

///|
pub extend CreateMessageRequestParams with ToJson::{to_json}

///|
pub extend ElicitRequestParams with @json.FromJson::{from_json}

///|
pub extend ElicitRequestParams with Debug::{to_repr}

///|
pub extend ElicitRequestParams with Eq::{not_equal, equal}

///|
pub extend ElicitRequestParams with ToJson::{to_json}

///|
pub extend InitializeRequestParams with @json.FromJson::{from_json}

///|
pub extend InitializeRequestParams with Debug::{to_repr}

///|
pub extend InitializeRequestParams with Eq::{not_equal, equal}

///|
pub extend InitializeRequestParams with ToJson::{to_json}

///|
pub extend InputResponse with @json.FromJson::{from_json}

///|
pub extend InputResponse with Debug::{to_repr}

///|
pub extend InputResponse with Eq::{not_equal, equal}

///|
pub extend InputResponse with ToJson::{to_json}

///|
pub extend InputResponseRequestParams with @json.FromJson::{from_json}

///|
pub extend InputResponseRequestParams with Debug::{to_repr}

///|
pub extend InputResponseRequestParams with Eq::{not_equal, equal}

///|
pub extend InputResponseRequestParams with ToJson::{to_json}

///|
pub extend PaginatedRequestParams with @json.FromJson::{from_json}

///|
pub extend PaginatedRequestParams with Debug::{to_repr}

///|
pub extend PaginatedRequestParams with Eq::{not_equal, equal}

///|
pub extend PaginatedRequestParams with ToJson::{to_json}

///|
pub extend RequestParamsMeta with @json.FromJson::{from_json}

///|
pub extend RequestParamsMeta with Debug::{to_repr}

///|
pub extend RequestParamsMeta with Eq::{not_equal, equal}

///|
pub extend RequestParamsMeta with ToJson::{to_json}

///|
pub extend SetLevelRequestParams with @json.FromJson::{from_json}

///|
pub extend SetLevelRequestParams with Debug::{to_repr}

///|
pub extend SetLevelRequestParams with Eq::{not_equal, equal}

///|
pub extend SetLevelRequestParams with ToJson::{to_json}
