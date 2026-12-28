module Evergreen.V66.ElmSyntax exposing (..)

{-| Colours for Elm code, one line at a time, for the Code app.

It splits a line into runs of the same kind (a keyword, a capitalised name, a string,
a number, a comment, an operator or anything else). It is a lexer, not a parser: it
doesn't know what a name refers to, only how it is spelled.

Comments in `{- -}` and strings in `"""` can go over many lines, so each line starts in
a State that the lines before it leave. `stateAt` finds it for any line.

-}


type Kind
    = Plain
    | Keyword
    | TypeName
    | StringLiteral
    | NumberLiteral
    | Comment
    | Operator


{-| What the line starts inside of: nothing, a `{- -}` comment (nested this many
deep), or a `"""` string.
-}
type State
    = Normal
    | InComment Int
    | InMultilineString
