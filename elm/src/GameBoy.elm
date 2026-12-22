module GameBoy exposing
    ( Catalogue(..)
    , CatalogueGame
    , Download
    , Effect(..)
    , Game
    , Machine
    , Model
    , Notice(..)
    , OutMsg(..)
    , Picture
    , Playing
    , RequestId(..)
    , SoundChunk
    , addFile
    , audio
    , decodeCatalogue
    , dragBy
    , endDrag
    , fullAddress
    , gotHttpRequest
    , init
    , isRunning
    , limits
    , onAppClose
    , onAppOpen
    , onClick
    , onFrame
    , onKey
    , onKeyUp
    , onTextInput
    , removeFile
    , requestIdToString
    , startDrag
    , stringToRequestId
    , textInputStyle
    , view
    )

{-| The Game Boy app: plays Game Boy games with elmboy (Elmboy.elm), an emulator by Manuel
Fuchs (Malax).

The first page lists the games downloaded, and where to get more: an address typed in, or the
games on Homebrew Hub (<https://hh.gbdev.io>, games people made themselves) whose license lets
them be shared. The other page is the game being played.

A game goes on where it was left, also after a restart: all of the Game Boy is in the Model. The
game itself (its ROM) isn't in the Game Boy that is saved, but next to it as LargeData, as it
never changes and can be megabytes: `emulate` puts it in for a frame at a time.

-}

import App
import Array exposing (Array)
import Audio exposing (Audio)
import Bytes exposing (Bytes)
import Bytes.Decode
import Color exposing (Color)
import Coord exposing (Coord)
import Dict
import Duration exposing (Duration)
import Effect
import Elmboy
import GameBoy.Screen
import GameBoy.Types
import Image exposing (Image)
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import SoundVolume
import Sprite
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The address typed on the first page.
      address : String
    , -- The games downloaded, newest first.
      games : List Game
    , playing : Maybe Playing
    , -- The games' own volume, under the computer's.
      volume : SoundVolume.Model
    , -- How the games look, 0 to 1, and 0.5 as they are (Color.gameBoyShade).
      brightness : Float
    , contrast : Float
    , -- The slider the mouse is dragging, and where on it: 0 to 1 along it, or past an end.
      drag : Maybe { slider : GameBoy.Types.Slider, at : Float }
    , catalogue : Catalogue
    , download : Maybe Download
    , -- Counts the downloads, so an answer to an older request is told apart.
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
    }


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
      LoadingPage Int (List CatalogueGame)
    | Loaded (List CatalogueGame)
    | LoadFailed String


type alias CatalogueGame =
    { title : String
    , author : String
    , license : String
    , address : String
    }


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


type Effect
    = HttpGet RequestId String


{-| What the app asks of the OS. Main does what each one says (`gameBoyApp`).
-}
type OutMsg
    = NoOutMsg
    | -- The window has the focus, so its keys are the Game Boy's.
      TakeFocus
    | Requests (List Effect)


init : Model
init =
    { address = ""
    , games = []
    , playing = Nothing
    , volume = SoundVolume.initAt 1
    , brightness = 0.5
    , contrast = 0.5
    , drag = Nothing
    , catalogue = NotLoaded
    , download = Nothing
    , requestCount = 0
    , notice = NoNotice
    , removing = Nothing
    }



-- EVENTS (see App.Handlers)


{-| The window opened. A game that was being played is still paused.
-}
onAppOpen : App.Event -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    case model.catalogue of
        NotLoaded ->
            loadCatalogue model

        LoadFailed _ ->
            loadCatalogue model

        LoadingPage _ _ ->
            ( model, NoOutMsg )

        Loaded _ ->
            ( model, NoOutMsg )


{-| The window closed: the game waits until it is opened again.
-}
onAppClose : App.Event -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( updatePlaying pause model, NoOutMsg )


{-| One of the app's elements was clicked.
-}
onClick : App.Event -> GameBoy.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id before =
    let
        -- A press anywhere else cancels a removal.
        model : Model
        model =
            { before | removing = Nothing }
    in
    case id of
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
                        ( { model | games = List.take index model.games ++ List.drop (index + 1) model.games }, NoOutMsg )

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

        GameBoy.Types.Panel ->
            ( model, NoOutMsg )

        GameBoy.Types.GamesButton ->
            ( leaveGame model, NoOutMsg )

        GameBoy.Types.PauseButton ->
            ( updatePlaying togglePause model, TakeFocus )

        GameBoy.Types.StartOverButton ->
            ( updatePlaying startOver model, TakeFocus )

        GameBoy.Types.SoundButton ->
            ( { model | volume = SoundVolume.toggleMute event.time model.volume }, TakeFocus )

        GameBoy.Types.Slider _ ->
            -- Main starts a drag (startDrag).
            ( model, NoOutMsg )

        GameBoy.Types.Link ->
            ( model, NoOutMsg )


