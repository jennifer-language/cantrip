#!/bin/sh
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
#
# Run the slideshow's start options in a real browser: headless Chromium (or
# Chrome) loads a built deck with a probe script appended, which reads the
# notes panel and the current slide, presses s, and reads them again. Covers
# the front-matter default, ?notes=0 / ?notes=1, the #<slide> hash, the
# narrow-window rule, the s key, shift+s moving the panel to the top, the
# left, the right and back, --notes-place and ?notes-place= choosing where it
# starts, the panel's height (as tall as the longest
# notes, capped at 30% of the window, with the deck ending above it), and the
# mode: ?mode= and the m key, which must repaint the slide; and touch: a swipe
# or a tap on the right or left third turns the slide, a pinch does not; and
# the touch bar, shown only for a coarse pointer that cannot hover, whose
# buttons open and close the overview and the notes and switch the mode, and
# which fades out after a few seconds and comes back with a tap in the middle;
# the black screen (b, .) and the talk clock, and a reload keeping what the
# viewer changed;
# the presenter window, in step with the slides in both directions, over a
# reload of the slides and up to the last slide, also without notes;
# and lists whose items appear one at a time, in one window and in two;
# and Escape, which closes an overlay first and then goes back to the page the
# slideshow was opened from; and MathML, which must run no script.
#
# Skips (exit 0) when no Chromium is installed. Set JENNIFER and CHROMIUM to
# pick the interpreter and the browser.

set -eu

JENNIFER="${JENNIFER:-jennifer}"
cd "$(dirname "$0")/.."

browser="${CHROMIUM:-}"
if [ -z "$browser" ]; then
    for b in chromium chromium-browser google-chrome google-chrome-stable; do
        if command -v "$b" >/dev/null 2>&1; then
            browser="$b"
            break
        fi
    done
fi
if [ -z "$browser" ]; then
    echo "browser check: no Chromium found, skipped"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cat > "$work/deck.md" <<'EOF'
---
title: Start options
notes: open
slide: 2
---

# One

<!-- notes: first -->

---

## Two

<!-- notes: second -->

---

## Three

<!-- notes: third -->
EOF
"$JENNIFER" run bin/cantrip html "$work/deck.md" --out "$work/deck.html" >/dev/null

# Notes longer than the cap: the panel stops at 30% of the window and scrolls.
{
    printf -- '---\ntitle: Long notes\nnotes: open\n---\n\n# Long\n\n<!-- notes:\n'
    i=0
    while [ "$i" -lt 60 ]; do
        printf 'Paragraph %s of the notes.\n\n' "$i"
        i=$((i + 1))
    done
    printf -- '-->\n'
} > "$work/long.md"
"$JENNIFER" run bin/cantrip html "$work/long.md" --out "$work/long.html" >/dev/null

# A slide taller than its area (a long table): the script shrinks its content
# to fit and leaves the short slide and the slide number alone.
{
    printf -- '---\ntitle: Fit\n---\n\n# Short\n\n---\n\n## A long table\n\n| Row | Text |\n| --- | --- |\n'
    i=0
    while [ "$i" -lt 10 ]; do
        printf '| %s | some text in a cell |\n' "$i"
        i=$((i + 1))
    done
} > "$work/fit.md"
"$JENNIFER" run bin/cantrip html "$work/fit.md" --out "$work/fit-deck.html" >/dev/null
# The probe: "<short slide> <long slide> <long slide after> <slide number>".
cat > "$work/fit.js" <<'EOF2'
<script>
window.addEventListener("load", function () {
    setTimeout(function () {
        var all = document.querySelectorAll("body > #cantrip-deck > .cantrip-slide");
        var long = all[1];
        var r = [
            all[0].dataset.fit ? "shrunk" : "untouched",
            long.dataset.fit && Number(long.dataset.fit) < 1 ? "shrunk" : "untouched",
            long.scrollHeight <= long.clientHeight + 1 ? "fits" : "overflows",
            long.querySelector(":scope > .cantrip-slide-number").style.zoom === "" ? "number-kept" : "number-zoomed"
        ];
        var o = document.createElement("output");
        o.id = "probe";
        o.textContent = r.join(" ");
        document.body.appendChild(o);
    }, 300);
});
</script>
EOF2
awk -v probe="$work/fit.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/fit-deck.html" > "$work/fit.html"

