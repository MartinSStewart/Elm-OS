module WebViewerTest exposing (suite)

import App
import Array
import Audio
import Bytes.Encode
import Expect
import Image
import LargeData
import Test exposing (Test)
import TestEvent
import Time
import ToneMp3
import WebViewer
import WebViewer.Page
import WebViewer.Picture
import WebViewer.Types


suite : Test
suite =
    Test.describe "WebViewer"
        [ Test.describe "pageText"
            [ Test.test "plain text"
                (\_ -> WebViewer.Page.text "<p>hello  world</p>" |> Expect.equal "hello world")
            , Test.test "tags are removed and the spaces between inline tags kept"
                (\_ -> WebViewer.Page.text "<p>a <b>bold</b> and <i>it</i>alic</p>" |> Expect.equal "a bold and italic")
            , Test.test "scripts, styles and comments are dropped"
                (\_ ->
                    WebViewer.Page.text
                        "<style>p { color: red }</style><script>var a = '<b>';</script><!-- hi --><p>shown</p>"
                        |> Expect.equal "shown"
                )
            , Test.test "character references are decoded"
                (\_ ->
                    WebViewer.Page.text "<p>Tom &amp; Jerry &lt;3 &#39;x&#39;</p>" |> Expect.equal "Tom & Jerry <3 'x'"
                )
            , Test.test "paragraphs have a blank line between them"
                (\_ -> WebViewer.Page.text "<h1>Title</h1><p>one</p><p>two</p>" |> Expect.equal "Title\n\none\n\ntwo")
            , Test.test "br ends a line and divs start one"
                (\_ -> WebViewer.Page.text "<div>a<br>b</div><div>c</div>" |> Expect.equal "a\nb\nc")
            , Test.test "table cells are separated"
                (\_ ->
                    WebViewer.Page.text "<table><tr><td>a</td><td>b</td></tr><tr><td>c</td></tr></table>"
                        |> Expect.equal "a b\nc"
                )
            , Test.test "list items get bullets"
                (\_ -> WebViewer.Page.text "<ul><li>one</li><li>two</li></ul>" |> Expect.equal "• one\n• two")
            , Test.test "the title in the head is shown, scripts there aren't"
                (\_ ->
                    WebViewer.Page.text
                        "<html><head><title>T</title><meta charset=utf-8><script>x()</script></head><body>B</body></html>"
                        |> Expect.equal "T\n\nB"
                )
            , Test.test "an ordered list has numbers, and an item's text is beside its marker"
                (\_ ->
                    WebViewer.Page.text "<ol><li><div>one</div></li><li><p>two</p></li></ol>"
                        |> Expect.equal "1. one\n2. two"
                )
            , Test.test "hidden parts and controls are left out"
                (\_ ->
                    WebViewer.Page.text
                        "<p>a</p><div hidden>b</div><div style=\"display: none\">c</div><button>d</button><p>e</p>"
                        |> Expect.equal "a\n\ne"
                )
            , Test.test "line breaks in the source are spaces"
                (\_ -> WebViewer.Page.text "<p>one\n   two\tthree</p>" |> Expect.equal "one two three")
            ]
        , Test.describe "blocks"
            [ Test.test "links, styles and headings"
                (\_ ->
                    WebViewer.Page.read
                        "https://example.com/a/b"
                        "<h1>T</h1><p>x <a href='c?d=1&amp;e=2#f'>y <b>z</b></a> <a href='#top'>top</a> <code>w</code></p>"
                        |> .blocks
                        |> Expect.equal
                            [ WebViewer.Types.TextBlock
                                { kind = WebViewer.Types.BigHeading, spaceBefore = False, spans = [ plain "T" ] }
                            , WebViewer.Types.TextBlock
                                { kind = WebViewer.Types.Paragraph
                                , spaceBefore = True
                                , spans =
                                    [ plain "x "
                                    , { text = "y "
                                      , style = WebViewer.Types.Plain
                                      , link = Just "https://example.com/a/c?d=1&e=2"
                                      }
                                    , { text = "z"
                                      , style = WebViewer.Types.Bold
                                      , link = Just "https://example.com/a/c?d=1&e=2"
                                      }
                                    , plain " top "
                                    , { text = "w", style = WebViewer.Types.Code, link = Nothing }
                                    ]
                                }
                            ]
                )
            , Test.test "preformatted text keeps its spaces and lines"
                (\_ ->
                    WebViewer.Page.read "https://example.com" "<p>a</p><pre>if x\n  then  y\n</pre>"
                        |> .blocks
                        |> Expect.equal
                            [ WebViewer.Types.TextBlock
                                { kind = WebViewer.Types.Paragraph, spaceBefore = False, spans = [ plain "a" ] }
                            , WebViewer.Types.TextBlock
                                { kind = WebViewer.Types.Preformatted
                                , spaceBefore = True
                                , spans = [ plain "if x\n  then  y" ]
                                }
                            ]
                )
            , Test.test "a text file is shown as it is"
                (\_ ->
                    WebViewer.Page.read "https://example.com/a.txt" "a  b\nc"
                        |> .blocks
                        |> Expect.equal
                            [ WebViewer.Types.TextBlock
                                { kind = WebViewer.Types.Preformatted
                                , spaceBefore = False
                                , spans = [ plain "a  b\nc" ]
                                }
                            ]
                )
            , Test.test "the article is what's in <main>"
                (\_ ->
                    WebViewer.Page.read
                        "https://example.com"
                        "<nav><p>menu</p></nav><main><h1>T</h1><p>x</p></main><footer><p>end</p></footer>"
                        |> .article
                        |> Expect.equal (Just { first = 1, count = 2 })
                )
            , Test.test "a page with several articles has no article of its own"
                (\_ ->
                    WebViewer.Page.read "https://example.com" "<article>a</article><article>b</article>"
                        |> .article
                        |> Expect.equal Nothing
                )
            ]
        , Test.describe "resolveUrl"
            (List.map
                (\( address, expected ) ->
                    Test.test
                        address
                        (\_ ->
                            WebViewer.Page.resolveUrl "https://example.com/a/b/c?q=1#f" address |> Expect.equal expected
                        )
                )
                [ ( "https://other.example/x", "https://other.example/x" )
                , ( "//other.example/x", "https://other.example/x" )
                , ( "/x", "https://example.com/x" )
                , ( "x", "https://example.com/a/b/x" )
                , ( "../x/./y?z=../1", "https://example.com/a/x/y?z=../1" )
                , ( "..", "https://example.com/a/" )
                , ( "?p=2", "https://example.com/a/b/c?p=2" )
                , ( "mailto:a@example.com", "mailto:a@example.com" )
                ]
            )
        , Test.describe "Back and Forward"
            [ Test.test "go through the pages opened, without loading them again"
                (\_ ->
                    openPages 3
                        |> press WebViewer.Types.BackButton
                        |> press WebViewer.Types.BackButton
                        |> press WebViewer.Types.ForwardButton
                        |> (\model -> ( shownUrl model, List.length model.back, List.length model.forward ))
                        |> Expect.equal ( "https://2.example", 1, 1 )
                )
            , Test.test "opening a page after going back forgets the ones ahead"
                (\_ ->
                    openPages 3
                        |> press WebViewer.Types.BackButton
                        |> openPage 9
                        |> (\model -> ( shownUrl model, List.length model.back, List.length model.forward ))
                        |> Expect.equal ( "https://9.example", 2, 0 )
                )
            , Test.test "a page opened long ago is loaded again"
                (\_ ->
                    List.foldl (\_ model -> press WebViewer.Types.BackButton model) (openPages 8) (List.range 1 7)
                        |> (\model ->
                                case model.page of
                                    WebViewer.Loading url ->
                                        url

                                    _ ->
                                        "not loading"
                           )
                        |> Expect.equal "https://1.example"
                )
            , Test.test "a page left while it loads is there when going back to it"
                (\_ ->
                    WebViewer.init
                        |> go "1.example"
                        |> openPage 2
                        |> respond 1 "<p>late</p>"
                        |> press WebViewer.Types.BackButton
                        |> shownUrl
                        |> Expect.equal "https://1.example"
                )
            ]
        , Test.describe "normaliseUrl"
            [ Test.test "adds https://"
                (\_ -> WebViewer.normaliseUrl " example.com/a " |> Expect.equal (Just "https://example.com/a"))
            , Test.test "keeps a scheme"
                (\_ -> WebViewer.normaliseUrl "http://example.com" |> Expect.equal (Just "http://example.com"))
            , Test.test "nothing typed"
                (\_ -> WebViewer.normaliseUrl "  " |> Expect.equal Nothing)
            ]
        , Test.describe "pictures"
            [ Test.test "a picture shown twice is fetched once"
                (\_ ->
                    loadedPage
                        |> Tuple.second
                        |> List.map nextToString
                        |> Expect.equal [ "fetch 1_0 https://example.com/a.png", "fetch 1_1 https://example.com/b.png" ]
                )
            , Test.test "its decoded picture fills every place it is in"
                (\_ ->
                    loadedPage
                        |> Tuple.first
                        |> WebViewer.gotPicture (WebViewer.ImageRequest 1 0) (Ok picture)
                        |> imageStates
                        |> Expect.equal [ "loaded", "loading", "loaded" ]
                )
            , Test.test "a fetched picture is decoded in a worker"
                (\_ ->
                    loadedPage
                        |> Tuple.first
                        |> WebViewer.gotHttpRequest
                            (WebViewer.ImageRequest 1 1)
                            (Ok
                                { status = 200
                                , body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.unsignedInt8 1))
                                }
                            )
                        |> Tuple.second
                        |> List.map nextToString
                        |> Expect.equal [ "decode 1_1" ]
                )
            , Test.test "a failed fetch fails every place the picture is in"
                (\_ ->
                    loadedPage
                        |> Tuple.first
                        |> WebViewer.gotHttpRequest
                            (WebViewer.ImageRequest 1 0)
                            (Ok { status = 404, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.sequence [])) })
                        |> Tuple.first
                        |> imageStates
                        |> Expect.equal [ "failed", "loading", "failed" ]
                )
            , Test.test "something that isn't a picture doesn't decode"
                (\_ ->
                    WebViewer.Picture.decode
                        WebViewer.Picture.maxSize
                        (Bytes.Encode.encode (Bytes.Encode.unsignedInt8 1))
                        |> Result.map .width
                        |> Expect.equal (Err "not a PNG, JPEG or WebP")
                )
            ]
        , Test.describe "sound files"
            [ Test.test "a link to an MP3 file is silent until Play is pressed"
                (\_ -> soundPage |> playingFrom |> Expect.equal [])
            , Test.test "Play plays it from the start"
                (\_ ->
                    soundPage |> pressAt 1000 WebViewer.Types.PlayButton |> playingFrom |> Expect.equal [ ( 1000, 0 ) ]
                )
            , Test.test "paused, it goes on from there"
                (\_ ->
                    soundPage
                        |> pressAt 1000 WebViewer.Types.PlayButton
                        |> pressAt 1250 WebViewer.Types.PlayButton
                        |> pressAt 9000 WebViewer.Types.PlayButton
                        |> playingFrom
                        |> Expect.equal [ ( 9000, 250 ) ]
                )
            , Test.test "after the end, Play starts it again"
                (\_ ->
                    soundPage
                        |> pressAt 1000 WebViewer.Types.PlayButton
                        |> pressAt 5000 WebViewer.Types.PlayButton
                        |> playingFrom
                        |> Expect.equal [ ( 5000, 0 ) ]
                )
            , Test.test "a press on the seek bar goes there and plays on"
                (\_ ->
                    soundPage
                        |> pressAt 1000 WebViewer.Types.PlayButton
                        |> slideAt 1100 0.5
                        |> playingFrom
                        |> Expect.equal [ ( 1100, 500 ) ]
                )
            , Test.test "leaving the page pauses it, and Back finds it where it was"
                (\_ ->
                    soundPage
                        |> pressAt 1000 WebViewer.Types.PlayButton
                        |> WebViewer.go (Just (Time.millisToPosix 1400)) "2.example"
                        |> Tuple.first
                        |> (\left ->
                                ( playingFrom left
                                , left
                                    |> pressAt 7000 WebViewer.Types.BackButton
                                    |> pressAt 8000 WebViewer.Types.PlayButton
                                    |> playingFrom
                                )
                           )
                        |> Expect.equal ( [], [ ( 8000, 400 ) ] )
                )
            , Test.test "the address of a video goes to the Media viewer, and the page stays"
                (\_ ->
                    soundPage
                        |> WebViewer.go Nothing "https://a.example/film.mp4"
                        |> Expect.equal ( soundPage, WebViewer.OpenVideo "https://a.example/film.mp4" )
                )
            , Test.test "closing the app pauses it"
                (\_ ->
                    soundPage
                        |> pressAt 1000 WebViewer.Types.PlayButton
                        |> WebViewer.onAppClose (eventAt 1100)
                        |> Tuple.first
                        |> playingFrom
                        |> Expect.equal []
                )
            ]
        ]


