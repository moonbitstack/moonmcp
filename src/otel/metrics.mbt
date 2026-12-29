// OpenTelemetry MCP metrics backed by `@moontel/meter`.

///|
/// Standard MCP server instruments built on a `@moontel/meter.Meter`.
pub struct McpMetrics {
  calls : @meter.Counter
  errors : @meter.Counter
  duration_ms : @meter.Histogram
}

///|
/// Create standard MCP request/error/duration instruments on `meter`.
pub fn McpMetrics::new(meter : @meter.Meter) -> McpMetrics raise @meter.Refused {
  let calls = meter.counter(
    "mcp.server.operation.calls",
    description="Number of MCP server operations handled.",
    unit="1",
  )
  let errors = meter.counter(
    "mcp.server.operation.errors",
    description="Number of MCP server operations that failed.",
    unit="1",
  )
  let duration_ms = meter.histogram(
    "mcp.server.operation.duration",
    description="Duration of MCP server operations in milliseconds.",
    unit="ms",
  )
  { calls, errors, duration_ms, }
}

///|
/// Record one completed MCP operation with its duration and error status.
pub fn McpMetrics::record(
  self : McpMetrics,
  operation~ : String,
  duration_ms~ : Double,
  failed~ : Bool,
  at? : Int64,
  context? : @trace.TraceContext,
) -> Unit {
  let attrs = @meter.Attributes::new(entries=[
    ("rpc.system", @trace.Value::Str("jsonrpc")),
    ("rpc.method", @trace.Value::Str(operation)),
  ])
  self.calls.inc(attributes=attrs, at?, context?)
  self.duration_ms.record(duration_ms, attributes=attrs, at?, context?)
  if failed {
    self.errors.inc(attributes=attrs, at?, context?)
  }
}