{-| A key was pressed: the Game Boy's buttons while a game is played, and Enter downloads
the address typed.
-}
onKey : App.Event -> App.KeyPress -> Model -> ( Model, OutMsg )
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
                                if String.toLower character == "p" then
                                    ( updatePlaying togglePause model, NoOutMsg )

                                else
                                    ( model, NoOutMsg )

                            _ ->
                                ( model, NoOutMsg )

        Nothing ->
            if key == Keyboard.Enter && event.uiState.focus == Just (UiId.GameBoy GameBoy.Types.AddressInput) then
                downloadTyped model

            else
                ( model, NoOutMsg )


{-| A key was let go of, whatever has the focus now, so no button stays pressed.
-}
onKeyUp : Keyboard.Key -> Model -> Model
onKeyUp key model =
    case buttonOf key of
        Just button ->
            updatePlaying (setButton button False) model

        Nothing ->
            model


{-| The text in the address box changed.
-}
onTextInput : App.Event -> GameBoy.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    if id == GameBoy.Types.AddressInput then
        ( { model | address = text }, NoOutMsg )

    else
        ( model, NoOutMsg )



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
    }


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
    { drawn = drawn, image = GameBoy.Screen.toImage model drawn }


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


audio : Model -> Audio
audio model =
    case model.playing of
        Just playing ->
            Audio.group (List.map (\sound -> Audio.audio sound.source sound.startAt) playing.sounds)
                |> SoundVolume.apply model.volume

        Nothing ->
            Audio.silence


{-| The mouse went down on a slider, this many UI pixels from its left end: what it sets goes
there, and follows the mouse until the button comes up.
-}
startDrag : Maybe Time.Posix -> GameBoy.Types.Slider -> Int -> Model -> Model
startDrag now slider x model =
    dragTo now slider (toFloat (x - sliderMarkRadius) / toFloat (sliderTravel slider)) model


{-| The mouse moved this many UI pixels sideways.
-}
dragBy : Maybe Time.Posix -> Int -> Model -> Model
dragBy now dx model =
    case model.drag of
        Just { slider, at } ->
            if dx == 0 then
                model

            else
                dragTo now slider (at + toFloat dx / toFloat (sliderTravel slider)) model

        Nothing ->
            model


dragTo : Maybe Time.Posix -> GameBoy.Types.Slider -> Float -> Model -> Model
dragTo now slider at before =
    let
        model : Model
        model =
            { before | drag = Just { slider = slider, at = at } }
    in
    case slider of
        GameBoy.Types.Volume ->
            { model | volume = SoundVolume.setLevel now at model.volume }

        GameBoy.Types.Brightness ->
            repaint { model | brightness = snapToMiddle at }

        GameBoy.Types.Contrast ->
            repaint { model | contrast = snapToMiddle at }


{-| The middle leaves the picture as it is, so it is easy to get back to.
-}
snapToMiddle : Float -> Float
snapToMiddle at =
    if abs (at - 0.5) < 0.04 then
        0.5

    else
        clamp 0 1 at


{-| Shows the last picture with the brightness and contrast there are now, as a paused game
doesn't draw a new one.
-}
repaint : Model -> Model
repaint model =
    updatePlaying
        (\playing -> { playing | screen = Maybe.map (\{ drawn } -> picture model drawn) playing.screen })
        model


{-| The mouse button came up.
-}
endDrag : Model -> Model
endDrag model =
    { model | drag = Nothing }



-- DOWNLOADS


downloadTyped : Model -> ( Model, OutMsg )
downloadTyped model =
    case fullAddress model.address of
        Just address ->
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
    ( { model | catalogue = LoadingPage 1 [] }, Requests [ cataloguePage 1 ] )


cataloguePage : Int -> Effect
cataloguePage page =
    HttpGet
        (CatalogueRequest page)
        (homebrewHub ++ "/api/search?platform=GB&typetag=game&results=100&page=" ++ String.fromInt page)


homebrewHub : String
homebrewHub =
    "https://hh3.gbdev.io"


requestIdToString : RequestId -> String
requestIdToString request =
    case request of
        CatalogueRequest page ->
            "list_" ++ String.fromInt page

        RomRequest number ->
            "rom_" ++ String.fromInt number


