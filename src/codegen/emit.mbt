// Code emission for `#mcp.{tool,resource,prompt}` registrations.

///|
/// Generator turning annotated free functions into `pub fn register(mcp)`.
pub struct Mcp {
  _unit : Unit
}

///|
/// Construct the `moonmcp` generator.
pub fn generator() -> Mcp {
  { _unit: (), }
}

///|
fn labelled(args : @attr.Args, keys : Array[String]) -> Array[String] {
  let out = []
  for key in keys {
    if args.str(key) is Some(v) {
      out.push("\{key}=\{quoted(v)}")
    }
  }
  out
}

///|
fn annotations_expr(args : @attr.Args) -> String? {
  let fields = []
  if args.bool("read_only") is Some(v) {
    fields.push("read_only_hint: Some(\{v})")
  }
  if args.bool("destructive") is Some(v) {
    fields.push("destructive_hint: Some(\{v})")
  }
  if args.bool("idempotent") is Some(v) {
    fields.push("idempotent_hint: Some(\{v})")
  }
  if args.bool("open_world") is Some(v) {
    fields.push("open_world_hint: Some(\{v})")
  }
  if fields.is_empty() {
    None
  } else {
    Some("{ title: None, \{fields.join(", ")} }")
  }
}

///|
/// Emit the `mcp.tool(...)` / `mcp.resource(...)` / `mcp.prompt(...)` statement.
pub fn statement(
  attr : @attribute.Attribute,
  handler : String,
  params : Array[@gen.Param],
  returns : String?,
  file : String,
) -> String raise {
  let where_ = at(attr, file)
  guard @attr.name_of(attr) is Some(full) else { fail("\{where_}: unnamed") }
  let kind = full["mcp.".length():].to_owned()
  guard kind is ("tool" | "resource" | "prompt") else {
    fail("\{where_}: `#\{full}` is not a moonmcp annotation")
  }
  let args = spec(full, kind).bind(attr)
  let text = returns is Some("String")
  match kind {
    "tool" => {
      let (call, schema, _, uses_ctx) = params_of(params, where_, "args")
      let name = args.str("name").unwrap_or(handler)
      let fn_expr = if uses_ctx {
        "(args, ctx) => ToJson::to_json(\{handler}(\{call}))"
      } else {
        "args => ToJson::to_json(\{handler}(\{call}))"
      }
      let parts = [
        quoted(name),
        fn_expr,
        "input_schema=\{schema}",
        ..labelled(args, ["title", "description"]),
      ]
      if annotations_expr(args) is Some(ann) {
        ignore(ann)
      }
      "mcp.tool(\{parts.join(", ")})"
    }
    "resource" => {
      guard args.str("uri") is Some(uri) else {
        fail("\{where_}: `#mcp.resource` needs a URI")
      }
      let templated = uri.contains("{")
      let (call, _, _, _) = params_of(params, where_, "params")
      if !templated && !params.is_empty() {
        fail(
          "\{where_}: a resource without a template takes no parameters; put them in the URI as `{name}`",
        )
      }
      let body = if text {
        "\{handler}(\{call})"
      } else {
        "@moonmcp.encode_json(ToJson::to_json(\{handler}(\{call})))"
      }
      let mime = match args.str("mime_type") {
        Some(m) => ["mime_type=\{quoted(m)}"]
        None => if text { [] } else { ["mime_type=\"application/json\""] }
      }
      let parts = [
        quoted(uri),
        if templated {
          "params => \{body}"
        } else {
          "() => \{body}"
        },
        ..labelled(args, ["name", "title", "description"]),
        ..mime,
      ]
      let call_name = if templated { "template" } else { "resource" }
      "mcp.\{call_name}(\{parts.join(", ")})"
    }
    _ => {
      let (call, _, arguments, _) = params_of(params, where_, "args")
      if !text {
        fail("\{where_}: a prompt returns the text it renders, a `String`")
      }
      let name = args.str("name").unwrap_or(handler)
      let parts = [
        quoted(name),
        "args => \{handler}(\{call})",
        ..labelled(args, ["title", "description"]),
        "arguments=\{arguments}",
      ]
      "mcp.prompt(\{parts.join(", ")})"
    }
  }
}

///|
pub impl @gen.Generator for Mcp with fn name(_) {
  "moonmcp"
}

///|
pub impl @gen.Generator for Mcp with fn generate(_, decls) {
  let lines = []
  for decl in decls {
    let found = @attr.under(decl.attrs(), "mcp")
    guard found is [first, ..] else { continue }
    guard decl is Func(owner=None, name~, params~, returns~, file~, ..) else {
      let file = match decl {
        Struct(file~, ..)
        | Enum(file~, ..)
        | Func(file~, ..)
        | Other(file~, ..) => file
      }
      fail("\{at(first, file)}: `#mcp.*` goes on a free function")
    }
    for attr in found {
      lines.push(statement(attr, name, params, returns, file))
    }
  }
  let source =
    #|pub fn register(mcp : @moonmcp.Server) -> Unit {
    #|  $lines*
    #|}
  @quote.items(source)
  .splice("lines", lines.map(l => @quote.expr(l).render()))
  .render()
}
