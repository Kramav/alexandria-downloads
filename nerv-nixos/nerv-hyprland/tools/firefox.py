# Firefox in the NERV style: all screens, real keys and mouse, a live change of the look, and broken style files on purpose.
def js(code):
    return json.loads(machine.succeed(user("python3 /etc/drive-firefox.py " + shlex.quote(code)), timeout=40))

def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + (f": {seen}" if seen != "" else ""))
    if not good:
        faults.append(what)

def until(code, test, timeout=15):
    end = time.time() + timeout
    while True:
        v = js(code)
        if test(v) or time.time() > end:
            return v
        time.sleep(0.4)

def firefox(profile, more=""):
    """Start Firefox with a new profile, and wait for its window."""
    machine.succeed(user(f"mkdir -p /home/alice/{profile}"))
    prefs = 'user_pref("datareporting.policy.dataSubmissionEnabled",false);user_pref("browser.aboutwelcome.enabled",false);user_pref("dom.security.https_first",false);' + more
    machine.succeed(user(f"echo {shlex.quote(prefs)} > /home/alice/{profile}/user.js"))
    machine.execute(user(f"MOZ_REMOTE_ALLOW_SYSTEM_ACCESS=1 setsid firefox --marionette --profile /home/alice/{profile} >/tmp/{profile}.log 2>&1 &"))
    machine.wait_until_succeeds("ss -ltn | grep -q 127.0.0.1:2828", timeout=60)
    machine.sleep(5)

def stop():
    machine.execute("pkill -u alice -f '[f]irefox.*marionette'")
    machine.wait_until_fails("ss -ltn | grep -q 127.0.0.1:2828", timeout=30)
    machine.sleep(1)

HERE = "return gBrowser.currentURI.spec"
PAGE = "const d = gBrowser.selectedBrowser.contentDocument; "
open_tab = lambda url: js(f"gBrowser.selectedTab = gBrowser.addTrustedTab('{url}'); await new Promise(r => win.setTimeout(r, 1500)); return 1")
LINE = "return win.getComputedStyle(document.documentElement).getPropertyValue('--n-line').trim()"

faults = []
machine.wait_for_unit("greetd.service")
sign_in()
machine.execute(user("setsid python3 /etc/drive-firefox.py sites >/dev/null 2>&1 &"))

# --- 1. The window and the start page ---
firefox("one")
machine.screenshot("firefox-first")
check("the first page is our start page", js(HERE) == "chrome://nerv/content/start.html")
row = js("const r = i => document.getElementById(i).getBoundingClientRect(), a = r('TabsToolbar'), b = r('nav-bar'), t = r('navigator-toolbox'); return [a.y, b.y, a.right, b.x, t.height, r('urlbar').width]")
check("tabs and address stand in one row", row[0] == row[1] and row[2] <= row[3] + 1 and row[4] < 45 and row[5] > 200, row)
for url in ("http://mail.example.com/Mail", "http://code.example.org/Code", "http://wiki.example.net/Window_rules", "http://wiki.example.net/Layers"):
    open_tab(url)
machine.screenshot("firefox-site")
site = js("""return await win.SpecialPowers?.spawn?.(gBrowser.selectedBrowser, [], () => 1) ?? await new Promise(done => {
  const mm = gBrowser.selectedBrowser.messageManager;
  mm.addMessageListener('t:look', m => done(m.data));
  mm.loadFrameScript('data:,' + encodeURIComponent("let c=content.getComputedStyle(content.document.documentElement);sendAsyncMessage('t:look',[c.getPropertyValue('--n-line'),content.document.documentElement.getAttributeNames().join(),content.getComputedStyle(content.document.body).fontSize])"), false); })""")
check("a website gets nothing from us", site == ["", "", "20px"], site)

js("gBrowser.removeTab(gBrowser.tabs[1]); return 1")
machine.send_key("ctrl-t")
machine.sleep(3)
page = js(PAGE + "return [d.querySelectorAll('.site:not(.none)').length, d.querySelector('#rows span')?.textContent, d.getElementById('clock').textContent, gURLBar.value]")
check("a new tab shows three sites, the closed tab and an empty address", page[0] == 3 and page[1] == "Mail" and re.fullmatch(r"\d\d:\d\d", page[2]) and page[3] == "", page)
machine.screenshot("firefox-start")
machine.send_chars("rules")
hits = until(PAGE + "return [d.getElementById('words').value, ...[...d.querySelectorAll('#rows span')].map(e => e.textContent)]", lambda v: len(v) > 1)
check("typing fills the field and finds the page in the history", hits == ["rules", "Window rules"], hits)
machine.screenshot("firefox-typed")
machine.send_key("down"); machine.send_key("ret")
check("arrow and Enter open it", "Window_rules" in until(HERE, lambda v: "Window_rules" in v))
machine.send_key("ctrl-t"); machine.sleep(2)
first = js(PAGE + "return d.querySelector('.site b').textContent")
machine.send_key("1")
check("the key 1 opens the first site", until(HERE, lambda v: first.lower() in v and v.startswith("http")).startswith(f"http://{first.lower()}."), first)
machine.send_key("ctrl-t"); machine.sleep(2)
machine.send_chars("mail.example.com/Typed\n")
check("an address opens", until(HERE, lambda v: "Typed" in v) == "http://mail.example.com/Typed")

