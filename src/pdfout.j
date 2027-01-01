# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.1

/**
 * Render a deck as a paginated PDF, one page per slide.
 *
 * The page is the stage: a 16:9 deck lays out on 960x540-point pages, so a
 * viewer shows it full-bleed rather than re-fitting a portrait document. The
 * palette is the theme's print half - its light code shade and quote rule -
 * and the page stays white, because this is the artifact that gets printed.
 *
 * The `markdown` module sizes headings in fixed points meant for an 11-point
 * body. Set beside slide-sized body text they would come out smaller than the
 * prose, so each slide is laid out on a page two thirds the size, with a body
 * size to match, and the finished page is scaled up by 3/2. Every element,
 * headings included, keeps the proportions `markdown` designed it with.
 *
 * Like the `markdown` module it builds on, nothing here touches the
 * filesystem: a caller that wants pictures in the PDF loads their bytes and
 * passes them in, and `imageUrls` says which ones the deck asks for.
 * @module pdfout
 * @author mplx <mplx@jennifer-lang.dev>
 * @license LGPL-3.0-only
 */

use strings;
use maps;
use convert;
use encoding;
use lists;
use math;

import "markdown.j" as markdown;
import "doctree.j" as doctree;
import "pdf.j" as pdf;
import "font.j" as font;
import "./slides.j" as slides;
import "./theme.j" as theme;
import "@jennifer/themes/highlight.j" as highlight;
import "./mathml.j" as mathml;
import "./fontcut.j" as fontcut;

/** The application name written into the PDF's Creator field. */
export def const CREATOR as string init "cantrip";

/** Body text size, in points, on the laid-out page; it prints at 3/2 that. */
export def const BODY_SIZE as int init 13;

/** Margin, in points, around a slide's content on the laid-out page. */
export def const MARGIN as int init 37;

/** Numerator of the scale from the laid-out page to the printed one. */
export def const SCALE_NUM as int init 3;

/** Denominator of the scale from the laid-out page to the printed one. */
export def const SCALE_DEN as int init 2;

/**
 * Pixel density pictures are laid out at. The laid-out page is scaled up by
 * 3/2, so 3/2 of the usual 96 keeps a picture at its usual printed size.
 */
export def const IMAGE_DPI as int init 144;

/**
 * The fill a code panel is laid out with while code is highlighted: a colour
 * no theme uses, so the panels can be found in the laid-out pages and given
 * their real shade. See `paintCode`.
 */
export def const CODE_MARK as string init "#010203";

/**
 * What the PDF renderer needs beyond the deck itself.
 * @field theme {string} theme name, "" for the deck's own or the default
 * @field ratio {string} ratio name, "" for the deck's own or the default
 * @field footer {string} text shown bottom-left on every page
 * @field notes {bool} print each slide's speaker notes under its body
 * @field numbers {bool} draw a `page / total` footer
 * @field credit {bool} name cantrip, with a link, at the foot of the first
 *     page on the left, above the footer text, clear of the page numbers
 * @field bookmarks {int} heading depth to add to the PDF outline, 0 for none
 * @field highlight {bool} colour code blocks in a language `highlight` knows;
 *     the deck's `highlight: false` turns it off too
 * @field images {map of string to pdf.Image} pictures, keyed by source URL
 * @field classes {map of string to string} how the slideshow of the same
 *     build split its code blocks into runs: class strings by
 *     `highlight.runsKey` (`htmlout.Rendered.classes`), so each block is
 *     tokenised once; a block not in it is tokenised here
 * @field fonts {Fonts} the font files that draw what the standard fonts lack
 * @field house {theme.House} a house theme the caller read from a theme file,
 *     used instead of `theme` when its `file` is set (`theme.noHouse()` for none)
 */
export def struct Options {
    theme as string,
    ratio as string,
    footer as string,
    notes as bool,
    numbers as bool,
    credit as bool,
    bookmarks as int,
    highlight as bool,
    images as map of string to pdf.Image,
    classes as map of string to string,
    fonts as Fonts,
    house as theme.House
};

/**
 * TrueType (`.ttf`) files, read by the caller, for the characters outside
 * Western European that the PDF's standard fonts cannot draw. An empty one is
 * not used; with all of them empty such a character prints as `?`.
 * @field own {bytes} the deck's own font, tried first for every kind of text
 * @field sans {bytes} for running text
 * @field bold {bytes} for headings and bold text
 * @field mono {bytes} for code
 */
export def struct Fonts {
    own as bytes,
    sans as bytes,
    bold as bytes,
    mono as bytes
};

/**
 * No fonts: what the standard ones cannot draw prints as `?`.
 * @return {Fonts} four empty files
 */
export func noFonts() as Fonts {
    def out as Fonts;
    return $out;
}

/**
 * The default options: numbered, highlighted, bookmarked two levels deep,
 * notes omitted.
 *
 * Notes are off by default because the PDF is the deck as the audience sees
 * it; `--notes` turns it into the presenter's copy.
 * @return {Options} a fresh option set a caller can copy and adjust
 */
export func defaults() as Options {
    return Options{
        theme: "",
        ratio: "",
        footer: "",
        notes: false,
        numbers: true,
        credit: false,
        bookmarks: 2,
        highlight: true,
        images: {},
        classes: {},
        fonts: noFonts(),
        house: theme.noHouse()
    };
}

/**
 * Resolve the theme a deck should print with.
 *
 * Paper is white, so a PDF always prints the theme's light palette; the
 * deck's `mode:` is still checked, so a typo there fails here too.
 * @param deck {slides.Deck} the deck being rendered
 * @param opts {Options} the caller's options
 * @return {theme.Theme} the theme's light palette
 * @throws {Error} kind "theme" when the theme or the deck's mode is unknown
 */
export func pickTheme(deck as slides.Deck, opts as Options) as theme.Theme {
    theme.mode(slides.metaOr($deck.meta, "mode", ""));
    if ($opts.house.file != "") {
        return theme.house($opts.house, "light");
    }
    if (strings.trim($opts.theme) != "") {
        return theme.theme($opts.theme, "light");
    }
    return theme.theme($deck.theme, "light");
}

/**
 * Resolve the page size a deck should print at.
 * @param deck {slides.Deck} the deck being rendered
 * @param opts {Options} the caller's options
 * @return {theme.Stage} the geometry to use
 * @throws {Error} kind "theme" when either name is unknown
 */
export func pickStage(deck as slides.Deck, opts as Options) as theme.Stage {
    if (strings.trim($opts.ratio) != "") {
        return theme.stage($opts.ratio);
    }
    return theme.stage($deck.ratio);
}

/**
 * Turn a theme colour into a `markdown` fill.
 * @param hex {string} a colour as `#rgb` or `#rrggbb`
 * @return {doctree.Fill} the matching fill
 * @throws {Error} kind "theme" when the string is not a hex colour
 */
export func fill(hex as string) as doctree.Fill {
    def c as theme.Rgb init theme.hexRgb($hex);
    return doctree.rgb($c.red, $c.green, $c.blue);
}

/**
 * Every image URL the deck refers to, in first-seen order, without repeats.
 *
 * The caller loads these and hands them back in `Options.images`; the keys
 * must match the URL as written in the Markdown, which is why this returns
 * the raw strings rather than resolved paths.
 * @param deck {slides.Deck} the deck to scan
 * @return {list of string} each distinct `![alt](url)` target
 */
export func imageUrls(deck as slides.Deck) as list of string {
    def found as list of string init [];
    def seen as map of string to bool init {};
    for (def slide in $deck.slides) {
        def doc as doctree.Node init markdown.parse($slide.body);
        for (def url in collectImages($doc)) {
            if (not maps.has($seen, $url)) {
                $seen[$url] = true;
                $found[] = $url;
            }
        }
    }
    return $found;
}

/**
 * Walk a parsed Markdown tree and gather every image target.
 *
 * `markdown`'s selectors match direct children, and an image sits at
 * whatever depth its paragraph, list, or table cell puts it, so this recurses
 * rather than asking for a fixed path. It reads the node's fields rather than
 * calling `doctree.typeOf` and `doctree.children`: each call into `doctree`
 * rebuilds the node it is handed, which made the walk the costliest part of
 * the PDF's image scan.
 * @param node {doctree.Node} the subtree to walk
 * @return {list of string} the `src` of every image below `node`, in order
 */
export func collectImages(node as doctree.Node) as list of string {
    def found as list of string init [];
    if ($node.kind == "image") {
        def src as string init $node.url;
        if ($src == "" and maps.has($node.attrs, "src")) {
            $src = $node.attrs["src"];
        }
        if ($src != "") {
            $found[] = $src;
        }
    }
    for (def child in $node.children) {
        for (def deeper in collectImages($child)) {
            $found[] = $deeper;
        }
    }
    return $found;
}

/**
 * Build the `markdown` layout options for a deck.
 *
 * Heading shades are deliberately absent: a slide's heading carries the
 * theme's accent as text, and a filled band behind it reads as a table header
 * rather than a title.
 * @param deck {slides.Deck} the deck being rendered, for its metadata
 * @param opts {Options} the caller's options
 * @return {doctree.PdfOptions} options ready for `doctree.renderPdfDoc`
 * @throws {Error} kind "theme" when the theme or ratio name is unknown
 */
