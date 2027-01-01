#!/bin/sh
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2027 mplx <mplx@jennifer-lang.dev>
#
# Draw docs/transitions/NAME.gif, the animation the manual shows for each slide
# transition: one slide on, a pause, one slide back. Run it after a change to
# the transitions in src/theme.j.
#
#   scripts/transition-gifs.sh            # every transition
#   scripts/transition-gifs.sh flip blur  # these
#
# Needs Chromium (CHROMIUM names it) and ImageMagick. Each frame is a page of
# its own, its slides frozen at one moment of the transition, so the pictures do
# not depend on how fast the machine is.

set -eu

cd "$(dirname "$0")/.."
browser="${CHROMIUM:-chromium}"
frames=9
out=docs/transitions
[ $# -gt 0 ] || set -- fade slide zoom rise cover wipe iris flip blur

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"

printf -- '---\ntitle: T\nnotes: closed\n---\n\n# First\n\nThe slide you leave\n\n---\n\n# Second\n\nThe slide that comes\n' \
    > "$work/t.md"

cat > "$work/freeze.js" <<'JS'
addEventListener("load", function () {
    var q = new URLSearchParams(location.search);
    var deck = document.getElementById("cantrip-deck");
    var props = ["visibility", "opacity", "translate", "scale", "rotate", "clipPath", "filter"];
    setTimeout(function () {
        document.dispatchEvent(new KeyboardEvent("keydown", { key: q.get("key"), bubbles: true }));
        document.getAnimations().forEach(function (a) {
            a.pause();
            a.currentTime = a.effect.getComputedTiming().endTime * q.get("at");
        });
        var slides = Array.from(deck.children);
        var now = slides.map(function (s) {
            var c = getComputedStyle(s);
            return props.map(function (p) { return c[p]; });
        });
        deck.classList.remove("cantrip-ready");
        slides.forEach(function (s, i) {
            props.forEach(function (p, k) { s.style[p] = now[i][k]; });
        });
    }, 300);
});
JS

for name in "$@"; do
    "${CANTRIP:-bin/cantrip}" html "$work/t.md" --transition "$name" --no-numbers \
        -o "$work/t.html" > /dev/null
    sed 's#</head>#<script src="freeze.js"></script><style>\
        \#cantrip-progress { display: none; }\
        body > \#cantrip-deck > .cantrip-slide { padding: 210px 120px; zoom: 1; }\
        .cantrip-slide h1 { font-size: 130px !important; }\
        .cantrip-slide p { font-size: 56px !important; }\
        body > \#cantrip-deck > .cantrip-slide:first-child { background: \#1f4e9c; }\
        .cantrip-slide:first-child * { color: \#fff !important; }\
        body > \#cantrip-deck > .cantrip-slide:last-child { background: \#ffd98a; }\
        .cantrip-slide:last-child * { color: \#3a2a00 !important; }\
        </style></head>#' "$work/t.html" > "$work/p.html"

    shoot() { # key, start slide, moment, file
        "$browser" --headless --disable-gpu --hide-scrollbars --allow-file-access-from-files \
            --user-data-dir="$work/profile" --window-size=640,360 --virtual-time-budget=1200 \
            --screenshot="$4" "file://$work/p.html?key=$1&at=$3#$2" 2> /dev/null
    }
    rm -f "$work"/*.png
    i=0
    while [ "$i" -le "$frames" ]; do
        at=$(awk "BEGIN { print $i / $frames * 0.999 }")
        n=$(printf '%02d' "$i")
        shoot ArrowRight 1 "$at" "$work/a$n.png"
        shoot ArrowLeft 2 "$at" "$work/b$n.png"
        i=$((i + 1))
    done
    last=$(printf '%02d' "$frames")
    # Each way starts and ends with the slide at rest, for a second.
    # One palette for all: with one each, the optimiser leaves ghosts behind.
    magick "$work"/a*.png "$work"/b*.png -resize 240x135! -append +dither -colors 32 \
        "$work/palette.png"
    magick -loop 0 \
        \( "$work/a00.png" -set delay 100 \) \( "$work"/a0[1-8].png -set delay 6 \) \
        \( "$work/a$last.png" -set delay 100 \) \( "$work"/b0[1-8].png -set delay 6 \) \
        -resize 240x135! +dither -remap "$work/palette.png" -layers optimize "$out/$name.gif"
    echo "$out/$name.gif  $(wc -c < "$out/$name.gif") bytes"
done
