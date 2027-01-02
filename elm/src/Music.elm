module Music exposing
    ( Download
    , Model
    , OutMsg(..)
    , Playback
    , RequestId
    , Screen
    , Song
    , addFile
    , audio
    , gotHttpRequest
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , removeFile
    , requestIdToString
    , stringToRequestId
    , textInputStyle
    , view
    , windowSizes
    )

{-| The Music app: a library of songs (AudioFile.elm has the kinds of files), which it plays one after another, and songs to add to
it from the Internet Archive (Music/Archive.elm) or from an address.

A song's bytes are LargeData, so the library is on the disk and not in memory. While a song
plays, the whole rest of the library is queued in the audio, so it carries on to the next
song by itself: which song is heard now is worked out from the time (`current`).

-}

import App
import Audio exposing (Audio)
import AudioFile exposing (AudioFile)
import Color
import Coord exposing (Coord)
import Duration exposing (Duration)
import Effect
import Json.Decode
import Keyboard
import Layout
import Music.Archive
import Music.SongId
import Music.Types
import Nonempty exposing (Nonempty(..))
import Quantity
import Sprite
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- In the order they play: the order they were asked for, however long each took.
      songs : List Song
    , playback : Maybe Playback
    , screen : Screen
    , address : String
    , search : String
    , albums : List Music.Archive.Album
    , album : Maybe { album : Music.Archive.Album, tracks : List Music.Archive.Track }
    , downloads : List Download
    , -- How many requests have been made, to tell their answers apart.
      requests : Int
    , -- The number of the search or album request waited for.
      loading : Maybe Int
    , error : String
    , -- The song whose Remove button was just pressed: pressing it again removes it.
      removing : Maybe Music.SongId.SongId
    }


type Screen
    = LibraryScreen
    | FindScreen


type alias Song =
    { id : Music.SongId.SongId
    , title : String
    , artist : String
    , -- Empty for a song added by its address.
      licence : String
    , url : String
    , file : AudioFile
    }


{-| From which song the audio is queued, and where in it: `position` as of `since`, or
where it is paused.
-}
type alias Playback =
    { from : Music.SongId.SongId, position : Duration, since : Maybe Time.Posix }


type alias Download =
    { number : Int, title : String, artist : String, licence : String, url : String }


type RequestId
    = SearchRequest Int
    | AlbumRequest Int
    | SongRequest Int


requestIdToString : RequestId -> String
requestIdToString id =
    case id of
        SearchRequest n ->
            "search-" ++ String.fromInt n

        AlbumRequest n ->
            "album-" ++ String.fromInt n

        SongRequest n ->
            "song-" ++ String.fromInt n


stringToRequestId : String -> Maybe RequestId
stringToRequestId string =
    case String.split "-" string of
        [ "search", n ] ->
            Maybe.map SearchRequest (String.toInt n)

        [ "album", n ] ->
            Maybe.map AlbumRequest (String.toInt n)

        [ "song", n ] ->
            Maybe.map SongRequest (String.toInt n)

        _ ->
            Nothing


{-| What the app asks of the OS. Main does what each one says (`musicApp`).
-}
type OutMsg
    = NoOutMsg
    | HttpGet RequestId String
    | HttpGetAll (List ( RequestId, String ))
    | -- The song from this address was removed.
      SongRemoved String


init : Model
init =
    { songs = []
    , playback = Nothing
    , screen = LibraryScreen
    , address = ""
    , search = ""
    , albums = []
    , album = Nothing
    , downloads = []
    , requests = 0
    , loading = Nothing
    , error = ""
    , removing = Nothing
    }



-- EVENTS (see App.Handlers)


{-| The window opened.
-}
onAppOpen : App.Event Music.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| The window closed: the music stops, as there is nothing left to stop it with.
-}
onAppClose : App.Event Music.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose event model =
    ( pause event.time { model | removing = Nothing }, NoOutMsg )