export func layout(deck as slides.Deck, opts as Options) as doctree.PdfOptions {
    def t as theme.Theme init pickTheme($deck, $opts);
    def s as theme.Stage init pickStage($deck, $opts);
    def out as doctree.PdfOptions init doctree.pdfDefaults();
    $out.pageWidth = shrink($s.pageWidth);
    $out.pageHeight = shrink($s.pageHeight);
    $out.margin = MARGIN;
    $out.bodySize = BODY_SIZE;
    $out.title = $deck.title;
    $out.author = $deck.author;
    $out.subject = slides.metaOr($deck.meta, "subject", "");
    $out.keywords = slides.metaOr($deck.meta, "keywords", "");
    $out.creator = CREATOR;
    $out.bookmarkLevel = $opts.bookmarks;
    $out.codeFill = fill($t.printCodeBg);
    $out.quoteFill = fill($t.printCodeBg);
    $out.quoteRule = fill($t.printQuoteBar);
    $out.tableHeaderFill = fill($t.printCodeBg);
    $out.images = $opts.images;
    $out.imageDpi = IMAGE_DPI;
    return $out;
}

/**
 * A printed length as it is on the laid-out page.
 * @param points {int} a length on the printed page
 * @return {int} the same length before scaling up
 */
export func shrink(points as int) as int {
    return $points * SCALE_DEN // SCALE_NUM;
}

/**
 * A laid-out length as it prints.
 * @param points {int} a length on the laid-out page
 * @return {int} the same length after scaling up
 */
export func grow(points as int) as int {
    return $points * SCALE_NUM // SCALE_DEN;
}

/**
 * Scale every laid-out page up to the stage's printed size.
 *
 * Each content stream is wrapped in one scaling transform, so text, rules,
 * fills, and pictures grow together. The parts of a page that live outside
 * its content stream - link rectangles and bookmark targets - are scaled to
 * match. A running footer is added afterwards, at the printed size.
 * @param doc {pdf.Document} the document `markdown` laid out
 * @param s {theme.Stage} the stage it was laid out for
 * @return {pdf.Document} the same pages at the stage's page size
 */
export func magnify(doc as pdf.Document, s as theme.Stage) as pdf.Document {
    def ratio as float init SCALE_NUM / SCALE_DEN;
    def matrix as string init convert.toString($ratio) + " 0 0 " + convert.toString($ratio) +
        " 0 0 cm";
    def pages as list of pdf.Page init [];
    for (def pg in $doc.pages) {
        def big as pdf.Page init $pg;
        $big.width = $s.pageWidth;
        $big.height = $s.pageHeight;
        $big.content = "q\n" + $matrix + "\n" + $pg.content + "\nQ\n";
        def links as list of pdf.LinkAnnot init [];
        for (def a in $pg.annots) {
            $links[] = pdf.LinkAnnot{
                x: grow($a.x),
                y: grow($a.y),
                width: grow($a.width),
                height: grow($a.height),
                uri: $a.uri
            };
        }
        $big.annots = $links;
        $pages[] = $big;
    }
    def marks as list of pdf.OutlineEntry init [];
    for (def m in $doc.outline) {
        def moved as pdf.OutlineEntry init $m;
        $moved.y = grow($m.y);
        $marks[] = $moved;
    }
    def out as pdf.Document init $doc;
    $out.pages = $pages;
    $out.outline = $marks;
    return $out;
}

/** Handout page width: A4 portrait, in points. */
export def const HANDOUT_WIDTH as int init 595;

/** Handout page height: A4 portrait, in points. */
export def const HANDOUT_HEIGHT as int init 842;

/** Slides per handout page, stacked top to bottom. */
export def const HANDOUT_PER_PAGE as int init 3;

/** Handout margin on every side, in points; the footer sits inside it. */
export def const HANDOUT_MARGIN as int init 36;

/** Space between two slides, and above the footer, in points. */
export def const HANDOUT_GAP as int init 18;

/** The narrowest column of note lines worth drawing beside a slide, in points. */
export def const HANDOUT_NOTES_MIN as int init 80;

/** Distance between two note lines, in points. */
export def const HANDOUT_LINE_STEP as int init 20;

/** Room at the top of a handout page for the deck's title, in points. */
export def const HANDOUT_TITLE_SPACE as int init 22;

/** The handout title's font size, in points. */
export def const HANDOUT_TITLE_SIZE as int init 11;

/** The font size of speaker notes printed beside a handout slide, in points. */
export def const HANDOUT_NOTE_SIZE as int init 8;

/** The distance between two lines of printed notes, in points. */
export def const HANDOUT_NOTE_LEADING as int init 10;

/**
 * A handout: the slide pages, three to an A4 portrait page.
 *
 * Each slide keeps its own content stream, wrapped in one scaling transform
 * and clipped to the slide, so text stays text and pictures stay sharp. A thin
 * frame marks each slide, its number sits under its right edge, and where the slide leaves
 * room on the right, ruled lines give space for notes. The deck's title heads
 * every page, above its first slide. Links and bookmarks move with their slides.
 * @param doc {pdf.Document} the slide document from `document`
 * @param s {theme.Stage} the stage the slides were printed at
 * @param title {string} the title over each page's first slide, "" for none
 * @param label {pdf.PageLabel} the handout's running footer
 * @return {pdf.Document} the handout document
 */
export func handout(
    doc as pdf.Document,
    s as theme.Stage,
    title as string,
    label as pdf.PageLabel) as pdf.Document {
    return handoutWith($doc, $s, $title, $label, [], pdf.LoadedFont{});
}

/**
 * A handout with each slide's speaker notes printed beside it.
 *
 * The notes take the top of the column the ruled lines are drawn in, wrapped to
 * its width in a small sans-serif, and the lines fill the room left below them,
 * for the reader's own notes. Notes longer than the slide is tall are cut, the
 * last line ending in "...". Where a ratio leaves no column, nothing is printed
 * beside the slides, as with `handout`.
 * @param doc {pdf.Document} the slide document from `document`, one page per
 *     slide; render it without notes, since they are printed beside it
 * @param s {theme.Stage} the stage the slides were printed at
 * @param title {string} the title over each page's first slide, "" for none
 * @param label {pdf.PageLabel} the handout's running footer
 * @param notes {list of string} each slide's notes, by slide; "" or a missing
 *     entry leaves that slide's column ruled only
 * @param face {pdf.LoadedFont} the font for a title or notes the standard
 *     fonts cannot draw (`Laid.face`), no name for none
 * @return {pdf.Document} the handout document
 */
export func handoutWith(
    doc as pdf.Document,
    s as theme.Stage,
    title as string,
    label as pdf.PageLabel,
    notes as list of string,
    face as pdf.LoadedFont) as pdf.Document {
    def top as int init HANDOUT_HEIGHT - HANDOUT_MARGIN;
    def heading as Drawn init fitTitle(drawn(strings.trim($title), $face));
    if ($heading.text != "") {
        $top = $top - HANDOUT_TITLE_SPACE;
    }
    def usableW as int init HANDOUT_WIDTH - 2 * HANDOUT_MARGIN;
    def scale as float init slotHeight($top) / convert.toFloat($s.pageHeight);
    if (convert.toFloat($s.pageWidth) * $scale > convert.toFloat($usableW)) {
        $scale = convert.toFloat($usableW) / convert.toFloat($s.pageWidth);
    }
    def w as float init convert.toFloat($s.pageWidth) * $scale;
    def h as float init convert.toFloat($s.pageHeight) * $scale;
    def x as float init convert.toFloat(HANDOUT_MARGIN);
    def notesX as float init $x + $w + convert.toFloat(HANDOUT_GAP);
    def withNotes as bool init convert.toFloat(HANDOUT_WIDTH - HANDOUT_MARGIN) -
        $notesX >=
        convert.toFloat(HANDOUT_NOTES_MIN);
    def g as Slots init Slots{
        scale: $scale,
        x: $x,
        w: $w,
        h: $h,
        top: $top,
        notesX: $notesX,
        withNotes: $withNotes,
        heading: $heading
    };
    def pages as list of pdf.Page init [];
    def sheets as int init (len($doc.pages) + HANDOUT_PER_PAGE - 1) // HANDOUT_PER_PAGE;
    for (def n in 0..$sheets) {
        $pages[] = sheetOf($doc, $n, $g, $s, $notes, $face);
    }
    def marks as list of pdf.OutlineEntry init [];
    for (def m in $doc.outline) {
        def moved as pdf.OutlineEntry init $m;
        $moved.page = $m.page // HANDOUT_PER_PAGE;
        $moved.y = place(slotY($m.page % HANDOUT_PER_PAGE, $h, $top), $m.y, $scale);
        $marks[] = $moved;
    }
    def out as pdf.Document init $doc;
    $out.pages = $pages;
    $out.outline = $marks;
    $out.headerOn = false;
    $out.footerOn = false;
    if ($label.left != "" or $label.right != "") {
        $out = pdf.setFooter($out, $label);
    }
    return $out;
}

# Where a handout page puts its slides: the scale and left edge they are drawn
# at, their size, the top of the first, where the notes column starts and
# whether there is one, and the title over the page ("" for none).
def struct Slots {
    scale as float,
    x as float,
    w as float,
    h as float,
    top as int,
    notesX as float,
    withNotes as bool,
    heading as Drawn
};