{-| The viewer with an MP3 file open, which is 1 second long.
-}
soundPage : WebViewer.Model
soundPage =
    go "example.com/tone.mp3" WebViewer.init
        |> WebViewer.gotHttpRequest (WebViewer.PageRequest 1) (Ok { status = 200, body = LargeData.set ToneMp3.bytes })
        |> Tuple.first


eventAt : Int -> App.Event WebViewer.Types.UiId
eventAt ms =
    let
        event : App.Event WebViewer.Types.UiId
        event =
            TestEvent.event
    in
    { event | time = Just (Time.millisToPosix ms) }


pressAt : Int -> WebViewer.Types.UiId -> WebViewer.Model -> WebViewer.Model
pressAt ms uiId model =
    WebViewer.onClick (eventAt ms) uiId model |> Tuple.first


slideAt : Int -> Float -> WebViewer.Model -> WebViewer.Model
slideAt ms level model =
    WebViewer.onSlide (eventAt ms) WebViewer.Types.SeekBar level model |> Tuple.first


{-| When what is playing started, and from how far into it, in ms.
-}
playingFrom : WebViewer.Model -> List ( Int, Int )
playingFrom model =
    TestEvent.soundOf WebViewer.audio model
        |> Audio.voices
        |> Tuple.first
        |> List.map (\voice -> ( round voice.startTime, round voice.startAt ))


