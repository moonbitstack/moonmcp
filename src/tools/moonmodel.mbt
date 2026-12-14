///|
fn find_model(
  known : Array[@moonmodel.Model],
  name : String,
) -> @moonmodel.Model? {
  for m in known {
    if m.name == name {
      return Some(m)
    }
  }
  None
}

///|
fn json_schema_of_type(
  ty : @moonmodel.Type,
  known : Array[@moonmodel.Model],
  seen : Array[String],
) -> Json {
  let obj : Map[String, Json] = Map([])
  match ty {
    Bool => obj["type"] = Json::string("boolean")
    Int | Big => obj["type"] = Json::string("integer")
    Real => obj["type"] = Json::string("number")
    Text => obj["type"] = Json::string("string")
    Bytes => {
      obj["type"] = Json::string("string")
      obj["contentEncoding"] = Json::string("base64")
    }
    Stamp => {
      obj["type"] = Json::string("string")
      obj["format"] = Json::string("date-time")
    }
    List(inner) => {
      obj["type"] = Json::string("array")
      obj["items"] = json_schema_of_type(inner, known, seen)
    }
    Dict(inner) => {
      obj["type"] = Json::string("object")
      obj["additionalProperties"] = json_schema_of_type(inner, known, seen)
    }
    Ref(name) =>
      if !seen.contains(name) {
        if find_model(known, name) is Some(sub) {
          let next_seen = seen.copy()
          next_seen.push(name)
          return project_model_schema(sub, known, next_seen)
        }
      } else {
        obj["type"] = Json::string("object")
      }
    Nest(sub) => return project_model_schema(sub, known, seen)
    Wire(_) | Any => ()
    Raw(j) => return j
  }
  Json::object(obj)
}

///|
fn apply_check_to_schema(
  obj : Map[String, Json],
  check : @moonmodel.Check,
) -> Unit {
  if check.least is Some(v) {
    obj["minimum"] = Json::number(v)
  }
  if check.most is Some(v) {
    obj["maximum"] = Json::number(v)
  }
  if check.over is Some(v) {
    obj["exclusiveMinimum"] = Json::number(v)
  }
  if check.under is Some(v) {
    obj["exclusiveMaximum"] = Json::number(v)
  }
  if check.shortest is Some(v) {
    obj["minLength"] = Json::number(v.to_double())
  }
  if check.longest is Some(v) {
    obj["maxLength"] = Json::number(v.to_double())
  }
  if check.pattern is Some(p) {
    obj["pattern"] = Json::string(p)
  }
  if check.format is Some(fmt) {
    obj["format"] = Json::string(fmt)
  }
  if check.options.length() > 0 {
    obj["enum"] = Json::array(check.options)
  }
}

///|
fn project_model_schema(
  model : @moonmodel.Model,
  known : Array[@moonmodel.Model],
  seen : Array[String],
) -> Json {
  let props : Map[String, Json] = Map([])
  let required : Array[Json] = []
  for f in model.fields {
    let base = json_schema_of_type(f.kind, known, seen)
    let fobj : Map[String, Json] = match base {
      Object(m) => m
      _ => Map([])
    }
    if f.doc != "" {
      fobj["description"] = Json::string(f.doc)
    }
    if f.default is Some(d) {
      fobj["default"] = d
    }
    apply_check_to_schema(fobj, f.check)
    props[f.name] = Json::object(fobj)
    if f.required && !f.nullable {
      required.push(Json::string(f.name))
    }
  }
  let root : Map[String, Json] = Map([])
  root["type"] = Json::string("object")
  if model.doc != "" {
    root["description"] = Json::string(model.doc)
  }
  root["properties"] = Json::object(props)
  if required.length() > 0 {
    root["required"] = Json::array(required)
  }
  Json::object(root)
}

///|
/// Project a `@moonmodel.Model` into a JSON Schema object suitable for `Tool.input_schema`.
pub fn tool_schema_of_model(
  model : @moonmodel.Model,
  known~ : Array[@moonmodel.Model] = [],
) -> Json {
  project_model_schema(model, known, [model.name])
}
