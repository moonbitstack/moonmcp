///|
/// The name and version of an MCP implementation.
#derive(Debug, Eq)
pub(all) struct Implementation {
  name : String
  title : String?
  version : String
}

///|
pub impl ToJson for Implementation with fn to_json(self : Implementation) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "name", self.name)
  put_opt_str(obj, "title", self.title)
  put_str(obj, "version", self.version)
  Json(obj)
}

///|
pub impl FromJson for Implementation with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> Implementation raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "Implementation")
  {
    name: req_str(obj, path, "Implementation", "name"),
    title: opt_str(obj, path, "title"),
    version: req_str(obj, path, "Implementation", "version"),
  }
}

///|
/// Tool listings only need list-change notifications.
#derive(Debug, Eq)
pub(all) struct ToolCapabilities {
  list_changed : Bool?
}

///|
/// Resource capability flags.
#derive(Debug, Eq)
pub(all) struct ResourcesCapabilities {
  subscribe : Bool?
  list_changed : Bool?
}

///|
/// Prompt listings only need list-change notifications.
#derive(Debug, Eq)
pub(all) struct PromptsCapabilities {
  list_changed : Bool?
}

///|
/// What a server supports; absent groups mean the feature is off.
#derive(Debug, Eq)
pub(all) struct ServerCapabilities {
  experimental : Map[String, Json]?
  extensions : Map[String, Json]?
  logging : Bool?
  completions : Bool?
  prompts : PromptsCapabilities?
  resources : ResourcesCapabilities?
  tools : ToolCapabilities?
  tasks : Bool?
}

///|
pub fn ServerCapabilities::new() -> ServerCapabilities {
  {
    experimental: None,
    extensions: None,
    logging: None,
    completions: None,
    prompts: None,
    resources: None,
    tools: None,
    tasks: None,
  }
}

///|
pub impl ToJson for ServerCapabilities with fn to_json(
  self : ServerCapabilities,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_map(obj, "experimental", self.experimental)
  put_opt_map(obj, "extensions", self.extensions)
  if self.logging is Some(true) {
    put_opt_map(obj, "logging", Some({}))
  }
  if self.completions is Some(true) {
    put_opt_map(obj, "completions", Some({}))
  }
  if self.tasks is Some(true) {
    put_opt_map(obj, "tasks", Some({}))
  }
  if self.prompts is Some(prompts) {
    let prompts_obj : Map[String, Json] = Map([])
    put_opt_bool(prompts_obj, "listChanged", prompts.list_changed)
    put_opt_map(obj, "prompts", Some(prompts_obj))
  }
  if self.resources is Some(resources) {
    let resources_obj : Map[String, Json] = Map([])
    put_opt_bool(resources_obj, "subscribe", resources.subscribe)
    put_opt_bool(resources_obj, "listChanged", resources.list_changed)
    put_opt_map(obj, "resources", Some(resources_obj))
  }
  if self.tools is Some(tools) {
    let tools_obj : Map[String, Json] = Map([])
    put_opt_bool(tools_obj, "listChanged", tools.list_changed)
    put_opt_map(obj, "tools", Some(tools_obj))
  }
  Json(obj)
}

///|
pub impl FromJson for ServerCapabilities with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ServerCapabilities raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ServerCapabilities")
  fn prompts_caps() -> PromptsCapabilities? raise @json.JsonDecodeError {
    match opt_obj(obj, path, "prompts") {
      Some(p) => Some({ list_changed: opt_bool(p, path, "listChanged"), })
      None => None
    }
  }

  fn resources_caps() -> ResourcesCapabilities? raise @json.JsonDecodeError {
    match opt_obj(obj, path, "resources") {
      Some(r) =>
        Some({
          subscribe: opt_bool(r, path, "subscribe"),
          list_changed: opt_bool(r, path, "listChanged"),
        })
      None => None
    }
  }

  fn tools_caps() -> ToolCapabilities? raise @json.JsonDecodeError {
    match opt_obj(obj, path, "tools") {
      Some(t) => Some({ list_changed: opt_bool(t, path, "listChanged"), })
      None => None
    }
  }

  {
    experimental: opt_obj(obj, path, "experimental"),
    extensions: opt_obj(obj, path, "extensions"),
    logging: opt_obj(obj, path, "logging").map_or(None, fn(_) { Some(true) }),
    completions: opt_obj(obj, path, "completions").map_or(None, fn(_) {
      Some(true)
    }),
    tasks: opt_obj(obj, path, "tasks").map_or(None, fn(_) { Some(true) }),
    prompts: prompts_caps(),
    resources: resources_caps(),
    tools: tools_caps(),
  }
}

///|
/// What a client supports.
#derive(Debug, Eq)
pub(all) struct ClientCapabilities {
  experimental : Map[String, Json]?
  extensions : Map[String, Json]?
  roots_list_changed : Bool?
  sampling : Bool?
  elicitation : Bool?
  tasks : Bool?
}

///|
/// A client that asks for nothing beyond the core protocol.
pub fn ClientCapabilities::new() -> ClientCapabilities {
  {
    experimental: None,
    extensions: None,
    roots_list_changed: None,
    sampling: None,
    elicitation: None,
    tasks: None,
  }
}