# The probe: "<notes at load> <notes after s> <deck space after s> <slide>
# <panel at load> <panel after s> <mode at load> <mode after m>". A panel is "none" when closed with the deck
# at full height, "fitted" when shorter than the cap with the deck ending at its
# top, "capped" when at 30% of the window, and "stale" otherwise.
probe='<script>
window.addEventListener("load", function () {
    var n = document.querySelector("body > #cantrip-notes");
    var d = document.querySelector("body > #cantrip-deck");
    var all = Array.prototype.slice.call(d.querySelectorAll(":scope > .cantrip-slide"));
    function panel() {
        if (n.hidden) { return d.style.bottom === "" ? "none" : "stale"; }
        var h = n.offsetHeight;
        var cap = window.innerHeight * 0.3;
        if (d.style.bottom !== h + "px") { return "stale"; }
        if (Math.abs(h - cap) <= 1) { return "capped"; }
        return h < cap ? "fitted" : "stale";
    }
    var r = [n.hidden ? "closed" : "open"];
    var before = panel();
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "s" }));
    r.push(n.hidden ? "closed" : "open");
    r.push(d.classList.contains("cantrip-notes-open") ? "reserved" : "full");
    r.push(String(all.indexOf(d.querySelector(":scope > .cantrip-current")) + 1));
    r.push(before);
    r.push(panel());
    var cur = d.querySelector(":scope > .cantrip-current");
    var bg = getComputedStyle(cur).backgroundColor;
    r.push(document.documentElement.dataset.mode);
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "m" }));
    var repainted = getComputedStyle(cur).backgroundColor !== bg;
    r.push(document.documentElement.dataset.mode + (repainted ? "" : "-unpainted"));
    var o = document.createElement("output");
    o.id = "probe";
    o.textContent = r.join(" ");
    document.body.appendChild(o);
});
</script>'
printf '%s\n' "$probe" > "$work/probe.js"
awk -v probe="$work/probe.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/deck.html" > "$work/probe.html"
awk -v probe="$work/probe.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/long.html" > "$work/long-probe.html"

# The places probe: shift+s moves the open panel from the bottom to the top,
# the left, the right and back; s closes it; shift+s opens it again one place
# on; s under caps lock ("S" without shift) still only closes. Each open state
# is its place, or "<place>-stale" unless the deck ends exactly where the panel
# begins, on that side only, and the two do not overlap.
placeprobe='<script>
window.addEventListener("load", function () {
    var n = document.querySelector("body > #cantrip-notes");
    var d = document.querySelector("body > #cantrip-deck");
    var sides = ["bottom", "top", "left", "right"];
    function key(k, shift) {
        document.dispatchEvent(new KeyboardEvent("keydown", { key: k, shiftKey: shift }));
    }
    function state() {
        if (n.hidden) {
            return sides.every(function (s) { return d.style[s] === ""; }) ? "closed" : "closed-stale";
        }
        var at = n.dataset.at;
        var p = n.getBoundingClientRect();
        var b = d.getBoundingClientRect();
        var size = at === "left" || at === "right" ? p.width : p.height;
        var only = sides.every(function (s) { return s === at || d.style[s] === ""; });
        var apart = p.right <= b.left + 1 || b.right <= p.left + 1 ||
            p.bottom <= b.top + 1 || b.bottom <= p.top + 1;
        // The style keeps three decimals of a fractional width, so within a pixel.
        var fits = /px$/.test(d.style[at]) && Math.abs(parseFloat(d.style[at]) - size) < 1;
        return fits && only && apart ? at : at + "-stale";
    }
    var r = [state()];
    for (var i = 0; i < 4; i++) { key("S", true); r.push(state()); }
    key("s", false);
    r.push(state());
    key("S", true);
    r.push(state());
    key("S", false);
    r.push(state());
    var o = document.createElement("output");
    o.id = "probe";
    o.textContent = r.join(" ");
    document.body.appendChild(o);
});
</script>'
printf '%s\n' "$placeprobe" > "$work/place.js"
awk -v probe="$work/place.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/deck.html" > "$work/place.html"
# The same probe on a page built to start with the notes on the right.
"$JENNIFER" run bin/cantrip html "$work/deck.md" --notes-place right --out "$work/right.html" >/dev/null
awk -v probe="$work/place.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/right.html" > "$work/place-right.html"

