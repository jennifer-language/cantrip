# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.1

/**
 * Tests for the reveal settings: which lists a comment covers, and which
 * comments are refused.
 * @module revealTest
 * @author mplx <mplx@jennifer-lang.dev>
 * @license LGPL-3.0-only
 */

use testing;

import "markdown.j" as markdown;

# seen is, for each list of a slide outside other lists, "+" when its items
# appear one at a time and "-" when not.
func seen(source as string, deck as bool) {
    return listsOf(marked(markdown.parse($source), $deck));
}

func listsOf(node as doctree.Node) {
    def out as string init "";
    for (def child in $node.children) {
        testing.assertFalse(strings.contains($child.text, "<!-- reveal"));
        if ($child.kind != "list") {
            $out = $out + listsOf($child);
        } elseif (classOf($child) == CLASS) {
            $out = $out + "+";
        } else {
            $out = $out + "-";
        }
    }
    return $out;
}

func classOf(node as doctree.Node) {
    for (def key in $node.attrs) {
        if ($key == "class") {
            return $node.attrs[$key];
        }
    }
    return "";
}

# refused is the message a slide is refused with, "" when it is not.
func refused(source as string) {
    try {
        marked(markdown.parse($source), true);
    } catch (e) {
        testing.assertEqual($e.kind, "reveal");
        return $e.message;
    }
    return "";
}

def const TWO as string init "## H\n\n- a\n- b\n\ntext\n\n1. c\n";

/** The deck's setting covers every list, and a comment at the top overrides it. */
func testDeckAndSlide() {
    testing.assertEqual(seen(TWO, false), "--");
    testing.assertEqual(seen(TWO, true), "++");
    testing.assertEqual(seen("<!-- reveal -->\n\n" + TWO, false), "++");
    testing.assertEqual(seen("<!-- reveal: true -->\n" + TWO, false), "++");
    testing.assertEqual(seen("<!-- reveal: false -->\n\n" + TWO, true), "--");
    testing.assertEqual(seen("<!-- a word -->\n\n<!-- reveal: False -->\n\n" + TWO, true), "--");
}

/** A comment directly above a list covers that list only, and wins over the slide's. */
func testOneList() {
    def off as string init "## H\n\n<!-- reveal: false -->\n\n- a\n\ntext\n\n- b\n";
    testing.assertEqual(seen($off, true), "-+");
    testing.assertEqual(seen($off, false), "--");
    testing.assertEqual(seen("## H\n<!-- reveal -->\n- a\n\ntext\n\n- b\n", false), "+-");
    testing.assertEqual(
        seen("<!-- reveal: false -->\n\n## H\n\n- a\n\ntext\n\n<!-- reveal -->\n\n- b\n", true),
        "-+");
    testing.assertEqual(seen("text\n\n> <!-- reveal -->\n> - q\n", false), "+");
    testing.assertEqual(seen("text\n\n> - q\n", true), "+");
}

/** A nested list is not marked: it appears with the item that holds it. */
func testNestedLists() {
    def got as doctree.Node init marked(markdown.parse("- a\n  - b\n- c\n"), true);
    testing.assertEqual(classOf($got.children[0]), CLASS);
    testing.assertEqual(classOf($got.children[0].children[0].children[1]), "");
}

/** What would do nothing is refused; code and other comments are left alone. */
func testRefused() {
    testing.assertContains(refused("<!-- reveal: maybe -->\n\n- a\n"), "got \"maybe\"");
    testing.assertContains(refused("<!-- reveal off -->\n\n- a\n"), "got \"off\"");
    testing.assertContains(refused("<!-- reveal: -->\n\n- a\n"), "got \"\"");
    testing.assertContains(refused("## H\n\n<!-- reveal -->\n\ntext\n\n- a\n"), "right after it");
    testing.assertContains(refused("## H\n\n- a\n\n<!-- reveal -->\n"), "right after it");
    testing.assertContains(
        refused("## H\n\n<!-- reveal -->\n\n<!-- reveal -->\n\n- a\n"),
        "right after it");
    testing.assertContains(
        refused("<!-- reveal -->\n\n<!-- reveal -->\n\n- a\n"),
        "two reveal comments");
    testing.assertContains(refused("text <!-- reveal --> text\n"), "line of its own");
    testing.assertContains(refused("- a\n\n  <!-- reveal -->\n\n  - b\n"), "inside a list");
    for (def fine in [
        "<!-- reveal the trick here -->\n\n- a\n",
        "<!-- revealed -->\n\n- a\n",
        "```\n<!-- reveal: x -->\n```\n",
        "a `<!-- reveal -->` b\n"
    ]) {
        testing.assertEqual(refused($fine), "");
    }
}

/** The values, in any case. */
func testOnOff() {
    testing.assertTrue(onOff(" True "));
    testing.assertFalse(onOff("false"));
    testing.assertThrows("onOffWrong", "reveal");
}

func onOffWrong() {
    onOff("yes");
}
