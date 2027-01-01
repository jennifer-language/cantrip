# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.1

/**
 * White-box tests for the HTML slideshow renderer.
 * @module htmloutTest
 * @author mplx <mplx@jennifer-lang.dev>
 * @license LGPL-3.0-only
 */

use testing;
use time;
use maps;

/**
 * A two-slide deck with notes, metadata, and inline markup to escape.
 * @return {slides.Deck} the fixture every test here renders
 */
func fixture() {
    return slides.parse("---\ntitle: T & \"Q\"\nauthor: A <a@b>\ndate: 2026-01-01\n" +
        "theme: plain\nmode: dark\nratio: 4:3\n---\n" +
        "# One & Only\n\nText with **bold**.\n\n<!-- notes: say this -->\n\n" +
        "---\n\n## Two\n\n- a\n- b\n");
}

/**
 * Render a theme or ratio and report how it failed.
 * @param name {string} the theme name to put in the options
 * @return {string} the Error kind it threw, "" when it did not throw
 */
func themeFailure(name as string) {
    def opts as Options init defaults();
    $opts.theme = $name;
    try {
        pickTheme(fixture(), $opts);
    } catch (e) {
        return $e.kind;
    }
    return "";
}

/**
 * Resolve a ratio and report how it failed.
 * @param name {string} the ratio name to put in the options
 * @return {string} the Error kind it threw, "" when it did not throw
 */
func ratioFailure(name as string) {
    def opts as Options init defaults();
    $opts.ratio = $name;
    try {
        pickStage(fixture(), $opts);
    } catch (e) {
        return $e.kind;
    }
    return "";
}

/** The generator name is the command's own name. */
func testGenerator() {
    testing.assertEqual(GENERATOR, "cantrip");
}

/** The defaults are safe: notes on, numbers on, raw HTML off. */
func testDefaults() {
    def opts as Options init defaults();
    testing.assertEqual($opts.theme, "");
    testing.assertEqual($opts.ratio, "");
    testing.assertEqual($opts.footer, "");
    testing.assertTrue($opts.notes);
    testing.assertTrue($opts.numbers);
    testing.assertFalse($opts.rawHtml);
}

/** An option overrides front matter, which overrides the default. */
func testPickTheme() {
    def opts as Options init defaults();
    testing.assertEqual(pickTheme(fixture(), $opts).name, "plain");
    testing.assertTrue(pickTheme(fixture(), $opts).dark);
    $opts.theme = "solar";
    testing.assertEqual(pickTheme(fixture(), $opts).name, "solar");
    $opts.mode = "light";
    testing.assertFalse(pickTheme(fixture(), $opts).dark);
    testing.assertEqual(pickTheme(slides.parse("# H"), defaults()).name, theme.DEFAULT_THEME);
    testing.assertFalse(pickTheme(slides.parse("# H"), defaults()).dark);
}

/** The same precedence holds for the stage. */
func testPickStage() {
    def opts as Options init defaults();
    testing.assertEqual(pickStage(fixture(), $opts).name, "4:3");
    $opts.ratio = "16:9";
    testing.assertEqual(pickStage(fixture(), $opts).name, "16:9");
    testing.assertEqual(pickStage(slides.parse("# H"), defaults()).name, theme.DEFAULT_RATIO);
}

/** An unknown name is a catchable theme error, not a silent default. */
func testPickRejectsUnknown() {
    testing.assertEqual(themeFailure("nope"), "theme");
    testing.assertEqual(themeFailure("solar"), "");
    testing.assertEqual(ratioFailure("21:9"), "theme");
    testing.assertEqual(ratioFailure("16:9"), "");
}

/** An attribute value escapes the quote that would end it. */
func testAttrValue() {
    testing.assertEqual(attrValue("a \" b"), "a &quot; b");
    testing.assertEqual(attrValue("a & b"), "a &amp; b");
    testing.assertEqual(attrValue("<x>"), "&lt;x&gt;");
    testing.assertEqual(attrValue("plain"), "plain");
    testing.assertEqual(attrValue(""), "");
}

/** Escaping an attribute leaves no bare quote behind. */
func testAttrValueCannotBreakOut() {
    def hostile as string init "\" onload=\"alert(1)";
    def got as string init attrValue($hostile);
    testing.assertFalse(strings.contains($got, "\""));
    testing.assertContains($got, "&quot;");
}

/** A slide body renders as Markdown, with raw HTML escaped by default. */
func testBody() {
    def slide as slides.Slide init fixture().slides[0];
    def got as string init body($slide, defaults());
    testing.assertContains($got, "<h1>");
    testing.assertContains($got, "<strong>bold</strong>");
}

/** Raw HTML is escaped unless the caller opts in. */
func testBodyRawHtml() {
    def slide as slides.Slide init slides.parse("<div>raw</div>").slides[0];
    testing.assertContains(body($slide, defaults()), "&lt;div&gt;");
    def opts as Options init defaults();
    $opts.rawHtml = true;
    testing.assertContains(body($slide, $opts), "<div>raw</div>");
}

/** A section carries its number, its label, and its furniture. */
func testSection() {
    def slide as slides.Slide init fixture().slides[0];
    def opts as Options init defaults();
    $opts.footer = "Foot & Co";
    def got as string init section($slide, 2, $opts);
    testing.assertContains($got, "<section class=\"cantrip-slide\" id=\"cantrip-slide-1\"");
    testing.assertContains($got, "data-n=\"1\"");
    testing.assertContains($got, "aria-label=\"One &amp; Only\"");
    testing.assertContains($got, "<div class=\"cantrip-slide-number\">1 / 2</div>");
    testing.assertContains($got, "Foot &amp; Co");
    testing.assertContains($got, "cantrip-slide-notes");
    testing.assertContains($got, "</section>");
}

/** Turning the furniture off leaves it out. */
func testSectionWithoutFurniture() {
    def slide as slides.Slide init fixture().slides[0];
    def opts as Options init defaults();
    $opts.numbers = false;
    $opts.notes = false;
    def got as string init section($slide, 2, $opts);
    testing.assertFalse(strings.contains($got, "cantrip-slide-number"));
    testing.assertFalse(strings.contains($got, "cantrip-slide-notes"));
    testing.assertFalse(strings.contains($got, "cantrip-slide-footer"));
}

/**
 * The credit is off by default; turned on, it is on the first slide only,
 * before the counter and the notes (the script reads the notes as the last
 * child), with the address as a link.
 */
