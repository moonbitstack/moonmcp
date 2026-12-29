///|
let site_top : String =
  #|<!doctype html>
  #|<html lang="en">
  #|<head>
  #|<meta charset="utf-8">
  #|<meta name="viewport" content="width=device-width,initial-scale=1">
  #|<title>moonmcp docs</title>
  #|<meta name="robots" content="noindex">
  #|<link rel="icon" href="data:image/svg+xml,%3Csvg%20xmlns='http://www.w3.org/2000/svg'%20viewBox='0%200%2032%2032'%3E%3Crect%20width='32'%20height='32'%20rx='6'%20fill='%23241A12'/%3E%3Ccircle%20cx='16'%20cy='16'%20r='9'%20fill='none'%20stroke='%23C98A4B'%20stroke-width='1.6'/%3E%3Ccircle%20cx='16'%20cy='16'%20r='3.2'%20fill='%23D97A2B'/%3E%3C/svg%3E">
  #|<link rel="preconnect" href="https://fonts.googleapis.com">
  #|<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  #|<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cormorant+Garamond:wght@500;600;700&family=Source+Serif+4:opsz,wght@8..60,400;8..60,600&family=JetBrains+Mono:wght@400;500&family=Noto+Serif+SC:wght@400;600&display=swap">
  #|<style>
  #|:root{
  #|  --bg:#E8E0D4;--panel:#FBF6EC;--panel-2:#F1E8D6;--ink:#241A12;--muted:#5B4A38;--line:rgba(36,26,18,.2);
  #|  --accent:#8B5A3C;--accent-soft:rgba(139,90,60,.12);--out:#3F6B54;--bad:#8E2B2B;
  #|  --code-bg:#271c14;--code-ink:#F8EFDC;
  #|  --bar:#241A12;--bar-ink:#F1E7D4;--bar-line:#120c07;--bar-muted:#C0AE91;
  #|  --shadow:0 2px 4px rgba(60,45,25,.14),0 22px 48px -30px rgba(60,45,25,.45);
  #|}
  #|@media (prefers-color-scheme:dark){:root{
  #|  --bg:#191309;--panel:#F3EAD8;--panel-2:#E7DCC4;--ink:#241A12;--muted:#5B4A38;--line:rgba(36,26,18,.24);
  #|  --accent:#7E4A2E;--accent-soft:rgba(120,70,40,.14);--out:#3F6B54;--bad:#8E2B2B;
  #|  --code-bg:#241a10;--code-ink:#F8EFDC;
  #|  --bar:#150F08;--bar-ink:#F1E7D4;--bar-line:#080503;--bar-muted:#C0AE91;
  #|  --shadow:0 2px 4px rgba(0,0,0,.45),0 26px 54px -28px rgba(0,0,0,.85);
  #|}}
  #|:root[data-theme=light]{--bg:#E8E0D4;--panel:#FBF6EC;--panel-2:#F1E8D6;--ink:#241A12;--muted:#5B4A38;--line:rgba(36,26,18,.2);--accent:#8B5A3C;--accent-soft:rgba(139,90,60,.12);--out:#3F6B54;--bad:#8E2B2B;--code-bg:#271c14;--code-ink:#F8EFDC;--bar:#241A12;--bar-ink:#F1E7D4;--bar-line:#120c07;--bar-muted:#C0AE91;--shadow:0 2px 4px rgba(60,45,25,.14),0 22px 48px -30px rgba(60,45,25,.45)}
  #|:root[data-theme=dark]{--bg:#191309;--panel:#F3EAD8;--panel-2:#E7DCC4;--ink:#241A12;--muted:#5B4A38;--line:rgba(36,26,18,.24);--accent:#7E4A2E;--accent-soft:rgba(120,70,40,.14);--out:#3F6B54;--bad:#8E2B2B;--code-bg:#241a10;--code-ink:#F8EFDC;--bar:#150F08;--bar-ink:#F1E7D4;--bar-line:#080503;--bar-muted:#C0AE91;--shadow:0 2px 4px rgba(0,0,0,.45),0 26px 54px -28px rgba(0,0,0,.85)}
  #|*{box-sizing:border-box}
  #|html,button,input,textarea,select{font-variant-ligatures:no-contextual}
  #|body{margin:0;background:var(--bg);color:var(--ink);
  #|  font-family:"Source Serif 4","Noto Serif SC",Georgia,serif;font-size:16px;line-height:1.65;-webkit-font-smoothing:antialiased}
  #|h1,h2,h3{margin:0;font-family:"Cormorant Garamond","Noto Serif SC",Georgia,serif;font-weight:600;letter-spacing:.005em}
  #|code,pre,textarea,.mono{font-family:"JetBrains Mono",ui-monospace,SFMono-Regular,Menlo,Consolas,monospace}
  #|a{color:var(--accent)}
  #|.bar{position:sticky;top:0;z-index:5;display:flex;align-items:center;gap:.6rem;flex-wrap:wrap;
  #|  padding:.6rem 1rem;background:linear-gradient(180deg,rgba(255,255,255,.05),transparent 40%),var(--bar);
  #|  color:var(--bar-ink);border-bottom:2px solid var(--bar-line);
  #|  box-shadow:0 2px 0 rgba(0,0,0,.45),0 10px 26px -14px rgba(0,0,0,.8)}
  #|.brand{display:flex;align-items:center;gap:.5rem;font-family:"Cormorant Garamond",serif;font-size:1.18rem;color:var(--bar-ink)}
  #|.brand svg{width:22px;height:22px;display:block;flex:none}
  #|.brand .sub{color:var(--bar-muted);font-family:"JetBrains Mono",monospace;font-weight:400;font-size:.6rem;
  #|  text-transform:uppercase;letter-spacing:.22em}
  #|.grow{flex:1 1 auto;min-width:0}
  #|.ep{font-family:"JetBrains Mono",monospace;font-size:.78rem;color:#E4D3B4;background:rgba(0,0,0,.38);
  #|  border:1px solid rgba(255,255,255,.14);border-radius:4px;padding:.15rem .45rem;overflow-wrap:anywhere}
  #|.ctl{display:flex;align-items:center;gap:.35rem;font-family:"JetBrains Mono",monospace;font-size:.62rem;
  #|  text-transform:uppercase;letter-spacing:.14em;color:var(--bar-muted)}
  #|select,input[type=text],textarea{font:inherit;font-size:.9rem;color:var(--ink);background:var(--panel);
  #|  border:1px solid var(--line);border-radius:4px;padding:.3rem .5rem;min-width:0;max-width:100%}
  #|select{text-transform:none;letter-spacing:0;font-family:"JetBrains Mono",monospace;font-size:.78rem}
  #|textarea{width:100%;resize:vertical}
  #|select:focus-visible,input:focus-visible,textarea:focus-visible,button:focus-visible{outline:2px solid var(--accent);outline-offset:2px}
  #|.btn{font:inherit;font-family:"JetBrains Mono",monospace;font-size:.66rem;text-transform:uppercase;letter-spacing:.12em;
  #|  color:var(--bar-ink);background:rgba(255,255,255,.06);border:1px solid rgba(255,255,255,.18);
  #|  border-radius:4px;padding:.3rem .6rem;cursor:pointer;box-shadow:inset 0 1px 0 rgba(255,255,255,.12)}
  #|.btn:hover{border-color:var(--accent);color:#fff}
  #|.btn.primary{background:linear-gradient(180deg,#C98A4B,#8B5A3C);border-color:#5E3A24;color:#FFF6E4;
  #|  box-shadow:inset 0 1px 0 rgba(255,255,255,.4),0 1px 2px rgba(0,0,0,.45)}
  #|.btn.primary:hover{color:#FFF6E4;filter:brightness(1.06)}
  #|.status{margin:0;padding:.5rem 1rem;color:var(--muted);font-size:.84rem;border-bottom:1px solid var(--line);background:var(--panel-2)}
  #|.status.bad{color:var(--bad)}
  #|.wrap{display:grid;grid-template-columns:264px minmax(0,1fr);gap:1.1rem;max-width:1280px;margin:0 auto;padding:1.1rem 1rem 3rem}
  #|.side{align-self:start;position:sticky;top:4.2rem;max-height:calc(100vh - 5.4rem);overflow-y:auto;
  #|  background:var(--panel);border:1px solid var(--line);border-radius:5px;padding:.7rem .6rem;box-shadow:var(--shadow)}
  #|.group{margin:.2rem 0 .7rem}
  #|.group h3{font-family:"JetBrains Mono",monospace;font-size:.6rem;text-transform:uppercase;letter-spacing:.18em;
  #|  color:var(--muted);padding:.3rem .5rem}
  #|.group .count{float:right;color:var(--accent);text-transform:none;letter-spacing:0}
  #|.nav-item{display:block;width:100%;text-align:left;font:inherit;font-size:.8rem;font-family:"JetBrains Mono",monospace;
  #|  color:var(--muted);background:none;border:0;border-left:2px solid transparent;border-radius:0 4px 4px 0;
  #|  padding:.28rem .5rem;cursor:pointer;overflow-wrap:anywhere}
  #|.nav-item:hover{background:var(--accent-soft);color:var(--ink)}
  #|.nav-item.on{background:var(--accent-soft);color:var(--ink);border-left-color:var(--accent);font-weight:500}
  #|.main{display:grid;gap:1.1rem;min-width:0}
  #|.card{background:var(--panel);border:1px solid var(--line);border-radius:5px;padding:1rem 1.1rem;
  #|  box-shadow:var(--shadow);min-width:0}
  #|.card > h2{font-size:1.5rem;margin:0 0 .1rem;overflow-wrap:anywhere}
  #|.desc{color:var(--muted);margin:.2rem 0 .8rem;font-size:.92rem}
  #|.kind{display:inline-block;font-family:"JetBrains Mono",monospace;font-size:.56rem;font-weight:500;
  #|  text-transform:uppercase;letter-spacing:.12em;border-radius:3px;padding:.12rem .42rem;vertical-align:.12em;margin-left:.4rem;
  #|  color:#7A3C1E;background:rgba(139,90,60,.14);border:1px solid rgba(139,90,60,.3)}
  #|.fields{display:grid;grid-template-columns:auto minmax(0,1fr);gap:.1rem .8rem;margin:0 0 .9rem;font-size:.88rem}
  #|.fields dt{color:var(--muted);font-family:"JetBrains Mono",monospace;font-size:.78rem}
  #|.fields dd{margin:0;overflow-wrap:anywhere}
  #|.lab{display:block;font-family:"JetBrains Mono",monospace;font-size:.6rem;text-transform:uppercase;letter-spacing:.14em;
  #|  color:var(--muted);margin:.6rem 0 .25rem}
  #|.row{display:flex;align-items:center;gap:.6rem;flex-wrap:wrap;margin-top:.8rem}
  #|.hint{font-size:.8rem;color:var(--muted)}
  #|pre.code{margin:0;background:var(--code-bg);color:var(--code-ink);border:1px solid #42342a;border-radius:5px;
  #|  padding:.6rem .7rem;font-size:.82rem;line-height:1.7;overflow-x:auto;white-space:pre;max-height:26rem;overflow-y:auto}
  #|.out{margin-top:.9rem}
  #|.out:empty{display:none}
  #|.note{border-left:3px solid var(--accent);border-radius:0 5px 5px 0;background:var(--panel-2);
  #|  padding:.5rem .7rem;margin:.5rem 0;font-size:.88rem}
  #|.note.bad{border-left-color:var(--bad);color:var(--bad)}
  #|.note.ok{border-left-color:var(--out)}
  #|.note .h{font-family:"JetBrains Mono",monospace;font-size:.72rem;color:var(--muted);display:block}
  #|.entry{border-top:1px solid var(--line);padding:.7rem 0}
  #|.entry:first-child{border-top:0;padding-top:0}
  #|.entry .head{display:flex;align-items:center;gap:.5rem;flex-wrap:wrap;font-family:"JetBrains Mono",monospace;font-size:.78rem;color:var(--muted)}
  #|.entry .head .op{color:var(--ink)}
  #|.entry .head .st{font-weight:500}
  #|.entry .head .st.ok{color:var(--out)}
  #|.entry .head .st.bad{color:var(--bad)}
  #|.entry .cols{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:.7rem;margin-top:.4rem}
  #|.entry pre{margin:0}
  #|.tag{font-size:.7rem;color:var(--muted);font-family:"JetBrains Mono",monospace}
  #|@media (width<=860px){
  #|  .wrap{grid-template-columns:minmax(0,1fr);padding:.9rem .7rem 2.5rem}
  #|  .side{position:static;max-height:none}
  #|  .entry .cols{grid-template-columns:minmax(0,1fr)}
  #|}
  #|</style>