stringToRequestId : List String -> Maybe RequestId
stringToRequestId list =
    case list of
        [ "list", page ] ->
            String.toInt page |> Maybe.map CatalogueRequest

        [ "rom", number ] ->
            String.toInt number |> Maybe.map RomRequest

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
                        ( gotRom wanted (okBody result) { model | download = Nothing }, [] )

                    else
                        ( model, [] )

                Nothing ->
                    ( model, [] )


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


gotCataloguePage : Int -> List CatalogueGame -> Result String (LargeData Bytes) -> Model -> ( Model, List Effect )
gotCataloguePage page before result model =
    case
        result
            |> Result.andThen (\body -> Effect.bodyToString body |> Result.fromMaybe "the answer isn't text")
            |> Result.andThen
                (\text ->
                    Json.Decode.decodeString decodeCatalogue text
                        |> Result.mapError (\_ -> "the answer isn't a list of games")
                )
    of
        Ok { pages, games } ->
            if page < min maxCataloguePages pages then
                ( { model | catalogue = LoadingPage (page + 1) (before ++ games) }, [ cataloguePage (page + 1) ] )

            else
                ( { model | catalogue = Loaded (byTitle (before ++ games)) }, [] )

        Err error ->
            ( { model | catalogue = LoadFailed error }, [] )


{-| The games by title, each once: the pages aren't always in the same order, so one can be in two.
-}
byTitle : List CatalogueGame -> List CatalogueGame
byTitle games =
    List.map (\game -> ( ( String.toLower game.title, game.address ), game )) games
        |> Dict.fromList
        |> Dict.values


{-| A page of Homebrew Hub's search: how many pages there are, and the games in this one that say
their license, which are the ones their makers let anyone share, and have a file to play.
-}
decodeCatalogue : Json.Decode.Decoder { pages : Int, games : List CatalogueGame }
decodeCatalogue =
    Json.Decode.map2 (\pages games -> { pages = pages, games = List.filterMap identity games })
        (Json.Decode.field "page_total" Json.Decode.int)
        (Json.Decode.field "entries" (Json.Decode.list decodeCatalogueGame))


decodeCatalogueGame : Json.Decode.Decoder (Maybe CatalogueGame)
decodeCatalogueGame =
    let
        optional : String -> Json.Decode.Decoder a -> Json.Decode.Decoder (Maybe a)
        optional field decoder =
            Json.Decode.maybe (Json.Decode.field field decoder)

        -- Some games have a license field with nothing in it.
        license : String -> Json.Decode.Decoder (Maybe String)
        license field =
            optional field Json.Decode.string
                |> Json.Decode.map (Maybe.andThen nonBlank)

        author : Json.Decode.Decoder String
        author =
            Json.Decode.oneOf [ Json.Decode.string, Json.Decode.field "name" Json.Decode.string ]

        -- Those that can be played, the main one first.
        files : Json.Decode.Decoder (List String)
        files =
            Json.Decode.map3
                (\name isPlayable isDefault -> { name = name, isPlayable = isPlayable == Just True, isDefault = isDefault == Just True })
                (Json.Decode.field "filename" Json.Decode.string)
                (optional "playable" Json.Decode.bool)
                (optional "default" Json.Decode.bool)
                |> Json.Decode.list
                |> Json.Decode.map
                    (\all ->
                        List.filter (\file -> file.isPlayable && String.endsWith ".gb" (String.toLower file.name)) all
                            |> List.partition .isDefault
                            |> (\( main_, others ) -> List.map .name (main_ ++ others))
                    )
    in
    Json.Decode.map8
        (\slug title maybeAuthor codeLicense gameLicense typetag maybeFiles basePath ->
            case ( firstJust codeLicense gameLicense, Maybe.withDefault [] maybeFiles ) of
                ( Just named, file :: _ ) ->
                    if typetag == Just "game" then
                        Just
                            { title = title
                            , author = Maybe.withDefault "" maybeAuthor
                            , license = named
                            , address =
                                String.join "/"
                                    [ homebrewHub
                                    , "static"
                                    , Maybe.withDefault "database-gb" basePath
                                    , "entries"
                                    , slug
                                    , String.replace " " "%20" file
                                    ]
                            }

                    else
                        Nothing

                ( Just _, [] ) ->
                    Nothing

                ( Nothing, _ ) ->
                    Nothing
        )
        (Json.Decode.field "slug" Json.Decode.string)
        (Json.Decode.field "title" Json.Decode.string)
        (optional "developer" author)
        (license "license")
        (license "gameLicense")
        (optional "typetag" Json.Decode.string)
        (optional "files" files)
        (optional "basepath" Json.Decode.string)