func testSectionCredit() {
    def deck as slides.Deck init fixture();
    testing.assertFalse(strings.contains(
        section($deck.slides[0], 2, defaults()),
        "cantrip-slide-credit"));
    def opts as Options init defaults();
    $opts.credit = true;
    def first as string init section($deck.slides[0], 2, $opts);
    testing.assertContains(
        $first,
        '<div class="cantrip-slide-credit">Powered by Jennifer&#39;s Cantrip - ' +
            'Markdown into slide decks, <a href="https://github.com/jennifer-language/cantrip">' +
            'https://github.com/jennifer-language/cantrip</a></div>' +
            '<div class="cantrip-slide-number">');
    testing.assertTrue(strings.indexOf($first, "cantrip-slide-credit") <
        strings.indexOf($first, "cantrip-slide-notes"));
    testing.assertFalse(strings.contains(
        section($deck.slides[1], 2, $opts),
        "cantrip-slide-credit"));
    testing.assertContains(script(), '!c.classList.contains("cantrip-slide-credit")');
    # Bottom left on the counter's line; above the footer, which comes first, when there is one.
    $opts.footer = "F";
    def withFooter as string init section($deck.slides[0], 2, $opts);
    testing.assertTrue(
        strings.indexOf($withFooter, "cantrip-slide-footer") <
            strings.indexOf($withFooter, "cantrip-slide-credit"));
    def page as string init render($deck, $opts);
    testing.assertContains(
        $page,
        '.cantrip-slide > div.cantrip-slide-credit {' +
            "\n    position: absolute;\n    left: 80px;\n    bottom: 44px;");
    testing.assertContains(
        $page,
        '.cantrip-slide > div.cantrip-slide-footer ~ div.cantrip-slide-credit { bottom: 72px; }');
}

/** A slide with no notes carries no notes element even when notes are on. */
func testSectionNoNotes() {
    def slide as slides.Slide init fixture().slides[1];
    testing.assertFalse(strings.contains(section($slide, 2, defaults()), "cantrip-slide-notes"));
}

/** A slide's label is its heading, else its number. */
func testLabel() {
    testing.assertEqual(label(fixture().slides[0]), "One & Only");
    def bare as slides.Slide init slides.parse("no heading").slides[0];
    testing.assertEqual(label($bare), "Slide 1");
}

/** The overview holds one jump target per slide. */
func testOverview() {
    def got as string init overview(fixture());
    testing.assertContains($got, "id=\"cantrip-overview\"");
    testing.assertContains($got, "hidden");
    testing.assertContains($got, "data-go=\"1\"");
    testing.assertContains($got, "data-go=\"2\"");
    testing.assertEqual(len(strings.split($got, "data-go=")), 3);
}

/** An empty deck still produces a well-formed, empty overview. */
func testOverviewEmpty() {
    def got as string init overview(slides.parse(""));
    testing.assertContains($got, "id=\"cantrip-overview\"");
    testing.assertFalse(strings.contains($got, "data-go="));
}

/** The head carries the metadata, escaped, plus the stylesheet. */
func testHead() {
    def deck as slides.Deck init fixture();
    def got as string init head($deck, "plain", theme.stage("4:3"));
    testing.assertContains($got, "<meta charset=\"utf-8\">");
    testing.assertContains($got, "name=\"viewport\"");
    testing.assertContains($got, "content=\"cantrip\"");
    testing.assertContains($got, "content=\"A &lt;a@b&gt;\"");
    testing.assertContains($got, "content=\"2026-01-01\"");
    testing.assertContains($got, ':root[data-mode="dark"] {');
    testing.assertContains($got, "<title>T &amp; &quot;Q&quot;</title>");
    testing.assertContains($got, "<style>");
    testing.assertContains($got, "</head>");
}

/** A deck with no metadata gets a usable title and no empty meta tags. */
func testHeadWithoutMetadata() {
    def deck as slides.Deck init slides.parse("no heading at all");
    def got as string init head($deck, "plain", theme.stage("16:9"));
    testing.assertContains($got, "<title>Slides</title>");
    testing.assertFalse(strings.contains($got, "name=\"author\""));
    testing.assertFalse(strings.contains($got, "name=\"date\""));
    testing.assertFalse(strings.contains($got, "name=\"description\""));
    testing.assertFalse(strings.contains($got, "name=\"keywords\""));
}

/** `description` and `keywords` become meta tags; `subject` stands in for a missing description. */
func testHeadSearchMetadata() {
    def own as slides.Deck init slides.parse("---\ndescription: Why <this>\nsubject: S\n" +
        "keywords: a, b\n---\n# X\n");
    def got as string init head($own, "plain", theme.stage("16:9"));
    testing.assertContains($got, "<meta name=\"description\" content=\"Why &lt;this&gt;\">");
    testing.assertContains($got, "<meta name=\"keywords\" content=\"a, b\">");
    def fallback as slides.Deck init slides.parse("---\nsubject: From the PDF\n---\n# X\n");
    testing.assertContains(
        head($fallback, "plain", theme.stage("16:9")),
        "<meta name=\"description\" content=\"From the PDF\">");
}

/**
 * The page opens in the mode `--mode` or the `mode:` of the deck names, else light,
 * and the script lets the viewer switch it with m or `?mode=`.
 */
func testModeInPage() {
    testing.assertContains(render(fixture(), defaults()), "<html lang=\"en\" data-mode=\"dark\">");
    def opts as Options init defaults();
    $opts.mode = "light";
    testing.assertContains(render(fixture(), $opts), "data-mode=\"light\">");
    testing.assertContains(render(slides.parse("# H"), defaults()), "data-mode=\"light\">");
    $opts.mode = "auto";
    testing.assertContains(render(fixture(), $opts), "data-mode=\"auto\">");
    $opts.mode = "sepia";
    def kind as string init "";
    try {
        render(fixture(), $opts);
    } catch (e) {
        $kind = $e.kind;
    }
    testing.assertEqual($kind, "theme");
    def js as string init script();
    testing.assertContains($js, "prefers-color-scheme: dark");
    testing.assertContains($js, "query.get(\"mode\")");
    testing.assertContains($js, "root.dataset.mode");
}

/** The help panel documents the keys the script actually binds. */
func testHelpPanel() {
    def got as string init helpPanel();
    def js as string init script();
    testing.assertContains($got, "id=\"cantrip-help\"");
    testing.assertContains($got, "hidden");
    for (def key in ["o", "s", "m", "f", "?"]) {
        testing.assertContains($got, "<kbd>" + $key + "</kbd>");
        testing.assertContains($js, "=== \"" + $key + "\"");
    }
}

