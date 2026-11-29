module Bench exposing (main)

{-| Times the Hacker News app's slow steps on a saved page (Fixture.elm, made by
`make bench` from elm/bench/fixtures), natively with eco: `make bench`.

Each step runs a few times and the fastest run is printed, in milliseconds.

-}

import Bounds
import Bytes exposing (Bytes)
import Bytes.Encode as BE
import Coord
import Effect
import Fixture
import HackerNews
import HackerNews.Types
import HtmlParser
import Keyboard
import ScreenshotViewer
import ScreenshotViewer.Types
import Sprite
import Task exposing (Task)
import TextInputMultiline
import Time
import Ui
import UiId
import Units
import WebViewer
import Wire


runs : Int
runs =
    3


{-| How long `f ()` takes, the fastest of `runs` runs, and its result.
-}
timed : String -> (() -> a) -> Task Never a
timed name f =
    let
        once : () -> Task Never ( Int, a )
        once () =
            Time.now
                |> Task.andThen
                    (\t0 ->
                        let
                            result : a
                            result =
                                f ()
                        in
                        Time.now |> Task.map (\t1 -> ( Time.posixToMillis t1 - Time.posixToMillis t0, result ))
                    )

        loop : Int -> Int -> Task Never a
        loop left best =
            once ()
                |> Task.andThen
                    (\( ms, result ) ->
                        if left <= 1 then
                            let
                                _ =
                                    Debug.log name (String.fromInt (min best ms) ++ " ms")
                            in
                            Task.succeed result

                        else
                            loop (left - 1) (min best ms)
                    )
    in
    loop runs 1000000000


toBytes : String -> Bytes
toBytes text =
    BE.encode (BE.string text)


response : String -> Result Effect.HttpError { status : Int, body : Bytes }
response text =
    Ok { status = 200, body = toBytes text }


steps : Task Never ()
steps =
    let
        itemBody : Bytes
        itemBody =
            toBytes Fixture.item

        _ =
            Debug.log "item page" (String.fromInt (Bytes.width itemBody) ++ " bytes")

        withTop : HackerNews.Model
        withTop =
            HackerNews.gotHttpRequest HackerNews.TopPostsRequest (response Fixture.top) HackerNews.init
                |> HackerNews.onClick (HackerNews.Types.PostButton (HackerNews.Types.PostId Fixture.itemId))
                |> Tuple.first
    in
    case HackerNews.stringToHttpRequestId [ "GetPostRequest", Fixture.itemId ] of
        Nothing ->
            Task.succeed ()

        Just itemRequest ->
            timed "bodyToString" (\() -> Effect.bodyToString itemBody |> Maybe.map String.length)
                |> Task.andThen (\_ -> timed "HtmlParser.parse" (\() -> HtmlParser.parse Fixture.item))
                |> Task.andThen (\nodes -> timed "  find every tr (HtmlParser.findAll)" (\() -> HtmlParser.findAll (\_ -> True) nodes |> List.length))
                |> Task.andThen
                    (\_ ->
                        timed "parse comments (gotHttpRequest)"
                            (\() -> HackerNews.gotHttpRequest itemRequest (Ok { status = 200, body = itemBody }) withTop)
                    )
                |> Task.andThen
                    (\loaded ->
                        let
                            open : HackerNews.Model
                            open =
                                { loaded | isOpen = True }
                        in
                        timed "snapshot of HackerNews.Model" (\() -> Wire.toBytes (HackerNews.w3_encode_Model open) |> Bytes.width)
                            |> Task.andThen (\_ -> timed "lay out 100,000 characters (Sprite.textSize)" (\() -> Sprite.textSize Sprite.Small (Sprite.Sans Sprite.Regular) (String.slice 1000000 1100000 Fixture.item)))
                            |> Task.andThen (\_ -> frame (Coord.xy 1280 800) open)
                            |> Task.andThen (\_ -> frame (Coord.xy 2560 1600) open)
                            |> Task.andThen (\_ -> screenshotViewer 1 open)
                            |> Task.andThen (\_ -> screenshotViewer 5 open)
                    )
                |> Task.andThen (\_ -> webViewer "front page" Fixture.top)
                |> Task.andThen (\_ -> webViewer "item page" Fixture.item)
                |> Task.andThen (\_ -> codeEditor (String.left 300000 Fixture.item))
                |> Task.andThen (\_ -> keptPage "100,000 characters of prose" Fixture.prose)
                |> Task.andThen (\_ -> keptPage "1,000,000 characters of prose" (String.repeat 10 Fixture.prose))


