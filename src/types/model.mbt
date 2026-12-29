///|
/// UI hints for a tool.
#derive(Debug, Eq)
pub(all) struct ToolAnnotations {
  title : String?
  read_only_hint : Bool?
  destructive_hint : Bool?
  idempotent_hint : Bool?
  open_world_hint : Bool?
}

///|
pub impl ToJson for ToolAnnotations with fn to_json(self : ToolAnnotations) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_str(obj, "title", self.title)
  put_opt_bool(obj, "readOnlyHint", self.read_only_hint)
  put_opt_bool(obj, "destructiveHint", self.destructive_hint)
  put_opt_bool(obj, "idempotentHint", self.idempotent_hint)
  put_opt_bool(obj, "openWorldHint", self.open_world_hint)
  Json(obj)
}

///|
pub impl FromJson for ToolAnnotations with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ToolAnnotations raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ToolAnnotations")
  {
    title: opt_str(obj, path, "title"),
    read_only_hint: opt_bool(obj, path, "readOnlyHint"),
    destructive_hint: opt_bool(obj, path, "destructiveHint"),
    idempotent_hint: opt_bool(obj, path, "idempotentHint"),
    open_world_hint: opt_bool(obj, path, "openWorldHint"),
  }
}

///|
/// Task execution configuration advertised on a tool (SEP-1686).
#derive(Debug, Eq)
pub(all) struct ToolExecution {
  task_support : @tasks.TaskMode
}

///|
pub impl ToJson for ToolExecution with fn to_json(self : ToolExecution) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "taskSupport", self.task_support.to_wire())
  Json(obj)
}

///|
pub impl FromJson for ToolExecution with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ToolExecution raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ToolExecution")
  let mode = match
    @tasks.task_mode_from_wire(
      req_str(obj, path, "ToolExecution", "taskSupport"),
    ) {
    Some(mode) => mode
    None => raise decode_error(path, "ToolExecution: invalid taskSupport value")
  }
  { task_support: mode, }
}

///|
/// A tool exposed to the client.
#derive(Debug, Eq)
pub(all) struct Tool {
  name : String
  title : String?
  description : String?
  input_schema : Json
  output_schema : Json?
  icons : Array[Icon]?
  annotations : ToolAnnotations?
  execution : ToolExecution?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for Tool with fn to_json(self : Tool) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "name", self.name)
  put_opt_str(obj, "title", self.title)
  put_opt_str(obj, "description", self.description)
  put_opt_json(obj, "inputSchema", Some(self.input_schema))
  put_opt_json(obj, "outputSchema", self.output_schema)
  put_opt_array(
    obj,
    "icons",
    self.icons.map(fn(icons) { icons.map(Icon::to_json) }),
  )
  put_opt_json(
    obj,
    "annotations",
    self.annotations.map(ToolAnnotations::to_json),
  )
  put_opt_json(obj, "execution", self.execution.map(ToolExecution::to_json))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for Tool with fn from_json(json : Json, path : @json.JsonPath) -> Tool raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "Tool")
  {
    name: req_str(obj, path, "Tool", "name"),
    title: opt_str(obj, path, "title"),
    description: opt_str(obj, path, "description"),
    input_schema: obj.get("inputSchema").unwrap_or(Json::null()),
    output_schema: obj.get("outputSchema"),
    icons: match opt_array(obj, path, "icons") {
      Some(values) => Some(values.map(value => @json.from_json(value)))
      None => None
    },
    annotations: match obj.get("annotations") {
      Some(value) => Some(@json.from_json(value))
      None => None
    },
    execution: match obj.get("execution") {
      Some(value) => Some(@json.from_json(value))
      None => None
    },
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// One argument of a prompt template.
#derive(Debug, Eq)
pub(all) struct PromptArgument {
  name : String
  title : String?
  description : String?
  required : Bool?
}

///|
pub impl ToJson for PromptArgument with fn to_json(self : PromptArgument) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "name", self.name)
  put_opt_str(obj, "title", self.title)
  put_opt_str(obj, "description", self.description)
  put_opt_bool(obj, "required", self.required)
  Json(obj)
}

///|
pub impl FromJson for PromptArgument with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> PromptArgument raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "PromptArgument")
  {
    name: req_str(obj, path, "PromptArgument", "name"),
    title: opt_str(obj, path, "title"),
    description: opt_str(obj, path, "description"),
    required: opt_bool(obj, path, "required"),
  }
}

///|
/// A prompt template exposed to the client.
#derive(Debug, Eq)
pub(all) struct Prompt {
  name : String
  title : String?
  description : String?
  arguments : Array[PromptArgument]?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for Prompt with fn to_json(self : Prompt) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "name", self.name)
  put_opt_str(obj, "title", self.title)
  put_opt_str(obj, "description", self.description)
  put_opt_array(
    obj,
    "arguments",
    self.arguments.map(fn(args) { args.map(PromptArgument::to_json) }),
  )
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for Prompt with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> Prompt raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "Prompt")
  {
    name: req_str(obj, path, "Prompt", "name"),
    title: opt_str(obj, path, "title"),
    description: opt_str(obj, path, "description"),
    arguments: match opt_array(obj, path, "arguments") {
      Some(values) => Some(values.map(value => @json.from_json(value)))
      None => None
    },
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// One message in a sampling round trip.
#derive(Debug, Eq)
pub(all) enum Role {
  User
  Assistant
}

///|
pub fn Role::to_wire(self : Role) -> String {
  match self {
    User => "user"
    Assistant => "assistant"
  }
}

///|
/// The author a message names, or `None` for one that is neither the client
/// nor the server.
pub fn role_from_wire(value : String) -> Role? {
  match value {
    "user" => Some(User)
    "assistant" => Some(Assistant)
    _ => None
  }
}

///|
pub extend Prompt with @json.FromJson::{from_json}

///|
pub extend Prompt with Debug::{to_repr}

///|
pub extend Prompt with Eq::{not_equal, equal}

///|
pub extend Prompt with ToJson::{to_json}

///|
pub extend PromptArgument with @json.FromJson::{from_json}

///|
pub extend PromptArgument with Debug::{to_repr}

///|
pub extend PromptArgument with Eq::{not_equal, equal}

///|
pub extend PromptArgument with ToJson::{to_json}

///|
pub extend Role with Debug::{to_repr}

///|
pub extend Role with Eq::{not_equal, equal}

///|
pub extend Tool with @json.FromJson::{from_json}

///|
pub extend Tool with Debug::{to_repr}

///|
pub extend Tool with Eq::{not_equal, equal}

///|
pub extend Tool with ToJson::{to_json}

///|
pub extend ToolAnnotations with @json.FromJson::{from_json}

///|
pub extend ToolAnnotations with Debug::{to_repr}

///|
pub extend ToolAnnotations with Eq::{not_equal, equal}

///|
pub extend ToolAnnotations with ToJson::{to_json}

///|
pub extend ToolExecution with @json.FromJson::{from_json}

///|
pub extend ToolExecution with Debug::{to_repr}

///|
pub extend ToolExecution with Eq::{not_equal, equal}

///|
pub extend ToolExecution with ToJson::{to_json}
