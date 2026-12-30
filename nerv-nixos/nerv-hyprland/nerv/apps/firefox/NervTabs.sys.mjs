// The tab list that slides in from the left edge. Mouse at the edge, F4, or the arrow button beside the tabs.
const H = "http://www.w3.org/1999/xhtml";
const lazy = {};
ChromeUtils.defineESModuleGetters(lazy, { Subprocess: "resource://gre/modules/Subprocess.sys.mjs" });

// Hyprland draws its border beside the window. A mouse that you push to the edge of the screen stands on this border, outside Firefox.
// Firefox cannot see where that is, so it asks Hyprland, once each time the mouse leaves to the left.
async function atScreenEdge() {
  try {
    const ask = await lazy.Subprocess.call({ command: await lazy.Subprocess.pathSearch("hyprctl"), arguments: ["cursorpos"] });
    const place = await ask.stdout.readString();
    return Number.parseInt(place, 10) <= 2;
  } catch (_) {
    return false;
  }
}

export function addTabList(win) {
  const doc = win.document;
  // Without our style sheet the list would be plain text below the page. Then there is no list.
  if (!win.getComputedStyle(doc.documentElement).getPropertyValue("--n-ready")) return;
  const make = (tag, id, parent) => {
    const e = doc.createElementNS(H, tag);
    if (id) e.id = id;
    parent?.append(e);
    return e;
  };
  const body = doc.body || doc.documentElement;
  const edge = make("div", "nerv-edge", body), list = make("div", "nerv-tabs", body);
  const head = make("div", "nerv-tabs-head", list), rows = make("div", "nerv-tabs-rows", list);
  const title = make("b", "", head), count = make("span", "", head);
  title.textContent = "TABS";
  list.setAttribute("role", "listbox");
  list.setAttribute("aria-label", "Open tabs");
  rows.tabIndex = -1;
  let open = false, byKey = false, at = 0, timer = 0, leaving = false;

  const tabs = () => win.gBrowser?.visibleTabs || [];      // empty until the window has started
  function draw() {
    if (!open) return;
    const all = tabs();
    at = Math.max(0, Math.min(at, all.length - 1));
    count.textContent = all.length;
    rows.replaceChildren(...all.map((tab, i) => {
      const row = make("div"), name = make("span", "", row), note = make("small", "", row);
      name.textContent = tab.label;
      note.textContent = tab.muted ? "MUTED" : tab.soundPlaying ? "SOUND" : tab.pinned ? "PINNED" : "";
      row.className = "nerv-tab";
      row.setAttribute("role", "option");
      row.setAttribute("aria-selected", tab.selected);
      row.toggleAttribute("cursor", byKey && i === at);
      row.addEventListener("click", () => { win.gBrowser.selectedTab = tab; hide(); });
      row.addEventListener("auxclick", e => { if (e.button === 1) win.gBrowser.removeTab(tab, { animate: false }); });
      return row;
    }));
    if (byKey) rows.children[at]?.scrollIntoView({ block: "nearest" });
  }
  function show(key) {
    win.clearTimeout(timer);
    const top = Math.max(0, doc.getElementById("navigator-toolbox").getBoundingClientRect().bottom);
    list.style.top = top + "px";
    open = true;
    leaving = false;
    byKey = key;
    at = tabs().indexOf(win.gBrowser.selectedTab);
    list.toggleAttribute("open", true);
    draw();
    if (key) rows.focus();
  }
  function hide() {
    win.clearTimeout(timer);
    if (!open) return;
    open = false;
    list.removeAttribute("open");
    if (byKey) win.gBrowser.selectedBrowser.focus();
  }
  const later = (work, ms) => { win.clearTimeout(timer); timer = win.setTimeout(work, ms); };

  edge.addEventListener("mouseenter", () => later(() => show(false), 180));
  edge.addEventListener("mouseleave", () => { if (!open) win.clearTimeout(timer); });
  list.addEventListener("mouseenter", () => win.clearTimeout(timer));
  list.addEventListener("mouseleave", e => { if (!byKey && e.clientX > 3) later(hide, 300); });
  let inside = true;
  doc.addEventListener("mousemove", e => {
    inside = true;
    if (open && !byKey && !list.contains(e.target) && e.target !== edge) { if (!leaving) { leaving = true; later(hide, 300); } } else leaving = false;
  }, true);
  doc.documentElement.addEventListener("mouseleave", async e => {
    inside = false;
    if (open || e.clientX > 40 || doc.documentElement.hasAttribute("inDOMFullscreen")) return;
    if (await atScreenEdge() && !inside && !win.closed) later(() => show(false), 120);
  });
  rows.addEventListener("blur", () => { if (byKey) hide(); });
  win.addEventListener("keydown", e => {
    if (e.key === "F4" && !e.ctrlKey && !e.altKey && !e.metaKey && !e.shiftKey) {
      e.preventDefault(); e.stopPropagation();
      if (open) hide(); else show(true);
    } else if (open && byKey) {
      const n = tabs().length, move = { ArrowDown: 1, ArrowUp: -1 }[e.key];
      if (move) at = (at + move + n) % n;
      else if (e.key === "Enter") { const tab = tabs()[at]; hide(); win.gBrowser.selectedTab = tab; }
      else if (e.key === "Delete") win.gBrowser.removeTab(tabs()[at], { animate: false });
      else if (e.key === "Escape") hide();
      else return;
      e.preventDefault(); e.stopPropagation();
      draw();
    }
  }, true);
  // The width of the tab part follows the number of tabs, and the address gets the rest.
  const measure = () => doc.documentElement.style.setProperty("--n-count", tabs().length || 1);
  measure();
  // The arrow button of Firefox beside the tabs opens this list.
  win.addEventListener("mousedown", e => {
    if (e.button === 0 && e.target.closest?.("#alltabs-button")) {
      e.preventDefault(); e.stopPropagation();
      if (open) hide(); else show(true);
    }
  }, true);
  for (const name of ["TabOpen", "TabClose", "TabSelect", "TabMove", "TabAttrModified", "TabPinned", "TabUnpinned"]) {
    doc.getElementById("tabbrowser-tabs").addEventListener(name, () => win.requestAnimationFrame(() => { measure(); draw(); }));
  }
}