{-| One frame of the comments page on a screen this big (device pixels), at its UI scale:
1280 x 800 is 1x, 2560 x 1600 is 2x (the same 1280 x 800 UI pixels).
-}
frame : Coord.Coord Units.DevicePixels -> HackerNews.Model -> Task Never ()
frame screen model =
    let
        scale =
            Units.scaleFor (Coord.x screen)

        element () =
            HackerNews.view Ui.noLazyCache (Coord.toUi scale screen) model

        -- The next frame's, with the `Ui.lazy` elements of this one.
        elementAgain lastFrame () =
            HackerNews.view (Ui.lazyCache [ lastFrame ]) (Coord.toUi scale screen) model

        named label =
            String.fromInt (Units.scaleInt scale) ++ "x " ++ label
    in
    timed (named "view (build the Element)") (\() -> element ())
        |> Task.andThen (\ui -> timed (named "view again, nothing changed (Ui.lazy)") (elementAgain ui) |> Task.map (\_ -> ui))
        |> Task.andThen
            (\ui ->
                let
                    collapsed : HackerNews.Model
                    collapsed =
                        HackerNews.onClick (HackerNews.Types.CommentToggle 0) model |> Tuple.first
                in
                let
                    _ =
                        Debug.log (named "after collapsing, Ui.lazy draws the same triangles")
                            (Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen (HackerNews.view (Ui.lazyCache [ ui ]) (Coord.toUi scale screen) collapsed)
                                == Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen (HackerNews.view Ui.noLazyCache (Coord.toUi scale screen) collapsed)
                            )
                in
                timed (named "view after collapsing the first comment (Ui.lazy)")
                    (\() -> HackerNews.view (Ui.lazyCache [ ui ]) (Coord.toUi scale screen) collapsed)
                    |> Task.map (\_ -> ui)
            )
        |> Task.andThen (\ui -> timed (named "Ui.hover") (\() -> Ui.hover Ui.init (Coord.xy 400 300) ui |> List.length) |> Task.map (\_ -> ui))
        |> Task.andThen (\ui -> timed (named "Ui.view (triangles) x100") (\() -> List.range 1 100 |> List.map (\i -> Ui.view Ui.init (Time.millisToPosix i) scale False Nothing screen ui |> List.length)) |> Task.map (\_ -> ui))
        |> Task.andThen (\ui -> timed (named "Ui.view (triangles)") (\() -> Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen ui))
        |> Task.andThen
            (\triangles ->
                let
                    _ =
                        Debug.log "triangles" (List.length triangles)

                    _ =
                        Debug.log "triangles checksum" (Debug.toString triangles |> String.foldl (\c h -> modBy 1000000007 (h * 31 + Char.toCode c)) 7)
                in
                timed (named "encode Render") (\() -> Effect.message [ Effect.Render (\() -> [ { display = 0, triangles = triangles } ]) ] |> Bytes.width)
            )
        |> Task.andThen
            (\bytes ->
                let
                    _ =
                        Debug.log "render bytes" bytes
                in
                timed (named "whole frame") (\() -> Effect.message [ Effect.Render (\() -> [ { display = 0, triangles = Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen (element ()) } ]) ] |> Bytes.width)
            )
        |> Task.andThen
            (\_ ->
                let
                    first =
                        element ()

                    _ =
                        Debug.log (named "Ui.lazy draws the same triangles")
                            (Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen (elementAgain first ()) == Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen first)
                in
                timed (named "whole frame, nothing changed (Ui.lazy) x100")
                    (\() ->
                        List.range 1 100
                            |> List.map
                                (\i ->
                                    let
                                        ui =
                                            elementAgain first ()
                                    in
                                    ( Ui.hover Ui.init (Coord.xy 400 (300 + i)) ui |> List.length
                                    , Ui.lazyCache [ ui ]
                                    , Effect.message [ Effect.Render (\() -> [ { display = 0, triangles = Ui.view Ui.init (Time.millisToPosix i) scale False Nothing screen ui } ]) ] |> Bytes.width
                                    )
                                )
                    )
                    |> Task.andThen (\_ -> Task.succeed ())
                    |> Task.andThen
                        (\_ ->
                            timed (named "whole frame, nothing changed (Ui.lazy)")
                                (\() ->
                                    let
                                        ui =
                                            elementAgain first ()
                                    in
                                    ( Ui.hover Ui.init (Coord.xy 400 300) ui |> List.length
                                    , Ui.lazyCache [ ui ]
                                    , Effect.message [ Effect.Render (\() -> [ { display = 0, triangles = Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen ui } ]) ] |> Bytes.width
                                    )
                                )
                        )
            )
        |> Task.map (\_ -> ())