# The reload probe: on the first load it moves the notes (shift+s, to the
# top), switches the mode and restarts the clock, then reloads; on the second
# it reports "<place> <notes> <mode> <clock kept>". A reload must keep all
# four, as it must under `cantrip serve`. The black screen probe follows.
reloadprobe='<script>
window.addEventListener("load", function () {
    var n = document.querySelector("body > #cantrip-notes");
    function key(k, shift) {
        document.dispatchEvent(new KeyboardEvent("keydown", { key: k, shiftKey: shift }));
    }
    if (!window.sessionStorage.getItem("probe-phase")) {
        window.sessionStorage.setItem("probe-phase", "1");
        key("S", true);
        key("m", false);
        key("t", false);
        location.reload();
        return;
    }
    var kept = JSON.parse(window.sessionStorage.getItem("cantrip:" + location.pathname));
    var r = [n.dataset.at, n.hidden ? "closed" : "open", document.documentElement.dataset.mode,
        typeof kept.clock === "number" ? "clock-kept" : "clock-lost"];
    var o = document.createElement("output");
    o.id = "probe";
    o.textContent = r.join(" ");
    document.body.appendChild(o);
});
</script>'
printf '%s\n' "$reloadprobe" > "$work/reload.js"
awk -v probe="$work/reload.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/deck.html" > "$work/reload.html"

# The black screen probe: "<after b> <after Esc> <after .> <after a click>
# <covers the slide?> <clock before> <clock after a slide change>". The clock
# waits at 0:00 until the first slide change starts it.
blackprobe='<script>
window.addEventListener("load", function () {
    var b = document.querySelector("body > #cantrip-black");
    var c = document.querySelector("body > #cantrip-notes > #cantrip-clock");
    function key(k) { document.dispatchEvent(new KeyboardEvent("keydown", { key: k })); }
    function state() { return b.hidden ? "shown" : "black"; }
    var r = [];
    key("b"); r.push(state());
    var hit = document.elementFromPoint(window.innerWidth / 2, window.innerHeight / 2);
    var covers = hit === b ? "covers" : "uncovered";
    key("Escape"); r.push(state());
    key("."); r.push(state());
    b.click(); r.push(state());
    r.push(covers);
    r.push(c.textContent);
    var before = Date.now();
    key("n");
    var started = JSON.parse(window.sessionStorage.getItem("cantrip:" + location.pathname) || "{}").clock;
    r.push(typeof started === "number" && started >= before ? "started" : "idle");
    var o = document.createElement("output");
    o.id = "probe";
    o.textContent = r.join(" ");
    document.body.appendChild(o);
});
</script>'
printf '%s\n' "$blackprobe" > "$work/black.js"
awk -v probe="$work/black.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/deck.html" > "$work/black.html"

