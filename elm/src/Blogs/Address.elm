module Blogs.Address exposing (Target(..), mediumId, parse)

{-| What someone typed to read a blog, or a link to one.
-}

import Blogs.Types


{-| A blog's list of posts, or one post of it, by its slug (Substack) or id (Medium).
-}
type Target
    = OpenBlog Blogs.Types.Source
    | OpenPost Blogs.Types.Source String


{-| `astralcodexten.com`, `name.substack.com`, `name` (on Substack), a post's address,
`@name`, `medium.com/publication`, or a feed's address.
-}
parse : String -> Maybe Target
parse typed =
    let
        withoutScheme : String
        withoutScheme =
            String.trim typed
                |> dropPrefix "https://"
                |> dropPrefix "http://"

        address : String
        address =
            withoutScheme
                |> beforeFirst "?"
                |> beforeFirst "#"
    in
    case String.split "/" address |> List.filter (\part -> not (String.isEmpty part)) of
        [] ->
            Nothing

        first :: path ->
            if String.contains " " address then
                Nothing

            else if String.startsWith "@" first then
                Just (medium ("https://medium.com/feed/" ++ first) path)

            else
                Just (parseHost (String.toLower first) path withoutScheme)


parseHost : String -> List String -> String -> Target
parseHost host path withoutScheme =
    let
        bare : String
        bare =
            dropPrefix "www." host
    in
    if isFeedPath path then
        OpenBlog (Blogs.Types.Feed ("https://" ++ withoutScheme))

    else if bare == "medium.com" then
        case path of
            "tag" :: tag :: _ ->
                OpenBlog (Blogs.Types.Feed ("https://medium.com/feed/tag/" ++ tag))

            "feed" :: rest ->
                OpenBlog (Blogs.Types.Feed ("https://medium.com/feed/" ++ String.join "/" rest))

            name :: rest ->
                medium ("https://medium.com/feed/" ++ name) rest

            [] ->
                OpenBlog (Blogs.Types.Feed "https://medium.com/feed/tag/technology")

    else if String.endsWith ".medium.com" host then
        medium ("https://" ++ host ++ "/feed") path

    else
        let
            source : Blogs.Types.Source
            source =
                Blogs.Types.Substack
                    (case String.split "." host of
                        [ name ] ->
                            name ++ ".substack.com"

                        [ _, "substack", "com" ] ->
                            host

                        -- A blog's own domain is on a name under it (Substack asks
                        -- for that), and some answer nothing without it.
                        [ _, _ ] ->
                            "www." ++ host

                        _ ->
                            host
                    )
        in
        case path of
            "p" :: slug :: _ ->
                OpenPost source slug

            _ ->
                case mediumId (List.reverse path |> List.head |> Maybe.withDefault "") of
                    -- A Medium publication on a domain of its own.
                    Just id ->
                        OpenPost (Blogs.Types.Feed ("https://" ++ bare ++ "/feed")) id

                    Nothing ->
                        OpenBlog source


isFeedPath : List String -> Bool
isFeedPath path =
    case List.reverse path of
        last :: _ ->
            last == "feed" || String.endsWith ".xml" last || String.endsWith ".rss" last

        [] ->
            False


{-| A Medium blog, or one of its posts if the path ends in one's id.
-}
medium : String -> List String -> Target
medium feed path =
    case List.reverse path |> List.head |> Maybe.andThen mediumId of
        Just id ->
            OpenPost (Blogs.Types.Feed feed) id

        Nothing ->
            OpenBlog (Blogs.Types.Feed feed)


{-| The id at the end of a Medium post's address: the `1a2b3c4d5e6f` of `a-title-1a2b3c4d5e6f`.
-}
mediumId : String -> Maybe String
mediumId segment =
    case String.split "-" segment |> List.reverse of
        id :: _ :: _ ->
            if String.length id >= 10 && String.length id <= 12 && String.all Char.isHexDigit id then
                Just id

            else
                Nothing

        _ ->
            Nothing


dropPrefix : String -> String -> String
dropPrefix prefix string =
    if String.startsWith prefix string then
        String.dropLeft (String.length prefix) string

    else
        string


beforeFirst : String -> String -> String
beforeFirst separator string =
    String.split separator string |> List.head |> Maybe.withDefault string
