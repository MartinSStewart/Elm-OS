module MidiViewer exposing
    ( Browser
    , BuiltInSongFile
    , HeldNote
    , Model
    , OutMsg(..)
    , PlayedNote
    , Song
    , audio
    , builtInSongs
    , devicesChanged
    , expire
    , fileRead
    , init
    , inputStyle
    , isMediaPath
    , listed
    , loadSong
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , positionAt
    , received
    , scrolled
    , settingsTyped
    , spacebar
    , testFact
    , view
    , windowSizes
    )

{-| The MIDI app: what is being played on a piano keyboard plugged in by USB, live. An
Elm OS take on github.com/MartinSStewart/midi-viewer's piano roll: its notes coloured by
channel and see-through by velocity, its key lanes and the keys lighting up while they
sound, with notes coming in as they are played rather than from a file.

The keyboard lies along the bottom, so its keys are where the real keyboard's are; each
note grows up out of its key while the key is down, then rises away as time goes on.

The host (host/init/src/midi.rs) sends the keyboard's bytes as they come
(`received`), with the time it read them; `Midi.feed` puts them together into
messages. Only the last `keepFor` of notes is kept.

A .mid file can be played too, to practise along with: its notes fall towards the
keys, sounding as they reach them (MidiViewer/Piano.elm) unless muted. Space goes back
to a start point and plays from there, so a hard bit can be tried again and again.
Files are opened from a USB stick: the host mounts sticks read-only under /media
(host/init/src/removable.rs), and the app looks through their folders.

-}

import App
import Assets.Midi
import Audio exposing (Audio)
import Bytes exposing (Bytes)
import Bytes.Decode
import Color exposing (Color)
import Coord exposing (Coord)
import Effect exposing (Effect)
import Json.Encode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import MidiViewer.Midi
import MidiViewer.MidiFile
import MidiViewer.Piano
import MidiViewer.Types
import Nonempty exposing (Nonempty(..))
import Sprite
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units


type alias Model =
    { devices : List MidiViewer.Types.Device
    , -- Each device's messages read so far, by its id.
      parsers : List ( Int, MidiViewer.Midi.Parser )
    , -- The keys down now.
      held : List HeldNote
    , -- The notes let go, newest first.
      played : List PlayedNote
    , -- The last message, for the line under the keyboard.
      lastEvent : Maybe MidiViewer.Midi.MidiEvent
    , -- The last `keepBytes` bytes that came, oldest first, shown as they are under the
      -- keyboard: what a keyboard (or a USB MIDI cable) really sends.
      lastBytes : List Int
    , -- The .mid file being practised, if any.
      song : Maybe Song
    , muted : Bool
    , -- How fast the song plays, in percent (what the Tempo box says).
      tempoPercent : Int
    , -- How long Space waits before it plays, in ms (the Delay box).
      delayMs : Int
    , -- Looking for a .mid file to open.
      browser : Maybe Browser
    }


{-| A folder on a USB stick, and what is in it once listed (Nothing until then); or why
the last thing clicked couldn't be opened.
-}
type alias Browser =
    { path : String
    , entries : Maybe (List String)
    , problem : Maybe String
    }


{-| A song, and where it is: `position` (ms into it) as of `playingSince`, or where it
is paused.
-}
type alias Song =
    { name : String
    , song : MidiViewer.MidiFile.Song
    , position : Int
    , playingSince : Maybe Time.Posix
    , -- How fast it plays, in percent, as the Tempo box says.
      tempoPercent : Int
    , -- Where Space goes back to.
      startPoint : Int
    }


type alias HeldNote =
    { device : Int
    , channel : MidiViewer.Midi.Channel
    , note : MidiViewer.Midi.Note
    , velocity : MidiViewer.Midi.Velocity
    , start : Time.Posix
    }


type alias PlayedNote =
    { channel : MidiViewer.Midi.Channel
    , note : MidiViewer.Midi.Note
    , velocity : MidiViewer.Midi.Velocity
    , start : Time.Posix
    , end : Time.Posix
    }


init : Model
init =
    { devices = []
    , parsers = []
    , held = []
    , played = []
    , lastEvent = Nothing
    , lastBytes = []
    , song = Nothing
    , muted = False
    , tempoPercent = 100
    , delayMs = 0
    , browser = Nothing
    }


{-| Where the host mounts USB sticks.
-}
mediaDir : String
mediaDir =
    "/media"


isMediaPath : String -> Bool
isMediaPath path =
    path == mediaDir || String.startsWith (mediaDir ++ "/") path


isMidiFile : String -> Bool
isMidiFile name =
    String.endsWith ".mid" (String.toLower name) || String.endsWith ".midi" (String.toLower name)


{-| The folder a path is in.
-}
parent : String -> String
parent path =
    String.split "/" path |> List.reverse |> List.drop 1 |> List.reverse |> String.join "/"


fileName : String -> String
fileName path =
    String.split "/" path |> List.reverse |> List.head |> Maybe.withDefault path


keepBytes : Int
keepBytes =
    24


{-| Notes that ended longer ago than this are dropped, and only the newest `keepNotes`.
-}
keepFor : Int
keepFor =
    120 * 1000


keepNotes : Int
keepNotes =
    2000


