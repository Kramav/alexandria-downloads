.pragma library
// What the MAGI say while they check a password. Every line is a real fact, and each one answers the line before it.
// MELCHIOR (2) speaks for the password and its rules, BALTHASAR (0) remembers, CASPER (1) looks around.
// f: rules, user, by, since, tries, past, layout, caps, screens, held, before, now (from nerv-facts), room (lines that fit)
function span(ms) {
    var s = Math.max(0, Math.round(ms / 1000));
    return s < 60 ? s + " S" : s < 3600 ? Math.floor(s / 60) + " MIN" : s < 172800 ? Math.floor(s / 3600) + " H" : Math.floor(s / 86400) + " DAYS";
}
function clock(ms) { return new Date(ms).toTimeString().slice(0, 8) }
// Did somebody plug something in? -1: nobody knows.
function added(f) { return f.before && f.now ? f.now.usb.filter(function (d) { return f.before.usb.indexOf(d) < 0 }).length : -1 }
function argue(f) {
    var o = [], t = Date.now(), n = f.now, B = 0, C = 1, M = 2, fresh = added(f);
    function say(who, text, weight) { o.push([who, text, weight]) }      // weight 3 always stays, 0 leaves first
    say(M, "PASSWORD SENT", 3);
    say(C, "FROM " + f.user.toUpperCase().slice(0, 11), 2);
    say(M, "RULES: " + f.rules, 1);
    if (f.since) {
        say(B, "LOCKED " + span(t - f.since), 3);
        say(C, f.by, 1);
        say(B, "SINCE " + clock(f.since), 0);
    } else if (n) say(B, "STARTED " + span(n.up * 1000) + " AGO", 2);
    if (fresh >= 0) {
        say(C, f.before.usb.length + (f.before.usb.length === 1 ? " DEVICE BEFORE" : " DEVICES BEFORE"), 1);
        say(C, n.usb.length + (n.usb.length === 1 ? " DEVICE NOW" : " DEVICES NOW"), 1);
        say(C, fresh ? "NEW DEVICES: " + fresh : "NO NEW DEVICE", 2);
    }
    say(B, f.tries ? "WRONG TRIES: " + f.tries : "NO WRONG TRIES", 3);
    f.past.slice(-4).forEach(function (when, i) {
        say(B, "TRY " + (f.tries - Math.min(4, f.past.length) + i + 1) + " AT " + clock(when), 3);
        say(C, span(t - when) + " AGO", 2);
    });
    if (f.tries) {      // a simple reason would be the keyboard
        if (f.layout) say(C, "KEYS: " + f.layout.toUpperCase().slice(0, 10), 1);
        say(C, "CAPS LOCK: " + (f.caps ? "ON" : "OFF"), 2);
    }
    say(C, f.screens + (f.screens === 1 ? " SCREEN" : " SCREENS"), 1);
    if (f.held !== undefined) say(C, f.held ? "SCREEN HELD" : "NOT HELD YET", 1);
    if (n) {
        say(M, "PROCESSOR " + Math.round(n.cpu * 100) + "%", 0);
        say(B, "MEMORY " + Math.round(n.mem * 100) + "%", 0);
        if (n.heat !== null) say(C, "HEAT " + Math.round(n.heat) + " °C", 0);
        if (n.battery !== null) say(C, "BATTERY " + n.battery + "%", 0);
        if (f.since) say(B, "AWAKE " + span(n.up * 1000), 0);
    }
    say(C, fresh > 0 ? "I DOUBT: A DEVICE" : "NO DOUBT", 3);
    say(B, f.tries ? "I DOUBT: THE TRIES" : "NO DOUBT", 3);
    say(M, "PASSWORD DECIDES", 3);
    for (var w = 0; w < 3; w++) for (var i = o.length - 1; i >= 0 && o.length > f.room; i--) if (o[i][2] === w) o.splice(i, 1);
    return { reel: o.map(function (l) { return [l[0], l[1]] }) };
}
// How the vote goes. "good" is the answer that PAM has already given: this function only draws it, and nothing here can change it.
//   who: the one that stands against the others, or -1. turn: it is right and turns the other two; else the other two turn it.
//   lines: [second, block that speaks, text, block that hears it]. flips: the seconds at which somebody changes. end: all three agree.
// right, wrong: one time in so many without a reason, or null. short: nobody was away for long. dice: two numbers from 0 to 1.
function vote(f, good, right, wrong, short, dice) {
    var B = 0, C = 1, M = 2, device = added(f), away = f.since ? span(Date.now() - f.since) : "", none = { who: -1, turn: false, lines: [], flips: [], end: 1.8 };
    var truth = good ? "PASSWORD IS RIGHT" : "PASSWORD IS WRONG", tries = f.tries >= (short ? 2 : 1);
    function alone() { return { who: M, turn: true, lines: [[2.4, M, truth, B], [4.6, M, "ONLY THIS COUNTS", C]], flips: [4, 5.8], end: 7.4 } }
    if (good) {
        if (device > 0 && tries) return alone();
        if (device > 0) return { who: C, turn: false, lines: [[2.2, C, "NEW DEVICES: " + device, C], [2.9, M, truth, C], [3.7, B, f.tries ? "WRONG TRIES: " + f.tries : "NO WRONG TRIES", C], [4.4, C, "DOUBT WITHDRAWN", C]], flips: [5], end: 6.6 };
        if (tries) return { who: B, turn: false, lines: [[2.2, B, "WRONG TRIES: " + f.tries, B], [2.9, M, truth, B], [3.7, C, device === 0 ? "NO NEW DEVICE" : "SAME SCREENS", B], [4.4, B, "DOUBT WITHDRAWN", B]], flips: [5], end: 6.6 };
        if (short || !right || dice[0] >= 1 / right || !away) return none;
        return { who: B, turn: false, lines: [[2.2, B, "AWAY FOR " + away, B], [2.9, M, truth, B], [3.7, C, device === 0 ? "NO NEW DEVICE" : f.by, B], [4.4, B, "DOUBT WITHDRAWN", B]], flips: [5], end: 6.6 };
    }
    if (short || !wrong || dice[0] >= 1 / wrong || device > 0) return none;
    if (!f.tries && dice[1] < 0.5) return alone();
    if (device !== 0) return none;             // CASPER says yes only when it has really looked
    return { who: C, turn: false, lines: [[2.2, C, "NO NEW DEVICE", C], [2.9, M, truth, C], [3.7, B, "WRONG TRIES: " + (f.tries + 1), C], [4.4, C, "DOUBT ACCEPTED", C]], flips: [5], end: 6.6 };
}