# sheetOf is handout page n: its slides, each with its frame and its notes
# column, the title over them, and each slide's number under it.
func sheetOf(
    doc as pdf.Document,
    n as int,
    g as Slots,
    s as theme.Stage,
    notes as list of string,
    face as pdf.LoadedFont) {
    def sheet as pdf.Page init pdf.page(HANDOUT_WIDTH, HANDOUT_HEIGHT);
    def body as string init "";
    def fonts as list of string init [];
    def glyphs as list of pdf.GlyphUse init [];
    def links as list of pdf.LinkAnnot init [];
    def written as list of NoteLine init [];
    def count as int init 0;
    for (def k in 0..HANDOUT_PER_PAGE) {
        def i as int init $n * HANDOUT_PER_PAGE + $k;
        if ($i >= len($doc.pages)) {
            break;
        }
        $count = $count + 1;
        def pg as pdf.Page init $doc.pages[$i];
        def y as float init slotY($k, $g.h, $g.top);
        $body = $body + "q\n" + num($g.scale) + " 0 0 " + num($g.scale) + " " + num($g.x) + " " +
            num($y) + " cm\n0 0 " + convert.toString($s.pageWidth) + " " +
            convert.toString($s.pageHeight) + " re W n\n" + $pg.content + "\nQ\n";
        $body = $body + "q 0.5 w 0.6 0.6 0.6 RG " + num($g.x) + " " + num($y) + " " + num($g.w) +
            " " + num($g.h) + " re S Q\n";
        if ($g.withNotes) {
            def col as Column init noteColumn(
                drawn(noteAt($notes, $i), $face),
                $g.notesX,
                $y,
                $g.h);
            $body = $body + $col.ops;
            $written = lists.concat($written, $col.lines);
        }
        $fonts = withFonts($fonts, $pg.fonts);
        $glyphs = lists.concat($glyphs, $pg.glyphUses);
        for (def a in $pg.annots) {
            $links[] = pdf.LinkAnnot{
                x: place($g.x, $a.x, $g.scale),
                y: place($y, $a.y, $g.scale),
                width: place(0.0, $a.width, $g.scale),
                height: place(0.0, $a.height, $g.scale),
                uri: $a.uri
            };
        }
    }
    $sheet.content = $body;
    $sheet.fonts = $fonts;
    $sheet.glyphUses = $glyphs;
    $sheet.annots = $links;
    return sheetText($sheet, $n, $count, $g, $written);
}

# withFonts is `fonts` with the fonts of `more` it does not name yet added.
func withFonts(fonts as list of string, more as list of string) {
    def out as list of string init $fonts;
    for (def f in $more) {
        if (not lists.contains($out, $f)) {
            $out[] = $f;
        }
    }
    return $out;
}

# sheetText draws the text of handout page n over its slides: the title, the
# lines of notes, and each of its `count` slides' numbers.
func sheetText(sheet as pdf.Page, n as int, count as int, g as Slots, written as list of NoteLine) {
    def out as pdf.Page init $sheet;
    if ($g.heading.text != "") {
        $out = pdf.color($out, 40, 40, 40);
        $out = put(
            $out,
            HANDOUT_MARGIN,
            HANDOUT_HEIGHT - HANDOUT_MARGIN - HANDOUT_TITLE_SIZE,
            "Helvetica-Bold",
            HANDOUT_TITLE_SIZE,
            $g.heading);
    }
    if (len($written) > 0) {
        $out = pdf.color($out, 50, 50, 50);
        for (def line in $written) {
            $out = put($out, $line.x, $line.y, "Helvetica", HANDOUT_NOTE_SIZE, $line.text);
        }
    }
    $out = pdf.color($out, 110, 110, 110);
    # Each slide's number sits under its right edge, clear of the footer
    # text that starts at the left margin under the last slide.
    for (def k in 0..$count) {
        def y as float init slotY($k, $g.h, $g.top);
        def shown as string init convert.toString($n * HANDOUT_PER_PAGE + $k + 1);
        $out = pdf.text(
            $out,
            convert.toInt(math.round($g.x + $g.w - pdf.measureText("Helvetica", 7, $shown))),
            math.trunc($y) - 10,
            "Helvetica",
            7,
            $shown);
    }
    return $out;
}

# put draws a text in its embedded font, or in `std` when it has none.
func put(pg as pdf.Page, x as int, y as int, std as string, size as int, what as Drawn) {
    if ($what.face.name == "") {
        return pdf.text($pg, $x, $y, $std, $size, $what.text);
    }
    return pdf.textUnicode($pg, $x, $y, $what.face, $size, $what.text);
}

# widthOf is a text's width in the font `put` draws it in.
func widthOf(std as string, size as int, what as Drawn) {
    if ($what.face.name == "") {
        return pdf.measureText($std, $size, $what.text);
    }
    return pdf.measureTextUnicode($what.face, $size, $what.text);
}

# One line of notes on a handout sheet, placed in points.
def struct NoteLine {
    x as int,
    y as int,
    text as Drawn
};

# What one slide's column holds: the ruled-line drawing operators, and the
# lines of notes to print over them.
def struct Column {
    ops as string,
    lines as list of NoteLine
};

# noteAt is slide i's notes, or "" past the end of the list.
func noteAt(notes as list of string, i as int) {
    if ($i < len($notes)) {
        return $notes[$i];
    }
    return "";
}

# noteColumn lays one slide's notes out at the top of its column, from notesX
# to the right margin beside a slide whose bottom edge is at y and which is h
# points high, and rules the room left below them.
func noteColumn(note as Drawn, notesX as float, y as float, h as float) {
    def text as list of string init noteLayout(
        $note,
        convert.toFloat(HANDOUT_WIDTH - HANDOUT_MARGIN) - $notesX,
        $h);
    def lines as list of NoteLine init [];
    for (def j in 0..len($text)) {
        $lines[] = NoteLine{
            x: convert.toInt(math.round($notesX)),
            y: convert.toInt(math.round($y + $h)) - HANDOUT_NOTE_SIZE - $j * HANDOUT_NOTE_LEADING,
            text: Drawn{text: $text[$j], face: $note.face}
        };
    }
    def used as float init 0.0;
    if (len($text) > 0) {
        $used = convert.toFloat(len($text) * HANDOUT_NOTE_LEADING) +
            convert.toFloat(HANDOUT_NOTE_LEADING) / 2.0;
    }
    return Column{ops: noteLines($notesX, $y, $h - $used), lines: $lines};
}

/**
 * Speaker notes as the lines a handout prints beside a slide.
 *
 * The notes are plain text here: a blank line starts a paragraph, other line
 * breaks are spaces, and a paragraph is wrapped to `width` at
 * `HANDOUT_NOTE_SIZE`. A word wider than the column is broken where it has to
 * be. Lines that do not fit `height` are dropped, the last one kept ending in
 * "...".
 * @param notes {Drawn} the slide's notes and their font
 * @param width {float} the column width, in points
 * @param height {float} the room down the column, in points
 * @return {list of string} the lines, top to bottom
 */
export func noteLayout(notes as Drawn, width as float, height as float) as list of string {
    def out as list of string init [];
    def room as int init convert.toInt(math.floor($height / convert.toFloat(HANDOUT_NOTE_LEADING)));
    if ($room <= 0 or strings.trim($notes.text) == "") {
        return $out;
    }
    def all as list of string init [];
    for (def para in paragraphs($notes.text)) {
        if (len($all) > $room) {
            break;
        }
        if (len($all) > 0) {
            $all[] = "";
        }
        # One line past the room is enough to know the notes are cut.
        for (def line in wrapped($para, $width, $room, $notes.face)) {
            $all[] = $line;
        }
    }
    if (len($all) <= $room) {
        return $all;
    }
    $out = $all[..$room];
    def cs as list of string init strings.chars($out[$room - 1]);
    def m as Measure init Measure{
        font: "Helvetica",
        size: HANDOUT_NOTE_SIZE,
        room: $width,
        trim: false,
        face: $notes.face
    };
    $out[$room - 1] = strings.trim(strings.join($cs[..fitCount($cs, 0, "...", $m)], "")) + "...";
    return $out;
}

# paragraphs splits notes at blank lines and joins each paragraph's lines.
func paragraphs(text as string) {
    def out as list of string init [];
    def current as list of string init [];
    for (def line in strings.split($text, "\n")) {
        def bare as string init strings.trim($line);
        if ($bare == "") {
            if (len($current) > 0) {
                $out[] = strings.join($current, " ");
                $current = [];
            }
            continue;
        }
        $current[] = $bare;
    }
    if (len($current) > 0) {
        $out[] = strings.join($current, " ");
    }
    return $out;
}

# fits says whether text is no wider than width at the notes' size.
func fits(text as Drawn, width as float) {
    return widthOf("Helvetica", HANDOUT_NOTE_SIZE, $text) <= $width;
}

/**
 * One paragraph of notes broken into lines no wider than `width` at
 * `HANDOUT_NOTE_SIZE`. A word wider than the column is broken where it has to
 * be, each piece as long as fits (`fitCount`), so a long word costs a few
 * measurements per line rather than one per character.
 * @param para {string} the paragraph, one line of text
 * @param width {float} the column width, in points
 * @param most {int} stop once more than this many lines are made
 * @param face {pdf.LoadedFont} the embedded font, no name for Helvetica
 * @return {list of string} the lines, at most `most + 1` of them
 */
export func wrapped(
    para as string,
    width as float,
    most as int,
    face as pdf.LoadedFont) as list of string {
    def out as list of string init [];
    def line as string init "";
    def m as Measure init Measure{
        font: "Helvetica",
        size: HANDOUT_NOTE_SIZE,
        room: $width,
        trim: false,
        face: $face
    };
    for (def word in strings.split($para, " ")) {
        if (len($out) > $most) {
            return $out;
        }
        if ($word == "") {
            continue;
        }
        def tried as string init $word;
        if ($line != "") {
            $tried = $line + " " + $word;
        }
        if (fits(Drawn{text: $tried, face: $face}, $width)) {
            $line = $tried;
            continue;
        }
        if ($line != "") {
            $out[] = $line;
        }
        def pieces as list of string init brokenWord($word, $m, $most - len($out));
        $line = $pieces[len($pieces) - 1];
        $out = lists.concat($out, $pieces[..len($pieces) - 1]);
    }
    if ($line != "" and len($out) <= $most) {
        $out[] = $line;
    }
    return $out;
}