/**
 * The notes panel starts below the slide; shift+s moves it on through top,
 * left and right and back, the help names that key, and the stylesheet has a
 * rule for each place.
 */
func testNotesPlaces() {
    def page as string init render(fixture(), defaults());
    def js as string init script();
    testing.assertContains($page, '<aside id="cantrip-notes" hidden data-at="bottom"');
    testing.assertContains($js, 'var places = ["bottom", "top", "left", "right"];');
    testing.assertContains($js, 'notes.dataset.at = places[(i + 1) % places.length];');
    testing.assertContains($js, 'deck.style[place] = notes.getBoundingClientRect().width + "px";');
    testing.assertContains($js, 'deck.style[place] = tallest + "px";');
    testing.assertContains(helpPanel(), "<kbd>shift</kbd>+<kbd>s</kbd>");
    testing.assertContains(helpPanel(), "move the speaker notes");
    for (def at in ["top", "left", "right"]) {
        testing.assertContains($page, 'body > #cantrip-notes[data-at="' + $at + '"]');
    }
}

/**
 * The notes panel carries a clock, t restarts it, and b or . blacks the
 * screen out; the help names both keys, the page has the black screen even
 * without notes, and print never shows it.
 */
func testClockAndBlackScreen() {
    def page as string init render(fixture(), defaults());
    def js as string init script();
    testing.assertContains(
        $page,
        '</h2><span id="cantrip-clock" role="timer" title="restart the talk clock">0:00</span>');
    testing.assertContains($page, '<div id="cantrip-black" hidden></div>');
    testing.assertContains($js, 'else if (k === "t") { restartClock(); }');
    testing.assertContains($js, 'else if (k === "b" || k === ".") { toggleBlack(); }');
    testing.assertContains($js, 'if (blackOn) { toggleBlack(); return; }');
    testing.assertContains(
        $js,
        'if (moved && clockStart === null && !linked()) { restartClock(); }');
    testing.assertContains(helpPanel(), "<kbd>t</kbd>");
    testing.assertContains(helpPanel(), "<kbd>b</kbd> <kbd>.</kbd>");
    def opts as Options init defaults();
    $opts.notes = false;
    def bare as string init render(fixture(), $opts);
    testing.assertContains($bare, '<div id="cantrip-black" hidden></div>');
    testing.assertFalse(strings.contains($bare, "id=\"cantrip-clock\""));
    testing.assertContains($page, "    body > #cantrip-black,");
}

/**
 * The presenter window: w opens the same page with ?presenter=1, and the two
 * windows listen only to each other. What it does is tested in a browser, by
 * scripts/browser-check.sh.
 */
func testPresenterWindow() {
    def page as string init render(fixture(), defaults());
    def js as string init script();
    testing.assertContains($page, '<div id="cantrip-presenter" hidden>');
    testing.assertContains($page, '<div id="cantrip-next" hidden data-next="Next slide"');
    testing.assertContains($js, 'else if (k === "w") { present(); }');
    testing.assertContains($js, 'if (!fromPartner(e)) { return; }');
    testing.assertContains($js, 'if (!filed && e.origin !== location.origin) { return false; }');
    testing.assertContains(helpPanel(), "<kbd>w</kbd>");
    testing.assertContains($page, "    body > #cantrip-presenter,");
    def opts as Options init defaults();
    $opts.notes = false;
    testing.assertContains(render(fixture(), $opts), '<div id="cantrip-presenter" hidden>');
    def french as string init presenterPanel(locale.words("fr"));
    testing.assertContains($french, 'data-next="Diapositive suivante"');
    testing.assertContains($french, "fenêtre de l&#39;orateur");
}

/**
 * What the viewer changes (notes, their place, the mode, the clock) is kept
 * in sessionStorage per page and read back over the built start, so a reload
 * by `cantrip serve` keeps it; storage that fails is ignored.
 */
func testViewerStateIsKept() {
    def js as string init script();
    testing.assertContains(
        $js,
        'var stateKey = "cantrip:" + location.pathname + (presenting ? ":presenter" : "");');
    testing.assertContains($js, '} catch (err) {' + "\n" + '        kept = {};');
    testing.assertContains(
        $js,
        'if (notes && places.indexOf(kept.at) >= 0) { notes.dataset.at = kept.at; }');
    testing.assertContains(
        $js,
        'if (typeof kept.notes === "boolean") { startNotes = kept.notes; }');
    testing.assertContains(
        $js,
        'if (kept.mode === "light" || kept.mode === "dark") { root.dataset.mode = kept.mode; }');
    testing.assertContains(
        $js,
        'var clockStart = typeof kept.clock === "number" ? kept.clock : null;');
}

/** The touch bar has a button per key action, notes only with the panel. */
func testTouchBar() {
    def got as string init touchBar(true);
    def js as string init script();
    testing.assertContains($got, "id=\"cantrip-touchbar\"");
    for (def act in ["overview", "notes", "mode", "fullscreen"]) {
        testing.assertContains($got, "data-act=\"" + $act + "\"");
        testing.assertContains($js, "act === \"" + $act + "\"");
    }
    testing.assertFalse(strings.contains(touchBar(false), "data-act=\"notes\""));
    testing.assertContains($js, 'addEventListener("touchstart", useTouch');
    def page as string init render(slides.parse("# One"), defaults());
    testing.assertContains($page, "id=\"cantrip-touchbar\"");
}

/** The document language comes from front matter, defaulting to English. */
func testLanguage() {
    testing.assertEqual(language(slides.parse("---\nlang: de\n---\n# H")), "de");
    testing.assertEqual(language(slides.parse("# H")), "en");
}

/** A rendered deck is one well-formed document holding every slide. */
func testRender() {
    def got as string init render(fixture(), defaults());
    testing.assertTrue(strings.startsWith($got, "<!doctype html>"));
    testing.assertTrue(strings.endsWith($got, "</html>\n"));
    testing.assertContains($got, "<html lang=\"en\" data-mode=\"dark\">");
    testing.assertEqual(len(strings.split($got, "<section class=\"cantrip-slide\"")), 3);
    testing.assertEqual(len(strings.split($got, "</section>")), 3);
    testing.assertContains($got, "id=\"cantrip-progress\"");
    testing.assertContains($got, "id=\"cantrip-deck\"");
    testing.assertContains($got, "id=\"cantrip-notes\"");
    testing.assertContains($got, "id=\"cantrip-overview\"");
    testing.assertContains($got, "id=\"cantrip-help\"");
    testing.assertContains($got, "<script>");
}

