# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.1

/**
 * Tests for the font cutter, on the DejaVu font cantrip ships.
 * @module fontcut_test
 * @author mplx <mplx@jennifer-lang.dev>
 * @license LGPL-3.0-only
 */

use fs;
use testing;

/** A cut font keeps its glyph ids, and the outlines and widths of what it was cut to. */
func testCut() {
    def whole as bytes init fs.readBytes("src/fonts/DejaVuSans.ttf");
    def small as bytes init cut($whole, ["\u2192", "\u00E9", "\u0416", "\u4E2D"]);
    testing.assertTrue(len($small) < 80000);
    def a as font.Font init font.parse($whole);
    def b as font.Font init font.parse($small);
    # é is a composite: its parts must come along. The last character is not in the font.
    for (def cp in [0x2192, 0xE9, 0x416]) {
        testing.assertEqual(font.glyphId($b, $cp), font.glyphId($a, $cp));
        testing.assertEqual(font.advance($b, $cp), font.advance($a, $cp));
        testing.assertEqual(font.glyphPath($b, $cp), font.glyphPath($a, $cp));
        testing.assertTrue(font.glyphPath($b, $cp) != "");
    }
    testing.assertEqual(font.glyphPath($b, 0x42), "");
    testing.assertEqual(checksum($small), 0xB1B0AFBA);
    testing.assertEqual(cut($small, ["\u2192", "\u00E9", "\u0416"]), $small);
}

/** A file that is no font is refused with the font reader's own kind. */
func testNotAFont() {
    testing.assertThrows("cutNothing", "font");
}

func cutNothing() {
    cut(fs.readBytes("src/fonts/LICENSE"), ["a"]);
}
