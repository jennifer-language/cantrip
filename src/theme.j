# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.1

/**
 * Presentation appearance: the named themes and the stage each deck is laid
 * out on.
 *
 * The themes are the ones Jennifer's apps share (`@jennifer/themes`, vendored
 * from `jennifer-language/shared-themes`): `theme: nordic` looks the same here
 * as in a grimoire book. This module turns a shared theme into what the
 * renderers draw with, one `Theme` per mode: the deck's `slides` layer for the
 * slideshow (its fonts keep a fixed stage's line breaks close to the PDF's)
 * and its `print` layer for the PDF. A stage is the slide's pixel geometry and
 * the PDF page size that matches it. Both are plain values, so a renderer asks
 * for one and never decides what it looks like.
 * @module theme
 * @author mplx <mplx@jennifer-lang.dev>
 * @license LGPL-3.0-only
 */

use strings;
use lists;
use convert;
use maps;

import "@jennifer/themes/" as themes;
import "@jennifer/themes/model.j" as model;
import "@jennifer/themes/colour.j" as colour;
import "@jennifer/themes/themefile.j" as themefile;

/** The theme used when a deck names none. */
export def const DEFAULT_THEME as string init "plain";

/** The mode a deck opens in when it names none. */
export def const DEFAULT_MODE as string init "light";

/** Where every theme is shown: colours, fonts, contrast, screenshots. */
export def const SITE as string init themes.SITE;

/** The stage used when a deck names no ratio. */
export def const DEFAULT_RATIO as string init "16:9";

/**
 * One palette of a theme, with its fonts, as the renderers draw it. Every
 * theme has two, a light and a dark one, under the same name; the fonts and
 * the radius are the theme's and the same in both. Built from the shared theme
 * by `theme`, never written by hand.
 * @field name {string} the theme's name, as a caller would ask for it
 * @field description {string} one line on what the theme looks like, for `themes`
 * @field dark {bool} whether this is the theme's dark palette
 * @field background {string} slide background colour (the theme's `bg`)
 * @field foreground {string} body text colour (`text`)
 * @field heading {string} heading colour on screen
 * @field accent {string} link, rule, and progress-bar colour on screen
 * @field muted {string} secondary text (footer, slide numbers)
 * @field codeBg {string} background behind code
 * @field codeFg {string} code text colour (`codeText`)
 * @field quoteBar {string} the rule down a blockquote's left edge (`border`)
 * @field printCodeBg {string} code, quote, and table-header shade on paper:
 *     the `print` layer's code background, the same in both modes
 * @field printQuoteBar {string} the blockquote rule on paper: the `print`
 *     layer's accent
 * @field headingFont {string} CSS font stack for headings
 * @field bodyFont {string} CSS font stack for body text
 * @field monoFont {string} CSS font stack for code
 * @field radius {int} corner radius of panels, in CSS pixels
 * @field syntax {Syntax} the code colours on screen, legible on `codeBg`
 * @field printSyntax {Syntax} the code colours in the PDF, legible on `printCodeBg`
 */
export def struct Theme {
    name as string,
    description as string,
    dark as bool,
    background as string,
    foreground as string,
    heading as string,
    accent as string,
    muted as string,
    codeBg as string,
    codeFg as string,
    quoteBar as string,
    printCodeBg as string,
    printQuoteBar as string,
    headingFont as string,
    bodyFont as string,
    monoFont as string,
    radius as int,
    syntax as Syntax,
    printSyntax as Syntax
};

/**
 * A house theme: a theme file that `extends` a shipped theme, as Grimoire and
 * lore read them, with what the slideshow carries inside the page. `cli.j`
 * reads the files and fills this in; everything here is a value.
 * @field file {string} the theme file it came from, `""` when the deck uses a
 *     shipped theme
 * @field theme {model.Theme} the theme the file describes
 * @field css {string} the file's stylesheet for slides (its `[slides]` one,
 *     else its general one), appended after the generated stylesheet; `""` for none
 * @field fonts {string} `@font-face` rules for the file's own faces, each
 *     carried inside the page as a `data:` URL; `""` for none
 */
export def struct House {
    file as string,
    theme as model.Theme,
    css as string,
    fonts as string
};

/**
 * A slide's geometry, in CSS pixels and in PDF points.
 * @field name {string} the ratio's name, as a caller would ask for it
 * @field width {int} stage width in CSS pixels
 * @field height {int} stage height in CSS pixels
 * @field pageWidth {int} PDF page width in points
 * @field pageHeight {int} PDF page height in points
 */
export def struct Stage {
    name as string,
    width as int,
    height as int,
    pageWidth as int,
    pageHeight as int
};

/**
 * The token colours of one code palette, by highlight.js class: what the
 * slideshow's `.hljs-*` rules and the PDF's coloured code draw with. A
 * class not listed shares a colour with one that is (`meta` with `comment`,
 * `name` with `keyword`, `attr` with `symbol`, `section` with `title`).
 * @field comment {string} comments and `meta` (prompts, preprocessor lines)
 * @field keyword {string} keywords and markup tag names
 * @field typeName {string} type names
 * @field literal {string} `true`, `false`, `null` and the like
 * @field quoted {string} string literals
 * @field number {string} numbers
 * @field variable {string} `$variables`
 * @field symbol {string} constants, keys and markup attributes
 * @field builtin {string} built-ins and library prefixes
 * @field title {string} called or defined functions, and sections
 */
export def struct Syntax {
    comment as string,
    keyword as string,
    typeName as string,
    literal as string,
    quoted as string,
    number as string,
    variable as string,
    symbol as string,
    builtin as string,
    title as string
};

/**
 * Every theme this build ships, in listing order (alphabetical), each as its
 * light palette then its dark one.
 * @return {list of Theme} the themes
 */
