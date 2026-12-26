module Doom exposing
    ( Controls(..)
    , Download
    , Effect(..)
    , Game
    , Model
    , Notice(..)
    , OutMsg(..)
    , audio
    , gotDownload
    , gotWad
    , hasMouse
    , init
    , isRunning
    , onAppClose
    , onAppOpen
    , onClick
    , onFrame
    , onKey
    , onLinuxKey
    , onMouseButton
    , onMouseMoved
    , onSlide
    , onTextInput
    , programStarted
    , takesMouseButtons
    , textInputStyle
    , view
    , windowSizes
    , withoutMachine
    )

{-| The Doom app: plays Doom and games made for it with sjalq's elm-doom, a port of DOS Doom to Elm (ElmDoom).

The first page lists the games downloaded, and where to get more (Doom.Wads). The other page is the game being played,
with a page over it to change the controls.

The game itself isn't saved, as it is far too big (Doom.Machine): after a restart it goes on from the last checkpoint,
which is Doom's own saved game, made every few seconds. Until then a click on it is needed.

While it is played the mouse is the game's, so its cursor is hidden and it stays where it is (`hasMouse`, for
Effect.CapturePointer), until a menu shows, the game is paused, or the window loses the focus.

-}

import App
import Audio
import Bytes exposing (Bytes)
import Color exposing (Color)
import Coord exposing (Coord)
import Dict exposing (Dict)
import Doom.Controls
import Doom.Machine
import Doom.Screen
import Doom.Sounds
import Doom.Types
import Doom.Wads
import Duration exposing (Duration)
import Effect
import ElmDoom.Config
import GameBoy
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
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
    , -- Where the one being played is from.
      playing : Maybe String
    , machine : Doom.Machine.Machine
    , -- `machine` was started since the program was. When the Model is saved during a game, and the msgs after that
      -- come again (Persist), they find no machine, and mustn't start another one.
      isStarted : Bool
    , -- What `machine` plays.
      sounds : Doom.Sounds.Sounds
    , -- As the game's own menus have left them.
      settings : ElmDoom.Config.Settings
    , bindings : ElmDoom.Config.Bindings
    , controls : Controls
    , download : Maybe Download
    , -- Counts the downloads, so an answer to an older one is told apart.
      requestCount : Int
    , -- How the last download went, on the first page.
      notice : Notice
    , -- Where the game is from whose Remove button was pressed once: pressing it again
      -- removes the game, and what the player saved in it.
      removing : Maybe String
    }


{-| `address` is where it is from, which also tells it apart from the others. `saves` are the player's own, by their
place in Doom's menu, and `checkpoint` is where to go on.
-}
type alias Game =
    { name : String
    , address : String
    , wad : LargeData Bytes
    , saves : Dict Int Bytes
    , checkpoint : Maybe Bytes
    }


{-| The page to change them on, and the action that waits for its new key or button.
-}
type Controls
    = ControlsClosed
    | ControlsOpen (Maybe Doom.Types.Action)


{-| `file` and `patches` are as Doom.Wads.Offer's.
-}
type alias Download =
    { number : Int, name : String, address : String, file : String, patches : Maybe String }


type Notice
    = NoNotice
    | -- Something didn't work, and why.
      Problem String
    | -- The name of a game that was downloaded.
      Downloaded String


{-| Both are answered with their number (gotDownload, gotWad).
-}
type Effect
    = HttpGet Int String
    | -- Get the WAD out of a download, in a worker.
      Unpack Int Doom.Wads.Packed


{-| What the app asks of the OS. Main does what each one says (`doomApp`).
-}
type OutMsg
    = NoOutMsg
    | -- The key was the game's.
      KeyUsed
    | -- The window has the focus, so its keys are the game's.
      TakeFocus
    | Requests (List Effect)


init : Model
init =
    { address = ""
    , games = []
    , playing = Nothing
    , machine = Doom.Machine.empty
    , isStarted = False
    , sounds = Doom.Sounds.none
    , settings = ElmDoom.Config.defaultSettings
    , bindings = Doom.Controls.modern
    , controls = ControlsClosed
    , download = Nothing
    , requestCount = 0
    , notice = NoNotice
    , removing = Nothing
    }



-- EVENTS (see App.Handlers)