/** The stage's geometry reaches the script through the deck element. */
func testRenderCarriesGeometry() {
    def got as string init render(fixture(), defaults());
    testing.assertContains($got, "data-w=\"1024\"");
    testing.assertContains($got, "data-h=\"768\"");
}

/** With notes off there is no notes panel for the script to find. */
func testRenderWithoutNotes() {
    def opts as Options init defaults();
    $opts.notes = false;
    def got as string init render(fixture(), $opts);
    testing.assertFalse(strings.contains($got, "id=\"cantrip-notes\""));
    testing.assertContains($got, "notes && !notes.hidden");
}

/**
 * Ids and classes a deck gives its headings cannot stand in for the
 * slideshow's own parts: the parts are prefixed, the script finds each one as
 * a child of `body` (a heading never is), and the slides as children of the
 * deck element, so the heading keeps its attributes and the slide count holds.
 */
func testHeadingAttributesCannotCollide() {
    # Raw strings: a brace in a cooked string opens an interpolation slot.
    def src as string init strings.join(
        [
            '## A {#cantrip-help .cantrip-slide}',
            "",
            "---",
            "",
            '## B {#help .slide}',
            "",
            '## C {#cantrip-deck .cantrip-slide-notes}',
            "",
            '## D {#overview}',
            "",
            "<!-- notes: n -->"
        ],
        "\n");
    def got as string init render(slides.parse($src), defaults());
    testing.assertEqual(len(strings.split($got, "<section class=\"cantrip-slide\"")), 3);
    testing.assertContains($got, "<h2 id=\"cantrip-help\" class=\"cantrip-slide\">A</h2>");
    testing.assertContains($got, "<h2 id=\"help\" class=\"slide\">B</h2>");
    def js as string init script();
    testing.assertFalse(strings.contains($js, "getElementById"));
    testing.assertFalse(strings.contains($js, "document.querySelectorAll"));
    testing.assertContains($js, "document.querySelector(\"body > #cantrip-\" + id)");
    testing.assertContains($js, "deck.querySelectorAll(\":scope > .cantrip-slide\")");
    testing.assertContains($js, "querySelector(\":scope > div.cantrip-slide-notes:last-child\")");
    testing.assertContains($js, "notes.querySelector(\":scope > #cantrip-notes-body\")");
}

/** An empty deck renders a valid document with no slides. */
func testRenderEmpty() {
    def got as string init render(slides.parse(""), defaults());
    testing.assertTrue(strings.startsWith($got, "<!doctype html>"));
    testing.assertFalse(strings.contains($got, "<section class=\"cantrip-slide\""));
}

/** Every theme and ratio renders without leaving a placeholder behind. */
func testRenderEveryTheme() {
    for (def name in theme.names()) {
        def opts as Options init defaults();
        $opts.theme = $name;
        def got as string init render(fixture(), $opts);
        testing.assertFalse(strings.contains($got, "%bg%"));
        testing.assertContains($got, theme.theme($name, "light").background);
        testing.assertContains($got, theme.theme($name, "dark").background);
    }
}

/** The script opens and closes its own braces, and binds what it needs. */
func testScript() {
    def got as string init script();
    # Braces need a raw literal: a cooked "{" opens an interpolation slot.
    testing.assertEqual(len(strings.split($got, '{')), len(strings.split($got, '}')));
    testing.assertEqual(len(strings.split($got, "(")), len(strings.split($got, ")")));
    testing.assertFalse(strings.contains($got, "'"));
    testing.assertContains($got, "keydown");
    testing.assertContains($got, "hashchange");
    testing.assertContains($got, "resize");
    testing.assertContains($got, "querySelectorAll(\":scope > .cantrip-slide\")");
}

/** A key cap in prose renders as a real `<kbd>` element. */
func testKeyCaps() {
    def got as string init body(slides.parse("Press <kbd>s</kbd> now.").slides[0], defaults());
    testing.assertContains($got, "<kbd>s</kbd>");
    testing.assertFalse(strings.contains($got, "&lt;kbd&gt;"));
}

/** A key cap shown as code stays escaped, inline or in a block. */
func testKeyCapsLeavesCode() {
    def src as string init "Write `<kbd>x</kbd>`.\n\n```html\n<kbd>y</kbd>\n```\n\n<kbd>z</kbd>";
    def got as string init body(slides.parse($src).slides[0], defaults());
    testing.assertContains($got, "<code>&lt;kbd&gt;x&lt;/kbd&gt;</code>");
    testing.assertContains($got, '&lt;<span class="hljs-name">kbd</span>&gt;y&lt;/');
    testing.assertFalse(strings.contains($got, "<kbd>y"));
    testing.assertContains($got, "<kbd>z</kbd>");
    def plain as Options init defaults();
    $plain.highlight = false;
    $got = body(slides.parse($src).slides[0], $plain);
    testing.assertContains($got, "&lt;kbd&gt;y&lt;/kbd&gt;");
    testing.assertContains($got, "<kbd>z</kbd>");
    testing.assertEqual(keyCaps("<p>plain</p>"), "<p>plain</p>");
}

/** Only the bare tags are restored; anything carrying attributes stays text. */
func testUnescapeKbd() {
    testing.assertEqual(unescapeKbd("&lt;kbd&gt;s&lt;/kbd&gt;"), "<kbd>s</kbd>");
    def hostile as string init "&lt;kbd onclick=&quot;x&quot;&gt;s&lt;/kbd&gt;";
    testing.assertFalse(strings.contains(unescapeKbd($hostile), "<kbd onclick"));
}

/** Notes render their key caps too. */
func testKeyCapsInNotes() {
    def deck as slides.Deck init slides.parse("# A\n\n<!-- notes: press <kbd>f</kbd> -->");
    testing.assertContains(section($deck.slides[0], 1, defaults()), "<kbd>f</kbd>");
}

/**
 * The script fits with a bare scale about the slide centre, and marks every
 * slide past, current, or future for the transitions to animate.
 */
func testScriptMarksSlidesForTransitions() {
    def got as string init script();
    testing.assertContains($got, "s.style.transform = \"scale(\" + k + \")\"");
    testing.assertFalse(strings.contains($got, "translate(-50%"));
    testing.assertContains($got, "toggle(\"cantrip-past\", i < at)");
    testing.assertContains($got, "toggle(\"cantrip-current\", i === at)");
    testing.assertContains($got, "toggle(\"cantrip-future\", i > at)");
    testing.assertContains($got, "deck.classList.add(\"cantrip-ready\")");
}

