#!/bin/sh
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
#
# Vendor the decks deck.toml names into vendor/, at the commits camcorder.lock
# pins: today only @jennifer/themes, the themes cantrip shares with grimoire
# and lore, which comes from its repository through [sources].
#
#   scripts/vendor.sh
#
# Uses jvc when it is installed. Otherwise (CI, a fresh machine) it runs jvc
# straight from a clone of a pinned release, which needs only jennifer and git,
# and leaves nothing behind but vendor/. JVC_REF picks the release.

set -eu

JVC_REF="${JVC_REF:-0.4.0}"
cd "$(dirname "$0")/.."

if command -v jvc >/dev/null 2>&1; then
    exec jvc install
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git clone --quiet --depth 1 --branch "$JVC_REF" \
    https://github.com/jennifer-language/jvc.git "$work/jvc"
"$work/jvc/bin/jvc" install