{-| The window opened. A game that was being played goes on with the next frame.
-}
onAppOpen : App.Event Doom.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| Elm OS started, or went over to a new build: the game goes on from its checkpoint, unless the msgs that came again
started it, and the mouse isn't the game's.
-}
programStarted : Model -> Model
programStarted model =
    { model | machine = Doom.Machine.wait model.machine, isStarted = Doom.Machine.isRunning model.machine }


{-| For keeping the Model of a moment ago: the machine is big, and no two are alike.
-}
withoutMachine : Model -> Model
withoutMachine model =
    { model | machine = Doom.Machine.empty }


{-| The window closed: the game waits until it is opened again.
-}
onAppClose : App.Event Doom.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose event model =
    ( wait (now event) model, NoOutMsg )


now : App.Event id -> Time.Posix
now event =
    Maybe.withDefault (Time.millisToPosix 0) event.time


{-| One of the app's elements was clicked.
-}
onClick : App.Event Doom.Types.UiId -> Doom.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id before =
    let
        -- A press anywhere else cancels a removal.
        model : Model
        model =
            { before | removing = Nothing }
    in
    case id of
        Doom.Types.AppFrame ->
            ( model, NoOutMsg )

        Doom.Types.GamesViewport ->
            ( model, NoOutMsg )

        Doom.Types.PlayButton index ->
            case List.drop index model.games |> List.head of
                Just game ->
                    ( play (now event) game model, TakeFocus )

                Nothing ->
                    ( model, NoOutMsg )

        Doom.Types.RemoveButton index ->
            case List.drop index model.games |> List.head of
                Just game ->
                    if before.removing == Just game.address then
                        ( { model | games = List.filter (\other -> other.address /= game.address) model.games }, NoOutMsg )

                    else
                        ( { model | removing = Just game.address }, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Doom.Types.DownloadButton index ->
            case List.drop index Doom.Wads.offers |> List.head of
                Just offer ->
                    download { name = offer.name, address = offer.address, file = offer.file, patches = offer.patches } model

                Nothing ->
                    ( model, NoOutMsg )

        Doom.Types.AddressInput ->
            ( model, NoOutMsg )

        Doom.Types.DownloadAddressButton ->
            downloadTyped model

        Doom.Types.Screen ->
            case playedGame model of
                Just game ->
                    if Doom.Machine.isRunning model.machine then
                        ( { model | machine = Doom.Machine.takeMouse model.machine }, TakeFocus )

                    else if model.isStarted then
                        ( model, TakeFocus )

                    else
                        ( play (now event) game model, TakeFocus )

                Nothing ->
                    ( model, NoOutMsg )

        Doom.Types.GamesButton ->
            ( { model | playing = Nothing, machine = Doom.Machine.empty, sounds = Doom.Sounds.none, controls = ControlsClosed }, NoOutMsg )

        Doom.Types.ControlsButton ->
            ( { model
                | controls =
                    case model.controls of
                        ControlsClosed ->
                            ControlsOpen Nothing

                        ControlsOpen _ ->
                            ControlsClosed
              }
            , TakeFocus
            )

        Doom.Types.ActionButton action ->
            ( { model | controls = ControlsOpen (Just action) }, TakeFocus )

        Doom.Types.ClassicButton ->
            ( setBindings Doom.Controls.classic model, TakeFocus )

        Doom.Types.ModernButton ->
            ( setBindings Doom.Controls.modern model, TakeFocus )

        Doom.Types.Link ->
            ( model, NoOutMsg )


{-| A key was pressed. The game gets its keys from `onLinuxKey`, and Enter downloads the address typed.
-}
onKey : App.Event Doom.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    case model.playing of
        Just _ ->
            ( model, KeyUsed )

        Nothing ->
            if press.key == Keyboard.Enter && event.focus == Just Doom.Types.AddressInput then
                downloadTyped model

            else
                ( model, NoOutMsg )


{-| A slider was moved: there are none.
-}
onSlide : App.Event Doom.Types.UiId -> Doom.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| The text in the address box changed.
-}
onTextInput : App.Event Doom.Types.UiId -> Doom.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    if id == Doom.Types.AddressInput then
        ( { model | address = text }, NoOutMsg )

    else
        ( model, NoOutMsg )


