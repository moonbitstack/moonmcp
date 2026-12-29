/// JSON-RPC envelope and typed request/notification dispatch.

///|
/// A JSON-RPC request id: either a number or a string.
#derive(Debug, Eq)
pub(all) enum RequestId {
  Number(id~ : Int32)
  Text(id~ : String)
}

///|
pub impl ToJson for RequestId with fn to_json(self : RequestId) -> Json {
  match self {
    Number(id~) => Json::number(id.to_double())
    Text(id~) => Json::string(id)
  }
}

///|
pub impl FromJson for RequestId with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> RequestId raise @json.JsonDecodeError {
  match json {
    Number(id, ..) => {
      let id : Int32 = id.to_int()
      Number(id~)
    }
    String(id) => Text(id~)
    _ => raise decode_error(path, "RequestId: expected number or string")
  }
}

///|
/// Any message frame on the wire.
#derive(Debug, Eq)
pub(all) enum JSONRPCMessage {
  Request(id~ : RequestId, verb~ : String, params~ : Json?)
  Notification(verb~ : String, params~ : Json?)
  Response(id~ : RequestId, result~ : Json)
  Error(id~ : RequestId, error~ : ErrorData)
}

///|
/// This message as the JSON-RPC frame moonjrpc speaks: the same four shapes,
/// with the identifier and the error object that library's types carry.
fn JSONRPCMessage::to_wire(self : JSONRPCMessage) -> @moonjrpc.Message {
  match self {
    Request(id~, verb~, params~) =>
      @moonjrpc.Message::Call(id=id_to_wire(id), name=verb, params~)
    Notification(verb~, params~) =>
      @moonjrpc.Message::Notice(name=verb, params~)
    Response(id~, result~) =>
      @moonjrpc.Message::Reply(id=id_to_wire(id), result~)
    Error(id~, error~) =>
      @moonjrpc.Message::Refusal(id=id_to_wire(id), failure={
        code: error.code,
        message: error.message,
        data: error.data,
      })
  }
}

///|
/// Read one of moonjrpc's messages as this library's.
fn JSONRPCMessage::of_wire(message : @moonjrpc.Message) -> JSONRPCMessage {
  match message {
    Call(id~, name~, params~) => Request(id=id_of_wire(id), verb=name, params~)
    Notice(name~, params~) => Notification(verb=name, params~)
    Reply(id~, result~) => Response(id=id_of_wire(id), result~)
    Refusal(id~, failure~) =>
      Error(id=id_of_wire(id), error={
        code: failure.code,
        message: failure.message,
        data: failure.data,
      })
  }
}

///|
fn id_to_wire(id : RequestId) -> @moonjrpc.Id {
  match id {
    Number(id~) => @moonjrpc.Id::Num(id.to_double(), repr=None)
    Text(id~) => @moonjrpc.Id::Text(id)
  }
}

///|
fn id_of_wire(id : @moonjrpc.Id) -> RequestId {
  match id {
    Num(number, ..) => Number(id=number.to_int())
    Text(text) => Text(id=text)
    Null => Number(id=0)
  }
}

///|
pub impl ToJson for JSONRPCMessage with fn to_json(self : JSONRPCMessage) -> Json {
  self.to_wire().to_json()
}

///|
pub impl FromJson for JSONRPCMessage with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> JSONRPCMessage raise @json.JsonDecodeError {
  let message : @moonjrpc.Message = try @json.from_json(json) catch {
    _ => raise decode_error(path, "JSONRPCMessage: not a JSON-RPC message")
  } noraise {
    message => message
  }
  JSONRPCMessage::of_wire(message)
}

///|
/// Parse one wire frame.
pub fn parse_message(json : Json) -> JSONRPCMessage raise @json.JsonDecodeError {
  @json.from_json(json)
}

///|
/// Progress reported for an in-flight request.
#derive(Debug, Eq)
pub(all) struct ProgressNotificationParams {
  progress_token : String
  progress : Double
  message : String?
  total : Double?
}

///|
pub impl ToJson for ProgressNotificationParams with fn to_json(
  self : ProgressNotificationParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "progressToken", self.progress_token)
  put_opt_double(obj, "progress", self.progress)
  put_opt_str(obj, "message", self.message)
  if self.total is Some(t) {
    put_opt_double(obj, "total", t)
  }
  Json(obj)
}

///|
pub impl FromJson for ProgressNotificationParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ProgressNotificationParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ProgressNotificationParams")
  {
    progress_token: req_str(
      obj, path, "ProgressNotificationParams", "progressToken",
    ),
    progress: opt_double(obj, path, "progress").unwrap_or(0),
    message: opt_str(obj, path, "message"),
    total: opt_double(obj, path, "total"),
  }
}

