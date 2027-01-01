# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.1

/**
 * Cut a TrueType font down to the glyphs a document draws.
 *
 * `pdf` embeds a font's whole file, so one arrow would add 400 KB to a deck.
 * The cut font keeps every glyph id, so its cmap still holds, and only drops
 * the outlines and widths nothing uses, and the tables a PDF viewer does not
 * read (kerning, shaping, names).
 * @module fontcut
 * @author mplx <mplx@jennifer-lang.dev>
 * @license LGPL-3.0-only
 */

use binary;
use convert;
use encoding;
use lists;
use maps;

import "font.j" as font;

# The tables a cut font has, in the order a font file lists them: what
# `font.parse` and a PDF viewer read, and the hinting programs glyphs call.
def const KEPT as list of string init [
    "OS/2",
    "cmap",
    "cvt ",
    "fpgm",
    "glyf",
    "head",
    "hhea",
    "hmtx",
    "loca",
    "maxp",
    "prep"
];

/**
 * The font with the outlines of the given characters only.
 * @param data {bytes} a TrueType (`.ttf`) font file
 * @param chars {list of string} the characters to keep; one the font lacks is
 *     passed over
 * @return {bytes} a font file with the same glyph ids
 * @throws {Error} kind "font" for a malformed font or one that is not TrueType
 */
export func cut(data as bytes, chars as list of string) as bytes {
    def f as font.Font init font.parse($data);
    if (font.isCff($f)) {
        throw Error{kind: "font", message: "not a TrueType font: its outlines are PostScript"};
    }
    def cps as list of int init [];
    for (def ch in $chars) {
        $cps[] = convert.toCodepoint($ch);
    }
    def used as list of int init closure($data, $f, font.glyphIds($f, $cps));
    # The outlines, each at a new place, four-byte aligned.
    def places as list of int init [];
    def outlines as list of bytes init [];
    def at as int init 0;
    def next as int init 0;
    for (def gid in 0..$f.numGlyphs) {
        $places[] = $at;
        if ($next < len($used) and $used[$next] == $gid) {
            def outline as bytes init padded(outlineOf($data, $f, $gid));
            $outlines[] = $outline;
            $at = $at + len($outline);
            $next = $next + 1;
        }
    }
    $places[] = $at;
    def tables as map of string to bytes init tablesOf($data);
    $tables["glyf"] = binary.join($outlines);
    $tables["loca"] = longs($places);
    $tables["hmtx"] = widths($tables["hmtx"], $f, $used);
    # indexToLocFormat 1: the places are 32-bit.
    def head as bytes init $tables["head"];
    $tables["head"] = binary.join([
        $head[0..8],
        longs([0]),
        $head[12..50],
        binary.fromUint("be", 1, 2),
        $head[52..54]
    ]);
    return assembled($tables);
}

# closure is the glyph ids sorted, with glyph 0 and every glyph a composite
# one is made of.
func closure(data as bytes, f as font.Font, gids as list of int) {
    def seen as map of int to bool init {0: true};
    def queue as list of int init [0];
    for (def gid in $gids) {
        if (not maps.has($seen, $gid)) {
            $seen[$gid] = true;
            $queue[] = $gid;
        }
    }
    def i as int init 0;
    while ($i < len($queue)) {
        for (def part in partsOf(outlineOf($data, $f, $queue[$i]))) {
            if ($part >= $f.numGlyphs) {
                throw Error{
                    kind: "font",
                    message: "a composite glyph names a glyph the font lacks"
                };
            }
            if (not maps.has($seen, $part)) {
                $seen[$part] = true;
                $queue[] = $part;
            }
        }
        $i = $i + 1;
    }
    return lists.sort($queue);
}

# partsOf is the glyph ids a composite outline draws, none for a simple one.
func partsOf(outline as bytes) {
    def out as list of int init [];
    if (len($outline) < 10 or binary.readInt("be", $outline, 0, 2) >= 0) {
        return $out;
    }
    def at as int init 10;
    def more as bool init true;
    while ($more) {
        if ($at + 4 > len($outline)) {
            throw Error{kind: "font", message: "a composite glyph runs past its outline"};
        }
        def flags as int init binary.readUint("be", $outline, $at, 2);
        $out[] = binary.readUint("be", $outline, $at + 2, 2);
        # Two offsets of one or two bytes, then a scale, two, or a matrix.
        $at = $at + 6;
        if (($flags & 0x01) != 0) {
            $at = $at + 2;
        }
        if (($flags & 0x08) != 0) {
            $at = $at + 2;
        } elseif (($flags & 0x40) != 0) {
            $at = $at + 4;
        } elseif (($flags & 0x80) != 0) {
            $at = $at + 8;
        }
        $more = ($flags & 0x20) != 0;
    }
    return $out;
}