loadedPage : ( WebViewer.Model, List WebViewer.Next )
loadedPage =
    let
        html =
            "<p>x</p><img src=\"/a.png\"><img src=\"b.png\"><img src=\"a.png\">"
    in
    go "example.com" WebViewer.init
        |> WebViewer.gotHttpRequest
            (WebViewer.PageRequest 1)
            (Ok { status = 200, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string html)) })


plain : String -> WebViewer.Types.Span
plain text =
    { text = text, style = WebViewer.Types.Plain, link = Nothing }


go : String -> WebViewer.Model -> WebViewer.Model
go address model =
    WebViewer.go Nothing address model |> Tuple.first


press : WebViewer.Types.UiId -> WebViewer.Model -> WebViewer.Model
press uiId model =
    WebViewer.onClick TestEvent.event uiId model |> Tuple.first


respond : Int -> String -> WebViewer.Model -> WebViewer.Model
respond number html model =
    WebViewer.gotHttpRequest
        (WebViewer.PageRequest number)
        (Ok { status = 200, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string html)) })
        model
        |> Tuple.first


{-| Opens <https://n.example>, which answers.
-}
openPage : Int -> WebViewer.Model -> WebViewer.Model
openPage n model =
    let
        loading : WebViewer.Model
        loading =
            go (String.fromInt n ++ ".example") model
    in
    respond loading.requestCount "<p>x</p>" loading


