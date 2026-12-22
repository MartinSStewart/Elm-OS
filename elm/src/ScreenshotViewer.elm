module ScreenshotViewer exposing
    ( Model
    , OutMsg(..)
    , dragged
    , init
    , keepInSight
    , onAppClose
    , onAppOpen
    , onClick
    , onFrame
    , onKey
    , onTextInput
    , screenshotAdded
    , scrolledBy
    , seek
    , seekBarLayout
    , startDragging
    , startSeeking
    , stopDragging
    , stopSeeking
    , view
    , wheel
    )

{-| The screenshot viewer app: a list of previews of the screenshots and screen recordings
taken so far (Main's `screenshots`, newest first), and the one picked, which can be dragged
around and zoomed. A recording plays (Play, or Space) and has a bar to move through it; a
screenshot is a recording of one frame.

A screenshot is the UI as it was, so it is drawn again, as the screen it was taken on
drew it (with that screen's UI scale, so with the same glyphs), and then scaled: the
picture's pixels are that screen's pixels, and a zoom of 1 puts each on one pixel of the
screen showing it. From 2 up they are sampled by the nearest pixel, so they show as the
blocks they are; below that, they are blended (`Sprite.Linear`).

-}

import App
import Clock
import Color
import Coord exposing (Coord)
import Keyboard
import LargeData exposing (LargeData)
import ScreenshotViewer.Types
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units


type alias Model =
    { -- The picture shown: its place in Main's screenshots, newest first.
      selected : Maybe Int

    -- Pixels of the screen showing it for each pixel of the picture: 1 is its actual size.
    , zoom : Float

    -- Where the picture's top left corner is, from the top left corner of its area, in UI pixels.
    , offset : ( Float, Float )

    -- The mouse button is down on the picture, and moving the mouse moves the picture.
    , dragging : Bool

    -- Delete was pressed once: pressing it again deletes the picture shown.
    , deleting : Bool

    -- Where the recording shown is, in milliseconds from its start, as of `playingSince`
    -- (when it started playing), or for good if it isn't playing.
    , position : Int
    , playingSince : Maybe Time.Posix

    -- The mouse button is down on the seek bar, and the recording follows the mouse.
    , seeking : Bool
    }


init : Model
init =
    { selected = Nothing
    , zoom = 1
    , offset = ( 0, 0 )
    , dragging = False
    , deleting = False
    , position = 0
    , playingSince = Nothing
    , seeking = False
    }


minZoom : Float
minZoom =
    1 / 32


maxZoom : Float
maxZoom =
    32


{-| How much each wheel click, or press of a zoom button, zooms.
-}
zoomStep : Float
zoomStep =
    1.25



-- LAYOUT


windowPadding : Int
windowPadding =
    8


gap : Int
gap =
    6


{-| How big the biggest preview is: its width and its height, in UI pixels.
-}
previewSize : Coord Units.UiPixels
previewSize =
    Coord.xy 160 100


buttonPadding : Int
buttonPadding =
    4


{-| Each preview's button is this tall, whatever the shape of the picture.
-}
previewHeight : Int
previewHeight =
    Coord.yRaw previewSize + 2 * buttonPadding


{-| The list of previews is this wide, its viewport's outline and scroll bar and all.
-}
listWidth : Int
listWidth =
    Coord.xRaw previewSize + 2 * buttonPadding


headerHeight : Int
headerHeight =
    Coord.yRaw (Ui.size (closeButton UiId.DummyId))


{-| The row under the picture: a recording's Play button, seek bar and time, or when a
screenshot was taken.
-}
controlsHeight : Int
controlsHeight =
    Coord.yRaw (Ui.size (playButton False))


{-| The size of the area the screenshot is shown in, in a window of the given size
(UI pixels).
-}
areaSize : Coord Units.UiPixels -> Coord Units.UiPixels
areaSize window =
    Coord.xy
        (max 1 (Coord.xRaw window - 2 * windowPadding - listWidth - gap))
        (max 1 (Coord.yRaw window - 2 * windowPadding - headerHeight - controlsHeight - 2 * gap))



-- UPDATE


{-| A screenshot was added at the front of the list (given with it): the one shown is one place
further on, and if none was, or the viewer isn't open, it shows the new one.
-}
screenshotAdded : { isOpen : Bool, scale : Units.UiScale, window : Coord Units.UiPixels } -> List (LargeData Ui.ScreenRecording) -> Model -> Model
screenshotAdded { isOpen, scale, window } screenshots model =
    if isOpen then
        case model.selected of
            Just index ->
                { model | selected = Just (index + 1) }

            Nothing ->
                select scale (areaSize window) screenshots 0 model

    else
        -- Its window has no size yet: `onAppOpen` picks the newest.
        { model | selected = Nothing }


{-| What the screenshot viewer asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- Drop the screenshot at this place in Main's list.
      DeleteScreenshot Int
    | -- The list of previews scrolls to show this part of it (UI pixels).
      ShowInList { top : Int, bottom : Int, height : Int }


{-| The window opened: with nothing picked, it shows the newest screenshot. Takes what `onClick`
does.
-}
onAppOpen : Units.UiScale -> List (LargeData Ui.ScreenRecording) -> App.Event -> Model -> ( Model, OutMsg )
onAppOpen scale screenshots event model =
    ( case model.selected of
        Just _ ->
            { model | dragging = False }

        Nothing ->
            select scale (areaSize event.size) screenshots 0 { model | dragging = False }
    , NoOutMsg
    )


{-| The window closed: a drag in progress ends.
-}
onAppClose : App.Event -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | dragging = False, deleting = False }, NoOutMsg )


{-| A click on one of the viewer's buttons. Takes the UI scale of the screen the viewer is
on and the screenshots.
-}
onClick : Units.UiScale -> List (LargeData Ui.ScreenRecording) -> App.Event -> ScreenshotViewer.Types.UiId -> Model -> ( Model, OutMsg )
onClick scale screenshots event id modelBefore =
    let
        -- A click on anything else takes back the first press of Delete.
        model : Model
        model =
            { modelBefore | deleting = False }
    in
    case id of
        ScreenshotViewer.Types.DeleteButton ->
            case model.selected of
                Just index ->
                    if modelBefore.deleting then
                        ( deleted scale (areaSize event.size) screenshots index model, DeleteScreenshot index )

                    else
                        ( { model | deleting = True }, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        ScreenshotViewer.Types.PlayButton ->
            ( playOrPause event.time screenshots model, NoOutMsg )

        _ ->
            ( click scale (areaSize event.size) screenshots id model, NoOutMsg )


{-| The screenshot at this place goes from the list: the one after it (older) is shown, or if it
was the last, the one before it.
-}
deleted : Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.ScreenRecording) -> Int -> Model -> Model
deleted scale area screenshots index model =
    select scale area (List.take index screenshots ++ List.drop (index + 1) screenshots) index model


{-| Shows the screenshot at this place in the list (or the nearest there is), all of it.
-}
select : Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.ScreenRecording) -> Int -> Model -> Model
select scale area screenshots index model =
    let
        nearest =
            clamp 0 (List.length screenshots - 1) index
    in
    case nth nearest screenshots |> Maybe.map LargeData.get of
        Just recording ->
            fit scale area (Ui.frameAt 0 recording) { model | selected = Just nearest, position = 0, playingSince = Nothing, seeking = False }

        Nothing ->
            { model | selected = Nothing, position = 0, playingSince = Nothing, seeking = False }