# brokenWord is a word wider than the column in pieces, each as long as fits,
# then the rest, which fits or is one character: at most `most + 2` entries.
func brokenWord(word as string, m as Measure, most as int) {
    def out as list of string init [];
    def cs as list of string init strings.chars($word);
    def at as int init 0;
    while (len($cs) - $at > 1 and len($out) <= $most) {
        def k as int init fitCount($cs, $at, "", $m);
        if ($k >= len($cs) - $at) {
            break;
        }
        if ($k < 1) {
            $k = 1;
        }
        $out[] = strings.join($cs[$at..$at + $k], "");
        $at = $at + $k;
    }
    $out[] = strings.join($cs[$at..], "");
    return $out;
}

/**
 * How text is measured against the room it has.
 * @field font {string} a standard-14 font name
 * @field size {int} the size in points
 * @field room {float} the width available, in points
 * @field trim {bool} measure each prefix with its surrounding blanks trimmed
 * @field face {pdf.LoadedFont} an embedded font used instead, no name for none
 */
export def struct Measure {
    font as string,
    size as int,
    room as float,
    trim as bool,
    face as pdf.LoadedFont
};

/**
 * The most characters of `chars`, from `from` on, that fit the room with
 * `suffix` after them; 0 when none does. A longer prefix never measures
 * narrower, so the count is found by doubling and then halving: a few dozen
 * measurements however long the text, where shortening it one character at a
 * time measured once per character.
 * @param chars {list of string} the text, as characters
 * @param from {int} where the prefix starts
 * @param suffix {string} text that follows the prefix, such as "..."
 * @param m {Measure} the font, size and room
 * @return {int} how many characters fit
 */
export func fitCount(chars as list of string, from as int, suffix as string, m as Measure) as int {
    def n as int init len($chars) - $from;
    # `lo` characters fit; `hi` do not, or run past the end.
    def lo as int init 0;
    def step as int init 16;
    while ($step <= $n and fitsPrefix($chars, $from, $step, $suffix, $m)) {
        $lo = $step;
        $step = $step * 2;
    }
    def hi as int init $step;
    if ($hi > $n + 1) {
        $hi = $n + 1;
    }
    while ($hi - $lo > 1) {
        def mid as int init ($lo + $hi) // 2;
        if (fitsPrefix($chars, $from, $mid, $suffix, $m)) {
            $lo = $mid;
        } else {
            $hi = $mid;
        }
    }
    return $lo;
}

# fitsPrefix says whether `k` characters from `from`, then `suffix`, fit.
func fitsPrefix(chars as list of string, from as int, k as int, suffix as string, m as Measure) {
    def text as string init strings.join($chars[$from..$from + $k], "");
    if ($m.trim) {
        $text = strings.trim($text);
    }
    return widthOf($m.font, $m.size, Drawn{text: $text + $suffix, face: $m.face}) <= $m.room;
}

# slotHeight is the height one slide may take on a handout page whose slides
# start at `top`.
func slotHeight(top as int) {
    def free as int init $top - HANDOUT_MARGIN - HANDOUT_GAP -
        (HANDOUT_PER_PAGE - 1) * HANDOUT_GAP;
    return convert.toFloat($free) / convert.toFloat(HANDOUT_PER_PAGE);
}

# slotY is the bottom edge of the k-th slide on a handout page whose slides are
# h points high and start at `top`.
func slotY(k as int, h as float, top as int) {
    def step as float init slotHeight($top) + convert.toFloat(HANDOUT_GAP);
    return convert.toFloat($top) - convert.toFloat($k) * $step - $h;
}

# place maps a slide coordinate onto the handout: origin plus the scaled value,
# rounded to whole points as link rectangles and bookmarks need.
func place(origin as float, v as int, scale as float) {
    return convert.toInt(math.round($origin + convert.toFloat($v) * $scale));
}

# noteLines draws light ruled lines from notesX to the right margin, over the
# height of a slide whose bottom edge is at y.
func noteLines(notesX as float, y as float, h as float) {
    def right as string init num(convert.toFloat(HANDOUT_WIDTH - HANDOUT_MARGIN));
    def out as string init "q 0.5 w 0.82 0.82 0.82 RG\n";
    def at as float init $y + $h - convert.toFloat(HANDOUT_LINE_STEP);
    while ($at >= $y) {
        $out = $out + num($notesX) + " " + num($at) + " m " + $right + " " + num($at) + " l S\n";
        $at = $at - convert.toFloat(HANDOUT_LINE_STEP);
    }
    return $out + "Q\n";
}

# fitTitle shortens a title that would not fit the page width, ending it in
# "...".
func fitTitle(heading as Drawn) {
    def title as string init $heading.text;
    def room as int init HANDOUT_WIDTH - 2 * HANDOUT_MARGIN;
    if ($title == "" or widthOf("Helvetica-Bold", HANDOUT_TITLE_SIZE, $heading) <= $room) {
        return $heading;
    }
    def cs as list of string init strings.chars($title);
    def keep as int init fitCount(
        $cs,
        0,
        "...",
        Measure{
            font: "Helvetica-Bold",
            size: HANDOUT_TITLE_SIZE,
            room: convert.toFloat($room),
            trim: true,
            face: $heading.face
        });
    if ($keep < 1) {
        $keep = 1;
    }
    return Drawn{text: strings.trim(strings.join($cs[..$keep], "")) + "...", face: $heading.face};
}

# num writes a non-negative coordinate with at most three decimals, the way a
# content stream takes it.
func num(v as float) {
    def milli as int init convert.toInt(math.round($v * 1000.0));
    def whole as int init $milli // 1000;
    def frac as int init $milli % 1000;
    if ($frac == 0) {
        return convert.toString($whole);
    }
    def digits as string init convert.toString($frac);
    while (len($digits) < 3) {
        $digits = "0" + $digits;
    }
    while (strings.endsWith($digits, "0")) {
        $digits = $digits[..len($digits) - 1];
    }
    return convert.toString($whole) + "." + $digits;
}

/**
 * The handout's title: the deck's own, printed above each page's first slide.
 * @param deck {slides.Deck} the deck being rendered
 * @return {string} the title, "" when the deck has none
 */
export func handoutTitle(deck as slides.Deck) as string {
    return strings.trim($deck.title);
}

/**
 * The handout's footer: the caller's `--footer` text on the left (the title
 * already heads the page), and page numbers on the right, always, since a
 * printed handout needs them to be put back in order.
 * @param deck {slides.Deck} the deck being rendered
 * @param opts {Options} the caller's options
 * @return {pdf.PageLabel} the footer for every handout page
 */
export func handoutFooter(deck as slides.Deck, opts as Options) as pdf.PageLabel {
    def out as pdf.PageLabel init footer($deck, $opts);
    $out.left = pdf.toWinAnsi(strings.trim($opts.footer), "?");
    $out.right = "%page% / %pages%";
    $out.size = 8;
    $out.red = 110;
    $out.green = 110;
    $out.blue = 110;
    return $out;
}

/**
 * The running footer: the deck's own label on the left, pages on the right.
 *
 * The label is drawn in a standard font, which encodes only WinAnsi, so a
 * character outside it becomes `?` the way body text does; left as written it
 * would fail the whole PDF.
 * @param deck {slides.Deck} the deck being rendered
 * @param opts {Options} the caller's options
 * @return {pdf.PageLabel} the footer to attach, blank when both halves are off
 */
export func footer(deck as slides.Deck, opts as Options) as pdf.PageLabel {
    def out as pdf.PageLabel init pdf.pageLabel();
    $out.left = pdf.toWinAnsi(footerText($deck, $opts), "?");
    if ($opts.numbers) {
        $out.right = "%page% / %pages%";
    }
    return $out;
}

/**
 * Whether code blocks are highlighted: the caller's option, and the deck's
 * `highlight:` front-matter key, which is checked even when the option is off.
 * @param deck {slides.Deck} the deck being rendered
 * @param opts {Options} the caller's options
 * @return {bool} true when both allow it
 * @throws {Error} kind "highlight" when the deck's value is not true or false
 */
export func pickHighlight(deck as slides.Deck, opts as Options) as bool {
    def wanted as bool init slides.highlighted($deck.meta);
    return $opts.highlight and $wanted;
}

/**
 * One line of a code block as the PDF draws it, with a colour per character.
 * @field chars {list of string} the line's characters, as the layout draws them
 *     (a character the fonts cannot encode already replaced)
 * @field colours {list of string} per character, the content-stream operator
 *     that sets its colour (`r g b rg`)
 * @field italic {list of bool} per character, whether it is set oblique (a comment)
 */
export def struct PaintLine {
    chars as list of string,
    colours as list of string,
    italic as list of bool
};

/**
 * One code block's colouring, in the order the layout draws the blocks.
 *
 * `lines` holds a colour per character, which for a deck of code is many times
 * the deck's size, so the layout's own plan leaves it empty and keeps the
 * block's source instead: `paintCode` colours a block when it reaches its
 * panel, and lets it go at the next.
 * @field coloured {bool} false for a block in no known language, left as laid out
 * @field lines {list of PaintLine} the block's lines, empty until they are needed
 * @field lang {string} the fence's language tag
 * @field text {string} the block's source
 */
export def struct Painted {
    coloured as bool,
    lines as list of PaintLine,
    lang as string,
    text as string
};

/**
 * Every code block's colouring, in document order, and what a block whose
 * `lines` are empty is coloured with when its panel is reached. A struct, so
 * passing it borrows the nested lists rather than copying them.
 * @field blocks {list of Painted} one entry per code block
 * @field colours {theme.Syntax} the token colours to draw with
 * @field unencodable {string} the layout's stand-in for an unencodable character
 * @field classes {map of string to string} class strings the slideshow already
 *     made (`Options.classes`)
 */
export def struct Plan {
    blocks as list of Painted,
    colours as theme.Syntax,
    unencodable as string,
    classes as map of string to string
};