# The touch probe: the slide after each gesture, starting on slide 2.
touchprobe='<script>
window.addEventListener("load", function () {
    var d = document.querySelector("body > #cantrip-deck");
    var all = Array.prototype.slice.call(d.querySelectorAll(":scope > .cantrip-slide"));
    var w = window.innerWidth;
    var y = window.innerHeight / 2;
    function at() { return String(all.indexOf(d.querySelector(":scope > .cantrip-current")) + 1); }
    function pt(id, x) {
        return new Touch({ identifier: id, target: d, clientX: x, clientY: y });
    }
    function fire(type, touches, changed) {
        d.dispatchEvent(new TouchEvent(type, {
            bubbles: true, cancelable: true, touches: touches, changedTouches: changed
        }));
    }
    function gesture(x0, x1) {
        fire("touchstart", [pt(1, x0)], [pt(1, x0)]);
        fire("touchend", [], [pt(1, x1)]);
        return at();
    }
    var r = [];
    r.push(gesture(w * 0.6, w * 0.3));
    r.push(gesture(w * 0.3, w * 0.6));
    r.push(gesture(w * 0.9, w * 0.9));
    r.push(gesture(w * 0.1, w * 0.1));
    r.push(gesture(w * 0.5, w * 0.5));
    fire("touchstart", [pt(1, w * 0.6)], [pt(1, w * 0.6)]);
    fire("touchstart", [pt(1, w * 0.6), pt(2, w * 0.4)], [pt(2, w * 0.4)]);
    fire("touchend", [pt(2, w * 0.4)], [pt(1, w * 0.2)]);
    fire("touchend", [], [pt(2, w * 0.1)]);
    r.push(at());
    var o = document.createElement("output");
    o.id = "probe";
    o.textContent = r.join(" ");
    document.body.appendChild(o);
});
</script>'
printf '%s\n' "$touchprobe" > "$work/touch.js"
awk -v probe="$work/touch.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/deck.html" > "$work/touch.html"

# The bar probe: "<bar> <overview> <overview again> <notes> <mode> <bar after
# a middle tap> <after another> <after 3.5 s>". The bar is "hidden" when the
# stylesheet leaves it out, else "shown" or "faded".
barprobe='<script>
window.addEventListener("load", function () {
    var b = document.querySelector("body > #cantrip-touchbar");
    var ov = document.querySelector("body > #cantrip-overview");
    var n = document.querySelector("body > #cantrip-notes");
    var d = document.querySelector("body > #cantrip-deck");
    function press(act) { b.querySelector("[data-act=" + act + "]").click(); }
    function state() {
        if (getComputedStyle(b).display === "none") { return "hidden"; }
        return b.classList.contains("cantrip-shown") ? "shown" : "faded";
    }
    function tapMiddle() {
        var t = new Touch({ identifier: 1, target: d, clientX: window.innerWidth / 2,
            clientY: window.innerHeight / 2 });
        var o = { bubbles: true, cancelable: true };
        o.touches = [t]; o.changedTouches = [t];
        d.dispatchEvent(new TouchEvent("touchstart", o));
        o.touches = [];
        d.dispatchEvent(new TouchEvent("touchend", o));
        return state();
    }
    var r = [state()];
    press("overview");
    r.push(ov.hidden ? "closed" : "open");
    press("overview");
    r.push(ov.hidden ? "closed" : "open");
    press("notes");
    r.push(n.hidden ? "closed" : "open");
    press("mode");
    r.push(document.documentElement.dataset.mode);
    r.push(tapMiddle());
    r.push(tapMiddle());
    window.setTimeout(function () {
        r.push(state());
        var o = document.createElement("output");
        o.id = "probe";
        o.textContent = r.join(" ");
        document.body.appendChild(o);
    }, 3500);
});
</script>'
printf '%s\n' "$barprobe" > "$work/bar.js"
awk -v probe="$work/bar.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/deck.html" > "$work/bar.html"

