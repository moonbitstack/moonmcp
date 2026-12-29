///|
/// Mode of an `elicitation/create` request: an in-band structured form or an
/// out-of-band URL flow for sensitive credentials or third-party auth.
#derive(Debug, Eq)
pub(all) enum ElicitMode {
  Form
  Url
}

///|
/// Wire string for an elicitation mode.
pub fn ElicitMode::to_wire(self : ElicitMode) -> String {
  match self {
    Form => "form"
    Url => "url"
  }
}

///|
/// Parse an elicitation mode from its wire string.
pub fn elicit_mode_from_wire(value : String) -> ElicitMode? {
  match value {
    "form" => Some(Form)
    "url" => Some(Url)
    _ => None
  }
}

///|
/// Typed outcome of a form elicitation request.
#derive(Debug, Eq)
pub(all) enum ElicitOutcome[T] {
  Accepted(T)
  Declined
  Cancelled
}

///|
/// Parameters for an out-of-band URL elicitation (`mode: "url"`).
#derive(Debug, Eq)
pub(all) struct ElicitUrlParams {
  message : String
  url : String
  elicitation_id : String
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ElicitUrlParams with fn to_json(self : ElicitUrlParams) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "mode", "url")
  put_str(obj, "message", self.message)
  put_str(obj, "url", self.url)
  put_str(obj, "elicitationId", self.elicitation_id)
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ElicitUrlParams with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ElicitUrlParams raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ElicitUrlParams")
  {
    message: req_str(obj, path, "ElicitUrlParams", "message"),
    url: req_str(obj, path, "ElicitUrlParams", "url"),
    elicitation_id: req_str(obj, path, "ElicitUrlParams", "elicitationId"),
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// Build `ElicitRequestParams` for a form-mode elicitation using the given
/// flat JSON Schema object.
pub fn elicit_form_params(
  message : String,
  requested_schema : Map[String, Json],
  meta? : Map[String, Json],
) -> ElicitRequestParams {
  let params_meta : Map[String, Json] = match meta {
    Some(existing) => existing
    None => Map([])
  }
  if !params_meta.contains("mode") {
    params_meta["mode"] = Json::string("form")
  }
  {
    message,
    requested_schema: Some(requested_schema),
    url: None,
    meta: Some(params_meta),
  }
}

///|
/// Build `ElicitRequestParams` for a URL-mode out-of-band elicitation.
pub fn elicit_url_params(
  message : String,
  url : String,
  elicitation_id : String,
) -> ElicitRequestParams {
  let meta : Map[String, Json] = Map([
    ("mode", Json::string("url")),
    ("elicitationId", Json::string(elicitation_id)),
  ])
  { message, requested_schema: None, url: Some(url), meta: Some(meta), }
}

///|
/// Map a wire `ElicitResult` into a typed `ElicitOutcome[T]`, returning
/// `Declined` or `Cancelled` directly and decoding `content` when accepted.
pub fn[T] decode_elicit_outcome(
  result : ElicitResult,
  decode : (Map[String, Json]) -> T raise @json.JsonDecodeError,
) -> ElicitOutcome[T] raise @json.JsonDecodeError {
  match result.action {
    "accept" => Accepted(decode(result.content.unwrap_or(Map([]))))
    "decline" => Declined
    _ => Cancelled
  }
}

///|
pub extend ElicitMode with Debug::{to_repr}

///|
pub extend ElicitMode with Eq::{not_equal, equal}

///|
pub extend ElicitUrlParams with @json.FromJson::{from_json}

///|
pub extend ElicitUrlParams with Debug::{to_repr}

///|
pub extend ElicitUrlParams with Eq::{not_equal, equal}

///|
pub extend ElicitUrlParams with ToJson::{to_json}