///|
pub impl ToJson for ClientCapabilities with fn to_json(
  self : ClientCapabilities,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_map(obj, "experimental", self.experimental)
  put_opt_map(obj, "extensions", self.extensions)
  if self.roots_list_changed is Some(true) {
    put_opt_map(obj, "roots", Some({ "listChanged": Json::boolean(true) }))
  }
  if self.sampling is Some(true) {
    put_opt_map(obj, "sampling", Some({}))
  }
  if self.elicitation is Some(true) {
    put_opt_map(obj, "elicitation", Some({}))
  }
  if self.tasks is Some(true) {
    put_opt_map(obj, "tasks", Some({}))
  }
  Json(obj)
}

///|
pub impl FromJson for ClientCapabilities with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ClientCapabilities raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ClientCapabilities")
  {
    experimental: opt_obj(obj, path, "experimental"),
    extensions: opt_obj(obj, path, "extensions"),
    roots_list_changed: match opt_obj(obj, path, "roots") {
      Some(roots) => opt_bool(roots, path, "listChanged")
      None => None
    },
    sampling: opt_obj(obj, path, "sampling").map_or(None, fn(_) { Some(true) }),
    elicitation: opt_obj(obj, path, "elicitation").map_or(None, fn(_) {
      Some(true)
    }),
    tasks: opt_obj(obj, path, "tasks").map_or(None, fn(_) { Some(true) }),
  }
}

///|
pub extend ClientCapabilities with @json.FromJson::{from_json}

///|
pub extend ClientCapabilities with Debug::{to_repr}

///|
pub extend ClientCapabilities with Eq::{not_equal, equal}

///|
pub extend ClientCapabilities with ToJson::{to_json}

///|
pub extend Implementation with @json.FromJson::{from_json}

///|
pub extend Implementation with Debug::{to_repr}

///|
pub extend Implementation with Eq::{not_equal, equal}

///|
pub extend Implementation with ToJson::{to_json}

///|
pub extend PromptsCapabilities with Debug::{to_repr}

///|
pub extend PromptsCapabilities with Eq::{not_equal, equal}

///|
pub extend ResourcesCapabilities with Debug::{to_repr}

///|
pub extend ResourcesCapabilities with Eq::{not_equal, equal}

///|
pub extend ServerCapabilities with @json.FromJson::{from_json}

///|
pub extend ServerCapabilities with Debug::{to_repr}

///|
pub extend ServerCapabilities with Eq::{not_equal, equal}

///|
pub extend ServerCapabilities with ToJson::{to_json}

///|
pub extend ToolCapabilities with Debug::{to_repr}

///|
pub extend ToolCapabilities with Eq::{not_equal, equal}

///|
/// The notifications a client opts in to on a `subscriptions/listen` stream.
/// Every field is off unless asked for, so a server that honours this sends
/// only what the client named.
#derive(Debug, Eq)
pub(all) struct SubscriptionFilter {
  tools_list_changed : Bool?
  prompts_list_changed : Bool?
  resources_list_changed : Bool?
  resource_subscriptions : Array[String]?
}

///|
/// A filter that asks for nothing, which is what an empty object decodes to.
pub fn SubscriptionFilter::new() -> SubscriptionFilter {
  {
    tools_list_changed: None,
    prompts_list_changed: None,
    resources_list_changed: None,
    resource_subscriptions: None,
  }
}

///|
/// Whether the client asked for the notification that a list changed.
pub fn SubscriptionFilter::wants(
  self : SubscriptionFilter,
  notification : String,
) -> Bool {
  match notification {
    "notifications/tools/list_changed" => self.tools_list_changed == Some(true)
    "notifications/prompts/list_changed" =>
      self.prompts_list_changed == Some(true)
    "notifications/resources/list_changed" =>
      self.resources_list_changed == Some(true)
    "notifications/resources/updated" => self.resource_subscriptions is Some(_)
    _ => false
  }
}

///|
pub impl ToJson for SubscriptionFilter with fn to_json(
  self : SubscriptionFilter,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_bool(obj, "toolsListChanged", self.tools_list_changed)
  put_opt_bool(obj, "promptsListChanged", self.prompts_list_changed)
  put_opt_bool(obj, "resourcesListChanged", self.resources_list_changed)
  put_opt_str_array(obj, "resourceSubscriptions", self.resource_subscriptions)
  Json(obj)
}

///|
pub impl FromJson for SubscriptionFilter with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> SubscriptionFilter raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "SubscriptionFilter")
  {
    tools_list_changed: opt_bool(obj, path, "toolsListChanged"),
    prompts_list_changed: opt_bool(obj, path, "promptsListChanged"),
    resources_list_changed: opt_bool(obj, path, "resourcesListChanged"),
    resource_subscriptions: opt_str_array(obj, path, "resourceSubscriptions"),
  }
}

///|
pub extend SubscriptionFilter with @json.FromJson::{from_json}

///|
pub extend SubscriptionFilter with Debug::{to_repr}

///|
pub extend SubscriptionFilter with Eq::{not_equal, equal}

///|
pub extend SubscriptionFilter with ToJson::{to_json}