{-| One of the app's elements was clicked.
-}
onClick : App.Event Music.Types.UiId -> Music.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id before =
    let
        -- A press on anything else calls off removing.
        model : Model
        model =
            { before | removing = Nothing }
    in
    case id of
        Music.Types.LibraryButton ->
            ( { model | screen = LibraryScreen, error = "" }, NoOutMsg )

        Music.Types.FindButton ->
            if List.isEmpty model.albums && model.loading == Nothing then
                searchFor { model | screen = FindScreen }

            else
                ( { model | screen = FindScreen, error = "" }, NoOutMsg )

        Music.Types.AddressInput ->
            ( model, NoOutMsg )

        Music.Types.AddButton ->
            addAddress model

        Music.Types.PreviousButton ->
            ( previous event.time model, NoOutMsg )

        Music.Types.PlayButton ->
            ( playOrPause event.time model, NoOutMsg )

        Music.Types.NextButton ->
            ( next event.time model, NoOutMsg )

        Music.Types.SeekBar ->
            ( model, NoOutMsg )

        Music.Types.LibraryViewport ->
            ( model, NoOutMsg )

        Music.Types.SongButton songId ->
            ( { model | playback = Just { from = songId, position = Quantity.zero, since = event.time } }, NoOutMsg )

        Music.Types.RemoveButton songId ->
            if before.removing == Just songId then
                ( remove event.time songId model
                , case List.filter (\song -> song.id == songId) model.songs of
                    song :: _ ->
                        SongRemoved song.url

                    [] ->
                        NoOutMsg
                )

            else
                ( { model | removing = Just songId }, NoOutMsg )

        Music.Types.SearchInput ->
            ( model, NoOutMsg )

        Music.Types.SearchButton ->
            searchFor model

        Music.Types.BackButton ->
            ( { model | album = Nothing, loading = Nothing, error = "" }, NoOutMsg )

        Music.Types.FindViewport ->
            ( model, NoOutMsg )

        Music.Types.AlbumButton index ->
            case List.drop index model.albums of
                album :: _ ->
                    ( { model
                        | album = Just { album = album, tracks = [] }
                        , requests = model.requests + 1
                        , loading = Just (model.requests + 1)
                        , error = ""
                      }
                    , HttpGet (AlbumRequest (model.requests + 1)) (Music.Archive.albumUrl album.identifier)
                    )

                [] ->
                    ( model, NoOutMsg )

        Music.Types.AddAllButton ->
            case model.album of
                Just { album, tracks } ->
                    let
                        ( added, requests ) =
                            List.foldl
                                (\track ( sofar, gets ) ->
                                    case
                                        download
                                            { title = track.title
                                            , artist = track.artist
                                            , licence = album.licence
                                            , url = track.url
                                            }
                                            sofar
                                    of
                                        ( downloading, HttpGet request url ) ->
                                            ( downloading, ( request, url ) :: gets )

                                        ( same, HttpGetAll _ ) ->
                                            ( same, gets )

                                        ( same, NoOutMsg ) ->
                                            ( same, gets )

                                        ( same, SongRemoved _ ) ->
                                            ( same, gets )
                                )
                                ( model, [] )
                                tracks
                    in
                    ( added, HttpGetAll (List.reverse requests) )

                Nothing ->
                    ( model, NoOutMsg )

        Music.Types.TrackButton index ->
            case model.album of
                Just { album, tracks } ->
                    case List.drop index tracks of
                        track :: _ ->
                            download
                                { title = track.title, artist = track.artist, licence = album.licence, url = track.url }
                                model

                        [] ->
                            ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )


{-| A key was pressed. With `NoOutMsg` it then goes to the text box, if that has the focus.
-}
onKey : App.Event Music.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if event.focus == Just Music.Types.AddressInput then
        if press.key == Keyboard.Enter then
            addAddress model

        else
            ( model, NoOutMsg )

    else if event.focus == Just Music.Types.SearchInput then
        if press.key == Keyboard.Enter then
            searchFor model

        else
            ( model, NoOutMsg )

    else if event.ctrl || event.alt then
        ( model, NoOutMsg )

    else
        case press.key of
            Keyboard.Spacebar ->
                if press.repeat then
                    ( model, NoOutMsg )

                else
                    ( playOrPause event.time model, NoOutMsg )

            Keyboard.ArrowLeft ->
                ( skip event.time (Duration.seconds -5) model, NoOutMsg )

            Keyboard.ArrowRight ->
                ( skip event.time (Duration.seconds 5) model, NoOutMsg )

            _ ->
                ( model, NoOutMsg )


{-| The seek bar was moved: the song goes there.
-}
onSlide : App.Event Music.Types.UiId -> Music.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide event id level model =
    case id of
        Music.Types.SeekBar ->
            ( seek event.time level model, NoOutMsg )

        Music.Types.LibraryButton ->
            ( model, NoOutMsg )

        Music.Types.FindButton ->
            ( model, NoOutMsg )

        Music.Types.AddressInput ->
            ( model, NoOutMsg )

        Music.Types.AddButton ->
            ( model, NoOutMsg )

        Music.Types.PreviousButton ->
            ( model, NoOutMsg )

        Music.Types.PlayButton ->
            ( model, NoOutMsg )

        Music.Types.NextButton ->
            ( model, NoOutMsg )

        Music.Types.LibraryViewport ->
            ( model, NoOutMsg )

        Music.Types.SongButton _ ->
            ( model, NoOutMsg )

        Music.Types.RemoveButton _ ->
            ( model, NoOutMsg )

        Music.Types.SearchInput ->
            ( model, NoOutMsg )

        Music.Types.SearchButton ->
            ( model, NoOutMsg )

        Music.Types.BackButton ->
            ( model, NoOutMsg )

        Music.Types.FindViewport ->
            ( model, NoOutMsg )

        Music.Types.AlbumButton _ ->
            ( model, NoOutMsg )

        Music.Types.TrackButton _ ->
            ( model, NoOutMsg )

        Music.Types.AddAllButton ->
            ( model, NoOutMsg )


{-| The text in a text box changed.
-}
onTextInput : App.Event Music.Types.UiId -> Music.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    if id == Music.Types.AddressInput then
        ( { model | address = text }, NoOutMsg )

    else if id == Music.Types.SearchInput then
        ( { model | search = text }, NoOutMsg )

    else
        ( model, NoOutMsg )


addressInputId : UiId
addressInputId =
    UiId.Music Music.Types.AddressInput


searchInputId : UiId
searchInputId =
    UiId.Music Music.Types.SearchInput



-- FINDING MUSIC


searchFor : Model -> ( Model, OutMsg )
searchFor model =
    ( { model
        | album = Nothing
        , albums = []
        , requests = model.requests + 1
        , loading = Just (model.requests + 1)
        , error = ""
      }
    , HttpGet (SearchRequest (model.requests + 1)) (Music.Archive.searchUrl model.search)
    )


addAddress : Model -> ( Model, OutMsg )
addAddress model =
    let
        typed : String
        typed =
            String.trim model.address
    in
    if String.isEmpty typed then
        ( model, NoOutMsg )

    else
        let
            url : String
            url =
                if String.contains "://" typed then
                    typed

                else
                    "https://" ++ typed
        in
        download { title = Music.Archive.fileName url, artist = "", licence = "", url = url } model


download : { title : String, artist : String, licence : String, url : String } -> Model -> ( Model, OutMsg )
download { title, artist, licence, url } model =
    if isAdded url model || isDownloading url model then
        ( model, NoOutMsg )

    else
        let
            number : Int
            number =
                model.requests + 1
        in
        ( { model
            | downloads =
                model.downloads
                    ++ [ { number = number, title = title, artist = artist, licence = licence, url = url } ]
            , requests = number
            , error = ""
          }
        , HttpGet (SongRequest number) url
        )


