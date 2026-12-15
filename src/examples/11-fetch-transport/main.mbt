///|
/// Route MCP Streamable HTTP calls through an arbitrary `@moonfetch.HttpTransport`.
///
///     moon run src/examples/11-fetch-transport --target native
async fn main {
  let mock = @moonfetch.MockTransport::new(req => {
    let mut method_name = ""
    for pair in req.headers {
      if pair.0.to_lower() == "mcp-method" {
        method_name = pair.1
      }
    }
    let body = if method_name == "tools/list" {
      "{\"jsonrpc\":\"2.0\",\"id\":1,\"result\":{\"tools\":[{\"name\":\"ping\",\"description\":\"Ping via moonfetch\",\"inputSchema\":{\"type\":\"object\"}}]}}"
    } else {
      "{\"jsonrpc\":\"2.0\",\"id\":2,\"result\":{\"content\":[{\"type\":\"text\",\"text\":\"pong\"}]}}"
    }
    {
      status: 200,
      reason: "OK",
      version: "HTTP/1.1",
      headers: [
        ("content-type", "application/json"),
        ("mcp-session-id", "sess-1"),
      ],
      url: "http://mock.local/mcp",
      body: @utf8.encode(body),
    }
  })
  let transport = @http.Http::with_transport("http://mock.local/mcp", mock)
  let client = @client.Client::connect(transport, protocol_version="2026-07-28")
  let tools = client.list_tools()
  let reply = client.call_tool("ping")
  println("tools=\{tools.length()}, reply=\{reply.to_json().stringify()}")
  client.close()
}
