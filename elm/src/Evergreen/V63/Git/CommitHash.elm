module Evergreen.V63.Git.CommitHash exposing (..)

{-| A commit's hash. "" is no commit, and the Git app's graph gives the uncommitted changes and each stash a made-up one.
-}


type CommitHash
    = CommitHash String


fromString : String -> CommitHash
fromString =
    CommitHash


{-| No commit.
-}
none : CommitHash
none =
    CommitHash ""
