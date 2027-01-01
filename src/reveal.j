# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.1

/**
 * Lists whose items appear one at a time: `reveal:` in the front matter, and
 * the `<!-- reveal -->` comment.
 *
 * A comment at the top of a slide covers every list on it, one directly above
 * a list covers that list, and the closest setting wins. The slideshow's
 * script does the showing; the PDF always prints every item.
 * @module reveal
 * @author mplx <mplx@jennifer-lang.dev>
 * @license LGPL-3.0-only
 */

use lists;
use regex;
use strings;

import "doctree.j" as doctree;

/** The class of a list whose items appear one at a time. */
export def const CLASS as string init "cantrip-reveal";

# A comment that is a setting: "reveal" alone, or with one word after it, with
# or without the colon. "<!-- reveal the trick here -->" is an ordinary comment.
def const SETTING as string init '<!--\s*reveal(?:(\s*:\s*|\s+)([^\s>]*?))?\s*-->';

# The nodes a comment may stand before and still count as the top of the slide:
# they draw nothing of their own.
def const UNDRAWN as list of string init ["html_block"];

/**
 * A setting's value.
 * @param value {string} what is written: `true` or `false`, in any case
 * @return {bool} whether items appear one at a time
 * @throws {Error} kind "reveal" for any other value
 */
export func onOff(value as string) as bool {
    def v as string init strings.lower(strings.trim($value));
    if ($v == "true") {
        return true;
    }
    if ($v == "false") {
        return false;
    }
    throw problem("reveal wants true or false, got \"" + $value + "\"");
}

/**
 * One slide's tree with its reveal comments taken out and every list whose
 * items appear one at a time marked with `CLASS`. A list inside another
 * appears with the item that holds it.
 * @param tree {doctree.Node} the parsed slide
 * @param deck {bool} what the front matter says
 * @return {doctree.Node} the marked tree
 * @throws {Error} kind "reveal" for a value that is not true or false, a
 *     comment inside other text, two at the top of the slide, and one further
 *     down with no list right after it
 */
export func marked(tree as doctree.Node, deck as bool) as doctree.Node {
    def out as doctree.Node init $tree;
    def kids as list of doctree.Node init [];
    def on as bool init $deck;
    def set as bool init false;
    def top as bool init true;
    for (def node in $tree.children) {
        def value as string init "";
        if ($top) {
            $value = setting($node);
        }
        if ($value != "") {
            if ($set) {
                throw problem("two reveal comments at the top of the slide");
            }
            $on = onOff($value);
            $set = true;
            continue;
        }
        $top = $top and lists.contains(UNDRAWN, $node.kind);
        $kids[] = $node;
    }
    $out.children = within($kids, $on);
    return $out;
}

# within marks the lists among a node's children, and takes the comments out.
func within(nodes as list of doctree.Node, on as bool) {
    def out as list of doctree.Node init [];
    def next as string init "";
    for (def node in $nodes) {
        def value as string init setting($node);
        if ($value != "") {
            if ($next != "") {
                throw misplaced();
            }
            $next = $value;
            continue;
        }
        if ($next != "" and $node.kind != "list") {
            throw misplaced();
        }
        def kept as doctree.Node init $node;
        if ($node.kind == "list") {
            def here as bool init $on;
            if ($next != "") {
                $here = onOff($next);
                $next = "";
            }
            if ($here) {
                $kept.attrs["class"] = CLASS;
            }
            # What an item holds appears with it, so no setting belongs there.
            refuseInside($node);
        } elseif (len($node.children) > 0) {
            $kept.children = within($node.children, $on);
        }
        $out[] = $kept;
    }
    if ($next != "") {
        throw misplaced();
    }
    return $out;
}

# setting is the value of a node that is a reveal comment, "" for any other
# node; a bare comment says true.
func setting(node as doctree.Node) {
    if ($node.kind != "html_block" and $node.kind != "html_inline") {
        return "";
    }
    def found as regex.Match init regex.find(SETTING, $node.text);
    if ($found.start < 0) {
        return "";
    }
    if ($node.kind == "html_inline" or $found.text != strings.trim($node.text)) {
        throw problem("a reveal comment stands on a line of its own, " +
            "with blank lines around it");
    }
    def value as string init $found.groups[1];
    if ($value == "" and strings.contains($found.groups[0], ":")) {
        onOff($value);
    }
    if ($value == "") {
        return "true";
    }
    return $value;
}

func refuseInside(node as doctree.Node) {
    for (def child in $node.children) {
        if (setting($child) != "") {
            throw problem("a reveal comment inside a list has no effect: " +
                "nested items appear with the item that holds them");
        }
        refuseInside($child);
    }
}

func misplaced() {
    return problem("a reveal comment below the top of the slide wants a list right after it");
}

func problem(message as string) {
    return Error{kind: "reveal", message: $message};
}