# outlineOf is one glyph's bytes in the glyf table, empty for a blank glyph.
func outlineOf(data as bytes, f as font.Font, gid as int) {
    def first as int init 0;
    def stop as int init 0;
    if ($f.longLoca) {
        $first = binary.readUint("be", $data, $f.loca + $gid * 4, 4);
        $stop = binary.readUint("be", $data, $f.loca + $gid * 4 + 4, 4);
    } else {
        $first = 2 * binary.readUint("be", $data, $f.loca + $gid * 2, 2);
        $stop = 2 * binary.readUint("be", $data, $f.loca + $gid * 2 + 2, 2);
    }
    if ($stop < $first or $stop > $f.glyfLen) {
        throw Error{kind: "font", message: "a glyph lies outside the glyf table"};
    }
    return $data[$f.glyf + $first..$f.glyf + $stop];
}

# widths is the hmtx table with the entries of unused glyphs zeroed, which
# compress to nothing. The last long entry also serves the glyphs after it.
func widths(hmtx as bytes, f as font.Font, used as list of int) {
    def out as bytes init binary.make(len($hmtx));
    def keep as list of int init [$f.numHMetrics - 1];
    for (def gid in $used) {
        if ($gid < $f.numHMetrics) {
            $keep[] = $gid;
        }
    }
    for (def gid in $keep) {
        for (def k in $gid * 4..$gid * 4 + 4) {
            $out[$k] = $hmtx[$k];
        }
    }
    return $out;
}

# tablesOf is the tables of a font file that a cut one keeps, by tag.
func tablesOf(data as bytes) {
    def out as map of string to bytes init {};
    for (def i in 0..binary.readUint("be", $data, 4, 2)) {
        def rec as int init 12 + $i * 16;
        def tag as string init encoding.decode("iso-8859-1", $data[$rec..$rec + 4]);
        if (lists.contains(KEPT, $tag)) {
            def first as int init binary.readUint("be", $data, $rec + 8, 4);
            $out[$tag] = $data[$first..$first + binary.readUint("be", $data, $rec + 12, 4)];
        }
    }
    return $out;
}

# assembled is a font file of the tables, its checksums included.
func assembled(tables as map of string to bytes) {
    def n as int init len($tables);
    def power as int init 1;
    def log as int init 0;
    while ($power * 2 <= $n) {
        $power = $power * 2;
        $log = $log + 1;
    }
    def head as list of bytes init [
        longs([0x00010000]),
        shorts([$n, $power * 16, $log, ($n - $power) * 16])
    ];
    def body as list of bytes init [];
    def at as int init 12 + $n * 16;
    def headAt as int init 0;
    for (def tag in KEPT) {
        if (not maps.has($tables, $tag)) {
            continue;
        }
        def table as bytes init padded($tables[$tag]);
        $head[] = encoding.encode("iso-8859-1", $tag);
        $head[] = longs([checksum($table), $at, len($tables[$tag])]);
        $body[] = $table;
        if ($tag == "head") {
            $headAt = $at;
        }
        $at = $at + len($table);
    }
    def file as bytes init binary.join(lists.concat($head, $body));
    # head's checkSumAdjustment makes the whole file sum to this constant.
    def adjust as int init (0xB1B0AFBA - checksum($file)) & 0xFFFFFFFF;
    return binary.join([$file[0..$headAt + 8], longs([$adjust]), $file[$headAt + 12..]]);
}

# checksum is the sum of a padded table's 32-bit words.
func checksum(table as bytes) {
    def sum as int init 0;
    for (def word in binary.readInts("be", $table, 0, len($table) // 4, 4)) {
        $sum = $sum + $word;
    }
    return $sum & 0xFFFFFFFF;
}

func padded(b as bytes) {
    if (len($b) % 4 == 0) {
        return $b;
    }
    return binary.concat($b, binary.make(4 - len($b) % 4));
}

func longs(values as list of int) {
    def out as list of bytes init [];
    for (def v in $values) {
        $out[] = binary.fromUint("be", $v, 4);
    }
    return binary.join($out);
}

func shorts(values as list of int) {
    def out as list of bytes init [];
    for (def v in $values) {
        $out[] = binary.fromUint("be", $v, 2);
    }
    return binary.join($out);
}
