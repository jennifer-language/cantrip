# Themes, modes, ratios, and transitions

```sh
cantrip themes
```

```text
themes (each light and dark):
  carbon           Graphite and teal, dark-first; built for long technical reference.
  contrast         Pure black and white with a deep-blue or yellow accent; for a bad projector in a bright room.
  ...
  terminal         Monospace everywhere with a phosphor-green accent; a console in a browser.
  (more about each: https://jennifer-language.github.io/shared-themes/)
ratios:
  16:9             1280x720 px, 960x540 pt
  16:10            1280x800 px, 960x600 pt
  4:3              1024x768 px, 792x594 pt
transitions:
  none
  random
  fade (default)
  slide
  zoom
  rise
  cover
  wipe
  iris
  flip
  blur
```

Pick them in the deck's front matter, or override them per run:

```markdown
---
theme: nordic
mode: dark
ratio: 16:9
transition: slide
---
```

```sh
cantrip build talk.md --theme solar --mode dark --ratio 4:3 --transition zoom
```

An unknown name is refused by name, with the known ones listed, rather than
quietly falling back to a default you did not ask for.

## The themes

A theme is a light and a dark palette, three font stacks, and a corner radius.
The fonts and the radius are the same in both palettes, so switching the mode
changes the colours and nothing else.

## Light and dark mode

The deck's author picks the theme and the mode the slideshow opens in:
`mode: light` (the default), `mode: dark`, or `mode: auto`, which follows the
light or dark setting of the viewer's system, or `--mode` for one run. Whoever
watches can switch it: <kbd>m</kbd> flips between light and dark (from `auto`,
to the one the system is not showing), and `?mode=light`, `?mode=dark` or
`?mode=auto` in the URL opens the page in that mode. The room
decides what reads best, so the choice stays with the person in front of the
screen. Both palettes are in the page, so the switch needs no reload and works
offline.

Cantrip 0.1 had a separate theme per mode (`nordic-dark`, `midnight`). Those
names are refused now with the spelling to use instead: `theme: nordic` with
`mode: dark`, and `theme: plain` with `mode: dark` for `midnight`.

### Which themes

