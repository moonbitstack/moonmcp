///|
/// One message of a sampling conversation, as the client's model is shown it.
#derive(Debug, Eq)
pub(all) struct SamplingMessage {
  role : Role
  content : ContentBlock
}

///|
pub impl ToJson for SamplingMessage with fn to_json(self : SamplingMessage) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "role", self.role.to_wire())
  put_opt_json(obj, "content", Some(ContentBlock::to_json(self.content)))
  Json(obj)
}

///|
pub impl FromJson for SamplingMessage with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> SamplingMessage raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "SamplingMessage")
  let role = match
    role_from_wire(req_str(obj, path, "SamplingMessage", "role")) {
    Some(r) => r
    None => raise decode_error(path, "SamplingMessage: invalid role")
  }
  {
    role,
    content: @json.from_json(obj.get("content").unwrap_or(Json::null())),
  }
}

///|
/// Client hints steering server-side model selection.
#derive(Debug, Eq)
pub(all) struct ModelHint {
  name : String
}

///|
/// What a client prefers of a model: named hints, and the weight it gives cost and speed.
#derive(Debug, Eq)
pub(all) struct ModelPreferences {
  hints : Array[ModelHint]?
  cost_priority : Double?
  speed_priority : Double?
  intelligence_priority : Double?
}

///|
pub impl ToJson for ModelPreferences with fn to_json(self : ModelPreferences) -> Json {
  let obj : Map[String, Json] = Map([])
  put_opt_array(
    obj,
    "hints",
    self.hints.map(fn(hints) { hints.map(fn(h) { h.to_json() }) }),
  )
  if self.cost_priority is Some(p) {
    put_opt_double(obj, "costPriority", p)
  }
  if self.speed_priority is Some(p) {
    put_opt_double(obj, "speedPriority", p)
  }
  if self.intelligence_priority is Some(p) {
    put_opt_double(obj, "intelligencePriority", p)
  }
  Json(obj)
}

///|
pub impl FromJson for ModelPreferences with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ModelPreferences raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ModelPreferences")
  {
    hints: match opt_array(obj, path, "hints") {
      Some(values) => Some(values.map(value => @json.from_json(value)))
      None => None
    },
    cost_priority: opt_double(obj, path, "costPriority"),
    speed_priority: opt_double(obj, path, "speedPriority"),
    intelligence_priority: opt_double(obj, path, "intelligencePriority"),
  }
}

///|
pub impl ToJson for ModelHint with fn to_json(self : ModelHint) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "name", self.name)
  Json(obj)
}

///|
pub impl FromJson for ModelHint with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ModelHint raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ModelHint")
  { name: req_str(obj, path, "ModelHint", "name"), }
}

///|
pub extend ModelHint with @json.FromJson::{from_json}

///|
pub extend ModelHint with Debug::{to_repr}

///|
pub extend ModelHint with Eq::{not_equal, equal}

///|
pub extend ModelHint with ToJson::{to_json}

///|
pub extend ModelPreferences with @json.FromJson::{from_json}

///|
pub extend ModelPreferences with Debug::{to_repr}

///|
pub extend ModelPreferences with Eq::{not_equal, equal}

///|
pub extend ModelPreferences with ToJson::{to_json}

///|
pub extend SamplingMessage with @json.FromJson::{from_json}

///|
pub extend SamplingMessage with Debug::{to_repr}

///|
pub extend SamplingMessage with Eq::{not_equal, equal}

///|
pub extend SamplingMessage with ToJson::{to_json}
