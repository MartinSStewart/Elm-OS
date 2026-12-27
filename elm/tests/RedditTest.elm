module RedditTest exposing (tests)

import Expect
import Json.Decode
import Reddit
import Reddit.Api
import Reddit.CommentId
import Reddit.PostId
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


{-| A listing page of old.reddit.com, cut down: an advert, two posts, and the next button.
-}
listingPage : String
listingPage =
    """<html><body><div class="side"><div class="thing" data-fullname="t5_abc"></div></div>
<div id="siteTable_organic" class="organic-listing"><div class="thing" data-fullname="t3_organic" data-promoted="true"></div></div>
<div id="siteTable" class="sitetable linklisting">
<div class=" thing id-t3_one odd&#32;&#32;link " id="thing_t3_one" onclick="click_thing(this)" data-fullname="t3_one" data-promoted="false"><div class="entry"><p class="title">One</p></div></div>
<div class="clearleft"></div>
<div class=" thing id-t3_ad promoted promotedlink " id="thing_t3_ad" data-fullname="t3_ad" data-promoted="true"><p class="title">Buy this</p></div>
<div class=" thing id-t3_two even&#32;&#32;link " id="thing_t3_two" data-url="/r/elm/comments/two/a/" data-fullname="t3_two"><p class="title">Two</p></div>
<div class="nav-buttons"><span class="nextprev">view more: <span class="next-button"><a href="https://old.reddit.com/r/elm/new/?count=25&amp;after=t3_two" rel="nofollow next">next &rsaquo;</a></span></span></div>
</div></body></html>"""


ids : List String -> List Reddit.PostId.PostId
ids =
    List.map Reddit.PostId.fromString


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
        , Test.test "the posts on a listing page, without the adverts"
            (\_ ->
                Reddit.Api.readListingPage listingPage
                    |> Expect.equal
                        (Just { ids = ids [ "one", "two" ], next = Just (Reddit.PostId.fromString "two") })
            )
        , Test.test "the last page has no next one, and a login page is no listing"
            (\_ ->
                ( Reddit.Api.readListingPage """<div id="siteTable" class="sitetable linklisting"><p id="noresults">there doesn't seem to be anything here</p></div>"""
                , Reddit.Api.readListingPage """<html><body><form id="login-form"></form></body></html>"""
                )
                    |> Expect.equal ( Just { ids = [], next = Nothing }, Nothing )
            )
        , Test.test "listings are read from their pages, not from the JSON Reddit refuses"
            (\_ ->
                [ Reddit.Api.screenUrl (Reddit.Api.ListingScreen Reddit.Api.Home Reddit.Api.Hot) Nothing
                , Reddit.Api.screenUrl (Reddit.Api.ListingScreen (Reddit.Api.Subreddit "elm") Reddit.Api.Top) (Just "t3_two")
                , Reddit.Api.screenUrl (Reddit.Api.ThreadScreen "/r/elm/comments/abc/hello/def/") Nothing
                , Reddit.Api.postsUrl (ids [ "one", "two" ])
                ]
                    |> Expect.equal
                        [ "https://old.reddit.com/hot/?limit=25"
                        , "https://old.reddit.com/r/elm/top/?limit=25&t=week&after=t3_two"
                        , "https://old.reddit.com/comments/abc/hello/def/.json?raw_json=1&limit=200&depth=8"
                        , "https://old.reddit.com/api/info.json?raw_json=1&id=t3_one,t3_two"
                        ]
            )
        , Test.test "a request's id comes back from the text Main sends"
            (\_ ->
                let
                    requests : List Reddit.RequestId
                    requests =
                        [ Reddit.PostsRequest 3
                        , Reddit.ListedRequest 4 (Just (Reddit.PostId.fromString "abc12"))
                        , Reddit.ListedRequest 5 Nothing
                        ]
                in
                List.map (\request -> Reddit.stringToRequestId (String.split "_" (Reddit.requestIdToString request))) requests
                    |> Expect.equal (List.map Just requests)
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
