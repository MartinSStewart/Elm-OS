module BuildInfo exposing (base, branch, commit, tree)

{-| Where Elm OS's Elm code came from, for the Code app's commits (Code/GitHub.elm).

This file is a stub: the Makefile writes the real one into the build (tools/build-info.sh),
and an Elm OS build made on the computer itself gets the one its Code app sends.

-}


{-| The full hash of the commit elm/src was at when this was built, or "" if elm/src
had changes that weren't committed (or git wasn't there to ask).
-}
commit : String
commit =
    ""


{-| The branch that was checked out, or "" if none was.
-}
branch : String
branch =
    ""


{-| Which of the Code app's Build and runs this is (Code.treeId), or "" when it wasn't
made by the Code app.
-}
tree : String
tree =
    ""


{-| A build the Code app made has its changes to `commit` in it: each module it changed,
with the text `commit` has (Nothing: the commit hasn't it). The other modules in
SourceCode are the commit's.
-}
base : List ( String, Maybe String )
base =
    []