export func all() as list of Theme {
    def out as list of Theme;
    for (def name in themes.names()) {
        def t as model.Theme init themes.byName($name);
        $out[] = view($t, false);
        $out[] = view($t, true);
    }
    return $out;
}

/**
 * Every theme name this build ships, in listing order.
 * @return {list of string} the names `theme` accepts
 */
export func names() as list of string {
    return themes.names();
}

/**
 * The modes every theme comes in.
 * @return {list of string} the names `theme` accepts as a mode
 */
export func modes() as list of string {
    return ["light", "dark", "auto"];
}

/**
 * A theme error: kind "theme".
 * @param message {string} what is wrong
 * @return {Error} the error to throw
 */
func themeError(message as string) {
    return Error{kind: "theme", message: $message, file: "", line: 0, col: 0};
}

/**
 * Check a mode name.
 *
 * An empty name selects the default, so a deck with no `mode:` key and a
 * caller passing no `--mode` both land here. `auto` is the mode the reader's
 * system asks for (`prefers-color-scheme`), decided in the browser; a palette
 * looked up for it is the light one, which is also what the PDF prints.
 * @param name {string} "light", "dark", "auto", or "" for the default
 * @return {string} the mode, lower-cased
 * @throws {Error} kind "theme" for any other name
 */
export func mode(name as string) as string {
    def want as string init strings.lower(strings.trim($name));
    if ($want == "") {
        return DEFAULT_MODE;
    }
    if (not lists.contains(modes(), $want)) {
        throw themeError("unknown mode \"" + $name + "\"; known: " + strings.join(modes(), ", "));
    }
    return $want;
}

/**
 * Every ratio name this build ships, in listing order.
 * @return {list of string} the names `stage` accepts
 */
export func ratios() as list of string {
    return ["16:9", "16:10", "4:3"];
}

/**
 * Look up one palette of a theme.
 *
 * An empty name selects the default theme, and an empty mode the default
 * mode, so a deck with no `theme:` key and a caller passing no `--theme` both
 * land here. The names of cantrip 0.1, which put the mode into the name
 * (`nordic-dark`, `midnight`), are refused with the spelling to use instead.
 * @param name {string} a theme name, or "" for the default
 * @param modeName {string} "light", "dark", or "" for the default
 * @return {Theme} the named theme's palette for that mode
 * @throws {Error} kind "theme" when the name or the mode is unknown
 */
export func theme(name as string, modeName as string) as Theme {
    def want as string init strings.lower(strings.trim($name));
    if ($want == "") {
        $want = DEFAULT_THEME;
    }
    def dark as bool init mode($modeName) == "dark";
    if (themes.has($want)) {
        return view(themes.byName($want), $dark);
    }
    def instead as string init "";
    if ($want == "midnight") {
        $instead = "plain";
    }
    if (strings.endsWith($want, "-dark")) {
        def base as string init $want[..len($want) - 5];
        if (themes.has($base)) {
            $instead = $base;
        }
    }
    if ($instead != "") {
        throw themeError("unknown theme \"" + $name + "\"; every theme is light and dark " +
            "now: use theme: " + $instead + " with mode: dark");
    }
    throw themeError("unknown theme \"" + $name + "\"; known: " + strings.join(names(), ", "));
}

/**
 * One mode of a shared theme, as the renderers draw it: the `slides` layer's
 * palette, fonts and legible code colours for the screen, the `print` layer's
 * for the PDF.
 * @param t {model.Theme} the shared theme
 * @param dark {bool} true for the dark palette
 * @return {Theme} the palette for that mode
 */
export func view(t as model.Theme, dark as bool) as Theme {
    def screen as model.Resolved init themes.forLayer($t, "slides");
    def paper as model.Resolved init themes.forLayer($t, "print");
    def p as model.Palette init $screen.light;
    def s as model.Syntax init $screen.syntaxLight;
    if ($dark) {
        $p = $screen.dark;
        $s = $screen.syntaxDark;
    }
    return Theme{
        name: $t.name,
        description: $t.description,
        dark: $dark,
        background: $p.bg,
        foreground: $p.text,
        heading: $p.heading,
        accent: $p.accent,
        muted: $p.muted,
        codeBg: $p.codeBg,
        codeFg: $p.codeText,
        quoteBar: $p.border,
        printCodeBg: $paper.light.codeBg,
        printQuoteBar: $paper.light.accent,
        headingFont: $screen.fontHeading,
        bodyFont: $screen.fontBody,
        monoFont: $screen.fontMono,
        radius: $t.radius,
        syntax: tokens($s),
        printSyntax: tokens($paper.syntaxLight)
    };
}

/**
 * The shared code colours in this module's shape.
 * @param s {model.Syntax} the shared theme's code colours
 * @return {Syntax} the same colours
 */
func tokens(s as model.Syntax) {
    return Syntax{
        comment: $s.comment,
        keyword: $s.keyword,
        typeName: $s.typeName,
        literal: $s.literal,
        quoted: $s.quoted,
        number: $s.number,
        variable: $s.variable,
        symbol: $s.symbol,
        builtin: $s.builtin,
        title: $s.title
    };
}

/**
 * No house theme: the deck uses a shipped one.
 * @return {House} an empty house theme, `file` `""`
 */
export func noHouse() as House {
    return House{file: "", theme: themes.byName(DEFAULT_THEME), css: "", fonts: ""};
}

/**
 * Whether a theme setting names a theme file rather than a shipped theme.
 * @param spec {string} the `theme:` or `--theme` value
 * @return {bool} true when it ends in `.toml`
 */
export func isHouseFile(spec as string) as bool {
    return themefile.isFile(strings.trim($spec));
}

/**
 * The palettes of a house theme, light or dark, as the renderers draw them.
 * @param h {House} the house theme
 * @param modeName {string} "light", "dark", "auto", or "" for the default
 * @return {Theme} the palette for that mode
 * @throws {Error} kind "theme" for an unknown mode
 */
