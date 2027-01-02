module Blogs.Substack exposing (archiveUrl, commentsUrl, decodeArchive, decodeComments, decodePost, postUrl)

{-| Substack's own API, which every blog on it answers on its host, custom domain or not.
-}

import Blogs.Comments
import Blogs.PostId
import Blogs.Types
import Json.Decode


archiveUrl : String -> Maybe String -> String
archiveUrl host cursor =
    "https://"
        ++ host
        ++ "/api/v1/archive?sort=new&limit=20"
        ++ (case cursor of
                Just text ->
                    "&cursor=" ++ encode text

                Nothing ->
                    ""
           )


{-| A cursor is base64: the characters of it that mean something else in an address.
-}
encode : String -> String
encode cursor =
    cursor
        |> String.replace "+" "%2B"
        |> String.replace "/" "%2F"
        |> String.replace "=" "%3D"


postUrl : String -> String -> String
postUrl host slug =
    "https://" ++ host ++ "/api/v1/posts/" ++ slug


commentsUrl : String -> Blogs.PostId.PostId -> String
commentsUrl host postId =
    "https://"
        ++ host
        ++ "/api/v1/post/"
        ++ Blogs.PostId.toString postId
        ++ "/comments?all_comments=true&sort=best_first"


{-| A page of a blog's posts, newest first, and the cursor of the next one if there is one.
-}
decodeArchive : Json.Decode.Decoder { posts : List Blogs.Types.Post, nextCursor : Maybe String }
decodeArchive =
    Json.Decode.map2 (\posts nextCursor -> { posts = posts, nextCursor = nextCursor })
        (Json.Decode.field "posts" (Json.Decode.list decodePost))
        (Json.Decode.maybe (Json.Decode.field "nextCursor" Json.Decode.string))


{-| A post, in the list or on its own. Only on its own does it have `body_html`.
-}
decodePost : Json.Decode.Decoder Blogs.Types.Post
decodePost =
    Json.Decode.map8
        (\id slug title subtitle author date audience html ->
            \url likes comments ->
                { id = Blogs.PostId.fromString (String.fromInt id)
                , slug = slug
                , url = url
                , title = title
                , subtitle =
                    -- Substack fills in "..." for a post that was given none.
                    if subtitle == "..." || subtitle == "…" then
                        ""

                    else
                        subtitle
                , author = author
                , date = String.left 10 date
                , isPaid = audience /= "everyone"
                , likes = likes
                , comments = comments
                , html = html
                }
        )
        (Json.Decode.field "id" Json.Decode.int)
        (Json.Decode.field "slug" Json.Decode.string)
        (string "title")
        (string "subtitle")
        (Json.Decode.maybe
            (Json.Decode.field "publishedBylines" (Json.Decode.list (Json.Decode.field "name" Json.Decode.string)))
            |> Json.Decode.map (\names -> Maybe.withDefault [] names |> String.join ", ")
        )
        (string "post_date")
        (string "audience")
        (string "body_html")
        |> Json.Decode.andThen
            (\post ->
                Json.Decode.map3 post
                    (string "canonical_url")
                    (Json.Decode.maybe (Json.Decode.field "reaction_count" Json.Decode.int))
                    (Json.Decode.maybe (Json.Decode.field "comment_count" Json.Decode.int))
            )


{-| A string field, empty if it is missing or null.
-}
string : String -> Json.Decode.Decoder String
string name =
    Json.Decode.maybe (Json.Decode.field name Json.Decode.string)
        |> Json.Decode.map (Maybe.withDefault "")


decodeComments : Json.Decode.Decoder (List Blogs.Types.Comment)
decodeComments =
    Json.Decode.field "comments" (Json.Decode.list decodeComment)
        |> Json.Decode.map Blogs.Comments.tree


{-| SkipHaltCheck: the JSON it reads has only so many comments inside each other.
-}
decodeComment : Json.Decode.Decoder Blogs.Comments.Raw
decodeComment =
    Json.Decode.map5
        (\author date likes body children ->
            Blogs.Comments.Raw
                { author =
                    if String.isEmpty author then
                        "[deleted]"

                    else
                        author
                , date = String.left 16 date |> String.replace "T" " "
                , likes = likes
                , body =
                    if String.isEmpty body then
                        "[deleted]"

                    else
                        body
                , children = children
                }
        )
        (string "name")
        (string "date")
        (Json.Decode.maybe (Json.Decode.field "reaction_count" Json.Decode.int)
            |> Json.Decode.map (Maybe.withDefault 0)
        )
        (string "body")
        (Json.Decode.maybe (Json.Decode.field "children" (Json.Decode.list (Json.Decode.lazy (\() -> decodeComment))))
            |> Json.Decode.map (Maybe.withDefault [])
        )
