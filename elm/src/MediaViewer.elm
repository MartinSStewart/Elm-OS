module MediaViewer exposing
    ( Item(..)
    , Model
    , OutMsg(..)
    , audio
    , dragged
    , init
    , isPlayingAt
    , itemAdded
    , itemRemoved
    , itemsRemoved
    , keepInSight
    , onAppClose
    , onAppOpen
    , onClick
    , onFrame
    , onKey
    , onSlide
    , onTextInput
    , openVideo
    , refit
    , scrolledBy
    , selectItem
    , startDragging
    , stopDragging
    , videoFiles
    , view
    , wheel
    , windowSizes
    )

{-| The media viewer app: a list of previews of the screenshots, screen recordings and pictures
saved from the web and videos so far (Main's `media`, newest first) and then of the texture atlas everything is drawn
from, and the one picked, which can be dragged around and zoomed. A recording or a video plays (Play, or Space) and has a
bar to move through it; a screenshot is a recording of one frame.

A screenshot is the UI as it was, so it is drawn again, as the screen it was taken on
drew it (with that screen's UI scale, so with the same glyphs), and then scaled: the
picture's pixels are that screen's pixels, and a zoom of 1 puts each on one pixel of the
screen showing it, where it looks as it did. From 2 up they are sampled by the nearest
pixel, so they show as the blocks they are; below that, they are blended, except for what
was already in blocks on the screen (`Sprite.sampledForZoom`).

A saved picture (SavedPictures.elm) shows with what its file says about itself beside it, and if that
includes where it was taken, a button that shows the place in the World map app.

A video is an MP4 file that was added by its address (MediaViewer.Videos), from a link in another app, or by Syncthing.
It goes on from where it was left.

The atlas is a quad showing all of it, as it is now, one of its pixels to a pixel of the picture.

-}

import App
import Atlas
import Audio exposing (Audio)
import Clock
import Color
import Coord exposing (Coord)
import Duration exposing (Duration)
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Length
import MediaViewer.Types
import MediaViewer.Videos
import Nonempty exposing (Nonempty(..))
import PanZoom
import PictureInfo
import Quantity
import SavedPictures
import SeqDict exposing (SeqDict)
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units
import VideoFile exposing (VideoFile)
import VideoFile.FileId
import WebViewer.Picture


type alias Model =
    { -- The picture shown: its place in `pictures`.
      selected : Maybe Int

    -- Pixels of the screen showing it for each pixel of the picture: 1 is its actual size.
    , zoom : Float

    -- Where the picture's top left corner is, from the top left corner of its area, in UI pixels.
    , offset : ( Float, Float )

    -- The picture is as big as fits, and stays so when the window's size changes.
    , isFit : Bool

    -- The mouse button is down on the picture, and moving the mouse moves the picture.
    , dragging : Bool

    -- Delete was pressed once: pressing it again deletes the picture shown.
    , deleting : Bool

    -- Where the recording or video shown is, in milliseconds from its start, as of `playingSince`
    -- (when it started playing), or for good if it isn't playing.
    , position : Int
    , playingSince : Maybe Time.Posix

    -- Where each video was left (milliseconds), by its file's id.
    , leftOff : SeqDict VideoFile.FileId.FileId Int
    , videos : MediaViewer.Videos.Model
    }


init : Model
init =
    { selected = Nothing
    , zoom = 1
    , offset = ( 0, 0 )
    , isFit = True
    , dragging = False
    , deleting = False
    , position = 0
    , playingSince = Nothing
    , leftOff = SeqDict.empty
    , videos = MediaViewer.Videos.init
    }


{-| What Main's list holds.
-}
type Item
    = Recording (LargeData Ui.ScreenRecording)
    | SavedPicture SavedPictures.SavedPicture
    | Video MediaViewer.Videos.Video


{-| What the viewer can show.
-}
type Picture
    = Item Item
    | TextureAtlas


{-| Everything in the list, in order: Main's list (newest first), then the atlas. So an item
has the same place here as in Main's list.
-}
pictures : List Item -> List Picture
pictures items =
    List.map Item items ++ [ TextureAtlas ]


{-| The picture shown. None is while the panel for adding videos is there.
-}
selectedPicture : List Item -> Model -> Maybe Picture
selectedPicture items model =
    if model.videos.isOpen then
        Nothing

    else
        case model.selected of
            Just index ->
                case nth index items of
                    Just item ->
                        Just (Item item)

                    Nothing ->
                        -- The atlas is after the last item.
                        if index == List.length items then
                            Just TextureAtlas

                        else
                            Nothing

            Nothing ->
                Nothing


zoomLimits : PanZoom.Limits
zoomLimits =
    { min = 1 / 32, max = 32 }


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
    Coord.yRaw (Ui.size (headerButton MediaViewer.Types.DeleteButton "Delete"))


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

                Just (Item (Video _)) ->
                    0

                Just TextureAtlas ->
                    0

                Nothing ->
                    0
    in
    Coord.xy
        (max 1 (Coord.xRaw window - 2 * windowPadding - listWidth - gap - besideIt))
        (max 1 (Coord.yRaw window - 2 * windowPadding - headerHeight - controlsHeight - 2 * gap))



-- UPDATE


{-| An item was added at the front of the list (given with it): the one shown is one place
further on, and if none was, or the viewer isn't open, it shows the new one. A video that comes while the panel for
adding them is there is shown too.
-}
itemAdded : { isOpen : Bool, scale : Units.UiScale, window : Coord Units.UiPixels } -> List Item -> Model -> Model
itemAdded { isOpen, scale, window } items model =
    let
        isWaitedFor : Bool
        isWaitedFor =
            case List.head items of
                Just (Video _) ->
                    model.videos.isOpen

                Just (Recording _) ->
                    False

                Just (SavedPicture _) ->
                    False

                Nothing ->
                    False
    in
    if isOpen && isWaitedFor then
        select scale window items 0 model

    else if isOpen then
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
            if selected == index && not model.videos.isOpen then
                deleted scale window items index { model | deleting = False, dragging = False }

            else if selected > index then
                { model | selected = Just (selected - 1) }

            else
                model

        Nothing ->
            model


{-| Many items were taken out by another app: those that aren't in `items` any more, of which `wasTaken` says which they
were in `before`.
-}
itemsRemoved :
    { scale : Units.UiScale, window : Coord Units.UiPixels, before : List Item, items : List Item }
    -> (Item -> Bool)
    -> Model
    -> Model
itemsRemoved { scale, window, before, items } wasTaken model =
    case model.selected of
        Just selected ->
            let
                index : Int
                index =
                    selected - List.length (List.filter wasTaken (List.take selected before))
            in
            if Maybe.map wasTaken (nth selected before) == Just True then
                select scale window items index { model | deleting = False, dragging = False }

            else
                { model | selected = Just index }

        Nothing ->
            model


{-| What the media viewer asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- Drop the item at this place in Main's list.
      DeleteItem Int
    | -- Download the video at this address, with a number for the download.
      Download Int String
    | -- Show this picture in the World map app, where it was taken.
      ShowOnMap SavedPictures.SavedPicture PictureInfo.Location
    | -- The list of previews scrolls to show this part of it (UI pixels).
      ShowInList { top : Int, bottom : Int, height : Int }


{-| The window opened: with nothing picked, it shows the newest screenshot. Takes what `onClick`
does.
-}
onAppOpen : Units.UiScale -> List Item -> App.Event MediaViewer.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen scale items event model =
    ( case model.selected of
        Just _ ->
            { model | dragging = False }

        Nothing ->
            select scale event.size items 0 { model | dragging = False }
    , NoOutMsg
    )


{-| The window closed: a drag in progress ends, and what plays stops.
-}
onAppClose : List Item -> App.Event MediaViewer.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose items event model =
    let
        paused : Model
        paused =
            pause event.time items model
    in
    ( { paused | dragging = False, deleting = False }, NoOutMsg )


{-| A click on one of the viewer's buttons. Takes the UI scale of the screen the viewer is
on and the screenshots.
-}
onClick :
    Units.UiScale
    -> List Item
    -> App.Event MediaViewer.Types.UiId
    -> MediaViewer.Types.UiId
    -> Model
    -> ( Model, OutMsg )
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

                Just (Video _) ->
                    ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        MediaViewer.Types.Preview index ->
            ( pause event.time items model |> select scale event.size items index, NoOutMsg )

        MediaViewer.Types.AddVideoButton ->
            if model.videos.isOpen then
                ( select scale event.size items (Maybe.withDefault 0 model.selected) model, NoOutMsg )

            else
                ( openPanel event.time items model, NoOutMsg )

        MediaViewer.Types.AddButton ->
            case MediaViewer.Videos.typedAddress model.videos of
                Just url ->
                    openVideo scale event.size event.time items url model

                Nothing ->
                    ( model, NoOutMsg )

        MediaViewer.Types.FilmButton index ->
            case MediaViewer.Videos.filmAt index of
                Just url ->
                    openVideo scale event.size event.time items url model

                Nothing ->
                    ( model, NoOutMsg )

        _ ->
            ( click scale event.size items id model, NoOutMsg )


{-| The panel for adding videos takes the picture's place, and what plays stops.
-}
openPanel : Maybe Time.Posix -> List Item -> Model -> Model
openPanel now items model =
    let
        paused : Model
        paused =
            pause now items model

        videos : MediaViewer.Videos.Model
        videos =
            paused.videos
    in
    { paused | videos = { videos | isOpen = True } }


{-| Shows the video at this address, or downloads it if it isn't in the list yet.
-}
openVideo :
    Units.UiScale
    -> Coord Units.UiPixels
    -> Maybe Time.Posix
    -> List Item
    -> String
    -> Model
    -> ( Model, OutMsg )
openVideo scale window now items url model =
    case List.indexedMap Tuple.pair items |> List.filter (\( _, item ) -> videoAddress item == Just url) of
        ( index, _ ) :: _ ->
            ( selectItem scale window now items index model, NoOutMsg )

        [] ->
            let
                opened : Model
                opened =
                    openPanel now items model

                ( videos, download ) =
                    MediaViewer.Videos.startDownload url opened.videos
            in
            ( { opened | videos = videos }
            , case download of
                Just number ->
                    Download number url

                Nothing ->
                    NoOutMsg
            )


videoAddress : Item -> Maybe String
videoAddress item =
    case item of
        Video video ->
            Just video.url

        Recording _ ->
            Nothing

        SavedPicture _ ->
            Nothing


{-| The files of the videos in the list (Main.videoFiles).
-}
videoFiles : List Item -> List VideoFile
videoFiles items =
    List.filterMap
        (\item ->
            case item of
                Video video ->
                    Just video.file

                Recording _ ->
                    Nothing

                SavedPicture _ ->
                    Nothing
        )
        items


{-| The sound of the video that plays (`Persist.Config`'s `audio`).
-}
audio : List Item -> App.AppAudio Model
audio items =
    App.AppAudio (soundNow items)


soundNow : List Item -> Model -> Audio
soundNow items model =
    case ( model.playingSince, selectedVideo items model |> Maybe.andThen (\video -> VideoFile.audio video.file) ) of
        ( Just since, Just sound ) ->
            Audio.audioWithConfig
                { loop = Nothing, startAt = Duration.milliseconds (toFloat model.position) }
                (Audio.fromFile sound)
                since

        _ ->
            Audio.silence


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
selectItem : Units.UiScale -> Coord Units.UiPixels -> Maybe Time.Posix -> List Item -> Int -> Model -> Model
selectItem scale window now items index model =
    pause now items { model | deleting = False, dragging = False } |> select scale window items index


{-| Shows the picture at this place in the list (or the nearest there is), all of it, and a video where it was left. The
panel for adding videos goes. (`pause` first, if what was shown before is still in the list.)
-}
select : Units.UiScale -> Coord Units.UiPixels -> List Item -> Int -> Model -> Model
select scale window items index model =
    let
        nearest =
            clamp 0 (List.length (pictures items) - 1) index

        videos : MediaViewer.Videos.Model
        videos =
            model.videos

        stopped : Model
        stopped =
            { model | position = 0, playingSince = Nothing, videos = { videos | isOpen = False } }
    in
    case nth nearest (pictures items) of
        Just picture ->
            fit scale
                window
                picture
                { stopped
                    | selected = Just nearest
                    , position =
                        case picture of
                            Item (Video video) ->
                                SeqDict.get (VideoFile.id video.file) model.leftOff |> Maybe.withDefault 0

                            Item (Recording _) ->
                                0

                            Item (SavedPicture _) ->
                                0

                            TextureAtlas ->
                                0
                }

        Nothing ->
            { stopped | selected = Nothing }


{-| A key: the arrows, Home and End pick another picture, and the others are the buttons'
(+ and - zoom, 1 is 100%, 0 is Fit, and Delete, pressed twice, deletes). Left and Right go back and forward in a
video. Takes what `onClick` does.
-}
onKey : Units.UiScale -> List Item -> App.Event MediaViewer.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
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
                    pause event.time items { model | deleting = False } |> select scale event.size items index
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

        -- `by` steps of 5 seconds in a video, or places down the list.
        skip by =
            case selectedVideo items model of
                Just video ->
                    ( goTo event.time items (positionAt event.time (videoLength video) model + by * 5000) model
                    , NoOutMsg
                    )

                Nothing ->
                    move by
    in
    if event.ctrl || event.alt then
        ( model, NoOutMsg )

    else if model.videos.isOpen && event.focus == Just MediaViewer.Types.AddressInput then
        if press.key == Keyboard.Enter then
            button MediaViewer.Types.AddButton

        else
            ( model, NoOutMsg )

    else
        case press.key of
            Keyboard.ArrowUp ->
                move -1

            Keyboard.ArrowLeft ->
                skip -1

            Keyboard.ArrowDown ->
                move 1

            Keyboard.ArrowRight ->
                skip 1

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


{-| The seek bar was moved: the recording or video goes there.
-}
onSlide : List Item -> App.Event MediaViewer.Types.UiId -> MediaViewer.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide items event id level model =
    case id of
        MediaViewer.Types.SeekBar ->
            ( seek event.time items level model, NoOutMsg )

        MediaViewer.Types.PreviewList ->
            ( model, NoOutMsg )

        MediaViewer.Types.Preview _ ->
            ( model, NoOutMsg )

        MediaViewer.Types.ImageArea ->
            ( model, NoOutMsg )

        MediaViewer.Types.ZoomInButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.ZoomOutButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.ActualSizeButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.FitButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.DeleteButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.PlayButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.DetailsViewport ->
            ( model, NoOutMsg )

        MediaViewer.Types.MapButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.AddVideoButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.AddressInput ->
            ( model, NoOutMsg )

        MediaViewer.Types.AddButton ->
            ( model, NoOutMsg )

        MediaViewer.Types.FilmButton _ ->
            ( model, NoOutMsg )


onTextInput : App.Event MediaViewer.Types.UiId -> MediaViewer.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id string model =
    if id == MediaViewer.Types.AddressInput then
        let
            videos : MediaViewer.Videos.Model
            videos =
                model.videos
        in
        ( { model | videos = { videos | address = string } }, NoOutMsg )

    else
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

        MediaViewer.Types.Preview _ ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.ImageArea ->
            model

        MediaViewer.Types.DeleteButton ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.PlayButton ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.SeekBar ->
            model

        MediaViewer.Types.MapButton ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.DetailsViewport ->
            model

        MediaViewer.Types.AddVideoButton ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.AddressInput ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.AddButton ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.FilmButton _ ->
            -- `onClick` handles it.
            model

        MediaViewer.Types.ZoomInButton ->
            PanZoom.zoomAbout zoomLimits (centre area) PanZoom.step { model | isFit = False }

        MediaViewer.Types.ZoomOutButton ->
            PanZoom.zoomAbout zoomLimits (centre area) (1 / PanZoom.step) { model | isFit = False }

        MediaViewer.Types.ActualSizeButton ->
            PanZoom.zoomAbout zoomLimits (centre area) (1 / model.zoom) { model | isFit = False }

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

        Just TextureAtlas ->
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

        Just (Video _) ->
            Nothing

        Nothing ->
            Nothing


{-| The video shown, if one is.
-}
selectedVideo : List Item -> Model -> Maybe MediaViewer.Videos.Video
selectedVideo items model =
    case selectedItem items model of
        Just (Video video) ->
            Just video

        Just (Recording _) ->
            Nothing

        Just (SavedPicture _) ->
            Nothing

        Nothing ->
            Nothing


videoLength : MediaViewer.Videos.Video -> Int
videoLength video =
    round (Duration.inMilliseconds (VideoFile.duration video.file))


{-| How long the recording or video shown is, in milliseconds, if one is.
-}
selectedLength : List Item -> Model -> Maybe Int
selectedLength items model =
    case selectedVideo items model of
        Just video ->
            Just (videoLength video)

        Nothing ->
            selectedRecording items model |> Maybe.map Ui.recordingLength


{-| Where the recording or video shown is at this time, in milliseconds from its start.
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


{-| What plays stops where it is, and if that is a video, it goes on from there when it is shown again (or from the
start, after its end).
-}
pause : Maybe Time.Posix -> List Item -> Model -> Model
pause now items model =
    case selectedLength items model of
        Just length ->
            let
                position : Int
                position =
                    positionAt now length model
            in
            { model
                | position = position
                , playingSince = Nothing
                , leftOff =
                    case selectedVideo items model of
                        Just video ->
                            SeqDict.insert (VideoFile.id video.file)
                                (if position >= length then
                                    0

                                 else
                                    position
                                )
                                model.leftOff

                        Nothing ->
                            model.leftOff
            }

        Nothing ->
            { model | playingSince = Nothing }


{-| Play (from the start, if it is at the end) or pause the recording or video shown.
-}
playOrPause : Maybe Time.Posix -> List Item -> Model -> Model
playOrPause now items model =
    case selectedLength items model of
        Just length ->
            let
                position =
                    positionAt now length model
            in
            case model.playingSince of
                Just _ ->
                    pause now items model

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


{-| A frame: a recording or video that played to its end stops there.
-}
onFrame : Maybe Time.Posix -> List Item -> Model -> Model
onFrame now items model =
    case model.playingSince of
        Just _ ->
            case selectedLength items model of
                Just length ->
                    if positionAt now length model >= length then
                        { model | position = length, playingSince = Nothing }

                    else
                        model

                Nothing ->
                    { model | playingSince = Nothing }

        Nothing ->
            model


{-| Whether this is where a recording or video plays now.
-}
isPlayingAt : MediaViewer.Types.UiId -> Model -> Bool
isPlayingAt id model =
    id == MediaViewer.Types.ImageArea && model.playingSince /= Nothing


{-| The recording or video goes to this level (0 to 1) of it, and goes on playing if it was.
-}
seek : Maybe Time.Posix -> List Item -> Float -> Model -> Model
seek now items level model =
    case selectedLength items model of
        Just length ->
            goTo now items (round (level * toFloat length)) model

        Nothing ->
            model


{-| The same, to this many milliseconds from its start.
-}
goTo : Maybe Time.Posix -> List Item -> Int -> Model -> Model
goTo now items position model =
    case selectedLength items model of
        Just length ->
            { model
                | position = clamp 0 length position
                , playingSince =
                    case model.playingSince of
                        Just _ ->
                            now

                        Nothing ->
                            Nothing
            }

        Nothing ->
            model


{-| How wide the seek bar is in a window this wide (UI pixels): what the Play button and the time
leave.
-}
seekBarWidth : Bool -> Int -> Int -> Int
seekBarWidth playing length windowWidth =
    max
        1
        (Coord.xRaw (areaSize Nothing (Coord.xy windowWidth 0))
            - Coord.xRaw (Ui.size (playButton playing))
            - timeWidth length
            - (2 * gap)
        )


{-| The time shown after the seek bar is at most this wide.
-}
timeWidth : Int -> Int
timeWidth length =
    Coord.xRaw (Ui.size (text (timeText length length)))


{-| With tenths of a second, up to a minute of recording or video.
-}
timeText : Int -> Int -> String
timeText position length =
    if length < 60000 then
        clock position ++ " / " ++ clock length

    else
        Clock.longClock position ++ " / " ++ Clock.longClock length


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
    PanZoom.wheel zoomLimits (toFloats mouse) clicks { model | isFit = False }


{-| Two fingers on the touchpad moved over the picture by this many UI pixels across and down,
or they pinched by this factor (PanZoom.scrolled).
-}
scrolledBy : Coord Units.UiPixels -> ( Float, Float ) -> Float -> Model -> Model
scrolledBy mouse delta pinch model =
    PanZoom.scrolled zoomLimits (toFloats mouse) delta pinch { model | isFit = False }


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
        PanZoom.moved (toFloats by) { model | isFit = by == Coord.origin && model.isFit }

    else
        model


{-| Zooms to the whole picture in the area, in the middle, on a screen with the given UI
scale.
-}
fit : Units.UiScale -> Coord Units.UiPixels -> Picture -> Model -> Model
fit scale window picture model =
    PanZoom.fit
        zoomLimits
        (toFloats (areaSize (Just picture) window))
        -- The picture's size in UI pixels of this screen at a zoom of 1.
        (pictureSize picture
            |> Tuple.mapBoth (\x -> x * uiPerScreenPixel scale) (\y -> y * uiPerScreenPixel scale)
        )
        { model | isFit = True }


{-| A picture that is as big as fits stays so in a window whose size has changed.
-}
refit : Units.UiScale -> Coord Units.UiPixels -> List Item -> Model -> Model
refit scale window items model =
    case ( model.isFit, selectedPicture items model ) of
        ( True, Just picture ) ->
            fit scale window picture model

        _ ->
            model


{-| How many pixels a picture has across and down.
-}
pictureSize : Picture -> ( Float, Float )
pictureSize picture =
    case picture of
        Item (Recording recording) ->
            screenshotSize (Ui.frameAt 0 (LargeData.get recording))

        Item (SavedPicture saved) ->
            savedSize (LargeData.get saved.picture)

        Item (Video video) ->
            toFloats (videoPixels video)

        TextureAtlas ->
            toFloats atlasSize


videoPixels : MediaViewer.Videos.Video -> Coord units
videoPixels video =
    let
        { width, height } =
            VideoFile.size video.file
    in
    Coord.xy width height


savedSize : WebViewer.Picture.Picture -> ( Float, Float )
savedSize picture =
    ( toFloat picture.width, toFloat picture.height )


atlasSize : Coord units
atlasSize =
    Coord.xy Atlas.width Atlas.height


atlasName : String
atlasName =
    "Texture atlas"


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
view :
    Ui.LazyCache UiId
    -> Maybe Int
    -> Units.UiScale
    -> Maybe Time.Posix
    -> Coord Units.UiPixels
    -> List Item
    -> Model
    -> Ui.Element UiId
view lazyCache utcOffsetMinutes scale now window items model =
    let
        selected : Maybe Picture
        selected =
            selectedPicture items model

        area : Coord Units.UiPixels
        area =
            areaSize selected window

        length : Maybe Int
        length =
            selectedLength items model

        -- Milliseconds into the recording or video shown.
        position =
            case length of
                Just length2 ->
                    positionAt now length2 model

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
                    (case selectedItem items model of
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
                )
    in
    Ui.el
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (Ui.column
            gap
            [ header
            , Ui.rowTop
                gap
                [ Ui.column gap
                    [ previewList lazyCache scale (Coord.yRaw area) items model
                    , Ui.selectableButton
                        { id = UiId.MediaViewer MediaViewer.Types.AddVideoButton, pad = Ui.padXY 6 3 }
                        model.videos.isOpen
                        (Ui.center2
                            (text
                                (case List.length model.videos.downloads of
                                    0 ->
                                        "Add video"

                                    count ->
                                        "Add video (" ++ String.fromInt count ++ " coming)"
                                )
                            )
                            { width = Just (listWidth - 12), height = Nothing }
                        )
                    ]
                , Ui.column gap
                    [ if model.videos.isOpen then
                        MediaViewer.Videos.view
                            (List.filterMap videoAddress items)
                            model.videos
                            { width = Just (Coord.xRaw area), height = Just (Coord.yRaw area) }

                      else
                        imageArea lazyCache scale area selected position model
                    , controls (Coord.xRaw window) area length position model
                    ]
                , case selectedItem items model of
                    Just (SavedPicture saved) ->
                        details utcOffsetMinutes (Coord.yRaw area + gap + controlsHeight) saved

                    Just (Recording _) ->
                        Ui.empty

                    Just (Video _) ->
                        Ui.empty

                    Nothing ->
                        Ui.empty
                ]
            ]
        )


{-| When a screenshot was taken, a saved picture's or video's name, or that it is the atlas.
-}
description : Maybe Int -> Picture -> String
description utcOffsetMinutes picture =
    case picture of
        Item (Recording recording) ->
            "taken " ++ Clock.toString utcOffsetMinutes (Ui.frameAt 0 (LargeData.get recording)).frame.time

        Item (SavedPicture saved) ->
            shortened 60 saved.name

        Item (Video video) ->
            shortened 60 video.title

        TextureAtlas ->
            let
                ( w, h ) =
                    Coord.toTuple atlasSize
            in
            atlasName ++ ", " ++ String.fromInt w ++ " x " ++ String.fromInt h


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


{-| Under the picture: a recording's or video's Play button, seek bar and time.
-}
controls : Int -> Coord Units.UiPixels -> Maybe Int -> Int -> Model -> Ui.Element UiId
controls windowWidth area maybeLength position model =
    let
        spacer =
            Ui.triangles { size = Coord.xy (Coord.xRaw area) controlsHeight, triangles = [] }
    in
    case maybeLength of
        Just length ->
            let
                playing =
                    model.playingSince /= Nothing
            in
            if length > 0 then
                Ui.row gap
                    [ playButton playing
                    , seekBar (seekBarWidth playing length windowWidth) position length
                    , text (timeText position length)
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


{-| How far the recording has played. It is in the middle of the row's height.
-}
seekBar : Int -> Int -> Int -> Ui.Element UiId
seekBar width position length =
    let
        slider : Ui.Element UiId
        slider =
            Ui.slider
                { id = UiId.MediaViewer MediaViewer.Types.SeekBar
                , width = Units.ui width
                , level = toFloat position / toFloat (max 1 length)
                }
    in
    Ui.el { pad = Ui.padXY 0 ((controlsHeight - Coord.yRaw (Ui.size slider)) // 2), style = Ui.NoBorderOrFill } slider


headerButton : MediaViewer.Types.UiId -> String -> Ui.Element UiId
headerButton id label =
    Ui.button { id = UiId.MediaViewer id, pad = Ui.padXY 6 3 } (text label)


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
            [ { text = "No screenshots or saved pictures yet. Print Screen takes a screenshot; holding it for a second records the screen until it is pressed again. Pictures in the Web viewer and other apps have a Save button while the mouse is over them. Videos come from the button below, or from links to MP4 files."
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
                previewSaved saved

            Item (Video video) ->
                previewVideo video

            TextureAtlas ->
                labelled
                    -- At the bottom, as the pictures there fill it from their top.
                    (Coord.xy 2 (Coord.yRaw previewSize - 24))
                    atlasName
                    (previewPicture scale (toFloats atlasSize) atlasTriangles)
        )


{-| A saved picture, small, saying so if it is known where it was taken.
-}
previewSaved : SavedPictures.SavedPicture -> Ui.Element UiId
previewSaved saved =
    let
        small : Ui.Element UiId
        small =
            Ui.picture { size = previewSize, picture = saved.preview }
    in
    case saved.info.location of
        Just _ ->
            labelled (Coord.xy 2 2) "Has a location" small

        Nothing ->
            small


{-| A video's title and length. Its picture would take a decoder for each video in the list.
-}
previewVideo : MediaViewer.Videos.Video -> Ui.Element UiId
previewVideo video =
    labelled
        (Coord.xy 2 2)
        ("Video " ++ Clock.longClock (videoLength video))
        (Ui.el
            { pad = Ui.noPadding, style = Ui.FillOnly Color.black }
            (Ui.center
                { size = previewSize }
                (Ui.customTextWrapped Sprite.Small
                    (Units.ui (Coord.xRaw previewSize - 12))
                    [ { text = shortened 50 video.title
                      , color = Color.white
                      , font = Sprite.Sans Sprite.Regular
                      , decorations = []
                      , link = Nothing
                      }
                    ]
                )
            )
        )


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


imageArea :
    Ui.LazyCache UiId
    -> Units.UiScale
    -> Coord Units.UiPixels
    -> Maybe Picture
    -> Int
    -> Model
    -> Ui.Element UiId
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

            Just (Item (Video video)) ->
                Sprite.video video.file (Duration.milliseconds (toFloat position)) (videoPixels video)
                    |> pictureTriangles scale model.zoom model.offset area
                    |> inArea area

            Just TextureAtlas ->
                inArea area (pictureTriangles scale model.zoom model.offset area atlasTriangles)

            Nothing ->
                inArea area []
        )


savedInArea :
    ( Units.UiScale, Coord Units.UiPixels )
    -> ( Float, ( Float, Float ) )
    -> LargeData WebViewer.Picture.Picture
    -> Ui.Element UiId
savedInArea ( scale, area ) ( zoom, offset ) picture =
    savedTriangles (LargeData.get picture)
        |> pictureTriangles scale zoom offset area
        |> inArea area


{-| The frame of the recording `position` milliseconds into it.
-}
recordingInArea :
    ( Units.UiScale, Coord Units.UiPixels )
    -> ( Float, ( Float, Float ) )
    -> ( LargeData Ui.ScreenRecording, Int )
    -> Ui.Element UiId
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


{-| A quad showing the whole texture atlas, corner to corner. Glyphs and sprites are white in it.
-}
atlasTriangles : List (Sprite.Triangle Units.DevicePixels)
atlasTriangles =
    Sprite.atlasRectangle Color.white Coord.origin atlasSize ( 0, 0 )


{-| A picture (made in its own pixels) drawn on a screen with the given UI scale, `zoom` of its
pixels for each of the picture's, with its top left corner at the given point of a box of the
given size, and cut off at the box.
-}
pictureTriangles :
    Units.UiScale
    -> Float
    -> ( Float, Float )
    -> Coord Units.UiPixels
    -> List (Sprite.Triangle Units.DevicePixels)
    -> List (Sprite.Triangle Units.UiPixels)
pictureTriangles scale zoom offset box triangles =
    let
        ( boxW, boxH ) =
            toFloats box

        -- A whole pixel of the screen, so that at 100% each of the picture's is on one (two
        -- fingers on a touchpad can move it by less than that).
        onPixel : Float -> Float
        onPixel position =
            toFloat (round (position / uiPerScreenPixel scale)) * uiPerScreenPixel scale
    in
    -- The picture is in its own pixels, the box in UI pixels of this screen.
    triangles
        |> Sprite.sampledForZoom zoom
        |> Sprite.scaleAndMove (zoom * uiPerScreenPixel scale) (Tuple.mapBoth onPixel onPixel offset)
        -- Without this, a screenshot of the viewer holds all there is in every preview, and in
        -- the previews in those.
        |> Sprite.withoutSpecks (uiPerScreenPixel scale / 4)
        |> Sprite.clipTo { left = 0, top = 0, right = boxW, bottom = boxH }
