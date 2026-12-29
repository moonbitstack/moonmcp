///|
/// One guard-channel request a client must answer (SEP-2322).
#derive(Debug, Eq)
pub(all) struct InputRequest {
  id : String
  request : Json
}

///|
pub impl ToJson for InputRequest with fn to_json(self : InputRequest) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "id", self.id)
  put_opt_json(obj, "request", Some(self.request))
  Json(obj)
}

///|
pub impl FromJson for InputRequest with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> InputRequest raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "InputRequest")
  {
    id: req_str(obj, path, "InputRequest", "id"),
    request: obj.get("request").unwrap_or(Json::null()),
  }
}

///|
/// Tells the client to answer the carried requests and re-issue the call.
#derive(Debug, Eq)
pub(all) struct InputRequiredResult {
  input_requests : Array[InputRequest]
  request_state : String?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for InputRequiredResult with fn to_json(
  self : InputRequiredResult,
) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(
    obj,
    "inputRequests",
    Some(self.input_requests.map(InputRequest::to_json)),
  )
  put_opt_str(obj, "requestState", self.request_state)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for InputRequiredResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> InputRequiredResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "InputRequiredResult")
  {
    input_requests: req_array(obj, path, "InputRequiredResult", "inputRequests").map(value => {
        @json.from_json(value)
      },
    ),
    request_state: opt_str(obj, path, "requestState"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// A task handle minted for task-augmented execution (SEP-2663).
#derive(Debug, Eq)
pub(all) struct CreateTaskResult {
  task : Json
  meta : Map[String, Json]?
}

///|
pub impl ToJson for CreateTaskResult with fn to_json(self : CreateTaskResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_json(obj, "task", Some(self.task))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for CreateTaskResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> CreateTaskResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "CreateTaskResult")
  {
    task: obj.get("task").unwrap_or(Json::null()),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// A discovery reply wrapping any core result, tagged with its type.
#derive(Debug, Eq)
pub(all) struct DiscoverResult {
  result_type : String
  result : Json
  ttl_ms : Int32?
  cache_scope : CacheScope?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for DiscoverResult with fn to_json(self : DiscoverResult) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "resultType", self.result_type)
  match self.result {
    Object(result_obj) =>
      for key, value in result_obj {
        obj[key] = value
      }
    _ => put_opt_json(obj, "result", Some(self.result))
  }
  put_opt_int(obj, "ttlMs", self.ttl_ms)
  put_opt_cache_scope(obj, "cacheScope", self.cache_scope)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for DiscoverResult with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> DiscoverResult raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "DiscoverResult")
  let result_type = req_str(obj, path, "DiscoverResult", "resultType")
  let result : Map[String, Json] = Map([])
  for key, value in obj {
    if key != "resultType" &&
      key != "_meta" &&
      key != "ttlMs" &&
      key != "cacheScope" {
      result[key] = value
    }
  }
  {
    result_type,
    result: Json(result),
    ttl_ms: opt_int(obj, path, "ttlMs"),
    cache_scope: opt_cache_scope(obj, path, "cacheScope"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
pub extend CreateTaskResult with @json.FromJson::{from_json}

///|
pub extend CreateTaskResult with Debug::{to_repr}

///|
pub extend CreateTaskResult with Eq::{not_equal, equal}

///|
pub extend CreateTaskResult with ToJson::{to_json}

///|
pub extend DiscoverResult with @json.FromJson::{from_json}

///|
pub extend DiscoverResult with Debug::{to_repr}

///|
pub extend DiscoverResult with Eq::{not_equal, equal}

///|
pub extend DiscoverResult with ToJson::{to_json}

///|
pub extend InputRequest with @json.FromJson::{from_json}

///|
pub extend InputRequest with Debug::{to_repr}

///|
pub extend InputRequest with Eq::{not_equal, equal}

///|
pub extend InputRequest with ToJson::{to_json}

///|
pub extend InputRequiredResult with @json.FromJson::{from_json}

///|
pub extend InputRequiredResult with Debug::{to_repr}

///|
pub extend InputRequiredResult with Eq::{not_equal, equal}

///|
pub extend InputRequiredResult with ToJson::{to_json}
