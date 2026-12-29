.pragma library
// What the MAGI say while they check a password. Every line is a real fact, and each one answers the line before it.
// MELCHIOR (2) speaks for the password and its rules, BALTHASAR (0) remembers, CASPER (1) looks around.
// f: rules, user, by, since, tries, past, layout, caps, screens, held, before, now (from nerv-facts), room (lines that fit)
function span(ms) {
    var s = Math.max(0, Math.round(ms / 1000));
    return s < 60 ? s + " S" : s < 3600 ? Math.floor(s / 60) + " MIN" : s < 172800 ? Math.floor(s / 3600) + " H" : Math.floor(s / 86400) + " DAYS";
}
function clock(ms) { return new Date(ms).toTimeString().slice(0, 8) }
function argue(f) {
    var o = [], t = Date.now(), n = f.now, B = 0, C = 1, M = 2;
    function say(who, text, weight) { o.push([who, text, weight]) }      // weight 3 always stays, 0 leaves first
    say(M, "PASSWORD SENT", 3);
    say(C, "FROM " + f.user.toUpperCase(), 2);
    say(M, "RULES: " + f.rules, 1);
    if (f.since) {
        say(B, "LOCKED FOR " + span(t - f.since), 3);
        say(C, f.by, 1);
        say(B, "SINCE " + clock(f.since), 0);
    } else if (n) say(B, "STARTED " + span(n.up * 1000) + " AGO", 2);
    // Did somebody plug something in?
    var added = f.before && n ? n.usb.filter(function (d) { return f.before.usb.indexOf(d) < 0 }).length : 0;
    if (f.before && n) {
        say(B, "DEVICES BEFORE: " + f.before.usb.length, 1);
        say(C, "DEVICES NOW: " + n.usb.length, 1);
        say(C, added ? "NEW DEVICES: " + added : "NO NEW DEVICE", 2);
    }
    // Did somebody try before?
    say(M, "ANY WRONG TRIES?", 0);
    say(B, "WRONG TRIES: " + f.tries, 3);
    if (f.tries) {
        f.past.slice(-4).forEach(function (when, i) {
            say(B, "TRY " + (f.tries - Math.min(4, f.past.length) + i + 1) + " AT " + clock(when), 3);
            say(M, "REFUSED", 1);
            say(C, span(t - when) + " AGO", 2);
        });
        // A simple reason would be the keyboard.
        if (f.layout) say(C, "KEYS: " + f.layout.toUpperCase(), 1);
        say(C, "CAPS LOCK: " + (f.caps ? "ON" : "OFF"), 2);
    }
    say(C, "SCREENS: " + f.screens, 1);
    if (f.held !== undefined) say(C, f.held ? "SCREEN HELD" : "NOT HELD YET", 1);
    if (n) {
        say(M, "PROCESSOR " + Math.round(n.cpu * 100) + "%", 0);
        say(B, "MEMORY " + Math.round(n.mem * 100) + "%", 0);
        if (n.heat !== null) say(C, "HEAT " + Math.round(n.heat) + " °C", 0);
        if (n.battery !== null) say(C, "BATTERY " + n.battery + "%", 0);
        if (f.since) say(B, "AWAKE " + span(n.up * 1000), 0);
    }
    // The end of the debate follows from the facts above.
    say(C, added ? "I DOUBT: A DEVICE" : "NO DOUBT", 3);
    say(B, f.tries ? "I DOUBT: THE TRIES" : "NO DOUBT", 3);
    say(M, "THE PASSWORD DECIDES", 3);
    for (var w = 0; w < 3; w++) for (var i = o.length - 1; i >= 0 && o.length > f.room; i--) if (o[i][2] === w) o.splice(i, 1);
    // A block that doubts answers last. Without doubt, the password has the last word.
    var order = [C, B].filter(function (b) { return b === C ? !added : !f.tries }).concat([M], [C, B].filter(function (b) { return b === C ? added : f.tries }));
    return { reel: o.map(function (l) { return [l[0], l[1]] }), order: order };
}
