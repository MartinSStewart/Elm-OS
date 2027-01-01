module MediaViewerTest exposing (suite)

import App
import Array
import Bytes.Decode
import Bytes.Encode
import ClipMp4
import Color
import Coord
import Expect
import Image
import ImageCache exposing (ImageCache)
import Keyboard
import LargeData exposing (LargeData)
import MediaViewer
import MediaViewer.Types
import MediaViewer.Videos
import PictureInfo
import Quantity
import Sprite
import Test exposing (Test)
import TestEvent
import Time
import Ui
import Units
import VideoFile
import WebViewer.Picture


{-| Screenshots of a word each, newest first. A function, so that each test makes its own: a test that
takes a snapshot drops the large data made before it.
-}
screenshots : () -> List MediaViewer.Item
screenshots () =
    List.map
        (\word ->
            MediaViewer.Recording
                (LargeData.set (Ui.startRecording (Time.millisToPosix 0) scale Ui.init (Ui.text word)))
        )
        [ "three", "two", "one" ]


{-| A recording 2 seconds long: a word, then another.
-}
recording : () -> List MediaViewer.Item
recording () =
    [ Ui.startRecording (Time.millisToPosix 0) scale Ui.init (Ui.text "first")
        |> Ui.addFrame (Time.millisToPosix 1000) scale Ui.init (Ui.text "second, longer")
        |> Ui.stopRecording (Time.millisToPosix 2000)
        |> LargeData.set
        |> MediaViewer.Recording
    ]


scale : Units.UiScale
scale =
    Units.scaleFor (Quantity.unsafe 1000)


click : MediaViewer.Types.UiId -> MediaViewer.Model -> ( MediaViewer.Model, MediaViewer.OutMsg )
click id model =
    MediaViewer.onClick scale (screenshots ()) TestEvent.event id model