{-| One frame of the screenshot viewer, at 1x, holding this many screenshots of the comments
page, the first one picked and fitted.
-}
screenshotViewer : Int -> HackerNews.Model -> Task Never ()
screenshotViewer count model =
    let
        scale =
            Units.scaleFor (Coord.x screen)

        screen =
            Coord.xy 1280 800

        window =
            Coord.xy 1000 700

        shot =
            Ui.elementToScreenshot (Time.millisToPosix 0) scale Ui.init (HackerNews.view Ui.noLazyCache (Coord.toUi scale screen) model)

        shots =
            List.repeat count shot

        viewer =
            ScreenshotViewer.init
                |> ScreenshotViewer.onClick scale (ScreenshotViewer.areaSize window) shots (ScreenshotViewer.Types.Preview 0)

        element () =
            ScreenshotViewer.view scale window shots viewer

        named label =
            String.fromInt count ++ " screenshots: " ++ label
    in
    timed (named "Ui.screenshotView of one (draw it again)") (\() -> Ui.screenshotView shot |> List.length)
        |> Task.andThen
            (\n ->
                let
                    _ =
                        Debug.log "triangles in one screenshot" n
                in
                timed (named "  + scale, clip and sample it (Sprite)")
                    (\() ->
                        Ui.screenshotView shot
                            |> Sprite.scaleAndMove 0.5 ( 0, 0 )
                            |> Sprite.clipTo { left = 0, top = 0, right = 800, bottom = 600 }
                            |> Sprite.sampled Sprite.Linear
                            |> List.length
                    )
            )
        |> Task.andThen (\_ -> timed (named "ScreenshotViewer.view (build the Element)") (\() -> element ()))
        |> Task.andThen (\ui -> timed (named "Ui.hover") (\() -> Ui.hover Ui.init (Coord.xy 400 300) ui |> List.length) |> Task.map (\_ -> ui))
        |> Task.andThen (\ui -> timed (named "Ui.view (triangles) x100") (\() -> List.range 1 100 |> List.map (\i -> Ui.view Ui.init (Time.millisToPosix i) scale False Nothing screen ui |> List.length)) |> Task.map (\_ -> ui))
        |> Task.andThen (\ui -> timed (named "Ui.view (triangles)") (\() -> Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen ui))
        |> Task.andThen
            (\triangles ->
                let
                    _ =
                        Debug.log (named "triangles drawn") (List.length triangles)
                in
                timed (named "encode Render") (\() -> Effect.message [ Effect.Render (\() -> [ { display = 0, triangles = triangles } ]) ] |> Bytes.width)
            )
        |> Task.andThen
            (\_ ->
                timed (named "whole frame")
                    (\() ->
                        let
                            ui =
                                element ()
                        in
                        ( Ui.hover Ui.init (Coord.xy 400 300) ui |> List.length
                        , Effect.message [ Effect.Render (\() -> [ { display = 0, triangles = Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen ui } ]) ] |> Bytes.width
                        )
                    )
            )
        |> Task.map (\_ -> ())


{-| One frame of the web viewer showing a page's raw HTML (its HTML mode), at 1x.
-}
webViewer : String -> String -> Task Never ()
webViewer name html =
    let
        scale =
            Units.scaleFor (Coord.x screen)

        screen =
            Coord.xy 1280 800

        window =
            Coord.xy 900 700

        model : WebViewer.Model
        model =
            { isOpen = True
            , mode = WebViewer.HtmlMode
            , page = WebViewer.Loaded { url = "https://example.com", status = 200, html = html, text = "" }
            , requestCount = 1
            }

        element () =
            WebViewer.view Ui.noLazyCache window model

        named label =
            "web viewer, " ++ name ++ " (" ++ String.fromInt (String.length html) ++ " chars): " ++ label
    in
    timed (named "view (build the Element)") (\() -> element ())
        |> Task.andThen (\ui -> timed (named "Ui.hover") (\() -> Ui.hover Ui.init (Coord.xy 400 300) ui |> List.length) |> Task.map (\_ -> ui))
        |> Task.andThen (\ui -> timed (named "Ui.view (triangles)") (\() -> Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen ui))
        |> Task.andThen
            (\triangles ->
                let
                    _ =
                        Debug.log (named "triangles, checksum") ( List.length triangles, Debug.toString triangles |> String.foldl (\c h -> modBy 1000000007 (h * 31 + Char.toCode c)) 7 )
                in
                timed (named "whole frame")
                    (\() ->
                        let
                            ui =
                                element ()
                        in
                        ( Ui.hover Ui.init (Coord.xy 400 300) ui |> List.length
                        , Effect.message [ Effect.Render (\() -> [ { display = 0, triangles = Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen ui } ]) ] |> Bytes.width
                        )
                    )
            )
        |> Task.map (\_ -> ())


