module GithubApiKey exposing (GithubApiKey, fromString, toString)

{-| A GitHub access token, which the Code app commits with and the Git app reads commits
with. Opaque, so that a saved one is known to look like a token.
-}


type GithubApiKey
    = GithubApiKey String


{-| The key a text holds, if it looks like a token GitHub gives a person: fine-grained
("github\_pat\_"), classic ("ghp\_") or one an app got for them ("gho\_", "ghu\_"). Only
that it is long enough is checked of its length, as GitHub has changed lengths before.
-}
fromString : String -> Maybe GithubApiKey
fromString text =
    let
        trimmed : String
        trimmed =
            String.trim text
    in
    if
        List.any (\prefix -> String.startsWith prefix trimmed) [ "github_pat_", "ghp_", "gho_", "ghu_" ]
            && (String.length trimmed >= 40)
            && String.all (\char -> Char.isAlphaNum char || char == '_') trimmed
    then
        Just (GithubApiKey trimmed)

    else
        Nothing


toString : GithubApiKey -> String
toString (GithubApiKey key) =
    key