isAdded : String -> Model -> Bool
isAdded url model =
    List.any (\song -> song.url == url) model.songs


isDownloading : String -> Model -> Bool
isDownloading url model =
    List.any (\item -> item.url == url) model.downloads


gotHttpRequest : Maybe Time.Posix -> RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> Model
gotHttpRequest now requestId result model =
    case requestId of
        SearchRequest number ->
            if model.loading == Just number then
                case decodeBody Music.Archive.decodeSearch result of
                    Ok albums ->
                        { model
                            | albums = albums
                            , loading = Nothing
                            , error =
                                if List.isEmpty albums then
                                    "Nothing was found."

                                else
                                    ""
                        }

                    Err error ->
                        { model | loading = Nothing, error = "The search failed: " ++ error }

            else
                model

        AlbumRequest number ->
            case model.album of
                Just { album } ->
                    if model.loading == Just number then
                        case decodeBody (Music.Archive.decodeTracks album) result of
                            Ok tracks ->
                                { model
                                    | album = Just { album = album, tracks = tracks }
                                    , loading = Nothing
                                    , error =
                                        if List.isEmpty tracks then
                                            "This album has no song under 16 MB."

                                        else
                                            ""
                                }

                            Err error ->
                                { model | loading = Nothing, error = "The album couldn't be listed: " ++ error }

                    else
                        model

                Nothing ->
                    model

        SongRequest number ->
            case List.filter (\item -> item.number == number) model.downloads of
                item :: _ ->
                    let
                        rest : Model
                        rest =
                            { model | downloads = List.filter (\other -> other.number /= number) model.downloads }
                    in
                    case Result.andThen audioFile (Result.mapError Effect.httpErrorToString result) of
                        Ok file ->
                            let
                                rebased : Model
                                rebased =
                                    rebase now rest

                                names : AudioFile.Tags
                                names =
                                    -- One from an album has the names the album was listed with.
                                    if String.isEmpty item.artist then
                                        orElse { title = item.title, artist = "" } (AudioFile.tags file)

                                    else
                                        { title = item.title, artist = item.artist }
                            in
                            { rebased
                                | songs =
                                    List.sortBy (\song -> Music.SongId.toInt song.id)
                                        ({ id = Music.SongId.fromInt item.number
                                         , title = names.title
                                         , artist = names.artist
                                         , licence = item.licence
                                         , url = item.url
                                         , file = file
                                         }
                                            :: rebased.songs
                                        )
                            }

                        Err error ->
                            { rest | error = item.title ++ " couldn't be added: " ++ error }

                [] ->
                    model


{-| Adds a song that another app got (Syncthing). `url` tells it apart, and the song there was
with the same one goes.
-}
addFile : Maybe Time.Posix -> { url : String, name : String } -> AudioFile -> Model -> Model
addFile now { url, name } file model =
    let
        rest : Model
        rest =
            rebase now (removeFile now url model)

        fromName : AudioFile.Tags
        fromName =
            case String.split " - " (withoutExtension name) of
                by :: first :: others ->
                    { title = String.join " - " (first :: others), artist = by }

                _ ->
                    { title = withoutExtension name, artist = "" }

        names : AudioFile.Tags
        names =
            orElse fromName (AudioFile.tags file)
    in
    { rest
        | songs =
            rest.songs
                ++ [ { id = Music.SongId.fromInt (rest.requests + 1)
                     , title = names.title
                     , artist = names.artist
                     , licence = ""
                     , url = url
                     , file = file
                     }
                   ]
        , requests = rest.requests + 1
    }


{-| A song's names, from its file. Without a title there the others are used for both, as
the artist alone may not go with them.
-}
orElse : AudioFile.Tags -> AudioFile.Tags -> AudioFile.Tags
orElse others tags =
    if String.isEmpty tags.title then
        others

    else if String.isEmpty tags.artist then
        { title = tags.title, artist = others.artist }

    else
        tags


