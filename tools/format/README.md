# tools/format: an Elm formatter written in Elm

Elm OS formats Elm code with this instead of the elm-format binary: `make format` and
`make format-check` (so CI) run it, and the Code app formats a module when it saves it.
Its syntax tree keeps every comment in place (not in a side list).

The text is read into the tree the Code app keeps modules as (Rules.Ast) and printed from it
(Rules.ToSource), so what that tree doesn't have goes: parentheses that change nothing. Apart
from those the output is elm-format's.

The Code app also breaks lines longer than 120 characters where it can (`Formatter.format`:
before a call's first argument, a list's second item, an operator chain's first operator and
so on, outermost first). elm-format keeps those line breaks, so `make format-check` accepts
what it writes. `format.js ... --break-long-lines` does the same from `make`'s side, for
example `node tools/format/format.js build/format.js --test --break-long-lines elm/src`.

The formatter itself is in the main program's sources, `elm/src/Compiler`, `Common`, `Data`
and `Extra` (`Formatter.format` is the way in), so on-device builds have it. This folder
has the rest: `cli/FormatCli.elm` and `format.js`, which run it in node for `make`, and
how the copy was made.

## Where the code comes from

The formatter is a copy of part of the eco compiler (eco-lang/eco-compiler, `compiler/src`,
commit 208a501d81ddf3aab19d8bbe21bd1f8123b785f3, 2026-11-09):

- `Compiler/Parse/*`, `Compiler/Lexer/*`, `Compiler/IR/Source.elm`: eco's own parser and
  source syntax tree. Comments are part of the tree (`Src.C1`, `Src.C2`, `Src.FComment`),
  as in elm-format, whose design eco's parser took over from Guida.
- `Common/Format/*`: eco's port of elm-format 0.8's printer.

`eco-import/prune.py` copied only the declarations reachable from `Common.Format.format`,
and `eco-import/localize.py` replaced what needs eco's own kernel modules or other
packages (`Extra/*` replaces the elm-community helpers). Since then the copy has been
edited here, so running those scripts again would lose the fixes below; they are kept
to show how the copy was made, and for copying a later parser fix by hand.

The licences: `licenses/eco-compiler-LICENSE` (eco, from Elm and Guida) and
`licenses/elm-format-LICENSE`, shipped in the image (THIRD_PARTY.md).

## Differences from eco's copy

- Nothing crashes: eco's `System.Crash` calls (on cases that can't happen) return
  something harmless instead, since a crash would take down Elm OS's main program.
  Modules nothing reaches (`Utils.*`, `Prelude`, `StringTable`) are gone.
- elm-review doesn't check it (elm/review/src/ReviewConfig.elm), so it stays close to
  eco's code and fixes can be copied across.

- Doc comments are kept exactly as written. eco's port re-prints their Markdown (as
  elm-format does), and got it wrong: it reordered lines. Not touching them can't change
  what they say.
- `Common.Format.Box.rowLength` no longer renders a row to measure it, which made
  formatting take time exponential in how deeply rows nest.
- String and char literals: escapes are read properly (eco's parser writes `\u{XXXX}` as
  `\uXXXX`, which the printer copied out, and the output didn't parse).
- Block comments are indented like elm-format does it.
- A function call's first argument counts as on the next line only if it *starts* there.
- End-of-line `--` comments after list items, record fields, record type fields and
  custom type variants stay on their line (`Space.eolAfter`); eco's parser left the
  syntax tree's slot for them empty.
- Comments after a type alias were dropped.
- What counts as "written over several lines" follows elm-format: a line break between
  tokens, not one inside a `"""` string or a block comment (`layoutRow` in
  `Compiler.Lexer.Primitives`), a record update's field spanning lines, and a line
  break between `case` and `of`.
- Comments between an operator and a following `let`, `case`, `if` or lambda were
  dropped, and a comment after a negative argument (`f x -1 -- note`) moved before it.
- `a -> (b -> c)` keeps its parentheses (eco's parser reads it the same as
  `a -> b -> c`; the printer now tells them apart by where the inner type ends).
- elm-format's comment trick (a block comment starting with a dash, the empty one that
  opens the trick and the line comment that closes it) is printed as elm-format does.
- `@docs` lines continued on the next line group the exposing list like elm-format.

## Testing

    make test-format

formats every Elm file in the repo and checks that the output parses, that formatting
the output again changes nothing, that it holds the same tokens as the input,
comments included (so nothing was dropped), and that its syntax tree is the input's
once comments, positions and parentheses are left out (so nothing was regrouped or
reordered; `node tools/format/format.js build/format.js --tree --normalized < File.elm`
prints that tree). `node tools/format/format.js build/format.js
--test --expect-unchanged PATH` also fails when an already formatted file changes.

## Status

Also checked: the 119 package modules in eco's package cache (elm/*,
elm-explorations/test, elm-units, date, elm-hex) as elm-format writes them come out
unchanged, and their original sources format the same as elm-format does apart from
doc comments; and every repo file with its indentation and spacing scrambled (4
seeds) formats exactly as elm-format formats it.

Every Elm file in the repo is as elm-format 0.8.8 writes it. Natively
(eco) Main.elm, 4,255 lines, formats in about 80 ms. Having the formatter in the main
program made a build about 12% longer (155 to 173 s here) and its object 12 MB bigger.