# The Escape probe: "<overview after Esc> <left?> <left after a second Esc>"
# without a referrer, then the same with one. A headless file page has no real
# referrer, so the probe sets one and records history.back instead of leaving.
escprobe='<script>
window.addEventListener("load", function () {
    var ov = document.querySelector("body > #cantrip-overview");
    var left = "stayed";
    history.back = function () { left = "back"; };
    function esc() { document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" })); }
    var r = [];
    function round() {
        left = "stayed";
        document.dispatchEvent(new KeyboardEvent("keydown", { key: "o" }));
        esc();
        r.push(ov.hidden ? "closed" : "open");
        r.push(left);
        esc();
        r.push(left);
    }
    round();
    Object.defineProperty(document, "referrer", { get: function () { return "https://example.org/talks/?q=pdf"; } });
    round();
    var o = document.createElement("output");
    o.id = "probe";
    o.textContent = r.join(" ");
    document.body.appendChild(o);
});
</script>'
printf '%s\n' "$escprobe" > "$work/esc.js"

# The fullscreen probe: a headless browser has no real fullscreen, so the probe
# sends the fullscreenchange a browser sends when it leaves fullscreen on Esc by
# itself (Firefox, Safari). "<overview after it> <left?>" with the overview
# open, then "<left?>" with none open, then how often the page went back after
# an Esc key AND a fullscreenchange for the same press (a browser that delivers
# both must not go back twice).
fsprobe='<script>
window.addEventListener("load", function () {
    var ov = document.querySelector("body > #cantrip-overview");
    var backs = 0;
    history.back = function () { backs = backs + 1; };
    Object.defineProperty(document, "referrer", { get: function () { return "https://example.org/talks/"; } });
    function fsExit() { document.dispatchEvent(new Event("fullscreenchange")); }
    var r = [];
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "o" }));
    fsExit();
    r.push(ov.hidden ? "closed" : "open");
    r.push(backs > 0 ? "back" : "stayed");
    fsExit();
    r.push(backs > 0 ? "back" : "stayed");
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }));
    fsExit();
    r.push(String(backs));
    var o = document.createElement("output");
    o.id = "probe";
    o.textContent = r.join(" ");
    document.body.appendChild(o);
});
</script>'
printf '%s\n' "$fsprobe" > "$work/fs.js"
awk -v probe="$work/fs.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/deck.html" > "$work/fs.html"
awk -v probe="$work/esc.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/deck.html" > "$work/esc.html"

# The presenter probe: w opens the second window, which the flags of its checks
# let the probe look into. Each step reads "<slide>/<slide there>", then what
# the presenter window shows. It ends on the last slide, after a reload of the
# slide window, which the presenter window must find again.
cat > "$work/presenter.js" <<'EOF2'
<script>
window.addEventListener("load", function () {
    if (location.search.indexOf("presenter=1") >= 0) { return; }
    var kept = window.sessionStorage;
    var again = kept.getItem("probe") !== null;
    function find() { return window.open("", "cantrip-presenter:" + location.pathname); }
    var other = again ? find() : null;
    var r = again ? kept.getItem("probe").split(" ") : [];
    function key(w, k) {
        w.document.dispatchEvent(new w.KeyboardEvent("keydown", { key: k }));
    }
    function at(w) {
        var all = Array.prototype.slice.call(
            w.document.querySelectorAll("body > #cantrip-deck > .cantrip-slide"));
        return all.findIndex(function (s) { return s.classList.contains("cantrip-current"); }) + 1;
    }
    function both() { r.push(at(window) + "/" + at(other)); }
    function there(name) { return other.document.querySelector("body > #cantrip-" + name); }
    function done() {
        var o = document.createElement("output");
        o.id = "probe";
        o.textContent = r.join(" ");
        document.body.appendChild(o);
    }
    var steps = again ? [
        function () { both(); key(window, "End"); },
        function () {
            both();
            r.push(there("next").textContent === there("next").dataset.last ? "end" : "more");
            done();
        }
    ] : [
        function () { key(window, "Home"); key(window, "w"); },
        function () { other = find(); },
        function () {
            both();
            var mine = document.querySelector("body > #cantrip-notes");
            r.push(!mine ? "none" : mine.hidden ? "closed" : "open");
            r.push(!there("notes") ? "none" : there("notes").hidden ? "closed" : "open");
            r.push(there("deck").querySelectorAll(":scope > .cantrip-next").length);
            key(other, "n");
        },
        function () { both(); key(window, "p"); },
        function () { both(); key(other, "b"); },
        function () {
            r.push(document.querySelector("body > #cantrip-black").hidden ? "shown" : "black");
            r.push(there("black").hidden ? "shown" : "black");
            key(window, "b");
            key(other, "m");
        },
        function () {
            r.push(document.documentElement.dataset.mode);
            key(other, "n");
            key(other, "n");
            key(other, "p");
        },
        function () { kept.setItem("probe", r.join(" ")); location.reload(); }
    ];
    // The second window loads and answers in its own time.
    steps.forEach(function (step, i) { window.setTimeout(step, 1500 * (i + 1)); });
});
</script>
EOF2
sed '/^notes: open$/d' "$work/deck.md" > "$work/bare.md"
"$JENNIFER" run bin/cantrip html "$work/bare.md" --no-notes --out "$work/bare.html" >/dev/null
for name in deck bare; do
    awk -v probe="$work/presenter.js" '
        /<\/body>/ { while ((getline line < probe) > 0) print line }
        { print }
    ' "$work/$name.html" > "$work/presenter-$name.html"