withoutExtension : String -> String
withoutExtension name =
    case List.reverse (String.split "." name) of
        _ :: first :: others ->
            String.join "." (List.reverse (first :: others))

        _ ->
            name


removeFile : Maybe Time.Posix -> String -> Model -> Model
removeFile now url model =
    List.filter (\song -> song.url == url) model.songs |> List.foldl (\song -> remove now song.id) model


audioFile : Effect.HttpResponse -> Result String AudioFile
audioFile response =
    okBody response |> Result.andThen (\ok -> AudioFile.fromBytes ok.body)


okBody : Effect.HttpResponse -> Result String Effect.HttpResponse
okBody response =
    if response.status >= 200 && response.status < 300 then
        Ok response

    else
        Err ("status " ++ String.fromInt response.status)


decodeBody : Json.Decode.Decoder a -> Result Effect.HttpError Effect.HttpResponse -> Result String a
decodeBody decoder result =
    Result.mapError Effect.httpErrorToString result
        |> Result.andThen okBody
        |> Result.andThen
            (\response ->
                Json.Decode.decodeString decoder (Effect.bodyToString response.body |> Maybe.withDefault "")
                    |> Result.mapError (\_ -> "the answer wasn't understood.")
            )



-- PLAYING


type alias Current =
    { song : Song, position : Duration, playing : Bool }


{-| The songs from the one with this id on.
-}
songsFrom : Music.SongId.SongId -> List Song -> List Song
songsFrom id songs =
    case songs of
        song :: rest ->
            if song.id == id then
                songs

            else
                songsFrom id rest

        [] ->
            []


{-| The song being heard, or paused at, and how far into it.
-}
current : Maybe Time.Posix -> Model -> Maybe Current
current now model =
    case model.playback of
        Just playback ->
            case songsFrom playback.from model.songs of
                first :: rest ->
                    let
                        elapsed : Duration
                        elapsed =
                            case ( playback.since, now ) of
                                ( Just since, Just time ) ->
                                    Duration.from since time
                                        |> Quantity.max Quantity.zero
                                        |> Quantity.plus playback.position

                                _ ->
                                    playback.position
                    in
                    Just (advance (playback.since /= Nothing) first rest elapsed)

                [] ->
                    Nothing

        Nothing ->
            Nothing


advance : Bool -> Song -> List Song -> Duration -> Current
advance playing song rest elapsed =
    let
        length : Duration
        length =
            AudioFile.duration song.file
    in
    if elapsed |> Quantity.lessThan length then
        { song = song, position = elapsed, playing = playing }

    else
        case rest of
            following :: others ->
                advance playing following others (Quantity.difference elapsed length)

            [] ->
                { song = song, position = length, playing = False }