/**
 * Work out how every code block in a tree is to be coloured.
 *
 * The tree is walked in the order the layout draws it, so the n-th entry is
 * the n-th code panel on the pages. A block in a language `highlight` does
 * not know still has an entry, uncoloured, so the count stays in step.
 * @param tree {doctree.Node} the parsed deck
 * @param colours {theme.Syntax} the token colours to draw with
 * @param unencodable {string} what the layout draws for a character the fonts
 *     cannot encode
 * @return {list of Painted} one entry per code block
 */
export func paintPlan(
    tree as doctree.Node,
    colours as theme.Syntax,
    unencodable as string) as list of Painted {
    def out as list of Painted init [];
    for (def p in blocksOf($tree)) {
        def full as Painted init $p;
        if ($p.coloured) {
            $full.lines = paintLines($p.text, $p.lang, $colours, $unencodable);
        }
        $out[] = $full;
    }
    return $out;
}

# blocksOf is every code block below a node, in document order, with its
# source and whether it is coloured, its lines left for `paintCode` to fill.
func blocksOf(tree as doctree.Node) {
    def out as list of Painted init [];
    for (def block in codeNodes($tree)) {
        $out[] = Painted{
            coloured: highlight.handles($block.lang),
            lines: [],
            lang: $block.lang,
            text: $block.text
        };
    }
    return $out;
}

/**
 * Every code block below a node, in document order.
 * @param node {doctree.Node} the subtree to walk
 * @return {list of doctree.Node} the `code` nodes
 */
export func codeNodes(node as doctree.Node) as list of doctree.Node {
    def out as list of doctree.Node init [];
    if ($node.kind == "code") {
        $out[] = $node;
    }
    for (def child in $node.children) {
        for (def found in codeNodes($child)) {
            $out[] = $found;
        }
    }
    return $out;
}

/**
 * Colour one code block's lines, split where the layout splits them.
 * @param text {string} the block's source
 * @param lang {string} its fence's language tag
 * @param colours {theme.Syntax} the token colours to draw with
 * @param unencodable {string} the layout's stand-in for an unencodable character
 * @return {list of PaintLine} one entry per source line
 */
export func paintLines(
    text as string,
    lang as string,
    colours as theme.Syntax,
    unencodable as string) as list of PaintLine {
    return paintRuns(highlight.tokens($text, $lang), $colours, $unencodable);
}

# paintRuns is `paintLines` over runs `highlight.tokens` already split.
func paintRuns(runs as list of highlight.Token, colours as theme.Syntax, unencodable as string) {
    def ops as map of string to string init {};
    def lines as list of PaintLine init [PaintLine{chars: [], colours: [], italic: []}];
    for (def t in $runs) {
        if (not maps.has($ops, $t.cls)) {
            $ops[$t.cls] = colourOp(theme.tokenColour($colours, $t.cls));
        }
        def op as string init $ops[$t.cls];
        def slanted as bool init $t.cls == "comment";
        for (def ch in strings.chars($t.text)) {
            if ($ch == "\n") {
                $lines[] = PaintLine{chars: [], colours: [], italic: []};
                continue;
            }
            def last as int init len($lines) - 1;
            # The layout replaces what the fonts cannot draw, so the colours
            # follow the characters it really draws. One an embedded font draws
            # is counted by `faceRun`, so what stands for it here is not read.
            for (def drawn in strings.chars(pdf.toWinAnsi($ch, $unencodable))) {
                $lines[$last].chars[] = $drawn;
                $lines[$last].colours[] = $op;
                $lines[$last].italic[] = $slanted;
            }
        }
    }
    return $lines;
}

/**
 * The content-stream operator that sets a fill colour, as `pdf` writes it.
 * @param hex {string} the colour, "" for the text colour (black)
 * @return {string} the `r g b rg` line, without its newline
 */
export func colourOp(hex as string) as string {
    def c as theme.Rgb init theme.Rgb{red: 0, green: 0, blue: 0};
    if ($hex != "") {
        $c = theme.hexRgb($hex);
    }
    return colourLines($c)[0];
}

/**
 * The two content-stream lines `pdf.color` writes for a colour: fill, then stroke.
 * @param c {theme.Rgb} the colour
 * @return {list of string} the `rg` line and the `RG` line
 */
func colourLines(c as theme.Rgb) {
    def pg as pdf.Page init pdf.color(pdf.page(1, 1), $c.red, $c.green, $c.blue);
    return strings.split(strings.trimRight($pg.content), "\n");
}

/**
 * One character as it appears inside a PDF string literal, the way `pdf`
 * escapes text for a standard font: WinAnsi bytes, with `\`, `(`, `)` and
 * every byte outside printable ASCII escaped.
 * @param ch {string} one character the standard fonts can encode
 * @return {string} its escaped form
 */
export func pdfChar(ch as string) as string {
    def parts as list of string init [];
    for (def b in encoding.encode("windows-1252", $ch)) {
        if ($b == 92) {
            $parts[] = "\\\\";
        } elseif ($b == 40) {
            $parts[] = "\\(";
        } elseif ($b == 41) {
            $parts[] = "\\)";
        } elseif ($b == 13) {
            $parts[] = "\\r";
        } elseif ($b == 10) {
            $parts[] = "\\n";
        } elseif ($b < 32 or $b >= 127) {
            $parts[] = "\\" + convert.toString(($b >> 6) & 7) + convert.toString(($b >> 3) & 7) +
                convert.toString($b & 7);
        } else {
            $parts[] = convert.fromCodepoint($b);
        }
    }
    return strings.join($parts, "");
}

/**
 * What `paintCode` writes with, worked out once per document.
 * @field mark {list of string} the two colour lines of a `CODE_MARK` panel
 * @field shade {list of string} the two colour lines of the real panel shade
 * @field black {string} the operator that sets the text colour back to black
 * @field fontLine {string} the mono font at body size, as the layout selects it
 * @field slantLine {string} the oblique mono font at body size, "" when the mono
 *     font has no oblique face
 */
export def struct Ink {
    mark as list of string,
    shade as list of string,
    black as string,
    fontLine as string,
    slantLine as string
};

/**
 * Where `paintCode` is in the plan, carried from page to page.
 * @field next {int} the index of the next code panel to be met
 * @field active {bool} whether the runs being read belong to a coloured block
 * @field block {int} the block being read
 * @field line {int} the line of that block the next run continues
 * @field at {int} the character of that line the next run starts at
 * @field slanted {bool} whether the page being painted uses the oblique face
 * @field lines {list of PaintLine} the lines of the block being read
 */
export def struct Cursor {
    next as int,
    active as bool,
    block as int,
    line as int,
    at as int,
    slanted as bool,
    lines as list of PaintLine
};

/**
 * The colours and fonts `paintCode` writes with.
 * @param lay {doctree.PdfOptions} the layout options, for the mono font and size
 * @param real {doctree.Fill} the shade the panels really have
 * @return {Ink} the operators, ready to write
 */
export func ink(lay as doctree.PdfOptions, real as doctree.Fill) as Ink {
    def size as string init convert.toString($lay.bodySize);
    def out as Ink init Ink{
        mark: colourLines(theme.hexRgb(CODE_MARK)),
        shade: colourLines(theme.Rgb{red: $real.r, green: $real.g, blue: $real.b}),
        black: colourOp(""),
        fontLine: "/" + $lay.monoFont + " " + $size + " Tf",
        slantLine: ""
    };
    if (not $real.on) {
        $out.shade = colourLines(theme.Rgb{red: 0, green: 0, blue: 0});
    }
    if ($lay.monoFont == "Courier") {
        $out.slantLine = "/Courier-Oblique " + $size + " Tf";
    }
    return $out;
}

/**
 * How far one drawn run reaches into the line it continues.
 * @param pl {PaintLine} the line the run belongs to
 * @param at {int} the character the run starts at
 * @param payload {string} the run's text as the content stream holds it, escaped
 * @return {int} the index just past the run's last character, -1 when the run
 *     is not the next piece of the line
 */
export func runEnd(pl as PaintLine, at as int, payload as string) as int {
    def acc as string init "";
    def k as int init $at;
    while ($k < len($pl.chars) and len($acc) < len($payload)) {
        $acc = $acc + pdfChar($pl.chars[$k]);
        $k = $k + 1;
    }
    if ($acc != $payload or ($payload == "" and $at < len($pl.chars))) {
        return -1;
    }
    return $k;
}

/**
 * The operators that draw characters `first` to `stop` of a line, one `Tj` per
 * run of one colour and slant, after the run's `BT`, font and position lines.
 * @param pl {PaintLine} the line
 * @param first {int} the first character
 * @param stop {int} the index just past the last
 * @param pen {Ink} the operators to write with
 * @return {list of string} the lines that replace the run's `Tj` line
 */
export func drawRun(pl as PaintLine, first as int, stop as int, pen as Ink) as list of string {
    def out as list of string init [];
    def current as string init "";
    def oblique as bool init false;
    def r as int init $first;
    while ($r < $stop) {
        def op as string init $pl.colours[$r];
        def it as bool init $pl.italic[$r] and $pen.slantLine != "";
        def e as int init $r;
        def text as list of string init [];
        while ($e < $stop and $pl.colours[$e] == $op and
            ($pl.italic[$e] and $pen.slantLine != "") == $it) {
            $text[] = pdfChar($pl.chars[$e]);
            $e = $e + 1;
        }
        if ($op != $current) {
            $out[] = $op;
            $current = $op;
        }
        if ($it != $oblique) {
            $out[] = slantOrNot($pen, $it);
            $oblique = $it;
        }
        $out[] = "(" + strings.join($text, "") + ") Tj";
        $r = $e;
    }
    if ($stop == $first) {
        $out[] = "() Tj";
    }
    if ($current != "" and $current != $pen.black) {
        $out[] = $pen.black;
    }
    return $out;
}

