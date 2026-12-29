///|
/// A prompt reference used for completion.
#derive(Debug, Eq)
pub(all) enum Reference {
  PromptReference(name~ : String)
  ResourceTemplateReference(uri~ : String)
}

///|
pub impl ToJson for Reference with fn to_json(self : Reference) -> Json {
  let obj : Map[String, Json] = Map([])
  match self {
    PromptReference(name~) => {
      put_str(obj, "type", "ref/prompt")
      put_str(obj, "name", name)
    }
    ResourceTemplateReference(uri~) => {
      put_str(obj, "type", "ref/resource")
      put_str(obj, "uri", uri)
    }
  }
  Json(obj)
}

///|
pub impl FromJson for Reference with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> Reference raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "Reference")
  match req_str(obj, path, "Reference", "type") {
    "ref/prompt" =>
      PromptReference(name=req_str(obj, path, "Reference", "name"))
    "ref/resource" =>
      ResourceTemplateReference(uri=req_str(obj, path, "Reference", "uri"))
    ref_type => raise decode_error(path, "Reference: unknown type \{ref_type}")
  }
}

///|
/// One argument offered for completion: which argument it is, and the value to complete.
#derive(Debug, Eq)
pub(all) struct CompletionArgument {
  name : String
  value : String
}

///|
pub impl ToJson for CompletionArgument with fn to_json(
  self : CompletionArgument,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "name", self.name)
  put_str(obj, "value", self.value)
  Json(obj)
}

///|
pub impl FromJson for CompletionArgument with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CompletionArgument raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CompletionArgument")
  {
    name: req_str(obj, path, "CompletionArgument", "name"),
    value: req_str(obj, path, "CompletionArgument", "value"),
  }
}

///|
/// `tools/call` request parameters.
#derive(Debug, Eq)
pub(all) struct CallToolRequestParams {
  name : String
  arguments : Map[String, Json]?
  meta : Map[String, Json]?
}

///|
pub fn CallToolRequestParams::progress_token(
  self : CallToolRequestParams,
) -> String? {
  progress_token_of(self.meta)
}

///|
pub impl ToJson for CallToolRequestParams with fn to_json(
  self : CallToolRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "name", self.name)
  put_opt_map(obj, "arguments", self.arguments)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for CallToolRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CallToolRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CallToolRequestParams")
  {
    name: req_str(obj, path, "CallToolRequestParams", "name"),
    arguments: opt_obj(obj, path, "arguments"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// `resources/read` request parameters.
#derive(Debug, Eq)
pub(all) struct ReadResourceRequestParams {
  uri : String
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ReadResourceRequestParams with fn to_json(
  self : ReadResourceRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "uri", self.uri)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ReadResourceRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ReadResourceRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ReadResourceRequestParams")
  {
    uri: req_str(obj, path, "ReadResourceRequestParams", "uri"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// `resources/subscribe` request parameters.
#derive(Debug, Eq)
pub(all) struct SubscribeRequestParams {
  uri : String
  meta : Map[String, Json]?
}

///|
pub impl ToJson for SubscribeRequestParams with fn to_json(
  self : SubscribeRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "uri", self.uri)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for SubscribeRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> SubscribeRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "SubscribeRequestParams")
  {
    uri: req_str(obj, path, "SubscribeRequestParams", "uri"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// `prompts/get` request parameters.
#derive(Debug, Eq)
pub(all) struct GetPromptRequestParams {
  name : String
  arguments : Map[String, Json]?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for GetPromptRequestParams with fn to_json(
  self : GetPromptRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "name", self.name)
  put_opt_map(obj, "arguments", self.arguments)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for GetPromptRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> GetPromptRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "GetPromptRequestParams")
  {
    name: req_str(obj, path, "GetPromptRequestParams", "name"),
    arguments: opt_obj(obj, path, "arguments"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// `completion/complete` request parameters.
#derive(Debug, Eq)
pub(all) struct CompleteRequestParams {
  reference : Reference
  argument : CompletionArgument
  /// The other arguments the client already has values for, which a completion may depend on.
  arguments : Map[String, String]?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for CompleteRequestParams with fn to_json(
  self : CompleteRequestParams,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_json(obj, "ref", Some(Reference::to_json(self.reference)))
  put_opt_json(obj, "argument", Some(self.argument.to_json()))
  if self.arguments is Some(arguments) {
    let values : Map[String, Json] = Map([])
    for name, value in arguments {
      values[name] = Json::string(value)
    }
    obj["context"] = { "arguments": Json(values) }
  }
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for CompleteRequestParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CompleteRequestParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CompleteRequestParams")
  let arguments = match obj.get("context") {
    Some(Object({ "arguments": Object(values), .. })) => {
      let out : Map[String, String] = Map([])
      for name, value in values {
        if value is String(text) {
          out[name] = text
        }
      }
      Some(out)
    }
    _ => None
  }
  {
    reference: @json.from_json(obj.get("ref").unwrap_or(Json::null())),
    argument: @json.from_json(obj.get("argument").unwrap_or(Json::null())),
    arguments,
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
pub extend CallToolRequestParams with @json.FromJson::{from_json}

///|
pub extend CallToolRequestParams with Debug::{to_repr}

///|
pub extend CallToolRequestParams with Eq::{not_equal, equal}

///|
pub extend CallToolRequestParams with ToJson::{to_json}

///|
pub extend CompleteRequestParams with @json.FromJson::{from_json}

///|
pub extend CompleteRequestParams with Debug::{to_repr}

///|
pub extend CompleteRequestParams with Eq::{not_equal, equal}

///|
pub extend CompleteRequestParams with ToJson::{to_json}

///|
pub extend CompletionArgument with @json.FromJson::{from_json}

///|
pub extend CompletionArgument with Debug::{to_repr}

///|
pub extend CompletionArgument with Eq::{not_equal, equal}

///|
pub extend CompletionArgument with ToJson::{to_json}

///|
pub extend GetPromptRequestParams with @json.FromJson::{from_json}

///|
pub extend GetPromptRequestParams with Debug::{to_repr}

///|
pub extend GetPromptRequestParams with Eq::{not_equal, equal}

///|
pub extend GetPromptRequestParams with ToJson::{to_json}

///|
pub extend ReadResourceRequestParams with @json.FromJson::{from_json}

///|
pub extend ReadResourceRequestParams with Debug::{to_repr}

///|
pub extend ReadResourceRequestParams with Eq::{not_equal, equal}

///|
pub extend ReadResourceRequestParams with ToJson::{to_json}

///|
pub extend Reference with @json.FromJson::{from_json}

///|
pub extend Reference with Debug::{to_repr}

///|
pub extend Reference with Eq::{not_equal, equal}

///|
pub extend Reference with ToJson::{to_json}

///|
pub extend SubscribeRequestParams with @json.FromJson::{from_json}

///|
pub extend SubscribeRequestParams with Debug::{to_repr}

///|
pub extend SubscribeRequestParams with Eq::{not_equal, equal}

///|
pub extend SubscribeRequestParams with ToJson::{to_json}