suite : Test
suite =
    Test.describe "MediaViewer"
        [ Test.test "Delete asks first, then deletes and shows the next one, or the last one left"
            (\_ ->
                let
                    delete index =
                        click (MediaViewer.Types.Preview index) MediaViewer.init
                            |> Tuple.first
                            |> click MediaViewer.Types.DeleteButton
                            |> (\( asked, outMsg ) -> ( outMsg, click MediaViewer.Types.DeleteButton asked ))
                            |> Tuple.mapSecond (Tuple.mapFirst .selected)
                in
                Expect.equal
                    [ ( MediaViewer.NoOutMsg, ( Just 0, MediaViewer.DeleteItem 0 ) )
                    , ( MediaViewer.NoOutMsg, ( Just 1, MediaViewer.DeleteItem 2 ) )
                    ]
                    [ delete 0, delete 2 ]
            )
        , Test.test
            "opens on the newest, and the arrow keys go through the list and the texture atlas after it, no further than its ends"
            (\_ ->
                let
                    press key ( model, _ ) =
                        MediaViewer.onKey scale (screenshots ()) TestEvent.event { key = key, repeat = False } model

                    opened =
                        MediaViewer.onAppOpen scale (screenshots ()) TestEvent.event MediaViewer.init
                in
                [ opened
                , opened |> press Keyboard.ArrowUp
                , opened |> press Keyboard.ArrowDown
                , opened |> press Keyboard.End
                , opened |> press Keyboard.End |> press Keyboard.ArrowDown
                ]
                    |> List.map (\( model, _ ) -> model.selected)
                    |> Expect.equal [ Just 0, Just 0, Just 1, Just 3, Just 3 ]
            )
        , Test.test "two fingers move the picture both ways, and some of it stays in sight"
            (\_ ->
                let
                    ( opened, _ ) =
                        MediaViewer.onAppOpen scale (screenshots ()) TestEvent.event MediaViewer.init

                    move by =
                        (MediaViewer.scrolledBy Coord.origin by 1 opened).offset

                    kept =
                        MediaViewer.scrolledBy Coord.origin ( 1.0e6, 1.0e6 ) 1 opened
                            |> MediaViewer.keepInSight scale TestEvent.event.size (screenshots ())
                in
                ( move ( 5, 7 ), Tuple.mapBoth (\x -> x > -1.0e5) (\y -> y > -1.0e5) kept.offset )
                    |> Expect.equal ( Tuple.mapBoth (\x -> x - 5) (\y -> y - 7) opened.offset, ( True, True ) )
            )
        , Test.test "with no screenshots it opens on the texture atlas, which Delete leaves alone"
            (\_ ->
                let
                    opened =
                        MediaViewer.onAppOpen scale [] TestEvent.event MediaViewer.init |> Tuple.first

                    press ( model, _ ) =
                        MediaViewer.onKey scale [] TestEvent.event { key = Keyboard.Delete, repeat = False } model
                in
                ( opened, MediaViewer.NoOutMsg )
                    |> press
                    |> press
                    |> Expect.equal ( { opened | selected = Just 0 }, MediaViewer.NoOutMsg )
            )
        , Test.test "a click on something else in between takes the first press of Delete back"
            (\_ ->
                click (MediaViewer.Types.Preview 0) MediaViewer.init
                    |> Tuple.first
                    |> click MediaViewer.Types.DeleteButton
                    |> Tuple.first
                    |> click MediaViewer.Types.ZoomInButton
                    |> Tuple.first
                    |> click MediaViewer.Types.DeleteButton
                    |> Tuple.second
                    |> Expect.equal MediaViewer.NoOutMsg
            )
        , Test.test "a recording plays from where it is, and stops at its end"
            (\_ ->
                let
                    recordings =
                        recording ()

                    event =
                        TestEvent.event

                    playing =
                        MediaViewer.onAppOpen scale recordings event MediaViewer.init
                            |> Tuple.first
                            |> MediaViewer.onClick scale recordings (at 5000) MediaViewer.Types.PlayButton
                            |> Tuple.first

                    ended =
                        MediaViewer.onFrame (Just (Time.millisToPosix 7500)) recordings playing
                in
                ( (MediaViewer.onFrame (Just (Time.millisToPosix 6000)) recordings playing).playingSince /= Nothing
                , ( ended.playingSince, ended.position )
                )
                    |> Expect.equal ( True, ( Nothing, 2000 ) )
            )
        , Test.test "the seek bar halfway goes halfway into the recording"
            (\_ ->
                let
                    recordings =
                        recording ()
                in
                MediaViewer.onAppOpen scale recordings TestEvent.event MediaViewer.init
                    |> Tuple.first
                    |> MediaViewer.onSlide recordings TestEvent.event MediaViewer.Types.SeekBar 0.5
                    |> Tuple.first
                    |> .position
                    |> Expect.equal 1000
            )
        , Test.test "a video goes on from where it was left, also after another picture was shown"
            (\_ ->
                withVideo
                    (\video ->
                        let
                            items : List MediaViewer.Item
                            items =
                                video :: screenshots ()

                            press : Int -> MediaViewer.Types.UiId -> MediaViewer.Model -> MediaViewer.Model
                            press ms id model =
                                MediaViewer.onClick scale items (at ms) id model |> Tuple.first

                            left : MediaViewer.Model
                            left =
                                MediaViewer.onAppOpen scale items (at 1000) MediaViewer.init
                                    |> Tuple.first
                                    |> press 1000 MediaViewer.Types.PlayButton
                                    |> press 1400 (MediaViewer.Types.Preview 1)
                        in
                        ( ( left.position, left.playingSince )
                        , (press 9000 (MediaViewer.Types.Preview 0) left).position
                        )
                            |> Expect.equal ( ( 0, Nothing ), 400 )
                    )
            )
        , Test.test "adding a video downloads it once, and it is shown when it comes"
            (\_ ->
                withVideo
                    (\video ->
                        let
                            asked :
                                List MediaViewer.Item
                                -> String
                                -> MediaViewer.Model
                                -> ( MediaViewer.Model, MediaViewer.OutMsg )
                            asked =
                                MediaViewer.openVideo scale (Coord.xy 1000 800) Nothing

                            items : List MediaViewer.Item
                            items =
                                screenshots ()

                            ( waiting, first ) =
                                MediaViewer.onAppOpen scale items TestEvent.event MediaViewer.init
                                    |> Tuple.first
                                    |> asked items clipUrl

                            shown : MediaViewer.Model
                            shown =
                                MediaViewer.itemAdded
                                    { isOpen = True, scale = scale, window = Coord.xy 1000 800 }
                                    (video :: items)
                                    waiting
                        in
                        Expect.equal
                            [ ( ( True, Just 0 ), MediaViewer.Download 1 clipUrl )
                            , ( ( True, Just 0 ), MediaViewer.NoOutMsg )
                            , ( ( False, Just 0 ), MediaViewer.NoOutMsg )
                            , ( ( False, Just 0 ), MediaViewer.NoOutMsg )
                            ]
                            ([ ( waiting, first )
                             , asked items clipUrl waiting
                             , ( shown, MediaViewer.NoOutMsg )
                             , asked (video :: items) clipUrl shown
                             ]
                                |> List.map (Tuple.mapFirst (\model -> ( model.videos.isOpen, model.selected )))
                            )
                    )
            )
        , Test.test "a picture that fits still does when the window gets smaller, but not one that was zoomed"
            (\_ ->
                let
                    items : List MediaViewer.Item
                    items =
                        recording ()

                    fitted : MediaViewer.Model
                    fitted =
                        MediaViewer.onAppOpen scale items TestEvent.event MediaViewer.init |> Tuple.first

                    zoomed : MediaViewer.Model
                    zoomed =
                        MediaViewer.onClick scale items TestEvent.event MediaViewer.Types.ZoomInButton fitted
                            |> Tuple.first

                    smaller : MediaViewer.Model -> Bool
                    smaller model =
                        (MediaViewer.refit scale (Coord.xy 400 300) items model).zoom < model.zoom
                in
                Expect.equal ( True, False ) ( smaller fitted, smaller zoomed )
            )
        , Test.test
            "at 100% a screenshot is sampled as it was drawn, and what was enlarged on the screen stays in blocks"
            (\_ ->
                let
                    letter : List (Sprite.Triangle Units.DevicePixels)
                    letter =
                        Sprite.atlasRectangle Color.white Coord.origin (Coord.xy 8 8) ( 0, 0 )

                    gameBoyScreen : List (Sprite.Triangle Units.DevicePixels)
                    gameBoyScreen =
                        Sprite.scaleAndMove 6 ( 0, 0 ) letter

                    smooth : List (Sprite.Triangle Units.DevicePixels)
                    smooth =
                        Sprite.sampled Sprite.Linear letter

                    byNearestPixel : List (Sprite.Triangle Units.DevicePixels) -> List Float -> List Bool
                    byNearestPixel triangles =
                        List.map
                            (\zoom -> Sprite.sampledForZoom zoom triangles == Sprite.sampled Sprite.Nearest triangles)
                in
                [ byNearestPixel letter [ 0.5, 1, 1.25, 2 ]
                , byNearestPixel gameBoyScreen [ 0.25, 0.5, 1, 1.25 ]
                , byNearestPixel smooth [ 1, 2 ]
                ]
                    |> Expect.equal
                        [ [ False, True, False, True ]
                        , [ False, True, True, True ]
                        , [ False, True ]
                        ]
            )
        , Test.test "only the pictures in sight are read from their files, however long the list is"
            (\_ ->
                let
                    viewer : MediaViewer.Model
                    viewer =
                        MediaViewer.init

                    items : List MediaViewer.Item
                    items =
                        List.repeat 20 (saved (LargeData.set (picture 1 64 32)))
                            ++ List.repeat 3 (saved (unreadable ()))
                in
                MediaViewer.view
                    Ui.noLazyCache
                    Nothing
                    scale
                    Nothing
                    (Coord.xy 900 600)
                    items
                    { viewer | selected = Just 0 }
                    |> Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing (Coord.xy 900 600)
                    |> List.isEmpty
                    |> Expect.equal False
            )
        , Test.test "a small picture fills the middle of its area, also in a screenshot"
            (\_ ->
                let
                    shown : Ui.Element ()
                    shown =
                        Ui.picture { size = Coord.xy 160 100, picture = LargeData.set (picture 1 64 32) }

                    drawn : Ui.Element () -> List (Sprite.Triangle Units.DevicePixels)
                    drawn =
                        Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing (Coord.xy 900 600)
                in
                Expect.all
                    [ \_ -> Expect.equal (Coord.xy 160 100) (Ui.size shown)
                    , \_ ->
                        Ui.inFront
                            [ ( Coord.xy 0 10
                              , Ui.image
                                    { size = Coord.xy 160 80
                                    , scale = 2.5
                                    , image = (picture 1 64 32).image
                                    , sampling = Sprite.Nearest
                                    }
                              )
                            ]
                            |> drawn
                            |> Expect.equal (drawn shown)
                    , \_ ->
                        Ui.screenshotView (Ui.elementToScreenshot (Time.millisToPosix 0) scale Ui.init shown)
                            |> Expect.equal (drawn shown)
                    ]
                    ()
            )
        , Test.test "a picture is laid out by the size kept beside it, without being read, and only ever shrunk"
            (\_ ->
                List.map
                    (\box -> Ui.size (Ui.shrunkPicture box { width = 64, height = 32, picture = unreadable () }))
                    [ ( 200, 200 ), ( 32, 200 ), ( 200, 8 ) ]
                    |> Expect.equal [ Coord.xy 64 32, Coord.xy 32 16, Coord.xy 16 8 ]
            )
        , Test.test "with the texture atlas full, new pictures take the places of those shown longest ago"
            (\_ ->
                let
                    -- 2048 chunks each: half of the places.
                    half : Int -> List (Sprite.Triangle Units.DevicePixels)
                    half seed =
                        Sprite.image (picture seed 2048 1024).image

                    -- How many triangles each frame leaves out, and how many chunks it writes.
                    frame : List Int -> ( ImageCache, List ( Int, Int ) ) -> ( ImageCache, List ( Int, Int ) )
                    frame seeds ( cache, done ) =
                        let
                            triangles : List (Sprite.Triangle Units.DevicePixels)
                            triangles =
                                List.concatMap half seeds

                            ( next, placed, writes ) =
                                ImageCache.place cache [ triangles ]
                        in
                        ( next
                        , ( List.length triangles - List.length (List.concat placed), List.length writes ) :: done
                        )
                in
                List.foldl
                    frame
                    ( ImageCache.empty, [] )
                    [ [ 1 ], [ 2 ], [ 3, 2 ], [ 2, 3 ], [ 1 ], [ 3 ], [ 1, 2, 3 ] ]
                    |> Tuple.second
                    |> List.reverse
                    |> Expect.equal
                        [ ( 0, 2048 ), ( 0, 2048 ), ( 0, 2048 ), ( 0, 0 ), ( 0, 2048 ), ( 0, 0 ), ( 4096, 2048 ) ]
            )
        ]