{-| A key: the arrows, Home and End pick another screenshot, and the others are the buttons'
(+ and - zoom, 1 is 100%, 0 is Fit, and Delete, pressed twice, deletes). Takes what `onClick`
does.
-}
onKey : Units.UiScale -> List (LargeData Ui.ScreenRecording) -> App.Event -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey scale screenshots event press model =
    let
        button id =
            onClick scale screenshots event id model

        -- `by` places down the list, or the first one with nothing picked.
        move by =
            pick (Maybe.map ((+) by) model.selected |> Maybe.withDefault 0)

        pick index =
            let
                picked =
                    select scale (areaSize event.size) screenshots index { model | deleting = False }
            in
            ( picked
            , case picked.selected of
                Just shown ->
                    ShowInList
                        { top = shown * (previewHeight + gap)
                        , bottom = shown * (previewHeight + gap) + previewHeight
                        , height = Coord.yRaw (areaSize event.size)
                        }

                Nothing ->
                    NoOutMsg
            )
    in
    if event.ctrl || event.alt then
        ( model, NoOutMsg )

    else
        case press.key of
            Keyboard.ArrowUp ->
                move -1

            Keyboard.ArrowLeft ->
                move -1

            Keyboard.ArrowDown ->
                move 1

            Keyboard.ArrowRight ->
                move 1

            Keyboard.Home ->
                pick 0

            Keyboard.End ->
                pick (List.length screenshots - 1)

            Keyboard.Delete ->
                if press.repeat then
                    ( model, NoOutMsg )

                else
                    button ScreenshotViewer.Types.DeleteButton

            Keyboard.Character "-" ->
                button ScreenshotViewer.Types.ZoomOutButton

            Keyboard.Character "+" ->
                button ScreenshotViewer.Types.ZoomInButton

            Keyboard.Character "=" ->
                -- + without shift.
                button ScreenshotViewer.Types.ZoomInButton

            Keyboard.Character "1" ->
                button ScreenshotViewer.Types.ActualSizeButton

            Keyboard.Character "0" ->
                button ScreenshotViewer.Types.FitButton

            Keyboard.Character " " ->
                if press.repeat then
                    ( model, NoOutMsg )

                else
                    button ScreenshotViewer.Types.PlayButton

            _ ->
                ( model, NoOutMsg )


