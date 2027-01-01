module RedditTest exposing (tests)

import Bytes.Encode
import Expect
import Json.Decode
import LargeData
import Reddit
import Reddit.Api
import Reddit.CommentId
import Reddit.Messages
import Reddit.PostId
import Reddit.Types
import SeqDict
import Test exposing (Test)
import TestEvent


post : String
post =
    """{"kind":"t3","data":{"id":"abc","title":"Hello","subreddit":"elm","author":"someone","score":5,"num_comments":2,"created_utc":1790000000.0,"permalink":"/r/elm/comments/abc/hello/","is_self":true,"url":"https://www.reddit.com/r/elm/comments/abc/hello/","selftext_html":"<div class=\\"md\\"><p>Text</p></div>","over_18":false,"preview":{"images":[{"resolutions":[{"url":"https://preview.redd.it/small","width":108,"height":60},{"url":"https://preview.redd.it/medium","width":640,"height":355},{"url":"https://preview.redd.it/large","width":1080,"height":600}]}]}}}"""


comment : String -> String -> String
comment id replies =
    """{"kind":"t1","data":{"id":\""""
        ++ id
        ++ """","author":"someone","score":3,"created_utc":1790000000.0,"body_html":"<div class=\\"md\\"><p>Hi</p></div>","replies":"""
        ++ replies
        ++ "}}"


listing : String -> String
listing children =
    """{"kind":"Listing","data":{"after":null,"children":[""" ++ children ++ "]}}"


{-| What a login that isn't sent along gets.
-}
loginPage : String
loginPage =
    """<html><body><form id="login-form"></form></body></html>"""


about : String -> Bool -> String
about name forAdults =
    """{"kind":"t5","data":{"display_name":\""""
        ++ name
        ++ """","over18":"""
        ++ (if forAdults then
                "true"

            else
                "false"
           )
        ++ "}}"


{-| Opens a subreddit, and gives each request the next of these answers (status and body). The
addresses asked for, without the pictures', and the posts shown at the end.
-}
openThenAnswer : String -> List ( Int, String ) -> ( List String, List Reddit.Api.Post )
openThenAnswer name answers =
    let
        ( urls, model ) =
            answerAll answers (openSubreddit name)
    in
    ( urls, model.visit.posts )


openSubreddit : String -> ( Reddit.Model, Reddit.OutMsg )
openSubreddit name =
    let
        init : Reddit.Model
        init =
            Reddit.init
    in
    Reddit.openLink ("https://www.reddit.com/r/" ++ name ++ "/") { init | cookie = Just "cookie" }
        |> Maybe.withDefault ( init, Reddit.NoOutMsg )


answerAll : List ( Int, String ) -> ( Reddit.Model, Reddit.OutMsg ) -> ( List String, Reddit.Model )
answerAll answers ( start, outMsg ) =
    let
        started : List Reddit.Effect
        started =
            case outMsg of
                Reddit.Requests effects ->
                    effects

                Reddit.NoOutMsg ->
                    []

        step :
            ( Int, String )
            -> ( Reddit.Model, List Reddit.Effect, List String )
            -> ( Reddit.Model, List Reddit.Effect, List String )
        step ( status, body ) ( model, effects, urls ) =
            case List.filterMap asked effects of
                ( id, url ) :: _ ->
                    let
                        ( model2, effects2 ) =
                            Reddit.gotHttpRequest id
                                (Ok
                                    { status = status
                                    , body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string body))
                                    }
                                )
                                model
                    in
                    ( model2, effects2, url :: urls )

                [] ->
                    ( model, [], urls )

        asked : Reddit.Effect -> Maybe ( Reddit.RequestId, String )
        asked effect =
            case effect of
                Reddit.Fetch (Reddit.PictureRequest _) _ _ ->
                    Nothing

                Reddit.Fetch id url _ ->
                    Just ( id, url )

                Reddit.Send id url _ body ->
                    Just ( id, url ++ " " ++ body )

                Reddit.Decode _ _ _ ->
                    Nothing

                Reddit.ScrollToEnd _ ->
                    Nothing

        ( end, _, asks ) =
            List.foldl step ( start, started, [] ) answers
    in
    ( List.reverse asks, end )


