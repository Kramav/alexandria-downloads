// Dresses the private page and the error pages. It runs only in these pages, never in a website.
// Text of the page is changed nowhere: the facts go into attributes, and pages.css draws them.

// Error names of Firefox that mean: there is no connection to this site. The words say what each name stands for.
const NO_LINK = {
  dnsNotFound: "NO ADDRESS FOUND",
  connectionFailure: "CONNECTION REFUSED",
  netInterrupt: "CONNECTION BROKE OFF",
  netReset: "CONNECTION WAS CUT",
  netTimeout: "NO ANSWER IN TIME",
  netOffline: "FIREFOX IS OFFLINE",
  proxyConnectFailure: "PROXY REFUSED",
  proxyResolveFailure: "PROXY NOT FOUND",
};
const WORDS = {
  japanese: { private: "隠密", link: "通信不能", cert: "警告" },
  chinese: { private: "隐秘", link: "通信中断", cert: "警告" },
};

export class NervPageChild extends JSWindowActorChild {
  handleEvent() {
    const { sharedData } = Services.cpmm, doc = this.document;
    this.paint();
    this.changed = e => { if (e.changedKeys.includes("nerv")) this.paint(); };
    sharedData.addEventListener("change", this.changed);
    const u = this.contentWindow.windowUtils;
    u.loadSheetUsingURIString("chrome://nerv/content/pages.css", u.USER_SHEET);
    if (doc.documentURI.startsWith("about:privatebrowsing")) return;

    const facts = new URLSearchParams(doc.documentURI.replace(/^[^?]*\?/, "")), code = facts.get("e") || "";
    const rows = [];
    try {
      const site = new URL(facts.get("u"));
      if (site.host) rows.push("FILE      : " + site.host);
      rows.push("EXTENSION : " + site.protocol.replace(":", "").toUpperCase());
    } catch (_) {}
    if (Object.hasOwn(NO_LINK, code)) rows.push("EX_MODE   : " + NO_LINK[code]);
    const root = doc.documentElement;
    root.setAttribute("nerv-code", "CODE: " + code);
    root.setAttribute("nerv-rows", rows.join("\n"));
  }

  paint() {
    const look = Services.cpmm.sharedData.get("nerv"), doc = this.document;
    if (!look || !doc?.documentElement) return;
    const u = this.contentWindow.windowUtils, sheet = "data:text/css;charset=utf-8," + encodeURIComponent(look.css);
    if (this.colors) u.removeSheetUsingURIString(this.colors, u.USER_SHEET);
    u.loadSheetUsingURIString(sheet, u.USER_SHEET);
    this.colors = sheet;
    const words = WORDS[look.script], uri = doc.documentURI, code = new URLSearchParams(uri.replace(/^[^?]*\?/, "")).get("e");
    const word = uri.startsWith("about:privatebrowsing") ? words.private
      : uri.startsWith("about:certerror") || code === "nssBadCert" ? words.cert
      : Object.hasOwn(NO_LINK, code || "") ? words.link : "";
    doc.documentElement.setAttribute("nerv-word", word);
    // Only our own words come here, so they are safe in a style value.
    doc.documentElement.style.setProperty("--nerv-word", `"${word}"`);
    doc.documentElement.setAttribute("nerv-script", look.script);
    doc.documentElement.toggleAttribute("nerv-still", !look.motion);
  }

  didDestroy() {
    Services.cpmm.sharedData.removeEventListener("change", this.changed);
  }
}