/**
 * The font line for an oblique or an upright run.
 * @param pen {Ink} the operators to write with
 * @param oblique {bool} whether the run is a comment
 * @return {string} the `Tf` line
 */
func slantOrNot(pen as Ink, oblique as bool) {
    if ($oblique) {
        return $pen.slantLine;
    }
    return $pen.fontLine;
}

/**
 * Whether the content lines from `i` are one text run in the mono font at
 * body size: `BT`, the font, the position, one `(...) Tj`, `ET`.
 * @param src {list of string} a page's content lines
 * @param i {int} where the run would start
 * @param pen {Ink} for the font line to match
 * @return {bool} true for such a run
 */
func isMonoRun(src as list of string, i as int, pen as Ink) {
    if ($i + 4 >= len($src) or $src[$i] != "BT" or $src[$i + 4] != "ET") {
        return false;
    }
    return $src[$i + 1] == $pen.fontLine and strings.startsWith($src[$i + 3], "(") and
        strings.endsWith($src[$i + 3], ") Tj");
}

/** What the resource names of the embedded fonts start with. */
export def const FACE as string init "Cantrip";

/**
 * How many characters an embedded font draws in the content lines from `i`:
 * `BT`, the font, the position, one `<...> Tj` of four digits a glyph, `ET`.
 * @param src {list of string} a page's content lines
 * @param i {int} where the run would start
 * @return {int} the number of characters, 0 when this is no such run
 */
export func faceRun(src as list of string, i as int) as int {
    if ($i + 4 >= len($src) or $src[$i] != "BT" or $src[$i + 4] != "ET") {
        return 0;
    }
    def tj as string init $src[$i + 3];
    if (not strings.startsWith($src[$i + 1], "/" + FACE) or not strings.startsWith($tj, "<") or
        not strings.endsWith($tj, "> Tj")) {
        return 0;
    }
    return (len($tj) - 5) // 4;
}

# linesOf is a block's lines: as the plan holds them, or coloured now from its
# source, with the class string the slideshow made when there is one.
func linesOf(p as Painted, plan as Plan) {
    if (not $p.coloured or len($p.lines) > 0) {
        return $p.lines;
    }
    return paintRuns(
        highlight.tokensIn($plan.classes, $p.text, $p.lang),
        $plan.colours,
        $plan.unencodable);
}

/**
 * Start the next block at a code panel.
 * @param c {Cursor} where painting is
 * @param plan {Plan} the colouring of every block
 * @return {Cursor} the cursor at the start of the panel's block
 */
func enterPanel(c as Cursor, plan as Plan) {
    def out as Cursor init $c;
    $out.active = false;
    if ($c.next < len($plan.blocks)) {
        $out.block = $c.next;
        $out.lines = linesOf($plan.blocks[$c.next], $plan);
        $out.active = $plan.blocks[$c.next].coloured and len($out.lines) > 0;
        $out.line = 0;
        $out.at = 0;
    }
    $out.next = $c.next + 1;
    return $out;
}

/**
 * The result of painting one page.
 * @field lines {list of string} the page's new content lines
 * @field cursor {Cursor} where painting goes on from on the next page
 */
export def struct PagePaint {
    lines as list of string,
    cursor as Cursor
};

/**
 * Paint the code on one page's content lines.
 * @param src {list of string} the page's content, split into lines
 * @param plan {Plan} the colouring of every block
 * @param pen {Ink} the operators to write with
 * @param start {Cursor} where painting stands as the page begins
 * @return {PagePaint} the new lines and where painting stands after them
 */
export func paintPage(
    src as list of string,
    plan as Plan,
    pen as Ink,
    start as Cursor) as PagePaint {
    def c as Cursor init $start;
    def out as list of string init [];
    def i as int init 0;
    while ($i < len($src)) {
        if ($i + 1 < len($src) and $src[$i] == $pen.mark[0] and $src[$i + 1] == $pen.mark[1]) {
            $out[] = $pen.shade[0];
            $out[] = $pen.shade[1];
            $c = enterPanel($c, $plan);
            $i = $i + 2;
            continue;
        }
        def glyphs as int init 0;
        if ($c.active) {
            $glyphs = faceRun($src, $i);
        }
        if ($glyphs > 0 and $c.at + $glyphs <= len($c.lines[$c.line].chars)) {
            # One font line and one position: the colour goes in per character
            # run, as for the mono font, but upright, the face has no oblique.
            $out[] = "BT";
            $out[] = $src[$i + 1];
            $out[] = $src[$i + 2];
            for (def op in faceOps($c.lines[$c.line], $c.at, $src[$i + 3], $glyphs)) {
                $out[] = $op;
            }
            $out[] = $pen.black;
            $out[] = "ET";
            $c = moved($c, $c.at + $glyphs);
            $i = $i + 5;
            continue;
        }
        if (not $c.active or not isMonoRun($src, $i, $pen)) {
            $out[] = $src[$i];
            $i = $i + 1;
            continue;
        }
        def pl as PaintLine init $c.lines[$c.line];
        def tj as string init $src[$i + 3];
        def k as int init runEnd($pl, $c.at, $tj[1..len($tj) - 4]);
        if ($k < 0) {
            # Not the text expected: leave the rest of this block as laid out.
            $c.active = false;
            continue;
        }
        $out[] = "BT";
        $out[] = $pen.fontLine;
        $out[] = $src[$i + 2];
        for (def op in drawRun($pl, $c.at, $k, $pen)) {
            $out[] = $op;
            $c.slanted = $c.slanted or $op == $pen.slantLine;
        }
        $out[] = "ET";
        $c = moved($c, $k);
        $i = $i + 5;
    }
    return PagePaint{lines: $out, cursor: $c};
}

# moved is the cursor at character `k` of its line, or at the start of the
# next line when the line ends there.
func moved(c as Cursor, k as int) {
    def out as Cursor init $c;
    $out.at = $k;
    if ($k >= len($c.lines[$c.line].chars)) {
        $out.line = $c.line + 1;
        $out.at = 0;
        $out.active = $out.line < len($c.lines);
    }
    return $out;
}

# faceOps draws `count` glyphs of an embedded font, from character `first` of a
# line on, one `Tj` per colour.
func faceOps(pl as PaintLine, first as int, tj as string, count as int) {
    def out as list of string init [];
    def r as int init 0;
    while ($r < $count) {
        def op as string init $pl.colours[$first + $r];
        def e as int init $r + 1;
        while ($e < $count and $pl.colours[$first + $e] == $op) {
            $e = $e + 1;
        }
        $out[] = $op;
        $out[] = "<" + $tj[1 + $r * 4..1 + $e * 4] + "> Tj";
        $r = $e;
    }
    return $out;
}

/**
 * Colour the code panels of a laid-out document.
 *
 * `doctree` draws a code block in one colour and offers no hook to change
 * that, so this works on what it produced. While highlighting, every code
 * panel is laid out with the fill `CODE_MARK`, which no theme uses; each
 * panel's two colour lines are turned back into the real shade here, and the
 * text lines that follow it, each a `BT ... (text) Tj ET` run in the mono font
 * at body size, are split into one `Tj` per colour run inside the same text
 * object (comments in the oblique face). A `Tj` advances the pen by the glyphs
 * it drew, and the oblique face has the same widths, so the runs land exactly
 * where the one run stood: nothing moves, no page is added, and the overflow
 * count is unchanged.
 *
 * A wrapped line arrives as several runs; each must be the next piece of the
 * expected line, so a run that does not match leaves the rest of that block
 * as laid out rather than colouring the wrong text. The output depends only
 * on the input, so a rebuild is byte-identical.
 * @param doc {pdf.Document} the document `doctree` laid out with `CODE_MARK`
 * @param plan {Plan} the colouring of every code block, in document order
 * @param lay {doctree.PdfOptions} the layout options, for the mono font and size
 * @param real {doctree.Fill} the shade the panels really have
 * @return {pdf.Document} the same document with its panels shaded and coloured
 */
export func paintCode(
    doc as pdf.Document,
    plan as Plan,
    lay as doctree.PdfOptions,
    real as doctree.Fill) as pdf.Document {
    def pen as Ink init ink($lay, $real);
    def c as Cursor init Cursor{
        next: 0,
        active: false,
        block: 0,
        line: 0,
        at: 0,
        slanted: false,
        lines: []
    };
    def pages as list of pdf.Page init [];
    for (def pg in $doc.pages) {
        $c.slanted = false;
        def painted as PagePaint init paintPage(strings.split($pg.content, "\n"), $plan, $pen, $c);
        $c = $painted.cursor;
        def out as pdf.Page init $pg;
        $out.content = strings.join($painted.lines, "\n");
        if ($c.slanted and not lists.contains($out.fonts, "Courier-Oblique")) {
            $out.fonts[] = "Courier-Oblique";
        }
        $pages[] = $out;
    }
    def result as pdf.Document init $doc;
    $result.pages = $pages;
    return $result;
}

/**
 * A parsed deck with its maths made printable.
 *
 * The layout draws text, not MathML, and drops raw HTML without a word, so each
 * MathML element becomes the TeX source it carries, in monospace: a code span
 * inline, and centred lines for display maths. A deck without maths is handed
 * back untouched.
 * @param tree {doctree.Node} the parsed deck
 * @param lay {doctree.PdfOptions} the layout, for the column and the mono font
 * @return {doctree.Node} the tree to lay out
 */
export func printableMaths(tree as doctree.Node, lay as doctree.PdfOptions) as doctree.Node {
    if (not mathml.holds($tree)) {
        return $tree;
    }
    def column as float init convert.toFloat($lay.pageWidth - 2 * $lay.margin);
    def glyph as float init pdf.measureText($lay.monoFont, $lay.bodySize, "0");
    def chars as int init math.floor($column / $glyph);
    return mathml.rewrite($tree, "tex", $chars).node;
}