# --- 2. The tab list ---
SHOWN = "const l = document.getElementById('nerv-tabs'), r = l.getBoundingClientRect(); return [l.hasAttribute('open'), Math.round(r.x), l.querySelectorAll('.nerv-tab').length, gBrowser.visibleTabs.length]"
# The test interface takes the keyboard, and then the list closes. So this window notes for itself what it shows.
js("const l = document.getElementById('nerv-tabs'); win.seen = []; new win.MutationObserver(() => win.setTimeout(() => { if (l.hasAttribute('open')) win.seen.push([Math.round(l.getBoundingClientRect().x), l.querySelectorAll('.nerv-tab').length, gBrowser.visibleTabs.length]); }, 700)).observe(l, { attributes: true, attributeFilter: ['open'] }); return 1")
machine.send_key("f4"); machine.sleep(2)
machine.screenshot("firefox-tabs")
seen = js("return win.seen")
check("F4 opens the tab list", len(seen) == 1 and seen[0][0] == 0 and seen[0][1] == seen[0][2] > 3, seen)
machine.send_key("f4"); machine.sleep(1)
machine.send_key("up"); machine.send_key("ret"); machine.sleep(1)
check("arrow and Enter change the tab", not js(SHOWN)[0] and "Typed" not in js(HERE), js(HERE))
n = js("return gBrowser.visibleTabs.length")
machine.send_key("f4"); machine.sleep(1); machine.send_key("delete"); machine.sleep(1); machine.send_key("esc"); machine.sleep(1)
check("Delete closes a tab, Esc closes the list", js("return gBrowser.visibleTabs.length") == n - 1 and not js(SHOWN)[0])
x, y, w, h = json.loads(machine.succeed(user("hyprctl -j activewindow | python3 -c 'import json,sys; d=json.load(sys.stdin); print(json.dumps(d[\"at\"]+d[\"size\"]))'")))
def push(dx, dy=0):
    """Move the real mouse of the machine by small steps, as a hand does."""
    for _ in range(12):
        machine.send_monitor_command(f"mouse_move {dx} {dy}")
        time.sleep(0.03)
def middle():
    machine.succeed(user(f"hyprctl dispatch 'hl.dsp.cursor.move({{ x = {x + w // 2}, y = {y + h // 2} }})'")); push(3); machine.sleep(1)
mice = machine.send_monitor_command("info mice")
print("MICE", mice)
machine.send_monitor_command("mouse_set " + re.search(r"Mouse #(\d+): QEMU Virtio Mouse", mice)[1])
middle(); print("CURSOR", machine.succeed(user("hyprctl cursorpos")).strip())
js("win.seen = []; return 1")
push(-150); machine.sleep(2); print("CURSOR", machine.succeed(user("hyprctl cursorpos")).strip())
machine.screenshot("firefox-edge")
check("the mouse pushed to the left edge of the screen opens the list", js("return win.seen.length") == 1 and js(SHOWN)[0], js("return win.seen"))
push(100); machine.sleep(2)
check("the mouse away from it closes the list", not js(SHOWN)[0])
# Two windows side by side: the mouse only passes from the right one to the left one.
machine.execute(user("setsid kitty >/dev/null 2>&1 &")); machine.sleep(4)
left = json.loads(machine.succeed(user("hyprctl -j clients")))
fox = [c for c in left if "irefox" in c["class"]][0]
if fox["at"][0] < 100:
    machine.send_key("meta_l-shift-left"); machine.sleep(2)      # the new terminal goes to the left
    fox = [c for c in json.loads(machine.succeed(user("hyprctl -j clients"))) if "irefox" in c["class"]][0]
print("FIREFOX STANDS AT", fox["at"])
if fox["at"][0] > 100:
    js("win.seen = []; return 1")
    machine.succeed(user(f"hyprctl dispatch 'hl.dsp.cursor.move({{ x = {fox['at'][0] + 200}, y = 500 }})'")); push(-30); machine.sleep(2)
    check("the mouse that passes to the next window opens nothing", js("return win.seen.length") == 0, js("return win.seen"))
else:
    check("Firefox stands on the right for the next check", False, fox["at"])
machine.screenshot("firefox-half")
machine.succeed("pkill -u alice kitty"); machine.sleep(2)

# --- 3. Error pages and the private window ---
open_tab("http://nothere.invalid/"); machine.sleep(1)
machine.screenshot("firefox-nolink")
FACTS = """return await new Promise(done => { const mm = gBrowser.selectedBrowser.messageManager; mm.addMessageListener('t:facts', m => done(m.data));
  mm.loadFrameScript('data:,' + encodeURIComponent("{let r=content.document.documentElement;sendAsyncMessage('t:facts',['nerv-code','nerv-rows','nerv-word'].map(a=>r.getAttribute(a)).concat(content.getComputedStyle(r).backgroundColor))}"), false); })"""