export func house(h as House, modeName as string) as Theme {
    return view($h.theme, mode($modeName) == "dark");
}

/**
 * `@font-face` rules for a theme file's own faces, the font files carried as
 * `data:` URLs so the slideshow stays one file.
 * @param faces {list of model.FontFace} the faces the theme file names
 * @param urls {map of string to string} each face's `file` to its `data:` URL
 * @return {string} one rule per face whose file is in `urls`, `""` for none
 */
export func fontFaceCss(
    faces as list of model.FontFace,
    urls as map of string to string) as string {
    def out as string init "";
    for (def f in $faces) {
        if (not maps.has($urls, $f.file)) {
            continue;
        }
        $out = $out + '@font-face { font-family: "' + $f.family + '"; src: url("' +
            $urls[$f.file] + '") format("' + fontFormat($f.file) + '");';
        if ($f.weight != "") {
            $out = $out + " font-weight: " + $f.weight + ";";
        }
        if ($f.stretch != "") {
            $out = $out + " font-stretch: " + $f.stretch + ";";
        }
        $out = $out + " font-style: " + $f.style + '; font-display: block; }' + "\n";
    }
    return $out;
}

/**
 * The CSS format name and media type of a font file, by its extension.
 * @param file {string} the font file
 * @return {string} `woff2`, `woff`, `opentype` or `truetype`
 */
export func fontFormat(file as string) as string {
    def lower as string init strings.lower($file);
    if (strings.endsWith($lower, ".woff2")) {
        return "woff2";
    }
    if (strings.endsWith($lower, ".woff")) {
        return "woff";
    }
    if (strings.endsWith($lower, ".otf")) {
        return "opentype";
    }
    return "truetype";
}

/**
 * The media type a font file is carried under in a `data:` URL.
 * @param file {string} the font file
 * @return {string} `font/woff2`, `font/woff`, `font/otf` or `font/ttf`
 */
export func fontMediaType(file as string) as string {
    match (fontFormat($file)) {
        when "woff2" { return "font/woff2"; }
        when "woff" { return "font/woff"; }
        when "opentype" { return "font/otf"; }
    }
    return "font/ttf";
}

/**
 * Look up a stage by ratio name.
 *
 * PDF page sizes are the pixel geometry scaled to a comfortable projected
 * size: 16:9 lands on 960x540 points, which is the slide size every PDF
 * viewer shows full-bleed without re-fitting.
 * @param name {string} a ratio name, or "" for the default
 * @return {Stage} the matching geometry
 * @throws {Error} kind "theme" when the name is not one of `ratios()`
 */
export func stage(name as string) as Stage {
    def want as string init strings.trim($name);
    if ($want == "") {
        $want = DEFAULT_RATIO;
    }
    if ($want == "16:9") {
        return Stage{name: "16:9", width: 1280, height: 720, pageWidth: 960, pageHeight: 540};
    }
    if ($want == "16:10") {
        return Stage{name: "16:10", width: 1280, height: 800, pageWidth: 960, pageHeight: 600};
    }
    if ($want == "4:3") {
        return Stage{name: "4:3", width: 1024, height: 768, pageWidth: 792, pageHeight: 594};
    }
    throw themeError("unknown ratio \"" + $name + "\"; known: " + strings.join(ratios(), ", "));
}

/**
 * One colour, as the three channels a PDF wants.
 * @field red {int} 0-255
 * @field green {int} 0-255
 * @field blue {int} 0-255
 */
export def struct Rgb {
    red as int,
    green as int,
    blue as int
};

/**
 * Parse a `#rrggbb` colour into its channels. A three-digit `#rgb` is
 * expanded, since a palette may shorten a colour; the `#`, case and
 * surrounding space do not matter.
 * @param hex {string} a colour as `#rgb` or `#rrggbb`, case-insensitive
 * @return {Rgb} the three channels
 * @throws {Error} kind "theme" when the string is not a hex colour
 */
export func hexRgb(hex as string) as Rgb {
    def value as string init strings.trim($hex);
    if (not strings.startsWith($value, "#")) {
        $value = "#" + $value;
    }
    def c as colour.Rgb init colour.parse($value);
    return Rgb{red: $c.r, green: $c.g, blue: $c.b};
}

/**
 * A palette's token colours on screen, each legible on its code background.
 * @param t {Theme} the palette
 * @return {Syntax} the colours the slideshow uses in that palette
 */
export func syntax(t as Theme) as Syntax {
    return $t.syntax;
}

/**
 * A theme's token colours in the PDF: the light palette's, each legible on
 * the print code shade, since the PDF always prints light.
 * @param t {Theme} either palette of the theme
 * @return {Syntax} the colours the PDF draws code with
 */
export func printSyntax(t as Theme) as Syntax {
    return $t.printSyntax;
}

/**
 * The colour a token class is drawn in, "" for plain text.
 * @param s {Syntax} the token colours
 * @param cls {string} a highlight.js class without its `hljs-` prefix
 * @return {string} the colour, or "" when the class has none
 */
export func tokenColour(s as Syntax, cls as string) as string {
    match ($cls) {
        when "comment", "meta" { return $s.comment; }
        when "keyword", "name" { return $s.keyword; }
        when "type" { return $s.typeName; }
        when "literal" { return $s.literal; }
        when "string" { return $s.quoted; }
        when "number" { return $s.number; }
        when "variable" { return $s.variable; }
        when "symbol", "attr" { return $s.symbol; }
        when "built_in" { return $s.builtin; }
        when "title", "section" { return $s.title; }
    }
    return "";
}

/**
 * Whether a name is a theme this build ships.
 * @param name {string} the name to test
 * @return {bool} true when `theme` would accept it
 */
