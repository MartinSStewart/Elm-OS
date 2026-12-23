module Videos exposing
    ( Download
    , Model
    , OutMsg(..)
    , Video
    , Watching
    , add
    , addFile
    , audio
    , files
    , gotHttpRequest
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , removeFile
    , textInputStyle
    , view
    , windowSizes
    )

{-| The Videos app: the videos added to it from an address (or by another app), and a player for them.

A video's bytes are LargeData, so they are on the disk and not in memory. `view` shows the picture for the time it is,
and `audio` plays the sound from the same time, so the two stay together.

-}

import App
import Audio exposing (Audio)
import Bytes exposing (Bytes)
import Color
import Coord exposing (Coord)
import Duration exposing (Duration)
import Effect
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units
import VideoFile exposing (VideoFile)
import Videos.Types


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { videos : List Video
    , watching : Maybe Watching
    , address : String
    , downloads : List Download
    , -- How many videos have been asked for, to number them by.
      requests : Int
    , error : String
    , -- The video whose Remove button was just pressed: pressing it again removes it.
      removing : Maybe Int
    }


type alias Video =
    { id : Int
    , title : String
    , url : String
    , file : VideoFile
    , -- How far it was watched.
      position : Duration
    }


{-| The video on the screen: `position` as of `since`, or where it is paused.
-}
type alias Watching =
    { id : Int, position : Duration, since : Maybe Time.Posix }


type alias Download =
    { number : Int, title : String, url : String }


{-| What the app asks of the OS. Main does what each one says (`videosApp`).
-}
type OutMsg
    = NoOutMsg
    | -- Download the video with this number.
      Get Int String


init : Model
init =
    { videos = []
    , watching = Nothing
    , address = ""
    , downloads = []
    , requests = 0
    , error = ""
    , removing = Nothing
    }


{-| Films to start with: the Blender Foundation's, which it makes to be shared (CC BY).
-}
films : List { title : String, url : String, size : String }
films =
    [ { title = "Big Buck Bunny"
      , url = "https://archive.org/download/BigBuckBunny_124/Content/big_buck_bunny_720p_surround.mp4"
      , size = "10 minutes, 62 MB"
      }
    , { title = "Tears of Steel"
      , url = "https://archive.org/download/Tears-of-Steel/tears_of_steel_720p.mp4"
      , size = "12 minutes, 76 MB"
      }
    , { title = "Sintel"
      , url = "https://archive.org/download/Sintel/sintel-2048-stereo.mp4"
      , size = "15 minutes in 2048 x 872, 283 MB"
      }
    ]



-- EVENTS (see App.Handlers)


{-| The window opened.
-}
onAppOpen : App.Event Videos.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| The window closed: the video stops.
-}
onAppClose : App.Event Videos.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose event model =
    ( pause event.time { model | removing = Nothing }, NoOutMsg )


{-| One of the app's elements was clicked.
-}
onClick : App.Event Videos.Types.UiId -> Videos.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id before =
    let
        -- A press on anything else calls off removing.
        model : Model
        model =
            { before | removing = Nothing }
    in
    case id of
        Videos.Types.AddressInput ->
            ( model, NoOutMsg )

        Videos.Types.AddButton ->
            add model.address model

        Videos.Types.LibraryViewport ->
            ( model, NoOutMsg )

        Videos.Types.VideoButton number ->
            ( watch event.time number model, NoOutMsg )

        Videos.Types.RemoveButton number ->
            if before.removing == Just number then
                ( { model | videos = List.filter (\video -> video.id /= number) model.videos }, NoOutMsg )

            else
                ( { model | removing = Just number }, NoOutMsg )

        Videos.Types.FilmButton index ->
            case List.drop index films of
                film :: _ ->
                    download film.title film.url model

                [] ->
                    ( model, NoOutMsg )

        Videos.Types.BackButton ->
            ( stopWatching event.time model, NoOutMsg )

        Videos.Types.PlayButton ->
            ( playOrPause event.time model, NoOutMsg )

        Videos.Types.SeekBar ->
            ( model, NoOutMsg )

        Videos.Types.Picture ->
            ( playOrPause event.time model, NoOutMsg )


{-| A key was pressed. With `NoOutMsg` it then goes to the text box, if that has the focus.
-}
onKey : App.Event Videos.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    case model.watching of
        Just _ ->
            if event.ctrl || event.alt then
                ( model, NoOutMsg )

            else
                case press.key of
                    Keyboard.Spacebar ->
                        if press.repeat then
                            ( model, NoOutMsg )

                        else
                            ( playOrPause event.time model, NoOutMsg )

                    Keyboard.ArrowLeft ->
                        ( moveTo event.time (\found -> Quantity.minus skipStep found.position) model, NoOutMsg )

                    Keyboard.ArrowRight ->
                        ( moveTo event.time (\found -> Quantity.plus skipStep found.position) model, NoOutMsg )

                    _ ->
                        ( model, NoOutMsg )

        Nothing ->
            if event.focus == Just Videos.Types.AddressInput && press.key == Keyboard.Enter then
                add model.address model

            else
                ( model, NoOutMsg )


