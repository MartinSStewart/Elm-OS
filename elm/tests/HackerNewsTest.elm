module HackerNewsTest exposing (suite)

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Coord exposing (Coord)
import Expect
import HackerNews
import HackerNews.Types
import LargeData
import SeqDict
import Sprite
import Test exposing (Test)
import TestEvent
import Time
import Ui
import UiId exposing (UiId)
import Units
import Wire


{-| Opens the comments of posts "1" to "n", one after another.
-}
openPosts : Int -> HackerNews.Model -> HackerNews.Model
openPosts n model =
    List.range 1 n
        |> List.foldl
            (\i acc ->
                Tuple.first
                    (HackerNews.onClick
                        TestEvent.event
                        (HackerNews.Types.PostButton (HackerNews.Types.PostId (String.fromInt i)))
                        acc
                    )
            )
            model


respond : HackerNews.HttpRequestId -> String -> HackerNews.Model -> HackerNews.Model
respond requestId html model =
    HackerNews.gotHttpRequest
        requestId
        (Ok { status = 200, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string html)) })
        model


postTitles : HackerNews.Model -> List String
postTitles model =
    HackerNews.loadedPosts model.data |> List.map .title


frontPage : String
frontPage =
    "<table><tr class=\"athing submission\" id=\"11\"><td class=\"title\"><span class=\"titleline\"><a href=\"https://a.example\">First</a></span></td></tr>"
        ++ "<tr><td class=\"subtext\"><span class=\"subline\"><a href=\"item?id=11\">1&nbsp;comment</a></span></td></tr>"
        ++ "<tr class=\"athing submission\" id=\"12\"><td class=\"title\"><span class=\"titleline\"><a href=\"https://b.example\">Second</a></span></td></tr>"
        ++ "<tr><td class=\"subtext\"><span class=\"subline\"><a href=\"item?id=12\">16&nbsp;comments</a></span></td></tr>"
        ++ "<tr class=\"athing submission\" id=\"13\"><td class=\"title\"><span class=\"titleline\"><a href=\"https://c.example\">Third</a></span></td></tr>"
        ++ "<tr><td class=\"subtext\"><span class=\"subline\"><a href=\"item?id=13\">discuss</a></span></td></tr></table>"


{-| A post that links to another site, and one with only what a job has.
-}
detailedFrontPage : String
detailedFrontPage =
    "<table><tr class=\"athing submission\" id=\"21\"><td class=\"title\"><span class=\"titleline\"><a href=\"https://a.example/x?y=1&amp;z=2\">An article</a>"
        ++ "<span class=\"sitebit comhead\"> (<a href=\"from?site=a.example\"><span class=\"sitestr\">a.example</span></a>)</span></span></td></tr>"
        ++ "<tr><td class=\"subtext\"><span class=\"subline\"><span class=\"score\" id=\"score_21\">286 points</span> by <a href=\"user?id=ann\">ann</a> <span class=\"age\" title=\"2026-12-21T23:34:20\"><a href=\"item?id=21\">3 hours ago</a></span> | <a href=\"item?id=21\">65&nbsp;comments</a></span></td></tr>"
        ++ "<tr class=\"athing submission\" id=\"22\"><td class=\"title\"><span class=\"titleline\"><a href=\"item?id=22\">Ask HN: Why?</a></span></td></tr>"
        ++ "<tr><td class=\"subtext\"><span class=\"age\" title=\"2026-12-21T23:34:20\"><a href=\"item?id=22\">1 hour ago</a></span></td></tr></table>"


askPage : String
askPage =
    "<table class=\"fatitem\"><tr class=\"athing submission\" id=\"22\"><td class=\"title\"><span class=\"titleline\"><a href=\"item?id=22\">Ask HN: Why?</a></span></td></tr>"
        ++ "<tr><td class=\"subtext\"><span class=\"age\"><a href=\"item?id=22\">1 hour ago</a></span></td></tr>"
        ++ "<tr><td colspan=\"2\"></td><td><div class=\"toptext\">Because.<p><a href=\"https://b.example\">a link</a></div></td></tr></table>"
        ++ commentsPage


commentsPage : String
commentsPage =
    "<table>"
        ++ "<tr class=\"athing comtr\"><td class=\"ind\" indent=\"0\"></td><td><span class=\"comhead\"><a class=\"hnuser\" href=\"user?id=ann\">ann</a> <span class=\"age\" title=\"2026-11-13T02:26:54 1763000000\"><a href=\"item?id=1\">10 hours ago</a></span></span>"
        ++ "<div class=\"comment\"><div class=\"commtext cAE\">faded text</div></div></td></tr>"
        ++ "<tr class=\"athing comtr\"><td class=\"ind\" indent=\"0\"></td><td><span class=\"comhead\"><a class=\"hnuser\" href=\"user?id=bob\">bob</a></span>"
        ++ "<div class=\"comment\"><div class=\"commtext c00\">black text</div></div></td></tr></table>"


