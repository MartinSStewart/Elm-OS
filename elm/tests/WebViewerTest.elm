module WebViewerTest exposing (suite)

import Array
import Bytes.Encode
import Expect
import Image
import LargeData
import Test exposing (Test)
import WebViewer
import WebViewer.Picture


suite : Test
suite =
    Test.describe "WebViewer"
        [ Test.describe "pageText"
            [ Test.test "plain text"
                (\_ -> WebViewer.pageText "hello  world" |> Expect.equal "hello world")
            , Test.test "tags are removed and the spaces between inline tags kept"
                (\_ -> WebViewer.pageText "<p>a <b>bold</b> and <i>it</i>alic</p>" |> Expect.equal "a bold and italic")
            , Test.test "scripts, styles and comments are dropped"
                (\_ ->
                    WebViewer.pageText "<style>p { color: red }</style><script>var a = '<b>';</script><!-- hi --><p>shown</p>"
                        |> Expect.equal "shown"
                )
            , Test.test "character references are decoded"
                (\_ -> WebViewer.pageText "<p>Tom &amp; Jerry &lt;3 &#39;x&#39;</p>" |> Expect.equal "Tom & Jerry <3 'x'")
            , Test.test "paragraphs have a blank line between them"
                (\_ -> WebViewer.pageText "<h1>Title</h1><p>one</p><p>two</p>" |> Expect.equal "Title\n\none\n\ntwo")
            , Test.test "br ends a line and divs start one"
                (\_ -> WebViewer.pageText "<div>a<br>b</div><div>c</div>" |> Expect.equal "a\nb\nc")
            , Test.test "table cells are separated"
                (\_ -> WebViewer.pageText "<table><tr><td>a</td><td>b</td></tr><tr><td>c</td></tr></table>" |> Expect.equal "a b\nc")
            , Test.test "list items get bullets"
                (\_ -> WebViewer.pageText "<ul><li>one</li><li>two</li></ul>" |> Expect.equal "• one\n• two")
            , Test.test "the title in the head is shown, scripts there aren't"
                (\_ ->
                    WebViewer.pageText "<html><head><title>T</title><meta charset=utf-8><script>x()</script></head><body>B</body></html>"
                        |> Expect.equal "T\n\nB"
                )
            , Test.test "line breaks in the source are spaces"
                (\_ -> WebViewer.pageText "<p>one\n   two\tthree</p>" |> Expect.equal "one two three")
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
                (\_ -> loadedPage |> Tuple.second |> List.map nextToString |> Expect.equal [ "fetch 1_0 https://example.com/a.png", "fetch 1_1 https://example.com/b.png" ])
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
                        |> WebViewer.gotHttpRequest (WebViewer.ImageRequest 1 1) (Ok { status = 200, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.unsignedInt8 1)) })
                        |> Tuple.second
                        |> List.map nextToString
                        |> Expect.equal [ "decode 1_1" ]
                )
            , Test.test "a failed fetch fails every place the picture is in"
                (\_ ->
                    loadedPage
                        |> Tuple.first
                        |> WebViewer.gotHttpRequest (WebViewer.ImageRequest 1 0) (Ok { status = 404, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.sequence [])) })
                        |> Tuple.first
                        |> imageStates
                        |> Expect.equal [ "failed", "loading", "failed" ]
                )
            , Test.test "something that isn't a picture doesn't decode"
                (\_ -> WebViewer.Picture.decode (Bytes.Encode.encode (Bytes.Encode.unsignedInt8 1)) |> Result.map .width |> Expect.equal (Err "not a PNG or JPEG"))
            ]
        ]


loadedPage : ( WebViewer.Model, List WebViewer.Next )
loadedPage =
    let
        html =
            "<p>x</p><img src=\"/a.png\"><img src=\"b.png\"><img src=\"a.png\">"
    in
    WebViewer.go "example.com" WebViewer.init
        |> Tuple.first
        |> WebViewer.gotHttpRequest (WebViewer.PageRequest 1) (Ok { status = 200, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string html)) })


picture : WebViewer.Picture
picture =
    { width = 1, height = 1, image = Image.fromPixels { width = 1, height = 1, pixels = Array.fromList [ 0xFF0000FF ] } }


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

        WebViewer.NoPage ->
            []

        WebViewer.Loading _ ->
            []

        WebViewer.Failed _ ->
            []