/** Every transition is known, and the default is one of them. */
func testTransitions() {
    testing.assertEqual(transitions()[..4], ["none", "random", "fade", "slide"]);
    testing.assertEqual(len(transitions()), 11);
    testing.assertContains(transitions(), DEFAULT_TRANSITION);
    testing.assertEqual(defaults().transition, "");
}

/** An option beats the front matter, which beats the default. */
func testPickTransition() {
    def plain as slides.Deck init slides.parse("# A");
    def asked as slides.Deck init slides.parse("---\ntransition: Zoom\n---\n# A");
    testing.assertEqual(pickTransition($plain, defaults()), DEFAULT_TRANSITION);
    testing.assertEqual(pickTransition($asked, defaults()), "zoom");
    def opts as Options init defaults();
    $opts.transition = " slide ";
    testing.assertEqual(pickTransition($asked, $opts), "slide");
}

/** An unknown transition is refused by name, with the known ones listed. */
func testPickTransitionUnknown() {
    def opts as Options init defaults();
    $opts.transition = "spin";
    def message as string init "";
    try {
        pickTransition(slides.parse("# A"), $opts);
    } catch (e) {
        testing.assertEqual($e.kind, "theme");
        $message = $e.message;
    }
    testing.assertContains($message, "spin");
    testing.assertContains($message, "zoom");
}

/** The chosen transition lands on the deck element, where the CSS reads it. */
func testRenderCarriesTransition() {
    def opts as Options init defaults();
    $opts.transition = "slide";
    testing.assertContains(render(slides.parse("# A"), $opts), "data-transition=\"slide\"");
    def plain as string init render(slides.parse("# A"), defaults());
    testing.assertContains($plain, "data-transition=\"fade\"");
    testing.assertFalse(strings.contains($plain, "data-random="));
    $opts.transition = "random";
    testing.assertContains(
        render(slides.parse("# A"), $opts),
        "data-transition=\"random\" data-random=\"fade slide zoom rise cover wipe ");
}

/**
 * A key handled on an overview thumbnail stops there, so a space that picks a
 * slide is not also read by the deck as "next slide".
 */
func testScriptStopsThumbnailKeys() {
    testing.assertContains(script(), "e.stopPropagation();");
}

/** The script never carries a stray interpolation slot. */
func testScriptHasNoTemplatePlaceholders() {
    testing.assertFalse(strings.contains(script(), "%w%"));
    testing.assertFalse(strings.contains(script(), "%h%"));
}

/**
 * A two-slide deck whose front matter sets the start options.
 * @param lines {string} front-matter lines, each ending in a newline
 * @return {slides.Deck} the deck
 */
func startDeck(lines as string) {
    return slides.parse("---\n" + $lines + "---\n# One\n\n<!-- notes: n -->\n\n---\n\n## Two\n");
}

/**
 * Resolve the start options and report how they failed.
 * @param deck {slides.Deck} the deck
 * @param opts {Options} the options
 * @return {string} "kind: message", "" when it did not throw
 */
func startFailure(deck as slides.Deck, opts as Options) {
    try {
        pickStart($deck, $opts);
    } catch (e) {
        return $e.kind + ": " + $e.message;
    }
    return "";
}

/** With nothing set, the slideshow opens closed on slide 1, as before. */
func testPickStartDefaults() {
    testing.assertEqual(
        pickStart(fixture(), defaults()),
        Start{notes: false, slide: 1, overview: false, notesPlace: "bottom"});
    def got as string init render(fixture(), defaults());
    testing.assertContains(
        $got,
        " data-notes=\"closed\" data-slide=\"1\" data-overview=\"closed\">");
}

/** The front matter sets the start; values are case-insensitive. */
func testPickStartFromFrontMatter() {
    def deck as slides.Deck init startDeck("notes: Open\nslide: 2\noverview: open\n");
    testing.assertEqual(
        pickStart($deck, defaults()),
        Start{notes: true, slide: 2, overview: true, notesPlace: "bottom"});
    testing.assertContains(
        render($deck, defaults()),
        " data-notes=\"open\" data-slide=\"2\" data-overview=\"open\">");
}

/** An option (the command line) wins over the front matter. */
func testPickStartOptionsWin() {
    def deck as slides.Deck init startDeck("notes: open\nslide: 2\noverview: open\n");
    def opts as Options init defaults();
    $opts.startNotes = "closed";
    $opts.startSlide = "1";
    $opts.startOverview = "closed";
    testing.assertEqual(
        pickStart($deck, $opts),
        Start{notes: false, slide: 1, overview: false, notesPlace: "bottom"});
    def only as Options init defaults();
    $only.startNotes = "open";
    testing.assertEqual(
        pickStart(startDeck("slide: 2\n"), $only),
        Start{notes: true, slide: 2, overview: false, notesPlace: "bottom"});
}

/**
 * The notes panel starts where `notes-place:` or the option says, bottom by
 * default; the option wins, values are case-insensitive, and the page reads
 * ?notes-place= from its URL against the same places the panel moves through.
 */
