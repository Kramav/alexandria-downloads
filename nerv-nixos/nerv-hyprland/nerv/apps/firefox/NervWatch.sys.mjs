// Our bar over a stream in full screen. It is a part of the Firefox window and lies on top of the page, like a glass plate.
// It uses the media control that Firefox has for the music keys, so no code goes into any website, and it needs no list of sites.
// While our bar is there, the site does not feel the mouse, so its own buttons stay away. S or a click brings them back.
const H = "http://www.w3.org/1999/xhtml";
const WORDS = { japanese: { image: "映像", stop: "停止" }, chinese: { image: "影像", stop: "停止" } };
const { NervLook } = ChromeUtils.importESModule("chrome://nerv/content/NervLook.sys.mjs");

export function addWatch(win) {
  const doc = win.document, root = doc.documentElement;
  if (!win.getComputedStyle(root).getPropertyValue("--n-ready")) return;       // without our style sheet: no bar
  const make = (tag, name, parent) => { const e = doc.createElementNS(H, tag); if (name) e.className = name; parent?.append(e); return e; };
  const box = make("div", "", doc.body || root);
  box.id = "nerv-watch"; box.hidden = true;
  const doors = [make("i", "door up", box), make("i", "door down", box)], open = make("div", "opening", box), word = make("b", "", open), line = make("i", "", open), name = make("span", "", open);
  const stop = make("b", "stop", box), top = make("div", "top", box), site = make("span", "", top), by = make("small", "", top);
  by.textContent = "PLAYED BY FIREFOX";
  const bar = make("div", "bar", box), scale = make("div", "scale", bar), gone = make("div", "gone", scale), hand = make("i", "hand", scale), hint = make("small", "hint", scale);
  const low = make("div", "low", bar), time = make("b", "", low), left = make("small", "", low), title = make("span", "title", low), keys = make("div", "keys", low);
  const key = (cap, what, act) => { const k = make("button", "", keys); k.tabIndex = -1; make("kbd", "", k).textContent = cap; const w = make("span", "", k); w.textContent = what; k.addEventListener("click", e => { e.stopPropagation(); act(); wake(); }); return { k, w }; };
  const kStop = key("SPACE", "Stop", () => toggle()), kJump = key("← →", "10 s", () => jump(10)), kSkip = key("N", "Skip ad", () => ctl?.skipAd()), kSite = key("S", "Buttons of the site", () => yours()), kEsc = key("ESC", "Close", () => doc.exitFullscreen?.());

  // ---- what plays ----
  // Firefox tells the place in a film only when it changes, so we listen from the start of each tab.
  const known = new WeakMap();
  let ctl = null, on = false, mine = true, timer = 0, rest = 0, moved = 0, began = 0;
  function follow(browser) {
    const c = browser?.browsingContext?.mediaController;
    if (!c || known.has(c)) return c || null;
    known.set(c, null);
    c.addEventListener("positionstatechange", e => { known.set(c, { at: e.position, length: e.duration, rate: e.playbackRate || 1, then: Date.now() }); if (c === ctl) draw(); });
    c.addEventListener("playbackstatechange", () => {
      const p = known.get(c);
      if (p) { p.at = place(p, !c.isPlaying); p.then = Date.now(); }         // the clock stands or runs from here
      if (c === ctl) { if (!c.isPlaying) wake(); draw(); }
    });
    for (const e of ["metadatachange", "supportedkeyschange"]) c.addEventListener(e, () => c === ctl && draw());
    c.addEventListener("activated", () => look());
    c.addEventListener("deactivated", () => { known.set(c, null); look(); });
    return c;
  }
  const place = (p, runs) => Math.min(p.length || Infinity, p.at + (runs ? (Date.now() - p.then) / 1000 * p.rate : 0));
  const can = k => { try { return !!ctl && ctl.supportedKeys.includes(k); } catch (_) { return false; } };
  const clock = s => { s = Math.max(0, Math.floor(s)); const h = Math.floor(s / 3600), two = n => String(n).padStart(2, "0"); return h ? `${h}:${two(Math.floor(s / 60) % 60)}:${two(s % 60)}` : `${Math.floor(s / 60)}:${two(s % 60)}`; };

  function toggle() { if (ctl.isPlaying) ctl.pause("user"); else ctl.play(); }
  function jump(n) {
    const p = known.get(ctl);
    if (p && can("seekto")) ctl.seekTo(Math.max(0, Math.min(p.length || Infinity, place(p, ctl.isPlaying) + n)));
    else if (n > 0) ctl.seekForward(n); else ctl.seekBackward(-n);
  }

  // ---- drawing ----
  function draw() {
    if (!on || !ctl) return;
    const p = known.get(ctl), film = p && Number.isFinite(p.length) && p.length > 0, at = p ? place(p, ctl.isPlaying) : 0;
    let what = "";
    try { what = ctl.getMetadata().title; } catch (_) {}
    title.textContent = what || win.gBrowser.selectedTab.label;
    time.textContent = film ? clock(at) : p ? "LIVE" : "--:--";
    left.textContent = film ? "-" + clock(p.length - at) : p ? "" : "THE SITE GIVES NO TIME";
    scale.toggleAttribute("film", !!film);
    box.style.setProperty("--part", film ? at / p.length : 0);
    box.toggleAttribute("still", !ctl.isPlaying);
    stop.textContent = WORDS[NervLook.now.script].stop;
    kStop.w.textContent = ctl.isPlaying ? "Stop" : "Play";
    kJump.k.hidden = !(p && can("seekto")) && !can("seekforward");
    kSkip.k.hidden = !can("skipad");
  }
  function pace() {
    win.clearInterval(timer); timer = 0;
    if (on && mine && box.hasAttribute("shown")) timer = win.setInterval(draw, 500);        // no work while you only see the film
  }
  function wake() {
    if (!on || !mine) return;
    draw();
    box.toggleAttribute("shown", true);
    if (!timer) pace();
    win.clearTimeout(rest);
    rest = win.setTimeout(() => { if (ctl && !ctl.isPlaying) return; box.removeAttribute("shown"); pace(); }, 3000);
  }
  /** The site gets the mouse and the keys. Five seconds after the last movement or key we take them back. */
  function yours() {
    mine = false; moved = Date.now();
    box.toggleAttribute("away", true); box.removeAttribute("shown"); pace();
    win.clearInterval(yours.t);
    yours.t = win.setInterval(() => { if (Date.now() - moved > 5000) ours(); }, 500);
  }
  function ours() { win.clearInterval(yours.t); mine = true; box.removeAttribute("away"); }

  // ---- begin and end ----
  function look() {
    const c = root.hasAttribute("inDOMFullscreen") ? follow(win.gBrowser.selectedBrowser) : null;
    if (c && c.isActive) { if (!on || c !== ctl) begin(c); } else if (on) end();
  }
  function begin(c) {
    ctl = c; on = true; ours();
    const w = WORDS[NervLook.now.script], uri = win.gBrowser.currentURI;
    site.textContent = name.textContent = uri.schemeIs("https") || uri.schemeIs("http") ? uri.host : "FILE";
    word.textContent = w.image;
    box.hidden = false;
    box.removeAttribute("opens");
    if (NervLook.now.motion) { began = Date.now(); void box.offsetWidth; box.toggleAttribute("opens", true); win.setTimeout(() => box.removeAttribute("opens"), 2300); }
    wake();
  }
  function end() {
    on = false; ctl = null; ours(); win.clearTimeout(rest); pace();
    box.hidden = true; box.removeAttribute("shown"); box.removeAttribute("opens");
  }
  new win.MutationObserver(() => { try { look(); } catch (e) { Cu.reportError(e); end(); } }).observe(root, { attributes: true, attributeFilter: ["inDOMFullscreen"] });
  const start = () => { for (const t of win.gBrowser.tabs) follow(t.linkedBrowser); look(); };
  win.addEventListener("load", () => {
    const c = win.gBrowser.tabContainer;
    for (const e of ["TabOpen", "TabSelect", "TabAttrModified"]) c.addEventListener(e, ev => { follow(ev.target.linkedBrowser); if (e === "TabSelect") look(); });
    // A tab gets a new control when it goes to another kind of site.
    win.gBrowser.addTabsProgressListener({ onLocationChange: b => { follow(b); if (on) look(); } });
    start();
  }, { once: true });

  // ---- mouse and keys ----
  box.addEventListener("mousemove", () => wake());
  box.addEventListener("click", e => { if (e.button === 0 && !bar.contains(e.target)) { box.removeAttribute("opens"); yours(); } });
  win.addEventListener("mousemove", () => { if (!mine) moved = Date.now(); }, true);
  const where = e => { const r = scale.getBoundingClientRect(); return Math.max(0, Math.min(1, (e.clientX - r.left) / r.width)); };
  scale.addEventListener("mousemove", e => { const p = known.get(ctl); if (p && Number.isFinite(p.length)) { hint.textContent = clock(where(e) * p.length); hint.style.left = where(e) * 100 + "%"; } });
  scale.addEventListener("click", e => { const p = known.get(ctl); if (p && Number.isFinite(p.length) && can("seekto")) ctl.seekTo(where(e) * p.length); });
  win.addEventListener("keydown", e => {
    if (!on || e.ctrlKey || e.altKey || e.metaKey) return;
    // While you use the buttons of the site, every key is for the site: you may be in a text field. Tab also goes there.
    if (!mine) { moved = Date.now(); return; }
    if (e.key === "Tab") { yours(); return; }
    const k = e.key, act = k === " " ? toggle : k === "ArrowRight" && !kJump.k.hidden ? () => jump(10) : k === "ArrowLeft" && !kJump.k.hidden ? () => jump(-10)
      : k.toLowerCase() === "s" ? yours : k.toLowerCase() === "n" && !kSkip.k.hidden ? () => ctl.skipAd() : null;
    if (!act) { wake(); return; }           // F, M, C and all others stay keys of the site
    e.preventDefault(); e.stopImmediatePropagation();
    if (k !== " " || !e.repeat) act();
    wake();
  }, true);

  return { state: () => ({ on, mine, shown: box.hasAttribute("shown"), known: ctl && known.get(ctl), plays: !!ctl?.isPlaying, keys: ctl ? [...ctl.supportedKeys] : [], time: time.textContent, left: left.textContent, title: title.textContent, site: site.textContent }) };
}
