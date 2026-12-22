module ScreenshotViewer exposing
    ( Model
    , OutMsg(..)
    , dragged
    , init
    , keepInSight
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onTextInput
    , screenshotAdded
    , scrolledBy
    , startDragging
    , stopDragging
    , view
    , wheel
    )

{-| The screenshot viewer app: a list of previews of the screenshots taken so far
(Main's `screenshots`, newest first), and the one picked, which can be dragged around and
zoomed.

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
    }


init : Model
init =
    { selected = Nothing, zoom = 1, offset = ( 0, 0 ), dragging = False, deleting = False }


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


{-| The size of the area the screenshot is shown in, in a window of the given size
(UI pixels).
-}
areaSize : Coord Units.UiPixels -> Coord Units.UiPixels
areaSize window =
    Coord.xy
        (max 1 (Coord.xRaw window - 2 * windowPadding - listWidth - gap))
        (max 1 (Coord.yRaw window - 2 * windowPadding - headerHeight - gap))



-- UPDATE


{-| A screenshot was added at the front of the list (given with it): the one shown is one place
further on, and if none was, or the viewer isn't open, it shows the new one.
-}
screenshotAdded : { isOpen : Bool, scale : Units.UiScale, window : Coord Units.UiPixels } -> List (LargeData Ui.Screenshot) -> Model -> Model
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
onAppOpen : Units.UiScale -> List (LargeData Ui.Screenshot) -> App.Event -> Model -> ( Model, OutMsg )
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
onClick : Units.UiScale -> List (LargeData Ui.Screenshot) -> App.Event -> ScreenshotViewer.Types.UiId -> Model -> ( Model, OutMsg )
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

        _ ->
            ( click scale (areaSize event.size) screenshots id model, NoOutMsg )


{-| The screenshot at this place goes from the list: the one after it (older) is shown, or if it
was the last, the one before it.
-}
deleted : Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.Screenshot) -> Int -> Model -> Model
deleted scale area screenshots index model =
    select scale area (List.take index screenshots ++ List.drop (index + 1) screenshots) index model


{-| Shows the screenshot at this place in the list (or the nearest there is), all of it.
-}
select : Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.Screenshot) -> Int -> Model -> Model
select scale area screenshots index model =
    let
        nearest =
            clamp 0 (List.length screenshots - 1) index
    in
    case nth nearest screenshots |> Maybe.map LargeData.get of
        Just screenshot ->
            fit scale area screenshot { model | selected = Just nearest }

        Nothing ->
            { model | selected = Nothing }


{-| A key: the arrows, Home and End pick another screenshot, and the others are the buttons'
(+ and - zoom, 1 is 100%, 0 is Fit, and Delete, pressed twice, deletes). Takes what `onClick`
does.
-}
onKey : Units.UiScale -> List (LargeData Ui.Screenshot) -> App.Event -> App.KeyPress -> Model -> ( Model, OutMsg )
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

            _ ->
                ( model, NoOutMsg )


onTextInput : App.Event -> ScreenshotViewer.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


click : Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.Screenshot) -> ScreenshotViewer.Types.UiId -> Model -> Model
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

        ScreenshotViewer.Types.ZoomInButton ->
            zoomAbout (centre area) zoomStep model

        ScreenshotViewer.Types.ZoomOutButton ->
            zoomAbout (centre area) (1 / zoomStep) model

        ScreenshotViewer.Types.ActualSizeButton ->
            zoomAbout (centre area) (1 / model.zoom) model

        ScreenshotViewer.Types.FitButton ->
            case Maybe.andThen (\index -> nth index screenshots) model.selected |> Maybe.map LargeData.get of
                Just screenshot ->
                    fit scale area screenshot model

                Nothing ->
                    model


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
keepInSight : Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.Screenshot) -> Model -> Model
keepInSight scale window screenshots model =
    case Maybe.andThen (\index -> nth index screenshots) model.selected of
        Just screenshot ->
            let
                ( w, h ) =
                    pictureSize (LargeData.get screenshot)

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
view : UiId -> Ui.LazyCache UiId -> Maybe Int -> Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.Screenshot) -> Model -> Ui.Element UiId
view closeApp lazyCache utcOffsetMinutes scale window screenshots model =
    let
        area =
            areaSize window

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
                            (case Maybe.andThen (\index -> nth index screenshots) model.selected of
                                Just screenshot ->
                                    String.fromInt (round (model.zoom * 100))
                                        ++ "%, taken "
                                        ++ Clock.toString utcOffsetMinutes (LargeData.get screenshot).frame.time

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
                [ previewList lazyCache scale (Coord.yRaw area) screenshots model, imageArea lazyCache scale area screenshots model ]
            ]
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


previewList : Ui.LazyCache UiId -> Units.UiScale -> Int -> List (LargeData Ui.Screenshot) -> Model -> Ui.Element UiId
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
                        [ { text = "No screenshots yet. Print Screen takes one."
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


preview : Ui.LazyCache UiId -> Units.UiScale -> Model -> Int -> LargeData Ui.Screenshot -> Ui.Element UiId
preview lazyCache scale model index screenshot =
    Ui.selectableButton
        { id = UiId.ScreenshotViewer (ScreenshotViewer.Types.Preview index), pad = Ui.padXY buttonPadding buttonPadding }
        (model.selected == Just index)
        (Ui.lazy2 lazyCache previewPicture scale screenshot)


previewPicture : Units.UiScale -> LargeData Ui.Screenshot -> Ui.Element UiId
previewPicture scale largeScreenshot =
    let
        screenshot =
            LargeData.get largeScreenshot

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


imageArea : Ui.LazyCache UiId -> Units.UiScale -> Coord Units.UiPixels -> List (LargeData Ui.Screenshot) -> Model -> Ui.Element UiId
imageArea lazyCache scale area screenshots model =
    Ui.elWithId
        (UiId.ScreenshotViewer ScreenshotViewer.Types.ImageArea)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.lazy3 lazyCache
            picture
            ( scale, area )
            ( model.zoom, model.offset )
            (Maybe.andThen (\index -> nth index screenshots) model.selected)
        )


picture : ( Units.UiScale, Coord Units.UiPixels ) -> ( Float, ( Float, Float ) ) -> Maybe (LargeData Ui.Screenshot) -> Ui.Element UiId
picture ( scale, area ) ( zoom, offset ) selected =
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
                        Just screenshot ->
                            pictureTriangles scale zoom offset area (LargeData.get screenshot)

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