{-| What the MIDI app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | Host (List Effect)
    | -- The Tempo or Delay box lets go of the keys.
      LeaveBox


toOutMsg : ( Model, List Effect ) -> ( Model, OutMsg )
toOutMsg ( model, effects ) =
    ( model
    , if List.isEmpty effects then
        NoOutMsg

      else
        Host effects
    )


onClick : App.Event MidiViewer.Types.UiId -> MidiViewer.Types.UiId -> Model -> ( Model, OutMsg )
onClick appEvent id model =
    click appEvent.time id model |> toOutMsg


{-| A key. In the Tempo or Delay box, Enter leaves it and the rest type in it.
Otherwise Space goes back to the start point, and the buttons' hotkeys press them.
-}
onKey : App.Event MidiViewer.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey appEvent press model =
    if List.any (\id -> appEvent.focus == Just id) [ MidiViewer.Types.TempoInput, MidiViewer.Types.DelayInput ] then
        if press.key == Keyboard.Enter then
            ( model, LeaveBox )

        else
            ( model, NoOutMsg )

    else if appEvent.ctrl || appEvent.alt || (press.repeat && not (isSeekKey press.key)) then
        -- (Space held down would start and reset the song over and over.)
        ( model, NoOutMsg )

    else if press.key == Keyboard.Spacebar && model.song /= Nothing then
        ( spacebar appEvent.time model, NoOutMsg )

    else
        case hotkey press.key model of
            Just id ->
                click appEvent.time id model |> toOutMsg

            Nothing ->
                ( model, NoOutMsg )


{-| Left and Right, which go on moving through the song while they are held.
-}
isSeekKey : Keyboard.Key -> Bool
isSeekKey key =
    key == Keyboard.ArrowLeft || key == Keyboard.ArrowRight


{-| The seek bar was moved: the song goes there.
-}
onSlide : App.Event MidiViewer.Types.UiId -> MidiViewer.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide appEvent id level model =
    case id of
        MidiViewer.Types.SeekBar ->
            ( seek appEvent.time level model, NoOutMsg )

        MidiViewer.Types.ClearButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.PlayButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.ToStartButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.SetStartButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.BackButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.ForwardButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.MuteButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.OpenFileButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.UpButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.CancelButton ->
            ( model, NoOutMsg )

        MidiViewer.Types.FileEntry _ ->
            ( model, NoOutMsg )

        MidiViewer.Types.BuiltInSong _ ->
            ( model, NoOutMsg )

        MidiViewer.Types.FilesViewport ->
            ( model, NoOutMsg )

        MidiViewer.Types.RollArea ->
            ( model, NoOutMsg )

        MidiViewer.Types.TempoInput ->
            ( model, NoOutMsg )

        MidiViewer.Types.DelayInput ->
            ( model, NoOutMsg )

        MidiViewer.Types.AppFrame ->
            ( model, NoOutMsg )


{-| What the Tempo and Delay boxes say sets the speed and the delay.
-}
onTextInput : App.Event MidiViewer.Types.UiId -> MidiViewer.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput appEvent _ _ model =
    let
        text : MidiViewer.Types.UiId -> String
        text id =
            Ui.getTextInput (UiId.MidiViewer id) appEvent |> .current |> .text
    in
    ( settingsTyped appEvent.time
        { tempo = text MidiViewer.Types.TempoInput, delay = text MidiViewer.Types.DelayInput }
        model
    , NoOutMsg
    )


{-| A click on one of the app's buttons, at wall-clock time `now`.
-}
click : Maybe Time.Posix -> MidiViewer.Types.UiId -> Model -> ( Model, List Effect )
click now id model =
    case id of
        MidiViewer.Types.OpenFileButton ->
            ( { model
                | browser = Just { path = mediaDir, entries = Nothing, problem = Nothing }
                , song = Maybe.map (pause now) model.song
              }
            , [ Effect.MountRemovable ]
            )

        MidiViewer.Types.UpButton ->
            case model.browser of
                Just browser ->
                    if browser.path == mediaDir then
                        ( model, [] )

                    else
                        ( { model
                            | browser = Just { path = parent browser.path, entries = Nothing, problem = Nothing }
                          }
                        , [ Effect.ListDir (parent browser.path) ]
                        )

                Nothing ->
                    ( model, [] )

        MidiViewer.Types.CancelButton ->
            ( { model | browser = Nothing }, [] )

        MidiViewer.Types.FileEntry name ->
            case model.browser of
                Just browser ->
                    let
                        path =
                            browser.path ++ "/" ++ name
                    in
                    if isMidiFile name then
                        ( { model | browser = Just { browser | problem = Just ("Opening " ++ name ++ "...") } }
                        , [ Effect.ReadFile path ]
                        )

                    else
                        -- A folder, most likely: if it isn't, listing it says so.
                        ( { model | browser = Just { path = path, entries = Nothing, problem = Nothing } }
                        , [ Effect.ListDir path ]
                        )

                Nothing ->
                    ( model, [] )

        MidiViewer.Types.FilesViewport ->
            ( model, [] )

        MidiViewer.Types.BuiltInSong name ->
            case List.filter (\song -> song.name == name) builtInSongs of
                song :: _ ->
                    case loadSong song.name (LargeData.get song.file) model of
                        Ok loaded ->
                            ( { loaded | browser = Nothing }, [] )

                        Err problem ->
                            ( { model
                                | browser =
                                    Maybe.map
                                        (\browser -> { browser | problem = Just (name ++ ": " ++ problem) })
                                        model.browser
                              }
                            , []
                            )

                [] ->
                    ( model, [] )

        MidiViewer.Types.ClearButton ->
            ( onClickModel now id model, [] )

        MidiViewer.Types.PlayButton ->
            ( onClickModel now id model, [] )

        MidiViewer.Types.ToStartButton ->
            ( onClickModel now id model, [] )

        MidiViewer.Types.SetStartButton ->
            ( onClickModel now id model, [] )

        MidiViewer.Types.BackButton ->
            ( onClickModel now id model, [] )

        MidiViewer.Types.ForwardButton ->
            ( onClickModel now id model, [] )

        MidiViewer.Types.MuteButton ->
            ( onClickModel now id model, [] )

        MidiViewer.Types.RollArea ->
            ( model, [] )

        MidiViewer.Types.TempoInput ->
            ( model, [] )

        MidiViewer.Types.DelayInput ->
            ( model, [] )

        MidiViewer.Types.SeekBar ->
            ( model, [] )

        MidiViewer.Types.AppFrame ->
            ( model, [] )


{-| What is in a folder on a USB stick (Nothing: it couldn't be listed).
-}
listed : String -> Maybe (List String) -> Model -> ( Model, List Effect )
listed path entries model =
    case model.browser of
        Just browser ->
            if path /= browser.path then
                ( model, [] )

            else
                case entries of
                    Just names ->
                        ( { model | browser = Just { browser | entries = Just (sortEntries (List.filter isListed names)) } }
                        , []
                        )

                    Nothing ->
                        if path == mediaDir then
                            ( { model | browser = Just { browser | entries = Just [] } }, [] )

                        else
                            -- Not a folder: back up, saying so.
                            ( { model
                                | browser =
                                    Just
                                        { path = parent path
                                        , entries = Nothing
                                        , problem = Just (fileName path ++ " isn't a .mid file or a folder.")
                                        }
                              }
                            , [ Effect.ListDir (parent path) ]
                            )

        Nothing ->
            ( model, [] )


{-| Folders first, then files, each by name whatever its case.
-}
sortEntries : List String -> List String
sortEntries names =
    List.sortBy
        (\name ->
            ( if isMidiFile name then
                1

              else
                0
            , String.toLower name
            )
        )
        names


{-| What the browser lists: .mid files, and what look like folders (no extension), but
not hidden files, nor what Windows keeps on sticks.
-}
isListed : String -> Bool
isListed name =
    let
        extension =
            case List.reverse (String.split "." name) of
                last :: _ :: _ ->
                    Just last

                _ ->
                    Nothing
    in
    not (String.startsWith "." name)
        && (name /= "System Volume Information")
        && (case extension of
                Just ext ->
                    isMidiFile name || String.length ext > 4 || String.contains " " ext

                Nothing ->
                    True
           )


{-| A file the browser asked for, read (Nothing: it couldn't be).
-}
fileRead : String -> Maybe Bytes -> Model -> Model
fileRead path data model =
    case model.browser of
        Just browser ->
            if parent path /= browser.path then
                model

            else
                case data of
                    Just bytes ->
                        case loadSong (fileName path) bytes model of
                            Ok loaded ->
                                { loaded | browser = Nothing }

                            Err problem ->
                                { model
                                    | browser = Just { browser | problem = Just (fileName path ++ ": " ++ problem) }
                                }

                    Nothing ->
                        { model
                            | browser =
                                Just
                                    { browser
                                        | problem =
                                            Just
                                                ("Couldn't read " ++ fileName path ++ ". Was the stick taken out?")
                                    }
                        }

        Nothing ->
            model


{-| The window opened.
-}
onAppOpen : App.Event MidiViewer.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| The window closed: the song stops playing.
-}
onAppClose : App.Event MidiViewer.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose appEvent model =
    ( { model | song = Maybe.map (pause appEvent.time) model.song }, NoOutMsg )


onClickModel : Maybe Time.Posix -> MidiViewer.Types.UiId -> Model -> Model
onClickModel now id model =
    case id of
        MidiViewer.Types.PlayButton ->
            { model
                | song =
                    Maybe.map
                        (\song ->
                            if isPlaying now song then
                                pause now song

                            else if positionAt now song >= song.song.durationMs then
                                -- At the end: from the start point again.
                                play now { song | position = song.startPoint, playingSince = Nothing }

                            else
                                play now song
                        )
                        model.song
            }

        MidiViewer.Types.ToStartButton ->
            spacebar now model

        MidiViewer.Types.SetStartButton ->
            { model | song = Maybe.map (\song -> { song | startPoint = positionAt now song }) model.song }

        MidiViewer.Types.BackButton ->
            { model | song = Maybe.map (moveBy now -5000) model.song }

        MidiViewer.Types.ForwardButton ->
            { model | song = Maybe.map (moveBy now 5000) model.song }

        MidiViewer.Types.MuteButton ->
            { model | muted = not model.muted }

        MidiViewer.Types.OpenFileButton ->
            model

        MidiViewer.Types.UpButton ->
            model

        MidiViewer.Types.CancelButton ->
            model

        MidiViewer.Types.FileEntry _ ->
            model

        MidiViewer.Types.BuiltInSong _ ->
            model

        MidiViewer.Types.FilesViewport ->
            model

        MidiViewer.Types.RollArea ->
            model

        MidiViewer.Types.TempoInput ->
            model

        MidiViewer.Types.DelayInput ->
            model

        MidiViewer.Types.SeekBar ->
            model

        MidiViewer.Types.ClearButton ->
            -- Lets go of held keys too: a key whose release got lost (a cable that
            -- garbles bytes) would otherwise stay held.
            { model | held = [], played = [], lastEvent = Nothing, lastBytes = [] }

        MidiViewer.Types.AppFrame ->
            model


{-| A .mid file, read: it is paused at its start, where its start point is too, or it
couldn't be read (why).
-}
loadSong : String -> Bytes -> Model -> Result String Model
loadSong name data model =
    MidiViewer.MidiFile.fromBytes data
        |> Result.map
            (\song ->
                { model
                    | song =
                        Just
                            { name = name
                            , song = song
                            , position = 0
                            , playingSince = Nothing
                            , tempoPercent = model.tempoPercent
                            , startPoint = 0
                            }
                }
            )


{-| The button a key presses (P play or pause, S start here, Left and Right 5 s back and
forward, M mute, O open a file, C clear, and in the file list Escape cancels and Backspace
goes up a folder, and L looks for a stick again). Space, which resets the song, is `spacebar`.
-}
hotkey : Keyboard.Key -> Model -> Maybe MidiViewer.Types.UiId
hotkey key model =
    let
        whenSong id =
            if model.song /= Nothing then
                Just id

            else
                Nothing
    in
    case model.browser of
        Just _ ->
            case key of
                Keyboard.Escape ->
                    Just MidiViewer.Types.CancelButton

                Keyboard.Backspace ->
                    Just MidiViewer.Types.UpButton

                Keyboard.Character "l" ->
                    -- It looks from the start again.
                    Just MidiViewer.Types.OpenFileButton

                _ ->
                    Nothing

        Nothing ->
            case key of
                Keyboard.Character "o" ->
                    Just MidiViewer.Types.OpenFileButton

                Keyboard.Character "p" ->
                    whenSong MidiViewer.Types.PlayButton

                Keyboard.Character "s" ->
                    whenSong MidiViewer.Types.SetStartButton

                Keyboard.Character "m" ->
                    whenSong MidiViewer.Types.MuteButton

                Keyboard.ArrowLeft ->
                    whenSong MidiViewer.Types.BackButton

                Keyboard.ArrowRight ->
                    whenSong MidiViewer.Types.ForwardButton

                _ ->
                    Nothing


{-| Space: a song that plays (or is paused somewhere else) goes back to the start point
and waits there; space again, at the start point, plays it.
-}
spacebar : Maybe Time.Posix -> Model -> Model
spacebar now model =
    let
        pressed song =
            if song.playingSince == Nothing && song.position == song.startPoint then
                -- After the delay: the song waits at its start until then.
                play (Maybe.map (\time -> Time.millisToPosix (Time.posixToMillis time + model.delayMs)) now) song

            else
                { song | position = song.startPoint, playingSince = Nothing }
    in
    { model | song = Maybe.map pressed model.song }


{-| The song goes to this level (0 to 1) of it.
-}
seek : Maybe Time.Posix -> Float -> Model -> Model
seek now level model =
    { model
        | song =
            Maybe.map
                (\song -> moveBy now (round (level * toFloat song.song.durationMs) - positionAt now song) song)
                model.song
    }


{-| The wheel or touchpad moved the roll: `pixels` of it (positive is down, which goes
back in time as the notes fall down the roll).
-}
scrolled : Maybe Time.Posix -> Float -> Model -> Model
scrolled now pixels model =
    { model | song = Maybe.map (moveBy now (round (-pixels * 1000 / pixelsPerSecond))) model.song }


{-| Text typed in the Tempo and Delay boxes: a speed in percent (10 to 400) and a number of
seconds (0 to 60), each kept as it was while the text isn't a number.
-}
settingsTyped : Maybe Time.Posix -> { tempo : String, delay : String } -> Model -> Model
settingsTyped now typed model =
    let
        tempo =
            case String.toInt (String.trim (String.replace "%" "" typed.tempo)) of
                Just percent ->
                    clamp 10 400 percent

                Nothing ->
                    model.tempoPercent

        delay =
            case String.toFloat (String.trim (String.replace "," "." typed.delay)) of
                Just seconds ->
                    round (clamp 0 60 seconds * 1000)

                Nothing ->
                    model.delayMs

        -- A song that plays carries on from where it is, at the new speed.
        retimed song =
            if song.tempoPercent == tempo then
                song

            else
                case song.playingSince of
                    Just since ->
                        if
                            Maybe.map Time.posixToMillis now
                                |> Maybe.withDefault 0
                                |> (\millis -> millis < Time.posixToMillis since)
                        then
                            { song | tempoPercent = tempo }

                        else
                            { song | position = positionAt now song, playingSince = now, tempoPercent = tempo }

                    Nothing ->
                        { song | tempoPercent = tempo }
    in
    { model | tempoPercent = tempo, delayMs = delay, song = Maybe.map retimed model.song }


{-| The Tempo and Delay boxes' style.
-}
inputStyle : TextInput.Style
inputStyle =
    { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = Units.ui 56, masked = False }


{-| Where the song is at time `now`, in ms (before the first frame, where it was last): no
further than its end, which it stays at.
-}
positionAt : Maybe Time.Posix -> Song -> Int
positionAt maybeNow song =
    case song.playingSince of
        Just since ->
            case maybeNow of
                Just now ->
                    song.position
                        + max 0 (Time.posixToMillis now - Time.posixToMillis since)
                        * song.tempoPercent
                        // 100
                        |> min song.song.durationMs

                Nothing ->
                    song.position

        Nothing ->
            song.position


{-| Playing, and not past its end yet.
-}
isPlaying : Maybe Time.Posix -> Song -> Bool
isPlaying now song =
    song.playingSince /= Nothing && positionAt now song < song.song.durationMs


play : Maybe Time.Posix -> Song -> Song
play now song =
    -- Without a clock yet (no frame since starting), it waits paused.
    { song | position = positionAt now song, playingSince = now }


pause : Maybe Time.Posix -> Song -> Song
pause now song =
    { song | position = min song.song.durationMs (positionAt now song), playingSince = Nothing }


moveBy : Maybe Time.Posix -> Int -> Song -> Song
moveBy now ms song =
    let
        position =
            clamp 0 song.song.durationMs (positionAt now song + ms)
    in
    { song
        | position = position
        , playingSince =
            case song.playingSince of
                Just _ ->
                    now

                Nothing ->
                    Nothing
    }



-- SOUND


{-| The song's notes, while it plays and isn't muted (`Persist.Config`'s `audio`).

Only the notes around now are given, so that a long song isn't thousands of sounds at
once; which ones changes every few seconds rather than every frame, as the audio
process is sent the whole description each time it changes.

-}
audio : Maybe Time.Posix -> App.AppAudio Model
audio now =
    App.AppAudio (soundNow now)


soundNow : Maybe Time.Posix -> Model -> Audio
soundNow now model =
    case model.song of
        Just song ->
            case song.playingSince of
                Just since ->
                    if model.muted then
                        Audio.silence

                    else
                        let
                            at =
                                positionAt now song

                            -- The notes starting in this window of the song: back far
                            -- enough for the lowest notes (the longest sounds) to ring out,
                            -- and on past where the next window starts.
                            window =
                                (at // 2000) * 2000

                            from =
                                max song.position (window - 6000)

                            to =
                                window + 4000

                            wallClock ms =
                                Time.millisToPosix
                                    (Time.posixToMillis since + (ms - song.position) * 100 // song.tempoPercent)
                        in
                        song.song.notes
                            |> List.filter
                                (\note -> note.startMs >= from && note.startMs < to && note.endMs + 200 > window)
                            |> List.map
                                (\note ->
                                    MidiViewer.Piano.note note.note note.velocity (wallClock note.startMs) (wallClock note.endMs)
                                )
                            |> Audio.group

                Nothing ->
                    Audio.silence

        Nothing ->
            Audio.silence


{-| The MIDI inputs now. Keys held on one that has gone (or was opened again, which a
restart does) are let go of without a trace: when they went up is unknown.
-}
devicesChanged : List MidiViewer.Types.Device -> Model -> Model
devicesChanged devices model =
    let
        still id =
            List.any (\device -> device.id == id) devices
    in
    { model
        | devices = devices
        , parsers = List.filter (\( id, _ ) -> still id) model.parsers
        , held = List.filter (\held -> still held.device) model.held
    }


{-| Bytes from MIDI input `deviceId`, read at `time`.
-}
received : Int -> Time.Posix -> Bytes -> Model -> Model
received deviceId time data model =
    let
        parser =
            List.filter (\( id, _ ) -> id == deviceId) model.parsers
                |> List.head
                |> Maybe.map Tuple.second
                |> Maybe.withDefault MidiViewer.Midi.initParser

        bytes =
            bytesToList data

        ( parsed, events ) =
            MidiViewer.Midi.feed bytes parser

        withEvents =
            List.foldl (event deviceId time) model events
    in
    { withEvents
        | parsers = ( deviceId, parsed ) :: List.filter (\( id, _ ) -> id /= deviceId) model.parsers
        , played =
            List.filter (\note -> Time.posixToMillis note.end > Time.posixToMillis time - keepFor) withEvents.played
                |> List.take keepNotes
        , lastEvent =
            case List.reverse events of
                last :: _ ->
                    Just last

                [] ->
                    model.lastEvent
        , lastBytes =
            let
                all =
                    model.lastBytes ++ bytes
            in
            List.drop (List.length all - keepBytes) all
    }


event : Int -> Time.Posix -> MidiViewer.Midi.MidiEvent -> Model -> Model
event deviceId time midiEvent model =
    case midiEvent of
        MidiViewer.Midi.NoteOn channel note velocity ->
            let
                released =
                    release deviceId time channel note model
            in
            { released
                | held =
                    released.held
                        ++ [ { device = deviceId, channel = channel, note = note, velocity = velocity, start = time } ]
            }

        MidiViewer.Midi.NoteOff channel note _ ->
            release deviceId time channel note model

        MidiViewer.Midi.NoteAfterTouch _ _ _ ->
            model

        MidiViewer.Midi.ControlChange _ _ _ ->
            model

        MidiViewer.Midi.ProgramChange _ _ ->
            model

        MidiViewer.Midi.ChannelAfterTouch _ _ ->
            model

        MidiViewer.Midi.PitchBend _ _ ->
            model

        MidiViewer.Midi.SysEx _ ->
            model


{-| A key held for more than `maxHold` is let go: some MIDI inputs garble bytes, and a
lost release would leave it down for ever.
-}
expire : Time.Posix -> Model -> Model
expire time model =
    let
        isOld held =
            Time.posixToMillis time - Time.posixToMillis held.start > maxHold
    in
    if List.any isOld model.held then
        List.foldl
            (\held -> release held.device time held.channel held.note)
            model
            (List.filter isOld model.held)

    else
        model


maxHold : Int
maxHold =
    2000


{-| The key goes up, if it was down: it becomes a played note.
-}
release : Int -> Time.Posix -> MidiViewer.Midi.Channel -> MidiViewer.Midi.Note -> Model -> Model
release deviceId time channel note model =
    let
        isIt held =
            held.device == deviceId && held.channel == channel && held.note == note

        ( up, stillDown ) =
            List.partition isIt model.held
    in
    { model
        | held = stillDown
        , played =
            List.map
                (\held ->
                    { channel = held.channel
                    , note = held.note
                    , velocity = held.velocity
                    , start = held.start
                    , end = time
                    }
                )
                up
                ++ model.played
    }


{-| For the QEMU tests (Main.testFacts): the MIDI inputs' names, the keys down, and how
many notes have been played.
-}
testFact : Model -> Json.Encode.Value
testFact model =
    Json.Encode.object
        [ ( "devices", Json.Encode.list (\device -> Json.Encode.string device.name) model.devices )
        , ( "held", Json.Encode.list (\held -> Json.Encode.string (MidiViewer.Midi.noteName held.note)) model.held )
        , ( "played", Json.Encode.int (List.length model.played) )
        , ( "song"
          , case model.song of
                Just song ->
                    Json.Encode.object
                        [ ( "name", Json.Encode.string song.name )
                        , ( "notes", Json.Encode.int (List.length song.song.notes) )
                        , ( "playing", Json.Encode.bool (song.playingSince /= Nothing) )
                        , ( "startPoint", Json.Encode.int song.startPoint )
                        ]

                Nothing ->
                    Json.Encode.null
          )
        , ( "muted", Json.Encode.bool model.muted )
        ]


bytesToList : Bytes -> List Int
bytesToList bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, soFar ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse soFar))

                else
                    Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: soFar )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen, Layout.EighthScreen ]


{-| The window, `size` big, at wall-clock time `now` (the last frame's).
-}
view : Coord Units.UiPixels -> Maybe Time.Posix -> Model -> Ui.Element UiId
view size now model =
    App.smallWindow
        { id = UiId.MidiViewer MidiViewer.Types.AppFrame, title = "MIDI", size = size }
        (rows now model)


rows : Maybe Time.Posix -> Model -> Coord Units.UiPixels -> Ui.Element UiId
rows maybeNow model size =
    let
        width =
            Coord.xRaw size

        gap =
            4

        footer =
            Ui.leftAndRight
                (Coord.x size)
                (Ui.colorText Color.dimTextColor
                    (case model.lastEvent of
                        Just last ->
                            MidiViewer.Midi.eventToString last

                        Nothing ->
                            " "
                    )
                )
                (Ui.colorText
                    (if List.isEmpty model.devices then
                        Color.dimTextColor

                     else
                        Color.successColor
                    )
                    (devicesText model.devices)
                )

        controls =
            songControls maybeNow width model

        rollSize =
            Coord.xy
                width
                (Coord.yRaw size - Coord.yRaw (Ui.size controls) - Coord.yRaw (Ui.size footer) - 3 * gap |> max 40)

        -- Before the first frame, the newest note's time.
        now =
            case maybeNow of
                Just time ->
                    Time.posixToMillis time

                Nothing ->
                    List.map (\held -> Time.posixToMillis held.start) model.held
                        ++ List.map (\note -> Time.posixToMillis note.end) model.played
                        |> List.maximum
                        |> Maybe.withDefault 0
    in
    case model.browser of
        Just browser ->
            files browser (Coord.xy width (Coord.yRaw size - gap))

        Nothing ->
            Ui.column gap
                [ controls
                , Ui.elWithId
                    (UiId.MidiViewer MidiViewer.Types.RollArea)
                    { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                    (Ui.inFront
                        (( Coord.origin
                         , Ui.triangles
                            { size = rollSize
                            , triangles =
                                case model.song of
                                    Just song ->
                                        songRoll (positionAt maybeNow song) rollSize model song

                                    Nothing ->
                                        pianoRoll now rollSize model
                            }
                         )
                            :: keyNames rollSize
                        )
                    )
                , footer
                ]


{-| Looking through a USB stick's folders for a .mid file, in `size`.
-}
files : Browser -> Coord Units.UiPixels -> Ui.Element UiId
files browser size =
    let
        button id label =
            Ui.button { id = UiId.MidiViewer id, pad = Ui.padXY 6 3 } (Ui.text label)

        sectionTitle string =
            Ui.customText Sprite.Small
                [ { text = string, color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing } ]

        builtIn =
            Ui.column 2
                (sectionTitle "Built in"
                    :: List.map (\song -> button (MidiViewer.Types.BuiltInSong song.name) song.name) builtInSongs
                )

        top =
            Ui.column 4
                [ sectionTitle ("USB stick" ++ String.dropLeft (String.length mediaDir) browser.path)
                , Ui.row 6
                    ((if browser.path == mediaDir then
                        []

                      else
                        [ button MidiViewer.Types.UpButton "Up (Backspace)" ]
                     )
                        ++ [ Ui.button { id = UiId.MidiViewer MidiViewer.Types.OpenFileButton, pad = Ui.padXY 6 3 }
                                (App.hotkeyLabel "" "L" "ook again")
                           ]
                    )
                , case browser.problem of
                    Just problem ->
                        Ui.colorText Color.errorColor problem

                    Nothing ->
                        Ui.empty
                ]

        list =
            case browser.entries of
                Nothing ->
                    Ui.colorText Color.dimTextColor "Looking..."

                Just [] ->
                    Ui.colorText Color.dimTextColor
                        (if browser.path == mediaDir then
                            "No USB stick found. Plug one in with .mid files on it, then press Look again."

                         else
                            "This folder is empty."
                        )

                Just entries ->
                    Ui.column 2
                        (List.map
                            (\name ->
                                if isMidiFile name then
                                    button (MidiViewer.Types.FileEntry name) name

                                else
                                    Ui.button
                                        { id = UiId.MidiViewer (MidiViewer.Types.FileEntry name), pad = Ui.padXY 6 3 }
                                        (Ui.colorText Color.dimTextColor (name ++ "/"))
                            )
                            entries
                        )
    in
    Ui.column 8
        [ button MidiViewer.Types.CancelButton "Cancel (Esc)"
        , builtIn
        , top
        , Ui.viewport
            { id = UiId.MidiViewer MidiViewer.Types.FilesViewport
            , viewportHeight =
                Units.ui
                    (max 20
                        (Coord.yRaw size
                            - Coord.yRaw (Ui.size (button MidiViewer.Types.CancelButton "Cancel (Esc)"))
                            - Coord.yRaw (Ui.size builtIn)
                            - Coord.yRaw (Ui.size top)
                            - 24
                        )
                    )
            }
            (Ui.left (Coord.x size) (Ui.el { pad = Ui.padXY 6 6, style = Ui.NoBorderOrFill } list))
        ]


openSong : Ui.Element UiId
openSong =
    Ui.button { id = UiId.MidiViewer MidiViewer.Types.OpenFileButton, pad = Ui.padXY 6 3 } (App.hotkeyLabel "" "O" "pen .mid file")


{-| Playing the song: where it is, and buttons to move about in it.
-}
songControls : Maybe Time.Posix -> Int -> Model -> Ui.Element UiId
songControls now width model =
    case model.song of
        Just song ->
            let
                button id label =
                    Ui.button { id = UiId.MidiViewer id, pad = Ui.padXY 6 3 } label
            in
            Ui.column 4
                [ Ui.row 6
                    [ button MidiViewer.Types.PlayButton
                        (if isPlaying now song then
                            App.hotkeyLabel "" "P" "ause"

                         else
                            App.hotkeyLabel "" "P" "lay"
                        )
                    , button MidiViewer.Types.ToStartButton (Ui.text "Reset (Space)")
                    , button MidiViewer.Types.SetStartButton (App.hotkeyLabel "" "S" "tart here")
                    , Ui.checkbox { id = UiId.MidiViewer MidiViewer.Types.MuteButton, pad = Ui.padXY 6 3, isChecked = model.muted } (App.hotkeyLabel "" "M" "ute")
                    , Ui.el
                        { pad = Ui.padXY 0 3, style = Ui.NoBorderOrFill }
                        (Ui.colorText Color.dimTextColor "Tempo %")
                    , Ui.textInput { id = UiId.MidiViewer MidiViewer.Types.TempoInput, style = inputStyle, isValid = True }
                    , Ui.el
                        { pad = Ui.padXY 0 3, style = Ui.NoBorderOrFill }
                        (Ui.colorText Color.dimTextColor "Delay s")
                    , Ui.textInput { id = UiId.MidiViewer MidiViewer.Types.DelayInput, style = inputStyle, isValid = True }
                    , openSong
                    ]
                , Ui.colorText Color.dimTextColor
                    (song.name
                        ++ "   "
                        ++ clock (positionAt now song)
                        ++ " / "
                        ++ clock song.song.durationMs
                        ++ "   start "
                        ++ clock song.startPoint
                    )
                , seekBar now width song
                ]

        Nothing ->
            Ui.row
                16
                [ Ui.colorText Color.dimTextColor "No song open.", openSong ]


{-| How far into the song it is, and where its start point is. The mouse moves the song along it.
-}
seekBar : Maybe Time.Posix -> Int -> Song -> Ui.Element UiId
seekBar now width song =
    let
        levelAt : Int -> Float
        levelAt ms =
            toFloat ms / toFloat (max 1 song.song.durationMs)

        slider : Ui.Element UiId
        slider =
            Ui.slider
                { id = UiId.MidiViewer MidiViewer.Types.SeekBar
                , width = Units.ui width
                , level = levelAt (positionAt now song)
                }

        height : Int
        height =
            Coord.yRaw (Ui.size slider)
    in
    Ui.inFront
        [ ( Coord.origin, slider )
        , ( Coord.xy (Ui.sliderMiddle (Units.ui width) (levelAt song.startPoint) - 1) 0
          , Ui.triangles
                { size = Coord.xy 2 height
                , triangles = rect Color.midiStartPointColor 0 0 2 (toFloat height)
                }
          )
        ]


{-| Minutes, seconds and tenths: 1:05.3
-}
clock : Int -> String
clock ms =
    String.fromInt (ms // 60000)
        ++ ":"
        ++ String.padLeft 2 '0' (String.fromInt (modBy 60 (ms // 1000)))
        ++ "."
        ++ String.fromInt (modBy 10 (ms // 100))


devicesText : List MidiViewer.Types.Device -> String
devicesText devices =
    case devices of
        [] ->
            "No MIDI keyboard. Plug one in by USB."

        _ ->
            String.join ", " (List.map .name devices) ++ " connected"



-- THE PIANO ROLL


{-| A piano's 88 keys: A0 to C8.
-}
lowest : MidiViewer.Midi.Note
lowest =
    21


highest : MidiViewer.Midi.Note
highest =
    108


whiteKeys : Int
whiteKeys =
    52


{-| How far notes rise in a second, in UI pixels.
-}
pixelsPerSecond : Float
pixelsPerSecond =
    100


{-| The white keys below `note` from C-1 (note 0).
-}
whiteIndex : MidiViewer.Midi.Note -> Int
whiteIndex note =
    let
        inOctave =
            case modBy 12 note of
                0 ->
                    0

                1 ->
                    1

                2 ->
                    1

                3 ->
                    2

                4 ->
                    2

                5 ->
                    3

                6 ->
                    4

                7 ->
                    4

                8 ->
                    5

                9 ->
                    5

                10 ->
                    6

                _ ->
                    6
    in
    (note // 12) * 7 + inOctave


type alias Layout =
    { left : Float
    , whiteWidth : Float
    , blackWidth : Float
    , rollHeight : Float
    , keysHeight : Float
    }


layout : Coord Units.UiPixels -> Layout
layout size =
    let
        whiteWidth =
            toFloat (max 4 (Coord.xRaw size // whiteKeys))

        height =
            toFloat (Coord.yRaw size)

        keysHeight =
            clamp 24 (height * 0.3) (whiteWidth * 6)
    in
    { left = toFloat (floor ((toFloat (Coord.xRaw size) - whiteWidth * toFloat whiteKeys) / 2))
    , whiteWidth = whiteWidth
    , blackWidth = toFloat (round (whiteWidth * 0.6))
    , rollHeight = height - keysHeight
    , keysHeight = keysHeight
    }


{-| Where a key's lane starts, and how wide it is.
-}
lane : Layout -> MidiViewer.Midi.Note -> ( Float, Float )
lane l note =
    let
        white =
            toFloat (whiteIndex note - whiteIndex lowest)
    in
    if MidiViewer.Midi.isBlackKey note then
        ( l.left + white * l.whiteWidth - l.blackWidth / 2, l.blackWidth )

    else
        ( l.left + white * l.whiteWidth, l.whiteWidth )


{-| The name of each C (C4 is middle C) at the bottom of its key, if the keys are wide enough,
to find the place on the real keyboard.
-}
keyNames : Coord Units.UiPixels -> List ( Coord Units.UiPixels, Ui.Element UiId )
keyNames size =
    let
        l =
            layout size

        name note =
            let
                ( x, w ) =
                    lane l note

                label =
                    Ui.colorText Color.midiKeyNameColor (MidiViewer.Midi.noteName note)

                ( labelWidth, labelHeight ) =
                    Coord.toTuple (Ui.size label)
            in
            if toFloat labelWidth + 2 > w || toFloat labelHeight > l.keysHeight * 0.38 then
                Nothing

            else
                Just
                    ( Coord.xy (round (x + (w - 1 - toFloat labelWidth) / 2)) (Coord.yRaw size - labelHeight - 2)
                    , label
                    )
    in
    List.range lowest highest
        |> List.filter (\note -> modBy 12 note == 0)
        |> List.filterMap name


pianoRoll : Int -> Coord Units.UiPixels -> Model -> List (Sprite.Triangle Units.UiPixels)
pianoRoll now size model =
    let
        l =
            layout size

        -- The roll is as wide as the keyboard.
        width =
            l.whiteWidth * toFloat whiteKeys

        notes =
            List.range lowest highest

        ( whites, blacks ) =
            List.partition (\note -> not (MidiViewer.Midi.isBlackKey note)) notes

        -- The keys sounding now: their channel's colour.
        heldOn note =
            List.filter (\held -> held.note == note) model.held |> List.head

        y : Int -> Float
        y time =
            l.rollHeight - toFloat (now - time) * pixelsPerSecond / 1000

        background =
            rect (Color.midiRollColor { blackLane = False, line = False }) l.left 0 width l.rollHeight
                ++ List.concatMap
                    (\note ->
                        let
                            ( x, w ) =
                                lane l note
                        in
                        rect (Color.midiRollColor { blackLane = True, line = False }) x 0 w l.rollHeight
                    )
                    blacks
                -- Between octaves (B and C) and between E and F, where white keys meet
                -- with no black key between them.
                ++ List.concatMap
                    (\note ->
                        if modBy 12 note == 0 || modBy 12 note == 5 then
                            rect
                                (Color.midiRollColor { blackLane = False, line = True })
                                (Tuple.first (lane l note))
                                0
                                1
                                l.rollHeight

                        else
                            []
                    )
                    whites

        -- A line for each second, going up with the notes.
        seconds =
            List.range 0 (ceiling (l.rollHeight / pixelsPerSecond))
                |> List.concatMap
                    (\ago ->
                        let
                            lineY =
                                y ((now // 1000 - ago) * 1000)
                        in
                        if lineY >= 0 && lineY < l.rollHeight then
                            rect (Color.midiRollColor { blackLane = False, line = True }) l.left lineY width 1

                        else
                            []
                    )

        -- Every note in the lane of a key that is pressed lights up.
        isLit note =
            List.any (\held -> held.note == note.note) model.held

        noteFill note =
            if isLit note then
                Color.midiLitNoteColor note.channel

            else
                Color.midiChannelColor
                    { channel = note.channel, blackKey = MidiViewer.Midi.isBlackKey note.note, velocity = note.velocity }

        noteEdge note =
            if isLit note then
                Color.midiLitNoteBorderColor note.channel

            else
                Color.midiNoteBorderColor note.channel

        noteRect : { a | channel : MidiViewer.Midi.Channel, note : MidiViewer.Midi.Note, velocity : MidiViewer.Midi.Velocity } -> Int -> Int -> List (Sprite.Triangle Units.UiPixels)
        noteRect note start end =
            let
                ( x, w ) =
                    lane l note.note

                top =
                    max 0 (y start)

                bottom =
                    min l.rollHeight (y end)
            in
            if note.note < lowest || note.note > highest || bottom <= 0 then
                []

            else
                borderedRect
                    (noteFill note)
                    (noteEdge note)
                    x
                    top
                    w
                    (max 3 (bottom - top))

        -- White notes first, so the black keys' notes are on top where lanes overlap.
        byKey list =
            let
                ( black, white ) =
                    List.partition (\note -> MidiViewer.Midi.isBlackKey note.note) list
            in
            white ++ black

        playedNotes =
            List.concatMap
                (\note -> noteRect note (Time.posixToMillis note.start) (Time.posixToMillis note.end))
                (byKey model.played)

        heldNotes =
            List.concatMap (\note -> noteRect note (Time.posixToMillis note.start) now) (byKey model.held)

        keyColor note =
            case heldOn note of
                Just held ->
                    Color.midiPressedKeyColor { channel = held.channel, blackKey = MidiViewer.Midi.isBlackKey note }

                Nothing ->
                    Color.midiKeyColor (not (MidiViewer.Midi.isBlackKey note))
    in
    background
        ++ seconds
        ++ playedNotes
        ++ heldNotes
        ++ keys l keyColor (\_ -> False) whites blacks


{-| A song's notes falling to the keys: the one at the keys sounds now (`at`, ms into the
song). The start point is a line across.
-}
songRoll : Int -> Coord Units.UiPixels -> Model -> Song -> List (Sprite.Triangle Units.UiPixels)
songRoll at size model song =
    let
        l =
            layout size

        width =
            l.whiteWidth * toFloat whiteKeys

        ( whites, blacks ) =
            List.partition (\note -> not (MidiViewer.Midi.isBlackKey note)) (List.range lowest highest)

        y : Int -> Float
        y ms =
            l.rollHeight - toFloat (ms - at) * pixelsPerSecond / 1000

        -- How far ahead the roll shows.
        ahead =
            ceiling (l.rollHeight * 1000 / pixelsPerSecond)

        shown =
            List.filter (\note -> note.endMs >= at && note.startMs <= at + ahead) song.song.notes

        sounding =
            List.filter (\note -> note.startMs <= at) shown

        background =
            rect (Color.midiRollColor { blackLane = False, line = False }) l.left 0 width l.rollHeight
                ++ List.concatMap
                    (\note ->
                        let
                            ( x, w ) =
                                lane l note
                        in
                        rect (Color.midiRollColor { blackLane = True, line = False }) x 0 w l.rollHeight
                    )
                    blacks
                ++ List.concatMap
                    (\note ->
                        if modBy 12 note == 0 || modBy 12 note == 5 then
                            rect
                                (Color.midiRollColor { blackLane = False, line = True })
                                (Tuple.first (lane l note))
                                0
                                1
                                l.rollHeight

                        else
                            []
                    )
                    whites

        seconds =
            List.range (at // 1000 + 1) ((at + ahead) // 1000)
                |> List.concatMap
                    (\second ->
                        rect (Color.midiRollColor { blackLane = False, line = True }) l.left (y (second * 1000)) width 1
                    )

        startLine =
            if song.startPoint >= at && song.startPoint <= at + ahead then
                rect Color.midiStartPointColor l.left (y song.startPoint - 1) width 2

            else
                []

        -- Every note in the lane of a key that is pressed (by the song or the user) lights up.
        isLit note =
            List.any (\held -> held.note == note.note) model.held

        noteFill note =
            if isLit note then
                Color.midiLitNoteColor note.channel

            else
                Color.midiChannelColor
                    { channel = note.channel, blackKey = MidiViewer.Midi.isBlackKey note.note, velocity = note.velocity }

        noteEdge note =
            if isLit note then
                Color.midiLitNoteBorderColor note.channel

            else
                Color.midiNoteBorderColor note.channel

        noteRect : MidiViewer.MidiFile.SongNote -> List (Sprite.Triangle Units.UiPixels)
        noteRect note =
            let
                ( x, w ) =
                    lane l note.note

                top =
                    max 0 (y note.endMs)

                bottom =
                    min l.rollHeight (y note.startMs)
            in
            if note.note < lowest || note.note > highest || bottom <= 0 then
                []

            else
                borderedRect
                    (noteFill note)
                    (noteEdge note)
                    x
                    top
                    w
                    (max 3 (bottom - top))

        ( blackNotes, whiteNotes ) =
            List.partition (\note -> MidiViewer.Midi.isBlackKey note.note) shown

        -- A key the song plays now: its channel's colour. A key the user holds is marked
        -- separately (a light bar on the key), so the two can be told apart.
        keyColor key =
            case List.filter (\note -> note.note == key) sounding |> List.head of
                Just note ->
                    Color.midiPressedKeyColor { channel = note.channel, blackKey = MidiViewer.Midi.isBlackKey key }

                Nothing ->
                    Color.midiKeyColor (not (MidiViewer.Midi.isBlackKey key))

        userKey key =
            List.any (\held -> held.note == key) model.held
    in
    background
        ++ seconds
        ++ List.concatMap noteRect whiteNotes
        ++ List.concatMap noteRect blackNotes
        ++ startLine
        ++ keys l keyColor userKey whites blacks


keys : Layout -> (MidiViewer.Midi.Note -> Color) -> (MidiViewer.Midi.Note -> Bool) -> List MidiViewer.Midi.Note -> List MidiViewer.Midi.Note -> List (Sprite.Triangle Units.UiPixels)
keys l keyColor userKey whites blacks =
    let
        -- The bottom of a key the user holds is marked, apart from the colour of a song's note.
        userMarker note x w top height =
            if userKey note then
                rect Color.midiUserKeyColor x top w height

            else
                []
    in
    rect (Color.midiKeyColor False) l.left l.rollHeight (l.whiteWidth * toFloat whiteKeys) l.keysHeight
        ++ List.concatMap
            (\note ->
                let
                    ( x, w ) =
                        lane l note
                in
                rect (keyColor note) x (l.rollHeight + 1) (w - 1) (l.keysHeight - 1)
                    ++ userMarker
                        note
                        x
                        (w - 1)
                        (l.rollHeight + 1 + (l.keysHeight - 1) * 0.6)
                        ((l.keysHeight - 1) * 0.4)
            )
            whites
        ++ List.concatMap
            (\note ->
                let
                    ( x, w ) =
                        lane l note
                in
                rect (keyColor note) x l.rollHeight w (l.keysHeight * 0.62)
                    ++ userMarker note x w (l.rollHeight + l.keysHeight * 0.62 * 0.5) (l.keysHeight * 0.62 * 0.5)
            )
            blacks


{-| A note: `fill` inside a border of `edge`, one pixel thick however long the note is, so
two notes end to end in a lane can be told apart.
-}
borderedRect : Color -> Color -> Float -> Float -> Float -> Float -> List (Sprite.Triangle Units.UiPixels)
borderedRect fill edge x y w h =
    rect fill (x + 1) (y + 1) (w - 2) (h - 2)
        ++ rect edge x y w 1
        ++ rect edge x (y + h - 1) w 1
        ++ rect edge x (y + 1) 1 (h - 2)
        ++ rect edge (x + w - 1) (y + 1) 1 (h - 2)


rect : Color -> Float -> Float -> Float -> Float -> List (Sprite.Triangle Units.UiPixels)
rect color x y w h =
    [ Sprite.triangle color ( x, y ) ( x + w, y ) ( x + w, y + h )
    , Sprite.triangle color ( x, y ) ( x + w, y + h ) ( x, y + h )
    ]


{-| A song built into the app. Their .mid files are in elm/assets/Midi (Assets.Midi), so they
stay on disk until a song is opened.

These are not under Elm OS's MIT license: see THIRD\_PARTY.md.

-}
type alias BuiltInSongFile =
    { name : String
    , author : String
    , file : LargeData Bytes
    }


builtInSongs : List BuiltInSongFile
builtInSongs =
    [ { name = "Cave Story (piano)"
      , author = "chj200202"
      , file = Assets.Midi.cave_story_piano_mid
      }
    , { name = "Cave Story (piano easy)"
      , author = "touchstone"
      , file = Assets.Midi.cave_story_piano_easy_mid
      }
    ]