export func hasTheme(name as string) as bool {
    return themes.has(strings.lower(strings.trim($name)));
}

/**
 * Whether a name is a ratio this build ships.
 * @param name {string} the name to test
 * @return {bool} true when `stage` would accept it
 */
export func hasRatio(name as string) as bool {
    return lists.contains(ratios(), strings.trim($name));
}

/**
 * The stylesheet for one theme on one stage, in both its modes.
 *
 * The CSS is held as a single template with `%name%` placeholders rather than
 * built by concatenation, so it reads as a stylesheet and the substitution is
 * one pass. Percent delimiters are used because a cooked Jennifer string
 * treats braces as interpolation slots, and a stylesheet is mostly braces.
 * The light palette is the root's; the dark one applies while the page's
 * `<html>` carries `data-mode="dark"`, which the viewer flips with m, and
 * under `data-mode="auto"` when the reader's system prefers dark.
 * @param light {Theme} the theme's light palette, whose fonts and radius are used
 * @param dark {Theme} the theme's dark palette
 * @param s {Stage} the geometry to render for
 * @return {string} a complete stylesheet, no selectors outside the deck
 */
export func css(light as Theme, dark as Theme, s as Stage) as string {
    def out as string init template();
    $out = strings.replace($out, "%light%", palette($light));
    $out = strings.replace($out, "%dark%", palette($dark));
    $out = strings.replace($out, "%headingfont%", $light.headingFont);
    $out = strings.replace($out, "%bodyfont%", $light.bodyFont);
    $out = strings.replace($out, "%monofont%", $light.monoFont);
    $out = strings.replace($out, "%w%", convert.toString($s.width));
    $out = strings.replace($out, "%h%", convert.toString($s.height));
    $out = strings.replace($out, "%radius%", convert.toString($light.radius));
    return $out;
}

/**
 * One palette as CSS custom properties, for a `:root` rule.
 * @param t {Theme} the palette
 * @return {string} the declarations, one per line
 */
export func palette(t as Theme) as string {
    def scheme as string init "light";
    if ($t.dark) {
        $scheme = "dark";
    }
    return "    --bg: " + $t.background + ";\n" +
        "    --fg: " + $t.foreground + ";\n" +
        "    --heading: " + $t.heading + ";\n" +
        "    --accent: " + $t.accent + ";\n" +
        "    --muted: " + $t.muted + ";\n" +
        "    --code-bg: " + $t.codeBg + ";\n" +
        "    --code-fg: " + $t.codeFg + ";\n" +
        "    --quote-bar: " + $t.quoteBar + ";\n" +
        syntaxProperties(syntax($t)) +
        "    color-scheme: " + $scheme + ";\n";
}

/**
 * A palette's token colours as CSS custom properties.
 * @param s {Syntax} the token colours
 * @return {string} the declarations, one per line
 */
export func syntaxProperties(s as Syntax) as string {
    return "    --syn-comment: " + $s.comment + ";\n" +
        "    --syn-keyword: " + $s.keyword + ";\n" +
        "    --syn-type: " + $s.typeName + ";\n" +
        "    --syn-literal: " + $s.literal + ";\n" +
        "    --syn-string: " + $s.quoted + ";\n" +
        "    --syn-number: " + $s.number + ";\n" +
        "    --syn-variable: " + $s.variable + ";\n" +
        "    --syn-symbol: " + $s.symbol + ";\n" +
        "    --syn-builtin: " + $s.builtin + ";\n" +
        "    --syn-title: " + $s.title + ";\n";
}

/**
 * The raw stylesheet template, before a theme is substituted into it.
 *
 * Separated from `css` so a test can assert that every placeholder the
 * template uses is one `css` actually replaces.
 * @return {string} the stylesheet with `%name%` placeholders intact
 */
export func template() as string {
    return '
:root {
%light%    --stage-w: %w%;
    --stage-h: %h%;
    --radius: %radius%px;
    --radius-small: calc(var(--radius) * 0.6);
    --speed: 420ms;
}

:root[data-mode="dark"] {
%dark%}

@media (prefers-color-scheme: dark) {
    :root[data-mode="auto"] {
%dark%    }
}

* { box-sizing: border-box; }

/*
 * overscroll-behavior: a swipe turns the slide, so the browser must not also
 * take a sideways swipe as its back or forward gesture (Chrome on Android
 * does, on a page that cannot scroll sideways) or pull the page to reload it.
 */
html, body {
    margin: 0;
    padding: 0;
    height: 100%;
    overscroll-behavior: none;
    background: #0b0b0d;
    color: var(--fg);
    font-family: %bodyfont%;
    -webkit-font-smoothing: antialiased;
}

body > #cantrip-deck {
    position: fixed;
    inset: 0;
    overflow: hidden;
}

/*
 * Centred by position rather than by a grid: a grid track never shrinks
 * below the stage, so on a window smaller than the stage it would pin the
 * slide to the top-left and the scaled slide would spill off the far edges.
 * The negative margins put the centre of the slide on the centre of the
 * window, so the fitting scale() and the scale or translate of a transition
 * all work about that centre; a translate(-50%) inside the transform would
 * drift as it scaled.
 */
body > #cantrip-deck > .cantrip-slide {
    visibility: hidden;
    position: absolute;
    left: 50%;
    top: 50%;
    margin: calc(var(--stage-h) * -0.5px) 0 0 calc(var(--stage-w) * -0.5px);
    width: calc(var(--stage-w) * 1px);
    height: calc(var(--stage-h) * 1px);
    padding: 64px 80px 88px;
    background: var(--bg);
    color: var(--fg);
    transform-origin: center center;
    overflow: hidden;
}

body > #cantrip-deck > .cantrip-slide.cantrip-current { visibility: visible; z-index: 1; }