{-| A listing page of old.reddit.com, cut down: an advert, a text post, a picture, a link and the
next button.
-}
listingPage : String
listingPage =
    """<html><body><div class="side"><div class="thing" data-fullname="t5_abc"></div></div>
<div id="siteTable_organic" class="organic-listing"><div class="thing" data-fullname="t3_organic" data-promoted="true"></div></div>
<div id="siteTable" class="sitetable linklisting">
<div class=" thing id-t3_one odd&#32; stickied link self" id="thing_t3_one" onclick="click_thing(this)" data-fullname="t3_one" data-type="link" data-author="ann" data-subreddit="elm" data-timestamp="1700000000000" data-url="/r/elm/comments/one/a_b/" data-permalink="/r/elm/comments/one/a_b/" data-domain="self.elm" data-comments-count="12" data-score="34" data-promoted="false" data-nsfw="false" data-spoiler="false"><p class="parent"></p><div class="midcol unvoted"><div class="score unvoted" title="34">34</div></div><div class="entry unvoted"><div class="top-matter"><p class="title"><a class="title may-blank " href="/r/elm/comments/one/a_b/" tabindex="1">Q &amp; A: <b>one</b></a><span class="linkflairlabel " title="Help">Help</span> <span class="domain">(<a href="/r/elm/">self.elm</a>)</span></p></div></div><div class="child"></div></div>
<div class="clearleft"></div>
<div class=" thing id-t3_ad promoted promotedlink " id="thing_t3_ad" data-fullname="t3_ad" data-promoted="true"><p class="title"><a class="title" href="https://ad.example/">Buy this</a></p></div>
<div class=" thing id-t3_two even&#32;link " id="thing_t3_two" data-fullname="t3_two" data-author="bo" data-subreddit="pics" data-timestamp="1700000060000" data-url="https://i.redd.it/x.jpg" data-permalink="/r/pics/comments/two/c/" data-domain="i.redd.it" data-comments-count="0" data-score="0" data-nsfw="true"><a class="thumbnail may-blank" href="https://i.redd.it/x.jpg"><img src="//b.thumbs.redditmedia.com/x.jpg" width="70" height="52" alt=""></a><div class="entry unvoted"><p class="title"><a class="title may-blank" href="https://i.redd.it/x.jpg">Two</a></p><div class="expando expando-uninitialized" data-cachedhtml=" &lt;div class=&quot;media-preview&quot;&gt;&lt;a href=&quot;https://i.redd.it/x.jpg&quot;&gt;&lt;img class=&quot;preview&quot; src=&quot;https://preview.redd.it/x.jpg?width=108&amp;amp;s=2&quot; width=&quot;108&quot; height=&quot;81&quot;&gt;&lt;img class=&quot;preview&quot; src=&quot;https://preview.redd.it/x.jpg?width=640&amp;amp;s=1&quot; width=&quot;640&quot; height=&quot;480&quot;&gt;&lt;/a&gt;&lt;/div&gt; "></div></div></div>
<div class=" thing link " data-fullname="t3_three" data-url="https://example.com/a?b=1&amp;c=2" data-domain="example.com"><a class="thumbnail" href="#"><img src="//b.thumbs.redditmedia.com/y.jpg" width='70' height='52'></a><p class="title"><a class="title" href="#">Three</a></p></div>
<div class="nav-buttons"><span class="nextprev">view more: <span class="next-button"><a href="https://old.reddit.com/r/elm/new/?count=25&amp;after=t3_two" rel="nofollow next">next &rsaquo;</a></span></span></div>
</div></body></html>"""