openPages : Int -> WebViewer.Model
openPages count =
    List.foldl openPage WebViewer.init (List.range 1 count)


{-| The address of the page shown, if it is loaded.
-}
shownUrl : WebViewer.Model -> String
shownUrl model =
    case model.page of
        WebViewer.Loaded page ->
            page.url

        _ ->
            "not loaded"


picture : WebViewer.Picture
picture =
    { width = 1, height = 1, image = Image.fromPixels (Image.fromArray 1 1 (Array.fromList [ 0xFF0000FF ])) }


nextToString : WebViewer.Next -> String
nextToString next =
    case next of
        WebViewer.Fetch request url ->
            "fetch " ++ WebViewer.requestIdToString request ++ " " ++ url

        WebViewer.Decode request _ ->
            "decode " ++ WebViewer.requestIdToString request


imageStates : WebViewer.Model -> List String
imageStates model =
    case model.page of
        WebViewer.Loaded page ->
            Array.toList page.images
                |> List.map
                    (\image ->
                        case image.state of
                            WebViewer.ImageLoading ->
                                "loading"

                            WebViewer.ImageLoaded _ ->
                                "loaded"

                            WebViewer.ImageFailed _ ->
                                "failed"
                    )

        WebViewer.SoundPage _ ->
            []

        WebViewer.NoPage ->
            []

        WebViewer.Loading _ ->
            []

        WebViewer.Failed _ ->
            []

        WebViewer.Forgotten _ ->
            []