Cantrip's themes are the ones Jennifer's own apps share
([`@jennifer/themes`](https://github.com/jennifer-language/shared-themes)):
the same names and the same colours in cantrip,
[Grimoire](https://grimoire.jennifer-lang.dev/) and lore, so a book built with
`theme = "nordic"` pairs with a talk saying `theme: nordic`, with `mode: dark`
for a dark room. `cantrip themes` lists them, and
[the themes site](https://jennifer-language.github.io/shared-themes/) shows
each one: its colours, fonts and contrast, and screenshots from both apps.

`plain`, the default, `solar` and `contrast` started out as cantrip's own;
`contrast` keeps WCAG AAA (7:1) where the others keep AA. As in Grimoire,
headings take the palette's heading colour and the accent marks links, rules,
callouts, and the progress bar.

Fonts are system stacks - no web font is fetched, so a deck renders identically
offline. A theme names a role for its body, headings and code (sans, serif or
mono), and on a slide each role is a stack picked to fit the fixed stage the
same on every system; the PDF keeps its renderer's fonts.

### House themes

A house theme is a TOML file that starts from a shipped theme and changes what
it needs: colours, code colours, fonts, corners. It is the same file Grimoire
and lore read, so one house theme dresses the manual, the talk and the wiki;
[the themes site](https://jennifer-language.github.io/shared-themes/format.html)
describes the format, and each theme's page there offers itself as a file to
start from. Name it instead of a theme:

```markdown
---
theme: house.toml
---
```

```sh
cantrip build talk.md --theme ../brand/house.toml
```

```toml
extends = "nordic"

[light]
accent = "#b4005a"

[syntax.light]
keyword = "#b4005a"

[[font]]
family = "House Sans"
file = "fonts/house-sans.woff2"

[fonts]
body = '"House Sans", sans-serif'

[slides.fonts]
heading = "serif"

[slides]
stylesheet = "slides.css"
```

- **Where it may be:** a file named in the front matter comes with the deck,
  which may be somebody else's, so like a picture it must be inside the deck's
  directory. `--theme` is your own choice and may name any path.
- **One file still:** the theme's own fonts (`[[font]]`) are carried inside the
  slideshow as `data:` URLs, so it still works offline and as one file. Other
  `files` a theme lists are not carried.
- **Its stylesheet:** the `[slides]` one, else the theme's general
  `stylesheet`, follows the generated stylesheet inside the page. A rule
  written for Grimoire's layout does nothing on a slide, which is why a theme
  can keep its slide rules apart in `[slides]`.
- **The PDF** takes the theme's print colours, as for a shipped theme; its
  fonts stay the renderer's.
- A file that is missing, outside the deck's directory, or not a valid theme
  stops the build with a message naming the problem.

## Token colours

[Highlighted code](format.md#code-is-highlighted-when-the-deck-is-built) takes
its colours from the theme, one set for each palette and one for print. Most
themes start from Atom One Light on a light palette and Atom One Dark on a dark
one; `solar` uses the Solarized accents, and `contrast` saturated colours
picked for a poor projector.

Every colour is then checked against the code background it is drawn on, on
screen in both modes and in the PDF on the print shade. One that does not
reach the theme's contrast (4.5:1, WCAG AA for normal text; 7:1, AAA, for
`contrast`) is darkened on a light background, or lightened on a dark one, in
steps of 5% until it does. The shared themes' tests hold every theme to this,
so no theme ships an unreadable token.

## Ratios

A ratio fixes two things: the slideshow's stage in CSS pixels, and the PDF's
page size in points.

`16:9` is the default and is what a modern projector and nearly every video
call expects. `4:3` is for older fixed installations. `16:10` suits a laptop
screen when the deck is mostly read rather than projected.

The stage is a fixed box scaled to fit the window, so the layout never reflows
between your screen and the room's - what you rehearse is what they see. The
PDF page sizes are that geometry at a comfortable projected size, which is why
`16:9` is 960x540 points rather than a letter page turned sideways: a viewer
shows it full-bleed with no re-fitting.

## How the PDF differs from the screen

The PDF is not a screenshot of the slideshow, and two differences are
deliberate.

**The page stays white.** The PDF always prints the theme's light palette,
whatever mode the slideshow opens in, as Grimoire's own PDF does: the PDF is
the artifact that gets printed, and a black page costs a cartridge and reads
worse on paper. Text in the PDF is black, except highlighted code.

**The shades are print shades.** The PDF draws with the theme's print colours:
the light palette's code shade behind code, callouts, quotes, and table
headers (only `contrast` prints a lighter one than its screen), and its accent
for quote rules, whatever the mode.

**Headings print black.** The interpreter's PDF renderer draws all text in one
colour, so the theme's accent stays on screen. Highlighted code is the
exception: Cantrip colours it itself, in the light palette's token colours. Headings keep their size, though:
each slide is laid out at two thirds of its page and scaled up, so a heading
stands above the body text exactly as the renderer designed it.

The result is that a deck with `mode: dark` gives you a dark slideshow and a
light, legible handout from one source, which is usually what you want.

| | HTML | PDF |
| - | ---- | --- |
| Background | the theme's, in the current mode | white |
| Headings | the theme's accent | black |
| Code panels | the theme's shade | the theme's print shade |
| Code tokens | the palette's token colours | the light palette's, legible on the print shade |
| Speaker notes | embedded, hidden, <kbd>s</kbd> or <kbd>w</kbd> to show | omitted unless `--notes` |
| Slide numbers | bottom right | in the running footer |
| Footer text | bottom left | footer left, else the deck's title |
| `--credit` | first slide, bottom left on the number's line (above the footer text when there is one), muted colour | first page, bottom left above the footer text, grey |

## Transitions

The HTML slideshow animates between slides. Pick a transition in the front
matter with `transition:`, or per run with `--transition`:

| Transition | Does | |
| ---------- | ---- | - |
| `fade` | cross-fades the two slides. The default. | ![fade, animated](transitions/fade.gif) |
| `slide` | pushes the slides sideways: forward comes in from the right, back from the left | ![slide, animated](transitions/slide.gif) |
| `zoom` | the old slide grows and fades out while the new one settles in from slightly smaller | ![zoom, animated](transitions/zoom.gif) |
| `rise` | pushes the slides upwards: forward comes in from below, back from above | ![rise, animated](transitions/rise.gif) |
| `cover` | the new slide comes in from the right and lies down on the old one | ![cover, animated](transitions/cover.gif) |
| `wipe` | uncovers the new slide from right to left, both standing still | ![wipe, animated](transitions/wipe.gif) |
| `iris` | opens the new slide as a circle from the centre | ![iris, animated](transitions/iris.gif) |
| `flip` | turns the slide over like a card, the new one on its back | ![flip, animated](transitions/flip.gif) |
| `blur` | the old slide blurs away while the new one comes into focus | ![blur, animated](transitions/blur.gif) |
| `random` | another one of these at every change, never the same twice running | |
| `none` | switches at once | |

Back plays `cover`, `wipe` and `iris` in reverse: the slide you leave goes the
way it came.

A transition takes under half a second and never delays a key press: press
again mid-transition and the deck simply heads for the next slide. Opening a
deck, or reloading it on a slide, shows that slide straight away rather than
animating to it. If the viewer's system asks for reduced motion, every
transition is switched off - that setting wins over the deck's.

The PDF and the browser's print view have no transitions; they are pages.

## Adding a theme

Themes are not defined here. They live in the shared themes
(`jennifer-language/shared-themes`), whose tests hold every theme to the same
contract in every app: both palettes complete, every colour usable, each
palette the right way round, and text and code legible at the theme's
contrast. A theme added there reaches cantrip with the next release of the
shared themes and `jvc update`. `src/theme.j` only turns a shared theme into
what the slideshow and the PDF draw with.

The stylesheet itself is one template in `theme.j` with `%name%` placeholders
that `css()` substitutes, so a new theme needs no CSS of its own.