/*
 * Transitions, chosen by `data-transition` on the deck. Every slide is laid
 * out and only the current one is visible; the script marks the others
 * `cantrip-past` or `cantrip-future`, and a transition animates the individual
 * opacity, translate, scale, and rotate properties, which compose with the fitting
 * transform instead of replacing it. A slide being left stays visible for the
 * length of one transition, so it can animate out. `cantrip-ready` arrives just
 * after the first slide is shown, so a deck opens on its slide rather than
 * animating to it. With `random` the script sets the attribute anew for every
 * slide change.
 *
 * Every id and class the slideshow owns is prefixed `cantrip-`, and every rule
 * is anchored at a child of `body`, so an `{#id .class}` list on a heading in
 * the deck cannot take on the styling of the parts of the slideshow.
 */
body > #cantrip-deck.cantrip-ready:not([data-transition="none"]) > .cantrip-slide {
    transition: visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready:not([data-transition="none"]) > .cantrip-slide.cantrip-current {
    transition: visibility 0s;
}

body > #cantrip-deck[data-transition="fade"] > .cantrip-slide { opacity: 0; }
body > #cantrip-deck[data-transition="fade"] > .cantrip-slide.cantrip-current { opacity: 1; }
body > #cantrip-deck.cantrip-ready[data-transition="fade"] > .cantrip-slide {
    transition: opacity var(--speed) ease, visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="fade"] > .cantrip-slide.cantrip-current {
    transition: opacity var(--speed) ease, visibility 0s;
}

body > #cantrip-deck[data-transition="slide"] > .cantrip-slide.cantrip-past { translate: -100vw 0; }
body > #cantrip-deck[data-transition="slide"] > .cantrip-slide.cantrip-future {
    translate: 100vw 0;
}
body > #cantrip-deck.cantrip-ready[data-transition="slide"] > .cantrip-slide {
    transition: translate var(--speed) ease-in-out, visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="slide"] > .cantrip-slide.cantrip-current {
    transition: translate var(--speed) ease-in-out, visibility 0s;
}

body > #cantrip-deck[data-transition="zoom"] > .cantrip-slide { opacity: 0; }
body > #cantrip-deck[data-transition="zoom"] > .cantrip-slide.cantrip-past { scale: 1.12; }
body > #cantrip-deck[data-transition="zoom"] > .cantrip-slide.cantrip-future { scale: 0.88; }
body > #cantrip-deck[data-transition="zoom"] > .cantrip-slide.cantrip-current {
    opacity: 1;
    scale: 1;
}
body > #cantrip-deck.cantrip-ready[data-transition="zoom"] > .cantrip-slide {
    transition: opacity var(--speed) ease, scale var(--speed) ease,
        visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="zoom"] > .cantrip-slide.cantrip-current {
    transition: opacity var(--speed) ease, scale var(--speed) ease, visibility 0s;
}

body > #cantrip-deck[data-transition="rise"] > .cantrip-slide.cantrip-past { translate: 0 -100vh; }
body > #cantrip-deck[data-transition="rise"] > .cantrip-slide.cantrip-future { translate: 0 100vh; }
body > #cantrip-deck.cantrip-ready[data-transition="rise"] > .cantrip-slide {
    transition: translate var(--speed) ease-in-out, visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="rise"] > .cantrip-slide.cantrip-current {
    transition: translate var(--speed) ease-in-out, visibility 0s;
}

/*
 * In cover, wipe and iris the later slide lies above the earlier one and is the
 * only one that moves: in on the way forward, out again on the way back.
 */
body > #cantrip-deck[data-transition="cover"] > .cantrip-slide.cantrip-future {
    translate: 100vw 0;
    z-index: 2;
}
body > #cantrip-deck.cantrip-ready[data-transition="cover"] > .cantrip-slide {
    transition: translate var(--speed) ease-in-out, visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="cover"] > .cantrip-slide.cantrip-current {
    transition: translate var(--speed) ease-in-out, visibility 0s;
}

body > #cantrip-deck[data-transition="wipe"] > .cantrip-slide { clip-path: inset(0); }
body > #cantrip-deck[data-transition="wipe"] > .cantrip-slide.cantrip-future {
    clip-path: inset(0 0 0 100%);
    z-index: 2;
}
body > #cantrip-deck.cantrip-ready[data-transition="wipe"] > .cantrip-slide {
    transition: clip-path var(--speed) ease-in-out, visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="wipe"] > .cantrip-slide.cantrip-current {
    transition: clip-path var(--speed) ease-in-out, visibility 0s;
}

body > #cantrip-deck[data-transition="iris"] > .cantrip-slide { clip-path: circle(75%); }
body > #cantrip-deck[data-transition="iris"] > .cantrip-slide.cantrip-future {
    clip-path: circle(0%);
    z-index: 2;
}
body > #cantrip-deck.cantrip-ready[data-transition="iris"] > .cantrip-slide {
    transition: clip-path var(--speed) ease-in-out, visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="iris"] > .cantrip-slide.cantrip-current {
    transition: clip-path var(--speed) ease-in-out, visibility 0s;
}

body > #cantrip-deck[data-transition="flip"] { perspective: 2400px; }
body > #cantrip-deck[data-transition="flip"] > .cantrip-slide {
    rotate: y 0deg;
    backface-visibility: hidden;
}
body > #cantrip-deck[data-transition="flip"] > .cantrip-slide.cantrip-past { rotate: y -180deg; }
body > #cantrip-deck[data-transition="flip"] > .cantrip-slide.cantrip-future { rotate: y 180deg; }
body > #cantrip-deck.cantrip-ready[data-transition="flip"] > .cantrip-slide {
    transition: rotate var(--speed) ease-in-out, visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="flip"] > .cantrip-slide.cantrip-current {
    transition: rotate var(--speed) ease-in-out, visibility 0s;
}