nonBlank : String -> Maybe String
nonBlank text =
    if String.isEmpty (String.trim text) then
        Nothing

    else
        Just text


firstJust : Maybe a -> Maybe a -> Maybe a
firstJust a b =
    case a of
        Just _ ->
            a

        Nothing ->
            b


gotRom : Download -> Result String (LargeData Bytes) -> Model -> Model
gotRom wanted result model =
    case result |> Result.andThen (\body -> readRom (LargeData.get body)) of
        Ok rom ->
            { model
                | games = { title = wanted.title, address = wanted.address, rom = LargeData.set rom, machine = Nothing } :: model.games
                , notice = Downloaded wanted.title
                , address =
                    if fullAddress model.address == Just wanted.address then
                        ""

                    else
                        model.address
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
                        { title = title, address = address, rom = LargeData.set rom, machine = Nothing }
                            :: List.filter (\game -> game.address /= address) model.games
                }
            )


{-| Takes out a game that was deleted where it came from, unless it has been played: how far
someone got in it is only here.
-}
removeFile : String -> Model -> Model
removeFile address model =
    { model | games = List.filter (\game -> game.address /= address || game.machine /= Nothing) model.games }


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
                Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, Array.push byte rom )) Bytes.Decode.unsignedInt8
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


{-| How many UI pixels a Game Boy pixel is across, in the window's usual size.
-}
usualScale : Int
usualScale =
    3


{-| Room around the screen: the window's title and border, the buttons, the sliders, and the keys.
-}
aroundScreen : Coord Units.UiPixels
aroundScreen =
    Coord.xy (2 * App.smallWindowPadding + 4) 168


{-| How big the window can be: at its smallest, wide enough for the row of two sliders.
-}
limits : App.Limits
limits =
    let
        sizeAt : Int -> Coord Units.UiPixels
        sizeAt scale =
            Coord.plus aroundScreen (Coord.xy (scale * GameBoy.Screen.width) (scale * GameBoy.Screen.height))
    in
    { min = Coord.xy 380 (Coord.yRaw (sizeAt 2)), preferred = sizeAt usualScale, max = sizeAt 6 }


{-| How the address box looks (Main reads it to select text with the mouse).
-}
textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 200, masked = False }