///|
/// The `Plain` look: the head of the document, through its style.
let plain_top : String =
  #|<!doctype html>
  #|<html lang="en">
  #|<head>
  #|<meta charset="utf-8">
  #|<meta name="viewport" content="width=device-width,initial-scale=1">
  #|<title>moonmcp docs</title>
  #|<meta name="robots" content="noindex">
  #|<link rel="icon" href="data:image/svg+xml,%3Csvg%20xmlns='http://www.w3.org/2000/svg'%20viewBox='0%200%2032%2032'%3E%3Crect%20width='32'%20height='32'%20rx='8'%20fill='%236d5efc'/%3E%3Ccircle%20cx='15'%20cy='16'%20r='8'%20fill='%23fff'/%3E%3Ccircle%20cx='21'%20cy='13'%20r='7'%20fill='%236d5efc'/%3E%3C/svg%3E">
  #|<link rel="preconnect" href="https://fonts.googleapis.com">
  #|<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  #|<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Mono:wght@400;500;600&family=IBM+Plex+Sans:wght@400;500;600&display=swap">
  #|<style>
  #|:root{
  #|  --bg:#fbfbfd;--panel:#ffffff;--panel-2:#f6f7fb;--ink:#14181f;--muted:#5b6675;--line:#e8ebf1;
  #|  --accent:#6d5efc;--accent-soft:#efecff;--out:#0ca678;--code-bg:#f4f5f9;--bad:#d6336c;
  #|  --shadow:0 1px 2px rgba(20,24,31,.04),0 8px 24px -12px rgba(20,24,31,.10);
  #|}
  #|@media (prefers-color-scheme:dark){:root{
  #|  --bg:#0b0e14;--panel:#131722;--panel-2:#0f131c;--ink:#e9edf6;--muted:#96a1b5;--line:#212736;
  #|  --accent:#9d8bff;--accent-soft:#1c1b3a;--out:#2dd4a7;--code-bg:#161b26;--bad:#ff7482;
  #|  --shadow:0 1px 2px rgba(0,0,0,.3),0 12px 30px -14px rgba(0,0,0,.5);
  #|}}
  #|:root[data-theme=light]{--bg:#fbfbfd;--panel:#ffffff;--panel-2:#f6f7fb;--ink:#14181f;--muted:#5b6675;--line:#e8ebf1;--accent:#6d5efc;--accent-soft:#efecff;--out:#0ca678;--code-bg:#f4f5f9;--bad:#d6336c;--shadow:0 1px 2px rgba(20,24,31,.04),0 8px 24px -12px rgba(20,24,31,.10)}
  #|:root[data-theme=dark]{--bg:#0b0e14;--panel:#131722;--panel-2:#0f131c;--ink:#e9edf6;--muted:#96a1b5;--line:#212736;--accent:#9d8bff;--accent-soft:#1c1b3a;--out:#2dd4a7;--code-bg:#161b26;--bad:#ff7482;--shadow:0 1px 2px rgba(0,0,0,.3),0 12px 30px -14px rgba(0,0,0,.5)}
  #|*{box-sizing:border-box}
  #|html,button,input,textarea,select{font-variant-ligatures:no-contextual}
  #|body{margin:0;background:var(--bg);color:var(--ink);font-family:"IBM Plex Sans",system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;font-size:15px;line-height:1.6;-webkit-font-smoothing:antialiased}
  #|code,pre,textarea,.mono{font-family:"IBM Plex Mono",ui-monospace,SFMono-Regular,Menlo,Consolas,monospace}
  #|h1,h2,h3{margin:0}
  #|a{color:var(--accent)}
  #|.bar{position:sticky;top:0;z-index:5;display:flex;align-items:center;gap:.6rem;flex-wrap:wrap;
  #|  padding:.6rem 1rem;background:var(--panel);border-bottom:1px solid var(--line)}
  #|.brand{display:flex;align-items:center;gap:.5rem;font-family:"IBM Plex Mono";font-weight:600;font-size:1.05rem}
  #|.brand svg{width:22px;height:22px;display:block;flex:none}
  #|.brand .sub{color:var(--muted);font-weight:400}
  #|.grow{flex:1 1 auto;min-width:0}
  #|.ep{font-family:"IBM Plex Mono";font-size:.85rem;color:var(--muted);background:var(--code-bg);
  #|  border:1px solid var(--line);border-radius:7px;padding:.15rem .45rem;overflow-wrap:anywhere}
  #|.ctl{display:flex;align-items:center;gap:.35rem;font-size:.82rem;color:var(--muted)}
  #|select,input[type=text],textarea{font:inherit;font-size:.9rem;color:var(--ink);background:var(--panel);
  #|  border:1px solid var(--line);border-radius:8px;padding:.3rem .5rem;min-width:0;max-width:100%}
  #|textarea{width:100%;resize:vertical}
  #|select:focus-visible,input:focus-visible,textarea:focus-visible,button:focus-visible{outline:2px solid var(--accent);outline-offset:1px}
  #|.btn{font:inherit;font-size:.84rem;color:var(--ink);background:var(--panel);border:1px solid var(--line);
  #|  border-radius:8px;padding:.3rem .65rem;cursor:pointer}
  #|.btn:hover{border-color:var(--accent);color:var(--accent)}
  #|.btn.primary{background:var(--accent);border-color:var(--accent);color:#fff;font-weight:500}
  #|.btn.primary:hover{color:#fff;border-color:var(--accent);filter:brightness(1.08)}
  #|.status{margin:0;padding:.5rem 1rem;color:var(--muted);font-size:.86rem;border-bottom:1px solid var(--line);background:var(--panel-2)}
  #|.status.bad{color:var(--bad)}
  #|.wrap{display:grid;grid-template-columns:264px minmax(0,1fr);gap:1.1rem;max-width:1280px;margin:0 auto;padding:1.1rem 1rem 3rem}
  #|.side{align-self:start;position:sticky;top:4.2rem;max-height:calc(100vh - 5.4rem);overflow-y:auto;
  #|  background:var(--panel);border:1px solid var(--line);border-radius:12px;padding:.7rem .6rem;box-shadow:var(--shadow)}
  #|.group{margin:.2rem 0 .7rem}
  #|.group h3{font-family:"IBM Plex Mono";font-size:.72rem;text-transform:uppercase;letter-spacing:.08em;
  #|  color:var(--muted);padding:.3rem .5rem}
  #|.group .count{float:right;color:var(--accent);text-transform:none;letter-spacing:0}
  #|.nav-item{display:block;width:100%;text-align:left;font:inherit;font-size:.87rem;font-family:"IBM Plex Mono";
  #|  color:var(--muted);background:none;border:0;border-left:2px solid transparent;border-radius:0 8px 8px 0;
  #|  padding:.28rem .5rem;cursor:pointer;overflow-wrap:anywhere}
  #|.nav-item:hover{background:var(--accent-soft);color:var(--ink)}
  #|.nav-item.on{background:var(--accent-soft);color:var(--ink);border-left-color:var(--accent);font-weight:500}
  #|.main{display:grid;gap:1.1rem;min-width:0}
  #|.card{background:var(--panel);border:1px solid var(--line);border-radius:12px;padding:1rem 1.1rem;box-shadow:var(--shadow);min-width:0}
  #|.card > h2{font-family:"IBM Plex Mono";font-size:1.15rem;letter-spacing:-.01em;margin:0 0 .1rem;overflow-wrap:anywhere}
  #|.desc{color:var(--muted);margin:.2rem 0 .8rem;font-size:.92rem}
  #|.kind{display:inline-block;font-size:.65rem;font-weight:600;text-transform:uppercase;letter-spacing:.08em;
  #|  border-radius:6px;padding:.1rem .4rem;vertical-align:.12em;margin-left:.4rem;
  #|  color:var(--accent);background:var(--accent-soft);border:1px solid color-mix(in oklab,var(--accent) 26%,transparent)}
  #|.fields{display:grid;grid-template-columns:auto minmax(0,1fr);gap:.1rem .8rem;margin:0 0 .9rem;font-size:.88rem}
  #|.fields dt{color:var(--muted);font-family:"IBM Plex Mono"}
  #|.fields dd{margin:0;overflow-wrap:anywhere}
  #|.lab{display:block;font-size:.78rem;color:var(--muted);font-family:"IBM Plex Mono";margin:.6rem 0 .25rem}
  #|.row{display:flex;align-items:center;gap:.6rem;flex-wrap:wrap;margin-top:.8rem}
  #|.hint{font-size:.8rem;color:var(--muted)}
  #|pre.code{margin:0;background:var(--code-bg);border:1px solid var(--line);border-radius:9px;padding:.6rem .7rem;
  #|  font-size:.83rem;line-height:1.65;overflow-x:auto;white-space:pre;max-height:26rem;overflow-y:auto}
  #|.out{margin-top:.9rem}
  #|.out:empty{display:none}
  #|.note{border-left:3px solid var(--accent);border-radius:0 8px 8px 0;background:var(--panel-2);
  #|  padding:.5rem .7rem;margin:.5rem 0;font-size:.88rem}
  #|.note.bad{border-left-color:var(--bad);color:var(--bad)}
  #|.note.ok{border-left-color:var(--out)}
  #|.note .h{font-family:"IBM Plex Mono";font-size:.78rem;color:var(--muted);display:block}
  #|.entry{border-top:1px solid var(--line);padding:.7rem 0}
  #|.entry:first-child{border-top:0;padding-top:0}
  #|.entry .head{display:flex;align-items:center;gap:.5rem;flex-wrap:wrap;font-family:"IBM Plex Mono";font-size:.82rem;color:var(--muted)}
  #|.entry .head .op{color:var(--ink)}
  #|.entry .head .st{font-weight:600}
  #|.entry .head .st.ok{color:var(--out)}
  #|.entry .head .st.bad{color:var(--bad)}
  #|.entry .cols{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:.7rem;margin-top:.4rem}
  #|.entry pre{margin:0}
  #|.tag{font-size:.7rem;color:var(--muted);font-family:"IBM Plex Mono"}
  #|@media (width<=860px){
  #|  .wrap{grid-template-columns:minmax(0,1fr);padding:.9rem .7rem 2.5rem}
  #|  .side{position:static;max-height:none}
  #|  .entry .cols{grid-template-columns:minmax(0,1fr)}
  #|}
  #|@supports selector(::-webkit-scrollbar){
  #|  ::-webkit-scrollbar{width:10px;height:10px}
  #|  ::-webkit-scrollbar-track{background:transparent}
  #|  ::-webkit-scrollbar-thumb{border-radius:99px;border:3px solid transparent;background-clip:content-box;
  #|    background-color:color-mix(in srgb,var(--ink) 24%,transparent)}
  #|  html:not(.scrolled)::-webkit-scrollbar-thumb{background-color:transparent}
  #|  ::-webkit-scrollbar-corner{background:transparent}
  #|}
  #|@supports not selector(::-webkit-scrollbar){
  #|  *{scrollbar-width:thin;scrollbar-color:color-mix(in srgb,var(--ink) 26%,transparent) transparent}
  #|  html:not(.scrolled){scrollbar-color:transparent transparent}
  #|}
  #|@media (prefers-reduced-motion:reduce){*{animation:none!important;transition:none!important}}
  #|</style>

///|
/// The page up to the brand mark, the same in both looks.
