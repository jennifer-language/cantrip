# Plugins

A plugin rewrites a deck's Markdown before Cantrip renders it. It is how a
deck gets diagrams drawn from text, typeset maths, or anything else Cantrip
does not do itself. It takes the deck as a JSON request and answers with the
rewritten Markdown as a JSON reply, in one of two ways:

| Mode | What it is | How it runs | Interpreter |
| ---- | ---------- | ----------- | ----------- |
| program | an executable, in any language | the request on standard input, the reply on standard output | the default `jennifer` |
| module | a Jennifer module exporting `reply(request as string) as string` | loaded into Cantrip with the `plugin` library and called | either, `jennifer-tiny` included |

The request and the reply are the same in both modes, and go through the same
checks.

Cantrip speaks [Grimoire's plugin contract](https://grimoire.jennifer-lang.dev/docs/plugins.html),
api 1, unchanged. Each file of a deck is a chapter, so a preprocessor written
for Grimoire runs over a deck as it is, and one written for Cantrip runs over a
book.

Nine ship with Cantrip, the same modules Grimoire ships, from the
[`@jennifer/plugins`](https://github.com/jennifer-language/shared-plugins) deck:

| | |
| - | - |
| `include` | pulls a file, or a range of its lines, into a slide |
| `macros` | replaces `{{ version }}` and the other values the table sets |
| `emoji` | turns `:rocket:` into the character |
| `figure` | writes a picture's caption under it |
| `glossary` | links a term's first use to its definition |
| `apiref` | writes reference pages from Jennifer docblocks |
| `lastmod` | adds a `Last updated` line from git; needs the default `jennifer` |
| `mermaid` | draws a `mermaid` fence as a picture; needs a Mermaid renderer (`merman-cli` or `mmdr`) |
| `katex` | typesets `` $`...`$ `` and a `math` fence as MathML; needs `katex` |

Their settings are in [Grimoire's manual](https://grimoire.jennifer-lang.dev/docs/plugins.html#what-ships).
`lastmod`, `mermaid` and `katex` start a program, so they need the default
`jennifer`.

Cantrip runs **preprocessors** only. Grimoire's renderers (a sitemap, an EPUB, a
feed) are about books, and a `[renderer.NAME]` table is refused rather than
ignored.

## Using one

Name it in `cantrip.toml`, beside the deck's first file. An empty table is
enough:

```toml
[preprocessor.mermaid]
```

A table naming one that ships (`[preprocessor.emoji]`) with no `command`,
`module` or `args` loads it in-process, before anything on `PATH`. Any other
name runs `cantrip-NAME`, and when there is no such program, `grimoire-NAME`:
a plugin is found by name on `PATH`. Set `command` for
anything else, and `args` for arguments that come before the request:

```toml
[preprocessor.shout]
command = "./tools/shout"
args = ["--strict"]
level = 3
```

A `command` with a `/` in it is a path, relative to the deck's directory, used
as written - which is how a deck points at a plugin it keeps beside itself.

`module` names a Jennifer module to load in-process instead of a program:

```toml
[preprocessor.emoji]
module = "./plugins/emoji.j"
```

It is found the way a `command` is (a path with a `/` relative to the deck's
directory, a bare name on `PATH`), must end in `.j`, and takes no `args`; a
table sets `command` or `module`, not both.

A program found as `cantrip-NAME` or `grimoire-NAME` whose own directory (its
symlinks resolved) also holds `NAME.j` exporting `reply` runs as that module.
Grimoire ships its renderers that way, a launcher beside its module. Finding out
whether `NAME.j` exports `reply` loads it, which runs its constant
initialisers. A `NAME.j` without `reply`, or one that does not load, leaves the
launcher to run as a program.

| Key | Read by | Meaning |
| --- | ------- | ------- |
| `command` | Cantrip | the program to run; default `cantrip-NAME`, then `grimoire-NAME` |
| `args` | Cantrip | arguments before the request, for a program |
| `module` | Cantrip | the module to load instead of a program |
| any other | the plugin | passed through in `plugin.settings`, with the three above |

A value JSON cannot carry (`inf`, `nan`) is a configuration error. The file
holds `[preprocessor.NAME]` tables and nothing else: presentation stays in the
deck's front matter.

Preprocessors run in the order the file lists them, each over what the last
produced, once per build, before anything is rendered. A program that exits
non-zero stops the build, and its standard error is reported; a module whose
`reply` throws stops it too, with the message and the place it was thrown:

```
cantrip: preprocessor shout: exited 1: shout: talk.md:12: unclosed quote
cantrip: preprocessor katex: talk.md:3: KaTeX parse error: Unexpected end of input in a macro argument, expected '}' at end of input: \frac{1}{ (at talk.md:3)
cantrip: preprocessor emoji: talk.md:1: unknown shortcode :zz: (at /home/ada/talk/emoji.j:2)
```

| Failure | Error kind |
| ------- | ---------- |
| a plugin not found, a malformed `cantrip.toml`, a program that exits non-zero, a module that does not load, exports no `reply` or throws, a reply that is not api 1 JSON | `plugin` |
| a reply whose `chapters` is not a list of objects with a string `src` and `content`, names a file twice, or names a file the deck does not have | `plugin` |
| a cap reached (`limit`), a `timeout`, `closed` or `cancelled`, thrown by a decoder or a module | passed on unchanged |

Nothing is discovered automatically. A plugin has to be named in
`cantrip.toml` before Cantrip will run it - and once it is, it runs with your
permissions and can do anything you can. A module plugin runs inside Cantrip
itself: it shares the process, its standard output and its `exit`. A deck from
somebody else that comes with a `cantrip.toml` is a program to read before you
build it; `--no-plugins` builds any deck without reading the file at all.

Which is why Cantrip says what it runs:

```sh
cantrip plugins talk.md     # what this deck would run, and where each came from
cantrip build -v talk.md    # the same path, printed as each one starts
```

```
preprocessor  mermaid  ->  @jennifer/plugins/mermaid.j  (module, ships with Cantrip)
preprocessor  shout    ->  /home/ada/talk/tools/shout  (in this deck)
preprocessor  quote    ->  /usr/local/lib/quote/quote.j  (module, found on PATH)
```

A plugin whose program came from `PATH`, or from outside the deck's directory,
is reported as a warning on every build - not refused, because the deck naming
it is the gate, but said out loud. One inside the deck's directory passes
without comment.

A program plugin needs the default `jennifer` binary: `jennifer-tiny` cannot
start a process, so a deck that names one is refused there rather than built
with the plugin silently skipped. A module plugin runs on both, unless its
`# pragma-jennifer-capability` header asks for something `jennifer-tiny` lacks
(`exec`, `net`); then the build stops with an error naming the plugin. A deck
without `cantrip.toml` builds on both.

## Generated pictures

A plugin that draws pictures writes them into `plugin.files`, a directory of its
own that Cantrip creates empty for each build, and a slide links them as
`_generated/NAME/FILE`, where `NAME` is the table name:

```markdown
![Build flow](_generated/mermaid/3f9c2a.svg)
```

- The **slideshow** carries the picture inside the page, as a `data:` URL, so
  the HTML stays one file that works offline. Pictures you add yourself stay
  relative links, as before.
- The **PDF** draws the PNG beside an SVG, because it draws no SVG;
  `mermaid` writes both unless `png = false`.

The directory is removed when the build ends, so nothing from an earlier build
is left over. `_generated` is reserved while any preprocessor is configured: a
deck whose directory already has a `_generated` entry stops the build, and the
fix is to rename it.

## MathML

A `<math>` element in the MathML namespace reaches the slideshow as markup,
inline in a paragraph or as a block of its own, with or without `--raw-html`.
That is what `katex` writes. An element is taken as MathML only when
it passes every check below; anything else is raw HTML, escaped unless
`--raw-html` says otherwise.

| Check | Why |
| ----- | --- |
| well-formed XML, one `<math>` element | the tree checked is the tree drawn |
| every element unprefixed, in the MathML namespace, and presentation MathML or `semantics` / `annotation` | `annotation-xml` and anything else are left out |
| `mi`, `mn`, `mo`, `ms`, `mtext`, `annotation` and `mspace` hold text only | a browser parses the children of the first five as HTML, so an `<img>` or `<script>` there would run |
| every attribute presentational (`mathvariant`, `display`, `stretchy`, ...) | no `on...`, `href`, `src`, `style`, `class` or namespaced attribute |

The slideshow carries the element written out again from the parsed tree, not
the text the deck holds: a comment or a CDATA section, which a browser's HTML
parser reads differently from XML, does not reach the page.

The PDF cannot typeset maths, so it prints the TeX source the element carries in
`<annotation encoding="application/x-tex">`, in monospace: in the line for
inline maths, centred on its own lines for display maths.

## Writing one

The request and the reply are Grimoire's, described in full in
[Grimoire's plugin chapter](https://grimoire.jennifer-lang.dev/docs/plugins.html#writing-one).
A program reads the request on standard input and writes the reply to standard
output. A module exports

```jennifer
export func reply(request as string) as string { ... }
```

taking the same request and returning the same reply, and throws on failure; a
struct it throws carries `kind` and `message`. It is loaded once per build. A
plugin can be both: a launcher that hands standard input to the module's
`reply`, with the module beside it as `NAME.j`.

What a deck puts in the request:

| | |
| - | - |
| `kind` | `"preprocessor"` |
| `features` | `["files", "mathml"]` |
| `book.title`, `book.authors`, `book.language` | the front matter's `title`, `author` and `lang` |
| `book.description` | `""` |
| `book.src` | the deck's directory, absolute |
| `book.out` | the directory the outputs are written to, absolute |
| `book.generated` | the directory standing in for `_generated` |
| `plugin.files` | the plugin's own directory for generated files, absolute and empty |
| `entries` | one `page` per input file, titled by its first heading |
| `chapters` | every input file, front matter included, with its path relative to the deck's directory |

The reply may be sparse: a file it does not mention is unchanged, and naming one
the deck does not have, or one file twice, is an error. A plugin must be
deterministic. A program writes nothing but its reply to standard output; a
module writes nothing to it at all, since it is Cantrip's.

To be found by name from both tools, publish a plugin as `grimoire-NAME` or
`cantrip-NAME`: each tries its own prefix first and the other's second.
