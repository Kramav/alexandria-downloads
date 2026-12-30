// The NERV style of Firefox. loader.cfg starts this once, before the first window.
// It changes only what you see: no file of your profile is written, and no website is touched.
"use strict";

const { NervLook } = ChromeUtils.importESModule("chrome://nerv/content/NervLook.sys.mjs");
const START = "chrome://nerv/content/start.html";

// A start value, not a lock: your own home page in the Firefox settings wins.
Services.prefs.getDefaultBranch("").setStringPref("browser.startup.homepage", START);

// Runs one step. A fault in it is written to the console of Firefox and stops nothing else.
function step(work) {
  try { return work(); } catch (e) { Cu.reportError(e); }
}

function dress(win) {
  if (win.document.documentElement.getAttribute("windowtype") !== "navigator:browser") return;
  step(() => NervLook.window(win));
  // "Blank page" for new tabs in the Firefox settings stays blank.
  step(() => {
    if (!win.AboutNewTab.newTabURLOverridden && Services.prefs.getBoolPref("browser.newtabpage.enabled", true)) win.AboutNewTab.newTabURL = START;
  });
  step(() => ChromeUtils.importESModule("chrome://nerv/content/NervTabs.sys.mjs").addTabList(win));
  step(() => {
    if (ChromeUtils.importESModule("chrome://nerv/content/options.sys.mjs").WATCH) win.nervWatch = ChromeUtils.importESModule("chrome://nerv/content/NervWatch.sys.mjs").addWatch(win);
  });
}

const watch = {
  observe(win, topic) {
    if (topic === "domwindowopened") {
      win.addEventListener("DOMContentLoaded", () => step(() => dress(win)), { once: true });
    } else {
      step(() => NervLook.refresh());
    }
  },
};
for (const topic of ["domwindowopened", "look-and-feel-changed"]) Services.obs.addObserver(watch, topic);

// The private page and the error pages stay the pages of Firefox. A helper gives them our style sheet.
ChromeUtils.registerWindowActor("NervPage", {
  child: { esModuleURI: "chrome://nerv/content/NervPageChild.sys.mjs", events: { DOMDocElementInserted: {} } },
  matches: ["about:neterror?*", "about:certerror?*", "about:privatebrowsing*"],
  allFrames: false,
  // An error page lives in the closed-off process of its website. This helper has no way back: it reads colors and draws.
  safeForUntrustedWebProcess: true,
});
step(() => NervLook.refresh());
