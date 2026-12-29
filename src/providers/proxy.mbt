// Federated proxy provider bridging remote MCP endpoints as a local `Provider`.

///|
/// Snapshot of a remote MCP server's advertised tools, resources, templates,
/// and prompts, plus an optional async invoker for forwarding calls.
pub struct ProxyProvider {
  tools_list : Array[@tools.Tool]
  resources_list : Array[@resources.Resource]
  templates_list : Array[@resources.ResourceTemplate]
  prompts_list : Array[@prompts.Prompt]
}

///|
/// Construct a `ProxyProvider` from pre-fetched remote descriptors.
pub fn ProxyProvider::new(
  tools~ : Array[@tools.Tool] = [],
  resources~ : Array[@resources.Resource] = [],
  templates~ : Array[@resources.ResourceTemplate] = [],
  prompts~ : Array[@prompts.Prompt] = [],
) -> ProxyProvider {
  {
    tools_list: tools,
    resources_list: resources,
    templates_list: templates,
    prompts_list: prompts,
  }
}

///|
/// Build a proxy `Tool` that forwards invocations to `invoke`.
pub fn proxy_tool(
  descriptor : @types.Tool,
  invoke : async (String, Map[String, Json]) -> @types.CallToolResult raise @exceptions.McpError,
) -> @tools.Tool raise @exceptions.McpError {
  let name = descriptor.name
  let run_fn = async fn(
    args : Map[String, Json],
  ) -> @tools.ToolResult raise @exceptions.McpError {
    let result = invoke(name, args)
    @tools.ToolResult::from_mcp_result(result)
  }
  @tools.Tool::new(
    name,
    parameters=descriptor.input_schema,
    run_fn~,
    title?=descriptor.title,
    description?=descriptor.description,
    output_schema?=descriptor.output_schema,
    annotations?=descriptor.annotations,
  )
}

///|
pub impl Provider for ProxyProvider with fn tools(self) {
  self.tools_list
}

///|
pub impl Provider for ProxyProvider with fn resources(self) {
  self.resources_list
}

///|
pub impl Provider for ProxyProvider with fn templates(self) {
  self.templates_list
}

///|
pub impl Provider for ProxyProvider with fn prompts(self) {
  self.prompts_list
}

///|
pub extend ProxyProvider with Provider::{tools, resources, templates, prompts}
