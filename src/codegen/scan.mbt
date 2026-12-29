// Annotation scanning and parameter binding for `#mcp.{tool,resource,prompt}`.

///|
/// Where `attr` is written, as `file:line:column`.
pub fn at(attr : @attribute.Attribute, file : String) -> String {
  "\{file}:\{attr.loc.start.lnum}:\{attr.loc.start.column()}"
}

///|
/// The arguments each `#mcp.*` annotation accepts.
pub fn spec(name : String, kind : String) -> @attr.Spec {
  let base = @attr.Spec::new(name)
  let base = if kind == "resource" {
    base.positional("uri", Str).optional("mime_type", Str)
  } else {
    base
  }
  let base = base
    .optional("name", Str)
    .optional("title", Str)
    .optional("description", Str)
  if kind == "tool" {
    base
    .optional("read_only", Bool)
    .optional("destructive", Bool)
    .optional("idempotent", Bool)
    .optional("open_world", Bool)
    .optional("tags", Str)
    .optional("task_mode", Str)
  } else {
    base
  }
}

///|
/// Whether a parameter type injects `@context.Context` rather than reading
/// from the JSON tool arguments object.
pub fn is_context_param(ty : String) -> Bool {
  ty == "Context" || ty == "@context.Context" || ty == "@moonmcp.Context"
}

///|
pub fn quoted(text : String) -> String {
  @quote.string(text).to_string()
}

///|
/// Build call arguments, JSON Schema, and prompt arguments for `params`.
pub fn params_of(
  params : Array[@gen.Param],
  where_ : String,
  source : String,
) -> (String, String, String, Bool) raise {
  let call = []
  let schema_params = []
  let arguments = []
  let mut uses_ctx = false
  for param in params {
    guard param.name is Some(name) && param.ty is Some(ty) else {
      fail("\{where_}: every parameter needs a name and a type")
    }
    if is_context_param(ty) {
      uses_ctx = true
      match param.pass {
        Positional => call.push("ctx")
        _ => call.push("\{name}=ctx")
      }
      continue
    }
    schema_params.push(param)
    let maybe = "@moonmcp.decode_option(\{source}, \{quoted(name)})"
    let read = if @gen.is_optional(ty) {
      maybe
    } else {
      "@moonmcp.decode(\{source}, \{quoted(name)})"
    }
    match param.pass {
      Positional => call.push(read)
      Labelled => call.push("\{name}=\{read}")
      Optional | Defaulted => call.push("\{name}?=\{maybe}")
    }
    let needed = param.required()
    arguments.push(
      "{ name: \{quoted(name)}, title: None, description: None, required: Some(\{needed}) }",
    )
  }
  (
    call.join(", "),
    @gen.object_schema(schema_params, where_),
    "[\{arguments.join(", ")}]",
    uses_ctx,
  )
}
