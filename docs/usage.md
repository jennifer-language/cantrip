# The command line

```text
cantrip <command> [options] [file...]
```

One command with five verbs. `cantrip --help` prints the same list, and
`cantrip --version` prints the version.

## Verbs

| Verb | Does | Writes |
| ---- | ---- | ------ |
| `build` | both outputs, from one parse | `<input>.html` and `<input>.pdf` |
| `html` | the slideshow only | `<input>.html` |
| `pdf` | the printable deck only | `<input>.pdf` |
| `handout` | three slides to an A4 portrait page, with room for notes | `<input>-handout.pdf` |
| `highlight` | source files as highlighted HTML, for code shown outside a deck | standard output, or `<dir>/<file>.html` |
| `info` | report the deck's shape | nothing |
| `plugins` | list the [plugins](plugins.md) the deck would run, and where each program came from | nothing |
| `serve` | show the deck in a browser while you write it; the page reloads when you save | nothing |
| `themes` | list the themes, ratios, and transitions | nothing |

```sh
cantrip build talk.md              # talk.html and talk.pdf
cantrip html talk.md               # talk.html
cantrip pdf talk.md --notes        # talk.pdf, presenter's copy
cantrip handout talk.md            # talk-handout.pdf, to print
cantrip highlight app.j            # app.j as highlighted HTML
cantrip info talk.md               # what is in there
cantrip themes                     # what is available
```

`info` is the one to reach for when a deck does not come out the way you
expected - it shows the slide numbering, each slide's heading, and which slides
carry notes, without writing anything:

```text
$ cantrip info examples/sample.md
Cantrip: 12 slide(s), 6 with notes
   1 * Cantrip
   2 * The format is just Markdown
   3   Front matter sets the deck up
   ...
```

A `*` marks a slide with speaker notes. `(no heading)` means the slide has no
heading at all, which is usually a separator in the wrong place.

### The handout

`handout` prints the same slides as `pdf`, three to an A4 portrait page, for
the audience to take home or write on. Each slide keeps its own text and
pictures, scaled down, with a thin frame and its number under its right edge; where the
slide leaves room on the right, light ruled lines give space for notes. The
deck's title heads every page, above its first slide. The footer carries the
`--footer` text, if you give one (a URL to the slides, say), and the page
numbers, whatever `--no-numbers` says. The PDF flags apply as for `pdf`: `--notes` puts the speaker notes on
the slides, `--theme` and `--ratio` change the slides themselves. A slide that
overflows its page in `pdf` overflows in the handout too, and gets the same
warning.

`--notes-beside` prints each slide's speaker notes in that column instead: at
the top, wrapped to its width in a small type, with the ruled lines in the room
left below. Notes longer than the slide is tall are cut, ending in "...". The
notes are printed as plain text - a blank line starts a new paragraph, and
Markdown markup stays as written - and they are not printed under the slides as
well, whatever `--notes` says. A copy for the presenter, or for a reader who
was not in the room:

```sh
cantrip handout talk.md --notes-beside -o talk-notes.pdf
```

### Previewing while you write

`serve` shows the slideshow in a browser and reloads it whenever the deck
changes:

```sh
cantrip serve talk.md                   # http://127.0.0.1:8080/
cantrip serve talk.md --addr :9000      # another port, every interface
```

The slideshow is built when the browser asks for it, exactly as `html` builds
it, plugins included, so the page is always the deck on disk. A small script in
the served copy (and only there) polls for changes to the deck, its
`cantrip.toml` and the files beside it, and reloads the page. A deck that does
not build shows the error instead, and comes back with the next save. Nothing
is written to disk; stop it with <kbd>Ctrl</kbd>+<kbd>C</kbd>. It needs the
default `jennifer`, since `jennifer-tiny` has no network.

What it answers:

| Request | Answer |
| ------- | ------ |
| `GET` or `HEAD` of `/` | the slideshow |
| a picture, video, sound or font file beside the deck (`.png`, `.jpg`, `.svg`, `.webp`, `.mp4`, `.webm`, `.mp3`, `.woff2`, ...) | the file |
| any other file (`cantrip.toml`, the Markdown, a plugin, a dotfile) | `404` |
| a method other than `GET` or `HEAD` | `405` |
| on a loopback address, a `Host` other than `localhost`, `127.x.x.x` or `[::1]` | `403`, so a page elsewhere cannot read the deck by pointing a name at 127.0.0.1 |

An address other machines can reach (`--addr :9000`, `--addr 0.0.0.0:9000`) is
served with a warning: anyone who can reach it sees the deck and those files.

## Options

| Option | Does | Default |
| ------ | ---- | ------- |
| `-o`, `--out PATH` | where to write | beside the input |
| `-t`, `--theme NAME` | override the deck's theme | the deck's, else `plain` |
| `--mode light\|dark\|auto` | HTML: the mode the page opens in; `auto` follows the viewer's system | the deck's `mode:`, else `light` |
| `-r`, `--ratio NAME` | override the deck's ratio | the deck's, else `16:9` |
| `--transition NAME` | override the deck's HTML slide transition | the deck's, else `fade` |
| `-f`, `--footer TEXT` | text at the foot of every slide | none |
| `--bookmarks N` | PDF outline depth, 0 for none | `2` |
| `--pdf-font FILE` | PDF: a TrueType font (`.ttf`) for [characters the standard fonts lack](format.md#characters-outside-western-european) | the deck's `pdf-font:`, else DejaVu |
| `-n`, `--notes` | put speaker notes **into** the PDF | off |
| `--notes-beside` | handout: print each slide's speaker notes in the column beside it | off |
| `--no-notes` | leave speaker notes **out of** the HTML | off |
| `--notes-panel open\|closed` | HTML: the speaker-notes panel open or closed when the page opens | the deck's `notes:`, else `closed` |
| `--start-slide N` | HTML: the slide the page opens on, from 1 | the deck's `slide:`, else `1` |
| `--overview open\|closed` | HTML: open in the slide overview | the deck's `overview:`, else `closed` |
| `--notes-place bottom\|top\|left\|right` | HTML: where the speaker-notes panel starts | the deck's `notes-place:`, else `bottom` |
| `--notes-title TEXT` | HTML: the speaker-notes panel's heading | the deck's `notes-title:`, else "Speaker notes" in the deck's language |
| `--no-numbers` | omit slide numbers | off |
| `--credit` | on the first slide, "Powered by Jennifer's Cantrip - Markdown into slide decks" and a link to cantrip's repository; in the HTML bottom left on the slide number's line, in the PDF bottom left above the footer text (so in the handout's first slide too) | off |
| `--raw-html` | pass raw HTML through unescaped | off |
| `--no-plugins` | run no [preprocessor](plugins.md): `cantrip.toml` is not read, and the deck is built as written | off |
| `-v`, `--verbose` | report byte counts, and each image skipped and why | off |
| `-a`, `--addr ADDR` | `serve`: the address to listen on | `127.0.0.1:8080` |
| `-q`, `--quiet` | print nothing on success; warnings and errors still go to standard error | off |

`--flag=value` and `--flag value` both work, short flags bundle (`-nv`), and
`--` ends the options.

### Why notes have two flags

The two outputs start from opposite defaults, because they go to different
people. The HTML is what you present from, so notes are **in** by default and
`--no-notes` takes them out for the copy you publish. The PDF is what the
audience gets, so notes are **out** by default and `--notes` puts them in for
your own copy.

```sh
cantrip html talk.md --no-notes -o public/talk.html   # for the attendees
cantrip pdf  talk.md --notes    -o talk-presenter.pdf # for you
```

`--notes-panel` is a third, separate thing: whether the HTML's notes panel is
open when the page loads (`--notes` already means "notes in the PDF"). It needs
the notes in the page, so `--no-notes --notes-panel open` is refused with exit
code `1` rather than producing a page whose panel cannot open. See
[How the slideshow opens](format.md#how-the-slideshow-opens).

### Highlighting source files

`highlight` colours source files with the highlighter the slides use, for a
page that shows code beside a deck: a site's listing of a talk's programs, say.
It writes HTML fragments, the file's text escaped and wrapped in highlight.js
class names (`hljs-keyword`, `hljs-string`, ...), ready to go inside
`<pre><code>`; the page brings its own colours for those classes. The language
comes from the file's extension, or for a file without one (a `bin/` launcher)
from its `#!` line; a file in a language the highlighter does not know comes
out as escaped plain text.

```sh
cantrip highlight app.j > app.html          # one file to standard output
cantrip highlight -o out src/app.j bin/run  # out/src/app.j.html and out/bin/run.html
```

With `--out`, each file keeps its path below the directory, so the paths must
be relative and stay below it (`../x.j` is refused). The directory itself must
exist; the ones below it are made.

### What `--out` means

For `html`, `pdf` and `handout` it is the **exact file** to write:

```sh
cantrip html talk.md -o public/index.html
```

For `build` it is the **path without an extension**, since one run writes two
files:

```sh
cantrip build talk.md -o dist/talk    # dist/talk.html and dist/talk.pdf
```

With no `--out`, an output replaces the input's extension and sits beside it:
`slides/talk.md` gives `slides/talk.html`, and the handout
`slides/talk-handout.pdf`.

> [!NOTE]
> `cantrip` writes files but never creates directories. `-o dist/talk` needs
> `dist` to exist.

An output is never written over one of the input files: `-o talk.md` on
`cantrip html talk.md` is refused with exit code `1`, and the deck is left alone.

## Exit codes

| Code | Means |
| ---- | ----- |
| `0` | it worked |
| `1` | it was asked correctly but could not be done - a missing file, an unknown theme, a deck with no slides, a deck over a [size limit](format.md#size-limits) (2 MiB a file, 2,000 slides), an output that would overwrite an input |
| `2` | it was asked incorrectly - no arguments, an unknown verb or flag, a malformed flag value such as `--bookmarks x`, `--notes-panel maybe` or `--start-slide 0`, a verb with no input file |

The split matters in a shell script: a `2` is a bug in your command line, a `1`
is a problem with the deck or its surroundings. `--help` and `--version` exit
`0`. Errors, warnings, and the usage text printed for a misuse go to stderr;
stdout carries only what you asked for - the `wrote ...` lines, `info`,
`themes`, `--help`, and `--version`. Text taken from the deck, such as the
titles `info` lists, the image paths `--verbose` names, or a theme name in an
error, is printed with its control characters escaped (`\x1B`), so a deck
cannot send escape sequences to your terminal.

```sh
cantrip build talk.md || echo "deck did not build" >&2
```

## Presenting the HTML

Open the file. No server is needed, and nothing is fetched.

| Key | Does |
| --- | ---- |
| <kbd>&rarr;</kbd> <kbd>space</kbd> <kbd>PageDown</kbd> <kbd>n</kbd> | next slide, or the next item of a [list shown one at a time](format.md#list-items-one-at-a-time) |
| <kbd>&larr;</kbd> <kbd>PageUp</kbd> <kbd>p</kbd> | previous slide, or one item back |
| <kbd>Home</kbd> <kbd>End</kbd> | first / last slide |
| digits then <kbd>Enter</kbd> | jump to a slide |
| <kbd>o</kbd> | slide overview; click, <kbd>Enter</kbd>, or <kbd>space</kbd> to jump |
| <kbd>s</kbd> | speaker-notes panel, shown or hidden where it last was |
| <kbd>Shift</kbd>+<kbd>s</kbd> | move the notes panel on: below the slide, above, left, right, below again (opens it when closed) |
| <kbd>w</kbd> | presenter window, for a second screen (see below); again: bring it to the front |
| <kbd>t</kbd> | restart the talk clock (or click it) |
| <kbd>b</kbd> <kbd>.</kbd> | black screen, for a question or a demo; the same key, <kbd>Esc</kbd> or a click brings the slide back. <kbd>.</kbd> is what the blank button of many presenter remotes sends |
| <kbd>m</kbd> | light / dark mode |
| <kbd>f</kbd> | fullscreen |
| <kbd>?</kbd> | the shortcut list |
| <kbd>Esc</kbd> | close an overlay; with none open, end the presentation: leave fullscreen and go back to the page that opened the slideshow (nothing when it was opened directly). In fullscreen it works the same: Chrome and Edge let the slideshow claim the key (hold it to only leave fullscreen), Firefox and Safari leave fullscreen first and the slideshow then goes back |

The notes panel shows a talk clock in its top-right corner: the time since
your first move, or since you last restarted it.

What you change while viewing (the notes shown or hidden, where they sit, the
mode, the clock) is kept for the browser tab, so a reload, such as the one
`cantrip serve` does on every save, comes back the same. A new tab starts as
the deck was built.

On a phone or tablet, swipe left or right to turn the slide, or tap the right
or left third of the screen to go forward or back. A tap on a link follows the
link, a swipe in a code block that is wider than the slide scrolls the code,
and pinching zooms without turning the slide.

A bar of four buttons in the top-right corner stands in for the other keys:
the overview, the speaker notes (left out when the page has none), light /
dark mode, and fullscreen (left out where the browser has none, as on an
iPhone). On any device with a touch screen, a laptop with one included, it
shows when the page opens and fades out after three seconds, so it does not
cover the slide; tap the middle third of the screen to bring it back or hide
it. With only a mouse it never appears.
While the overview is open, the bar stays.

The current slide is in the URL fragment (`talk.html#4`), so a reload keeps your
place and you can link to a slide. `?notes=1` / `?notes=0` and `?overview=1` /
`?overview=0` in the URL open or close the notes panel and the overview when
the page loads (`talk.html?notes=0#4`), and `?mode=light` / `?mode=dark` /
`?mode=auto` pick the mode, whatever the deck was built with. While
the notes panel is open, the slide is scaled into the space above it. The slide scales to the window, so the deck
looks the same on a laptop and a projector. A slide whose content is taller than the slide (a long table,
say) is shrunk in the slideshow, just enough to fit, and never below 60%; the
slide number and footer keep their size. The PDF lays slides out on its own
and warns about a slide that overflows there.

### With a projector: the presenter window

<kbd>w</kbd> opens a second window for you: the current slide, the next one, the
notes, the slide number, the talk clock and the time of day. The first window is
for the audience and shows only the slide.

1. Connect the projector as a second screen, extended and not mirrored.
2. Open the slideshow and press <kbd>w</kbd>.
3. Drag the slides to the projector and press <kbd>f</kbd> there.

Chrome and Edge can do step 3 for you. They ask once whether the page may manage
windows on all your screens; if you allow it, the slides go fullscreen on the
other screen and the presenter window opens on the laptop's own. Otherwise, and
in Firefox and Safari, place the windows by hand.

The two windows stay in step, whichever one you use: the slide, the black screen,
the mode and the clock. All keys work in both, apart from these:

| In the presenter window | Does |
| --- | ---- |
| <kbd>+</kbd> <kbd>-</kbd> | larger / smaller notes |
| click on the next slide | go to it, past any list items still to come |
| <kbd>s</kbd>, <kbd>w</kbd> | nothing: the notes are always shown |
| <kbd>Esc</kbd> | closes an overlay, but does not end the presentation |

- List items still to come are faint in your window and hidden in the audience's; the
  bar counts them, as in `4 / 20 (2/5)`.
- The black screen darkens the audience's window only; the bar in yours says so.
- Reload either window, or let `cantrip serve` do it: they find each other again.
  When the slides are closed, the bar says so and the window works on alone.
- Videos and sound play in the audience's window; start them there. In the
  presenter window they are muted, and playing is not kept in step.
- A page built with `--no-notes` has the presenter window too, without notes.
- If nothing opens, the browser blocks pop-ups: allow them for the page.

### Printing from the browser

The print stylesheet lays one slide per page at the deck's own page size, and
hides the progress bar, notes, and overlays. The browser's own print dialog is
therefore a second route to a PDF. The `pdf` verb is the better one - it carries
metadata, bookmarks, and a running footer, and it needs no browser - but the
print route is there when you want the browser's exact rendering.
