---
title: Cantrip
author: mplx
date: 2026-10-10
theme: plain
ratio: 16:9
transition: fade
subject: A worked example deck
keywords: jennifer, slides, markdown
lang: en
---

# Cantrip

One Markdown file in. A slideshow and a PDF out.

<!-- notes:
Open with why this exists: a deck belongs in version control, as text.
Keep this slide to about twenty seconds.
-->

---

## The format is just Markdown

Slides are separated by a line of three dashes. Everything else is ordinary
Markdown, so the file still reads as a document.

- **Bold**, *italic*, `code`, ~~struck~~ and ==highlighted== text
- Lists, nested lists, and task lists
- Tables, code blocks, blockquotes, images
- Key caps: <kbd>Ctrl</kbd> <kbd>C</kbd>

<!-- notes: Stress that the file is readable even without the tool. -->

---

## Front matter sets the deck up

```yaml
---
title: Cantrip
author: mplx
theme: grimoire
mode: dark
ratio: 16:9
transition: slide
---
```

A `--theme`, `--mode`, `--ratio`, or `--transition` on the command line overrides the
file.

---

## Lists and tasks

- A first point
  - with a sub-point
  - and another
- A second point

<!-- notes: Nested lists indent under the parent item. -->

---

## Tasks and tables

- [x] Parse the Markdown
- [x] Render the HTML
- [x] Render the PDF
- [ ] Present it

| Output | Command | Default name |
| :----- | :------ | :----------- |
| HTML | `cantrip html talk.md` | `talk.html` |
| PDF | `cantrip pdf talk.md` | `talk.pdf` |
| Both | `cantrip build talk.md` | both of the above |

---

## Code reads as code

```jennifer
use io;

func greet(name as string) {
    io.printf("hello, %s\n", $name);
}

greet("ada");
```

Fenced blocks keep their language, so the HTML carries a
`class="language-jennifer"` for a highlighter to pick up.

---

## Callouts

> [!NOTE]
> A blockquote that opens with an alert marker becomes a callout.

> [!WARNING] One slide, one page
> A slide that outgrows its page continues onto the next, and the tool says so.

---

## Themes that match your manual

The themes come from the shared
[`@jennifer/themes`](https://jennifer-language.github.io/shared-themes/) deck.
The Grimoire book builder uses the same one, so a talk can wear the look of its
docs:

| In `grimoire.toml` | In the deck |
| :----------------- | :---------- |
| `theme = "grimoire"` | `theme: grimoire` |
| `theme = "nordic"` | `theme: nordic` |
| `theme = "terminal"` | `theme: terminal` |

All 28 are light and dark: `mode: dark` opens the deck dark, <kbd>m</kbd>
switches. See them at
[jennifer-language.github.io/shared-themes](https://jennifer-language.github.io/shared-themes/).

<!-- notes:
Try `cantrip build examples/sample.md --theme nordic` to show the same deck
in another theme; `cantrip themes` lists them. The PDF stays light whichever palette the screen uses.
-->

---

## Transitions

The slideshow animates between slides. `transition:` picks how:

- `fade` cross-fades, and is the default
- `slide` and `rise` push the slides sideways or upwards
- `cover`, `wipe` and `iris` bring the new slide in over the old one
- `zoom`, `flip` and `blur` scale, turn or blur them
- `random` takes another one each time, `none` switches at once

> [!TIP]
> A viewer whose system asks for reduced motion gets no animation at all.

---

## Speaker notes

Notes live in an HTML comment, so every other Markdown renderer ignores them:

```markdown
<!-- notes: what to say here, and what to skip -->
```

Press <kbd>s</kbd> in the slideshow to see them. Pass `--notes` to print them
into the PDF.

<!-- notes:
This is the slide about notes, which is itself carrying a note.
Mention that notes never reach the audience's copy unless asked for.
-->

---

## Driving the slideshow

| Key | Does |
| :-- | :--- |
| <kbd>Right</kbd> <kbd>Space</kbd> | next slide |
| <kbd>Left</kbd> | previous slide |
| <kbd>o</kbd> | overview |
| <kbd>s</kbd> | speaker notes |
| <kbd>m</kbd> | light / dark mode |
| <kbd>f</kbd> | fullscreen |
| <kbd>?</kbd> | every shortcut |

---

# Thank you

The source of this deck is `examples/sample.md`.

<!-- notes: Stop here and take questions. -->