{-| What the app plays (`Persist.Config`'s `audio`): from where `playback` says, the rest of
the library, each song when the one before it ends.
-}
audio : App.AppAudio Model
audio =
    App.AppAudio soundNow


soundNow : Model -> Audio
soundNow model =
    case model.playback of
        Just playback ->
            case playback.since of
                Just since ->
                    case songsFrom playback.from model.songs of
                        first :: rest ->
                            List.foldl
                                (\song ( start, queued ) ->
                                    ( Duration.addTo start (AudioFile.duration song.file)
                                    , Audio.audio (Audio.fromFile song.file) start :: queued
                                    )
                                )
                                ( Duration.addTo
                                    since
                                    (Quantity.difference (AudioFile.duration first.file) playback.position)
                                , [ Audio.audioWithConfig
                                        { loop = Nothing, startAt = playback.position }
                                        (Audio.fromFile first.file)
                                        since
                                  ]
                                )
                                rest
                                |> Tuple.second
                                |> Audio.group

                        [] ->
                            Audio.silence

                Nothing ->
                    Audio.silence

        Nothing ->
            Audio.silence


{-| Makes `playback` start from the song heard now. To be done before the library changes,
so that what is playing doesn't move.
-}
rebase : Maybe Time.Posix -> Model -> Model
rebase now model =
    case current now model of
        Just { song, position, playing } ->
            { model
                | playback =
                    Just
                        { from = song.id
                        , position = position
                        , since =
                            if playing then
                                now

                            else
                                Nothing
                        }
            }

        Nothing ->
            model


pause : Maybe Time.Posix -> Model -> Model
pause now model =
    let
        rebased : Model
        rebased =
            rebase now model
    in
    { rebased | playback = Maybe.map (\playback -> { playback | since = Nothing }) rebased.playback }


playOrPause : Maybe Time.Posix -> Model -> Model
playOrPause now model =
    case current now model of
        Just { song, position, playing } ->
            if playing then
                pause now model

            else
                { model
                    | playback =
                        Just
                            { from = song.id
                            , position =
                                if position |> Quantity.lessThan (AudioFile.duration song.file) then
                                    position

                                else
                                    Quantity.zero
                            , since = now
                            }
                }

        Nothing ->
            case model.songs of
                first :: _ ->
                    { model | playback = Just { from = first.id, position = Quantity.zero, since = now } }

                [] ->
                    model


{-| Goes to a position in the song heard now, and plays on if it was playing.
-}
moveTo : Maybe Time.Posix -> (Current -> Duration) -> Model -> Model
moveTo now position model =
    case current now model of
        Just found ->
            { model
                | playback =
                    Just
                        { from = found.song.id
                        , position =
                            position found
                                |> Quantity.clamp Quantity.zero (AudioFile.duration found.song.file)
                        , since =
                            if found.playing then
                                now

                            else
                                Nothing
                        }
            }

        Nothing ->
            model


skip : Maybe Time.Posix -> Duration -> Model -> Model
skip now by =
    moveTo now (\found -> Quantity.plus found.position by)


{-| Goes to a level (0 to 1) of the song heard now. It stops a second before the end, as at the end
the next song would start, and the mouse would then be dragging through that one.
-}
seek : Maybe Time.Posix -> Float -> Model -> Model
seek now level =
    moveTo now
        (\found ->
            let
                length : Duration
                length =
                    AudioFile.duration found.song.file
            in
            Quantity.multiplyBy level length
                |> Quantity.min (Quantity.difference length (Duration.seconds 1))
        )


next : Maybe Time.Posix -> Model -> Model
next now model =
    case current now model of
        Just found ->
            case songsFrom found.song.id model.songs of
                _ :: following :: _ ->
                    { model
                        | playback =
                            Just
                                { from = following.id
                                , position = Quantity.zero
                                , since =
                                    if found.playing then
                                        now

                                    else
                                        Nothing
                                }
                    }

                _ ->
                    model

        Nothing ->
            model


{-| Back to the start of the song, or, from its first seconds, to the song before.
-}
previous : Maybe Time.Posix -> Model -> Model
previous now model =
    case current now model of
        Just found ->
            let
                before : List Song
                before =
                    List.take (List.length model.songs - List.length (songsFrom found.song.id model.songs)) model.songs
            in
            case List.reverse before of
                song :: _ ->
                    if found.position |> Quantity.lessThan (Duration.seconds 3) then
                        { model
                            | playback =
                                Just
                                    { from = song.id
                                    , position = Quantity.zero
                                    , since =
                                        if found.playing then
                                            now

                                        else
                                            Nothing
                                    }
                        }

                    else
                        moveTo now (\_ -> Quantity.zero) model

                [] ->
                    moveTo now (\_ -> Quantity.zero) model

        Nothing ->
            model


remove : Maybe Time.Posix -> Music.SongId.SongId -> Model -> Model
remove now songId model =
    let
        rebased : Model
        rebased =
            rebase now model

        songs : List Song
        songs =
            List.filter (\song -> song.id /= songId) rebased.songs
    in
    case rebased.playback of
        Just playback ->
            if playback.from == songId then
                { rebased
                    | songs = songs
                    , playback =
                        case songsFrom songId rebased.songs of
                            _ :: following :: _ ->
                                Just
                                    { playback
                                        | from = following.id
                                        , position = Quantity.zero
                                        , since = Maybe.map (\since -> Maybe.withDefault since now) playback.since
                                    }

                            _ ->
                                Nothing
                }

            else
                { rebased | songs = songs }

        Nothing ->
            { rebased | songs = songs }



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.QuarterScreen [ Layout.EighthScreen ]


{-| How the text boxes look (Main reads it to select text with the mouse).
-}
textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 250, masked = False }