{-| How far the arrow keys go.
-}
skipStep : Duration
skipStep =
    Duration.seconds 5


{-| The seek bar was moved: the video goes there.
-}
onSlide : App.Event Videos.Types.UiId -> Videos.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide event id level model =
    if id == Videos.Types.SeekBar then
        ( moveTo event.time (\found -> Quantity.multiplyBy level (VideoFile.duration found.video.file)) model, NoOutMsg )

    else
        ( model, NoOutMsg )


{-| The text in the text box changed.
-}
onTextInput : App.Event Videos.Types.UiId -> Videos.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    if id == Videos.Types.AddressInput then
        ( { model | address = text }, NoOutMsg )

    else
        ( model, NoOutMsg )



-- ADDING VIDEOS


{-| Downloads the video at an address, unless it is there already. Then it shows that one.
-}
add : String -> Model -> ( Model, OutMsg )
add typed model =
    case String.trim typed of
        "" ->
            ( model, NoOutMsg )

        trimmed ->
            let
                url : String
                url =
                    if String.contains "://" trimmed then
                        trimmed

                    else
                        "https://" ++ trimmed
            in
            download (titleOf url) url model


{-| The file name at the end of an address, without its ending.
-}
titleOf : String -> String
titleOf url =
    let
        name : String
        name =
            String.split "?" url
                |> List.head
                |> Maybe.withDefault url
                |> String.split "/"
                |> List.filter (\part -> part /= "")
                |> List.reverse
                |> List.head
                |> Maybe.withDefault url
    in
    withoutEnding (String.replace "%20" " " name)


withoutEnding : String -> String
withoutEnding name =
    case List.reverse (String.split "." name) of
        _ :: first :: others ->
            String.join "." (List.reverse (first :: others))

        _ ->
            name


download : String -> String -> Model -> ( Model, OutMsg )
download title url model =
    if List.any (\item -> item.url == url) model.downloads then
        ( { model | watching = Nothing }, NoOutMsg )

    else
        case List.filter (\video -> video.url == url) model.videos of
            video :: _ ->
                ( { model | watching = Just { id = video.id, position = video.position, since = Nothing } }, NoOutMsg )

            [] ->
                let
                    number : Int
                    number =
                        model.requests + 1
                in
                ( { model
                    | downloads = model.downloads ++ [ { number = number, title = title, url = url } ]
                    , requests = number
                    , error = ""
                    , watching = Nothing
                  }
                , Get number url
                )


gotHttpRequest : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> Model
gotHttpRequest number result model =
    case List.partition (\item -> item.number == number) model.downloads of
        ( item :: _, others ) ->
            let
                rest : Model
                rest =
                    { model | downloads = others }

                file : Result String VideoFile
                file =
                    Result.mapError Effect.httpErrorToString result
                        |> Result.andThen
                            (\response ->
                                if response.status >= 200 && response.status < 300 then
                                    VideoFile.fromBytes response.body

                                else
                                    Err ("the server answered " ++ String.fromInt response.status)
                            )
            in
            case file of
                Ok video ->
                    { rest
                        | videos =
                            List.sortBy .id
                                ({ id = item.number, title = item.title, url = item.url, file = video, position = Quantity.zero } :: rest.videos)
                    }

                Err error ->
                    { rest | error = item.title ++ " couldn't be added: " ++ error }

        ( [], _ ) ->
            model


{-| Adds a video that another app got (Syncthing). `url` tells it apart, and the video there was with the same one
goes.
-}
addFile : { url : String, name : String } -> LargeData Bytes -> Model -> Result String Model
addFile { url, name } bytes model =
    VideoFile.fromBytes bytes
        |> Result.map
            (\file ->
                let
                    rest : Model
                    rest =
                        removeFile url model
                in
                { rest
                    | videos = rest.videos ++ [ { id = rest.requests + 1, title = withoutEnding name, url = url, file = file, position = Quantity.zero } ]
                    , requests = rest.requests + 1
                }
            )


removeFile : String -> Model -> Model
removeFile url model =
    { model | videos = List.filter (\video -> video.url /= url) model.videos }



-- WATCHING


type alias Current =
    { video : Video, position : Duration, playing : Bool }