onTextInput : App.Event -> ScreenshotViewer.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


click : Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.ScreenRecording) -> ScreenshotViewer.Types.UiId -> Model -> Model
click scale area screenshots id model =
    case id of
        ScreenshotViewer.Types.PreviewList ->
            model

        ScreenshotViewer.Types.Preview index ->
            select scale area screenshots index model

        ScreenshotViewer.Types.ImageArea ->
            model

        ScreenshotViewer.Types.DeleteButton ->
            -- `onClick` handles it.
            model

        ScreenshotViewer.Types.PlayButton ->
            -- `onClick` handles it.
            model

        ScreenshotViewer.Types.SeekBar ->
            -- Main handles it (`startSeeking`), as the mouse goes down.
            model

        ScreenshotViewer.Types.ZoomInButton ->
            zoomAbout (centre area) zoomStep model

        ScreenshotViewer.Types.ZoomOutButton ->
            zoomAbout (centre area) (1 / zoomStep) model

        ScreenshotViewer.Types.ActualSizeButton ->
            zoomAbout (centre area) (1 / model.zoom) model

        ScreenshotViewer.Types.FitButton ->
            case selectedRecording screenshots model of
                Just recording ->
                    fit scale area (Ui.frameAt 0 recording) model

                Nothing ->
                    model


{-| The recording shown, if one is.
-}
selectedRecording : List (LargeData Ui.ScreenRecording) -> Model -> Maybe Ui.ScreenRecording
selectedRecording screenshots model =
    Maybe.andThen (\index -> nth index screenshots) model.selected |> Maybe.map LargeData.get


{-| Where the recording shown is at this time, in milliseconds from its start.
-}
positionAt : Maybe Time.Posix -> Int -> Model -> Int
positionAt maybeNow length model =
    case ( model.playingSince, maybeNow ) of
        ( Just since, Just now ) ->
            clamp 0 length (model.position + Time.posixToMillis now - Time.posixToMillis since)

        ( Just _, Nothing ) ->
            model.position

        ( Nothing, _ ) ->
            model.position