body > #cantrip-deck[data-transition="blur"] > .cantrip-slide { opacity: 0; filter: blur(28px); }
body > #cantrip-deck[data-transition="blur"] > .cantrip-slide.cantrip-current {
    opacity: 1;
    filter: blur(0);
}
body > #cantrip-deck.cantrip-ready[data-transition="blur"] > .cantrip-slide {
    transition: opacity var(--speed) ease, filter var(--speed) ease,
        visibility 0s linear var(--speed);
}
body > #cantrip-deck.cantrip-ready[data-transition="blur"] > .cantrip-slide.cantrip-current {
    transition: opacity var(--speed) ease, filter var(--speed) ease, visibility 0s;
}

@media (prefers-reduced-motion: reduce) {
    body > #cantrip-deck > .cantrip-slide {
        transition: none !important;
        translate: none !important;
        scale: none !important;
        rotate: none !important;
        clip-path: none !important;
        filter: none !important;
    }
}

/*
 * A list item not shown yet keeps its place, so nothing moves when it appears.
 * The presenter window shows it faintly: the speaker sees what comes.
 */
.cantrip-slide > * .cantrip-hidden,
.cantrip-slide > .cantrip-reveal > .cantrip-hidden { visibility: hidden; }
body > #cantrip-deck.cantrip-presenting .cantrip-hidden { visibility: inherit; opacity: 0.35; }

.cantrip-slide > :first-child { margin-top: 0; }

h1, h2, h3, h4, h5, h6 {
    font-family: %headingfont%;
    color: var(--heading);
    line-height: 1.15;
    margin: 0 0 0.6em;
    text-wrap: balance;
}

h1 { font-size: 64px; letter-spacing: -0.02em; }
h2 { font-size: 46px; letter-spacing: -0.01em; }
h3 { font-size: 34px; }
h4 { font-size: 28px; }
h5, h6 { font-size: 24px; }

p, li, dd, dt, td, th { font-size: 26px; line-height: 1.5; }
p { margin: 0 0 0.7em; }

ul, ol { margin: 0 0 0.7em; padding-left: 1.4em; }
li { margin: 0 0 0.3em; }
li > ul, li > ol { margin-top: 0.3em; }

li.task-list-item { list-style: none; margin-left: -1.3em; }
li.task-list-item input { margin-right: 0.5em; }

a { color: var(--accent); text-decoration-thickness: 1px; text-underline-offset: 3px; }

code {
    font-family: %monofont%;
    font-size: 0.86em;
    background: var(--code-bg);
    color: var(--code-fg);
    padding: 0.12em 0.34em;
    border-radius: var(--radius-small);
}

pre {
    margin: 0 0 0.7em;
    padding: 20px 24px;
    background: var(--code-bg);
    color: var(--code-fg);
    border-radius: var(--radius);
    overflow: auto;
    /*
     * A share of the content height of the slide (the slide has a set
     * height, so the percentage resolves): a block longer than this scrolls
     * rather than pushing the slide past its page. 75% shows the longest
     * blocks in the academy talks (about 417px of 568) without a scrollbar.
     */
    max-height: 75%;
}

pre code {
    background: none;
    padding: 0;
    font-size: 20px;
    line-height: 1.45;
}

/* Token colours of the build-time highlighter, highlight.js class names. */
pre > code > .hljs-comment { color: var(--syn-comment); font-style: italic; }
pre > code > .hljs-meta { color: var(--syn-comment); }
pre > code > .hljs-keyword, pre > code > .hljs-name { color: var(--syn-keyword); }
pre > code > .hljs-type { color: var(--syn-type); }
pre > code > .hljs-literal { color: var(--syn-literal); }
pre > code > .hljs-string { color: var(--syn-string); }
pre > code > .hljs-number { color: var(--syn-number); }
pre > code > .hljs-variable { color: var(--syn-variable); }
pre > code > .hljs-symbol, pre > code > .hljs-attr { color: var(--syn-symbol); }
pre > code > .hljs-built_in { color: var(--syn-builtin); }
pre > code > .hljs-title, pre > code > .hljs-section { color: var(--syn-title); }

blockquote {
    margin: 0 0 0.7em;
    padding: 0.2em 0 0.2em 1em;
    border-left: 4px solid var(--quote-bar);
    color: var(--muted);
}

blockquote p { margin-bottom: 0.4em; }

hr { border: 0; border-top: 2px solid var(--quote-bar); margin: 1em 0; }

table { border-collapse: collapse; margin: 0 0 0.7em; }
th, td { border: 1px solid var(--quote-bar); padding: 8px 14px; text-align: left; }
th[align="center"], td[align="center"] { text-align: center; }
th[align="right"], td[align="right"] { text-align: right; }
th { background: var(--code-bg); font-weight: 600; }

/*
 * A picture fits the slide: no wider than the content, and no taller than 60%
 * of the stage, which leaves room for a heading and a line of text. The cap is
 * in stage pixels because a percentage height has nothing to resolve against
 * here (the slide content has no set height), and a picture whose SVG says
 * only width="100%", as a diagram plugin writes it, would otherwise be
 * stretched to the slide width and run off the bottom. With both caps, the
 * browser shrinks such a picture in proportion.
 */
img {
    max-width: 100%;
    max-height: calc(var(--stage-h) * 0.6px);
    width: auto;
    height: auto;
    display: block;
}

mark { background: var(--accent); color: var(--bg); padding: 0 0.2em; }

kbd {
    font-family: %monofont%;
    font-size: 0.8em;
    padding: 0.08em 0.4em;
    border: 1px solid var(--quote-bar);
    border-bottom-width: 3px;
    border-radius: var(--radius-small);
    background: var(--code-bg);
    color: var(--code-fg);
    white-space: nowrap;
}