suite : Test
suite =
    Test.describe "HackerNews"
        [ Test.test "keeps the comments of the 10 posts opened last"
            (\() ->
                openPosts 12 HackerNews.init
                    |> .comments
                    |> SeqDict.keys
                    |> List.sortBy HackerNews.postIdToString
                    |> Expect.equal
                        (List.map
                            (\int -> String.fromInt int |> HackerNews.Types.PostId)
                            (List.range 3 12)
                            |> List.sortBy HackerNews.postIdToString
                        )
            )
        , Test.test "opening a post again keeps it"
            (\() ->
                openPosts 10 HackerNews.init
                    |> HackerNews.onClick TestEvent.event (HackerNews.Types.PostButton (HackerNews.Types.PostId "1"))
                    |> Tuple.first
                    |> HackerNews.onClick TestEvent.event (HackerNews.Types.PostButton (HackerNews.Types.PostId "11"))
                    |> Tuple.first
                    |> .comments
                    |> SeqDict.member (HackerNews.Types.PostId "1")
                    |> Expect.equal True
            )
        , Test.test "reads the comment counts of the posts"
            (\() ->
                case respond HackerNews.TopPostsRequest frontPage HackerNews.init |> .data of
                    HackerNews.Loaded posts ->
                        List.map (\post -> ( post.title, post.comments )) posts
                            |> Expect.equal [ ( "First", 1 ), ( "Second", 16 ), ( "Third", 0 ) ]

                    _ ->
                        Expect.fail "posts not loaded"
            )
        , Test.test "reads what a post links to and who posted it"
            (\() ->
                case respond HackerNews.TopPostsRequest detailedFrontPage HackerNews.init |> .data of
                    HackerNews.Loaded posts ->
                        posts
                            |> Expect.equal
                                [ { id = HackerNews.Types.PostId "21"
                                  , title = "An article"
                                  , url = Just "https://a.example/x?y=1&z=2"
                                  , site = Just "a.example"
                                  , points = Just 286
                                  , author = Just "ann"
                                  , age = Just "3 hours ago"
                                  , comments = 65
                                  }
                                , { id = HackerNews.Types.PostId "22"
                                  , title = "Ask HN: Why?"
                                  , url = Nothing
                                  , site = Nothing
                                  , points = Nothing
                                  , author = Nothing
                                  , age = Just "1 hour ago"
                                  , comments = 0
                                  }
                                ]

                    _ ->
                        Expect.fail "posts not loaded"
            )
        , Test.test "More posts adds the next page's, without the ones that moved onto it"
            (\() ->
                HackerNews.init
                    |> respond HackerNews.TopPostsRequest frontPage
                    |> HackerNews.onClick TestEvent.event HackerNews.Types.MorePostsButton
                    |> Tuple.first
                    |> respond (HackerNews.MorePostsRequest 2) (frontPage ++ detailedFrontPage)
                    -- An answer nothing asked for.
                    |> respond (HackerNews.MorePostsRequest 3) askPage
                    |> postTitles
                    |> Expect.equal [ "First", "Second", "Third", "An article", "Ask HN: Why?" ]
            )
        , Test.test "keeps the posts when loading them again fails"
            (\() ->
                HackerNews.init
                    |> respond HackerNews.TopPostsRequest frontPage
                    |> HackerNews.onAppOpen TestEvent.event
                    |> Tuple.first
                    |> respond HackerNews.TopPostsRequest "nothing"
                    |> postTitles
                    |> Expect.equal [ "First", "Second", "Third" ]
            )
        , Test.test "reads the text and comments of a post opened from a link, which isn't in the list"
            (\() ->
                HackerNews.init
                    |> HackerNews.onClick TestEvent.event (HackerNews.Types.PostButton (HackerNews.Types.PostId "22"))
                    |> Tuple.first
                    |> respond (HackerNews.GetPostRequest (HackerNews.Types.PostId "22")) askPage
                    |> .comments
                    |> SeqDict.get (HackerNews.Types.PostId "22")
                    |> Maybe.map
                        (\entry ->
                            case entry.state of
                                HackerNews.CommentsLoaded page ->
                                    ( Maybe.map .title page.post, List.map .text page.text, List.length page.comments )

                                HackerNews.CommentsLoading ->
                                    ( Nothing, [], 0 )

                                HackerNews.CommentsLoadFailed _ ->
                                    ( Nothing, [], 0 )
                        )
                    |> Expect.equal (Just ( Just "Ask HN: Why?", [ "Because.\n\n", "a link" ], 2 ))
            )
        , Test.test "tells which post a link in a comment is to"
            (\() ->
                [ "https://news.ycombinator.com/item?id=123"
                , "item?id=123#456"
                , "https://a.example/item?id=123"
                , "https://news.ycombinator.com/newsguidelines.html"
                ]
                    |> List.map (\url -> HackerNews.linkedPost url |> Maybe.map HackerNews.postIdToString)
                    |> Expect.equal [ Just "123", Just "123", Nothing, Nothing ]
            )
        , Test.test "reads a comment's date and how faded it is"
            (\() ->
                let
                    -- The Model in Wire3, a byte to a character. A comment's fields go in
                    -- alphabetical order: ..., content, date, descendants, grey, ...
                    saved : String
                    saved =
                        HackerNews.init
                            |> HackerNews.onClick
                                TestEvent.event
                                (HackerNews.Types.PostButton (HackerNews.Types.PostId "5"))
                            |> Tuple.first
                            |> respond (HackerNews.GetPostRequest (HackerNews.Types.PostId "5")) commentsPage
                            |> HackerNews.w3_encode_Model
                            |> Wire.toBytes
                            |> latin1
                in
                Expect.all
                    [ \_ ->
                        Expect.equal True (String.contains "faded text\u{0001} 2026-11-13 02:26\u{0000}Ø\u{0084}" saved)
                    , \_ -> Expect.equal True (String.contains "black text\u{0000}\u{0000}\u{0000}" saved)
                    ]
                    ()
            )
        , Test.test "Ui.lazy (as tools/wire generates it) draws what building it all again draws"
            (\() ->
                let
                    collapsed =
                        Tuple.first
                            (HackerNews.onClick TestEvent.event (HackerNews.Types.CommentToggle 0) commentsModel)
                in
                draw (HackerNews.view (Ui.lazyCache [ view Ui.noLazyCache commentsModel ]) uiScreen collapsed)
                    |> Expect.equal (draw (view Ui.noLazyCache collapsed))
            )
        , Test.test "a screenshot of an Element with Ui.lazy in it can be saved, and is the same when loaded"
            (\() ->
                let
                    screenshot : Ui.Screenshot
                    screenshot =
                        Ui.elementToScreenshot
                            (Time.millisToPosix 0)
                            (Units.scaleFor (Coord.x screen))
                            Ui.init
                            (view Ui.noLazyCache commentsModel)
                in
                -- (`==` can't compare the Interners: they hold Kvs.)
                Ui.w3_encode_Screenshot screenshot
                    |> Wire.toBytes
                    |> Wire.fromBytes Ui.w3_decode_Screenshot
                    |> Maybe.map (\loaded -> latin1 (Wire.toBytes (Ui.w3_encode_Screenshot loaded)))
                    |> Expect.equal (Just (latin1 (Wire.toBytes (Ui.w3_encode_Screenshot screenshot))))
            )
        , Test.test "hovering the second comment's toggle finds it, with the elements around it"
            (\() ->
                let
                    element =
                        view Ui.noLazyCache commentsModel

                    toggle =
                        UiId.HackerNews (HackerNews.Types.CommentToggle 1)
                in
                case Ui.findInput Ui.init toggle element of
                    Just (Ui.ButtonType { position }) ->
                        Ui.hoverIdOnly Ui.init (Coord.plus (Coord.xy 1 1) position) element
                            |> List.head
                            |> Maybe.map Tuple.first
                            |> Expect.equal (Just toggle)

                    _ ->
                        Expect.fail "no toggle button"
            )
        ]


commentsModel : HackerNews.Model
commentsModel =
    HackerNews.init
        |> HackerNews.onClick TestEvent.event (HackerNews.Types.PostButton (HackerNews.Types.PostId "5"))
        |> Tuple.first
        |> respond (HackerNews.GetPostRequest (HackerNews.Types.PostId "5")) commentsPage


screen : Coord Units.DevicePixels
screen =
    Coord.xy 1920 1080


uiScreen : Coord Units.UiPixels
uiScreen =
    Coord.toUi (Units.scaleFor (Coord.x screen)) screen


view : Ui.LazyCache UiId -> HackerNews.Model -> Ui.Element UiId
view lazyCache model =
    HackerNews.view lazyCache uiScreen model


draw : Ui.Element UiId -> List (Sprite.Triangle Units.DevicePixels)
draw element =
    Ui.view Ui.init (Time.millisToPosix 0) (Units.scaleFor (Coord.x screen)) False Nothing screen element


latin1 : Bytes -> String
latin1 bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, acc ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (String.fromList (List.reverse acc)))

                else
                    Bytes.Decode.map
                        (\b -> Bytes.Decode.Loop ( left - 1, Char.fromCode b :: acc ))
                        Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault ""