{-| A key went down (or repeats) or up, by Linux's number for it, as the game also has a use for Ctrl, Shift, Alt and
the F keys. Those that go down come only while the window has the focus, and all that go up, so no key stays pressed.
-}
onLinuxKey : { code : Int, isDown : Bool } -> Model -> Model
onLinuxKey { code, isDown } model =
    case Doom.Controls.keyCode code of
        Just key ->
            case model.controls of
                ControlsClosed ->
                    { model | machine = Doom.Machine.key { code = key, isDown = isDown } model.machine }

                ControlsOpen (Just action) ->
                    if not isDown then
                        model

                    else
                        case Keyboard.fromCode { shift = False, capsLock = False } code of
                            Keyboard.Escape ->
                                { model | controls = ControlsOpen Nothing }

                            Keyboard.Backspace ->
                                setBindings (Doom.Controls.unbind action model.bindings) model

                            _ ->
                                bind action (Doom.Controls.Key key) model

                ControlsOpen Nothing ->
                    if isDown && Keyboard.fromCode { shift = False, capsLock = False } code == Keyboard.Escape then
                        { model | controls = ControlsClosed }

                    else
                        model

        Nothing ->
            model


{-| The mouse is the game's: the pointer stays where it is, out of sight.
-}
hasMouse : Model -> Bool
hasMouse model =
    Doom.Machine.hasMouse model.machine


{-| The mouse moved while it is the game's.
-}
onMouseMoved : { right : Int, down : Int } -> Model -> Model
onMouseMoved by model =
    { model | machine = Doom.Machine.mouseMoved by model.machine }


{-| Whether the mouse's buttons are the game's, or the new one of an action.
-}
takesMouseButtons : Model -> Bool
takesMouseButtons model =
    case model.controls of
        ControlsOpen (Just action) ->
            List.member action Doom.Controls.actions.mouse

        ControlsOpen Nothing ->
            False

        ControlsClosed ->
            hasMouse model


onMouseButton : { button : Int, isDown : Bool } -> Model -> Model
onMouseButton { button, isDown } model =
    case model.controls of
        ControlsOpen (Just action) ->
            if isDown && button >= 0 && button <= 2 then
                bind action (Doom.Controls.MouseButton button) model

            else
                model

        ControlsOpen Nothing ->
            model

        ControlsClosed ->
            { model | machine = Doom.Machine.mouseButton { button = button, isDown = isDown } model.machine }


bind : Doom.Types.Action -> Doom.Controls.Input -> Model -> Model
bind action input model =
    setBindings (Doom.Controls.bind action input model.bindings) model


setBindings : ElmDoom.Config.Bindings -> Model -> Model
setBindings bindings model =
    { model
        | bindings = bindings
        , machine = Doom.Machine.setBindings bindings model.machine
        , controls = ControlsOpen Nothing
    }



-- PLAYING


playedGame : Model -> Maybe Game
playedGame model =
    List.filter (\game -> Just game.address == model.playing) model.games |> List.head


play : Time.Posix -> Game -> Model -> Model
play time game model =
    case
        Doom.Machine.start
            { wad = LargeData.get game.wad
            , settings = model.settings
            , bindings = model.bindings
            , saves = game.saves
            , checkpoint = game.checkpoint
            , now = time
            }
    of
        Ok { machine, sounds } ->
            { model | playing = Just game.address, machine = machine, isStarted = True, sounds = sounds, notice = NoNotice, controls = ControlsClosed }

        Err problem ->
            { model | playing = Nothing, machine = Doom.Machine.empty, sounds = Doom.Sounds.none, notice = Problem ("Couldn't start " ++ game.name ++ ": " ++ problem) }


{-| Whether a frame takes the game further.
-}
isRunning : Model -> Bool
isRunning model =
    Doom.Machine.isRunning model.machine && model.controls == ControlsClosed


{-| Each frame, while the window is open. The game waits while the window doesn't have the focus.
-}
onFrame : { elapsed : Duration, now : Time.Posix, isFocused : Bool } -> Model -> Model
onFrame frame model =
    if frame.isFocused && isRunning model then
        let
            { machine, sounds, settings, news } =
                Doom.Machine.frame { elapsed = frame.elapsed, now = frame.now } model.machine model.sounds
        in
        List.foldl gotNews { model | machine = machine, sounds = sounds, settings = Maybe.withDefault model.settings settings } news

    else
        wait frame.now model