/**
 * Lay a deck out as a finished PDF document, ready to serialise.
 *
 * Slides are laid out as one document with a page break between them, so a
 * slide whose content outgrows its page continues onto the next rather than
 * being clipped. A caller that needs both the bytes and the page count takes
 * them from this one document, so the count always describes the file that
 * was written - pictures included.
 * @param deck {slides.Deck} the deck to render
 * @param opts {Options} how to render it
 * @return {pdf.Document} the laid-out, scaled, footed document
 * @throws {Error} kind "theme" when the theme or ratio name is unknown
 * @throws {Error} kind "highlight" when the deck's `highlight:` is not true or false
 * @throws {Error} kind "limit" when a document exceeds the parser's budget
 */
export func document(deck as slides.Deck, opts as Options) as pdf.Document {
    return laidOut($deck, $opts).doc;
}

/**
 * A rendered document and the characters it had to print as `?`.
 * @field doc {pdf.Document} the laid-out, scaled, footed document
 * @field lost {list of string} one warning per character the PDF could not
 *     show, empty when nothing was lost
 * @field face {pdf.LoadedFont} the font, registered in `doc`, for text outside
 *     the layout that the standard fonts cannot draw; no name when there is none
 */
export def struct Laid {
    doc as pdf.Document,
    lost as list of string,
    face as pdf.LoadedFont
};

/**
 * `document`, also reporting what the PDF could not show. The PDF's fonts are
 * the standard ones, which encode only Western European text (WinAnsi); what
 * they lack is drawn in `Options.fonts`. A character none of those has, such as
 * most emoji, prints as `?`; that is a warning, naming the character and its
 * pages, rather than a silent `?`. The footer text counts too.
 * @param deck {slides.Deck} the deck to render
 * @param opts {Options} how to render it
 * @return {Laid} the document and its warnings
 * @throws {Error} kind "theme" when the theme or ratio name is unknown
 * @throws {Error} kind "highlight" when the deck's `highlight:` is not true or false
 * @throws {Error} kind "limit" when a document exceeds the parser's budget
 */
export func laidOut(deck as slides.Deck, opts as Options) as Laid {
    return laidOutWith($deck, $opts, {"the footer": footerText($deck, $opts)});
}

/**
 * `laidOut`, checking the given text the PDF draws outside its layout in
 * place of the footer (a handout has a footer and a title of its own).
 * @param deck {slides.Deck} the deck to render
 * @param opts {Options} how to render it
 * @param extra {map of string to string} other printed text, by where it is
 * @return {Laid} the document and its warnings
 * @throws {Error} kind "theme" when the theme or ratio name is unknown
 * @throws {Error} kind "highlight" when the deck's `highlight:` is not true or false
 * @throws {Error} kind "limit" when a document exceeds the parser's budget
 */
export func laidOutWith(
    deck as slides.Deck,
    opts as Options,
    extra as map of string to string) as Laid {
    def source as string init slides.kbdToCode(slides.toMarkdown($deck, $opts.notes));
    def lay as doctree.PdfOptions init layout($deck, $opts);
    def tree as doctree.Node init oneTitle(printableMaths(markdown.parse($source), $lay));
    def real as doctree.Fill init $lay.codeFill;
    def coloured as bool init pickHighlight($deck, $opts);
    if ($coloured) {
        $lay.codeFill = fill(CODE_MARK);
    }
    def res as doctree.PdfResult init doctree.layoutPdf($tree, $lay);
    def wanted as list of doctree.MissingGlyph init $res.missing;
    if (len($wanted) > 0 and hasFonts($opts.fonts)) {
        # The first layout said what the standard fonts lack: load that, and
        # lay out again. Most decks need neither.
        $lay = withFallbacks($lay, $opts.fonts, $wanted);
        $res = doctree.layoutPdf($tree, $lay);
    }
    def laid as pdf.Document init $res.doc;
    if ($coloured) {
        def plan as Plan init Plan{
            blocks: blocksOf($tree),
            colours: theme.printSyntax(pickTheme($deck, $opts)),
            unencodable: $lay.unencodable,
            classes: $opts.classes
        };
        $laid = paintCode($laid, $plan, $lay, $real);
    }
    def face as pdf.LoadedFont init faceFor($extra, $opts.fonts);
    if ($face.name != "") {
        $laid = pdf.addFont($laid, $face);
    }
    def label as pdf.PageLabel init labelled(footer($deck, $opts), footerText($deck, $opts), $face);
    def left as map of string to string init {};
    for (def place in $extra) {
        $left[$place] = undrawn($extra[$place], $face);
    }
    return Laid{
        doc: footed(magnify($laid, pickStage($deck, $opts)), $label, $opts),
        lost: lostWarnings($res.missing, $left, $lay.unencodable),
        face: $face
    };
}

/**
 * A deck's tree with every level-1 heading below the top of its slide made a
 * level-2 heading.
 *
 * The layout opens a page for each level-1 heading that is not at the top of
 * one, which would split the slide over two pages.
 * @param tree {doctree.Node} the parsed deck, its slides split by page breaks
 * @return {doctree.Node} the tree to lay out
 */
export func oneTitle(tree as doctree.Node) as doctree.Node {
    def out as doctree.Node init $tree;
    def drawn as bool init false;
    for (def i in 0..len($tree.children)) {
        def node as doctree.Node init $tree.children[$i];
        if ($node.kind == "page_break") {
            $drawn = false;
            continue;
        }
        if ($node.kind == "html_block") {
            # Not drawn, so what follows is still the top.
            continue;
        }
        if ($node.kind == "heading") {
            if ($drawn and $node.level == 1) {
                $out.children[$i].level = 2;
            }
        } elseif (len($node.children) > 0) {
            $out.children[$i] = lowered($node);
        }
        $drawn = true;
    }
    return $out;
}

# lowered is a node with every level-1 heading inside it made level 2.
func lowered(node as doctree.Node) {
    def out as doctree.Node init $node;
    for (def i in 0..len($node.children)) {
        if ($node.children[$i].kind == "heading" and $node.children[$i].level == 1) {
            $out.children[$i].level = 2;
        } elseif (len($node.children[$i].children) > 0) {
            $out.children[$i] = lowered($node.children[$i]);
        }
    }
    return $out;
}

func hasFonts(fonts as Fonts) {
    return len($fonts.own) + len($fonts.sans) + len($fonts.bold) + len($fonts.mono) > 0;
}

# withFallbacks is the layout with the fonts that draw what it was missing, each
# cut to the characters of its roles.
func withFallbacks(
    lay as doctree.PdfOptions,
    fonts as Fonts,
    missing as list of doctree.MissingGlyph) {
    def out as doctree.PdfOptions init $lay;
    def sans as list of string init charsOf($missing, ["body", "italic"]);
    def bold as list of string init charsOf($missing, ["bold", "heading"]);
    def mono as list of string init charsOf($missing, ["mono"]);
    def own as list of pdf.LoadedFont init fallback(
        "Own",
        $fonts.own,
        lists.concat($sans, lists.concat($bold, $mono)));
    def text as list of pdf.LoadedFont init lists.concat(
        $own,
        fallback("Sans", $fonts.sans, $sans));
    $out.bodyFallbacks = $text;
    $out.italicFallbacks = $text;
    def strong as list of pdf.LoadedFont init lists.concat(
        $own,
        fallback("Bold", $fonts.bold, $bold));
    $out.boldFallbacks = $strong;
    $out.headingFallbacks = $strong;
    $out.monoFallbacks = lists.concat($own, fallback("Mono", $fonts.mono, $mono));
    return $out;
}

# charsOf is the characters missing in some roles, each once.
func charsOf(missing as list of doctree.MissingGlyph, roles as list of string) {
    def seen as map of string to bool init {};
    for (def m in $missing) {
        if (lists.contains($roles, $m.role)) {
            $seen[$m.char] = true;
        }
    }
    return maps.keys($seen);
}

# fallback is a font cut to `chars` under a name, as a list: empty when there
# is no font file or nothing for it to draw.
func fallback(name as string, data as bytes, chars as list of string) {
    if (len($data) == 0 or len($chars) == 0) {
        return [];
    }
    return [pdf.loadFont(FACE + $name, fontcut.cut($data, $chars))];
}

# faceFor is the font for text outside the layout, no name when the standard
# fonts do: the deck's own or the sans, whichever draws more of what they lack.
# Such a text is drawn in one font, so it holds the texts' other characters too.
func faceFor(texts as map of string to string, fonts as Fonts) {
    def seen as map of string to bool init {};
    for (def place in $texts) {
        for (def ch in strings.chars($texts[$place])) {
            $seen[$ch] = true;
        }
    }
    def lacking as list of int init [];
    for (def ch in maps.keys($seen)) {
        if (not isWinAnsi($ch)) {
            $lacking[] = convert.toCodepoint($ch);
        }
    }
    def best as bytes init $fonts.own;
    if (len($lacking) == 0) {
        return pdf.LoadedFont{};
    }
    if (coverage($fonts.sans, $lacking) > coverage($fonts.own, $lacking)) {
        $best = $fonts.sans;
    }
    if (coverage($best, $lacking) == 0) {
        return pdf.LoadedFont{};
    }
    # The page numbers share the footer's font, and a cut text ends in "...".
    for (def ch in strings.chars("0123456789/ .?")) {
        $seen[$ch] = true;
    }
    return pdf.loadFont(FACE + "Label", fontcut.cut($best, maps.keys($seen)));
}

# coverage is how many of the code points a font file has.
func coverage(data as bytes, cps as list of int) {
    if (len($data) == 0) {
        return 0;
    }
    def n as int init 0;
    for (def gid in font.glyphIds(font.parse($data), $cps)) {
        if ($gid != 0) {
            $n = $n + 1;
        }
    }
    return $n;
}