listedPosts : List Reddit.Api.Post
listedPosts =
    [ { id = Reddit.PostId.fromString "one"
      , title = "Q & A: one"
      , subreddit = "elm"
      , author = "ann"
      , score = 34
      , comments = 12
      , created = 1700000000
      , permalink = "/r/elm/comments/one/a_b/"
      , url = Nothing
      , domain = "self.elm"
      , flair = "Help"
      , pinned = True
      , hidden = Nothing
      , video = False
      , pictures = []
      , body = []
      }
    , { id = Reddit.PostId.fromString "two"
      , title = "Two"
      , subreddit = "pics"
      , author = "bo"
      , score = 0
      , comments = 0
      , created = 1700000060
      , permalink = "/r/pics/comments/two/c/"
      , url = Just "https://i.redd.it/x.jpg"
      , domain = "i.redd.it"
      , flair = ""
      , pinned = False
      , hidden = Just "NSFW"
      , video = False
      , pictures = [ { url = "https://preview.redd.it/x.jpg?width=640&s=1", width = 640, height = 480 } ]
      , body = []
      }
    , -- Little is known about it, and it is still there.
      { id = Reddit.PostId.fromString "three"
      , title = "Three"
      , subreddit = ""
      , author = "[deleted]"
      , score = 0
      , comments = 0
      , created = 0
      , permalink = "/comments/three/"
      , url = Just "https://example.com/a?b=1&c=2"
      , domain = "example.com"
      , flair = ""
      , pinned = False
      , hidden = Nothing
      , video = False
      , pictures = [ { url = "https://b.thumbs.redditmedia.com/y.jpg", width = 70, height = 52 } ]
      , body = []
      }
    ]


{-| A private message of Reddit's JSON.
-}
message : String -> String -> String -> String -> Int -> String -> String
message name first from to created replies =
    """{"kind":"t4","data":{"name":\""""
        ++ name
        ++ """","first_message_name":"""
        ++ first
        ++ ""","subject":"Lunch","author":\""""
        ++ from
        ++ """","dest":\""""
        ++ to
        ++ """","subreddit":null,"created_utc":"""
        ++ String.fromInt created
        ++ """.0,"body_html":"<div class=\\"md\\"><p>Hi</p></div>","replies":"""
        ++ replies
        ++ "}}"


mailBox : String
mailBox =
    listing
        (message "t4_a" "null" "friend" "me" 100 (listing (message "t4_b" "\"t4_a\"" "me" "friend" 200 "\"\""))
            ++ ",{\"kind\":\"t1\",\"data\":{}},"
            ++ message "t4_c" "null" "Me" "other" 150 "\"\""
        )


{-| A "sync" with one chat and one message request.
-}
sync : String
sync =
    """{"rooms":{"join":{"!one:reddit.com":{"summary":{"m.heroes":["@t2_bo:reddit.com"]},
"state":{"events":[{"type":"m.room.member","state_key":"@t2_bo:reddit.com","content":{"displayname":"bo","membership":"join"}},
{"type":"m.room.member","state_key":"@t2_me:reddit.com","content":{"displayname":"me","membership":"join"}}]},
"timeline":{"limited":true,"prev_batch":"t1-2","events":[
{"type":"m.room.message","event_id":"$2","sender":"@t2_bo:reddit.com","origin_server_ts":2000000,"content":{"msgtype":"m.text","body":"Second https://elm-lang.org"}},
{"type":"m.room.redaction","event_id":"$r","sender":"@t2_bo:reddit.com","origin_server_ts":2500000,"content":{}},
{"type":"m.room.message","event_id":"$3","sender":"@t2_bo:reddit.com","origin_server_ts":3000000,"content":{"msgtype":"m.image","body":"cat.png","url":"mxc://reddit.com/x"}},
{"type":"m.room.message","event_id":"$d","sender":"@t2_bo:reddit.com","origin_server_ts":3100000,"content":{}}
]}}},
"invite":{"!two:reddit.com":{"invite_state":{"events":[{"type":"m.room.member","state_key":"@t2_cy:reddit.com","content":{"displayname":"cy","membership":"join"}}]}}}}}"""


history : String
history =
    """{"chunk":[{"type":"m.room.message","event_id":"$1","sender":"@t2_me:reddit.com","origin_server_ts":1000000,"content":{"msgtype":"m.text","body":"First"}},
{"type":"m.room.message","event_id":"$0","sender":"@t2_me:reddit.com","origin_server_ts":500000,"content":{"msgtype":"m.text","body":"Zeroth"}}],
"start":"t1-2"}"""