done

# The reveal probe: three slides, the middle one with a nested list of three
# items and a list that is not revealed. After each key it reads
# "<slide>.<items to be seen>". A jump starts a slide with none, going back
# finds all; the reload at the end keeps both. "place" says the slide did not
# move when an item appeared, "print" that paper would show every item.
cat > "$work/reveal.md" <<'EOF2'
---
title: Reveal
reveal: true
---

# One

---

## Two

- a
  - nested
- b
- c

text

<!-- reveal: false -->

- always

---

## Three

- d
EOF2
"$JENNIFER" run bin/cantrip html "$work/reveal.md" --out "$work/reveal-deck.html" >/dev/null
cat > "$work/reveal.js" <<'EOF2'
<script>
window.addEventListener("load", function () {
    var all = Array.prototype.slice.call(document.querySelectorAll("body > #cantrip-deck > .cantrip-slide"));
    var kept = window.sessionStorage;
    function key(k) { document.dispatchEvent(new KeyboardEvent("keydown", { key: k })); }
    function state() {
        var at = all.findIndex(function (s) { return s.classList.contains("cantrip-current"); });
        var seen = Array.prototype.filter.call(all[at].querySelectorAll("li"), function (li) {
            return getComputedStyle(li).visibility === "visible";
        });
        return (at + 1) + "." + seen.length;
    }
    var r = [];
    function press(k) { key(k); r.push(state()); }
    function done() {
        var o = document.createElement("output");
        o.id = "probe";
        o.textContent = r.join(" ");
        document.body.appendChild(o);
    }
    if (kept.getItem("probe")) { r = [kept.getItem("probe"), state()]; done(); return; }
    r.push(state());
    press("n");
    var last = all[1].querySelector("p").getBoundingClientRect().top;
    ["n", "n", "n"].forEach(press);
    r.push(all[1].querySelector("p").getBoundingClientRect().top === last ? "place" : "moved");
    ["n", "n", "n", "p", "p", "p", "p", "p", "p", "p"].forEach(press);
    key("3"); press("Enter");
    press("p");
    press("Home");
    press("n");
    press("n");
    kept.setItem("probe", r.join(" "));
    location.reload();
});
</script>
EOF2
awk -v probe="$work/reveal.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/reveal-deck.html" > "$work/reveal.html"

# The same deck in two windows: "<slide>.<items shown>" here and there. The
# presenter window keeps the others readable, but faint.
cat > "$work/reveal2.js" <<'EOF2'
<script>
window.addEventListener("load", function () {
    if (location.search.indexOf("presenter=1") >= 0) { return; }
    var other = null;
    var r = [];
    function key(w, k) { w.document.dispatchEvent(new w.KeyboardEvent("keydown", { key: k })); }
    function state(w) {
        var all = Array.prototype.slice.call(w.document.querySelectorAll("body > #cantrip-deck > .cantrip-slide"));
        var at = all.findIndex(function (s) { return s.classList.contains("cantrip-current"); });
        var on = all[at].querySelectorAll(".cantrip-reveal > li:not(.cantrip-hidden)");
        return (at + 1) + "." + on.length;
    }
    function both() { r.push(state(window) + "/" + state(other)); }
    var steps = [
        function () { key(window, "w"); },
        function () {
            other = window.open("", "cantrip-presenter:" + location.pathname);
            both();
            var next = other.document.querySelector(".cantrip-next li");
            r.push(other.getComputedStyle(next).opacity);
            key(other, "n");
            key(other, "n");
        },
        function () {
            both();
            var faint = other.getComputedStyle(other.document.querySelector(".cantrip-hidden"));
            r.push(faint.visibility + faint.opacity);
            r.push(other.document.querySelector("[data-show=count]").textContent.replace(/ /g, ""));
            key(window, "n");
        },
        function () { both(); key(other, "p"); },
        function () {
            both();
            var o = document.createElement("output");
            o.id = "probe";
            o.textContent = r.join(" ");
            document.body.appendChild(o);
        }
    ];
    steps.forEach(function (step, i) { window.setTimeout(step, 1500 * (i + 1)); });
});
</script>
EOF2
awk -v probe="$work/reveal2.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/reveal-deck.html" > "$work/reveal2.html"

