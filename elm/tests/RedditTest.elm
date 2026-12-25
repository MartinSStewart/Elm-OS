module RedditTest exposing (tests)

import Expect
import Json.Decode
import Reddit.Api
import Reddit.CommentId
import Test exposing (Test)


post : String
post =
    """{"kind":"t3","data":{"id":"abc","title":"Hello","subreddit":"elm","author":"someone","score":5,"num_comments":2,"created_utc":1790000000.0,"permalink":"/r/elm/comments/abc/hello/","is_self":true,"url":"https://www.reddit.com/r/elm/comments/abc/hello/","selftext_html":"<div class=\\"md\\"><p>Text</p></div>","over_18":false,"preview":{"images":[{"resolutions":[{"url":"https://preview.redd.it/small","width":108,"height":60},{"url":"https://preview.redd.it/medium","width":640,"height":355},{"url":"https://preview.redd.it/large","width":1080,"height":600}]}]}}}"""


comment : String -> String -> String
comment id replies =
    """{"kind":"t1","data":{"id":\"""" ++ id ++ """","author":"someone","score":3,"created_utc":1790000000.0,"body_html":"<div class=\\"md\\"><p>Hi</p></div>","replies":""" ++ replies ++ "}}"


listing : String -> String
listing children =
    """{"kind":"Listing","data":{"after":null,"children":[""" ++ children ++ "]}}"


{-| Each comment row's id (or what was left out) and depth.
-}
rows : Reddit.Api.CommentRow -> ( String, Int )
rows row =
    case row of
        Reddit.Api.CommentRow data ->
            ( Reddit.CommentId.toString data.id, data.depth )

        Reddit.Api.MoreReplies more ->
            ( "more under " ++ Reddit.CommentId.toString more.parent ++ ": " ++ String.fromInt more.count, more.depth )


tests : Test
tests =
    Test.describe "Reddit"
        [ Test.test "a thread's post and comments, in reading order"
            (\_ ->
                let
                    more : String
                    more =
                        """{"kind":"more","data":{"count":4,"parent_id":"t1_one","children":["x"]}}"""

                    json : String
                    json =
                        "["
                            ++ listing post
                            ++ ","
                            ++ listing (comment "one" (listing (comment "two" "\"\"" ++ "," ++ more)) ++ "," ++ comment "three" "\"\"")
                            ++ "]"
                in
                Json.Decode.decodeString Reddit.Api.decodeThread json
                    |> Result.map
                        (\thread ->
                            ( ( thread.post.title, thread.post.url, List.map .url thread.post.pictures )
                            , List.map rows thread.comments
                            )
                        )
                    |> Expect.equal
                        (Ok
                            ( ( "Hello", Nothing, [ "https://preview.redd.it/medium" ] )
                            , [ ( "one", 0 ), ( "two", 1 ), ( "more under one: 4", 1 ), ( "three", 0 ) ]
                            )
                        )
            )
        , Test.test "the cookie, however it is given"
            (\_ ->
                [ "  eyJhbGciOiJSUzI1NiJ9.abc-_123\n"
                , "reddit_session=eyJhbGciOiJSUzI1NiJ9.abc-_123"
                , "Cookie: loid=1; reddit_session=eyJhbGciOiJSUzI1NiJ9.abc-_123; csv=2"
                , "not a cookie at all, just words"
                , "short"
                ]
                    |> List.map Reddit.Api.cookieFromText
                    |> Expect.equal
                        [ Just "eyJhbGciOiJSUzI1NiJ9.abc-_123"
                        , Just "eyJhbGciOiJSUzI1NiJ9.abc-_123"
                        , Just "eyJhbGciOiJSUzI1NiJ9.abc-_123"
                        , Nothing
                        , Nothing
                        ]
            )
        , Test.test "links to reddit open here"
            (\_ ->
                [ "https://www.reddit.com/r/elm/"
                , "https://old.reddit.com/r/elm/comments/abc/hello/?context=3"
                , "https://www.reddit.com/r/elm/wiki/index"
                , "https://example.com/r/elm"
                ]
                    |> List.map Reddit.Api.linkedScreen
                    |> Expect.equal
                        [ Just (Reddit.Api.ListingScreen (Reddit.Api.Subreddit "elm") Reddit.Api.Hot)
                        , Just (Reddit.Api.ThreadScreen "/r/elm/comments/abc/hello/")
                        , Nothing
                        , Nothing
                        ]
            )
        ]
