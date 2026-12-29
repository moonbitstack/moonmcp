///|
/// The result of a `tools/list` call.
#derive(Debug, Eq)
pub(all) struct ListToolsResult {
  tools : Array[Tool]
  next_cursor : String?
  ttl_ms : Int32?
  cache_scope : CacheScope?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ListToolsResult with fn to_json(self : ListToolsResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(obj, "tools", Some(self.tools.map(Tool::to_json)))
  put_opt_str(obj, "nextCursor", self.next_cursor)
  put_opt_int(obj, "ttlMs", self.ttl_ms)
  put_opt_cache_scope(obj, "cacheScope", self.cache_scope)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ListToolsResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ListToolsResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ListToolsResult")
  {
    tools: req_array(obj, path, "ListToolsResult", "tools").map(value => {
      @json.from_json(value)
    }),
    next_cursor: opt_str(obj, path, "nextCursor"),
    ttl_ms: opt_int(obj, path, "ttlMs"),
    cache_scope: opt_cache_scope(obj, path, "cacheScope"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// The result of a `tools/call` call.
#derive(Debug, Eq)
pub(all) struct CallToolResult {
  content : Array[ContentBlock]
  structured_content : Map[String, Json]?
  is_error : Bool
  meta : Map[String, Json]?
}

///|
pub fn CallToolResult::new(content : Array[ContentBlock]) -> CallToolResult {
  { content, structured_content: None, is_error: false, meta: None, }
}

///|
pub fn CallToolResult::error(message : String) -> CallToolResult {
  {
    content: [text_block(message)],
    structured_content: None,
    is_error: true,
    meta: None,
  }
}

///|
pub impl ToJson for CallToolResult with fn to_json(self : CallToolResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(obj, "content", Some(self.content.map(ContentBlock::to_json)))
  put_opt_map(obj, "structuredContent", self.structured_content)
  put_opt_bool(obj, "isError", Some(self.is_error))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for CallToolResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CallToolResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CallToolResult")
  {
    content: opt_array(obj, path, "content")
    .unwrap_or([])
    .map(value => @json.from_json(value)),
    structured_content: opt_obj(obj, path, "structuredContent"),
    is_error: opt_bool(obj, path, "isError").unwrap_or(false),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// The result of an elicitation round trip.
#derive(Debug, Eq)
pub(all) struct ElicitResult {
  action : String
  content : Map[String, Json]?
  meta : Map[String, Json]?
}

///|
pub fn ElicitResult::accept(content : Map[String, Json]) -> ElicitResult {
  { action: "accept", content: Some(content), meta: None, }
}

///|
pub fn ElicitResult::decline() -> ElicitResult {
  { action: "decline", content: None, meta: None, }
}

///|
pub fn ElicitResult::cancel() -> ElicitResult {
  { action: "cancel", content: None, meta: None, }
}

///|
pub impl ToJson for ElicitResult with fn to_json(self : ElicitResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "action", self.action)
  put_opt_map(obj, "content", self.content)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ElicitResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ElicitResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ElicitResult")
  {
    action: req_str(obj, path, "ElicitResult", "action"),
    content: opt_obj(obj, path, "content"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// The result of a `roots/list` call.
#derive(Debug, Eq)
pub(all) struct ListRootsResult {
  roots : Array[Root]
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ListRootsResult with fn to_json(self : ListRootsResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(obj, "roots", Some(self.roots.map(Root::to_json)))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ListRootsResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ListRootsResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ListRootsResult")
  {
    roots: req_array(obj, path, "ListRootsResult", "roots").map(value => {
      @json.from_json(value)
    }),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
pub extend CallToolResult with @json.FromJson::{from_json}

///|
pub extend CallToolResult with Debug::{to_repr}

///|
pub extend CallToolResult with Eq::{not_equal, equal}

///|
pub extend CallToolResult with ToJson::{to_json}

///|
pub extend ElicitResult with @json.FromJson::{from_json}

///|
pub extend ElicitResult with Debug::{to_repr}

///|
pub extend ElicitResult with Eq::{not_equal, equal}

///|
pub extend ElicitResult with ToJson::{to_json}

///|
pub extend ListRootsResult with @json.FromJson::{from_json}

///|
pub extend ListRootsResult with Debug::{to_repr}

///|
pub extend ListRootsResult with Eq::{not_equal, equal}

///|
pub extend ListRootsResult with ToJson::{to_json}

///|
pub extend ListToolsResult with @json.FromJson::{from_json}

///|
pub extend ListToolsResult with Debug::{to_repr}

///|
pub extend ListToolsResult with Eq::{not_equal, equal}

///|
pub extend ListToolsResult with ToJson::{to_json}

///|
/// The result of a `resources/list` call.
#derive(Debug, Eq)
pub(all) struct ListResourcesResult {
  resources : Array[Resource]
  next_cursor : String?
  ttl_ms : Int32?
  cache_scope : CacheScope?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ListResourcesResult with fn to_json(
  self : ListResourcesResult,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(obj, "resources", Some(self.resources.map(Resource::to_json)))
  put_opt_str(obj, "nextCursor", self.next_cursor)
  put_opt_int(obj, "ttlMs", self.ttl_ms)
  put_opt_cache_scope(obj, "cacheScope", self.cache_scope)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ListResourcesResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ListResourcesResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ListResourcesResult")
  {
    resources: req_array(obj, path, "ListResourcesResult", "resources").map(value => {
      @json.from_json(value)
    }),
    next_cursor: opt_str(obj, path, "nextCursor"),
    ttl_ms: opt_int(obj, path, "ttlMs"),
    cache_scope: opt_cache_scope(obj, path, "cacheScope"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// The result of a `resources/read` call.
#derive(Debug, Eq)
pub(all) struct ReadResourceResult {
  contents : Array[ResourceContents]
  ttl_ms : Int32?
  cache_scope : CacheScope?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ReadResourceResult with fn to_json(
  self : ReadResourceResult,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(
    obj,
    "contents",
    Some(self.contents.map(ResourceContents::to_json)),
  )
  put_opt_int(obj, "ttlMs", self.ttl_ms)
  put_opt_cache_scope(obj, "cacheScope", self.cache_scope)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ReadResourceResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ReadResourceResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ReadResourceResult")
  {
    contents: req_array(obj, path, "ReadResourceResult", "contents").map(value => {
      @json.from_json(value)
    }),
    ttl_ms: opt_int(obj, path, "ttlMs"),
    cache_scope: opt_cache_scope(obj, path, "cacheScope"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// The result of a `resources/templates/list` call.
#derive(Debug, Eq)
pub(all) struct ListResourceTemplatesResult {
  resource_templates : Array[ResourceTemplate]
  next_cursor : String?
  ttl_ms : Int32?
  cache_scope : CacheScope?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ListResourceTemplatesResult with fn to_json(
  self : ListResourceTemplatesResult,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(
    obj,
    "resourceTemplates",
    Some(self.resource_templates.map(ResourceTemplate::to_json)),
  )
  put_opt_str(obj, "nextCursor", self.next_cursor)
  put_opt_int(obj, "ttlMs", self.ttl_ms)
  put_opt_cache_scope(obj, "cacheScope", self.cache_scope)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ListResourceTemplatesResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ListResourceTemplatesResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ListResourceTemplatesResult")
  {
    resource_templates: req_array(
      obj, path, "ListResourceTemplatesResult", "resourceTemplates",
    ).map(value => @json.from_json(value)),
    next_cursor: opt_str(obj, path, "nextCursor"),
    ttl_ms: opt_int(obj, path, "ttlMs"),
    cache_scope: opt_cache_scope(obj, path, "cacheScope"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
pub extend ListResourceTemplatesResult with @json.FromJson::{from_json}

///|
pub extend ListResourceTemplatesResult with Debug::{to_repr}

///|
pub extend ListResourceTemplatesResult with Eq::{not_equal, equal}

///|
pub extend ListResourceTemplatesResult with ToJson::{to_json}

///|
pub extend ListResourcesResult with @json.FromJson::{from_json}

///|
pub extend ListResourcesResult with Debug::{to_repr}

///|
pub extend ListResourcesResult with Eq::{not_equal, equal}

///|
pub extend ListResourcesResult with ToJson::{to_json}

///|
pub extend ReadResourceResult with @json.FromJson::{from_json}

///|
pub extend ReadResourceResult with Debug::{to_repr}

///|
pub extend ReadResourceResult with Eq::{not_equal, equal}

///|
pub extend ReadResourceResult with ToJson::{to_json}