dl { margin: 0 0 0.7em; }
dt { font-weight: 600; }
dd { margin: 0 0 0.5em 1.4em; }

.admonition {
    margin: 0 0 0.7em;
    padding: 16px 22px;
    border-left: 5px solid var(--accent);
    background: var(--code-bg);
    border-radius: 0 var(--radius) var(--radius) 0;
}

.admonition > :first-child { margin-top: 0; }
.admonition > :last-child { margin-bottom: 0; }
.admonition-title { font-weight: 700; color: var(--accent); }

.cantrip-slide > div.cantrip-slide-number {
    position: absolute;
    right: 80px;
    bottom: 44px;
    font-size: 18px;
    color: var(--muted);
    font-variant-numeric: tabular-nums;
}

.cantrip-slide > div.cantrip-slide-footer {
    position: absolute;
    left: 80px;
    bottom: 44px;
    font-size: 18px;
    color: var(--muted);
    max-width: 70%;
    overflow: hidden;
    white-space: nowrap;
    text-overflow: ellipsis;
}

/*
 * The credit sits on the first slide bottom left, on the line of the number,
 * in the muted colour, so it stays out of the way of the slide and leaves the
 * counter alone. Footer text takes that place, so with a footer the credit
 * moves up a line, above it (the footer comes first in the slide).
 */
.cantrip-slide > div.cantrip-slide-credit {
    position: absolute;
    left: 80px;
    bottom: 44px;
    font-size: 14px;
    color: var(--muted);
}
.cantrip-slide > div.cantrip-slide-footer ~ div.cantrip-slide-credit { bottom: 72px; }
.cantrip-slide > div.cantrip-slide-credit a { color: inherit; }

body > #cantrip-progress {
    position: fixed;
    left: 0;
    top: 0;
    height: 3px;
    background: var(--accent);
    width: 0;
    transition: width 120ms linear;
    z-index: 12;
}

/*
 * The notes panel sits where its data-at says: below the slide (the default),
 * above it, or beside it on the left or right. Below or above, it is as tall as
 * the longest notes in the deck, at most 30% of the window; beside the slide it
 * is the full height and about a quarter of the width. Longer notes scroll.
 * While it is open the deck ends where it begins (the script measures the
 * panel, marks the deck cantrip-notes-open and fits the slide into what is
 * left), so the panel never covers the slide.
 */
body > #cantrip-notes {
    position: fixed;
    inset: auto 0 0 0;
    max-height: 30vh;
    box-sizing: border-box;
    overflow: auto;
    padding: 18px 24px;
    background: #14161c;
    color: #e6e8ee;
    border-top: 2px solid var(--accent);
    font-size: 16px;
    line-height: 1.5;
    z-index: 11;
}

body > #cantrip-notes[hidden] { display: none; }
body > #cantrip-notes[data-at="top"] {
    inset: 0 0 auto 0;
    border-top: 0;
    border-bottom: 2px solid var(--accent);
}
body > #cantrip-notes[data-at="left"],
body > #cantrip-notes[data-at="right"] {
    width: clamp(240px, 28vw, 480px);
    max-height: none;
    border-top: 0;
}
body > #cantrip-notes[data-at="left"] { inset: 0 auto 0 0; border-right: 2px solid var(--accent); }
body > #cantrip-notes[data-at="right"] { inset: 0 0 0 auto; border-left: 2px solid var(--accent); }
body > #cantrip-notes > h2 {
    font-size: 15px;
    margin: 0 0 8px;
    padding-right: 64px;
    color: var(--accent);
    text-transform: uppercase;
    letter-spacing: 0.08em;
}
body > #cantrip-notes p { font-size: 16px; }
body > #cantrip-notes code, body > #cantrip-notes kbd {
    background: #23262f;
    color: #e6e8ee;
    border-color: #3a3f4b;
}
body > #cantrip-notes a { color: #8ab4ff; }
/* The talk clock, top right in the notes panel; a click restarts it. */
body > #cantrip-notes > #cantrip-clock {
    position: absolute;
    top: 16px;
    right: 24px;
    font-size: 15px;
    font-variant-numeric: tabular-nums;
    color: #9aa0ad;
    cursor: pointer;
}

/* The black screen (b or .): over everything but the help. */
body > #cantrip-black {
    position: fixed;
    inset: 0;
    background: #000;
    z-index: 18;
}
body > #cantrip-black[hidden] { display: none; }

body > #cantrip-help {
    position: fixed;
    inset: 0;
    display: grid;
    place-items: center;
    background: rgba(8, 9, 12, 0.88);
    color: #e6e8ee;
    z-index: 20;
    font-size: 17px;
}

body > #cantrip-help[hidden] { display: none; }
body > #cantrip-help table { border-collapse: collapse; }
body > #cantrip-help td { border: 0; padding: 6px 18px 6px 0; font-size: 17px; }
/* The help overlay and the notes panel are always dark, whatever the theme,
   so everything inside them sets its own colours: a key cap or code span that
   inherited the code colours of the theme would be dark on dark in a light theme. */
body > #cantrip-help kbd {
    font-family: %monofont%;
    background: #23262f;
    color: #e6e8ee;
    border: 1px solid #3a3f4b;
    border-radius: 4px;
    padding: 2px 7px;
    font-size: 15px;
}

/*
 * The touch bar: keys for a device without a keyboard. Hidden until the script
 * marks it cantrip-touch: at once on a device with a touch screen (a phone, a
 * tablet, a touch laptop), otherwise at the first touch, so a mouse alone
 * never brings it up.
 * It sits above the notes and the overview,
 * so its buttons also close what they opened, and is always dark, like the
 * help overlay. The script adds cantrip-shown for a few seconds at a time; without
 * it the bar is transparent and lets taps through to the slide.
 */
