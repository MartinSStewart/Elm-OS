module Evergreen.V73.GithubApiKey exposing (..)

{-| A GitHub access token, which the Code app commits with and the Git app reads commits
with. Opaque, so that a saved one is known to look like a token.
-}


type GithubApiKey
    = GithubApiKey String
