module MediaViewer exposing
    ( Item(..)
    , Model
    , OutMsg(..)
    , dragged
    , init
    , itemAdded
    , itemRemoved
    , keepInSight
    , onAppClose
    , onAppOpen
    , onClick
    , onFrame
    , onKey
    , onTextInput
    , scrolledBy
    , seek
    , seekBarLayout
    , selectItem
    , startDragging
    , startSeeking
    , stopDragging
    , stopSeeking
    , view
    , wheel
    , windowSizes
    )

{-| The media viewer app: a list of previews of the screenshots, screen recordings and pictures
saved from the web so far (Main's `media`, newest first) and then of the textures everything is drawn
from (`textures`), and the one picked, which can be dragged around and zoomed. A recording plays (Play, or Space) and has a bar to move through it; a
screenshot is a recording of one frame.

A screenshot is the UI as it was, so it is drawn again, as the screen it was taken on
drew it (with that screen's UI scale, so with the same glyphs), and then scaled: the
picture's pixels are that screen's pixels, and a zoom of 1 puts each on one pixel of the
screen showing it. From 2 up they are sampled by the nearest pixel, so they show as the
blocks they are; below that, they are blended (`Sprite.Linear`).

A saved picture (SavedPictures.elm) shows with what its file says about itself beside it, and if that
includes where it was taken, a button that shows the place in the Map app.

A texture is a quad showing all of it, as it is now, one of its pixels to a pixel of the picture.

-}

import App
import Atlas
import Clock
import Color
import Coord exposing (Coord)
import Duration exposing (Duration)
import Effect
import ImageCache
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Length
import MediaViewer.Types
import Nonempty exposing (Nonempty(..))
import PictureInfo
import Quantity
import SavedPictures
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Picture


type alias Model =
    { -- The picture shown: its place in `pictures`.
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


{-| What Main's list holds.
-}
type Item
    = Recording (LargeData Ui.ScreenRecording)
    | SavedPicture SavedPictures.SavedPicture


{-| What the viewer can show.
-}
type Picture
    = Item Item
    | Texture Effect.Texture


{-| Everything in the list, in order: Main's list (newest first), then the textures. So an item
has the same place here as in Main's list.
-}
pictures : List Item -> List Picture
pictures items =
    List.map Item items ++ List.map Texture textures


textures : List Effect.Texture
textures =
    [ Effect.AtlasTexture, Effect.ImageTexture ]


selectedPicture : List Item -> Model -> Maybe Picture
selectedPicture items model =
    Maybe.andThen (\index -> nth index (pictures items)) model.selected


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


{-| What a saved picture says about itself is in a column this wide on its right.
-}
detailsWidth : Int
detailsWidth =
    240


{-| The size of the area this picture is shown in, in a window of the given size
(UI pixels).
-}
areaSize : Maybe Picture -> Coord Units.UiPixels -> Coord Units.UiPixels
areaSize shown window =
    let
        besideIt : Int
        besideIt =
            case shown of
                Just (Item (SavedPicture _)) ->
                    detailsWidth + gap

                Just (Item (Recording _)) ->
                    0

                Just (Texture _) ->
                    0

                Nothing ->
                    0
    in
    Coord.xy
        (max 1 (Coord.xRaw window - 2 * windowPadding - listWidth - gap - besideIt))
        (max 1 (Coord.yRaw window - 2 * windowPadding - headerHeight - controlsHeight - 2 * gap))



-- UPDATE


{-| An item was added at the front of the list (given with it): the one shown is one place
further on, and if none was, or the viewer isn't open, it shows the new one.
-}
itemAdded : { isOpen : Bool, scale : Units.UiScale, window : Coord Units.UiPixels } -> List Item -> Model -> Model
itemAdded { isOpen, scale, window } items model =
    if isOpen then
        case model.selected of
            Just index ->
                { model | selected = Just (index + 1) }

            Nothing ->
                select scale window items 0 model

    else
        -- Its window has no size yet: `onAppOpen` picks the newest.
        { model | selected = Nothing }


{-| The item at this place in the list (given as it was with it) was taken out by another app: the
picture shown stays, unless it was that one.
-}
itemRemoved : { scale : Units.UiScale, window : Coord Units.UiPixels } -> List Item -> Int -> Model -> Model
itemRemoved { scale, window } items index model =
    case model.selected of
        Just selected ->
            if selected == index then
                deleted scale window items index { model | deleting = False, dragging = False }

            else if selected > index then
                { model | selected = Just (selected - 1) }

            else
                model

        Nothing ->
            model


{-| What the media viewer asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- Drop the item at this place in Main's list.
      DeleteItem Int
    | -- Show this picture in the Map app, where it was taken.
      ShowOnMap SavedPictures.SavedPicture PictureInfo.Location
    | -- The list of previews scrolls to show this part of it (UI pixels).
      ShowInList { top : Int, bottom : Int, height : Int }


{-| The window opened: with nothing picked, it shows the newest screenshot. Takes what `onClick`
does.
-}
onAppOpen : Units.UiScale -> List Item -> App.Event -> Model -> ( Model, OutMsg )
onAppOpen scale items event model =
    ( case model.selected of
        Just _ ->
            { model | dragging = False }

        Nothing ->
            select scale event.size items 0 { model | dragging = False }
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
onClick : Units.UiScale -> List Item -> App.Event -> MediaViewer.Types.UiId -> Model -> ( Model, OutMsg )
onClick scale items event id modelBefore =
    let
        -- A click on anything else takes back the first press of Delete.
        model : Model
        model =
            { modelBefore | deleting = False }
    in
    case id of
        MediaViewer.Types.DeleteButton ->
            case Maybe.map2 Tuple.pair model.selected (selectedItem items model) of
                Just ( index, _ ) ->
                    if modelBefore.deleting then
                        ( deleted scale event.size items index model, DeleteItem index )

                    else
                        ( { model | deleting = True }, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        MediaViewer.Types.PlayButton ->
            ( playOrPause event.time items model, NoOutMsg )

        MediaViewer.Types.MapButton ->
            case selectedItem items model of
                Just (SavedPicture saved) ->
                    case saved.info.location of
                        Just location ->
                            ( model, ShowOnMap saved location )

                        Nothing ->
                            ( model, NoOutMsg )

                Just (Recording _) ->
                    ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        _ ->
            ( click scale event.size items id model, NoOutMsg )


{-| The item at this place goes from the list: the one after it (older) is shown, or if it
was the last, the one before it.
-}
deleted : Units.UiScale -> Coord Units.UiPixels -> List Item -> Int -> Model -> Model
deleted scale window items index model =
    let
        left =
            List.take index items ++ List.drop (index + 1) items
    in
    select scale window left (min index (max 0 (List.length left - 1))) model


{-| Shows the item at this place in Main's list, for another app that wants it shown.
-}
selectItem : Units.UiScale -> Coord Units.UiPixels -> List Item -> Int -> Model -> Model
selectItem scale window items index model =
    select scale window items index { model | deleting = False, dragging = False }


{-| Shows the picture at this place in the list (or the nearest there is), all of it.
-}
select : Units.UiScale -> Coord Units.UiPixels -> List Item -> Int -> Model -> Model
select scale window items index model =
    let
        nearest =
            clamp 0 (List.length (pictures items) - 1) index
    in
    case nth nearest (pictures items) of
        Just picture ->
            fit scale window picture { model | selected = Just nearest, position = 0, playingSince = Nothing, seeking = False }

        Nothing ->
            { model | selected = Nothing, position = 0, playingSince = Nothing, seeking = False }


{-| A key: the arrows, Home and End pick another picture, and the others are the buttons'
(+ and - zoom, 1 is 100%, 0 is Fit, and Delete, pressed twice, deletes). Takes what `onClick`
does.
-}
onKey : Units.UiScale -> List Item -> App.Event -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey scale items event press model =
    let
        button id =
            onClick scale items event id model

        -- `by` places down the list, or the first one with nothing picked.
        move by =
            pick (Maybe.map ((+) by) model.selected |> Maybe.withDefault 0)

        pick index =
            let
                picked =
                    select scale event.size items index { model | deleting = False }
            in
            ( picked
            , case picked.selected of
                Just shown ->
                    ShowInList
                        { top = shown * (previewHeight + gap)
                        , bottom = shown * (previewHeight + gap) + previewHeight
                        , height = Coord.yRaw (areaSize Nothing event.size)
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
                pick (List.length (pictures items) - 1)

            Keyboard.Delete ->
                if press.repeat then
                    ( model, NoOutMsg )

                else
                    button MediaViewer.Types.DeleteButton

            Keyboard.Character "-" ->
                button MediaViewer.Types.ZoomOutButton

            Keyboard.Character "+" ->
                button MediaViewer.Types.ZoomInButton

            Keyboard.Character "=" ->
                -- + without shift.
                button MediaViewer.Types.ZoomInButton

            Keyboard.Character "1" ->
                button MediaViewer.Types.ActualSizeButton

            Keyboard.Character "0" ->
                button MediaViewer.Types.FitButton

            Keyboard.Spacebar ->
                if press.repeat then
                    ( model, NoOutMsg )

                else
                    button MediaViewer.Types.PlayButton

            _ ->
                ( model, NoOutMsg )


onTextInput : App.Event -> MediaViewer.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


click : Units.UiScale -> Coord Units.UiPixels -> List Item -> MediaViewer.Types.UiId -> Model -> Model
click scale window items id model =
    let
        area : Coord Units.UiPixels
        area =
            areaSize (selectedPicture items model) window
    in
    case id of
        MediaViewer.Types.PreviewList ->
            model

        MediaViewer.Types.Preview index ->
            select scale window items index model

        MediaViewer.Types.ImageArea ->
            model

        MediaViewer.Types.DeleteButton ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.PlayButton ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.SeekBar ->
            -- Main handles it (`startSeeking`), as the mouse goes down.
            model

        MediaViewer.Types.MapButton ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.DetailsViewport ->
            model

        MediaViewer.Types.ZoomInButton ->
            zoomAbout (centre area) zoomStep model

        MediaViewer.Types.ZoomOutButton ->
            zoomAbout (centre area) (1 / zoomStep) model

        MediaViewer.Types.ActualSizeButton ->
            zoomAbout (centre area) (1 / model.zoom) model

        MediaViewer.Types.FitButton ->
            case selectedPicture items model of
                Just picture ->
                    fit scale window picture model

                Nothing ->
                    model


{-| The item of Main's list shown, if one is.
-}
selectedItem : List Item -> Model -> Maybe Item
selectedItem items model =
    case selectedPicture items model of
        Just (Item item) ->
            Just item

        Just (Texture _) ->
            Nothing

        Nothing ->
            Nothing


{-| The recording shown, if one is.
-}
selectedRecording : List Item -> Model -> Maybe Ui.ScreenRecording
selectedRecording items model =
    case selectedItem items model of
        Just (Recording recording) ->
            Just (LargeData.get recording)

        Just (SavedPicture _) ->
            Nothing

        Nothing ->
            Nothing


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
playOrPause : Maybe Time.Posix -> List Item -> Model -> Model
playOrPause now items model =
    case selectedRecording items model of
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
onFrame : Maybe Time.Posix -> List Item -> Model -> Model
onFrame now items model =
    case model.playingSince of
        Just _ ->
            case selectedRecording items model of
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
startSeeking : Maybe Time.Posix -> List Item -> { windowWidth : Int, x : Int } -> Model -> Model
startSeeking now items mouse model =
    seek now items mouse { model | seeking = True }


{-| The mouse moved, in the window or out of it.
-}
seek : Maybe Time.Posix -> List Item -> { windowWidth : Int, x : Int } -> Model -> Model
seek now items { windowWidth, x } model =
    case ( model.seeking, selectedRecording items model ) of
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
            Coord.xRaw (areaSize Nothing (Coord.xy windowWidth 0))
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
keepInSight : Units.UiScale -> Coord Units.UiPixels -> List Item -> Model -> Model
keepInSight scale window items model =
    case selectedPicture items model of
        Just picture ->
            let
                ( w, h ) =
                    pictureSize picture

                ( areaW, areaH ) =
                    toFloats (areaSize (Just picture) window)

                keep =
                    32

                limit size areaLength =
                    clamp (keep - size * model.zoom * uiPerScreenPixel scale) (areaLength - keep)
            in
            { model | offset = Tuple.mapBoth (limit w areaW) (limit h areaH) model.offset }

        Nothing ->
            model


toFloats : Coord units -> ( Float, Float )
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
fit : Units.UiScale -> Coord Units.UiPixels -> Picture -> Model -> Model
fit scale window picture model =
    let
        area : Coord Units.UiPixels
        area =
            areaSize (Just picture) window

        -- The picture's size in UI pixels of this screen at a zoom of 1.
        ( w, h ) =
            pictureSize picture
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


{-| How many pixels a picture has across and down.
-}
pictureSize : Picture -> ( Float, Float )
pictureSize picture =
    case picture of
        Item (Recording recording) ->
            screenshotSize (Ui.frameAt 0 (LargeData.get recording))

        Item (SavedPicture saved) ->
            savedSize (LargeData.get saved.picture)

        Texture texture ->
            toFloats (textureSize texture)


savedSize : WebViewer.Picture.Picture -> ( Float, Float )
savedSize picture =
    ( toFloat picture.width, toFloat picture.height )


textureSize : Effect.Texture -> Coord units
textureSize texture =
    case texture of
        Effect.AtlasTexture ->
            Coord.xy Atlas.width Atlas.height

        Effect.ImageTexture ->
            Coord.xy ImageCache.textureSize ImageCache.textureSize


textureName : Effect.Texture -> String
textureName texture =
    case texture of
        Effect.AtlasTexture ->
            "Texture atlas"

        Effect.ImageTexture ->
            "Image texture"


{-| A screenshot's size in pixels of the screen it was taken on.
-}
screenshotSize : Ui.Screenshot -> ( Float, Float )
screenshotSize screenshot =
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


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen ]


{-| The viewer's window, filling a window of the given size (UI pixels). The offset (minutes from
UTC) is for the time the screenshot shown was taken.
-}
view : UiId -> Ui.LazyCache UiId -> Maybe Int -> Units.UiScale -> Maybe Time.Posix -> Coord Units.UiPixels -> List Item -> Model -> Ui.Element UiId
view closeApp lazyCache utcOffsetMinutes scale now window items model =
    let
        selected : Maybe Picture
        selected =
            selectedPicture items model

        area : Coord Units.UiPixels
        area =
            areaSize selected window

        recordingShown : Maybe Ui.ScreenRecording
        recordingShown =
            selectedRecording items model

        -- Milliseconds into the recording shown.
        position =
            case recordingShown of
                Just recording ->
                    positionAt now (Ui.recordingLength recording) model

                Nothing ->
                    0

        header =
            Ui.leftAndRight
                (Units.ui (Coord.xRaw window - 2 * windowPadding))
                (Ui.row
                    gap
                    [ headerButton MediaViewer.Types.ZoomOutButton "-"
                    , headerButton MediaViewer.Types.ZoomInButton "+"
                    , headerButton MediaViewer.Types.ActualSizeButton "100% (1)"
                    , headerButton MediaViewer.Types.FitButton "Fit (0)"
                    , Ui.el
                        { pad = Ui.padXY 6 3, style = Ui.NoBorderOrFill }
                        (text
                            (case selected of
                                Just picture ->
                                    String.fromInt (round (model.zoom * 100))
                                        ++ "%, "
                                        ++ description utcOffsetMinutes picture

                                Nothing ->
                                    ""
                            )
                        )
                    ]
                )
                (Ui.row gap
                    ((case selectedItem items model of
                        Just _ ->
                            [ Ui.button
                                { id = UiId.MediaViewer MediaViewer.Types.DeleteButton, pad = Ui.padXY 6 3 }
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
                [ previewList lazyCache scale (Coord.yRaw area + gap + controlsHeight) items model
                , Ui.column gap
                    [ imageArea lazyCache scale area selected position model
                    , controls (Coord.xRaw window) area recordingShown position model
                    ]
                , case selectedItem items model of
                    Just (SavedPicture saved) ->
                        details utcOffsetMinutes (Coord.yRaw area + gap + controlsHeight) saved

                    Just (Recording _) ->
                        Ui.empty

                    Nothing ->
                        Ui.empty
                ]
            ]
        )


{-| When a screenshot was taken, a saved picture's name, or which texture it is.
-}
description : Maybe Int -> Picture -> String
description utcOffsetMinutes picture =
    case picture of
        Item (Recording recording) ->
            "taken " ++ Clock.toString utcOffsetMinutes (Ui.frameAt 0 (LargeData.get recording)).frame.time

        Item (SavedPicture saved) ->
            shortened 60 saved.name

        Texture texture ->
            let
                ( w, h ) =
                    Coord.toTuple (textureSize texture)
            in
            textureName texture ++ ", " ++ String.fromInt w ++ " x " ++ String.fromInt h


shortened : Int -> String -> String
shortened length string =
    if String.length string > length then
        String.left (length - 3) string ++ "..."

    else
        string


{-| What a saved picture's file says about itself, and where it was saved from.
-}
details : Maybe Int -> Int -> SavedPictures.SavedPicture -> Ui.Element UiId
details utcOffsetMinutes height saved =
    let
        info : PictureInfo.Info
        info =
            saved.info

        shown : WebViewer.Picture.Picture
        shown =
            LargeData.get saved.picture

        wrapped : Sprite.Font -> String -> Ui.Element UiId
        wrapped font string =
            Ui.customTextWrapped Sprite.Small
                -- The scroll bar goes over the right of what is in the viewport.
                (Units.ui (detailsWidth - 6 - 16))
                [ { text = string, color = Color.textColor, font = font, decorations = [], link = Nothing } ]

        -- A name, and what it is on the lines under it.
        detail : String -> String -> Ui.Element UiId
        detail name value =
            if value == "" then
                Ui.empty

            else
                Ui.column 0 [ Ui.colorText Color.dimTextColor name, wrapped (Sprite.Sans Sprite.Regular) value ]

        said : String -> Maybe String -> Ui.Element UiId
        said name value =
            detail name (Maybe.withDefault "" value)

        exposure : String
        exposure =
            [ Maybe.map exposureText info.exposure
            , Maybe.map (\number -> "f/" ++ rounded 1 number) info.fNumber
            , Maybe.map (\iso -> "ISO " ++ String.fromInt iso) info.iso
            , Maybe.map (\length -> rounded 1 (Length.inMillimeters length) ++ " mm") info.focalLength
            ]
                |> List.filterMap identity
                |> String.join ", "

        format : String
        format =
            case info.format of
                PictureInfo.Jpeg ->
                    "JPEG"

                PictureInfo.Png ->
                    "PNG"

                PictureInfo.WebP ->
                    "WebP"
    in
    Ui.viewport
        { id = UiId.MediaViewer MediaViewer.Types.DetailsViewport, viewportHeight = Units.ui height }
        (Ui.el { pad = Ui.padXY 6 4, style = Ui.NoBorderOrFill }
            (Ui.column 8
                [ wrapped (Sprite.Sans Sprite.Bold) (Maybe.withDefault saved.name info.title)
                , case info.location of
                    Just location ->
                        Ui.column 4
                            [ detail "Taken at" (locationText location)
                            , headerButton MediaViewer.Types.MapButton "Show on map"
                            ]

                    Nothing ->
                        Ui.empty
                , said "Taken" info.taken
                , said "Description" info.description
                , detail "On the page" saved.description
                , said "Camera" info.camera
                , said "Lens" info.lens
                , detail "Exposure" exposure
                , said "Author" info.author
                , said "Copyright" info.copyright
                , said "Software" info.software
                , detail "Size"
                    (dimensions info.width info.height
                        ++ (" " ++ format ++ ", ")
                        ++ fileSizeText saved.fileSize
                        ++ (if shown.width < info.width then
                                ", shown at " ++ dimensions shown.width shown.height

                            else
                                ""
                           )
                    )
                , detail "Saved" (Clock.toString utcOffsetMinutes saved.savedAt)
                , detail "From" saved.address
                ]
            )
            |> Ui.left (Units.ui detailsWidth)
        )


dimensions : Int -> Int -> String
dimensions width height =
    String.fromInt width ++ " x " ++ String.fromInt height


{-| As photographers write it: "1/75 s", or "2.5 s" from about a second up.
-}
exposureText : Duration -> String
exposureText exposure =
    let
        seconds : Float
        seconds =
            Duration.inSeconds exposure
    in
    if seconds < 0.7 then
        "1/" ++ String.fromInt (round (1 / seconds)) ++ " s"

    else
        rounded 1 seconds ++ " s"


fileSizeText : Int -> String
fileSizeText bytes =
    if bytes < 1000000 then
        String.fromInt (max 1 (round (toFloat bytes / 1000))) ++ " KB"

    else
        rounded 1 (toFloat bytes / 1000000) ++ " MB"


{-| "43.46745° N, 11.88513° E, 130 m above the sea". The fifth decimal is about a metre.
-}
locationText : PictureInfo.Location -> String
locationText { lat, lon, altitude } =
    let
        side : String -> String -> Float -> String
        side positive negative number =
            rounded 5 (abs number)
                ++ "° "
                ++ (if number < 0 then
                        negative

                    else
                        positive
                   )
    in
    side "N" "S" lat
        ++ ", "
        ++ side "E" "W" lon
        ++ (case altitude of
                Just height ->
                    ", "
                        ++ String.fromInt (abs (round (Length.inMeters height)))
                        ++ (if Quantity.lessThanZero height then
                                " m below the sea"

                            else
                                " m above the sea"
                           )

                Nothing ->
                    ""
           )


{-| A number with at most this many decimals.
-}
rounded : Int -> Float -> String
rounded decimals number =
    let
        scale : Float
        scale =
            toFloat (10 ^ decimals)
    in
    String.fromFloat (toFloat (round (number * scale)) / scale)


{-| Under the picture: a recording's Play button, seek bar and time.
-}
controls : Int -> Coord Units.UiPixels -> Maybe Ui.ScreenRecording -> Int -> Model -> Ui.Element UiId
controls windowWidth area recordingShown position model =
    let
        spacer =
            Ui.triangles { size = Coord.xy (Coord.xRaw area) controlsHeight, triangles = [] }
    in
    case recordingShown of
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
    headerButton MediaViewer.Types.PlayButton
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
    Ui.elWithId (UiId.MediaViewer MediaViewer.Types.SeekBar)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles
            { size = Coord.xy width height
            , triangles =
                rect (Color.recordingSeekBarColor False) 0 (toFloat width)
                    ++ rect (Color.recordingSeekBarColor True) 0 played
                    ++ rect Color.textColor (clamp 0 (toFloat width - 3) (played - 1)) 3
            }
        )


headerButton : MediaViewer.Types.UiId -> String -> Ui.Element UiId
headerButton id label =
    Ui.button { id = UiId.MediaViewer id, pad = Ui.padXY 6 3 } (text label)


closeButton : UiId -> Ui.Element UiId
closeButton closeApp =
    Ui.button { id = closeApp, pad = Ui.padXY 6 3 } (text "Close")


text : String -> Ui.Element UiId
text =
    Ui.text


previewList : Ui.LazyCache UiId -> Units.UiScale -> Int -> List Item -> Model -> Ui.Element UiId
previewList lazyCache scale height items model =
    Ui.viewport
        { id = UiId.MediaViewer MediaViewer.Types.PreviewList
        , viewportHeight = Units.ui height
        }
        (Ui.column
            gap
            (List.indexedMap (preview lazyCache scale model) (pictures items)
                ++ (if List.isEmpty items then
                        [ nothingYet ]

                    else
                        []
                   )
            )
        )


nothingYet : Ui.Element UiId
nothingYet =
    Ui.el
        { pad = Ui.padXY buttonPadding buttonPadding, style = Ui.NoBorderOrFill }
        (Ui.customTextWrapped Sprite.Small
            (Units.ui (Coord.xRaw previewSize))
            [ { text = "No screenshots or saved pictures yet. Print Screen takes a screenshot; holding it for a second records the screen until it is pressed again. Pictures in the Web viewer and other apps have a Save button while the mouse is over them."
              , color = Color.textColor
              , font = Sprite.Sans Sprite.Regular
              , decorations = []
              , link = Nothing
              }
            ]
        )


preview : Ui.LazyCache UiId -> Units.UiScale -> Model -> Int -> Picture -> Ui.Element UiId
preview lazyCache scale model index picture =
    Ui.selectableButton
        { id = UiId.MediaViewer (MediaViewer.Types.Preview index), pad = Ui.padXY buttonPadding buttonPadding }
        (model.selected == Just index)
        (case picture of
            Item (Recording recording) ->
                Ui.lazy2 lazyCache previewRecording scale recording

            Item (SavedPicture saved) ->
                previewSaved scale saved

            Texture texture ->
                labelled
                    -- At the bottom, as the image texture fills from the top.
                    (Coord.xy 2 (Coord.yRaw previewSize - 24))
                    (textureName texture)
                    (previewPicture scale (toFloats (textureSize texture)) (textureTriangles texture))
        )


{-| A saved picture, small, saying so if it is known where it was taken.
-}
previewSaved : Units.UiScale -> SavedPictures.SavedPicture -> Ui.Element UiId
previewSaved scale saved =
    let
        picture : WebViewer.Picture.Picture
        picture =
            LargeData.get saved.preview

        small : Ui.Element UiId
        small =
            previewPicture scale (savedSize picture) (savedTriangles picture)
    in
    case saved.info.location of
        Just _ ->
            labelled (Coord.xy 2 2) "Has a location" small

        Nothing ->
            small


{-| A saved picture's pixels, without the transparent ones that fill out its chunks.
-}
savedTriangles : WebViewer.Picture.Picture -> List (Sprite.Triangle Units.DevicePixels)
savedTriangles picture =
    let
        ( width, height ) =
            savedSize picture
    in
    Sprite.image picture.image |> Sprite.clipTo { left = 0, top = 0, right = width, bottom = height }


{-| The first frame of a screenshot or recording, small, with a recording's length over it.
-}
previewRecording : Units.UiScale -> LargeData Ui.ScreenRecording -> Ui.Element UiId
previewRecording scale largeRecording =
    let
        recording =
            LargeData.get largeRecording

        length =
            Ui.recordingLength recording

        firstFrame =
            Ui.frameAt 0 recording

        small =
            previewPicture scale (screenshotSize firstFrame) (Ui.screenshotView firstFrame)
    in
    if length > 0 then
        labelled (Coord.xy 2 2) ("Recording " ++ clock length) small

    else
        small


{-| A preview with a few words over it, at this place.
-}
labelled : Coord Units.UiPixels -> String -> Ui.Element UiId -> Ui.Element UiId
labelled position label small =
    Ui.inFront
        [ ( Coord.origin, small )
        , ( position
          , Ui.el { pad = Ui.padXY 4 1, style = Ui.FillOnly Color.recordingBackgroundColor }
                (Ui.colorText Color.textColor label)
          )
        ]


{-| A picture of this size (in its own pixels, as the triangles are), as big as fits in a preview.
-}
previewPicture : Units.UiScale -> ( Float, Float ) -> List (Sprite.Triangle Units.DevicePixels) -> Ui.Element UiId
previewPicture scale ( w, h ) triangles =
    let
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
            , triangles = pictureTriangles scale zoom ( 0, 0 ) size triangles
            }
        )


imageArea : Ui.LazyCache UiId -> Units.UiScale -> Coord Units.UiPixels -> Maybe Picture -> Int -> Model -> Ui.Element UiId
imageArea lazyCache scale area selected position model =
    Ui.elWithId
        (UiId.MediaViewer MediaViewer.Types.ImageArea)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (case selected of
            Just (Item (SavedPicture saved)) ->
                Ui.lazy3 lazyCache
                    savedInArea
                    ( scale, area )
                    ( model.zoom, model.offset )
                    saved.picture

            Just (Item (Recording recording)) ->
                Ui.lazy3 lazyCache
                    recordingInArea
                    ( scale, area )
                    ( model.zoom, model.offset )
                    ( recording, position )

            Just (Texture texture) ->
                inArea area (pictureTriangles scale model.zoom model.offset area (textureTriangles texture))

            Nothing ->
                inArea area []
        )


savedInArea : ( Units.UiScale, Coord Units.UiPixels ) -> ( Float, ( Float, Float ) ) -> LargeData WebViewer.Picture.Picture -> Ui.Element UiId
savedInArea ( scale, area ) ( zoom, offset ) picture =
    savedTriangles (LargeData.get picture)
        |> pictureTriangles scale zoom offset area
        |> inArea area


{-| The frame of the recording `position` milliseconds into it.
-}
recordingInArea : ( Units.UiScale, Coord Units.UiPixels ) -> ( Float, ( Float, Float ) ) -> ( LargeData Ui.ScreenRecording, Int ) -> Ui.Element UiId
recordingInArea ( scale, area ) ( zoom, offset ) ( recording, position ) =
    Ui.frameAt position (LargeData.get recording)
        |> Ui.screenshotView
        |> pictureTriangles scale zoom offset area
        |> inArea area


{-| The area the picture is shown in, with these triangles on its background.
-}
inArea : Coord Units.UiPixels -> List (Sprite.Triangle Units.UiPixels) -> Ui.Element UiId
inArea area triangles =
    Ui.triangles
        { size = area
        , triangles =
            Sprite.rectangle (Color.rgb255 60 60 60) { topLeft = Coord.origin, bottomRight = area } Coord.origin area
                ++ triangles
        }


{-| A quad showing the whole of a texture, corner to corner. The atlas only holds how much of
each pixel is covered, so it shows as white shapes.
-}
textureTriangles : Effect.Texture -> List (Sprite.Triangle Units.DevicePixels)
textureTriangles texture =
    let
        quad =
            Sprite.atlasRectangle Color.white Coord.origin (textureSize texture) ( 0, 0 )
    in
    case texture of
        Effect.AtlasTexture ->
            quad

        Effect.ImageTexture ->
            List.map (Sprite.fromImageTexture ( 0, 0 )) quad


{-| A picture (made in its own pixels) drawn on a screen with the given UI scale, `zoom` of its
pixels for each of the picture's, with its top left corner at the given point of a box of the
given size, and cut off at the box.
-}
pictureTriangles : Units.UiScale -> Float -> ( Float, Float ) -> Coord Units.UiPixels -> List (Sprite.Triangle Units.DevicePixels) -> List (Sprite.Triangle Units.UiPixels)
pictureTriangles scale zoom offset box triangles =
    let
        ( boxW, boxH ) =
            toFloats box
    in
    -- The picture is in its own pixels, the box in UI pixels of this screen.
    triangles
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
