module GameBoy exposing
    ( Catalogue(..)
    , Download
    , Effect(..)
    , Game
    , Machine
    , Model
    , Notice(..)
    , OutMsg(..)
    , Picture
    , PictureEntry
    , PictureState(..)
    , Playing
    , RequestId(..)
    , SaveState
    , Search
    , SoundChunk
    , StateNotice(..)
    , addFile
    , audio
    , fullAddress
    , gotHttpRequest
    , gotPicture
    , init
    , isRunning
    , onAppClose
    , onAppOpen
    , onClick
    , onFrame
    , onKey
    , onKeyUp
    , onSlide
    , onTextInput
    , removeFile
    , requestIdToString
    , searchAuthor
    , searchStyle
    , stringToRequestId
    , textInputStyle
    , view
    , windowSizes
    )

{-| The Game Boy app: plays Game Boy games with elmboy (Elmboy.elm), an emulator by Manuel
Fuchs (Malax).

The first page lists the games downloaded, and where to get more: an address typed in, or the
games on Homebrew Hub (<https://hh.gbdev.io>, games people made themselves; GameBoy.Catalogue). The other page is the game being played.

A game goes on where it was left, also after a restart: all of the Game Boy is in the Model. The
game itself (its ROM) isn't in the Game Boy that is saved, but next to it as LargeData, as it
never changes and can be megabytes: `emulate` puts it in for a frame at a time.

A save state is a copy of the whole Game Boy, the cartridge's RAM included, so loading one also
takes what the game itself has saved back to how it was then. Each game has a few, one a `Slot`.

-}

import App
import Array exposing (Array)
import Audio exposing (Audio)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Color exposing (Color)
import Coord exposing (Coord)
import Duration exposing (Duration)
import Effect
import Elmboy
import GameBoy.Catalogue
import GameBoy.Types
import Image exposing (Image)
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import SeqDict exposing (SeqDict)
import Sprite
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Picture


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The address typed on the first page.
      address : String
    , -- The games downloaded, newest first.
      games : List Game
    , playing : Maybe Playing
    , -- How the games look, 0 to 1, and 0.5 as they are (Color.gameBoyShade).
      brightness : Float
    , contrast : Float
    , catalogue : Catalogue
    , -- Where Save state puts the game, and where Load state takes it from.
      slot : GameBoy.Types.Slot
    , -- What is typed to search it.
      search : Search
    , -- How many of the games found are shown.
      shownCount : Int
    , -- Games' screenshots, by their addresses.
      pictures : SeqDict String PictureEntry
    , download : Maybe Download
    , -- Counts the downloads (the pictures' too), so an answer to an older request is told apart.
      requestCount : Int
    , -- How the last download went, on the first page.
      notice : Notice
    , -- The address of the game whose Remove button was pressed once: pressing it again
      -- removes the game, and what it saved with it.
      removing : Maybe String
    }


{-| `address` is where it is from, which also tells it apart from the others. `machine` is the
Game Boy as it was when the game was left.
-}
type alias Game =
    { title : String
    , address : String
    , rom : LargeData (Array Int)
    , machine : Maybe Machine
    , -- Only the list's copy of the game is kept up to date, not `Playing.game`.
      saveStates : SeqDict GameBoy.Types.Slot SaveState
    }


{-| The Game Boy at the moment Save state was pressed, and what was on its screen.
-}
type alias SaveState =
    { machine : Machine, screen : Maybe Elmboy.GameBoyScreen }


{-| What the last press of Save state or Load state did, and to which slot.
-}
type StateNotice
    = NoStateNotice
    | StateSaved GameBoy.Types.Slot
    | StateLoaded GameBoy.Types.Slot
    | SlotEmpty GameBoy.Types.Slot


{-| A Game Boy with a cartridge whose ROM is taken out (`withRom`).
-}
type alias Machine =
    Elmboy.GameBoy


type alias Playing =
    { game : Game
    , machine : Machine
    , isPaused : Bool
    , -- The last whole picture it drew.
      screen : Maybe Picture
    , -- Emulated time still to do, in the processor's cycles, less than an instruction's worth.
      cyclesLeft : Float
    , -- Samples not yet enough for a SoundChunk, newest first.
      samples : List Float
    , sounds : List SoundChunk
    , stateNotice : StateNotice
    }


{-| What the Game Boy drew, and that with the brightness and contrast.
-}
type alias Picture =
    { drawn : Elmboy.GameBoyScreen, image : Image }


type alias SoundChunk =
    { startAt : Time.Posix, source : Audio.Source }


{-| Homebrew Hub's list of games.
-}
type Catalogue
    = NotLoaded
    | -- The games in the pages so far.
      LoadingPage Int (List GameBoy.Catalogue.Game)
    | Loaded (List GameBoy.Catalogue.Game)
    | LoadFailed String


type alias Search =
    { title : String, author : String }


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded (LargeData WebViewer.Picture.Picture)
    | PictureFailed


type alias Download =
    { number : Int, title : String, address : String }


type Notice
    = NoNotice
    | -- Something didn't work, and why.
      Problem String
    | -- The title of a game that was downloaded.
      Downloaded String


type RequestId
    = CatalogueRequest Int
    | RomRequest Int
    | PictureRequest Int


type Effect
    = HttpGet RequestId String
    | -- Decode a picture in a worker, shrunk to at most this many pixels across and down.
      Decode RequestId Int (LargeData Bytes)


{-| What the app asks of the OS. Main does what each one says (`gameBoyApp`).
-}
type OutMsg
    = NoOutMsg
    | -- The window has the focus, so its keys are the Game Boy's.
      TakeFocus
    | Requests (List Effect)
    | -- Put these in the search boxes.
      ShowSearch Search (List Effect)


init : Model
init =
    { address = ""
    , games = []
    , playing = Nothing
    , brightness = 0.5
    , contrast = 0.5
    , catalogue = NotLoaded
    , slot = GameBoy.Types.Slot1
    , search = noSearch
    , shownCount = morePerClick
    , pictures = SeqDict.empty
    , download = Nothing
    , requestCount = 0
    , notice = NoNotice
    , removing = Nothing
    }



-- EVENTS (see App.Handlers)


{-| The window opened. A game that was being played is still paused.
-}
onAppOpen : App.Event GameBoy.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    (case model.catalogue of
        NotLoaded ->
            loadCatalogue model

        LoadFailed _ ->
            loadCatalogue model

        LoadingPage _ _ ->
            ( model, NoOutMsg )

        Loaded _ ->
            ( model, NoOutMsg )
    )
        |> withPictures


{-| The window closed: the game waits until it is opened again.
-}
onAppClose : App.Event GameBoy.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( updatePlaying pause model, NoOutMsg )


{-| One of the app's elements was clicked.
-}
onClick : App.Event GameBoy.Types.UiId -> GameBoy.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id before =
    let
        -- A press anywhere else cancels a removal.
        model : Model
        model =
            { before | removing = Nothing }
    in
    (case id of
        GameBoy.Types.AddressInput ->
            ( model, NoOutMsg )

        GameBoy.Types.DownloadAddressButton ->
            downloadTyped model

        GameBoy.Types.PlayButton index ->
            case List.drop index model.games |> List.head of
                Just game ->
                    ( play game (leaveGame model), TakeFocus )

                Nothing ->
                    ( model, NoOutMsg )

        GameBoy.Types.RemoveButton index ->
            case List.drop index model.games |> List.head of
                Just game ->
                    if before.removing == Just game.address then
                        ( { model | games = List.take index model.games ++ List.drop (index + 1) model.games }
                        , NoOutMsg
                        )

                    else
                        ( { model | removing = Just game.address }, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        GameBoy.Types.DownloadButton index ->
            case List.drop index (offered model) |> List.head of
                Just game ->
                    download game.title game.address model

                Nothing ->
                    ( model, NoOutMsg )

        GameBoy.Types.ReloadListButton ->
            loadCatalogue model

        GameBoy.Types.GamesViewport ->
            ( model, NoOutMsg )

        GameBoy.Types.AppFrame ->
            ( model, NoOutMsg )

        GameBoy.Types.GamesButton ->
            ( leaveGame model, NoOutMsg )

        GameBoy.Types.PauseButton ->
            ( updatePlaying togglePause model, TakeFocus )

        GameBoy.Types.StartOverButton ->
            ( updatePlaying startOver model, TakeFocus )

        GameBoy.Types.SlotButton slot ->
            ( pickSlot slot model, TakeFocus )

        GameBoy.Types.SaveStateButton ->
            ( saveState model, TakeFocus )

        GameBoy.Types.LoadStateButton ->
            ( loadState model, TakeFocus )

        GameBoy.Types.Slider _ ->
            ( model, NoOutMsg )

        GameBoy.Types.TitleInput ->
            ( model, NoOutMsg )

        GameBoy.Types.AuthorInput ->
            ( model, NoOutMsg )

        GameBoy.Types.ClearSearchButton ->
            ( { model | search = noSearch, shownCount = morePerClick }, ShowSearch noSearch [] )

        GameBoy.Types.MoreButton ->
            ( { model | shownCount = model.shownCount + morePerClick }, NoOutMsg )

        GameBoy.Types.AuthorLink ->
            -- Main finds which author it is (searchAuthor).
            ( model, NoOutMsg )

        GameBoy.Types.Link ->
            ( model, NoOutMsg )
    )
        |> withPictures


{-| A key was pressed: the Game Boy's buttons while a game is played, and Enter downloads
the address typed.
-}
onKey : App.Event GameBoy.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event { key, repeat } model =
    case model.playing of
        Just _ ->
            if event.ctrl || event.alt || repeat then
                ( model, NoOutMsg )

            else
                case buttonOf key of
                    Just button ->
                        ( updatePlaying (setButton button True) model, NoOutMsg )

                    Nothing ->
                        case key of
                            Keyboard.Character character ->
                                ( pressHotkey (String.toLower character) model, NoOutMsg )

                            _ ->
                                ( model, NoOutMsg )

        Nothing ->
            if key == Keyboard.Enter && event.focus == Just GameBoy.Types.AddressInput then
                downloadTyped model

            else
                ( model, NoOutMsg )


{-| P pauses, S and L save and load a state, and a digit picks its slot.
-}
pressHotkey : String -> Model -> Model
pressHotkey character model =
    case character of
        "p" ->
            updatePlaying togglePause model

        "s" ->
            saveState model

        "l" ->
            loadState model

        "1" ->
            pickSlot GameBoy.Types.Slot1 model

        "2" ->
            pickSlot GameBoy.Types.Slot2 model

        "3" ->
            pickSlot GameBoy.Types.Slot3 model

        "4" ->
            pickSlot GameBoy.Types.Slot4 model

        _ ->
            model


{-| A key was let go of, whatever has the focus now, so no button stays pressed.
-}
onKeyUp : Keyboard.Key -> Model -> Model
onKeyUp key model =
    case buttonOf key of
        Just button ->
            updatePlaying (setButton button False) model

        Nothing ->
            model


{-| A slider was moved: what it sets goes there.
-}
onSlide : App.Event GameBoy.Types.UiId -> GameBoy.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ id level model =
    case id of
        GameBoy.Types.Slider GameBoy.Types.Brightness ->
            ( repaint { model | brightness = snapToMiddle level }, NoOutMsg )

        GameBoy.Types.Slider GameBoy.Types.Contrast ->
            ( repaint { model | contrast = snapToMiddle level }, NoOutMsg )

        GameBoy.Types.AddressInput ->
            ( model, NoOutMsg )

        GameBoy.Types.DownloadAddressButton ->
            ( model, NoOutMsg )

        GameBoy.Types.PlayButton _ ->
            ( model, NoOutMsg )

        GameBoy.Types.RemoveButton _ ->
            ( model, NoOutMsg )

        GameBoy.Types.DownloadButton _ ->
            ( model, NoOutMsg )

        GameBoy.Types.ReloadListButton ->
            ( model, NoOutMsg )

        GameBoy.Types.TitleInput ->
            ( model, NoOutMsg )

        GameBoy.Types.AuthorInput ->
            ( model, NoOutMsg )

        GameBoy.Types.ClearSearchButton ->
            ( model, NoOutMsg )

        GameBoy.Types.MoreButton ->
            ( model, NoOutMsg )

        GameBoy.Types.AuthorLink ->
            ( model, NoOutMsg )

        GameBoy.Types.GamesViewport ->
            ( model, NoOutMsg )

        GameBoy.Types.AppFrame ->
            ( model, NoOutMsg )

        GameBoy.Types.GamesButton ->
            ( model, NoOutMsg )

        GameBoy.Types.PauseButton ->
            ( model, NoOutMsg )

        GameBoy.Types.StartOverButton ->
            ( model, NoOutMsg )

        GameBoy.Types.SlotButton _ ->
            ( model, NoOutMsg )

        GameBoy.Types.SaveStateButton ->
            ( model, NoOutMsg )

        GameBoy.Types.LoadStateButton ->
            ( model, NoOutMsg )

        GameBoy.Types.Link ->
            ( model, NoOutMsg )


{-| The text in the address box changed.
-}
onTextInput : App.Event GameBoy.Types.UiId -> GameBoy.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    let
        search : Search
        search =
            model.search
    in
    if id == GameBoy.Types.AddressInput then
        ( { model | address = text }, NoOutMsg )

    else if id == GameBoy.Types.TitleInput then
        ( { model | search = { search | title = text }, shownCount = morePerClick }, NoOutMsg ) |> withPictures

    else if id == GameBoy.Types.AuthorInput then
        ( { model | search = { search | author = text }, shownCount = morePerClick }, NoOutMsg ) |> withPictures

    else
        ( model, NoOutMsg )


{-| An author's name was clicked: their games, whatever their titles.
-}
searchAuthor : String -> Model -> ( Model, OutMsg )
searchAuthor author model =
    let
        search : Search
        search =
            { title = "", author = author }
    in
    ( { model | search = search, shownCount = morePerClick }, ShowSearch search [] ) |> withPictures


noSearch : Search
noSearch =
    { title = "", author = "" }


{-| How many games the list starts with, and how many more a press of its button shows.
-}
morePerClick : Int
morePerClick =
    20



-- PLAYING


buttonOf : Keyboard.Key -> Maybe Elmboy.GameBoyButton
buttonOf key =
    case key of
        Keyboard.ArrowLeft ->
            Just Elmboy.Left

        Keyboard.ArrowRight ->
            Just Elmboy.Right

        Keyboard.ArrowUp ->
            Just Elmboy.Up

        Keyboard.ArrowDown ->
            Just Elmboy.Down

        Keyboard.Enter ->
            Just Elmboy.Start

        Keyboard.Backspace ->
            Just Elmboy.Select

        Keyboard.Character character ->
            case String.toLower character of
                "x" ->
                    Just Elmboy.A

                "z" ->
                    Just Elmboy.B

                _ ->
                    Nothing

        _ ->
            Nothing


updatePlaying : (Playing -> Playing) -> Model -> Model
updatePlaying change model =
    { model | playing = Maybe.map change model.playing }


setButton : Elmboy.GameBoyButton -> Bool -> Playing -> Playing
setButton button isPressed playing =
    { playing | machine = Elmboy.setButtonStatus button isPressed playing.machine }


pause : Playing -> Playing
pause playing =
    { playing | isPaused = True, samples = [], sounds = [] }


togglePause : Playing -> Playing
togglePause playing =
    if playing.isPaused then
        { playing | isPaused = False }

    else
        pause playing


play : Game -> Model -> Model
play game model =
    case game.machine of
        Just machine ->
            { model | playing = Just (start game machine), notice = NoNotice }

        Nothing ->
            case newMachine (LargeData.get game.rom) of
                Just machine ->
                    { model | playing = Just (start game machine), notice = NoNotice }

                Nothing ->
                    { model | notice = Problem unsupported }


start : Game -> Machine -> Playing
start game machine =
    { game = game
    , machine = machine
    , isPaused = False
    , screen = Nothing
    , cyclesLeft = 0
    , samples = []
    , sounds = []
    , stateNotice = NoStateNotice
    }


{-| Turns the Game Boy off and on again. The cartridge keeps its RAM, where games save.
-}
startOver : Playing -> Playing
startOver playing =
    { game = playing.game
    , machine = Elmboy.gameBoyInit playing.machine.cartridge True
    , isPaused = False
    , screen = Nothing
    , cyclesLeft = 0
    , samples = []
    , sounds = []
    , stateNotice = NoStateNotice
    }



-- SAVE STATES


slots : List GameBoy.Types.Slot
slots =
    [ GameBoy.Types.Slot1, GameBoy.Types.Slot2, GameBoy.Types.Slot3, GameBoy.Types.Slot4 ]


{-| What the player calls a slot.
-}
slotName : GameBoy.Types.Slot -> String
slotName slot =
    case slot of
        GameBoy.Types.Slot1 ->
            "1"

        GameBoy.Types.Slot2 ->
            "2"

        GameBoy.Types.Slot3 ->
            "3"

        GameBoy.Types.Slot4 ->
            "4"


pickSlot : GameBoy.Types.Slot -> Model -> Model
pickSlot slot model =
    updatePlaying (\playing -> { playing | stateNotice = NoStateNotice }) { model | slot = slot }


{-| Puts the game being played in the slot, over what was there.
-}
saveState : Model -> Model
saveState model =
    case model.playing of
        Just playing ->
            let
                state : SaveState
                state =
                    { machine = releaseButtons playing.machine, screen = Maybe.map .drawn playing.screen }
            in
            { model
                | playing = Just { playing | stateNotice = StateSaved model.slot }
                , games =
                    List.map
                        (\game ->
                            if game.address == playing.game.address then
                                { game | saveStates = SeqDict.insert model.slot state game.saveStates }

                            else
                                game
                        )
                        model.games
            }

        Nothing ->
            model


{-| The game being played goes back to how it was saved in the slot. Paused stays paused.
-}
loadState : Model -> Model
loadState model =
    updatePlaying
        (\playing ->
            case
                List.filter (\game -> game.address == playing.game.address) model.games
                    |> List.head
                    |> Maybe.andThen (\game -> SeqDict.get model.slot game.saveStates)
            of
                Just state ->
                    { playing
                        | machine = state.machine
                        , screen = Maybe.map (picture model) state.screen
                        , cyclesLeft = 0
                        , samples = []
                        , sounds = []
                        , stateNotice = StateLoaded model.slot
                    }

                Nothing ->
                    { playing | stateNotice = SlotEmpty model.slot }
        )
        model


{-| Back to the list of games, where the game is kept as it is now.
-}
leaveGame : Model -> Model
leaveGame model =
    case model.playing of
        Just playing ->
            { model
                | playing = Nothing
                , games =
                    List.map
                        (\game ->
                            if game.address == playing.game.address then
                                { game | machine = Just (releaseButtons playing.machine) }

                            else
                                game
                        )
                        model.games
            }

        Nothing ->
            model


releaseButtons : Machine -> Machine
releaseButtons machine =
    List.foldl
        (\button -> Elmboy.setButtonStatus button False)
        machine
        [ Elmboy.Left, Elmboy.Right, Elmboy.Up, Elmboy.Down, Elmboy.A, Elmboy.B, Elmboy.Start, Elmboy.Select ]


newMachine : Array Int -> Maybe Machine
newMachine rom =
    if Array.length rom < 0x0150 then
        -- Not even a whole header.
        Nothing

    else
        Elmboy.cartridgeFromBytes rom
            |> Maybe.map (\cartridge -> Elmboy.gameBoyInit cartridge True |> withRom Array.empty)


withRom : Array Int -> Machine -> Machine
withRom rom machine =
    let
        cartridge : Elmboy.Cartridge
        cartridge =
            machine.cartridge
    in
    { machine | cartridge = { cartridge | bytes = rom } }


{-| Whether a frame takes the game further.
-}
isRunning : Model -> Bool
isRunning model =
    case model.playing of
        Just playing ->
            not playing.isPaused

        Nothing ->
            False


{-| Each frame, while the window is open: `elapsed` since the last one, and the time of day.
-}
onFrame : Duration -> Time.Posix -> Model -> Model
onFrame elapsed now model =
    updatePlaying
        (\playing ->
            if playing.isPaused then
                playing

            else
                emulate (picture model) elapsed playing |> queueSound now
        )
        model


cyclesPerSecond : Float
cyclesPerSecond =
    4194304


{-| After a pause between frames longer than this the game is late rather than hurrying to
catch up, so that a computer too slow for it doesn't get ever further behind.
-}
longestFrame : Duration
longestFrame =
    Duration.milliseconds 50


picture : Model -> Elmboy.GameBoyScreen -> Picture
picture model drawn =
    { drawn = drawn, image = screenImage model drawn }


emulate : (Elmboy.GameBoyScreen -> Picture) -> Duration -> Playing -> Playing
emulate toPicture elapsed playing =
    let
        cycles : Float
        cycles =
            playing.cyclesLeft + cyclesPerSecond * min (Duration.inSeconds elapsed) (Duration.inSeconds longestFrame)

        ( machine, samples, screen ) =
            withRom (LargeData.get playing.game.rom) playing.machine
                |> Elmboy.emulateCycles (floor cycles)
                |> Elmboy.drainBuffers
    in
    { playing
        | machine = withRom Array.empty machine
        , cyclesLeft = cycles - toFloat (floor cycles)
        , samples = List.map (\( left, right ) -> (left + right) / 2) samples ++ playing.samples
        , screen =
            case screen of
                Just drawn ->
                    Just (toPicture drawn)

                Nothing ->
                    playing.screen
    }



-- SOUND


{-| elmboy makes a sample every 95 cycles, which is this many a second.
-}
sampleRate : Int
sampleRate =
    44150


{-| The sound goes to the speakers in pieces of 20 ms: a whole number of samples and of
milliseconds, so that each starts exactly where the one before it ends.
-}
chunkSamples : Int
chunkSamples =
    883


chunkDuration : Duration
chunkDuration =
    Duration.milliseconds 20


{-| How long after it is made the sound is heard: time for the next frame to come and for the
audio process to mix it.
-}
soundDelay : Duration
soundDelay =
    Duration.milliseconds 80


queueSound : Time.Posix -> Playing -> Playing
queueSound now playing =
    let
        -- Those that are over go, a while after they end as the audio process is ahead or
        -- behind a little.
        recent : List SoundChunk
        recent =
            List.filter
                (\sound -> Duration.inMilliseconds (Duration.from now sound.startAt) > -200)
                playing.sounds

        next : Time.Posix
        next =
            case recent of
                last :: _ ->
                    let
                        end : Time.Posix
                        end =
                            Duration.addTo last.startAt chunkDuration

                        ahead : Float
                        ahead =
                            Duration.inMilliseconds (Duration.from now end)
                    in
                    if ahead < 45 || ahead > 200 then
                        -- Too late (the sound card's buffer holds up to 40 ms that are mixed
                        -- already), or the clock was changed: a gap, and it starts afresh.
                        Duration.addTo now soundDelay

                    else
                        end

                [] ->
                    Duration.addTo now soundDelay
    in
    addChunks next (List.reverse playing.samples) { playing | sounds = recent }


{-| Makes as many pieces as there are samples (oldest first) for.
-}
addChunks : Time.Posix -> List Float -> Playing -> Playing
addChunks startAt samples playing =
    if List.length samples < chunkSamples then
        { playing | samples = List.reverse samples }

    else
        addChunks
            (Duration.addTo startAt chunkDuration)
            (List.drop chunkSamples samples)
            { playing
                | sounds =
                    { startAt = startAt
                    , source = Audio.fromSamples sampleRate (List.take chunkSamples samples)
                    }
                        :: playing.sounds
            }


audio : App.AppAudio Model
audio =
    App.AppAudio soundNow


soundNow : Model -> Audio
soundNow model =
    case model.playing of
        Just playing ->
            Audio.group (List.map (\sound -> Audio.audio sound.source sound.startAt) playing.sounds)

        Nothing ->
            Audio.silence


{-| The middle leaves the picture as it is, so it is easy to get back to.
-}
snapToMiddle : Float -> Float
snapToMiddle at =
    if abs (at - 0.5) < 0.04 then
        0.5

    else
        at


{-| Shows the last picture with the brightness and contrast there are now, as a paused game
doesn't draw a new one.
-}
repaint : Model -> Model
repaint model =
    updatePlaying
        (\playing -> { playing | screen = Maybe.map (\{ drawn } -> picture model drawn) playing.screen })
        model



-- DOWNLOADS


downloadTyped : Model -> ( Model, OutMsg )
downloadTyped model =
    let
        source : String
        source =
            if String.isEmpty (String.trim model.address) then
                "https://archive.org/download/game-boy-and-game-boy-color-complete-collection"

            else
                model.address
    in
    case fullAddress source of
        Just address ->
            case GameBoy.Catalogue.archiveId address of
                Just identifier ->
                    ( { model
                        | download = Just { number = model.requestCount, title = "Internet Archive list", address = address }
                        , requestCount = model.requestCount + 1
                        , notice = NoNotice
                        , search = noSearch
                        , shownCount = morePerClick
                      }
                    , ShowSearch noSearch [ HttpGet (RomRequest model.requestCount) ("https://archive.org/metadata/" ++ identifier) ]
                    )

                Nothing ->
                    download (titleOfAddress address) address model

        Nothing ->
            ( { model | notice = Problem "Type the address of a Game Boy game (a .gb file)." }, NoOutMsg )


{-| What was typed as a whole address, `https://` added if it had none.
-}
fullAddress : String -> Maybe String
fullAddress typed =
    let
        trimmed : String
        trimmed =
            String.trim typed
    in
    if String.startsWith "https://" trimmed || String.startsWith "http://" trimmed then
        Just trimmed

    else if String.contains "." trimmed && not (String.contains " " trimmed) then
        Just ("https://" ++ trimmed)

    else
        Nothing


{-| `https://example.com/files/my-game.gb?raw=1` is `my-game`.
-}
titleOfAddress : String -> String
titleOfAddress address =
    let
        path : String
        path =
            String.split "?" address |> List.head |> Maybe.withDefault address

        file : String
        file =
            String.split "/" path |> List.reverse |> List.head |> Maybe.withDefault path
    in
    if String.endsWith ".gb" (String.toLower file) then
        String.dropRight 3 file

    else if String.endsWith ".gbc" (String.toLower file) then
        String.dropRight 4 file

    else if String.isEmpty file then
        address

    else
        file


download : String -> String -> Model -> ( Model, OutMsg )
download title address model =
    if List.any (\game -> game.address == address) model.games then
        ( { model | notice = Problem (title ++ " is in your games already.") }, NoOutMsg )

    else
        ( { model
            | download = Just { number = model.requestCount, title = title, address = address }
            , requestCount = model.requestCount + 1
            , notice = NoNotice
          }
        , Requests [ HttpGet (RomRequest model.requestCount) address ]
        )


loadCatalogue : Model -> ( Model, OutMsg )
loadCatalogue model =
    ( { model
        | catalogue = LoadingPage 1 []
        , pictures = SeqDict.filter (\_ entry -> entry.state /= PictureFailed) model.pictures
      }
    , Requests [ cataloguePage 1 ]
    )


cataloguePage : Int -> Effect
cataloguePage page =
    HttpGet
        (CatalogueRequest page)
        (GameBoy.Catalogue.homebrewHub
            ++ "/api/search?platform=GB&typetag=game&results=100&page="
            ++ String.fromInt page
        )


requestIdToString : RequestId -> String
requestIdToString request =
    case request of
        CatalogueRequest page ->
            "list_" ++ String.fromInt page

        RomRequest number ->
            "rom_" ++ String.fromInt number

        PictureRequest number ->
            "picture_" ++ String.fromInt number


stringToRequestId : List String -> Maybe RequestId
stringToRequestId list =
    case list of
        [ "list", page ] ->
            String.toInt page |> Maybe.map CatalogueRequest

        [ "rom", number ] ->
            String.toInt number |> Maybe.map RomRequest

        [ "picture", number ] ->
            String.toInt number |> Maybe.map PictureRequest

        _ ->
            Nothing


gotHttpRequest : RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotHttpRequest request result model =
    case request of
        CatalogueRequest page ->
            case model.catalogue of
                LoadingPage loading games ->
                    if loading == page then
                        gotCataloguePage page games (okBody result) model

                    else
                        ( model, [] )

                NotLoaded ->
                    ( model, [] )

                Loaded _ ->
                    ( model, [] )

                LoadFailed _ ->
                    ( model, [] )

        RomRequest number ->
            case model.download of
                Just wanted ->
                    if wanted.number == number then
                        case GameBoy.Catalogue.archiveId wanted.address of
                            Just identifier ->
                                ( gotArchive identifier (okBody result) { model | download = Nothing }, [] )

                            Nothing ->
                                gotRom wanted (okBody result) { model | download = Nothing } |> fetchPictures

                    else
                        ( model, [] )

                Nothing ->
                    ( model, [] )

        PictureRequest number ->
            if List.any (\entry -> entry.number == number) (SeqDict.values model.pictures) then
                case okBody result of
                    Ok body ->
                        ( model, [ Decode request thumbnailPixels body ] )

                    Err _ ->
                        setPicture number PictureFailed model |> fetchPictures

            else
                ( model, [] )


{-| A worker's answer to a `Decode`.
-}
gotPicture : RequestId -> Result String WebViewer.Picture.Picture -> Model -> ( Model, List Effect )
gotPicture request result model =
    case request of
        PictureRequest number ->
            setPicture number
                (case result of
                    Ok decoded ->
                        PictureLoaded (LargeData.set decoded)

                    Err _ ->
                        PictureFailed
                )
                model
                |> fetchPictures

        CatalogueRequest _ ->
            ( model, [] )

        RomRequest _ ->
            ( model, [] )


setPicture : Int -> PictureState -> Model -> Model
setPicture number state model =
    { model
        | pictures =
            SeqDict.map
                (\_ entry ->
                    if entry.number == number then
                        { entry | state = state }

                    else
                        entry
                )
                model.pictures
    }


{-| Pictures are decoded at up to this many pixels across and down, which is as big as the Game
Boy's screen: sharp also where a UI pixel is two of the screen's.
-}
thumbnailPixels : Int
thumbnailPixels =
    160


{-| How many pictures are fetched at a time. The rest wait, so while someone types a search only
those of the games then shown are asked for.
-}
picturesAtOnce : Int
picturesAtOnce =
    4


{-| Past this many pictures those of games that aren't shown go.
-}
maxPictures : Int
maxPictures =
    200


{-| Asks for the next pictures of the games shown that aren't there yet.
-}
fetchPictures : Model -> ( Model, List Effect )
fetchPictures model =
    let
        shown : List String
        shown =
            List.filterMap (\game -> catalogueGame game model) model.games
                ++ List.take model.shownCount (offered model)
                |> List.filterMap .picture

        kept : SeqDict String PictureEntry
        kept =
            if SeqDict.size model.pictures > maxPictures then
                SeqDict.filter
                    (\address entry -> entry.state == PictureLoading || List.member address shown)
                    model.pictures

            else
                model.pictures

        loading : Int
        loading =
            SeqDict.values kept |> List.filter (\entry -> entry.state == PictureLoading) |> List.length

        add : String -> ( Model, List Effect ) -> ( Model, List Effect )
        add address ( model2, effects ) =
            if List.length effects + loading >= picturesAtOnce || SeqDict.member address model2.pictures then
                ( model2, effects )

            else
                ( { model2
                    | pictures =
                        SeqDict.insert
                            address
                            { number = model2.requestCount, state = PictureLoading }
                            model2.pictures
                    , requestCount = model2.requestCount + 1
                  }
                , HttpGet (PictureRequest model2.requestCount) address :: effects
                )
    in
    List.foldl add ( { model | pictures = kept }, [] ) shown |> Tuple.mapSecond List.reverse


{-| `fetchPictures` after an event, with what the event asks for.
-}
withPictures : ( Model, OutMsg ) -> ( Model, OutMsg )
withPictures ( model, outMsg ) =
    let
        ( fetching, effects ) =
            fetchPictures model
    in
    case outMsg of
        NoOutMsg ->
            if List.isEmpty effects then
                ( model, NoOutMsg )

            else
                ( fetching, Requests effects )

        TakeFocus ->
            -- A game is played, so the lists are out of sight.
            ( model, TakeFocus )

        Requests others ->
            ( fetching, Requests (others ++ effects) )

        ShowSearch search others ->
            ( fetching, ShowSearch search (others ++ effects) )


okBody : Result Effect.HttpError Effect.HttpResponse -> Result String (LargeData Bytes)
okBody result =
    case result of
        Ok response ->
            if response.status >= 200 && response.status < 300 then
                Ok response.body

            else
                Err ("the website answered with error " ++ String.fromInt response.status)

        Err error ->
            Err (Effect.httpErrorToString error)


{-| It has 7 pages now (December 2026). The limit is in case the website stops giving as many
games a page as it is asked for, which would make it hundreds of requests.
-}
maxCataloguePages : Int
maxCataloguePages =
    20


gotCataloguePage :
    Int
    -> List GameBoy.Catalogue.Game
    -> Result String (LargeData Bytes)
    -> Model
    -> ( Model, List Effect )
gotCataloguePage page before result model =
    case
        result
            |> Result.andThen (\body -> Effect.bodyToString body |> Result.fromMaybe "the answer isn't text")
            |> Result.andThen
                (\text ->
                    Json.Decode.decodeString GameBoy.Catalogue.decode text
                        |> Result.mapError (\_ -> "the answer isn't a list of games")
                )
    of
        Ok { pages, games } ->
            if page < min maxCataloguePages pages then
                ( { model | catalogue = LoadingPage (page + 1) (before ++ games) }, [ cataloguePage (page + 1) ] )

            else
                { model | catalogue = Loaded (GameBoy.Catalogue.byTitle (before ++ games)) } |> fetchPictures

        Err error ->
            ( { model | catalogue = LoadFailed error }, [] )


gotArchive : String -> Result String (LargeData Bytes) -> Model -> Model
gotArchive identifier result model =
    case
        result
            |> Result.andThen (\body -> Effect.bodyToString body |> Result.fromMaybe "the answer isn't text")
            |> Result.andThen
                (\body ->
                    Json.Decode.decodeString (GameBoy.Catalogue.decodeArchive identifier) body
                        |> Result.mapError (\_ -> "invalid item metadata")
                )
    of
        Ok [] ->
            { model | notice = Problem "No public .gb files in this item." }

        Ok games ->
            { model | catalogue = Loaded games, notice = NoNotice }

        Err error ->
            { model | notice = Problem ("Couldn't load Internet Archive: " ++ error) }


gotRom : Download -> Result String (LargeData Bytes) -> Model -> Model
gotRom wanted result model =
    case result |> Result.andThen (\body -> readRom (LargeData.get body)) of
        Ok rom ->
            { model
                | games =
                    { title = wanted.title
                    , address = wanted.address
                    , rom = LargeData.set rom
                    , machine = Nothing
                    , saveStates = SeqDict.empty
                    }
                        :: model.games
                , notice = Downloaded wanted.title
            }

        Err error ->
            { model | notice = Problem ("Couldn't download " ++ wanted.title ++ ": " ++ error) }


{-| Adds a game that another app got (Syncthing). `address` tells it apart, and the game there was
with the same one goes.
-}
addFile : { address : String, title : String } -> LargeData Bytes -> Model -> Result String Model
addFile { address, title } bytes model =
    readRom (LargeData.get bytes)
        |> Result.map
            (\rom ->
                { model
                    | games =
                        { title = title
                        , address = address
                        , rom = LargeData.set rom
                        , machine = Nothing
                        , saveStates = SeqDict.empty
                        }
                            :: List.filter (\game -> game.address /= address) model.games
                }
            )


{-| Takes out a game that was deleted where it came from, unless it has been played: how far
someone got in it is only here.
-}
removeFile : String -> Model -> Model
removeFile address model =
    { model
        | games =
            List.filter
                (\game -> game.address /= address || game.machine /= Nothing || not (SeqDict.isEmpty game.saveStates))
                model.games
    }


{-| The biggest Game Boy games there are.
-}
maxRomBytes : Int
maxRomBytes =
    8 * 1024 * 1024


readRom : Bytes -> Result String (Array Int)
readRom bytes =
    if Bytes.width bytes > maxRomBytes then
        Err "it is too big for a Game Boy game."

    else
        case Bytes.Decode.decode (decodeRom (Bytes.width bytes)) bytes of
            Just rom ->
                if Array.slice 0 2 rom == Array.fromList [ 0x50, 0x4B ] then
                    Err "it is a zip file. The address has to be of the game itself (a .gb file)."

                else if not (hasHeader rom) then
                    Err "it isn't a Game Boy game."

                else if Array.get 0x0143 rom == Just 0xC0 then
                    Err "it only works on a Game Boy Color."

                else if newMachine rom == Nothing then
                    Err unsupported

                else
                    Ok rom

            Nothing ->
                Err "it isn't a Game Boy game."


decodeRom : Int -> Bytes.Decode.Decoder (Array Int)
decodeRom size =
    Bytes.Decode.loop ( size, Array.empty )
        (\( left, rom ) ->
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done rom)

            else
                Bytes.Decode.map
                    (\byte -> Bytes.Decode.Loop ( left - 1, Array.push byte rom ))
                    Bytes.Decode.unsignedInt8
        )


{-| Whether the checksum in a game's header (the byte at 0x14D) is right, as the Game Boy
itself checks before it starts one.
-}
hasHeader : Array Int -> Bool
hasHeader rom =
    let
        sum : Int
        sum =
            Array.foldl (\byte total -> modBy 256 (total - byte - 1)) 0 (Array.slice 0x0134 0x014D rom)
    in
    Array.get 0x014D rom == Just sum


unsupported : String
unsupported =
    "The emulator can't play this kind of cartridge."



-- VIEW


gap : Int
gap =
    6


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen ]