gap : Int
gap =
    6


view : Maybe Time.Posix -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view now windowSize model =
    App.smallWindow2
        "Music"
        (Ui.columnFromTop
            0
            [ tabs model
            , Ui.tabSection (Ui.padXY 6 6)
                (case model.screen of
                    LibraryScreen ->
                        libraryView now model

                    FindScreen ->
                        findView model
                )
            ]
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


tabs : Model -> Ui.TargetSize -> Ui.Element UiId
tabs model _ =
    Ui.tabRow (Ui.padXY 8 2)
        [ { id = UiId.Music Music.Types.LibraryButton
          , isSelected = model.screen == LibraryScreen
          , label = Ui.text "Library"
          }
        , { id = UiId.Music Music.Types.FindButton
          , isSelected = model.screen == FindScreen
          , label = Ui.text "Find music"
          }
        ]


button : Music.Types.UiId -> String -> Ui.Element UiId
button id label =
    Ui.button { id = UiId.Music id, pad = Ui.padXY 8 2 } (Ui.text label)


dimText : String -> Ui.TargetSize -> Ui.Element id
dimText =
    Ui.colorText2 Color.dimTextColor


errorView : Model -> List (Ui.TargetSize -> Ui.Element UiId)
errorView model =
    if String.isEmpty model.error then
        []

    else
        [ Ui.colorText2 Color.errorColor model.error ]


libraryView : Maybe Time.Posix -> Model -> Ui.TargetSize -> Ui.Element UiId
libraryView now model =
    let
        found : Maybe Current
        found =
            current now model
    in
    Ui.columnFromTop
        gap
        ([ \_ ->
            Ui.row
                gap
                [ Ui.textInput { id = addressInputId, style = textInputStyle, isValid = True }
                , button Music.Types.AddButton "Add song"
                ]
         ]
            ++ errorView model
            ++ List.map (\item -> dimText ("Downloading " ++ item.title ++ "...")) model.downloads
            ++ [ \target -> playerView found (Maybe.withDefault 400 target.width)
               , Ui.viewport2
                    (UiId.Music Music.Types.LibraryViewport)
                    (Ui.column2
                        2
                        (if List.isEmpty model.songs then
                            [ dimText "No songs yet. Find music, or type a sound file's address above (up to 16 MB)." ]

                         else
                            List.map (songRow found model.removing) model.songs
                        )
                    )
               ]
        )


byLine : String -> String -> String
byLine artist licence =
    List.filter (\part -> part /= "") [ artist, licence ] |> String.join " - "


playerView : Maybe Current -> Int -> Ui.Element UiId
playerView found width =
    let
        position : Duration
        position =
            Maybe.map .position found |> Maybe.withDefault Quantity.zero

        length : Duration
        length =
            Maybe.map (\{ song } -> AudioFile.duration song.file) found |> Maybe.withDefault Quantity.zero
    in
    Ui.column
        gap
        [ Ui.text
            (Sprite.ellipsis App.bodySize
                App.sans
                (Units.ui width)
                (case found of
                    Just { song } ->
                        song.title

                    Nothing ->
                        "Nothing playing"
                )
            )
        , Ui.colorText Color.dimTextColor
            (Sprite.ellipsis App.bodySize
                App.sans
                (Units.ui width)
                (case found of
                    Just { song } ->
                        byLine song.artist song.licence

                    Nothing ->
                        ""
                )
            )
        , Ui.row
            gap
            [ button Music.Types.PreviousButton "Previous"
            , button Music.Types.PlayButton
                (if Maybe.map .playing found == Just True then
                    "Pause"

                 else
                    "Play"
                )
            , button Music.Types.NextButton "Next"
            , Ui.colorText Color.dimTextColor (clock position ++ " / " ++ clock length)
            ]
        , Ui.slider
            { id = UiId.Music Music.Types.SeekBar
            , width = Units.ui width
            , level = Quantity.ratio position (Quantity.max (Duration.milliseconds 1) length)
            }
        ]


{-| Minutes and seconds: 1:05
-}
clock : Duration -> String
clock duration =
    let
        seconds : Int
        seconds =
            floor (Duration.inSeconds duration)
    in
    String.fromInt (seconds // 60) ++ ":" ++ String.padLeft 2 '0' (String.fromInt (modBy 60 seconds))


songRow : Maybe Current -> Maybe Music.SongId.SongId -> Song -> Ui.TargetSize -> Ui.Element UiId
songRow found removing song =
    Ui.rowFromRight
        gap
        [ Ui.selectableButton2
            { id = UiId.Music (Music.Types.SongButton song.id), pad = Ui.padXY 6 2 }
            (Maybe.map (\current_ -> current_.song.id) found == Just song.id)
            (Ui.column2 0
                [ Ui.text2 song.title
                , dimText (byLine song.artist (byLine song.licence (clock (AudioFile.duration song.file))))
                ]
            )
        , Ui.fixed2
            (button (Music.Types.RemoveButton song.id)
                (if removing == Just song.id then
                    "Really remove?"

                 else
                    "Remove"
                )
            )
        ]


findView : Model -> Ui.TargetSize -> Ui.Element UiId
findView model =
    Ui.columnFromTop
        gap
        ([ \_ ->
            Ui.row
                gap
                [ Ui.textInput { id = searchInputId, style = textInputStyle, isValid = True }
                , button Music.Types.SearchButton "Search"
                ]
         , dimText "Creative Commons music from the Internet Archive's netlabels"
         ]
            ++ errorView model
            ++ (if model.loading == Nothing then
                    []

                else
                    [ dimText "Loading..." ]
               )
            ++ [ Ui.viewport2
                    (UiId.Music Music.Types.FindViewport)
                    (Ui.column2
                        2
                        (case model.album of
                            Nothing ->
                                List.indexedMap albumRow model.albums

                            Just { album, tracks } ->
                                [ \_ -> button Music.Types.BackButton "Back"
                                , Ui.text2 album.title
                                , dimText (byLine album.artist album.licence)
                                ]
                                    ++ (if
                                            List.all
                                                (\track -> isAdded track.url model || isDownloading track.url model)
                                                tracks
                                        then
                                            []

                                        else
                                            [ \_ -> button Music.Types.AddAllButton "Add all" ]
                                       )
                                    ++ List.indexedMap (trackRow model) tracks
                        )
                    )
               ]
        )


albumRow : Int -> Music.Archive.Album -> Ui.TargetSize -> Ui.Element UiId
albumRow index album =
    Ui.button2
        { id = UiId.Music (Music.Types.AlbumButton index), pad = Ui.padXY 6 2 }
        (Ui.column2 0 [ Ui.text2 album.title, dimText (byLine album.artist album.licence) ])


trackRow : Model -> Int -> Music.Archive.Track -> Ui.TargetSize -> Ui.Element UiId
trackRow model index track =
    Ui.rowFromRight
        gap
        [ Ui.text2 track.title
        , Ui.fixed2
            (if isAdded track.url model then
                Ui.colorText Color.dimTextColor "Added"

             else if isDownloading track.url model then
                Ui.colorText Color.dimTextColor "Downloading"

             else
                button (Music.Types.TrackButton index) "Add"
            )
        ]