{-| The video on the screen, and how far into it it is.
-}
current : Maybe Time.Posix -> Model -> Maybe Current
current now model =
    case model.watching of
        Just { id, position, since } ->
            case List.filter (\video -> video.id == id) model.videos of
                video :: _ ->
                    let
                        elapsed : Duration
                        elapsed =
                            Maybe.map2 Duration.from since now
                                |> Maybe.withDefault Quantity.zero
                                |> Quantity.max Quantity.zero
                                |> Quantity.plus position

                        length : Duration
                        length =
                            VideoFile.duration video.file
                    in
                    Just
                        { video = video
                        , position = Quantity.min length elapsed
                        , playing = since /= Nothing && (elapsed |> Quantity.lessThan length)
                        }

                [] ->
                    Nothing

        Nothing ->
            Nothing


{-| The videos that can be on the screen (Main.videoFiles).
-}
files : Model -> List VideoFile
files model =
    List.map .file model.videos


{-| The sound of the video that plays (`Persist.Config`'s `audio`).
-}
audio : Model -> Audio
audio model =
    case model.watching of
        Just { position, since } ->
            case ( since, current since model |> Maybe.andThen (\{ video } -> VideoFile.audio video.file) ) of
                ( Just start, Just sound ) ->
                    Audio.audioWithConfig { loop = Nothing, startAt = position } (Audio.fromFile sound) start

                _ ->
                    Audio.silence

        Nothing ->
            Audio.silence


{-| Shows a video, from where it was left, and plays it.
-}
watch : Maybe Time.Posix -> Int -> Model -> Model
watch now id model =
    case List.filter (\video -> video.id == id) model.videos of
        video :: _ ->
            { model | watching = Just { id = id, position = video.position, since = now }, error = "" }

        [] ->
            model


stopWatching : Maybe Time.Posix -> Model -> Model
stopWatching now model =
    case current now model of
        Just found ->
            { model
                | watching = Nothing
                , videos =
                    List.map
                        (\video ->
                            if video.id == found.video.id then
                                { video
                                    | position =
                                        if found.position |> Quantity.lessThan (VideoFile.duration video.file) then
                                            found.position

                                        else
                                            Quantity.zero
                                }

                            else
                                video
                        )
                        model.videos
            }

        Nothing ->
            { model | watching = Nothing }


pause : Maybe Time.Posix -> Model -> Model
pause now model =
    { model | watching = current now model |> Maybe.map (\found -> { id = found.video.id, position = found.position, since = Nothing }) }


playOrPause : Maybe Time.Posix -> Model -> Model
playOrPause now model =
    case current now model of
        Just found ->
            if found.playing then
                pause now model

            else
                { model
                    | watching =
                        Just
                            { id = found.video.id
                            , position =
                                if found.position |> Quantity.lessThan (VideoFile.duration found.video.file) then
                                    found.position

                                else
                                    Quantity.zero
                            , since = now
                            }
                }

        Nothing ->
            model


{-| Goes to a position in the video, and plays on if it was playing.
-}
moveTo : Maybe Time.Posix -> (Current -> Duration) -> Model -> Model
moveTo now position model =
    case current now model of
        Just found ->
            { model
                | watching =
                    Just
                        { id = found.video.id
                        , position = position found |> Quantity.clamp Quantity.zero (VideoFile.duration found.video.file)
                        , since =
                            if found.playing then
                                now

                            else
                                Nothing
                        }
            }

        Nothing ->
            model



-- VIEW


{-| How big the window can be: one or more of Layout.Size's.
-}
windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen ]


{-| How the text box looks (Main reads it to select text with the mouse).
-}
textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 400, masked = False }


gap : Int
gap =
    6


view : Maybe Time.Posix -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view now windowSize model =
    let
        target : Ui.TargetSize
        target =
            { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }
    in
    case current now model of
        Just found ->
            App.smallWindow2 { title = found.video.title } (playerView found) target

        Nothing ->
            App.smallWindow2 { title = "Videos" } (libraryView model) target


button : Videos.Types.UiId -> String -> Ui.Element UiId
button id label =
    Ui.button { id = UiId.Videos id, pad = Ui.padXY 8 2 } (Ui.text label)


playerView : Current -> Ui.TargetSize -> Ui.Element UiId
playerView found =
    let
        length : Duration
        length =
            VideoFile.duration found.video.file
    in
    Ui.columnFromBottom
        gap
        [ \target -> pictureView { video = found.video, position = found.position } (Coord.xy (Maybe.withDefault 640 target.width) (Maybe.withDefault 360 target.height))
        , Ui.rowFromLeft
            gap
            [ \_ -> button Videos.Types.BackButton "All videos"
            , \_ ->
                button Videos.Types.PlayButton
                    (if found.playing then
                        "Pause"

                     else
                        "Play"
                    )
            , \_ -> Ui.colorText Color.dimTextColor (clock found.position ++ " / " ++ clock length)
            , \target ->
                Ui.slider
                    { id = UiId.Videos Videos.Types.SeekBar
                    , width = Units.ui (Maybe.withDefault 200 target.width)
                    , level = Quantity.ratio found.position (Quantity.max (Duration.milliseconds 1) length)
                    }
            ]
        ]