///|
/// A cancelled request, sent by the side that issued it.
#derive(Debug, Eq)
pub(all) struct CancelledNotificationParams {
  request_id : RequestId
  reason : String?
}

///|
pub impl ToJson for CancelledNotificationParams with fn to_json(
  self : CancelledNotificationParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_json(obj, "requestId", Some(RequestId::to_json(self.request_id)))
  put_opt_str(obj, "reason", self.reason)
  Json(obj)
}

///|
pub impl FromJson for CancelledNotificationParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CancelledNotificationParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CancelledNotificationParams")
  {
    request_id: @json.from_json(obj.get("requestId").unwrap_or(Json::null())),
    reason: opt_str(obj, path, "reason"),
  }
}

///|
/// A log entry streamed by the server.
#derive(Debug, Eq)
pub(all) struct LoggingMessageNotificationParams {
  level : LoggingLevel
  logger : String?
  data : Json
}

///|
pub impl ToJson for LoggingMessageNotificationParams with fn to_json(
  self : LoggingMessageNotificationParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "level", self.level.to_wire())
  put_opt_str(obj, "logger", self.logger)
  put_opt_json(obj, "data", Some(self.data))
  Json(obj)
}

///|
pub impl FromJson for LoggingMessageNotificationParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> LoggingMessageNotificationParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "LoggingMessageNotificationParams")
  let level = match
    logging_level_from_wire(
      req_str(obj, path, "LoggingMessageNotificationParams", "level"),
    ) {
    Some(level) => level
    None =>
      raise decode_error(
        path, "LoggingMessageNotificationParams: invalid level",
      )
  }
  {
    level,
    logger: opt_str(obj, path, "logger"),
    data: obj.get("data").unwrap_or(Json::null()),
  }
}

///|
/// A notification frame the server can send to a client.
#derive(Debug, Eq)
pub(all) enum ServerNotification {
  Cancelled(CancelledNotificationParams)
  Progress(ProgressNotificationParams)
  Message(LoggingMessageNotificationParams)
  ResourceUpdated(uri~ : String)
  ResourceListChanged
  ToolListChanged
  PromptListChanged
  Initialized
  RootsListChanged
}

///|
pub impl ToJson for ServerNotification with fn to_json(
  self : ServerNotification,
) -> Json {
  let obj : Map[String, Json] = Map([])
  match self {
    Cancelled(params) => {
      put_str(obj, "method", notification_cancelled)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    Progress(params) => {
      put_str(obj, "method", notification_progress)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    Message(params) => {
      put_str(obj, "method", notification_message)
      put_opt_json(obj, "params", Some(params.to_json()))
    }
    ResourceUpdated(uri~) => {
      put_str(obj, "method", notification_resource_updated)
      put_opt_map(obj, "params", Some({ "uri": Json::string(uri) }))
    }
    ResourceListChanged =>
      put_str(obj, "method", notification_resource_list_changed)
    ToolListChanged => put_str(obj, "method", notification_tool_list_changed)
    PromptListChanged =>
      put_str(obj, "method", notification_prompt_list_changed)
    Initialized => put_str(obj, "method", notification_initialized)
    RootsListChanged => put_str(obj, "method", notification_roots_list_changed)
  }
  put_str(obj, "jsonrpc", "2.0")
  Json(obj)
}

///|
/// A typed request a client can send to a server.
#derive(Debug, Eq)
pub(all) enum ClientRequest {
  Initialize(InitializeRequestParams)
  Ping(meta~ : Map[String, Json]?)
  ListTools(PaginatedRequestParams)
  CallTool(CallToolRequestParams)
  ListResources(PaginatedRequestParams)
  ReadResource(ReadResourceRequestParams)
  Subscribe(SubscribeRequestParams)
  Unsubscribe(SubscribeRequestParams)
  ListPrompts(PaginatedRequestParams)
  GetPrompt(GetPromptRequestParams)
  Complete(CompleteRequestParams)
  SetLevel(SetLevelRequestParams)
  InputResponse(InputResponseRequestParams)
}

///|
/// A typed request a server can send to a client.
#derive(Debug, Eq)
pub(all) enum ServerRequest {
  Ping(meta~ : Map[String, Json]?)
  CreateMessage(CreateMessageRequestParams)
  Elicit(ElicitRequestParams)
  ListRoots(meta~ : Map[String, Json]?)
}