{-| The chats' titles and the texts of their messages.
-}
chatTexts : List ( Reddit.Messages.RoomId, Reddit.Messages.Room ) -> List ( String, List String, Bool )
chatTexts rooms =
    List.map
        (\( _, room ) ->
            ( Reddit.Messages.roomTitle Nothing room, List.map .text room.messages, room.before /= Nothing )
        )
        rooms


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
                            ++ listing
                                (comment "one" (listing (comment "two" "\"\"" ++ "," ++ more))
                                    ++ ","
                                    ++ comment "three" "\"\""
                                )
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
                        (Just { posts = listedPosts, next = Just (Reddit.PostId.fromString "two") })
            )
        , Test.test "the last page has no next one, and a login page is no listing"
            (\_ ->
                ( Reddit.Api.readListingPage
                    """<div id="siteTable" class="sitetable linklisting"><p id="noresults">there doesn't seem to be anything here</p></div>"""
                , Reddit.Api.readListingPage """<html><body><form id="login-form"></form></body></html>"""
                )
                    |> Expect.equal ( Just { posts = [], next = Nothing }, Nothing )
            )
        , Test.test "listings are read from their pages, not from the JSON Reddit refuses"
            (\_ ->
                [ Reddit.Api.screenUrl (Reddit.Api.ListingScreen Reddit.Api.Home Reddit.Api.Hot) Nothing
                , Reddit.Api.screenUrl
                    (Reddit.Api.ListingScreen (Reddit.Api.Subreddit "elm") Reddit.Api.Top)
                    (Just "t3_two")
                , Reddit.Api.screenUrl (Reddit.Api.ThreadScreen "/r/elm/comments/abc/hello/def/") Nothing
                ]
                    |> Expect.equal
                        [ Just "https://old.reddit.com/hot/?limit=25"
                        , Just "https://old.reddit.com/r/elm/top/?limit=25&t=week&after=t3_two"
                        , Just "https://old.reddit.com/comments/abc/hello/def/.json?raw_json=1&limit=200&depth=8"
                        ]
            )
        , Test.test "a block by the network filter is told apart from a refusal"
            (\() ->
                Expect.equal
                    [ "Reddit's network filter blocked this (403). The login may have run out."
                    , "Reddit refused (403, Forbidden): the login may have run out, or you can't see this."
                    , "Reddit refused (401): the login may have run out, or you can't see this."
                    ]
                    [ Reddit.Api.refusal
                        403
                        "<title>Blocked</title><p>Your request has been blocked due to a network policy.</p>"
                    , Reddit.Api.refusal 403 "{\"error\":\"Forbidden\"}"
                    , Reddit.Api.refusal 401 ""
                    ]
            )
        , Test.test "a subreddit in other capitals than Reddit's is asked for again in those"
            (\_ ->
                openThenAnswer "askreddit"
                    [ ( 200, loginPage ), ( 200, about "AskReddit" False ), ( 200, listingPage ) ]
                    |> Expect.equal
                        ( [ "https://old.reddit.com/r/askreddit/hot/?limit=25"
                          , "https://old.reddit.com/r/askreddit/about.json?raw_json=1"
                          , "https://old.reddit.com/r/AskReddit/hot/?limit=25"
                          ]
                        , listedPosts
                        )
            )
        , Test.test "a subreddit for adults isn't asked for again and again"
            (\_ ->
                openThenAnswer "nsfw" [ ( 200, loginPage ), ( 200, about "nsfw" True ), ( 200, listingPage ) ]
                    |> Expect.equal
                        ( [ "https://old.reddit.com/r/nsfw/hot/?limit=25"
                          , "https://old.reddit.com/r/nsfw/about.json?raw_json=1"
                          ]
                        , []
                        )
            )
        , Test.test "saying to be over 18, then the subreddit's posts"
            (\_ ->
                let
                    ( _, refused ) =
                        answerAll [ ( 200, loginPage ), ( 200, about "nsfw" True ) ] (openSubreddit "nsfw")

                    ( urls, model ) =
                        Reddit.onClick TestEvent.event Reddit.Types.AllowAdultsButton refused
                            |> answerAll
                                [ ( 200, """{"data":{"name":"me","modhash":"abc1"}}""" )
                                , ( 200, loginPage )
                                , ( 200, listingPage )
                                ]
                in
                ( urls, model.visit.posts )
                    |> Expect.equal
                        ( [ "https://old.reddit.com/api/me.json?raw_json=1"
                          , "https://old.reddit.com/over18?dest=https%3A%2F%2Fold.reddit.com%2Fr%2Fnsfw%2F uh=abc1&over18=yes"
                          , "https://old.reddit.com/r/nsfw/hot/?limit=25"
                          ]
                        , listedPosts
                        )
            )
        , Test.test "after too many requests, no other is made"
            (\_ ->
                openThenAnswer "elm" [ ( 429, "" ), ( 200, about "elm" False ) ]
                    |> Expect.equal ( [ "https://old.reddit.com/r/elm/hot/?limit=25" ], [] )
            )
        , Test.test "why a subreddit is closed"
            (\_ ->
                [ Reddit.Api.closedReason "a" """{"reason": "private", "message": "Forbidden", "error": 403}"""
                , Reddit.Api.closedReason "a" """{"reason": "new", "message": "Forbidden", "error": 403}"""
                , Reddit.Api.closedReason "a" loginPage
                ]
                    |> Expect.equal [ Just "r/a is private.", Just "Reddit doesn't show r/a (new).", Nothing ]
            )
        , Test.test "a request's id comes back from the text Main sends"
            (\_ ->
                let
                    requests : List Reddit.RequestId
                    requests =
                        [ Reddit.PostsRequest 3
                        , Reddit.AboutRequest 4
                        , Reddit.ModhashRequest 5
                        , Reddit.AllowAdultsRequest 15
                        , Reddit.NameRequest 6
                        , Reddit.PictureRequest 7
                        , Reddit.OldRequest 8 Reddit.Messages.ReceivedBox 0
                        , Reddit.OldRequest 9 Reddit.Messages.SentBox 2
                        , Reddit.ChatTokenRequest 10
                        , Reddit.ChatLoginRequest 11
                        , Reddit.SyncRequest 12 Reddit.KeptLogin
                        , Reddit.SyncRequest 13 Reddit.NewLogin
                        , Reddit.OlderRequest 14
                        ]
                in
                List.map
                    (\request -> Reddit.stringToRequestId (String.split "_" (Reddit.requestIdToString request)))
                    requests
                    |> Expect.equal (List.map Just requests)
            )
        , Test.test "old private messages, as conversations with the other named"
            (\_ ->
                case Json.Decode.decodeString Reddit.Messages.decodeMailBox mailBox of
                    Ok box ->
                        SeqDict.fromList (List.map (\each -> ( each.id, each )) box.messages)
                            |> Reddit.Messages.conversations (Just "me")
                            |> List.map
                                (\conversation ->
                                    ( conversation.other, conversation.latest, List.map .from conversation.messages )
                                )
                            |> Expect.equal [ ( "friend", 200, [ "friend", "me" ] ), ( "other", 150, [ "Me" ] ) ]

                    Err error ->
                        Expect.fail (Json.Decode.errorToString error)
            )
        , Test.test "chats and message requests from a sync, then older messages"
            (\_ ->
                case
                    ( Json.Decode.decodeString Reddit.Messages.decodeSync sync
                    , Json.Decode.decodeString Reddit.Messages.decodeHistory history
                    )
                of
                    ( Ok sent, Ok older ) ->
                        let
                            rooms : List ( Reddit.Messages.RoomId, Reddit.Messages.Room )
                            rooms =
                                Reddit.Messages.sortedRooms (Reddit.Messages.mergeSync sent SeqDict.empty)
                        in
                        ( chatTexts rooms
                        , List.map
                            (\( _, room ) -> List.map .text (Reddit.Messages.mergeHistory older room).messages)
                            (List.take 1 rooms)
                        )
                            |> Expect.equal
                                ( [ ( "bo, me", [ "Second https://elm-lang.org", "[picture] cat.png" ], True )
                                  , ( "cy", [], False )
                                  ]
                                , [ [ "Zeroth", "First", "Second https://elm-lang.org", "[picture] cat.png" ] ]
                                )

                    _ ->
                        Expect.fail "not read"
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