{-| The game waits, in silence, until the next frame.
-}
wait : Time.Posix -> Model -> Model
wait time model =
    { model | machine = Doom.Machine.wait model.machine, sounds = Doom.Sounds.wait time model.sounds }


gotNews : Doom.Machine.News -> Model -> Model
gotNews news model =
    case news of
        Doom.Machine.Saved saves ->
            updatePlayed (\game -> { game | saves = saves }) model

        Doom.Machine.Checkpoint checkpoint ->
            updatePlayed (\game -> { game | checkpoint = Just checkpoint }) model

        Doom.Machine.NotInGame ->
            updatePlayed (\game -> { game | checkpoint = Nothing }) model

        Doom.Machine.Quit ->
            let
                updated : Model
                updated =
                    updatePlayed (\game -> { game | checkpoint = Nothing }) model
            in
            { updated | playing = Nothing, machine = Doom.Machine.empty, sounds = Doom.Sounds.none }


updatePlayed : (Game -> Game) -> Model -> Model
updatePlayed change model =
    { model
        | games =
            List.map
                (\game ->
                    if Just game.address == model.playing then
                        change game

                    else
                        game
                )
                model.games
    }


audio : App.AppAudio Model
audio =
    App.AppAudio
        (\model ->
            -- After a restart there is no machine to play them.
            if Doom.Machine.isRunning model.machine then
                Doom.Sounds.audio model.sounds

            else
                Audio.silence
        )



-- DOWNLOADS


downloadTyped : Model -> ( Model, OutMsg )
downloadTyped model =
    case GameBoy.fullAddress model.address of
        Just address ->
            download
                { name = String.split "/" address |> List.reverse |> List.head |> Maybe.withDefault address
                , address = address
                , file = ".wad"
                , patches = Nothing
                }
                model

        Nothing ->
            ( { model | notice = Problem "Type the address of a WAD, or of a zip file with one." }, NoOutMsg )


download : { name : String, address : String, file : String, patches : Maybe String } -> Model -> ( Model, OutMsg )
download { name, address, file, patches } model =
    if List.any (\game -> game.address == address) model.games then
        ( { model | notice = Problem (name ++ " is in your games already.") }, NoOutMsg )

    else
        ( { model
            | download = Just { number = model.requestCount, name = name, address = address, file = file, patches = patches }
            , requestCount = model.requestCount + 1
            , notice = NoNotice
          }
        , Requests [ HttpGet model.requestCount address ]
        )


gotDownload : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotDownload number result model =
    case wantedDownload number model of
        Just wanted ->
            case result of
                Ok response ->
                    if response.status >= 200 && response.status < 300 then
                        ( model
                        , [ Unpack number
                                { download = response.body
                                , file = wanted.file
                                , patches = Maybe.andThen (\address -> wadFrom address model) wanted.patches
                                }
                          ]
                        )

                    else
                        ( failed wanted ("the website answered with error " ++ String.fromInt response.status ++ ".") model, [] )

                Err error ->
                    ( failed wanted (Effect.httpErrorToString error ++ ".") model, [] )

        Nothing ->
            ( model, [] )


wantedDownload : Int -> Model -> Maybe Download
wantedDownload number model =
    case model.download of
        Just wanted ->
            if wanted.number == number then
                Just wanted

            else
                Nothing

        Nothing ->
            Nothing


wadFrom : String -> Model -> Maybe (LargeData Bytes)
wadFrom address model =
    List.filter (\game -> game.address == address) model.games |> List.head |> Maybe.map .wad


failed : Download -> String -> Model -> Model
failed wanted problem model =
    { model | download = Nothing, notice = Problem ("Couldn't download " ++ wanted.name ++ ": " ++ problem) }


{-| A worker's answer to an `Unpack`.
-}
gotWad : Int -> Result String Bytes -> Model -> Model
gotWad number result model =
    case wantedDownload number model of
        Just wanted ->
            case result of
                Ok wad ->
                    { model
                        | download = Nothing
                        , notice = Downloaded wanted.name
                        , games =
                            { name = wanted.name, address = wanted.address, wad = LargeData.set wad, saves = Dict.empty, checkpoint = Nothing }
                                :: model.games
                    }

                Err problem ->
                    failed wanted problem model

        Nothing ->
            model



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
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 300, masked = False }