# isWinAnsi says whether the standard fonts draw a character; a line break is
# not drawn at all.
func isWinAnsi(ch as string) {
    return convert.toCodepoint($ch) < 128 or pdf.toWinAnsi($ch, "") != "";
}

# undrawn is the characters of a text that neither the standard fonts nor the
# face can draw.
func undrawn(text as string, face as pdf.LoadedFont) {
    def out as list of string init [];
    for (def ch in strings.chars($text)) {
        if (not isWinAnsi($ch) and
            ($face.name == "" or font.glyphId($face.f, convert.toCodepoint($ch)) == 0)) {
            $out[] = $ch;
        }
    }
    return strings.join($out, "");
}

/**
 * Text as it is drawn outside the layout, and the font to draw it in: the
 * standard font when it has every character, else the face when there is one.
 * What the font lacks becomes `?`.
 * @field text {string} the text, ready to draw
 * @field face {pdf.LoadedFont} the font, no name for the standard one
 */
export def struct Drawn {
    text as string,
    face as pdf.LoadedFont
};

/**
 * Choose the font for a text outside the layout.
 * @param text {string} the text as written
 * @param face {pdf.LoadedFont} the embedded font, no name for none
 * @return {Drawn} the text and its font
 */
export func drawn(text as string, face as pdf.LoadedFont) as Drawn {
    def plain as string init pdf.toWinAnsi($text, "?");
    if ($plain == $text or $face.name == "") {
        return Drawn{text: $plain, face: pdf.LoadedFont{}};
    }
    def out as list of string init [];
    for (def ch in strings.chars($text)) {
        if ($ch != "\n" and font.glyphId($face.f, convert.toCodepoint($ch)) == 0) {
            $out[] = "?";
        } else {
            $out[] = $ch;
        }
    }
    return Drawn{text: strings.join($out, ""), face: $face};
}

/**
 * A running footer whose left text the standard fonts may not cover.
 * @param label {pdf.PageLabel} the footer
 * @param text {string} its left text as written
 * @param face {pdf.LoadedFont} the embedded font, no name for none
 * @return {pdf.PageLabel} the footer, in the embedded font when it needs it
 */
export func labelled(
    label as pdf.PageLabel,
    text as string,
    face as pdf.LoadedFont) as pdf.PageLabel {
    def d as Drawn init drawn($text, $face);
    def out as pdf.PageLabel init $label;
    $out.left = $d.text;
    if ($d.face.name != "") {
        $out.font = $d.face.name;
    }
    return $out;
}

/** How many characters the PDF could not show are named one by one; the rest are counted. */
export def const LOST_NAMED as int init 8;

/**
 * The warnings for what the PDF could not show: one per distinct character,
 * with the pages it falls on and the text it first appeared in, at most
 * `LOST_NAMED` of them and then a count of the rest. Text the PDF draws
 * outside the layout (a footer, a handout's title and notes) is checked too,
 * each named by where it is.
 * @param missing {list of doctree.MissingGlyph} what the layout could not draw
 * @param extra {map of string to string} other printed text, by where it is
 *     (such as "the footer"), as written
 * @param stand {string} what the PDF prints instead
 * @return {list of string} the warnings, empty when nothing was lost
 */
export func lostWarnings(
    missing as list of doctree.MissingGlyph,
    extra as map of string to string,
    stand as string) as list of string {
    def order as list of string init [];
    def pages as map of string to list of int init {};
    def where as map of string to string init {};
    for (def m in $missing) {
        if (not maps.has($pages, $m.char)) {
            $order[] = $m.char;
            $pages[$m.char] = [];
            $where[$m.char] = "\"" + $m.context + "\"";
        }
        if (not lists.contains($pages[$m.char], $m.pageNr)) {
            $pages[$m.char][] = $m.pageNr;
        }
    }
    for (def place in $extra) {
        for (def ch in strings.chars($extra[$place])) {
            if (pdf.toWinAnsi($ch, "") == "" and not maps.has($pages, $ch)) {
                $order[] = $ch;
                $pages[$ch] = [];
                $where[$ch] = $place;
            }
        }
    }
    def out as list of string init [];
    for (def ch in $order) {
        if (len($out) == LOST_NAMED) {
            $out[] = convert.toString(len($order) - LOST_NAMED) +
                " more character(s) the PDF cannot show print as " + $stand + " too";
            return $out;
        }
        def at as string init "";
        if (len($pages[$ch]) > 0) {
            def nrs as list of string init [];
            for (def n in $pages[$ch]) {
                $nrs[] = convert.toString($n);
            }
            $at = " on page(s) " + strings.join($nrs, ", ");
        }
        $out[] = "the PDF prints \"" + $ch + "\" (" + codepoint($ch) + ") as " + $stand + $at +
            ", first in " + $where[$ch] + ": none of its fonts has it";
    }
    return $out;
}

# codepoint is a character's U+XXXX name: upper-case hex, at least four digits.
func codepoint(ch as string) {
    def digits as string init "0123456789ABCDEF";
    def n as int init convert.toCodepoint($ch);
    def hex as string init "";
    while ($n > 0 or len($hex) < 4) {
        $hex = $digits[$n % 16..$n % 16 + 1] + $hex;
        $n = $n // 16;
    }
    return "U+" + $hex;
}

# footed attaches the running footer, with the credit on the first page first.
func footed(doc as pdf.Document, label as pdf.PageLabel, opts as Options) {
    def out as pdf.Document init $doc;
    if ($opts.credit) {
        $out = credit($out, $label);
    }
    if ($label.left != "" or $label.right != "") {
        $out = pdf.setFooter($out, $label);
    }
    return $out;
}

/**
 * The text the running footer shows on the left: the `--footer` text, else
 * the deck's title.
 * @param deck {slides.Deck} the deck being rendered
 * @param opts {Options} the caller's options
 * @return {string} the text as written, before WinAnsi
 */
export func footerText(deck as slides.Deck, opts as Options) as string {
    def left as string init strings.trim($opts.footer);
    if ($left == "") {
        return strings.trim($deck.title);
    }
    return $left;
}

/** The credit's size, in points: a step below the footer's. */
export def const CREDIT_SIZE as int init 8;

/**
 * Draw the credit on the first page: at the footer's left margin, on the
 * footer's line when that has no text on the left, else one line above it,
 * so the page numbers on the right stay clear. Grey like a handout footer,
 * with the address a link. It is drawn into the page, not into the running
 * footer, so the handout's picture of the first slide carries it too.
 * @param doc {pdf.Document} the laid-out, scaled document
 * @param label {pdf.PageLabel} the running footer the document will get
 * @return {pdf.Document} the document with the credit on its first page
 */
export func credit(doc as pdf.Document, label as pdf.PageLabel) as pdf.Document {
    if (len($doc.pages) == 0) {
        return $doc;
    }
    def y as int init $label.margin;
    if ($label.left != "") {
        $y = $y + $label.size + 4;
    }
    def lead as string init slides.CREDIT + ", ";
    def at as int init $label.margin +
        convert.toInt(math.round(pdf.measureText("Helvetica", CREDIT_SIZE, $lead)));
    def urlWidth as int init convert.toInt(
        math.round(pdf.measureText("Helvetica", CREDIT_SIZE, slides.CREDIT_URL)));
    def pg as pdf.Page init $doc.pages[0];
    $pg = pdf.color($pg, 110, 110, 110);
    $pg = pdf.text($pg, $label.margin, $y, "Helvetica", CREDIT_SIZE, $lead + slides.CREDIT_URL);
    $pg = pdf.color($pg, 0, 0, 0);
    $pg = pdf.link(
        $pg,
        $at,
        $y - CREDIT_SIZE // 4,
        $urlWidth,
        CREDIT_SIZE + CREDIT_SIZE // 4,
        slides.CREDIT_URL);
    def out as pdf.Document init $doc;
    $out.pages[0] = $pg;
    return $out;
}

/**
 * Render a deck as a PDF.
 * @param deck {slides.Deck} the deck to render
 * @param opts {Options} how to render it
 * @return {bytes} the finished PDF
 * @throws {Error} kind "theme" when the theme or ratio name is unknown
 * @throws {Error} kind "limit" when a document exceeds the parser's budget
 */
export func render(deck as slides.Deck, opts as Options) as bytes {
    return pdf.render(document($deck, $opts));
}

/**
 * How many pages a rendered deck came to.
 *
 * A deck is one page per slide unless a slide overflowed, so comparing this
 * with the slide count is how a caller warns about an overfull slide. A
 * caller that also writes the PDF should count the pages of the `document`
 * it renders instead of laying the deck out twice.
 * @param deck {slides.Deck} the deck to render
 * @param opts {Options} how to render it
 * @return {int} the page count of the PDF `render` would produce
 * @throws {Error} kind "theme" when the theme or ratio name is unknown
 */
export func pageCount(deck as slides.Deck, opts as Options) as int {
    return pdf.getTotalPages(document($deck, $opts));
}

/**
 * A one-line summary of what `render` will produce, for `--verbose`.
 * @param deck {slides.Deck} the deck to describe
 * @param opts {Options} how it would be rendered
 * @return {string} the page size, page count, and theme
 * @throws {Error} kind "theme" when the theme or ratio name is unknown
 */
export func describe(deck as slides.Deck, opts as Options) as string {
    def s as theme.Stage init pickStage($deck, $opts);
    def t as theme.Theme init pickTheme($deck, $opts);
    return convert.toString($s.pageWidth) + "x" + convert.toString($s.pageHeight) +
        "pt, " + convert.toString(pageCount($deck, $opts)) + " page(s), theme " + $t.name;
}
