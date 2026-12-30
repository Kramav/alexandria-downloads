// Colors and settings of the desktop, for every part of the Firefox style. "nerv-ctl look amber" reaches an open Firefox through here.
const STATE = (Services.env.get("XDG_STATE_HOME") || Services.env.get("HOME") + "/.local/state") + "/nerv/";
const NOTHING = { css: "", script: "japanese", motion: true };

function read(path) {
  try {
    const f = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
    f.initWithPath(path);
    return Cu.readUTF8File(f);
  } catch (_) {
    return "";
  }
}

function settings(path) {
  try { return JSON.parse(read(path)) || {}; } catch (_) { return {}; }
}

export const NervLook = {
  now: NOTHING,
  windows: new Set(),

  /** Read the colors again. Every window and page hears it, but only if something changed. */
  refresh() {
    const s = { ...settings("/etc/nerv/defaults.json"), ...settings(STATE + "settings.json") };
    const next = {
      css: read(STATE + "look/firefox.css") || read("/etc/nerv/look/orange/firefox.css"),
      script: s.script === "chinese" ? "chinese" : "japanese",
      motion: s.motion !== "off",
    };
    if (JSON.stringify(next) === JSON.stringify(this.now)) return;
    this.now = next;
    Services.ppmm.sharedData.set("nerv", next);
    Services.ppmm.sharedData.flush();
    for (const win of this.windows) this.paint(win);
    Services.obs.notifyObservers(null, "nerv-look");
  },

  /** Give a browser window our style sheet, and keep its colors right. */
  window(win) {
    this.refresh();
    win.windowUtils.loadSheetUsingURIString("chrome://nerv/content/window.css", win.windowUtils.USER_SHEET);
    this.windows.add(win);
    this.paint(win);
    win.addEventListener("activate", () => this.refresh());
    win.addEventListener("unload", () => this.windows.delete(win), { once: true });
  },

  /** Put the colors into one document. */
  paint(win) {
    const u = win.windowUtils, sheet = "data:text/css;charset=utf-8," + encodeURIComponent(this.now.css);
    if (win.nervColors) u.removeSheetUsingURIString(win.nervColors, u.USER_SHEET);
    u.loadSheetUsingURIString(sheet, u.USER_SHEET);
    win.nervColors = sheet;
    win.document.documentElement.toggleAttribute("nerv-still", !this.now.motion);
  },
};
