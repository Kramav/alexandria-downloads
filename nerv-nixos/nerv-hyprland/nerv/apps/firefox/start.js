// The start page. Everything on it is real: your clock, your closed tabs, your most visited sites. Nothing is stored or sent.
"use strict";
const { NervLook } = ChromeUtils.importESModule("chrome://nerv/content/NervLook.sys.mjs");
const $ = id => document.getElementById(id);
const win = window.browsingContext.topChromeWindow;
const words = $("words");
// One part that fails, for example after an update of Firefox, leaves the others in place.
const step = async work => { try { return await work(); } catch (e) { console.error(e); } };
let sites = [], rows = [], at = -1, asked = 0;

function look() {
  NervLook.paint(window);
  document.documentElement.classList.toggle("still", !NervLook.now.motion);
}

function clock() {
  const now = new Date(), two = n => String(n).padStart(2, "0");
  $("clock").textContent = `${two(now.getHours())}:${two(now.getMinutes())}`;
  $("date").textContent = now.toLocaleDateString("en-GB", { weekday: "long", day: "numeric", month: "long" }).replace(",", "").toUpperCase();
  setTimeout(clock, 60000 - now % 60000 + 20);
}

// "mail.example.com" is MAIL, "www.example.com" is EXAMPLE. The full name stands below the sites.
function short(host) {
  let base = host;
  try { base = Services.eTLD.getBaseDomainFromHost(host); } catch (_) {}
  const front = host.slice(0, -base.length - 1).split(".")[0];
  return (front.length > 3 ? front : base.split(".")[0]).toUpperCase();
}

async function ownSites() {
  let mine = [];
  try { mine = await (await fetch("chrome://nerv/content/sites.json")).json(); } catch (_) {}
  if (mine.length) return mine.slice(0, 7).map(s => ({ name: s.name.toUpperCase(), url: s.url }));
  const db = await win.PlacesUtils.promiseDBConnection();
  // One line for each host: its most visited page counts for the order, and the site opens at its front page.
  const found = await db.execute(`SELECT o.prefix AS prefix, o.host AS host FROM moz_origins o
    WHERE o.prefix IN ('https://', 'http://') AND EXISTS (SELECT 1 FROM moz_places p WHERE p.origin_id = o.id AND p.visit_count > 0 AND p.hidden = 0)
    ORDER BY o.frecency DESC LIMIT 7`);
  return found.map(r => ({ name: short(r.getResultByName("host").replace(/:\d+$/, "")), url: r.getResultByName("prefix") + r.getResultByName("host") + "/" }));
}

function go(url) {
  if (url) win.openTrustedLinkIn(url, "current");
}

function plate(site, i) {
  // One in the middle, six around it.
  const ring = [[0, 0], [0, -1], [1, -.5], [1, .5], [0, 1], [-1, .5], [-1, -.5]][i];
  const e = document.createElement("button"), name = document.createElement("b"), no = document.createElement("i");
  e.className = site ? "site" : "site none";
  e.tabIndex = site ? 0 : -1;
  e.style.left = `calc(${ring[0] * 185} * var(--u))`;
  e.style.top = `calc(${ring[1] * 214} * var(--u))`;
  e.style.animationDelay = i * 70 + "ms";
  if (site) {
    name.textContent = site.name;
    no.textContent = i + 1;
    e.append(name, no);
    e.addEventListener("click", () => go(site.url));
    for (const on of ["mouseenter", "focus"]) e.addEventListener(on, () => note(site.url.replace(/^https?:\/\/|\/$/g, "")));
    for (const off of ["mouseleave", "blur"]) e.addEventListener(off, () => note());
  }
  return e;
}

function note(text) {
  $("note").textContent = text || (sites.length ? "Press the number of a site." : "The sites that you visit most appear here.");
}

function draw() {
  $("rows").replaceChildren(...rows.map((r, i) => {
    const e = document.createElement("li"), name = document.createElement("span"), side = document.createElement("small");
    name.textContent = r.name;
    side.textContent = r.side;
    e.className = i === at ? "on" : "";
    e.append(name, side);
    e.addEventListener("click", r.open);
    return e;
  }));
}

