module Blogs.Medium exposing (commentsQuery, decodeComments, graphqlUrl)

{-| Medium's responses (its comments), which its feeds leave out: they are asked of the API
its own site uses. It isn't documented, and Medium may refuse it.
-}

import Blogs.Comments
import Blogs.PostId
import Blogs.Types
import Json.Decode
import Json.Encode
import Time


graphqlUrl : String
graphqlUrl =
    "https://medium.com/_/graphql"


{-| The body of the request for a post's responses. Replies to a response aren't asked for.
-}
commentsQuery : Blogs.PostId.PostId -> String
commentsQuery postId =
    Json.Encode.encode 0
        (Json.Encode.object
            [ ( "query"
              , Json.Encode.string
                    "query($id: ID!) { post(id: $id) { threadedPostResponses(paging: {limit: 50}) { posts { creator { name } createdAt clapCount content { bodyModel { paragraphs { text } } } } } } }"
              )
            , ( "variables", Json.Encode.object [ ( "id", Json.Encode.string (Blogs.PostId.toString postId) ) ] )
            ]
        )


decodeComments : Json.Decode.Decoder (List Blogs.Types.Comment)
decodeComments =
    Json.Decode.at [ "data", "post", "threadedPostResponses", "posts" ] (Json.Decode.list decodeResponse)
        |> Json.Decode.map Blogs.Comments.tree


decodeResponse : Json.Decode.Decoder Blogs.Comments.Raw
decodeResponse =
    Json.Decode.map4
        (\author created likes paragraphs ->
            Blogs.Comments.Raw
                { author = author
                , date = date created
                , likes = likes
                , body = String.join "\n\n" paragraphs
                , children = []
                }
        )
        (Json.Decode.at [ "creator", "name" ] Json.Decode.string)
        (Json.Decode.maybe (Json.Decode.field "createdAt" Json.Decode.int)
            |> Json.Decode.map (Maybe.withDefault 0)
        )
        (Json.Decode.maybe (Json.Decode.field "clapCount" Json.Decode.int)
            |> Json.Decode.map (Maybe.withDefault 0)
        )
        (Json.Decode.at [ "content", "bodyModel", "paragraphs" ]
            (Json.Decode.list (Json.Decode.field "text" Json.Decode.string))
        )


{-| `2026-12-22`, from milliseconds since 1970.
-}
date : Int -> String
date millis =
    if millis == 0 then
        ""

    else
        let
            posix : Time.Posix
            posix =
                Time.millisToPosix millis

            month : Int
            month =
                case Time.toMonth Time.utc posix of
                    Time.Jan ->
                        1

                    Time.Feb ->
                        2

                    Time.Mar ->
                        3

                    Time.Apr ->
                        4

                    Time.May ->
                        5

                    Time.Jun ->
                        6

                    Time.Jul ->
                        7

                    Time.Aug ->
                        8

                    Time.Sep ->
                        9

                    Time.Oct ->
                        10

                    Time.Nov ->
                        11

                    Time.Dec ->
                        12
        in
        String.fromInt (Time.toYear Time.utc posix)
            ++ "-"
            ++ String.padLeft 2 '0' (String.fromInt month)
            ++ "-"
            ++ String.padLeft 2 '0' (String.fromInt (Time.toDay Time.utc posix))