{-| The picture as big as fits, on black.
-}
pictureView : { video : Video, position : Duration } -> Coord Units.UiPixels -> Ui.Element UiId
pictureView { video, position } area =
    let
        { width, height } =
            VideoFile.size video.file

        scale : Float
        scale =
            min (toFloat (Coord.xRaw area) / toFloat width) (toFloat (Coord.yRaw area) / toFloat height)
    in
    Ui.elWithId
        (UiId.Videos Videos.Types.Picture)
        { pad = Ui.padXY 0 0, style = Ui.FillOnly Color.black }
        (Ui.center
            { size = area }
            (Ui.video (Coord.xy (round (toFloat width * scale)) (round (toFloat height * scale))) position video.file)
        )


{-| Minutes and seconds: 1:05, or with hours: 1:01:05
-}
clock : Duration -> String
clock duration =
    let
        seconds : Int
        seconds =
            floor (Duration.inSeconds duration)

        two : Int -> String
        two n =
            String.padLeft 2 '0' (String.fromInt n)
    in
    if seconds >= 3600 then
        String.fromInt (seconds // 3600) ++ ":" ++ two (modBy 60 (seconds // 60)) ++ ":" ++ two (modBy 60 seconds)

    else
        String.fromInt (seconds // 60) ++ ":" ++ two (modBy 60 seconds)


dimText : String -> Ui.TargetSize -> Ui.Element id
dimText =
    Ui.colorText2 Color.dimTextColor


libraryView : Model -> Ui.TargetSize -> Ui.Element UiId
libraryView model =
    let
        films2 : List (Ui.TargetSize -> Ui.Element UiId)
        films2 =
            List.indexedMap Tuple.pair films
                |> List.filter
                    (\( _, film ) ->
                        not (List.any (\video -> video.url == film.url) model.videos || List.any (\item -> item.url == film.url) model.downloads)
                    )
                |> List.map filmRow
    in
    Ui.columnFromTop
        gap
        ((\_ ->
            Ui.row
                gap
                [ Ui.textInput { id = UiId.Videos Videos.Types.AddressInput, style = textInputStyle, isValid = True }
                , button Videos.Types.AddButton "Add video"
                ]
         )
            :: dimText "Type the address of an MP4 file with H.264 video (up to 1 GB)"
            :: (if String.isEmpty model.error then
                    []

                else
                    [ Ui.colorText2 Color.errorColor model.error ]
               )
            ++ List.map (\item -> dimText ("Downloading " ++ item.title ++ "...")) model.downloads
            ++ [ Ui.viewport2
                    (UiId.Videos Videos.Types.LibraryViewport)
                    (Ui.column2
                        2
                        (List.map (videoRow model.removing) model.videos
                            ++ (if List.isEmpty films2 then
                                    []

                                else
                                    dimText "Films by the Blender Foundation (CC BY), from the Internet Archive:" :: films2
                               )
                        )
                    )
               ]
        )


videoRow : Maybe Int -> Video -> Ui.TargetSize -> Ui.Element UiId
videoRow removing video =
    let
        { width, height } =
            VideoFile.size video.file

        length : String
        length =
            clock (VideoFile.duration video.file) ++ ", " ++ String.fromInt width ++ " x " ++ String.fromInt height
    in
    Ui.rowFromRight
        gap
        [ Ui.button2
            { id = UiId.Videos (Videos.Types.VideoButton video.id), pad = Ui.padXY 6 2 }
            (Ui.column2 0
                [ Ui.text2 video.title
                , dimText
                    (if video.position |> Quantity.greaterThan Quantity.zero then
                        length ++ ", watched up to " ++ clock video.position

                     else
                        length
                    )
                ]
            )
        , Ui.fixed2
            (button (Videos.Types.RemoveButton video.id)
                (if removing == Just video.id then
                    "Really remove?"

                 else
                    "Remove"
                )
            )
        ]


filmRow : ( Int, { title : String, url : String, size : String } ) -> Ui.TargetSize -> Ui.Element UiId
filmRow ( index, film ) =
    Ui.rowFromRight
        gap
        [ Ui.text2 (film.title ++ " (" ++ film.size ++ ")")
        , Ui.fixed2 (button (Videos.Types.FilmButton index) "Download")
        ]
