// The documentation page: one HTML document with its own style and script.
// Nothing on it is rendered on the server, so it is assembled from constants;
// the only thing spliced in is the endpoint to talk to, as JSON, so that no
// path can break out of the script.

///|
/// The two looks the page comes in.
#derive(Eq, Debug)
pub(all) enum Theme {
  /// The moonmcp website's: parchment, ink and copper.
  Site
  /// The page as it first shipped: neutral, with violet accents.
  Plain
}

///|
pub extend Theme with Eq::{equal, not_equal}

///|
pub extend Theme with Debug::{to_repr}

///|
/// The look `page` and `Server::to_asgi` use unless told otherwise: the one
/// the moonmcp website wears.
pub let theme : Theme = Site

///|
/// The page as HTML, for a server whose endpoint answers at `endpoint`: a path
/// on the same origin, or an absolute URL.
///
/// It lists the tools, resources, resource templates and prompts the server
/// offers and calls them over the endpoint, showing the JSON-RPC request it
/// built and the reply it got back, in either era of the protocol, chosen on
/// the page. `Server::to_asgi` serves it at `/docs` unless told otherwise; this
/// hands the same document to a router of your own.
pub fn page(endpoint~ : String = "/mcp", theme~ : Theme = theme) -> String {
  let (top, mark) = match theme {
    Site => (site_top, site_mark)
    Plain => (plain_top, plain_mark)
  }
  top +
  before_mark +
  mark +
  after_mark +
  @moonjson.dumps(Json(endpoint)) +
  script_head +
  "\n" +
  script_tail
}

///|
/// The `Site` look: the head of the document, through its style.
let before_mark : String =
  #|
  #|</head>
  #|<body>
  #|<header class="bar">
  #|  <div class="brand">
  #|

///|
/// The brand mark in the `Site` look.
let site_mark : String =
  #|<svg viewBox="0 0 32 32" aria-hidden="true"><rect width="32" height="32" rx="6" fill="#120C07"/><circle cx="16" cy="16" r="9" fill="none" stroke="#C98A4B" stroke-width="1.6"/><circle cx="16" cy="16" r="3.2" fill="#D97A2B"/></svg>

///|
/// The brand mark in the `Plain` look.
let plain_mark : String =
  #|<svg viewBox="0 0 32 32" aria-hidden="true"><rect width="32" height="32" rx="8" fill="#6d5efc"/><circle cx="15" cy="16" r="8" fill="#fff"/><circle cx="21" cy="13" r="7" fill="#6d5efc"/></svg>

///|
/// The page from the brand mark up to the endpoint the script is told to call.
let after_mark : String =
  #|
  #|    <span>moonmcp</span><span class="sub">docs</span>
  #|  </div>
  #|  <span class="ep" id="ep"></span>
  #|  <span class="grow"></span>
  #|  <label class="ctl">era
  #|    <select id="era">
  #|      <option value="2026-07-28">2026-07-28 stateless</option>
  #|      <option value="2025-11-25">2025-11-25 handshake</option>
  #|    </select>
  #|  </label>
  #|  <button class="btn" id="reload" type="button">reload</button>
  #|  <button class="btn" id="theme" type="button">theme</button>
  #|</header>
  #|<p class="status" id="status">loading</p>
  #|<div class="wrap">
  #|  <aside class="side" id="side"></aside>
  #|  <main class="main">
  #|    <section class="card" id="panel"></section>
  #|    <section class="card">
  #|      <h2>Exchange</h2>
  #|      <p class="desc" id="loghint">The last messages, newest first: the JSON-RPC request the page built and the reply it got back.</p>
  #|      <div id="log"></div>
  #|    </section>
  #|  </main>
  #|</div>
  #|<script id="mcp-docs" type="application/json">{"endpoint":

///|
/// The rest of the script and the document.