function closed() {
  const two = n => String(n).padStart(2, "0"), today = new Date().toDateString();
  $("what").textContent = "LAST CLOSED";
  at = -1;
  rows = win.SessionStore.getClosedTabData(win).slice(0, 5).map(t => {
    const d = new Date(t.closedAt), url = t.state.entries.at(-1)?.url || "";
    return {
      name: t.title || url,
      side: d.toDateString() === today ? `${two(d.getHours())}:${two(d.getMinutes())}` : `${d.getDate()} ${d.toLocaleDateString("en-GB", { month: "short" }).toUpperCase()}`,
      open: () => go(url),
    };
  }).filter(r => r.name);
  if (!rows.length) $("what").textContent = "";
  draw();
}

// While you type: pages from your own history. Nothing leaves the computer before Enter.
async function search() {
  const text = words.value.trim(), mine = ++asked;
  if (!text) return closed();
  const db = await win.PlacesUtils.promiseDBConnection();
  const parts = text.toLowerCase().split(/\s+/).slice(0, 6), bind = Object.fromEntries(parts.map((p, i) => ["w" + i, p]));
  const found = await db.execute(`SELECT url, title FROM moz_places WHERE hidden = 0 AND visit_count > 0 AND substr(url, 1, 4) = 'http' AND ` +
    parts.map((_, i) => `(instr(lower(url), :w${i}) OR instr(lower(title), :w${i}))`).join(" AND ") + " ORDER BY frecency DESC LIMIT 5", bind);
  if (mine !== asked) return;
  at = -1;
  rows = found.map(r => {
    const url = r.getResultByName("url");
    return { name: r.getResultByName("title") || url, side: new URL(url).host.replace(/^www\./, ""), open: () => go(url) };
  });
  $("what").textContent = rows.length ? "FROM YOUR HISTORY" : "";
  draw();
}

function keys(e) {
  if (e.ctrlKey || e.altKey || e.metaKey || e.isComposing) return;
  const typing = document.activeElement === words;
  if (e.key === "ArrowDown" || e.key === "ArrowUp") {
    if (!rows.length) return;
    at = (at + (e.key === "ArrowDown" ? 1 : at < 0 ? 0 : -1) + rows.length) % rows.length;
    draw();
  } else if (e.key === "Enter" && at >= 0) {
    rows[at].open();
  } else if (e.key === "Enter" && typing && words.value.trim()) {
    // The same rule as in the address row: an address opens, anything else is searched with your search engine.
    win.gBrowser.fixupAndLoadURIString(words.value.trim(), { triggeringPrincipal: Services.scriptSecurityManager.getSystemPrincipal() });
  } else if (e.key === "Escape") {
    words.value = "";
    words.blur();
    closed();
  } else if (!typing && /^[1-7]$/.test(e.key)) {
    if (sites[e.key - 1]) go(sites[e.key - 1].url);
  } else if (!typing && e.key.length === 1 && e.key !== " ") {
    words.focus();          // the letter itself then arrives in the field
    return;
  } else return;
  e.preventDefault();
}

async function start() {
  // A private window has the private page of Firefox, in our style.
  if (win.PrivateBrowsingUtils.isWindowPrivate(win)) return location.replace("about:privatebrowsing");
  NervLook.refresh();
  look();
  const seen = { observe: look };
  Services.obs.addObserver(seen, "nerv-look");
  addEventListener("unload", () => Services.obs.removeObserver(seen, "nerv-look"));
  clock();
  step(closed);
  words.addEventListener("input", () => step(search));
  addEventListener("keydown", keys);
  // Firefox puts the cursor into the address row of a new tab. As long as nothing is typed there, the page takes it: the numbers work at once.
  if (win.gBrowser.selectedBrowser === window.browsingContext.top.embedderElement && !win.gURLBar.value) win.gBrowser.selectedBrowser.focus();
  sites = await step(ownSites) || [];
  $("sites").replaceChildren(...[0, 1, 2, 3, 4, 5, 6].map(i => plate(sites[i], i)));
  note();
}
start();