view : UiId -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view closeApp windowSize model =
    App.smallWindow
        { title = "Game Boy", close = closeApp, size = windowSize }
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
                (Coord.xRaw size // GameBoy.Screen.width)
                ((Coord.yRaw size - 120) // GameBoy.Screen.height)
                |> max 1

        screenSize : Coord Units.UiPixels
        screenSize =
            Coord.xy (scale * GameBoy.Screen.width) (scale * GameBoy.Screen.height)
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
        , Ui.rowFromLeft
            gap
            [ appButton GameBoy.Types.SoundButton
                (Ui.text
                    (if model.volume.muted then
                        "Sound on"

                     else
                        "Sound off"
                    )
                )
            , Ui.fixed2 (viewSlider GameBoy.Types.Volume (SoundVolume.shownLevel model.volume))
            , dimText (SoundVolume.percentText model.volume)
            ]
        , Ui.fixed2
            (Ui.row 6
                [ Ui.text "Brightness"
                , viewSlider GameBoy.Types.Brightness model.brightness
                , Ui.text "Contrast"
                , viewSlider GameBoy.Types.Contrast model.contrast
                ]
            )
        , Ui.fixed2
            (Ui.centerX
                (Coord.x size)
                (Ui.elWithId
                    (UiId.GameBoy GameBoy.Types.Panel)
                    { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                    (case playing.screen of
                        Just { image } ->
                            Ui.image { size = screenSize, scale = toFloat scale, image = image, sampling = Sprite.Nearest }

                        Nothing ->
                            Ui.center { size = screenSize } (Ui.text "")
                    )
                )
            )
        , dimText "Arrow keys, X is A, Z is B, Enter is Start, Backspace is Select"
        ]
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


{-| How wide a slider is, in UI pixels.
-}
sliderWidth : GameBoy.Types.Slider -> Int
sliderWidth slider =
    case slider of
        GameBoy.Types.Volume ->
            160

        GameBoy.Types.Brightness ->
            100

        GameBoy.Types.Contrast ->
            100


sliderHeight : Int
sliderHeight =
    20


sliderMarkRadius : Int
sliderMarkRadius =
    5


{-| How far a slider's mark goes from one end to the other.
-}
sliderTravel : GameBoy.Types.Slider -> Int
sliderTravel slider =
    sliderWidth slider - 2 * sliderMarkRadius


{-| A slider: a line, brighter up to the mark, and the mark at `level` (0 to 1).
-}
viewSlider : GameBoy.Types.Slider -> Float -> Ui.Element UiId
viewSlider slider level =
    let
        markX : Int
        markX =
            round (level * toFloat (sliderTravel slider))

        size : Coord Units.UiPixels
        size =
            Coord.xy (sliderWidth slider) sliderHeight

        part : Color -> Coord Units.UiPixels -> Coord Units.UiPixels -> List (Sprite.Triangle Units.UiPixels)
        part color =
            Sprite.rectangle color { topLeft = Coord.origin, bottomRight = size }
    in
    Ui.elWithId
        (UiId.GameBoy (GameBoy.Types.Slider slider))
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles
            { size = size
            , triangles =
                part (Color.soundSeekBarColor False) (Coord.xy 0 8) (Coord.xy (sliderWidth slider) 4)
                    ++ part (Color.soundSeekBarColor True) (Coord.xy 0 8) (Coord.xy (markX + sliderMarkRadius) 4)
                    ++ part Color.textColor (Coord.xy markX 0) (Coord.xy (2 * sliderMarkRadius) sliderHeight)
            }
        )


dimText : String -> Ui.TargetSize -> Ui.Element UiId
dimText string =
    Ui.customText2 App.bodySize [ plain Color.dimTextColor string ]


plain : Color -> String -> Sprite.Segment
plain color string =
    { text = string, color = color, font = App.sans, decorations = [], link = Nothing }


bold : String -> Ui.TargetSize -> Ui.Element UiId
bold string =
    Ui.customText2 App.bodySize [ { text = string, color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing } ]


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
                        :: (if List.isEmpty model.games then
                                [ dimText "None yet. Download one below, or from the address of a .gb file:" ]

                            else
                                List.indexedMap (gameRow model.removing) model.games
                                    ++ [ dimText "Add one from the address of a .gb file:" ]
                           )
                        ++ [ Ui.rowFromLeft
                                gap
                                [ Ui.fixed2
                                    (Ui.textInput
                                        { id = UiId.GameBoy GameBoy.Types.AddressInput, style = textInputStyle, isValid = True }
                                    )
                                , \_ -> appButton GameBoy.Types.DownloadAddressButton (Ui.text "Download") { width = Nothing, height = Nothing }
                                ]
                           ]
                        ++ bold "Free games from Homebrew Hub"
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
                    [ Ui.customText2 App.bodySize [ plain Color.successColor (title ++ " is in your games now, at the top of the list.") ] ]


gameRow : Maybe String -> Int -> Game -> Ui.TargetSize -> Ui.Element UiId
gameRow removing index game =
    Ui.rowFromRight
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
                (if removing == Just game.address then
                    "Remove it and its save?"

                 else
                    "Remove"
                )
            )
        ]


{-| The games in Homebrew Hub's list that aren't downloaded yet.
-}
offered : Model -> List CatalogueGame
offered model =
    case model.catalogue of
        Loaded games ->
            List.filter (\offer -> not (List.any (\game -> game.address == offer.address) model.games)) games

        NotLoaded ->
            []

        LoadingPage _ _ ->
            []

        LoadFailed _ ->
            []


catalogueRows : Model -> List (Ui.TargetSize -> Ui.Element UiId)
catalogueRows model =
    case model.catalogue of
        NotLoaded ->
            []

        LoadingPage _ _ ->
            [ dimText "Loading the list..." ]

        Loaded _ ->
            List.indexedMap (offerRow (Maybe.map .address model.download)) (offered model)

        LoadFailed error ->
            [ Ui.customText2 App.bodySize [ plain Color.errorColor ("Couldn't load the list: " ++ error) ]
            , Ui.rowFromLeft gap [ appButton GameBoy.Types.ReloadListButton (Ui.text "Try again"), Ui.fixed2 Ui.empty ]
            ]


offerRow : Maybe String -> Int -> CatalogueGame -> Ui.TargetSize -> Ui.Element UiId
offerRow downloading index offer =
    Ui.rowFromRight
        gap
        [ Ui.customText2 App.bodySize
            [ plain Color.textColor offer.title
            , plain Color.dimTextColor
                ("\n"
                    ++ (if String.isEmpty offer.author then
                            ""

                        else
                            "by " ++ offer.author ++ ", "
                       )
                    ++ offer.license
                )
            ]
        , appButton (GameBoy.Types.DownloadButton index)
            (Ui.text
                (if downloading == Just offer.address then
                    "Downloading..."

                 else
                    "Download"
                )
            )
        ]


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
