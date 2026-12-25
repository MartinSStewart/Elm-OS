# tools/rules: Elm OS's own code rules

The rules in elm/src/Rules check Elm OS's code, and can fix it. They are to replace
elm-review's, one at a time, and are written in plain Elm that needs nothing outside Elm OS, so
they run on the device too:

- The Code app shows the rules' errors in the module it shows with its other problems, once it
  has no type errors. "Fix code rules" puts in the text with those fixed that can be.
- "Build and run" first checks every module, and builds only if there are no errors.

(elm/src/TypeCheck.elm; the work is done in worker processes by `Rules.Run`, which keeps what the
rules collected from each module, so only changed modules, and those that import them, are looked
at again.)

This folder runs them in node, for `make`:

    make rules      check every module in elm/src, but the frozen ones in Evergreen
    make rules-fix  apply the fixes first

The first run takes a few minutes. What it found in each module is kept in build/checked/code
(TypeCheck.Saved), so after that only the modules that changed are checked again, and those that
import something whose interface changed: seconds. It starts over when the checker or a rule
changes. The native build puts that file in the program (ship.js, elm/src/CheckedCode.elm), so the
Code app has every module checked from the start, and "Build and run" only checks what was changed.
It is compiled from build/wire, where the encoders of what the rules collect are.

`QualifiedImports`, `OnlyOwnUiIds` and `Halts` are here. For the first two, elm-review still has its own
versions (elm/review/src), to compare with; which modules a rule leaves out is in elm/src/Rules/Config.elm.
elm-review also checks elm/tests, which this doesn't: it has no interfaces for the test package.

## Halts

A function that calls itself for ever locks up all of Elm OS. `Halts` (elm/src/Rules/Halts.elm)
reports each one that it can't tell stops. Every call has to be given something closer to an end:
a part of a value, a shorter list or string, or a number that gets closer to one it is compared with.
Where there is no such thing, give the function its steps left as an `Int`.

It rejects some functions that do stop. If steps left don't make sense either, start the function's
comment with `SkipHaltCheck` and say why:

    {-| SkipHaltCheck: the JSON it reads has only so many comments inside each other.
    -}

It doesn't see functions that are only slow, or `Bytes.Decode.loop`.

## How a rule works

A rule (elm/src/Rules/Rule.elm) is three functions. `collectImports` takes a module's imports and
`collectDeclaration` one of its declarations, and they give what the rule needs to know about
them. `check` takes what was collected from every module and gives the errors. After an edit, the
Code app only collects from the declarations that were checked again (elm/src/TypeCheck/Changes.elm). A `ParsedRule` is given the code as written; a `CheckedRule` also the type of
every expression, pattern and annotation, and the module each name comes from (so an alias, an
exposed name or a type alias can't hide anything from it).

A fix is a function from a declaration, or a whole module, to new code: a tree, not text.
Fixes run in rounds: at most one for each declaration, then the module is printed, parsed and
type checked, and the next round starts from that. A module whose fixes don't type check is
left as it was, and why is shown.

## The tree

elm/src/Rules/Ast.elm has the tree the rules read. It is one tree with two type parameters:

- `ParsedModule`: every node has its region in the text.
- `CheckedModule`: every node has its region, and every expression, pattern and annotation its type.
- `NewModule`: neither. Fixes give this, so a changed tree can't be mistaken for one whose
  types and regions are right.

`Rules.FromSource` makes it from the tree of eco's parser, `Rules.Check` adds the types
(eco's type checker's, matched by region and kind of node; a node left without one is an error),
and `Rules.ToSource` prints it through the formatter. Where code can be laid out on one line
or on several, the node says which (`Layout`).

## Adding a rule

Write it in elm/src/Rules, and add it to elm/src/Rules/Config.elm with a variant of `Collected`.
What it collects can't hold functions: it is saved in the Model
(TypeCheck.Saved), so changing its type needs a migration.
