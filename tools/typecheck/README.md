# tools/typecheck: eco's type checker, in Elm OS

The Code app checks the module it shows for errors with `Compiler.Checker.check`
(elm/src/Compiler/Checker.elm): it parses the module, checks its imports, resolves its
names (eco's canonicalizer), checks its types (eco's constraint solver) and that every
`case` covers every value (eco's exhaustiveness check), and gives eco's own error reports,
word for word. With no problems it also gives the module's interface, which the modules
that import it are checked against.

This folder runs the same code in node, for `make`:

    make test-typecheck      check every module in elm/src (eco compiles them all, so this
                             must find no problem) and that PackageInterfaces.elm and PackageSources.elm are current
    make package-interfaces  write elm/src/Generated/PackageInterfaces.elm again
                             (and PackageSources.elm, which the interpreter of the Code app's Msgs tab runs)

Elm OS has the source of its own modules (SourceCode.elm) but not of the packages it uses,
so their interfaces are checked here and kept in elm/src/Generated/PackageInterfaces.elm
(encoded with `Compiler.Checker.encodeInterface`, in base 64). Write them again after a
package in elm/elm.json changes, or after a change to the checker that changes what an
interface holds or how it is encoded.

## Where the code comes from

It is a copy of more of eco's compiler (eco-lang/eco-compiler, `compiler/src`, commit
208a501d81ddf3aab19d8bbe21bd1f8123b785f3, the same as the formatter's: see
tools/format/README.md), sharing the formatter's parser:

- `Compiler/Canonicalize/*`, `Compiler/Type/*`, `Compiler/Nitpick/*`,
  `Compiler/Reporting/*` and what they use, with eco's helper modules renamed into `Extra`
  (`Utils.Main` is `Extra.Utils`, `Prelude` is `Extra.Prelude`,
  `Text.PrettyPrint.ANSI.Leijen` is `Extra.Leijen`) and the-sett/elm-pretty-printer 3.3.1
  as `Extra.Pretty*`.
- `eco-import/` has the scripts that made the copy: tools/format/eco-import/prune.py with
  `Checker.check`, `Checker.encodeInterface`, `Checker.decodeInterface` and
  `Checker.packageName` as the roots, then `merge.py` (the modules the formatter already
  had keep Elm OS's copy, with the declarations only the checker needs added), `patches.py`
  and `install.py`. As with the formatter, the copy has been edited since, so they show how
  it was made rather than being something to run again.

## Differences from eco's copy

- Nothing crashes: where eco calls `System.Crash.crash` on a case that can't happen, Elm
  OS's copy goes on with something harmless (a comment says "eco crashes here"), since a
  crash would take down Elm OS's main program. `Extra.Utils.dictFind` and
  `Extra.Prelude.head`/`last` take the value to give when there is none.
- `Compiler.Checker.check` reports an import that no interface is given for as eco's
  build does ("MODULE NOT FOUND"), before canonicalizing; eco's canonicalizer crashes on it.
- The syntax tree's positions are on the text's own rows (`P.fromByteStringWithRows`):
  the formatter's tree counts rows without the line breaks inside comments and `"""`
  strings, which put every error after a doc comment on the wrong line.
- The formatter's parser keeps more comments in the tree than eco's (`C2Eol` in record
  types, `ForceMultiline` on `case`); the canonicalizer and error reports take them.
- `Extra.Levenshtein` is written here, not copied, but gives what dasch/levenshtein gives,
  which eco uses: it doesn't always take the smallest of the three ways into a cell, and
  the order of "These names seem close" suggestions depends on that.