{-| Play (from the start, if it is at the end) or pause the recording shown.
-}
playOrPause : Maybe Time.Posix -> List (LargeData Ui.ScreenRecording) -> Model -> Model
playOrPause now screenshots model =
    case selectedRecording screenshots model of
        Just recording ->
            let
                length =
                    Ui.recordingLength recording

                position =
                    positionAt now length model
            in
            case model.playingSince of
                Just _ ->
                    { model | position = position, playingSince = Nothing }

                Nothing ->
                    if length == 0 then
                        model

                    else
                        { model
                            | position =
                                if position >= length then
                                    0

                                else
                                    position
                            , playingSince = now
                        }

        Nothing ->
            model


{-| A frame: a recording that played to its end stops there.
-}
onFrame : Maybe Time.Posix -> List (LargeData Ui.ScreenRecording) -> Model -> Model
onFrame now screenshots model =
    case model.playingSince of
        Just _ ->
            case selectedRecording screenshots model of
                Just recording ->
                    let
                        length =
                            Ui.recordingLength recording
                    in
                    if positionAt now length model >= length then
                        { model | position = length, playingSince = Nothing }

                    else
                        model

                Nothing ->
                    { model | playingSince = Nothing }

        Nothing ->
            model


{-| The mouse went down on the seek bar, at this x in the window (UI pixels), which is this wide:
the recording goes there, and follows the mouse until the button comes up (`stopSeeking`).
-}
startSeeking : Maybe Time.Posix -> List (LargeData Ui.ScreenRecording) -> { windowWidth : Int, x : Int } -> Model -> Model
startSeeking now screenshots mouse model =
    seek now screenshots mouse { model | seeking = True }


{-| The mouse moved, in the window or out of it.
-}
seek : Maybe Time.Posix -> List (LargeData Ui.ScreenRecording) -> { windowWidth : Int, x : Int } -> Model -> Model
seek now screenshots { windowWidth, x } model =
    case ( model.seeking, selectedRecording screenshots model ) of
        ( True, Just recording ) ->
            let
                length =
                    Ui.recordingLength recording

                bar =
                    seekBarLayout (model.playingSince /= Nothing) length windowWidth

                position =
                    clamp 0 1 (toFloat (x - bar.left) / toFloat (max 1 bar.width)) * toFloat length |> round
            in
            { model
                | position = position
                , playingSince =
                    case model.playingSince of
                        Just _ ->
                            now

                        Nothing ->
                            Nothing
            }

        _ ->
            model


stopSeeking : Model -> Model
stopSeeking model =
    { model | seeking = False }


{-| Where the seek bar is across a window this wide: how far its left side is from the window's,
and how wide it is (UI pixels). It comes after the Play button and before the time.
-}
seekBarLayout : Bool -> Int -> Int -> { left : Int, width : Int }
seekBarLayout playing length windowWidth =
    let
        buttonWidth =
            Coord.xRaw (Ui.size (playButton playing))

        area =
            Coord.xRaw (areaSize (Coord.xy windowWidth 0))
    in
    { left = windowPadding + listWidth + gap + buttonWidth + gap
    , width = max 1 (area - buttonWidth - timeWidth length - 2 * gap)
    }


{-| The time shown after the seek bar is at most this wide.
-}
timeWidth : Int -> Int
timeWidth length =
    Coord.xRaw (Ui.size (text (timeText length length)))


timeText : Int -> Int -> String
timeText position length =
    clock position ++ " / " ++ clock length


