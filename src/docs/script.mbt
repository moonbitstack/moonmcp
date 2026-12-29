///|
let script_head : String =
  #|}</script>
  #|<script>
  #|const CFG = JSON.parse(document.getElementById("mcp-docs").textContent);
  #|const NAMED = { "tools/call": "name", "prompts/get": "name", "resources/read": "uri" };
  #|const LISTS = [
  #|  ["tools/list", "tools", "tools"],
  #|  ["resources/list", "resources", "resources"],
  #|  ["resources/templates/list", "templates", "resourceTemplates"],
  #|  ["prompts/list", "prompts", "prompts"]
  #|];
  #|const S = { era: "2026-07-28", seq: 1, items: { tools: [], resources: [], templates: [], prompts: [] },
  #|  kind: "server", index: 0, server: null, log: [] };
  #|
  #|const el = id => document.getElementById(id);
  #|function h(tag, cls, text) {
  #|  const n = document.createElement(tag);
  #|  if (cls) n.className = cls;
  #|  if (text !== undefined && text !== null) n.textContent = String(text);
  #|  return n;
  #|}
  #|function pre(text) { return h("pre", "code", text); }
  #|function pretty(v) {
  #|  try { return JSON.stringify(v, null, 2); } catch (e) { return String(v); }
  #|}
  #|function status(text, bad) {
  #|  const s = el("status");
  #|  s.textContent = text;
  #|  s.className = bad ? "status bad" : "status";
  #|}
  #|
  #|function mirror(schema, args) {
  #|  const out = {};
  #|  const props = (schema && schema.properties) || {};
  #|  for (const key of Object.keys(props)) {
  #|    const label = props[key] && props[key]["x-mcp-header"];
  #|    if (typeof label !== "string") continue;
  #|    const v = args ? args[key] : undefined;
  #|    if (v === undefined || v === null) continue;
  #|    out["mcp-param-" + label.toLowerCase()] = typeof v === "object" ? JSON.stringify(v) : String(v);
  #|  }
  #|  return out;
  #|}
  #|
  #|async function send(op, params, extra) {
  #|  const id = S.seq++;
  #|  const p = Object.assign({}, params || {});
  #|  const headers = { "content-type": "application/json" };
  #|  if (S.era === "2026-07-28") {
  #|    p._meta = { "io.modelcontextprotocol/protocolVersion": S.era,
  #|      "io.modelcontextprotocol/clientCapabilities": {} };
  #|    headers["mcp-protocol-version"] = S.era;
  #|    headers["mcp-method"] = op;
  #|    const field = NAMED[op];
  #|    if (field && typeof p[field] === "string") headers["mcp-name"] = p[field];
  #|  } else {
  #|    headers["mcp-protocol-version"] = S.era;
  #|  }
  #|  Object.assign(headers, extra || {});
  #|  const body = { jsonrpc: "2.0", id: id, method: op, params: p };
  #|  const started = Date.now();
  #|  let statusCode = 0;
  #|  let text = "";
  #|  try {
  #|    const res = await fetch(CFG.endpoint, { method: "POST", headers: headers, body: JSON.stringify(body) });
  #|    statusCode = res.status;
  #|    text = await res.text();
  #|  } catch (e) {
  #|    text = String(e);
  #|  }
  #|  let reply = null;
  #|  try { reply = JSON.parse(text); } catch (e) { reply = null; }
  #|  pushLog(op, headers, body, statusCode, text, Date.now() - started);
  #|  noteServer(reply);
  #|  return reply;
  #|}
  #|
  #|function pushLog(op, headers, body, statusCode, text, ms) {
  #|  const shown = {};
  #|  for (const key of Object.keys(headers)) {
  #|    if (key.indexOf("mcp-") === 0) shown[key] = headers[key];
  #|  }
  #|  const head = { method: "POST", url: CFG.endpoint, headers: shown, body: body };
  #|  S.log.unshift({ op: op, status: statusCode, ms: ms, request: pretty(head), response: text });
  #|  if (S.log.length > 6) S.log.pop();
  #|  renderLog();
  #|}
  #|
  #|function noteServer(reply) {
  #|  const info = reply && reply.result && reply.result._meta
  #|    ? reply.result._meta["io.modelcontextprotocol/serverInfo"]
  #|    : (reply && reply.result ? reply.result.serverInfo : null);
  #|  if (info && info.name) {
  #|    S.server = info;
  #|    el("ep").textContent = info.name + (info.version ? " " + info.version : "");
  #|  }
  #|}
  #|
  #|function renderLog() {
  #|  const box = el("log");
  #|  box.textContent = "";
  #|  if (!S.log.length) {
  #|    box.appendChild(h("p", "hint", "Nothing sent yet."));
  #|    return;
  #|  }
  #|  for (const item of S.log) {
  #|    const entry = h("div", "entry");
  #|    const head = h("div", "head");
  #|    head.appendChild(h("span", "op", item.op));
  #|    const st = h("span", "st " + (item.status === 200 ? "ok" : "bad"), "HTTP " + item.status);
  #|    head.appendChild(st);
  #|    head.appendChild(h("span", "tag", item.ms + " ms"));
  #|    entry.appendChild(head);
  #|    const cols = h("div", "cols");
  #|    const left = h("div");
  #|    left.appendChild(h("div", "tag", "request"));
  #|    left.appendChild(pre(item.request));
  #|    const right = h("div");
  #|    right.appendChild(h("div", "tag", "response"));
  #|    let shown = item.response;
  #|    try { shown = pretty(JSON.parse(item.response)); } catch (e) { shown = item.response; }
  #|    right.appendChild(pre(shown));
  #|    cols.appendChild(left);
  #|    cols.appendChild(right);
  #|    entry.appendChild(cols);
  #|    box.appendChild(entry);
  #|  }
  #|}
  #|
  #|function listOf(kind) { return S.items[kind] || []; }
  #|
  #|function renderSide() {
  #|  const side = el("side");
  #|  side.textContent = "";
  #|  const groups = [["server", "Server", ["server"]], ["tools", "Tools", listOf("tools").map(t => t.name)],
  #|    ["resources", "Resources", listOf("resources").map(r => r.uri)],
  #|    ["templates", "Templates", listOf("templates").map(t => t.uriTemplate)],
  #|    ["prompts", "Prompts", listOf("prompts").map(p => p.name)]];
  #|  for (const [kind, label, names] of groups) {
  #|    const group = h("div", "group");
  #|    const head = h("h3", null, label);
  #|    if (kind !== "server") {
  #|      const count = h("span", "count", String(names.length));
  #|      head.appendChild(count);
  #|    }
  #|    group.appendChild(head);
  #|    const rows = kind === "server" ? ["server"] : names;
  #|    rows.forEach((name, i) => {
  #|      const b = h("button", "nav-item" + (S.kind === kind && S.index === i ? " on" : ""), name);
  #|      b.type = "button";
  #|      b.addEventListener("click", () => { S.kind = kind; S.index = i; render(); });
  #|      group.appendChild(b);
  #|    });
  #|    if (kind !== "server" && !rows.length) group.appendChild(h("div", "nav-item hint", "none"));
  #|    side.appendChild(group);
  #|  }
  #|}
  #|
  #|function meta(pairs) {
  #|  const dl = h("dl", "fields");
  #|  for (const [key, value] of pairs) {
  #|    if (value === undefined || value === null || value === "") continue;
  #|    dl.appendChild(h("dt", null, key));
  #|    dl.appendChild(h("dd", null, value));
  #|  }
  #|  return dl;
  #|}
  #|
  #|function schemaFields(schema) {
  #|  const props = (schema && schema.properties) || {};
  #|  const required = Array.isArray(schema && schema.required) ? schema.required : Object.keys(props);
  #|  return { props: props, required: required };
  #|}
  #|
  #|function sampleValue(spec) {
  #|  if (Array.isArray(spec.enum) && spec.enum.length) return spec.enum[0];
  #|  if (spec.default !== undefined) return spec.default;
  #|  switch (spec.type) {
  #|    case "number": case "integer": return 0;
  #|    case "boolean": return false;
  #|    case "array": return [];
  #|    case "object": return {};
  #|    default: return "";
  #|  }
  #|}
  #|
  #|function renderPanel() {
  #|  const panel = el("panel");
  #|  panel.textContent = "";
  #|  if (S.kind === "server") return renderServer(panel);
  #|  const item = listOf(S.kind)[S.index];
  #|  if (!item) {
  #|    panel.appendChild(h("h2", null, "Nothing selected"));
  #|    panel.appendChild(h("p", "desc", "Pick one of the components on the left."));
  #|    return;
  #|  }
  #|  if (S.kind === "tools") return renderTool(panel, item);
  #|  if (S.kind === "resources") return renderResource(panel, item);
  #|  if (S.kind === "templates") return renderTemplate(panel, item);
  #|  return renderPrompt(panel, item);
  #|}
  #|
  #|function titled(panel, name, kind, description) {
  #|  const h2 = h("h2", null, name);
  #|  h2.appendChild(h("span", "kind", kind));
  #|  panel.appendChild(h2);
  #|  if (description) panel.appendChild(h("p", "desc", description));
  #|}
  #|
  #|function renderServer(panel) {
  #|  titled(panel, "server", "server", null);
  #|  const info = S.server;
  #|  panel.appendChild(meta([
  #|    ["name", info && info.name], ["version", info && info.version], ["title", info && info.title],
  #|    ["era", S.era], ["endpoint", CFG.endpoint]
  #|  ]));
  #|  if (S.discover) {
  #|    panel.appendChild(h("span", "lab", "server/discover"));
  #|    panel.appendChild(pre(pretty(S.discover)));
  #|  }
  #|  const row = h("div", "row");
  #|  const discover = h("button", "btn primary", "discover");
  #|  discover.type = "button";
  #|  discover.addEventListener("click", async () => {
  #|    const reply = await send("server/discover", {});
  #|    S.discover = reply && reply.result ? reply.result : reply;
  #|    renderServer(panel);
  #|  });
  #|  const init = h("button", "btn", "initialize");
  #|  init.type = "button";
  #|  init.addEventListener("click", async () => {
  #|    const reply = await send("initialize", {
  #|      protocolVersion: S.era === "2026-07-28" ? "2025-11-25" : S.era,
  #|      capabilities: {}, clientInfo: { name: "moonmcp docs", version: "1" }
  #|    });
  #|    S.discover = reply && reply.result ? reply.result : reply;
