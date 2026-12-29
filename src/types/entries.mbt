///|
/// A resource exposed for reading.
#derive(Debug, Eq)
pub(all) struct Resource {
  uri : String
  name : String
  title : String?
  description : String?
  mime_type : String?
  size : Int32?
  annotations : Annotations?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for Resource with fn to_json(self : Resource) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "uri", self.uri)
  put_str(obj, "name", self.name)
  put_opt_str(obj, "title", self.title)
  put_opt_str(obj, "description", self.description)
  put_opt_str(obj, "mimeType", self.mime_type)
  put_opt_int(obj, "size", self.size)
  put_opt_json(obj, "annotations", self.annotations.map(Annotations::to_json))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for Resource with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> Resource raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "Resource")
  {
    uri: req_str(obj, path, "Resource", "uri"),
    name: req_str(obj, path, "Resource", "name"),
    title: opt_str(obj, path, "title"),
    description: opt_str(obj, path, "description"),
    mime_type: opt_str(obj, path, "mimeType"),
    size: opt_int(obj, path, "size"),
    annotations: match obj.get("annotations") {
      Some(value) => Some(@json.from_json(value))
      None => None
    },
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// A parameterised resource address pattern.
#derive(Debug, Eq)
pub(all) struct ResourceTemplate {
  uri_template : String
  name : String
  title : String?
  description : String?
  mime_type : String?
  annotations : Annotations?
  meta : Map[String, Json]?
}

///|
pub impl ToJson for ResourceTemplate with fn to_json(self : ResourceTemplate) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "uriTemplate", self.uri_template)
  put_str(obj, "name", self.name)
  put_opt_str(obj, "title", self.title)
  put_opt_str(obj, "description", self.description)
  put_opt_str(obj, "mimeType", self.mime_type)
  put_opt_json(obj, "annotations", self.annotations.map(Annotations::to_json))
  put_opt_map(obj, "_meta", self.meta)
  Json(obj)
}

///|
pub impl FromJson for ResourceTemplate with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> ResourceTemplate raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "ResourceTemplate")
  {
    uri_template: req_str(obj, path, "ResourceTemplate", "uriTemplate"),
    name: req_str(obj, path, "ResourceTemplate", "name"),
    title: opt_str(obj, path, "title"),
    description: opt_str(obj, path, "description"),
    mime_type: opt_str(obj, path, "mimeType"),
    annotations: match obj.get("annotations") {
      Some(value) => Some(@json.from_json(value))
      None => None
    },
    meta: opt_obj(obj, path, "_meta"),
  }
}

///|
/// A filesystem root the client exposes to the server.
#derive(Debug, Eq)
pub(all) struct Root {
  uri : String
  name : String?
}

///|
pub impl ToJson for Root with fn to_json(self : Root) -> Json {
  let obj : Map[String, Json] = Map([])
  put_str(obj, "uri", self.uri)
  put_opt_str(obj, "name", self.name)
  Json(obj)
}

///|
pub impl FromJson for Root with fn from_json(json : Json, path : @json.JsonPath) -> Root raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "Root")
  { uri: req_str(obj, path, "Root", "uri"), name: opt_str(obj, path, "name"), }
}

///|
pub extend Resource with @json.FromJson::{from_json}

///|
pub extend Resource with Debug::{to_repr}

///|
pub extend Resource with Eq::{not_equal, equal}

///|
pub extend Resource with ToJson::{to_json}

///|
pub extend ResourceTemplate with @json.FromJson::{from_json}

///|
pub extend ResourceTemplate with Debug::{to_repr}

///|
pub extend ResourceTemplate with Eq::{not_equal, equal}

///|
pub extend ResourceTemplate with ToJson::{to_json}

///|
pub extend Root with @json.FromJson::{from_json}

///|
pub extend Root with Debug::{to_repr}

///|
pub extend Root with Eq::{not_equal, equal}

///|
pub extend Root with ToJson::{to_json}