# MathML reaches the page without --raw-html, so nothing in it may run. Inside
# mi, mn, mo, ms and mtext a browser parses HTML: an <img onerror> or a
# <script> there must stay escaped, and a CDATA section, which an HTML parser
# ends at its first ">", must not smuggle one in. A plain formula is still
# drawn. The probe: "<what ran, or safe> <math elements on the page>".
{
    printf -- '---\ntitle: Maths\n---\n\n# Maths\n\n'
    printf '<math xmlns="http://www.w3.org/1998/Math/MathML"><mtext><img src="x" onerror="window.ran=1"/></mtext></math>\n\n'
    printf 'Inline <math xmlns="http://www.w3.org/1998/Math/MathML"><mtext><script>window.ran=2</script></mtext></math> here.\n\n'
    printf 'Inline <math xmlns="http://www.w3.org/1998/Math/MathML"><mi><![CDATA[a><img src="x" onerror="window.ran=3">]]></mi></math> here.\n\n'
    printf '<math xmlns="http://www.w3.org/1998/Math/MathML"><mi>x</mi></math>\n'
} > "$work/maths.md"
"$JENNIFER" run bin/cantrip html "$work/maths.md" --out "$work/maths-deck.html" >/dev/null
cat > "$work/maths.js" <<'EOF2'
<script>
window.addEventListener("load", function () {
    setTimeout(function () {
        var o = document.createElement("output");
        o.id = "probe";
        o.textContent = (window.ran ? "ran-" + window.ran : "safe") + " " +
            document.querySelectorAll("math").length;
        document.body.appendChild(o);
    }, 300);
});
</script>
EOF2
awk -v probe="$work/maths.js" '
    /<\/body>/ { while ((getline line < probe) > 0) print line }
    { print }
' "$work/maths-deck.html" > "$work/maths.html"

status=0
check() {
    label="$1"
    size="$2"
    url="$3"
    want="$4"
    # A fifth argument passes extra browser flags, such as a phone's pointer.
    extra="${5:-}"
    got="$("$browser" --headless=new --no-sandbox --disable-gpu --user-data-dir="$work/profile" $extra \
        --window-size="$size" --virtual-time-budget="${budget:-6000}" --dump-dom "$url" 2>/dev/null |
        sed -n 's#.*<output id="probe">\([^<]*\)</output>.*#\1#p')"
    if [ "$got" = "$want" ]; then
        echo "  ok   $label: $got"
    else
        echo "  FAIL $label: want \"$want\", got \"$got\""
        status=1
    fi
}

page="file://$work/probe.html"
check "front matter: notes open, slide 2" 1280,800 "$page" "open closed full 2 fitted none light dark"
check "?notes=0 overrides the deck" 1280,800 "$page?notes=0" "closed open reserved 2 none fitted light dark"
check "?notes=yes is ignored" 1280,800 "$page?notes=yes" "open closed full 2 fitted none light dark"
check "#3 overrides the start slide" 1280,800 "$page#3" "open closed full 3 fitted none light dark"
check "narrow window starts closed" 390,844 "$page" "closed open reserved 2 none fitted light dark"
check "?notes=1 opens it there anyway" 390,844 "$page?notes=1" "open closed full 2 fitted none light dark"
check "?mode=dark opens in dark, m back to light" 1280,800 "$page?mode=dark" \
    "open closed full 2 fitted none dark light"
check "?mode=sepia is ignored" 1280,800 "$page?mode=sepia" "open closed full 2 fitted none light dark"
check "a slide taller than its area is shrunk to fit" 1280,800 "file://$work/fit.html" \
    "untouched shrunk fits number-kept"