view : Coord Units.UiPixels -> Model -> Ui.Element UiId
view windowSize model =
    App.smallWindow
        { id = UiId.Doom Doom.Types.AppFrame, title = "Doom", size = windowSize }
        (\size ->
            case playedGame model of
                Just game ->
                    playingView model game size

                Nothing ->
                    gamesView model { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }
        )


textButton : Doom.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
textButton id label =
    Ui.button2 { id = UiId.Doom id, pad = Ui.padXY 6 0 } (Ui.fixed2 (Ui.text label))


playingView : Model -> Game -> Coord Units.UiPixels -> Ui.Element UiId
playingView model game size =
    let
        -- Whole numbers of UI pixels across. The screen was 4 by 3, so its pixels were higher than wide.
        scale : Int
        scale =
            min (Coord.xRaw size // Doom.Screen.width) ((Coord.yRaw size - 60) // 240)
                |> max 1

        screenSize : Coord Units.UiPixels
        screenSize =
            Coord.xy (scale * Doom.Screen.width) (scale * 240)
    in
    Ui.columnFromTop
        gap
        [ Ui.rowFromRight
            gap
            [ Ui.ellipsisText2 { color = Color.textColor, font = Sprite.Sans Sprite.Bold } game.name
            , Ui.selectableButton2
                { id = UiId.Doom Doom.Types.ControlsButton, pad = Ui.padXY 6 0 }
                (model.controls /= ControlsClosed)
                (Ui.fixed2 (Ui.text "Controls"))
            , textButton Doom.Types.GamesButton "Games"
            ]
        , Ui.fixed2
            (Ui.centerX
                (Coord.x size)
                (case model.controls of
                    ControlsOpen changing ->
                        Ui.center { size = screenSize } (controlsView changing model)

                    ControlsClosed ->
                        screenView scale screenSize model
                )
            )
        , dimText (hint model)
        ]
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


screenView : Int -> Coord Units.UiPixels -> Model -> Ui.Element UiId
screenView scale size model =
    Ui.customButton
        { id = UiId.Doom Doom.Types.Screen
        , pad = Ui.noPadding
        , inFront = []
        , style = Ui.FillOnly Color.black
        , borderAndFillFocus = Ui.FillOnly Color.black
        }
        (case Doom.Machine.picture model.machine of
            Just picture ->
                Ui.stretchedImage
                    { size = size
                    , scale = { across = toFloat scale, down = toFloat scale * 240 / toFloat Doom.Screen.height }
                    , image = picture
                    , sampling = Sprite.Nearest
                    }

            Nothing ->
                Ui.center { size = size } (Ui.colorText Color.white "Click to go on")
        )


hint : Model -> String
hint model =
    case model.controls of
        ControlsOpen (Just action) ->
            if List.member action Doom.Controls.actions.mouse then
                "Press a mouse button. Escape keeps the one it has, and Backspace takes it away."

            else
                "Press a key. Escape keeps the one it has, and Backspace takes it away."

        ControlsOpen Nothing ->
            "Click an action to change its key or button."

        ControlsClosed ->
            if hasMouse model then
                "Escape opens the menu and lets go of the mouse."

            else if Doom.Machine.wantsMouse model.machine then
                "Click the game to play with the mouse."

            else
                "Escape opens the game's menu, and the arrow keys and Enter choose in it."


controlsView : Maybe Doom.Types.Action -> Model -> Ui.Element UiId
controlsView changing model =
    let
        actionButton : Doom.Types.Action -> Ui.Element UiId
        actionButton action =
            Ui.selectableButton2 { id = UiId.Doom (Doom.Types.ActionButton action), pad = Ui.padXY 6 0 }
                (changing == Just action)
                (Ui.rowFromRight gap
                    [ Ui.ellipsisText2 { color = Color.textColor, font = App.sans } (Doom.Controls.name action)
                    , Ui.fixed2 (Ui.text (Doom.Controls.inputText (Doom.Controls.inputOf action model.bindings)))
                    ]
                )
                { width = Just 310, height = Nothing }

        preset : Doom.Types.UiId -> ElmDoom.Config.Bindings -> String -> Ui.Element UiId
        preset id bindings label =
            Ui.selectableButton { id = UiId.Doom id, pad = Ui.padXY 6 0 } (model.bindings == bindings) (Ui.text label)
    in
    Ui.column 4
        (Ui.text "Keyboard"
            :: List.map actionButton Doom.Controls.actions.keyboard
            ++ Ui.text "Mouse"
            :: List.map actionButton Doom.Controls.actions.mouse
            ++ [ Ui.row gap
                    [ preset Doom.Types.ModernButton Doom.Controls.modern "All as in modern games"
                    , preset Doom.Types.ClassicButton Doom.Controls.classic "All as in 1993"
                    ]
               ]
        )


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
            (UiId.Doom Doom.Types.GamesViewport)
            (Ui.el2 { pad = Ui.padXY 6 4, style = Ui.NoBorderOrFill }
                (Ui.column2
                    gap
                    (bold "Your games"
                        :: (if List.isEmpty model.games then
                                [ dimText "None yet." ]

                            else
                                List.indexedMap (gameRow model) model.games
                           )
                        ++ bold "Download"
                        :: List.concat (List.indexedMap (offerRow model) Doom.Wads.offers)
                        ++ [ dimText "Or from the address of a WAD (Doom's game data), or of a zip file with one:"
                           , Ui.rowFromLeft
                                gap
                                [ Ui.fixed2
                                    (Ui.textInput { id = UiId.Doom Doom.Types.AddressInput, style = textInputStyle, isValid = True })
                                , \_ -> textButton Doom.Types.DownloadAddressButton "Download" { width = Nothing, height = Nothing }
                                ]
                           ]
                    )
                )
            )
            :: downloadStatus model
            ++ [ credits ]
        )


