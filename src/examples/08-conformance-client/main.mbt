// The client the official MCP conformance suite drives: one program that reads
// the scenario from the environment, does what that scenario asks a client to
// do, and exits.
//
//     MCP_CONFORMANCE_SCENARIO=auth/metadata-default \
//       moon run src/examples/08-conformance-client --target native -- http://127.0.0.1:PORT/mcp
//
// `scripts/interop/check_client_conformance.sh` starts the suite, which starts
// this program once per scenario and reads the checks it made.

///|
/// The client's own identity on the wire.
let client_name : String = "moonmcp-conformance"

///|
/// The revision the suite's servers speak. Its scenarios are the revisions up
/// to 2025-11-25, so the handshake runs.
let protocol_version : String = "2025-11-25"

///|
/// Where a browser is sent back to. Nothing listens there: the conformance
/// flow reads the code off the redirect instead of waiting for a browser.
let redirect_uri : String = "http://127.0.0.1:53682/callback"

///|
/// The fixed client metadata document the suite expects a URL client
/// identifier to name.
let metadata_url : String = "https://conformance-test.local/client-metadata.json"

///|
async fn main {
  let arguments = @env.args()
  guard arguments.length() > 1 else {
    abort("usage: 08-conformance-client <server-url>")
  }
  let url = arguments[1]
  let scenario = @env.get_env_var("MCP_CONFORMANCE_SCENARIO").unwrap_or("")
  let context = context_of(@env.get_env_var("MCP_CONFORMANCE_CONTEXT"))
  guard !scenario.is_empty() else {
    abort("MCP_CONFORMANCE_SCENARIO is not set")
  }
  run(scenario, url, context) catch {
    e => {
      println("scenario \{scenario} failed: \{e}")
      @env.exit(1)
    }
  }
}

///|
/// The scenario's own data, empty when it has none.
fn context_of(raw : String?) -> Map[String, Json] {
  guard raw is Some(raw) else { return Map([]) }
  let parsed : Json? = try @json.parse(raw) catch {
    _ => None
  } noraise {
    json => Some(json)
  }
  match parsed {
    Some(Object(fields)) => fields
    _ => Map([])
  }
}

///|
/// Do what `scenario` asks of a client.
async fn run(
  scenario : String,
  url : String,
  context : Map[String, Json],
) -> Unit {
  match scenario {
    "initialize" => plain(url, call_tool=false)
    "tools_call" => plain(url, call_tool=true)
    "elicitation-sep1034-client-defaults" => elicit(url)
    "sse-retry" => sse_retry(url)
    "auth/client-credentials-jwt" => client_credentials_jwt(url, context)
    "auth/client-credentials-basic" => client_credentials_basic(url, context)
    "auth/cross-app-access-complete-flow" => cross_app(url, context)
    _ =>
      if scenario.has_prefix("auth/") {
        // Every other authorization scenario is the same well-behaved client:
        // it connects, lists the tools and calls the one tool the suite serves.
        authorized(url, oauth_for(scenario, url, context))
      } else {
        abort("unknown scenario: \{scenario}")
      }
  }
}

///|
/// One field of a JSON body, or nothing when it is not an object or the field
/// is not a string.
fn field_of(body : Json, key : String) -> String? {
  match body {
    Object(fields) =>
      match fields.get(key) {
        Some(String(value)) => Some(value)
        _ => None
      }
    _ => None
  }
}

///|
/// The handlers a conformance client offers: it accepts every elicitation with
/// an empty form, which the library fills from the schema's defaults.
fn handlers() -> @client.Handlers {
  @client.Handlers::new(
    elicitation=_request => @types.ElicitResult::accept(Map([])),
    roots=() => ({ roots: [], meta: None, } : @types.ListRootsResult),
    sampling=_request => {
      (
        {
          model: "conformance",
          stop_reason: Some("endTurn"),
          role: Assistant,
          content: @types.text_block("conformance"),
          meta: None,
        } : @types.CreateMessageResult)
    },
  )
}

///|
/// Connect, list the tools, and call one when the scenario expects it.
async fn plain(url : String, call_tool~ : Bool) -> Unit {
  let client = @client.Client::connect(
    @http.Http::new(url, version=protocol_version),
    name=client_name,
    version="1.0.0",
    protocol_version~,
    handlers=handlers(),
  )
  ignore(client.list_tools())
  if call_tool {
    ignore(
      client.call_tool("add_numbers", arguments={
        "a": Json::number(2.0),
        "b": Json::number(3.0),
      }),
    )
  }
  client.close()
}

///|
/// The elicitation scenario: the one tool asks a question, and the answer the
/// client sends back carries every default the schema named.
async fn elicit(url : String) -> Unit {
  let client = @client.Client::connect(
    @http.Http::new(url, version=protocol_version),
    name=client_name,
    version="1.0.0",
    protocol_version~,
    handlers=handlers(),
  )
  let tools = client.list_tools()
  let mut found = false
  for tool in tools {
    if tool.name == "test_client_elicitation_defaults" {
      found = true
    }
  }
  if found {
    ignore(
      client.call_tool("test_client_elicitation_defaults", arguments=Map([])),
    )
  }
  client.close()
}

///|
/// The streamable-HTTP scenario: a tool whose answer arrives after the first
/// stream closes, on the reopened one.
async fn sse_retry(url : String) -> Unit {
  let client = @client.Client::connect(
    @http.Http::new(url, version=protocol_version),
    name=client_name,
    version="1.0.0",
    protocol_version~,
    handlers=handlers(),
  )
  ignore(client.list_tools())
  ignore(client.call_tool("test_reconnection", arguments=Map([])))
  client.close()
}

///|
/// The OAuth client every authorization scenario drives, configured for that
/// scenario.
fn oauth_for(
  scenario : String,
  url : String,
  context : Map[String, Json],
) -> @oauth.Oauth {
  let pre_registered = match scenario {
    "auth/pre-registration" => Some(registration_of(context))
    _ => None
  }
  @oauth.Oauth::new(
    resource_url=url,
    client_name~,
    redirect_uri~,
    metadata_url~,
    pre_registered?,
    present=authorize_and_take_code,
  )
}