# auto follows the system until m picks the other mode; --force-dark-mode is a
# system that prefers dark.
check "?mode=auto on a light system, m picks dark" 1280,800 "$page?mode=auto" \
    "open closed full 2 fitted none auto dark"
check "?mode=auto on a dark system, m picks light" 1280,800 "$page?mode=auto" \
    "open closed full 2 fitted none auto light" "--force-dark-mode"
check "shift+s moves the notes round, s shows and hides them" 1280,800 \
    "file://$work/place.html" "bottom top left right bottom closed top closed"
check "--notes-place right starts there, and shift+s goes on from it" 1280,800 \
    "file://$work/place-right.html" "right bottom top left right closed bottom closed"
check "?notes-place=top overrides the build" 1280,800 \
    "file://$work/place-right.html?notes-place=top" "top left right bottom top closed left closed"
check "?notes-place=side is ignored" 1280,800 \
    "file://$work/place-right.html?notes-place=side" "right bottom top left right closed bottom closed"
check "a reload keeps the notes place, the mode and the clock" 1280,800 \
    "file://$work/reload.html" "top open dark clock-kept"
check "b and . black the screen out, Esc and a click bring it back" 1280,800 \
    "file://$work/black.html" "black shown black shown covers 0:00 started"
check "long notes stop at 30% of the window" 1280,800 "file://$work/long-probe.html" \
    "open closed full 1 capped none light dark"
check "swipes and taps turn the slide, a pinch does not" 390,844 \
    "file://$work/touch.html" "3 2 3 2 2 2"
# primaryPointerType=2 is coarse, primaryHoverType=1 is none: a phone.
phone="--blink-settings=primaryPointerType=2,primaryHoverType=1"
check "the touch bar works on a phone" 390,844 "file://$work/bar.html?notes=0" \
    "shown open closed open dark faded shown faded" "$phone"
# A ChromeOS tablet: the main pointer is a touchpad (fine, 4; hover, 2), but
# a finger (coarse, 2) is among the pointers, so the bar shows at the start.
tablet="--blink-settings=primaryPointerType=4,primaryHoverType=2,availablePointerTypes=6,availableHoverTypes=3"
check "a touch screen beside a touchpad shows the bar" 1280,800 \
    "file://$work/bar.html?notes=0" "shown open closed open dark faded shown faded" "$tablet"
# With a mouse alone the bar stays out until a touch, which a tap on the
# middle is, and that tap shows it.
check "with a mouse the bar waits for a touch" 1280,800 "file://$work/bar.html?notes=0" \
    "hidden open closed open dark shown faded faded"
# history.length is above 1 in a headless tab that loaded the page, so back.
check "Esc closes an overlay, then goes back only with a referrer" 1280,800 \
    "file://$work/esc.html?notes=0" "closed stayed stayed closed stayed back"
check "Esc in fullscreen ends the presentation, once" 1280,800 \
    "file://$work/fs.html?notes=0" "closed stayed back 1"
budget=30000
two="--disable-popup-blocking --allow-file-access-from-files"
check "w opens a presenter window that stays in step" 1280,800 \
    "file://$work/presenter-deck.html" "1/1 closed open 1 2/2 1/1 black shown dark 2/2 3/3 end" "$two"
check "the presenter window works without notes" 1280,800 \
    "file://$work/presenter-bare.html" "1/1 none none 1 2/2 1/1 black shown dark 2/2 3/3 end" "$two"
check "list items appear one at a time in both windows" 1280,800 \
    "file://$work/reveal2.html" "1.0/1.0 1 2.1/2.1 visible0.35 2/3(1/3) 2.2/2.2 2.1/2.1" "$two"
budget=6000
check "list items appear one at a time, back, by jump and after a reload" 1280,800 \
    "file://$work/reveal.html" \
    "1.0 2.1 2.3 2.4 2.5 place 3.0 3.1 3.1 3.0 2.5 2.4 2.3 2.1 1.0 1.0 3.0 2.5 1.0 2.1 2.3 2.3"
check "MathML runs no script, a formula is still drawn" 1280,800 \
    "file://$work/maths.html" "safe 2"
exit "$status"