gameRow : Model -> Int -> Game -> Ui.TargetSize -> Ui.Element UiId
gameRow model index game =
    Ui.rowFromRight
        gap
        [ Ui.ellipsisText2 { color = Color.textColor, font = App.sans } game.name
        , textButton (Doom.Types.PlayButton index)
            (case game.checkpoint of
                Just _ ->
                    "Continue"

                Nothing ->
                    "Play"
            )
        , textButton (Doom.Types.RemoveButton index)
            (if model.removing == Just game.address then
                "Remove it and its saved games?"

             else
                "Remove"
            )
        ]


{-| Nothing for those that are in the player's games.
-}
offerRow : Model -> Int -> Doom.Wads.Offer -> List (Ui.TargetSize -> Ui.Element UiId)
offerRow model index offer =
    if wadFrom offer.address model /= Nothing then
        []

    else
        [ Ui.rowFromRight gap
            [ Ui.ellipsisText2 { color = Color.textColor, font = App.sans } offer.name
            , if Maybe.map (\address -> wadFrom address model) offer.patches == Just Nothing then
                Ui.fixed2 (Ui.colorText Color.dimTextColor "Needs Doom shareware")

              else
                textButton (Doom.Types.DownloadButton index) "Download"
            ]
        , dimText offer.about
        ]


{-| How a download is going or went. It's under the list rather than in it, so that it shows
however far the list is scrolled.
-}
downloadStatus : Model -> List (Ui.TargetSize -> Ui.Element UiId)
downloadStatus model =
    case model.download of
        Just wanted ->
            [ Ui.customText2 App.bodySize [ plain Color.textColor ("Downloading " ++ wanted.name ++ "...") ] ]

        Nothing ->
            case model.notice of
                NoNotice ->
                    []

                Problem problem ->
                    [ Ui.customText2 App.bodySize [ plain Color.errorColor problem ] ]

                Downloaded name ->
                    [ Ui.customText2 App.bodySize [ plain Color.successColor (name ++ " is in your games now.") ] ]


credits : Ui.TargetSize -> Ui.Element UiId
credits target =
    Ui.customText2 App.bodySize
        [ plain Color.dimTextColor "The game is "
        , { text = "elm-doom"
          , color = Color.linkColor
          , font = App.sans
          , decorations = [ Sprite.Underline ]
          , link = Just "https://github.com/sjalq/elm-doom"
          }
        , plain Color.dimTextColor " by sjalq, a port of id Software's Doom to Elm, under the GPL 2.0 license."
        ]
        target
        |> Ui.links (UiId.Doom Doom.Types.Link)
