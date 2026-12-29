///|
let script_tail : String =
  #|    renderServer(panel);
  #|  });
  #|  row.appendChild(discover);
  #|  row.appendChild(init);
  #|  row.appendChild(h("span", "hint", "discover lists every revision; initialize is the handshake of the revisions before 2026-07-28."));
  #|  panel.appendChild(row);
  #|}
  #|
  #|function renderTool(panel, tool) {
  #|  titled(panel, tool.name, "tool", tool.description);
  #|  panel.appendChild(meta([["title", tool.title], ["output schema", tool.outputSchema ? "declared" : null]]));
  #|  const schema = tool.inputSchema || {};
  #|  const fields = schemaFields(schema);
  #|  panel.appendChild(h("span", "lab", "input schema"));
  #|  panel.appendChild(pre(pretty(schema)));
  #|  panel.appendChild(h("span", "lab", "arguments"));
  #|  const box = h("textarea");
  #|  box.rows = Math.min(12, 2 + Object.keys(fields.props).length);
  #|  box.spellcheck = false;
  #|  const sample = {};
  #|  for (const key of fields.required) {
  #|    if (fields.props[key]) sample[key] = sampleValue(fields.props[key]);
  #|  }
  #|  box.value = pretty(sample);
  #|  panel.appendChild(box);
  #|  const out = h("div", "out");
  #|  const row = h("div", "row");
  #|  const run = h("button", "btn primary", "call");
  #|  run.type = "button";
  #|  run.addEventListener("click", async () => {
  #|    let args = {};
  #|    try { args = JSON.parse(box.value || "{}"); } catch (e) {
  #|      out.textContent = "";
  #|      out.appendChild(h("div", "note bad", "arguments are not JSON: " + e));
  #|      return;
  #|    }
  #|    const reply = await send("tools/call", { name: tool.name, arguments: args },
  #|      S.era === "2026-07-28" ? mirror(schema, args) : {});
  #|    showCall(out, reply);
  #|  });
  #|  row.appendChild(run);
  #|  row.appendChild(h("span", "hint", "arguments are checked against the input schema before the tool runs"));
  #|  panel.appendChild(row);
  #|  panel.appendChild(out);
  #|}
  #|
  #|function showCall(out, reply) {
  #|  out.textContent = "";
  #|  if (!reply) return out.appendChild(h("div", "note bad", "no JSON reply"));
  #|  if (reply.error) {
  #|    const note = h("div", "note bad", reply.error.message);
  #|    note.appendChild(h("span", "h", "error " + reply.error.code));
  #|    out.appendChild(note);
  #|    if (reply.error.data) out.appendChild(pre(pretty(reply.error.data)));
  #|    return;
  #|  }
  #|  const result = reply.result || {};
  #|  if (result.isError) {
  #|    const note = h("div", "note bad", "the tool reported an error");
  #|    out.appendChild(note);
  #|  }
  #|  for (const block of result.content || []) {
  #|    if (block.type === "text") out.appendChild(pre(block.text));
  #|    else out.appendChild(pre(pretty(block)));
  #|  }
  #|  if (result.structuredContent) {
  #|    out.appendChild(h("span", "lab", "structured content"));
  #|    out.appendChild(pre(pretty(result.structuredContent)));
  #|  }
  #|  if (!out.children.length) out.appendChild(pre(pretty(result)));
  #|}
  #|
  #|function showRead(out, reply) {
  #|  out.textContent = "";
  #|  if (!reply) return out.appendChild(h("div", "note bad", "no JSON reply"));
  #|  if (reply.error) {
  #|    const note = h("div", "note bad", reply.error.message);
  #|    note.appendChild(h("span", "h", "error " + reply.error.code));
  #|    out.appendChild(note);
  #|    return;
  #|  }
  #|  const contents = (reply.result && reply.result.contents) || [];
  #|  for (const item of contents) {
  #|    const note = h("div", "note ok", item.mimeType || item.uri || "content");
  #|    out.appendChild(note);
  #|    out.appendChild(pre(item.text !== undefined ? item.text : pretty(item)));
  #|  }
  #|  if (!contents.length) out.appendChild(pre(pretty(reply.result)));
  #|}
  #|
  #|function showPrompt(out, reply) {
  #|  out.textContent = "";
  #|  if (!reply) return out.appendChild(h("div", "note bad", "no JSON reply"));
  #|  if (reply.error) {
  #|    const note = h("div", "note bad", reply.error.message);
  #|    note.appendChild(h("span", "h", "error " + reply.error.code));
  #|    out.appendChild(note);
  #|    return;
  #|  }
  #|  const messages = (reply.result && reply.result.messages) || [];
  #|  for (const m of messages) {
  #|    const text = m.content && m.content.text !== undefined ? m.content.text : pretty(m.content);
  #|    out.appendChild(h("span", "lab", m.role || "message"));
  #|    out.appendChild(pre(text));
  #|  }
  #|  if (!messages.length) out.appendChild(pre(pretty(reply.result)));
  #|}
  #|
  #|function renderResource(panel, resource) {
  #|  titled(panel, resource.uri, "resource", resource.description);
  #|  panel.appendChild(meta([["name", resource.name], ["mime type", resource.mimeType]]));
  #|  const out = h("div", "out");
  #|  const row = h("div", "row");
  #|  const run = h("button", "btn primary", "read");
  #|  run.type = "button";
  #|  run.addEventListener("click", async () => {
  #|    showRead(out, await send("resources/read", { uri: resource.uri }));
  #|  });
  #|  row.appendChild(run);
  #|  panel.appendChild(row);
  #|  panel.appendChild(out);
  #|}
  #|
  #|function renderTemplate(panel, template) {
  #|  titled(panel, template.uriTemplate, "template", template.description);
  #|  panel.appendChild(meta([["name", template.name], ["mime type", template.mimeType]]));
  #|  const pattern = template.uriTemplate || "";
  #|  const names = (pattern.match(/\{[^}]+\}/g) || []).map(s => s.slice(1, -1));
  #|  const inputs = {};
  #|  for (const name of names) {
  #|    panel.appendChild(h("span", "lab", name));
  #|    const input = h("input");
  #|    input.type = "text";
  #|    input.value = "";
  #|    panel.appendChild(input);
  #|    inputs[name] = input;
  #|  }
  #|  const out = h("div", "out");
  #|  const row = h("div", "row");
  #|  const run = h("button", "btn primary", "read");
  #|  run.type = "button";
  #|  run.addEventListener("click", async () => {
  #|    let uri = pattern;
  #|    for (const name of names) uri = uri.split("{" + name + "}").join(inputs[name].value);
  #|    out.textContent = "";
  #|    out.appendChild(h("div", "tag", uri));
  #|    showRead(out, await send("resources/read", { uri: uri }));
  #|  });
  #|  row.appendChild(run);
  #|  if (!names.length) row.appendChild(h("span", "hint", "no variables in this template"));
  #|  panel.appendChild(row);
  #|  panel.appendChild(out);
  #|}
  #|
  #|function renderPrompt(panel, prompt) {
  #|  titled(panel, prompt.name, "prompt", prompt.description);
  #|  panel.appendChild(meta([["title", prompt.title]]));
  #|  const args = prompt.arguments || [];
  #|  const inputs = {};
  #|  for (const arg of args) {
  #|    panel.appendChild(h("span", "lab", arg.name + (arg.required ? " (required)" : " (optional)")));
  #|    const input = h("input");
  #|    input.type = "text";
  #|    input.value = "";
  #|    panel.appendChild(input);
  #|    inputs[arg.name] = input;
  #|    if (arg.description) panel.appendChild(h("div", "tag", arg.description));
  #|  }
  #|  const out = h("div", "out");
  #|  const row = h("div", "row");
  #|  const run = h("button", "btn primary", "get");
  #|  run.type = "button";
  #|  run.addEventListener("click", async () => {
  #|    const given = {};
  #|    for (const arg of args) {
  #|      const value = inputs[arg.name].value;
  #|      if (value !== "" || arg.required) given[arg.name] = value;
  #|    }
  #|    showPrompt(out, await send("prompts/get", { name: prompt.name, arguments: given }));
  #|  });
  #|  row.appendChild(run);
  #|  if (!args.length) row.appendChild(h("span", "hint", "this prompt takes no arguments"));
  #|  panel.appendChild(row);
  #|  panel.appendChild(out);
  #|}
  #|
  #|function render() {
  #|  renderSide();
  #|  renderPanel();
  #|}
  #|
  #|async function reload() {
  #|  status("loading " + S.era + " ...");
  #|  renderSide();
  #|  for (const [op, kind, field] of LISTS) {
  #|    const reply = await send(op, {});
  #|    const result = reply && reply.result ? reply.result : {};
  #|    S.items[kind] = result[field] || [];
  #|  }
  #|  if (S.kind !== "server" && S.index >= listOf(S.kind).length) { S.kind = "server"; S.index = 0; }
  #|  const counts = LISTS.map(([op, kind]) => {
  #|    const n = listOf(kind).length;
  #|    return n + " " + (n === 1 ? kind.slice(0, -1) : kind);
  #|  }).join(", ");
  #|  const failed = S.log.length && S.log[0].status !== 200;
  #|  status(counts + " over " + S.era + (failed ? " (last reply was not 200)" : ""), failed);
  #|  render();
  #|}
  #|
  #|function initTheme() {
  #|  const dark = window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches;
  #|  document.documentElement.setAttribute("data-theme", dark ? "dark" : "light");
  #|  const button = el("theme");
  #|  const sync = () => {
  #|    const next = document.documentElement.getAttribute("data-theme") === "dark" ? "light" : "dark";
  #|    document.documentElement.setAttribute("data-theme", next);
  #|    button.textContent = "theme: " + next;
  #|  };
  #|  button.addEventListener("click", sync);
  #|  button.textContent = "theme: " + (dark ? "dark" : "light");
  #|}
  #|
  #|const root = document.documentElement;
  #|const scrolled = () => root.classList.toggle("scrolled", scrollY > 0);
  #|window.addEventListener("scroll", scrolled, { passive: true });
  #|scrolled();
  #|
  #|el("ep").textContent = CFG.endpoint;
  #|el("era").value = S.era;
  #|el("era").addEventListener("change", e => { S.era = e.target.value; reload(); });
  #|el("reload").addEventListener("click", reload);
  #|initTheme();
  #|renderLog();
  #|reload();
  #|</script>
  #|</body>
  #|</html>