body > #cantrip-touchbar { display: none; }
body > #cantrip-touchbar.cantrip-touch {
    position: fixed;
    top: 8px;
    right: 8px;
    display: flex;
    gap: 4px;
    padding: 4px;
    background: rgba(20, 22, 28, 0.72);
    border-radius: 10px;
    z-index: 16;
    opacity: 0;
    pointer-events: none;
    transition: opacity 300ms ease;
}
body > #cantrip-touchbar.cantrip-touch.cantrip-shown { opacity: 1; pointer-events: auto; }
body > #cantrip-touchbar > button {
    width: 40px;
    height: 40px;
    padding: 8px;
    border: 0;
    border-radius: 8px;
    background: transparent;
    color: #e6e8ee;
    cursor: pointer;
}
body > #cantrip-touchbar > button:active { background: rgba(255, 255, 255, 0.16); }
body > #cantrip-touchbar svg { display: block; width: 24px; height: 24px; }

/*
 * The presenter window (?presenter=1): a bar on top, the current slide on the
 * left, the next one top right, the notes below that. The script sets the
 * places that depend on the size of the window. Always dark but for the slides.
 */
body > #cantrip-presenter[hidden],
body > #cantrip-next[hidden],
body > #cantrip-hint[hidden] { display: none; }
body > #cantrip-presenter {
    position: fixed;
    inset: 0 0 auto 0;
    height: 48px;
    display: flex;
    align-items: center;
    gap: 28px;
    padding: 0 20px;
    background: #14161c;
    color: #e6e8ee;
    border-bottom: 2px solid var(--accent);
    font-size: 20px;
    font-variant-numeric: tabular-nums;
    z-index: 11;
}
body > #cantrip-presenter > button {
    border: 0;
    padding: 0;
    background: none;
    color: inherit;
    font: inherit;
    font-weight: 700;
    cursor: pointer;
}
body > #cantrip-presenter > [data-show="status"] { flex: 1; font-size: 16px; color: #ffb454; }
body > #cantrip-presenter > [data-show="time"] { color: #9aa0ad; }
body > #cantrip-next {
    position: fixed;
    color: #9aa0ad;
    font-size: 15px;
    line-height: 20px;
    cursor: pointer;
    z-index: 3;
}
body > #cantrip-progress.cantrip-presenting { top: 48px; }
body > #cantrip-deck.cantrip-presenting { top: 48px; }
body > #cantrip-deck.cantrip-presenting > .cantrip-slide {
    transition: none !important;
}
body > #cantrip-deck.cantrip-presenting > .cantrip-slide.cantrip-next {
    visibility: visible;
    opacity: 1;
    z-index: 2;
}
body > #cantrip-notes.cantrip-presenting {
    inset: 0 0 0 auto;
    width: auto;
    height: auto !important;
    max-height: none;
    border: 0;
    background: none;
}
body > #cantrip-notes.cantrip-presenting > #cantrip-clock { display: none; }
body > #cantrip-notes.cantrip-presenting p { font-size: 1em; }
body > #cantrip-touchbar.cantrip-presenting { display: none; }

/* Why the presenter window did not open. */
body > #cantrip-hint {
    position: fixed;
    left: 50%;
    bottom: 32px;
    transform: translateX(-50%);
    max-width: 80vw;
    padding: 12px 20px;
    border-radius: 10px;
    background: #14161c;
    color: #e6e8ee;
    font-size: 17px;
    z-index: 19;
}

body > #cantrip-overview {
    position: fixed;
    inset: 0;
    overflow: auto;
    padding: 28px;
    background: #0b0b0d;
    z-index: 15;
    display: grid;
    gap: 20px;
    grid-template-columns: repeat(auto-fill, minmax(260px, 1fr));
    align-content: start;
}

body > #cantrip-overview[hidden] { display: none; }

body > #cantrip-overview > .cantrip-thumb {
    cursor: pointer;
    border: 2px solid transparent;
    border-radius: var(--radius);
    background: var(--bg);
    color: var(--fg);
    padding: 16px 18px;
    min-height: 140px;
    overflow: hidden;
}

body > #cantrip-overview > .cantrip-thumb:hover,
body > #cantrip-overview > .cantrip-thumb:focus-visible {
    border-color: var(--accent);
    outline: none;
}
body > #cantrip-overview > .cantrip-thumb > .cantrip-thumb-n {
    font-size: 13px;
    color: var(--muted);
    font-variant-numeric: tabular-nums;
}
body > #cantrip-overview > .cantrip-thumb > .cantrip-thumb-t {
    font-size: 19px;
    font-weight: 600;
    color: var(--accent);
    margin-top: 6px;
}

@media print {
    html, body { background: #fff; height: auto; }
    body > #cantrip-progress,
    body > #cantrip-notes,
    body > #cantrip-help,
    body > #cantrip-black,
    body > #cantrip-touchbar,
    body > #cantrip-presenter,
    body > #cantrip-next,
    body > #cantrip-hint,
    body > #cantrip-overview {
        display: none !important;
    }
    body > #cantrip-deck .cantrip-hidden { visibility: visible !important; }
    body > #cantrip-deck { position: static; display: block; overflow: visible; }
    body > #cantrip-deck > .cantrip-slide {
        visibility: visible !important;
        opacity: 1 !important;
        translate: none !important;
        scale: none !important;
        rotate: none !important;
        clip-path: none !important;
        filter: none !important;
        transition: none !important;
        position: relative;
        left: auto;
        top: auto;
        margin: 0;
        transform: none !important;
        page-break-after: always;
        break-after: page;
        width: 100%;
        height: 100vh;
    }
    body > #cantrip-deck > .cantrip-slide:last-child { page-break-after: auto; break-after: auto; }
}

@page { size: %w%px %h%px; margin: 0; }
';
}

