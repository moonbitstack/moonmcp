///|
fn main {
  let args_model = @moonmodel.Model::new(
    "EchoArgs",
    [
      @moonmodel.Field::new(
        "text",
        @moonmodel.Type::Text,
        doc="Message to echo",
        check=@moonmodel.Check::new(shortest=1),
      ),
    ],
    doc="Arguments for echo tool",
  )
  let schema = @moonmcp.tool_schema_of_model(args_model)
  let server = @moonmcp.Server::new("model-otel-demo", version="0.2.8")
  server.tool("echo", description="Echo input text", input_schema=schema, args => {
    Json::object(args)
  })
  let tracer = @trace.Tracer::new(
    rand=width => Bytes::make(width, b'\x01'),
    sink=@trace.discard,
    sampler=@trace.always,
  )
  let tracing = @otel.Tracing::new(tracer~, now=() => 1_700_000_000_000_000_000L)
  server.use_layer(tracing.layer())
  println("moonmcp 10-model-and-otel: tools=\{server.offered_tools().length()}")
}