{-| Reading this one crashes, as it is only for passing on (LargeData.migrate).
-}
unreadable : () -> LargeData WebViewer.Picture.Picture
unreadable () =
    let
        number : LargeData Int
        number =
            LargeData.set 7

        key : String
        key =
            LargeData.store
                "MediaViewerTest"
                0
                (\byte -> Bytes.Encode.encode (Bytes.Encode.unsignedInt8 byte))
                Bytes.Decode.unsignedInt8
                number
    in
    if String.isEmpty key then
        LargeData.set (picture 1 64 32)

    else
        LargeData.migrate number


{-| A picture of this size, its chunks different from those of a picture with another `seed`.
-}
picture : Int -> Int -> Int -> WebViewer.Picture.Picture
picture seed width height =
    { width = width
    , height = height
    , image =
        { across = width // Image.chunkSize
        , chunks =
            Array.initialize
                (width // Image.chunkSize * height // Image.chunkSize)
                (\index -> { hash = ( seed, index ), pixels = Bytes.Encode.encode (Bytes.Encode.unsignedInt8 0) })
        }
    }


{-| A saved picture with this preview.
-}
saved : LargeData WebViewer.Picture.Picture -> MediaViewer.Item
saved preview =
    MediaViewer.SavedPicture
        { shownAt = "https://a.example/tram.jpg"
        , address = "https://a.example/tram.jpg"
        , name = "tram.jpg"
        , description = ""
        , savedAt = Time.millisToPosix 0
        , file = LargeData.set (Bytes.Encode.encode (Bytes.Encode.unsignedInt8 0))
        , fileSize = 1
        , picture = LargeData.set (picture 2 64 32)
        , preview = preview
        , info =
            { format = PictureInfo.Jpeg
            , width = 64
            , height = 32
            , title = Nothing
            , description = Nothing
            , author = Nothing
            , copyright = Nothing
            , taken = Nothing
            , camera = Nothing
            , lens = Nothing
            , software = Nothing
            , exposure = Nothing
            , fNumber = Nothing
            , iso = Nothing
            , focalLength = Nothing
            , location = Nothing
            }
        }


clipUrl : String
clipUrl =
    "https://a.example/clip.mp4"


{-| With a video a second long.
-}
withVideo : (MediaViewer.Item -> Expect.Expectation) -> Expect.Expectation
withVideo check =
    case VideoFile.fromBytes (LargeData.set ClipMp4.bytes) of
        Ok file ->
            check (MediaViewer.Video (MediaViewer.Videos.fromFile { url = clipUrl, name = "clip.mp4" } file))

        Err error ->
            Expect.fail error


at : Int -> App.Event MediaViewer.Types.UiId
at ms =
    let
        event : App.Event MediaViewer.Types.UiId
        event =
            TestEvent.event
    in
    { event | time = Just (Time.millisToPosix ms) }
