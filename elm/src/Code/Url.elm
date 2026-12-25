module Code.Url exposing (Url(..), repository, toHttpUrl)

{-| Everything the Code app and the Git app ask servers for (see HttpUrl): only Elm OS's own repository.
-}

import Git.CommitHash
import HttpUrl exposing (HttpUrl)


type Url
    = -- A path of GitHub's API, under the repository's: "/git/trees".
      Api String
    | -- A file as it was in a commit, by its path in the repository.
      File Git.CommitHash.CommitHash String


repository : String
repository =
    "MartinSStewart/Elm-OS"


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    HttpUrl.on
        [ "api.github.com", "raw.githubusercontent.com" ]
        (case url of
            Api path ->
                "https://api.github.com/repos/" ++ repository ++ path

            File commit path ->
                "https://raw.githubusercontent.com/" ++ repository ++ "/" ++ Git.CommitHash.toString commit ++ "/" ++ path
        )