func testNotesPlaceStart() {
    testing.assertEqual(pickStart(fixture(), defaults()).notesPlace, "bottom");
    def deck as slides.Deck init startDeck("notes-place: Right
");
    testing.assertEqual(pickStart($deck, defaults()).notesPlace, "right");
    testing.assertContains(
        render($deck, defaults()),
        '<aside id="cantrip-notes" hidden data-at="right"');
    def opts as Options init defaults();
    $opts.notesPlace = "top";
    testing.assertEqual(pickStart($deck, $opts).notesPlace, "top");
    testing.assertEqual(
        startFailure(startDeck("notes-place: side\n"), defaults()),
        "start: notes-place wants bottom, top, left, right, got \"side\"");
    testing.assertEqual(notesPlace(""), "bottom");
    testing.assertEqual(NOTES_PLACES, ["bottom", "top", "left", "right"]);
    def js as string init script();
    testing.assertContains($js, 'var places = ["bottom", "top", "left", "right"];');
    testing.assertContains($js, 'var askedPlace = query.get("notes-place");');
    testing.assertContains(
        $js,
        'if (notes && places.indexOf(askedPlace) >= 0) { notes.dataset.at = askedPlace; }');
}

/**
 * The notes heading is the language's words unless the option or the deck's
 * `notes-title:` names another; it is the panel's label and the touch-bar
 * button's too, and is escaped like any deck text.
 */
func testNotesTitle() {
    def plain as string init render(fixture(), defaults());
    testing.assertContains($plain, "<h2>Speaker notes</h2>");
    def deck as slides.Deck init startDeck("notes-title: Script & cues\n");
    def got as string init render($deck, defaults());
    testing.assertContains($got, "<h2>Script &amp; cues</h2>");
    testing.assertContains(
        $got,
        '<aside id="cantrip-notes" hidden data-at="bottom" aria-label="Script &amp; cues"');
    testing.assertContains($got, 'data-act="notes" aria-label="Script &amp; cues"');
    def opts as Options init defaults();
    $opts.notesTitle = "What to say";
    testing.assertEqual(notesTitle($deck, $opts, locale.words("en")), "What to say");
    testing.assertEqual(
        notesTitle(startDeck("lang: de\n"), defaults(), locale.words("de")),
        "Sprechernotizen");
}

/** A bad value in the front matter is refused at build time. */
func testPickStartRejectsBadValues() {
    testing.assertEqual(
        startFailure(startDeck("notes: yes\n"), defaults()),
        "start: notes wants open or closed, got \"yes\"");
    testing.assertContains(
        startFailure(startDeck("overview: 1\n"), defaults()),
        "overview wants open or closed");
    testing.assertContains(
        startFailure(startDeck("slide: 0\n"), defaults()),
        "slide wants a slide number from 1");
    testing.assertContains(
        startFailure(startDeck("slide: two\n"), defaults()),
        "slide wants a slide number");
    testing.assertEqual(
        startFailure(startDeck("slide: 3\n"), defaults()),
        "start: slide 3 is past the end; the deck has 2 slide(s)");
}

/** Open notes in a page built without them are an error, not ignored. */
func testPickStartOpenNotesNeedNotes() {
    def opts as Options init defaults();
    $opts.notes = false;
    testing.assertContains(
        startFailure(startDeck("notes: open\n"), $opts),
        "notes: open needs the notes");
    testing.assertEqual(startFailure(startDeck("notes: closed\n"), $opts), "");
    $opts.startNotes = "open";
    testing.assertContains(startFailure(fixture(), $opts), "notes: open needs the notes");
}

/** The script reads the start from the deck, lets the URL override it, and keeps s. */
func testScriptStart() {
    def js as string init script();
    testing.assertContains($js, 'var query = new URLSearchParams(location.search);');
    testing.assertContains($js, 'if (v === "1") { return true; }');
    testing.assertContains($js, 'if (v === "0") { return false; }');
    testing.assertContains(
        $js,
        'var startNotes = asked("notes", deck.dataset.notes === "open" && roomy);');
    testing.assertContains(
        $js,
        'var startOverview = asked("overview", deck.dataset.overview === "open");');
    testing.assertContains($js, 'return isNaN(n) ? startSlide : n - 1;');
    testing.assertContains(
        $js,
        'if (e.shiftKey) { moveNotes(); } else { setNotes(notes.hidden); keep(); }');
    testing.assertContains($js, '(min-width: 800px) and (min-height: 560px)');
}

/** open / closed is case-insensitive; "" is closed; anything else is refused. */
func testOpenClosed() {
    testing.assertTrue(openClosed("notes", "open"));
    testing.assertTrue(openClosed("notes", "OPEN"));
    testing.assertFalse(openClosed("notes", "closed"));
    testing.assertFalse(openClosed("notes", ""));
    testing.assertThrowsArgs("openClosed", ["notes", "1"], "start");
}

/** `--theme` and `--mode` win over the front matter, which wins over the defaults. */
func testThemeNameAndPickMode() {
    def opts as Options init defaults();
    testing.assertEqual(themeName(fixture(), $opts), "plain");
    testing.assertEqual(pickMode(fixture(), $opts), "dark");
    testing.assertEqual(themeName(slides.parse("# H"), $opts), "");
    testing.assertEqual(pickMode(slides.parse("# H"), $opts), "light");
    $opts.theme = "ivy";
    $opts.mode = " Light ";
    testing.assertEqual(themeName(fixture(), $opts), "ivy");
    testing.assertEqual(pickMode(fixture(), $opts), "light");
}

/**
 * Render a deck's slides with the default options and report how it failed.
 * @param deck {slides.Deck} the deck to render
 * @return {string} the Error kind it threw, "" when it did not throw
 */
func renderFailure(deck as slides.Deck) {
    try {
        render($deck, defaults());
    } catch (e) {
        return $e.kind;
    }
    return "";
}

/** A code block in a known language comes out in highlight.js spans. */
func testBodyHighlightsCode() {
    def md as string init "# C\n\n```jennifer\ndef x as int init 1;\n```\n";
    def slide as slides.Slide init slides.parse($md).slides[0];
    def got as string init body($slide, defaults());
    testing.assertContains(
        $got,
        '<pre><code class="language-jennifer"><span class="hljs-keyword">def</span> x');
    testing.assertContains($got, '<span class="hljs-number">1</span>;</code></pre>');
}

/** A block in no language, or one the highlighter lacks, renders as before. */
func testBodyLeavesUnknownCodePlain() {
    def md as string init "```\nlet x = 1;\n```\n\n```rust\nfn main() \{\}\n```\n\nText `code`.";
    def slide as slides.Slide init slides.parse($md).slides[0];
    def plain as Options init defaults();
    $plain.highlight = false;
    testing.assertEqual(body($slide, defaults()), body($slide, $plain));
    testing.assertFalse(strings.contains(body($slide, defaults()), "hljs-"));
}

/**
 * Code that holds markup stays text: the highlighter escapes it, so neither a
 * `</code>` nor a `<script>` in a block can end the block or run.
 */
func testHighlightingKeepsCodeEscaped() {
    def md as string init "```html\n</code></pre><script>alert(1)</script> & x\n```\n\n" +
        "```js\nconst s = \"</code><script>\" + a && b;\n```\n\n" +
        "```jennifer\n# </code> & <b>\n```\n";
    def got as string init body(slides.parse($md).slides[0], defaults());
    testing.assertFalse(strings.contains($got, "<script"));
    testing.assertFalse(strings.contains($got, "<b>"));
    testing.assertEqual(len(strings.split($got, "</code>")), 4);
    testing.assertEqual(len(strings.split($got, "</pre>")), 4);
    testing.assertContains($got, "&amp; x");
    testing.assertContains($got, "&amp;&amp;");
    testing.assertContains(
        $got,
        '<span class="hljs-comment"># &lt;/code&gt; &amp; &lt;b&gt;</span>');
}

/** Raw HTML that looks like a code block is passed through, not highlighted. */
func testHighlightingLeavesRawHtml() {
    def raw as string init '<pre><code class="language-js">const <b>x</b> = 1;</code></pre>';
    def opts as Options init defaults();
    $opts.rawHtml = true;
    testing.assertContains(body(slides.parse($raw).slides[0], $opts), $raw);
}

/** Text that happens to look like a placeholder is left alone. */
func testPlaceholders() {
    testing.assertEqual(placeholderPrefix("no clash"), "cantripcode");
    testing.assertEqual(placeholderPrefix("a cantripcode b"), "cantripcodeq");
    testing.assertEqual(placeholderPrefix("cantripcode cantripcodeq"), "cantripcodeqq");
    def md as string init "```js\nconst a = 1;\n```\n\ncantripcodex0x\n\n" +
        "```js\ncantripcodex0x\n```\n";
    def got as string init highlighted($md, false);
    testing.assertContains($got, "<p>cantripcodex0x</p>");
    testing.assertContains($got, '<code class="language-js">cantripcodex0x</code>');
    testing.assertContains($got, '<span class="hljs-keyword">const</span>');
}

/** Every highlightable block below a node is swapped for its own placeholder. */
func testMarkCode() {
    def md as string init "```js\na\n```\n\n- item\n\n  ```sh\n  b\n  ```\n\n```\nc\n```\n";
    def m as Marked init markCode(markdown.parse($md), "p", 0);
    testing.assertEqual(len($m.codes), 2);
    testing.assertEqual($m.codes[0].lang, "js");
    testing.assertEqual($m.codes[1].text, "b");
    def out as string init doctree.renderHtml(
        $m.node,
        doctree.HtmlOptions{allowRawHtml: false, xhtml: false});
    testing.assertContains($out, ">px0x</code>");
    testing.assertContains($out, ">px1x</code>");
    testing.assertContains($out, ">c</code>");
}

/** `highlight: false` in the front matter turns it off; any other value fails. */
func testPickHighlight() {
    def deck as slides.Deck init slides.parse("# C\n\n```js\nlet x;\n```\n");
    testing.assertTrue(pickHighlight($deck, defaults()));
    def off as Options init defaults();
    $off.highlight = false;
    testing.assertFalse(pickHighlight($deck, $off));
    def quiet as slides.Deck init slides.parse("---\nhighlight: false\n---\n" +
        "# C\n\n```js\nlet x;\n```\n");
    testing.assertFalse(pickHighlight($quiet, defaults()));
    def got as string init render($quiet, defaults());
    testing.assertFalse(strings.contains($got, '<span class="hljs-'));
    testing.assertContains($got, '<code class="language-js">let x;</code>');
    testing.assertContains(render($deck, defaults()), '<span class="hljs-keyword">let</span>');
    def bad as slides.Deck init slides.parse("---\nhighlight: no\n---\n# C\n");
    testing.assertEqual(renderFailure($bad), "highlight");
    testing.assertEqual(renderFailure($quiet), "");
}

/** Speaker notes keep their code plain: the notes panel has its own colours. */
func testNotesStayPlain() {
    def deck as slides.Deck init slides.parse("# C\n\n<!-- notes:\n```js\nlet x;\n```\n-->\n");
    def got as string init section($deck.slides[0], 1, defaults());
    testing.assertContains($got, "cantrip-slide-notes");
    testing.assertFalse(strings.contains($got, "hljs-"));
}

# --- MathML and embedded pictures --------------------------------------

def const MATH as string init '<math xmlns="http://www.w3.org/1998/Math/MathML"><mi>x</mi>' +
    '<annotation encoding="application/x-tex">x^2</annotation></math>';

# MathML reaches the slideshow as markup without --raw-html, inline and as a
# block, while other raw HTML on the same slide stays escaped.
func testMathMlPassesThroughAndRawHtmlDoesNot() {
    def slide as slides.Slide init slides.parse(
        "# M\n\nInline " + MATH +
            " here, <b>bold</b>.\n\n" +
            '<math xmlns="http://www.w3.org/1998/Math/MathML" display="block">' +
            "\n<mi>y</mi></math>\n").slides[0];
    def got as string init body($slide, defaults());
    testing.assertContains($got, "Inline " + MATH + " here");
    testing.assertContains(
        $got,
        '<math xmlns="http://www.w3.org/1998/Math/MathML" display="block">');
    testing.assertContains($got, "&lt;b&gt;bold&lt;/b&gt;");
    def plain as Options init defaults();
    $plain.highlight = false;
    testing.assertContains(body($slide, $plain), "Inline " + MATH + " here");
}

func testWithMathsUnwrapsABlock() {
    def mark as string init mathml.placeholder(0);
    testing.assertEqual(withMaths("<p>" + $mark + "</p>", ["<math/>"]), "<math/>");
    testing.assertEqual(withMaths("a " + $mark + " b", ["<m/>"]), "a <m/> b");
    testing.assertEqual(withMaths("none", []), "none");
}

func testEmbedReplacesOnlyTheNamedPicture() {
    def html as string init '<img src="_generated/m/a.svg" alt=""><img src="b.png" alt="">';
    def got as string init embed($html, {"_generated/m/a.svg": "data:image/svg+xml;base64,AA=="});
    testing.assertContains($got, 'src="data:image/svg+xml;base64,AA=="');
    testing.assertContains($got, 'src="b.png"');
    def slide as slides.Slide init slides.parse("# P\n\n![a](_generated/m/a.svg)\n").slides[0];
    def opts as Options init defaults();
    $opts.embedded = {"_generated/m/a.svg": "data:image/png;base64,AA=="};
    testing.assertContains(body($slide, $opts), 'src="data:image/png;base64,AA=="');
}

func testHighlightedTreeMatchesHighlighted() {
    def md as string init "```js\nconst x = 1;\n```\n";
    testing.assertEqual(highlightedTree(markdown.parse($md), $md, false), highlighted($md, false));
}

func testTheFaviconGoesInTheHead() {
    def opts as Options init defaults();
    $opts.favicon = "data:image/png;base64,AA==";
    testing.assertContains(
        render(fixture(), $opts),
        '<link rel="icon" href="data:image/png;base64,AA==">');
    testing.assertFalse(strings.contains(render(fixture(), defaults()), 'rel="icon"'));
    testing.assertContains(
        headWith(fixture(), "plain", theme.stage("16:9"), "i.png"),
        'href="i.png"');
}

# A deck's lang: picks the slideshow's own words.
func testTheSlideshowSpeaksTheDecksLanguage() {
    def deck as slides.Deck init slides.parse(
        "---\nlang: de\n---\n# Eins\n\n<!-- notes: x -->\n\n---\n\nText\n");
    def page as string init render($deck, defaults());
    testing.assertContains($page, "<td>nächste Folie</td>");
    testing.assertContains($page, 'aria-label="Steuerung der Präsentation"');
    testing.assertContains($page, 'aria-label="Folie 2"');
    testing.assertContains($page, 'data-empty="Keine Notizen zu dieser Folie."');
    testing.assertContains($page, "<h2>Sprechernotizen</h2>");
    testing.assertContains($page, 'aria-label="Folienübersicht"');
    testing.assertContains(
        render(slides.parse("---\nlang: de\n---\nText\n"), defaults()),
        "<title>Folien</title>");
    def w as locale.Words init locale.words("fr");
    testing.assertEqual(labelIn(slides.parse("Text\n").slides[0], $w), "Diapositive 1");
    testing.assertContains(helpPanelIn($w), "diapositive suivante");
    testing.assertContains(touchBarIn(true, $w), "Notes de l&#39;orateur");
    testing.assertContains(
        sectionIn(slides.parse("Text\n").slides[0], 1, defaults(), $w),
        'aria-label="Diapositive 1"');
}

# --- serve ---------------------------------------------------------------

func testTheReloadScriptGoesBeforeTheLastBodyTag() {
    def js as string init reloadScript("/.r", 500);
    testing.assertContains($js, 'fetch("/.r"');
    testing.assertContains($js, "setTimeout(poll, 500)");
    def page as string init "<p>&lt;/body&gt;</p></body><!-- x --></body></html>";
    def got as string init withScript($page, "X");
    testing.assertTrue(strings.endsWith($got, "</body><!-- x --><script>X</script></body></html>"));
    testing.assertEqual(withScript("<p>no tag</p>", "Y"), "<p>no tag</p><script>Y</script>");
}

func testTheErrorPageEscapesTheMessage() {
    def page as string init errorPage("unknown theme \"<b>\"");
    testing.assertContains($page, "The deck does not build");
    testing.assertContains($page, "&lt;b&gt;");
    testing.assertFalse(strings.contains($page, "<b>\""));
}

# The script shrinks a slide that is taller than its area; the browser check
# measures it, this only pins that the script carries it.
func testTheScriptShrinksTallSlides() {
    def js as string init script();
    testing.assertContains($js, "function shrinkToFit()");
    testing.assertContains($js, "zoom > 0.6");
    testing.assertContains($js, "document.fonts.ready.then(shrinkToFit)");
}

/** The stem outruns the longest q-run after `cantripcode`, in one pass. */
func testThePlaceholderStemIsFoundInOnePass() {
    testing.assertEqual(
        placeholderPrefix("cantripcodeqqq x cantripcodeq cantripcode"),
        "cantripcodeqqqq");
    testing.assertEqual(placeholderPrefix("cantripcodeqaqq"), "cantripcodeqq");
    # Rebuilding the stem one `q` at a time scanned the source once per `q`:
    # this took about half a minute. Now it is one split.
    def huge as string init "cantripcode" + strings.replicate("q", 400000);
    def started as int init time.unixMilliseconds(time.now());
    testing.assertEqual(len(placeholderPrefix($huge)), len($huge) + 1);
    testing.assertTrue(time.unixMilliseconds(time.now()) - $started < 5000);
}

/** Only an opener and a closer with plain text between become a key cap. */
func testOnlyMatchedKeyCapsAreRestored() {
    testing.assertEqual(unescapeKbd("&lt;kbd&gt;a"), "&lt;kbd&gt;a");
    testing.assertEqual(unescapeKbd("a&lt;/kbd&gt;"), "a&lt;/kbd&gt;");
    testing.assertEqual(
        unescapeKbd("&lt;kbd&gt;a &lt;kbd&gt;b&lt;/kbd&gt;"),
        "&lt;kbd&gt;a <kbd>b</kbd>");
    testing.assertEqual(
        unescapeKbd("&lt;kbd&gt;a</p><p>b&lt;/kbd&gt;"),
        "&lt;kbd&gt;a</p><p>b&lt;/kbd&gt;");
    testing.assertEqual(
        unescapeKbd("&lt;kbd&gt;Ctrl&lt;/kbd&gt;+&lt;kbd&gt;C&lt;/kbd&gt;&lt;/kbd&gt;"),
        "<kbd>Ctrl</kbd>+<kbd>C</kbd>&lt;/kbd&gt;");
    def page as string init body(slides.parse("Press <kbd>s and go on.\n").slides[0], defaults());
    testing.assertFalse(strings.contains($page, "<kbd>"));
}

/** The class strings `renderWith` hands the PDF are the slideshow's own runs. */
func testRenderWithHandsBackTheClasses() {
    def deck as slides.Deck init slides.parse(
        "# A\n\n```js\nlet x;\n```\n\n---\n\n```\nplain\n```\n");
    def got as Rendered init renderWith($deck, defaults());
    testing.assertEqual($got.html, render($deck, defaults()));
    testing.assertEqual(maps.keys($got.classes), [highlight.runsKey("let x;", "js")]);
    def key as string init highlight.runsKey("let x;", "js");
    testing.assertEqual(
        highlight.runsOf("let x;", $got.classes[$key]),
        highlight.tokens("let x;", "js"));
}

/** `reveal: true` marks the lists, a comment is not printed, and paper shows all. */
func testRevealMarksLists() {
    def on as string init render(
        slides.parse("---\nreveal: true\n---\n## A\n\n- b\n\nx\n\n<!-- reveal: false -->\n\n- c\n"),
        defaults());
    testing.assertContains($on, '<ul class="cantrip-reveal"><li>b</li></ul>');
    testing.assertContains($on, "<ul><li>c</li></ul>");
    testing.assertFalse(strings.contains($on, "reveal: false"));
    testing.assertContains($on, '.cantrip-hidden { visibility: visible !important; }');
    def off as string init render(slides.parse("## A\n\n- b\n"), defaults());
    testing.assertContains($off, "<ul><li>b</li></ul>");
}