main : Program () () ()
main =
    Platform.worker
        { init = \() -> ( (), Task.perform identity steps )
        , update = \() () -> ( (), Cmd.none )
        , subscriptions = \() -> Sub.none
        }


{-| The code editor (TextInputMultiline, in the pixel font, so long lines wrap) holding
`text`, with the cursor half way down it: a frame, and the work of a key that moves the
cursor down a row.
-}
codeEditor : String -> Task Never ()
codeEditor text =
    let
        scale =
            Units.scaleFor (Coord.x screen)

        screen =
            Coord.xy 1280 800

        style : TextInputMultiline.Style
        style =
            { font = Sprite.Mono
            , fontSize = Sprite.Small
            , width = Units.ui 900
            , lines = 40
            , syntax = TextInputMultiline.PlainText
            , highlights = []
            }

        model : TextInputMultiline.Model
        model =
            TextInputMultiline.withText text
                |> TextInputMultiline.select style (String.length text // 2) (String.length text // 2)

        named label =
            "code editor (" ++ String.fromInt (String.length text) ++ " chars, " ++ String.fromInt (List.length (String.lines text)) ++ " lines): " ++ label
    in
    timed (named "view (triangles)")
        (\() -> TextInputMultiline.view scale (Bounds.fromTopLeftAndSize Coord.origin (Coord.xy 1280 800)) style (Coord.xy 10 10) True model |> List.length)
        |> Task.andThen (\_ -> timed (named "ArrowDown") (\() -> TextInputMultiline.keyMsg style False False Keyboard.ArrowDown model |> Tuple.first |> .scroll))
        |> Task.map (\_ -> ())


{-| The web viewer showing `text` as its page (word wrapped in a viewport), drawn 20 frames
in a row as Main draws them, each from the last one's lazy cache (after a first frame,
which wraps it all): while nothing changes, while the window gets 1 pixel narrower each
frame, and while a character is typed in the middle each frame.
-}
keptPage : String -> String -> Task Never ()
keptPage name text =
    let
        screen =
            Coord.xy 1280 800

        scale =
            Units.scaleFor (Coord.x screen)

        model : String -> WebViewer.Model
        model pageText =
            { isOpen = True
            , mode = WebViewer.TextMode
            , page = WebViewer.Loaded { url = "https://example.com", status = 200, html = "", text = pageText }
            , requestCount = 1
            }

        -- A frame with this window width and page text, after the frame before: the lazy
        -- cache for the next, and how many triangles have been drawn.
        draw : ( Ui.LazyCache UiId.UiId, Int ) -> ( Int, String ) -> ( Ui.LazyCache UiId.UiId, Int )
        draw ( lazyCache, triangles ) ( width, pageText ) =
            let
                ui =
                    WebViewer.view lazyCache (Coord.xy width 800) (model pageText)
            in
            ( Ui.lazyCache [ ui ], triangles + List.length (Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing screen ui) )

        -- Frames 1 to 20, frame i's window width and page text given by `frameAt i`.
        scenario : String -> (Int -> ( Int, String )) -> Task Never Int
        scenario label frameAt =
            let
                first =
                    draw ( Ui.noLazyCache, 0 ) (frameAt 0)
            in
            timed
                ("web viewer, " ++ name ++ ": 20 frames " ++ label)
                (\() -> List.foldl (\i drawn -> draw drawn (frameAt i)) first (List.range 1 20) |> Tuple.second)

        typed : Int -> String
        typed count =
            String.left (String.length text // 2) text ++ String.repeat count "x" ++ String.dropLeft (String.length text // 2) text
    in
    scenario "while nothing changes" (\_ -> ( 1000, text ))
        |> Task.andThen (\_ -> scenario "while it gets narrower" (\i -> ( 1000 - i, text )))
        |> Task.andThen (\_ -> scenario "while typing in the middle" (\i -> ( 1000, typed i )))
        |> Task.map (\_ -> ())
