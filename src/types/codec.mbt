///|
/// Wrap a client request into a wire frame.
pub fn client_request_frame(id : RequestId, request : ClientRequest) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_json(obj, "id", Some(RequestId::to_json(id)))
  match request {
    Initialize(params) => {
      put_str(obj, "method", method_initialize)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    Ping(meta~) => {
      put_str(obj, "method", method_ping)
      if meta is Some(m) {
        put_opt_map(obj, "params", Some({ "_meta": Json(m) }))
      }
    }
    ListTools(params) => {
      put_str(obj, "method", method_tools_list)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    CallTool(params) => {
      put_str(obj, "method", method_tools_call)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    ListResources(params) => {
      put_str(obj, "method", method_resources_list)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    ReadResource(params) => {
      put_str(obj, "method", method_resources_read)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    Subscribe(params) => {
      put_str(obj, "method", method_resources_subscribe)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    Unsubscribe(params) => {
      put_str(obj, "method", method_resources_unsubscribe)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    ListPrompts(params) => {
      put_str(obj, "method", method_prompts_list)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    GetPrompt(params) => {
      put_str(obj, "method", method_prompts_get)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    Complete(params) => {
      put_str(obj, "method", method_completion_complete)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    SetLevel(params) => {
      put_str(obj, "method", method_logging_set_level)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    InputResponse(params) => {
      put_str(obj, "method", method_input_response)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
  }
  let params = match obj.get("params") {
    Some(params) => Some(params)
    None => None
  }
  @moonjrpc.Message::Call(id=id_to_wire(id), name=request.verb(), params~).to_json()
}

///|
/// Wrap a server request into a wire frame.
pub fn server_request_frame(id : RequestId, request : ServerRequest) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_json(obj, "id", Some(RequestId::to_json(id)))
  match request {
    Ping(meta~) => {
      put_str(obj, "method", method_ping)
      if meta is Some(m) {
        put_opt_map(obj, "params", Some({ "_meta": Json(m) }))
      }
    }
    CreateMessage(params) => {
      put_str(obj, "method", method_sampling_create_message)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    Elicit(params) => {
      put_str(obj, "method", method_elicitation_create)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    ListRoots(meta~) => {
      put_str(obj, "method", method_roots_list)
      if meta is Some(m) {
        put_opt_map(obj, "params", Some({ "_meta": Json(m) }))
      }
    }
  }
  let params = match obj.get("params") {
    Some(params) => Some(params)
    None => None
  }
  @moonjrpc.Message::Call(
    id=id_to_wire(id),
    name=server_request_verb(request),
    params~,
  ).to_json()
}

///|
pub impl FromJson for ClientRequest with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ClientRequest raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ClientRequest frame")
  let verb = req_str(obj, path, "ClientRequest", "method")
  let params = obj.get("params")
  fn p() -> Json {
    params.unwrap_or(Json::null())
  }

  fn pmeta() -> Map[String, Json]? {
    match obj.get("params") {
      Some(Object(params_obj)) =>
        match params_obj.get("_meta") {
          Some(Object(meta)) => Some(meta)
          _ => None
        }
      _ => None
    }
  }

  match verb {
    "initialize" => Initialize(@json.from_json(p()))
    "ping" => Ping(meta=pmeta())
    "tools/list" => ListTools(@json.from_json(p()))
    "tools/call" => CallTool(@json.from_json(p()))
    "resources/list" => ListResources(@json.from_json(p()))
    "resources/read" => ReadResource(@json.from_json(p()))
    "resources/subscribe" => Subscribe(@json.from_json(p()))
    "resources/unsubscribe" => Unsubscribe(@json.from_json(p()))
    "prompts/list" => ListPrompts(@json.from_json(p()))
    "prompts/get" => GetPrompt(@json.from_json(p()))
    "completion/complete" => Complete(@json.from_json(p()))
    "logging/setLevel" => SetLevel(@json.from_json(p()))
    "input/response" => InputResponse(@json.from_json(p()))
    other => raise decode_error(path, "ClientRequest: unknown method \{other}")
  }
}

///|
/// Decode a request frame into a typed `ClientRequest`.
pub fn parse_client_request(
  frame : Json,
) -> ClientRequest raise @json.JsonDecodeError {
  @json.from_json(frame)
}

///|
pub impl FromJson for ServerRequest with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ServerRequest raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ServerRequest frame")
  let verb = req_str(obj, path, "ServerRequest", "method")
  let params = obj.get("params")
  fn p() -> Json {
    params.unwrap_or(Json::null())
  }

  fn pmeta() -> Map[String, Json]? {
    match obj.get("params") {
      Some(Object(params_obj)) =>
        match params_obj.get("_meta") {
          Some(Object(meta)) => Some(meta)
          _ => None
        }
      _ => None
    }
  }

  match verb {
    "ping" => Ping(meta=pmeta())
    "sampling/createMessage" => CreateMessage(@json.from_json(p()))
    "elicitation/create" => Elicit(@json.from_json(p()))
    "elicitation/createForm" => Elicit(@json.from_json(p()))
    "roots/list" => ListRoots(meta=pmeta())
    other => raise decode_error(path, "ServerRequest: unknown method \{other}")
  }
}

///|
/// Decode a request frame into a typed `ServerRequest`.
pub fn parse_server_request(
  frame : Json,
) -> ServerRequest raise @json.JsonDecodeError {
  @json.from_json(frame)
}

///|
/// The method name a typed request will be sent under.
pub fn ClientRequest::verb(self : ClientRequest) -> String {
  match self {
    Initialize(_) => method_initialize
    Ping(_) => method_ping
    ListTools(_) => method_tools_list
    CallTool(_) => method_tools_call
    ListResources(_) => method_resources_list
    ReadResource(_) => method_resources_read
    Subscribe(_) => method_resources_subscribe
    Unsubscribe(_) => method_resources_unsubscribe
    ListPrompts(_) => method_prompts_list
    GetPrompt(_) => method_prompts_get
    Complete(_) => method_completion_complete
    SetLevel(_) => method_logging_set_level
    InputResponse(_) => method_input_response
  }
}

///|
/// The method name a typed server request goes out under.
pub fn server_request_verb(request : ServerRequest) -> String {
  match request {
    Ping(_) => method_ping
    CreateMessage(_) => method_sampling_create_message
    Elicit(_) => method_elicitation_create
    ListRoots(_) => method_roots_list
  }
}

///|
pub extend CancelledNotificationParams with @json.FromJson::{from_json}

///|
pub extend CancelledNotificationParams with Debug::{to_repr}

///|
pub extend CancelledNotificationParams with Eq::{not_equal, equal}

///|
pub extend CancelledNotificationParams with ToJson::{to_json}

///|
pub extend ClientRequest with @json.FromJson::{from_json}

///|
pub extend ClientRequest with Debug::{to_repr}

///|
pub extend ClientRequest with Eq::{not_equal, equal}

///|
pub extend JSONRPCMessage with @json.FromJson::{from_json}

///|
pub extend JSONRPCMessage with Debug::{to_repr}

///|
pub extend JSONRPCMessage with Eq::{not_equal, equal}

///|
pub extend JSONRPCMessage with ToJson::{to_json}

///|
pub extend LoggingMessageNotificationParams with @json.FromJson::{from_json}

///|
pub extend LoggingMessageNotificationParams with Debug::{to_repr}

///|
pub extend LoggingMessageNotificationParams with Eq::{not_equal, equal}

///|
pub extend LoggingMessageNotificationParams with ToJson::{to_json}

///|
pub extend ProgressNotificationParams with @json.FromJson::{from_json}

///|
pub extend ProgressNotificationParams with Debug::{to_repr}

///|
pub extend ProgressNotificationParams with Eq::{not_equal, equal}

///|
pub extend ProgressNotificationParams with ToJson::{to_json}

///|
pub extend RequestId with @json.FromJson::{from_json}

///|
pub extend RequestId with Debug::{to_repr}

///|
pub extend RequestId with Eq::{not_equal, equal}

///|
pub extend RequestId with ToJson::{to_json}

///|
pub extend ServerNotification with Debug::{to_repr}

///|
pub extend ServerNotification with Eq::{not_equal, equal}

///|
pub extend ServerNotification with ToJson::{to_json}

///|
pub extend ServerRequest with @json.FromJson::{from_json}

///|
pub extend ServerRequest with Debug::{to_repr}

///|
pub extend ServerRequest with Eq::{not_equal, equal}