{-| Minutes, seconds and tenths: 1:05.3
-}
clock : Int -> String
clock ms =
    String.fromInt (ms // 60000)
        ++ ":"
        ++ String.padLeft 2 '0' (String.fromInt (modBy 60 (ms // 1000)))
        ++ "."
        ++ String.fromInt (modBy 10 (ms // 100))


{-| The wheel turned over the picture, with the mouse at the given point of its area:
zooms in for clicks up (positive), keeping the point under the mouse where it is.
-}
wheel : Coord Units.UiPixels -> Int -> Model -> Model
wheel mouse clicks model =
    zoomAbout (toFloats mouse) (zoomStep ^ toFloat clicks) model


{-| Two fingers on the touchpad moved over the picture by this many UI pixels across and down,
or they pinched by this factor (see HostMessage.Gesture): moves the picture the other way, as a
viewport's content goes, or zooms it about the mouse.
-}
scrolledBy : Coord Units.UiPixels -> ( Float, Float ) -> Float -> Model -> Model
scrolledBy mouse ( dx, dy ) pinch model =
    if pinch /= 1 then
        zoomAbout (toFloats mouse) pinch model

    else
        { model | offset = Tuple.mapBoth (\x -> x - dx) (\y -> y - dy) model.offset }


{-| Moves the picture back if none of it, or only a sliver, is left in its area. Takes the UI
scale of the screen the viewer is on, the window's size and the screenshots.
-}
keepInSight : Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.ScreenRecording) -> Model -> Model
keepInSight scale window screenshots model =
    case Maybe.andThen (\index -> nth index screenshots) model.selected of
        Just screenshot ->
            let
                ( w, h ) =
                    pictureSize (Ui.frameAt 0 (LargeData.get screenshot))

                ( areaW, areaH ) =
                    toFloats (areaSize window)

                keep =
                    32

                limit size areaLength =
                    clamp (keep - size * model.zoom * uiPerScreenPixel scale) (areaLength - keep)
            in
            { model | offset = Tuple.mapBoth (limit w areaW) (limit h areaH) model.offset }

        Nothing ->
            model


toFloats : Coord Units.UiPixels -> ( Float, Float )
toFloats coord =
    Coord.toTuple coord |> Tuple.mapBoth toFloat toFloat


startDragging : Model -> Model
startDragging model =
    { model | dragging = True }


stopDragging : Model -> Model
stopDragging model =
    { model | dragging = False }


{-| The mouse moved by this much (UI pixels): moves the picture with it, if it is held.
-}
dragged : Coord Units.UiPixels -> Model -> Model
dragged by model =
    if model.dragging then
        { model | offset = Tuple.mapBoth ((+) (toFloat (Coord.xRaw by))) ((+) (toFloat (Coord.yRaw by))) model.offset }

    else
        model


{-| Zooms to the whole picture in the area, in the middle, on a screen with the given UI
scale.
-}
fit : Units.UiScale -> Coord Units.UiPixels -> Ui.Screenshot -> Model -> Model
fit scale area screenshot model =
    let
        -- The picture's size in UI pixels of this screen at a zoom of 1.
        ( w, h ) =
            pictureSize screenshot
                |> Tuple.mapBoth (\x -> x * uiPerScreenPixel scale) (\y -> y * uiPerScreenPixel scale)

        ( areaW, areaH ) =
            Coord.toTuple area |> Tuple.mapBoth toFloat toFloat

        zoom =
            clamp minZoom maxZoom (min (areaW / max 1 w) (areaH / max 1 h))
    in
    { model
        | zoom = zoom
        , offset = ( toFloat (round ((areaW - w * zoom) / 2)), toFloat (round ((areaH - h * zoom) / 2)) )
    }


{-| A screenshot's size in pixels of the screen it was taken on.
-}
pictureSize : Ui.Screenshot -> ( Float, Float )
pictureSize screenshot =
    Coord.toTuple (Ui.screenshotSize screenshot)
        |> Tuple.mapBoth
            (\w -> toFloat (w * Units.scaleInt screenshot.frame.uiScale))
            (\h -> toFloat (h * Units.scaleInt screenshot.frame.uiScale))


uiPerScreenPixel : Units.UiScale -> Float
uiPerScreenPixel scale =
    1 / toFloat (Units.scaleInt scale)


centre : Coord Units.UiPixels -> ( Float, Float )
centre area =
    ( toFloat (Coord.xRaw area) / 2, toFloat (Coord.yRaw area) / 2 )


{-| Zooms by a factor with the given point of the area staying where it is on the picture.
-}
zoomAbout : ( Float, Float ) -> Float -> Model -> Model
zoomAbout ( x, y ) factor model =
    let
        zoom =
            clamp minZoom maxZoom (model.zoom * factor)

        k =
            zoom / model.zoom

        ( offsetX, offsetY ) =
            model.offset
    in
    { model
        | zoom = zoom
        , offset = ( toFloat (round (x - (x - offsetX) * k)), toFloat (round (y - (y - offsetY) * k)) )
    }


nth : Int -> List a -> Maybe a
nth index list =
    List.drop index list |> List.head



-- VIEW


{-| The viewer's window, filling a window of the given size (UI pixels). The offset (minutes from
UTC) is for the time the screenshot shown was taken.
-}
view : UiId -> Ui.LazyCache UiId -> Maybe Int -> Units.UiScale -> Maybe Time.Posix -> Coord Units.UiPixels -> List (LargeData Ui.ScreenRecording) -> Model -> Ui.Element UiId
view closeApp lazyCache utcOffsetMinutes scale now window screenshots model =
    let
        area =
            areaSize window

        selected =
            Maybe.andThen (\index -> nth index screenshots) model.selected

        -- Milliseconds into the recording shown.
        position =
            case selected of
                Just recording ->
                    positionAt now (Ui.recordingLength (LargeData.get recording)) model

                Nothing ->
                    0

        header =
            Ui.leftAndRight
                (Units.ui (Coord.xRaw area + listWidth + gap))
                (Ui.row
                    gap
                    [ headerButton ScreenshotViewer.Types.ZoomOutButton "-"
                    , headerButton ScreenshotViewer.Types.ZoomInButton "+"
                    , headerButton ScreenshotViewer.Types.ActualSizeButton "100% (1)"
                    , headerButton ScreenshotViewer.Types.FitButton "Fit (0)"
                    , Ui.el
                        { pad = Ui.padXY 6 3, style = Ui.NoBorderOrFill }
                        (text
                            (case selected of
                                Just recording ->
                                    String.fromInt (round (model.zoom * 100))
                                        ++ "%, taken "
                                        ++ Clock.toString utcOffsetMinutes (Ui.frameAt 0 (LargeData.get recording)).frame.time

                                Nothing ->
                                    ""
                            )
                        )
                    ]
                )
                (Ui.row gap
                    ((case model.selected of
                        Just _ ->
                            [ Ui.button
                                { id = UiId.ScreenshotViewer ScreenshotViewer.Types.DeleteButton, pad = Ui.padXY 6 3 }
                                (if model.deleting then
                                    Ui.colorText Color.errorColor "Click again to delete"

                                 else
                                    text "Delete"
                                )
                            ]

                        Nothing ->
                            []
                     )
                        ++ [ closeButton closeApp ]
                    )
                )
    in
    Ui.el
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.windowBorderAndFill }
        (Ui.column
            gap
            [ header
            , Ui.row
                gap
                [ previewList lazyCache scale (Coord.yRaw area + gap + controlsHeight) screenshots model
                , Ui.column gap
                    [ imageArea lazyCache scale area selected position model
                    , controls (Coord.xRaw window) area selected position model
                    ]
                ]
            ]
        )


{-| Under the picture: a recording's Play button, seek bar and time.
-}
controls : Int -> Coord Units.UiPixels -> Maybe (LargeData Ui.ScreenRecording) -> Int -> Model -> Ui.Element UiId
controls windowWidth area selected position model =
    let
        spacer =
            Ui.triangles { size = Coord.xy (Coord.xRaw area) controlsHeight, triangles = [] }
    in
    case Maybe.map LargeData.get selected of
        Just recording ->
            let
                length =
                    Ui.recordingLength recording

                playing =
                    model.playingSince /= Nothing
            in
            if length > 0 then
                Ui.row gap
                    [ playButton playing
                    , seekBar (seekBarLayout playing length windowWidth).width position length
                    , Ui.el { pad = Ui.padXY 0 3, style = Ui.NoBorderOrFill } (text (timeText position length))
                    ]

            else
                spacer

        Nothing ->
            spacer


playButton : Bool -> Ui.Element UiId
playButton playing =
    headerButton ScreenshotViewer.Types.PlayButton
        (if playing then
            "Pause (Space)"

         else
            "Play (Space)"
        )


{-| A bar as wide as given, filled as far as the recording has played; pressing or dragging on it
moves the recording there.
-}
seekBar : Int -> Int -> Int -> Ui.Element UiId
seekBar width position length =
    let
        height =
            controlsHeight

        played =
            toFloat width * toFloat position / toFloat (max 1 length)

        rect color x w =
            Sprite.rectangle color { topLeft = Coord.origin, bottomRight = Coord.xy width height } (Coord.xy (round x) 0) (Coord.xy (round w) height)
    in
    Ui.elWithId (UiId.ScreenshotViewer ScreenshotViewer.Types.SeekBar)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles
            { size = Coord.xy width height
            , triangles =
                rect (Color.recordingSeekBarColor False) 0 (toFloat width)
                    ++ rect (Color.recordingSeekBarColor True) 0 played
                    ++ rect Color.textColor (clamp 0 (toFloat width - 3) (played - 1)) 3
            }
        )


headerButton : ScreenshotViewer.Types.UiId -> String -> Ui.Element UiId
headerButton id label =
    Ui.button { id = UiId.ScreenshotViewer id, pad = Ui.padXY 6 3 } (text label)


closeButton : UiId -> Ui.Element UiId
closeButton closeApp =
    Ui.button { id = closeApp, pad = Ui.padXY 6 3 } (text "Close")


text : String -> Ui.Element UiId
text =
    Ui.text


previewList : Ui.LazyCache UiId -> Units.UiScale -> Int -> List (LargeData Ui.ScreenRecording) -> Model -> Ui.Element UiId
previewList lazyCache scale height screenshots model =
    Ui.viewport
        { id = UiId.ScreenshotViewer ScreenshotViewer.Types.PreviewList
        , viewportHeight = Units.ui height
        }
        (Ui.column
            gap
            (if List.isEmpty screenshots then
                [ Ui.el
                    { pad = Ui.padXY buttonPadding buttonPadding, style = Ui.NoBorderOrFill }
                    (Ui.customTextWrapped Sprite.Small
                        (Units.ui (Coord.xRaw previewSize))
                        [ { text = "No screenshots yet. Print Screen takes one; holding it for a second records the screen until it is pressed again."
                          , color = Color.textColor
                          , font = Sprite.Sans Sprite.Regular
                          , decorations = []
                          , link = Nothing
                          }
                        ]
                    )
                ]

             else
                List.indexedMap (\index screenshot -> preview lazyCache scale model index screenshot) screenshots
            )
        )


preview : Ui.LazyCache UiId -> Units.UiScale -> Model -> Int -> LargeData Ui.ScreenRecording -> Ui.Element UiId
preview lazyCache scale model index screenshot =
    Ui.selectableButton
        { id = UiId.ScreenshotViewer (ScreenshotViewer.Types.Preview index), pad = Ui.padXY buttonPadding buttonPadding }
        (model.selected == Just index)
        (Ui.lazy2 lazyCache previewPicture scale screenshot)


{-| The first frame of a screenshot or recording, small, with a recording's length over it.
-}
previewPicture : Units.UiScale -> LargeData Ui.ScreenRecording -> Ui.Element UiId
previewPicture scale largeRecording =
    let
        recording =
            LargeData.get largeRecording

        length =
            Ui.recordingLength recording
    in
    if length > 0 then
        Ui.inFront
            [ ( Coord.origin, previewFrame scale (Ui.frameAt 0 recording) )
            , ( Coord.xy 2 2
              , Ui.el { pad = Ui.padXY 4 1, style = Ui.FillOnly Color.recordingBackgroundColor }
                    (Ui.colorText Color.textColor ("Recording " ++ clock length))
              )
            ]

    else
        previewFrame scale (Ui.frameAt 0 recording)


previewFrame : Units.UiScale -> Ui.Screenshot -> Ui.Element UiId
previewFrame scale screenshot =
    let
        ( w, h ) =
            pictureSize screenshot

        -- The preview's biggest size in pixels of this screen.
        ( maxW, maxH ) =
            Coord.toTuple previewSize
                |> Tuple.mapBoth (\x -> toFloat (x * Units.scaleInt scale)) (\y -> toFloat (y * Units.scaleInt scale))

        zoom =
            min (maxW / max 1 w) (maxH / max 1 h)

        size =
            Coord.xy (ceiling (w * zoom * uiPerScreenPixel scale)) (ceiling (h * zoom * uiPerScreenPixel scale))
    in
    Ui.center { size = previewSize }
        (Ui.triangles
            { size = size
            , triangles = pictureTriangles scale zoom ( 0, 0 ) size screenshot
            }
        )


imageArea : Ui.LazyCache UiId -> Units.UiScale -> Coord Units.UiPixels -> Maybe (LargeData Ui.ScreenRecording) -> Int -> Model -> Ui.Element UiId
imageArea lazyCache scale area selected position model =
    Ui.elWithId
        (UiId.ScreenshotViewer ScreenshotViewer.Types.ImageArea)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.lazy3 lazyCache
            picture
            ( scale, area )
            ( model.zoom, model.offset )
            ( selected, position )
        )


{-| The picture shown: the frame of the recording `position` milliseconds into it.
-}
picture : ( Units.UiScale, Coord Units.UiPixels ) -> ( Float, ( Float, Float ) ) -> ( Maybe (LargeData Ui.ScreenRecording), Int ) -> Ui.Element UiId
picture ( scale, area ) ( zoom, offset ) ( selected, position ) =
    let
        background : List (Sprite.Triangle Units.UiPixels)
        background =
            Sprite.rectangle (Color.rgb255 60 60 60) { topLeft = Coord.origin, bottomRight = area } Coord.origin area
    in
    Ui.triangles
        { size = area
        , triangles =
            background
                ++ (case selected of
                        Just recording ->
                            pictureTriangles scale zoom offset area (Ui.frameAt position (LargeData.get recording))

                        Nothing ->
                            []
                   )
        }


{-| A screenshot drawn on a screen with the given UI scale, `zoom` of its pixels for each of
the picture's, with its top left corner at the given point of a box of the given size, and
cut off at the box.
-}
pictureTriangles : Units.UiScale -> Float -> ( Float, Float ) -> Coord Units.UiPixels -> Ui.Screenshot -> List (Sprite.Triangle Units.UiPixels)
pictureTriangles scale zoom offset box screenshot =
    let
        ( boxW, boxH ) =
            Coord.toTuple box |> Tuple.mapBoth toFloat toFloat
    in
    -- The picture is in pixels of the screen it was taken on, the box in UI pixels of this one.
    Ui.screenshotView screenshot
        |> Sprite.scaleAndMove (zoom * uiPerScreenPixel scale) offset
        -- Without this, a screenshot of the viewer holds all there is in every preview, and in
        -- the previews in those.
        |> Sprite.withoutSpecks (uiPerScreenPixel scale / 4)
        |> Sprite.clipTo { left = 0, top = 0, right = boxW, bottom = boxH }
        |> Sprite.sampled
            (if zoom >= 2 then
                Sprite.Nearest

             else
                Sprite.Linear
            )