{-| How the address box looks (Main reads it to select text with the mouse).
-}
textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 200, masked = False }


{-| How the two search boxes look.
-}
searchStyle : TextInput.Style
searchStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 120, masked = False }


view : Coord Units.UiPixels -> Model -> Ui.Element UiId
view windowSize model =
    App.smallWindow
        { id = UiId.GameBoy GameBoy.Types.AppFrame, title = "Game Boy", size = windowSize }
        (\size ->
            let
                target : Ui.TargetSize
                target =
                    { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }
            in
            case model.playing of
                Just playing ->
                    playingView model playing size

                Nothing ->
                    gamesView model target
        )


appButton : GameBoy.Types.UiId -> Ui.Element UiId -> Ui.TargetSize -> Ui.Element UiId
appButton id label =
    Ui.button2 { id = UiId.GameBoy id, pad = Ui.padXY 6 0 } (Ui.fixed2 label)


playingView : Model -> Playing -> Coord Units.UiPixels -> Ui.Element UiId
playingView model playing size =
    let
        -- Whole numbers of UI pixels, so every pixel is as big as the others.
        scale : Int
        scale =
            min
                (Coord.xRaw size // screenWidth)
                ((Coord.yRaw size - 90) // screenHeight)
                |> max 1

        screenSize : Coord Units.UiPixels
        screenSize =
            Coord.xy (scale * screenWidth) (scale * screenHeight)
    in
    Ui.columnFromTop
        gap
        [ Ui.rowFromRight
            gap
            [ Ui.ellipsisText2 { color = Color.textColor, font = Sprite.Sans Sprite.Bold } playing.game.title
            , appButton GameBoy.Types.PauseButton
                (if playing.isPaused then
                    App.hotkeyLabel "" "P" "lay"

                 else
                    App.hotkeyLabel "" "P" "ause"
                )
            , appButton GameBoy.Types.StartOverButton (Ui.text "Start over")
            , appButton GameBoy.Types.GamesButton (Ui.text "Games")
            ]
        , Ui.fixed2
            (Ui.row 6
                [ Ui.text "Brightness"
                , slider GameBoy.Types.Brightness 100 model.brightness
                , Ui.text "Contrast"
                , slider GameBoy.Types.Contrast 100 model.contrast
                , Ui.text "  State"
                , Ui.radioRow (Ui.padXY 6 0) (List.map (slotOption model) slots)
                , Ui.button { id = UiId.GameBoy GameBoy.Types.SaveStateButton, pad = Ui.padXY 6 0 }
                    (App.hotkeyLabel "" "S" "ave")
                , Ui.button { id = UiId.GameBoy GameBoy.Types.LoadStateButton, pad = Ui.padXY 6 0 }
                    (App.hotkeyLabel "" "L" "oad")
                , Ui.colorText Color.dimTextColor (stateNoticeText playing.stateNotice)
                ]
            )
        , Ui.fixed2
            (Ui.centerX
                (Coord.x size)
                (case playing.screen of
                    Just { image } ->
                        Ui.image
                            { size = screenSize, scale = toFloat scale, image = image, sampling = Sprite.Nearest }

                    Nothing ->
                        Ui.center { size = screenSize } (Ui.text "")
                )
            )
        , dimText "Arrow keys, X is A, Z is B, Enter is Start, Backspace is Select"
        ]
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


slotOption : Model -> GameBoy.Types.Slot -> Ui.RadioOption UiId
slotOption model slot =
    { id = UiId.GameBoy (GameBoy.Types.SlotButton slot)
    , isSelected = model.slot == slot
    , label = Ui.text (slotName slot)
    }


stateNoticeText : StateNotice -> String
stateNoticeText notice =
    case notice of
        NoStateNotice ->
            ""

        StateSaved slot ->
            "Saved to " ++ slotName slot

        StateLoaded slot ->
            "Loaded " ++ slotName slot

        SlotEmpty slot ->
            "Nothing saved in " ++ slotName slot


slider : GameBoy.Types.Slider -> Int -> Float -> Ui.Element UiId
slider which width level =
    Ui.slider { id = UiId.GameBoy (GameBoy.Types.Slider which), width = Units.ui width, level = level }


dimText : String -> Ui.TargetSize -> Ui.Element UiId
dimText string =
    Ui.customText2 App.bodySize [ plain Color.dimTextColor string ]


plain : Color -> String -> Sprite.Segment
plain color string =
    { text = string, color = color, font = App.sans, decorations = [], link = Nothing }


bold : String -> Ui.TargetSize -> Ui.Element UiId
bold string =
    Ui.customText2
        App.bodySize
        [ { text = string, color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing } ]


gamesView : Model -> Ui.TargetSize -> Ui.Element UiId
gamesView model =
    Ui.columnFromBottom
        gap
        (Ui.viewport2
            (UiId.GameBoy GameBoy.Types.GamesViewport)
            (Ui.el2 { pad = Ui.padXY 6 4, style = Ui.NoBorderOrFill }
                (Ui.column2
                    gap
                    (bold "Your games"
                        :: List.indexedMap (gameRow model) model.games
                        ++ [ dimText "Browse the archive or enter a .gb or item URL:" ]
                        ++ [ Ui.rowFromLeft
                                gap
                                [ Ui.fixed2
                                    (Ui.textInput
                                        { id = UiId.GameBoy GameBoy.Types.AddressInput
                                        , style = textInputStyle
                                        , isValid = True
                                        }
                                    )
                                , \_ ->
                                    appButton
                                        GameBoy.Types.DownloadAddressButton
                                        (Ui.text
                                            (if String.isEmpty (String.trim model.address) then
                                                "Browse Archive"

                                             else
                                                "Download"
                                            )
                                        )
                                        { width = Nothing, height = Nothing }
                                ]
                           ]
                        ++ bold
                            (if isArchive model then
                                "Internet Archive · Only download games you have permission to use."

                             else
                                "Free games from Homebrew Hub"
                            )
                        :: catalogueRows model
                    )
                )
            )
            :: downloadStatus model
            ++ [ credits ]
        )


{-| How a download is going or went. It's under the list rather than in it, so that it shows
however far the list is scrolled.
-}
downloadStatus : Model -> List (Ui.TargetSize -> Ui.Element UiId)
downloadStatus model =
    case model.download of
        Just wanted ->
            [ Ui.customText2 App.bodySize [ plain Color.textColor ("Downloading " ++ wanted.title ++ "...") ] ]

        Nothing ->
            case model.notice of
                NoNotice ->
                    []

                Problem problem ->
                    [ Ui.customText2 App.bodySize [ plain Color.errorColor problem ] ]

                Downloaded title ->
                    [ Ui.customText2
                        App.bodySize
                        [ plain Color.successColor (title ++ " is in your games now, at the top of the list.") ]
                    ]


gameRow : Model -> Int -> Game -> Ui.TargetSize -> Ui.Element UiId
gameRow model index game =
    Ui.rowFromLeft
        gap
        [ Ui.fixed2 (thumbnail model.pictures (catalogueGame game model))
        , Ui.rowFromRight
            gap
            [ Ui.ellipsisText2 { color = Color.textColor, font = App.sans } game.title
            , appButton (GameBoy.Types.PlayButton index)
                (Ui.text
                    (case game.machine of
                        Just _ ->
                            "Continue"

                        Nothing ->
                            "Play"
                    )
                )
            , appButton (GameBoy.Types.RemoveButton index)
                (Ui.text
                    (if model.removing == Just game.address then
                        "Remove it and its saves?"

                     else
                        "Remove"
                    )
                )
            ]
        ]


{-| What Homebrew Hub's list says about one of the player's games, if it is from there.
-}
catalogueGame : Game -> Model -> Maybe GameBoy.Catalogue.Game
catalogueGame game model =
    List.filter (\offer -> offer.address == game.address) (loadedCatalogue model) |> List.head


loadedCatalogue : Model -> List GameBoy.Catalogue.Game
loadedCatalogue model =
    case model.catalogue of
        Loaded games ->
            games

        NotLoaded ->
            []

        LoadingPage _ _ ->
            []

        LoadFailed _ ->
            []


{-| The games in Homebrew Hub's list that are searched for and aren't downloaded yet.
-}
offered : Model -> List GameBoy.Catalogue.Game
offered model =
    loadedCatalogue model
        |> List.filter (\offer -> not (List.any (\game -> game.address == offer.address) model.games))
        |> GameBoy.Catalogue.search model.search


isArchive : Model -> Bool
isArchive model =
    case model.catalogue of
        Loaded (first :: _) ->
            String.startsWith "https://archive.org/download/" first.address

        _ ->
            False


catalogueRows : Model -> List (Ui.TargetSize -> Ui.Element UiId)
catalogueRows model =
    case model.catalogue of
        NotLoaded ->
            []

        LoadingPage _ _ ->
            [ dimText "Loading the list..." ]

        Loaded _ ->
            let
                found : List GameBoy.Catalogue.Game
                found =
                    offered model

                count : Int
                count =
                    List.length found
            in
            searchRow
                :: Ui.rowFromRight
                    gap
                    [ dimText
                        (if count == 0 then
                            "No games found"

                         else if count == 1 then
                            "1 game"

                         else
                            String.fromInt count ++ " games"
                        )
                    , appButton GameBoy.Types.ClearSearchButton (Ui.text "Clear search")
                    , appButton GameBoy.Types.ReloadListButton
                        (Ui.text
                            (if isArchive model then
                                "Homebrew Hub"

                             else
                                "Reload list"
                            )
                        )
                    ]
                :: List.indexedMap
                    (offerRow model.pictures (Maybe.map .address model.download))
                    (List.take model.shownCount found)
                ++ (if count > model.shownCount then
                        [ Ui.rowFromLeft
                            gap
                            [ appButton
                                GameBoy.Types.MoreButton
                                (Ui.text
                                    ("Show " ++ String.fromInt (min morePerClick (count - model.shownCount)) ++ " more")
                                )
                            , Ui.fixed2 Ui.empty
                            ]
                        ]

                    else
                        []
                   )

        LoadFailed error ->
            [ Ui.customText2 App.bodySize [ plain Color.errorColor ("Couldn't load the list: " ++ error) ]
            , Ui.rowFromLeft gap [ appButton GameBoy.Types.ReloadListButton (Ui.text "Try again"), Ui.fixed2 Ui.empty ]
            ]


searchRow : Ui.TargetSize -> Ui.Element UiId
searchRow =
    let
        box : GameBoy.Types.UiId -> Ui.Element UiId
        box id =
            Ui.textInput { id = UiId.GameBoy id, style = searchStyle, isValid = True }
    in
    Ui.fixed2
        (Ui.row
            gap
            [ Ui.text "Title", box GameBoy.Types.TitleInput, Ui.text "Author", box GameBoy.Types.AuthorInput ]
        )


{-| A game in Homebrew Hub's list. A click on an author's name searches for their games: the
name is a link to itself (Main asks `Ui.linkAt` for it).
-}
offerRow :
    SeqDict String PictureEntry
    -> Maybe String
    -> Int
    -> GameBoy.Catalogue.Game
    -> Ui.TargetSize
    -> Ui.Element UiId
offerRow pictures downloading index offer =
    let
        authorLink : String -> Sprite.Segment
        authorLink author =
            { text = author, color = Color.linkColor, font = App.sans, decorations = [], link = Just author }
    in
    Ui.rowFromLeft
        gap
        [ Ui.fixed2 (thumbnail pictures (Just offer))
        , Ui.rowFromRight
            gap
            [ \target ->
                Ui.customText2 App.bodySize
                    (plain Color.textColor (offer.title ++ "\n")
                        :: (if List.isEmpty offer.authors then
                                []

                            else
                                plain Color.dimTextColor "by "
                                    :: List.intersperse
                                        (plain Color.dimTextColor ", ")
                                        (List.map authorLink offer.authors)
                           )
                    )
                    target
                    |> Ui.links (UiId.GameBoy GameBoy.Types.AuthorLink)
            , appButton (GameBoy.Types.DownloadButton index)
                (Ui.text
                    (if downloading == Just offer.address then
                        "Downloading..."

                     else
                        "Download"
                    )
                )
            ]
        ]


thumbnailSize : Coord Units.UiPixels
thumbnailSize =
    Coord.xy 160 144


{-| A game's screenshot, or as much room while there is none.
-}
thumbnail : SeqDict String PictureEntry -> Maybe GameBoy.Catalogue.Game -> Ui.Element UiId
thumbnail pictures game =
    Ui.center
        { size = thumbnailSize }
        (case Maybe.andThen .picture game |> Maybe.andThen (\address -> SeqDict.get address pictures) of
            Just entry ->
                case entry.state of
                    PictureLoaded data ->
                        let
                            loaded : WebViewer.Picture.Picture
                            loaded =
                                LargeData.get data

                            scale : Float
                            scale =
                                min
                                    (toFloat (Coord.xRaw thumbnailSize) / toFloat (max 1 loaded.width))
                                    (toFloat (Coord.yRaw thumbnailSize) / toFloat (max 1 loaded.height))
                        in
                        Ui.image
                            { size =
                                Coord.xy
                                    (max 1 (floor (toFloat loaded.width * scale)))
                                    (max 1 (floor (toFloat loaded.height * scale)))
                            , scale = scale
                            , image = loaded.image
                            , sampling = Sprite.Linear
                            }

                    PictureLoading ->
                        Ui.empty

                    PictureFailed ->
                        noPicture

            Nothing ->
                noPicture
        )


noPicture : Ui.Element UiId
noPicture =
    Ui.colorText Color.dimTextColor "No picture"


{-| Who made the emulator, and its license, which asks for a way to its source code.
-}
credits : Ui.TargetSize -> Ui.Element UiId
credits target =
    Ui.customText2 App.bodySize
        [ plain Color.dimTextColor "The emulator is "
        , { text = "elmboy"
          , color = Color.linkColor
          , font = App.sans
          , decorations = [ Sprite.Underline ]
          , link = Just "https://github.com/Malax/elmboy"
          }
        , plain Color.dimTextColor " by Manuel Fuchs (Malax), under the AGPL 3.0 license."
        ]
        target
        |> Ui.links (UiId.GameBoy GameBoy.Types.Link)


screenWidth : Int
screenWidth =
    160


screenHeight : Int
screenHeight =
    144


{-| Elmboy gives the screen as Ints of 16 pixels, two bits each, the first pixel in the
highest bits. The chunks of the last row reach under the screen: those pixels are transparent. The look is Color.gameBoyShade's.
-}
screenImage : { a | brightness : Float, contrast : Float } -> Elmboy.GameBoyScreen -> Image
screenImage look screen =
    let
        -- Lightest first, as an Image has them.
        shades : Array Int
        shades =
            Array.fromList (List.map (\shade -> Color.toInt (Color.gameBoyShade look shade)) [ 0, 1, 2, 3 ])

        batches : Array Int
        batches =
            Array.fromList (Elmboy.serializePixelBatches screen)

        pixelAt : Int -> Int -> Int
        pixelAt x y =
            case Array.get (y * (screenWidth // 16) + x // 16) batches of
                Just batch ->
                    Array.get
                        (Bitwise.and 3 (Bitwise.shiftRightZfBy (30 - 2 * modBy 16 x) batch))
                        shades
                        |> Maybe.withDefault 0

                Nothing ->
                    0

        across : Int
        across =
            screenWidth // Image.chunkSize

        down : Int
        down =
            (screenHeight + Image.chunkSize - 1) // Image.chunkSize
    in
    { across = across
    , chunks =
        Array.initialize (across * down)
            (\index ->
                Image.chunkFromPixels
                    (Array.initialize
                        (Image.chunkSize * Image.chunkSize)
                        (\i ->
                            pixelAt
                                (modBy across index * Image.chunkSize + modBy Image.chunkSize i)
                                (index // across * Image.chunkSize + i // Image.chunkSize)
                        )
                    )
            )
    }