bad = js(FACTS)
check("no connection: the real error name", bad[0] == "CODE: dnsNotFound" and "nothere.invalid" in bad[1] and "NO ADDRESS FOUND" in bad[1] and bad[2] == "通信不能" and bad[3] == "rgb(0, 0, 0)", bad)
open_tab("https://mail.example.com/"); machine.sleep(1)
machine.screenshot("firefox-certificate")
bad = js(FACTS)
check("a wrong certificate is a warning, not a lost connection", bad[0] == "CODE: nssBadCert" and bad[2] == "警告", bad)
machine.send_key("ctrl-shift-p"); machine.sleep(4)
check("the private window has another color", js(LINE) == "var(--n-info)" or js(LINE) == "#5fc4dc", js(LINE))
bad = js(FACTS)
check("the private page is ours", bad[2] == "隠密", bad)
machine.screenshot("firefox-private")
machine.send_key("ctrl-t"); machine.sleep(3)
check("a new private tab has no start page with your history", js(HERE) == "about:privatebrowsing", js(HERE))
js("win.close(); return 1"); machine.sleep(2)

# --- 4. A live change of the look, without a restart of Firefox ---
machine.send_key("ctrl-t"); machine.sleep(2)
before = js(LINE)
machine.succeed(user("nerv-ctl look amber"))
after = until(LINE, lambda v: v != before)
start = js(PAGE + "return d.defaultView.getComputedStyle(d.documentElement).getPropertyValue('--n-line').trim()")
check("nerv-ctl look amber reaches an open Firefox and its start page", before == "#ff7a00" and after == start == "#e88a12", [before, after, start])
machine.screenshot("firefox-amber")
machine.succeed(user("nerv-ctl script chinese"))
open_tab("http://nothere.invalid/"); machine.sleep(1)
js("win.dispatchEvent(new win.Event('activate')); return 1"); machine.sleep(1)
check("Chinese words on the error page", js(FACTS)[2] == "通信中断", js(FACTS)[2])
machine.screenshot("firefox-chinese")
machine.succeed(user("nerv-ctl reset"))
time_used = json.loads(machine.succeed(user("""python3 -c '
import glob, json, time
def used():
    t = 0
    for p in glob.glob("/proc/[0-9]*/stat"):
        try: s = open(p).read()
        except OSError: continue
        if "firefox" in s or "Web Content" in s or "Isolated" in s or "Privileged" in s: f = s.rsplit(")", 1)[1].split(); t += int(f[11]) + int(f[12])
    return t
a = used(); time.sleep(15); print(json.dumps((used() - a) / 15))'""")))
print(f"QUIET FIREFOX: {time_used:.1f}% of one core")
stop()
check("nothing of ours is written into the settings of Firefox", machine.succeed("grep -ci nerv /home/alice/one/prefs.js || true").strip() == "0")

# --- 5. Your own home page wins ---
firefox("two", 'user_pref("browser.startup.homepage","http://code.example.org/Mine");')
check("your own home page wins", js(HERE) == "http://code.example.org/Mine", js(HERE))
stop()

# --- 6. Broken style files: Firefox must open and work, only without the style ---
FINE = "gBrowser.selectedTab = gBrowser.addTrustedTab('http://mail.example.com/Mail'); await new Promise(r => win.setTimeout(r, 2500)); return [gBrowser.contentTitle, Math.round(document.getElementById('urlbar').getBoundingClientRect().width) > 100]"
machine.succeed("real=$(readlink -f /etc/nerv-firefox); echo $real > /tmp/real; rm /etc/nerv-firefox; cp -rL $real /etc/nerv-firefox; chmod -R u+w /etc/nerv-firefox")
for name, damage in {
    "code": "echo 'this is not JavaScript {' > /etc/nerv-firefox/nerv.js",
    "colors": "echo 'export const NervLook = null;' > /etc/nerv-firefox/NervLook.sys.mjs",
    "tablist": "echo 'export function addTabList() { throw new Error(\"broken\"); }' > /etc/nerv-firefox/NervTabs.sys.mjs",
    "sheet": "head -c 400 /dev/urandom > /etc/nerv-firefox/window.css",
    "gone": "rm -r /etc/nerv-firefox",
}.items():
    machine.succeed("rm -rf /etc/nerv-firefox; cp -rL $(cat /tmp/real) /etc/nerv-firefox; chmod -R u+w /etc/nerv-firefox; " + damage)
    firefox("broken-" + name)
    good = js(FINE)
    check(f"broken {name}: Firefox opens and shows a website", good == ["Mail", True], good)
    machine.screenshot("firefox-broken-" + name)
    if name == "sheet":
        check("broken sheet: nothing of the tab list stays on the page", js("return !document.getElementById('nerv-tabs')"))
    stop()
assert not faults, faults
print("all Firefox checks passed")
