module AsciiCollab exposing
    ( Connection(..)
    , Hovered(..)
    , Model
    , NotifyMe(..)
    , OutMsg(..)
    , Press
    , State(..)
    , SubmitStatus(..)
    , TextCursor
    , audio
    , cursorBounds
    , gotRandomBytes
    , init
    , middleMouseDown
    , middleMouseUp
    , mouseCursor
    , mouseDown
    , mouseMoved
    , mouseUp
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , parseEmailAddress
    , randomBytesPath
    , rightMouseDown
    , setTextCursor
    , socketId
    , tick
    , view
    , webSocketClosed
    , webSocketMessage
    , webSocketOpened
    , webSocketsOpen
    , windowSizes
    )

{-| ascii-collab.app (github.com/MartinSStewart/ascii-collab) in Elm OS: an endless grid
of characters that everyone types on together, talking to the real server. It works like
the website: dragging moves the view, the select tool selects, the highlight tool shows who
wrote what (a click on it, or a right click with any tool, offers to hide them), and links
on the grid are followed with a double click, ctrl+click or the middle button. What it
doesn't have is what only the site's admin sees.

ascii-collab is a Lamdera app, so this is a Lamdera frontend: it speaks Lamdera's
websocket protocol to ascii-collab.app/\_w, and its messages are ascii-collab's own
ToBackend and ToFrontend types (AsciiCollab/Types.elm) in Lamdera's Wire3 bytes
(WireCodecs.elm, written by tools/wire). The protocol, as Lamdera's runtime JS speaks
it:

  - Elm OS to the server, each a binary message:
      - `[3][16 byte client id][u32 seq]`: the next ToBackend is number `seq`. Sent
        once each time the socket opens. The id is random, and stays the same across
        reconnects: the server ignores a ToBackend whose (id, seq) it already has.
      - `[0][version][ToBackend]`: a ToBackend, numbered one more than the last.
      - `[2,1]`: a ping, when nothing else was sent for 30 seconds.
  - The server to Elm OS:
      - `[0][version][ToFrontend]`: a ToFrontend.
      - `[4][u32 seq][flags]`: every ToBackend up to `seq` arrived, so they needn't be
        sent again after a reconnect.
      - 1 and 2 are about a newer version of the app, and 3 answers a ping.

`version` is the app's version on the server (a Wire3 Int). The types are the ones of `appVersion`:
when ascii-collab deploys a newer one, this says to update Elm OS and stops.

The session cookie the server sets when the socket opens (`__Host-sid`) is kept, and sent
back on the next connection, so this computer stays the same user.

-}

import App
import Array exposing (Array)
import AsciiCollab.Grid
import AsciiCollab.Hyperlink
import AsciiCollab.LocalGrid
import AsciiCollab.Types
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Cursor exposing (Cursor)
import Effect exposing (Effect)
import Hex
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity exposing (Quantity)
import SeqSet exposing (SeqSet)
import Sprite
import Sprites
import Time
import Ui
import UiId exposing (UiId)
import Units
import WireCodecs


type alias Model =
    { connection : Connection

    -- 16 random bytes in hex, from /dev/urandom: who this computer is to the server.
    , clientId : Maybe String
    , -- As the server set it, `name=value`.
      sessionCookie : Maybe String
    , nextSeq : Int
    , unacked : List { seq : Int, data : Bytes, sentAt : Int }
    , state : State
    , cursor : TextCursor

    -- The point of the grid in the middle of the window, in pixels of the font, before the
    -- drag that is going on.
    , viewPoint : { x : Float, y : Float }
    , zoom : Int
    , tool : AsciiCollab.Types.Tool
    , leftButton : Maybe Press
    , middleButton : Maybe Press
    , lastLeftUp : Maybe { at : Int, position : Coord Units.UiPixels }
    , hovered : Hovered

    -- The character that was clicked to see who wrote it.
    , contextMenu : Maybe { userId : AsciiCollab.Types.UserId, at : Coord AsciiCollab.Types.AsciiUnit }

    -- When the user whose writing is lit up was picked, for its pulse.
    , highlightedAt : Int
    , notifyMe : NotifyMe
    , pendingChanges : List AsciiCollab.Types.LocalChange
    , now : Int
    , lastUndoPoint : Int
    , lastSent : Int
    }


type Connection
    = Disconnected { reason : String, retryAt : Int }
    | WaitingForId
    | Connecting
    | Connected
      -- The server runs a newer ascii-collab than these types: nothing more is sent.
    | Outdated Int


{-| A mouse button held down on the grid. Positions are from the grid's top left corner.
-}
type alias Press =
    { start : Coord Units.UiPixels, startCharacter : Coord AsciiCollab.Types.AsciiUnit, current : Coord Units.UiPixels }


{-| What the mouse is over.
-}
type Hovered
    = HoveringNothing
    | HoveringGrid (Coord Units.UiPixels)
    | HoveringUser AsciiCollab.Types.UserId


{-| The form for getting an email when the grid changes, opened by a link on the grid.
-}
type NotifyMe
    = NotShown
    | Form { status : SubmitStatus, email : String, frequency : Maybe AsciiCollab.Types.Frequency }
    | Confirmed
    | SubmitFailed


type SubmitStatus
    = Editing
    | EditingWithError
    | SendingToBackend
    | WaitingOnConfirmation


type State
    = NotLoaded
    | Loaded AsciiCollab.LocalGrid.LocalModel


init : Model
init =
    { connection = Disconnected { reason = "", retryAt = 0 }
    , clientId = Nothing
    , sessionCookie = Nothing
    , nextSeq = 1
    , unacked = []
    , state = NotLoaded
    , cursor = setTextCursor startPoint
    , viewPoint = pointOf startPoint
    , zoom = 1
    , tool = AsciiCollab.Types.DragTool
    , leftButton = Nothing
    , middleButton = Nothing
    , lastLeftUp = Nothing
    , hovered = HoveringNothing
    , contextMenu = Nothing
    , highlightedAt = 0
    , notifyMe = NotShown
    , pendingChanges = []
    , now = 0
    , lastUndoPoint = 0
    , lastSent = 0
    }


{-| Where ascii-collab.app starts.
-}
startPoint : Coord AsciiCollab.Types.AsciiUnit
startPoint =
    Coord.xy 123 44


socketId : Effect.SocketId
socketId =
    Effect.SocketId "ascii-collab"


url : String
url =
    "wss://ascii-collab.app/_w"


randomBytesPath : String
randomBytesPath =
    "/dev/urandom"



-- OPENING AND CLOSING


{-| What the app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | Host (List Effect)
      -- Put the keyboard focus on the grid, so typing goes there.
    | FocusGrid (List Effect)
    | Copy String
    | OpenPage String
      -- The form for email notifications opened: empty its text box and focus it.
    | FocusEmail


toOutMsg : ( Model, List Effect ) -> ( Model, OutMsg )
toOutMsg ( model, effects ) =
    ( model
    , if List.isEmpty effects then
        NoOutMsg

      else
        Host effects
    )


{-| The window opened: connect to the server.
-}
onAppOpen : App.Event AsciiCollab.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    connect model |> Tuple.mapSecond FocusGrid


{-| The window closed: see `close`.
-}
onAppClose : App.Event AsciiCollab.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    close model |> toOutMsg


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| Sends what was typed, closes the connection, and forgets the grid: it is saved with
the rest of the Model, and is big, while the server sends it again on opening.
-}
close : Model -> ( Model, List Effect )
close model =
    let
        ( flushed, effects ) =
            flush model
    in
    ( { flushed
        | state = NotLoaded
        , leftButton = Nothing
        , middleButton = Nothing
        , hovered = HoveringNothing
        , contextMenu = Nothing
        , notifyMe = NotShown
      }
    , effects
        ++ (case model.connection of
                Disconnected _ ->
                    []

                WaitingForId ->
                    []

                Connecting ->
                    [ Effect.WebSocketClose socketId ]

                Connected ->
                    [ Effect.WebSocketClose socketId ]

                Outdated _ ->
                    []
           )
    )


connect : Model -> ( Model, List Effect )
connect model =
    case model.clientId of
        Just _ ->
            ( { model | connection = Connecting }
            , [ Effect.WebSocketOpen
                    { id = socketId
                    , url = url
                    , headers =
                        case model.sessionCookie of
                            Just cookie ->
                                [ ( "Cookie", cookie ) ]

                            Nothing ->
                                []
                    }
              ]
            )

        Nothing ->
            ( { model | connection = WaitingForId }
            , [ Effect.ReadBytes { path = randomBytesPath, offset = 0, length = 16 } ]
            )


gotRandomBytes : Maybe String -> Model -> ( Model, List Effect )
gotRandomBytes hex model =
    case ( model.connection, hex ) of
        ( WaitingForId, Just id ) ->
            connect { model | clientId = Just id }

        ( WaitingForId, Nothing ) ->
            ( { model
                | connection =
                    Disconnected
                        { reason = "couldn't read " ++ randomBytesPath, retryAt = model.now + retryDelay }
              }
            , []
            )

        _ ->
            ( model, [] )


{-| The version of ascii-collab that AsciiCollab.Types are the types of. `make same-messages` checks
that they are.
-}
appVersion : Int
appVersion =
    85


{-| Milliseconds before connecting again.
-}
retryDelay : Int
retryDelay =
    3000


{-| After a restart: the sockets still open. A program before this one may have had
the connection, and the host kept it; otherwise it is gone.
-}
webSocketsOpen : List Effect.SocketId -> Model -> ( Model, List Effect )
webSocketsOpen ids model =
    if List.member socketId ids then
        ( model, [] )

    else
        case model.connection of
            Disconnected _ ->
                ( model, [] )

            WaitingForId ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, [] )

            Connecting ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, [] )

            Connected ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, [] )

            Outdated _ ->
                -- This may be the Elm OS that knows the newer one.
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, [] )


webSocketOpened : Coord Units.UiPixels -> List ( String, String ) -> Model -> ( Model, List Effect )
webSocketOpened screen headers model =
    case model.clientId of
        Just clientId ->
            let
                firstSeq =
                    List.head model.unacked |> Maybe.map .seq |> Maybe.withDefault model.nextSeq

                announce =
                    Bytes.Encode.encode
                        (Bytes.Encode.sequence
                            [ Bytes.Encode.unsignedInt8 3
                            , hexToBytes clientId
                            , Bytes.Encode.unsignedInt32 Bytes.BE firstSeq
                            ]
                        )

                ( connected, effects ) =
                    send (AsciiCollab.Types.ConnectToBackend (requestedBounds screen model) Nothing)
                        { model
                            | connection = Connected
                            , sessionCookie =
                                case sessionCookie headers of
                                    Just cookie ->
                                        Just cookie

                                    Nothing ->
                                        model.sessionCookie
                        }
            in
            ( connected
            , socketSend announce
                :: List.map (\{ data } -> socketSend data) model.unacked
                ++ effects
            )

        Nothing ->
            ( model, [ Effect.WebSocketClose socketId ] )


webSocketClosed : String -> Model -> ( Model, List Effect )
webSocketClosed reason model =
    case model.connection of
        Outdated _ ->
            ( model, [] )

        Disconnected _ ->
            ( { model | connection = Disconnected { reason = reason, retryAt = model.now + retryDelay } }, [] )

        WaitingForId ->
            ( { model | connection = Disconnected { reason = reason, retryAt = model.now + retryDelay } }, [] )

        Connecting ->
            ( { model | connection = Disconnected { reason = reason, retryAt = model.now + retryDelay } }, [] )

        Connected ->
            ( { model | connection = Disconnected { reason = reason, retryAt = model.now + retryDelay } }, [] )


{-| The session cookie in a `set-cookie` header, as `name=value`: `__Host-sid`, or `sid` as
it was called before.
-}
sessionCookie : List ( String, String ) -> Maybe String
sessionCookie headers =
    headers
        |> List.filter (\( name, _ ) -> String.toLower name == "set-cookie")
        |> List.filterMap
            (\( _, value ) ->
                case String.split ";" value of
                    first :: _ ->
                        let
                            cookie : String
                            cookie =
                                String.trim first
                        in
                        if String.startsWith "sid=" cookie || String.startsWith "__Host-sid=" cookie then
                            Just cookie

                        else
                            Nothing

                    [] ->
                        Nothing
            )
        |> List.head


hexToBytes : String -> Bytes.Encode.Encoder
hexToBytes hex =
    List.range 0 (String.length hex // 2 - 1)
        |> List.map
            (\i ->
                String.slice (i * 2) (i * 2 + 2) hex
                    |> Hex.fromString
                    |> Result.withDefault 0
                    |> Bytes.Encode.unsignedInt8
            )
        |> Bytes.Encode.sequence



-- SENDING AND RECEIVING


socketSend : Bytes -> Effect
socketSend data =
    Effect.WebSocketSend { id = socketId, data = data }


{-| Numbers a ToBackend and sends it, if connected; it is kept until the server says it
arrived, and sent again after a reconnect until then.
-}
send : AsciiCollab.Types.ToBackend -> Model -> ( Model, List Effect )
send toBackend model =
    let
        data =
            Bytes.Encode.encode
                (Bytes.Encode.sequence
                    [ Bytes.Encode.unsignedInt8 0
                    , WireCodecs.encodeInt appVersion
                    , WireCodecs.encodeToBackend toBackend
                    ]
                )

        numbered =
            { model
                | nextSeq = model.nextSeq + 1
                , unacked = model.unacked ++ [ { seq = model.nextSeq, data = data, sentAt = model.now } ]
            }
    in
    case model.connection of
        Connected ->
            ( { numbered | lastSent = model.now }, [ socketSend data ] )

        Disconnected _ ->
            ( numbered, [] )

        WaitingForId ->
            ( numbered, [] )

        Connecting ->
            ( numbered, [] )

        Outdated _ ->
            ( model, [] )


type FromServer
    = ToFrontend AsciiCollab.Types.ToFrontend
      -- Not read further, as its types may be others.
    | FromVersion Int
    | Ack Int
    | OtherMessage Int


decodeFromServer : Bytes.Decode.Decoder FromServer
decodeFromServer =
    Bytes.Decode.unsignedInt8
        |> Bytes.Decode.andThen
            (\tag ->
                case tag of
                    0 ->
                        WireCodecs.decodeInt
                            |> Bytes.Decode.andThen
                                (\version ->
                                    if version == appVersion then
                                        Bytes.Decode.map ToFrontend WireCodecs.decodeToFrontend

                                    else
                                        Bytes.Decode.succeed (FromVersion version)
                                )

                    4 ->
                        Bytes.Decode.map Ack (Bytes.Decode.unsignedInt32 Bytes.BE)

                    _ ->
                        Bytes.Decode.succeed (OtherMessage tag)
            )


webSocketMessage : Coord Units.UiPixels -> Bytes -> Model -> ( Model, List Effect )
webSocketMessage screen data model =
    case Bytes.Decode.decode decodeFromServer data of
        Just (ToFrontend toFrontend) ->
            updateFromBackend screen toFrontend model

        Just (FromVersion version) ->
            let
                ( closed, effects ) =
                    close { model | pendingChanges = [], unacked = [] }
            in
            ( { closed | connection = Outdated version }, effects )

        Just (Ack seq) ->
            ( { model | unacked = List.filter (\sent -> sent.seq > seq) model.unacked }, [] )

        Just (OtherMessage _) ->
            ( model, [] )

        Nothing ->
            ( model, [ Effect.Log "ascii-collab: couldn't read a message from the server" ] )


updateFromBackend : Coord Units.UiPixels -> AsciiCollab.Types.ToFrontend -> Model -> ( Model, List Effect )
updateFromBackend screen toFrontend model =
    case toFrontend of
        AsciiCollab.Types.LoadingData data ->
            -- The changes typed while it loaded go on top.
            { model
                | state =
                    Loaded
                        (List.foldl
                            (\change local -> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange change) local)
                            (AsciiCollab.LocalGrid.init data)
                            model.pendingChanges
                        )
            }
                |> updateViewBounds screen

        AsciiCollab.Types.ChangeBroadcast changes ->
            case model.state of
                Loaded local ->
                    ( { model | state = Loaded (AsciiCollab.LocalGrid.fromBackend changes local) }, [] )

                NotLoaded ->
                    ( model, [] )

        AsciiCollab.Types.NotifyMeEmailSent { isSuccessful } ->
            ( case model.notifyMe of
                Form form ->
                    { model
                        | notifyMe =
                            if isSuccessful then
                                Form { form | status = WaitingOnConfirmation }

                            else
                                SubmitFailed
                    }

                NotShown ->
                    model

                Confirmed ->
                    model

                SubmitFailed ->
                    model
            , []
            )

        AsciiCollab.Types.NotifyMeConfirmed ->
            ( { model | notifyMe = Confirmed }, [] )

        AsciiCollab.Types.UnsubscribeEmailConfirmed ->
            ( model, [] )

        AsciiCollab.Types.BackendExported _ ->
            ( model, [] )

        AsciiCollab.Types.BackendImported _ ->
            ( model, [] )


{-| Sends the changes made here since the last time, as one GridChange.
-}
flush : Model -> ( Model, List Effect )
flush model =
    case model.pendingChanges of
        first :: rest ->
            send (AsciiCollab.Types.GridChange (AsciiCollab.Types.Nonempty first rest)) { model | pendingChanges = [] }

        [] ->
            ( model, [] )


{-| Every second (the host's Tick): send what was typed, ping, or connect again.
-}
tick : Bool -> Time.Posix -> Model -> ( Model, List Effect )
tick isOpen time model =
    let
        model2 =
            { model | now = Time.posixToMillis time }
    in
    case model2.connection of
        Connected ->
            case model2.pendingChanges of
                _ :: _ ->
                    flush model2

                [] ->
                    if model2.now - model2.lastSent >= 30000 then
                        ( { model2 | lastSent = model2.now }
                        , [ socketSend
                                (Bytes.Encode.encode
                                    (Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 2, Bytes.Encode.unsignedInt8 1 ])
                                )
                          ]
                        )

                    else
                        ( model2, [] )

        Disconnected { retryAt } ->
            if isOpen && model2.now >= retryAt then
                connect model2

            else
                ( model2, [] )

        WaitingForId ->
            ( model2, [] )

        Connecting ->
            ( model2, [] )

        Outdated _ ->
            ( model2, [] )



-- THE VIEW'S PLACE


{-| The size of a character, in pixels of the font. One of those is `zoom` UI pixels.
-}
charWidth : Int
charWidth =
    10


charHeight : Int
charHeight =
    18


{-| The top left corner of a character, in pixels of the font.
-}
pointOf : Coord AsciiCollab.Types.AsciiUnit -> { x : Float, y : Float }
pointOf position =
    { x = toFloat (Coord.xRaw position * charWidth), y = toFloat (Coord.yRaw position * charHeight) }


{-| The window's border is 1 UI pixel wide.
-}
windowPadding : Int
windowPadding =
    1


canvasSize : Coord Units.UiPixels -> Coord Units.UiPixels
canvasSize window =
    Coord.xy
        (max 1 (Coord.xRaw window - 2 * windowPadding))
        (max 1 (Coord.yRaw window - 2 * windowPadding))


{-| `viewPoint`, moved by the drag that is going on.
-}
currentViewPoint : Model -> { x : Float, y : Float }
currentViewPoint model =
    case model.middleButton of
        Just press ->
            draggedBy press model

        Nothing ->
            case model.leftButton of
                Just press ->
                    case model.tool of
                        AsciiCollab.Types.DragTool ->
                            draggedBy press model

                        AsciiCollab.Types.HighlightTool ->
                            draggedBy press model

                        AsciiCollab.Types.SelectTool ->
                            model.viewPoint

                Nothing ->
                    model.viewPoint


draggedBy : Press -> Model -> { x : Float, y : Float }
draggedBy press model =
    let
        ( dx, dy ) =
            Coord.minus press.current press.start |> Coord.toTuple
    in
    { x = model.viewPoint.x + toFloat dx / toFloat model.zoom
    , y = model.viewPoint.y + toFloat dy / toFloat model.zoom
    }


{-| Where the window's top left corner is on the grid, in UI pixels from the top left
corner of the character at 0, 0.
-}
viewOrigin : Coord Units.UiPixels -> Model -> ( Int, Int )
viewOrigin window model =
    let
        ( width, height ) =
            Coord.toTuple (canvasSize window)

        { x, y } =
            currentViewPoint model
    in
    ( round x * model.zoom - width // 2, round y * model.zoom - height // 2 )


{-| The character at this place in the window.
-}
characterAt : Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Coord AsciiCollab.Types.AsciiUnit
characterAt window position model =
    let
        ( left, top ) =
            viewOrigin window model
    in
    Coord.xy
        (floor (toFloat (Coord.xRaw position + left) / toFloat (charWidth * model.zoom)))
        (floor (toFloat (Coord.yRaw position + top) / toFloat (charHeight * model.zoom)))


{-| Where a character's top left corner is in the window.
-}
characterPosition : Coord Units.UiPixels -> Coord AsciiCollab.Types.AsciiUnit -> Model -> Coord Units.UiPixels
characterPosition window character model =
    let
        ( left, top ) =
            viewOrigin window model
    in
    Coord.xy
        (Coord.xRaw character * charWidth * model.zoom - left)
        (Coord.yRaw character * charHeight * model.zoom - top)


{-| The cells the window shows, and this many more all round.
-}
viewCells : Int -> Coord Units.UiPixels -> Model -> AsciiCollab.Types.Bounds AsciiCollab.Types.CellUnit
viewCells margin window model =
    let
        cellAt : Coord Units.UiPixels -> Coord AsciiCollab.Types.CellUnit
        cellAt position =
            AsciiCollab.Grid.asciiToCellAndLocalCoord (characterAt window position model) |> Tuple.first
    in
    AsciiCollab.Types.Bounds
        { min = Coord.minus (Coord.xy margin margin) (cellAt Coord.origin)
        , max = Coord.plus (Coord.xy margin margin) (cellAt (canvasSize window))
        }


{-| The cells to ask the server for: more than `updateViewBounds` wants there to be, so
that it doesn't ask at every step.
-}
requestedBounds : Coord Units.UiPixels -> Model -> AsciiCollab.Types.Bounds AsciiCollab.Types.CellUnit
requestedBounds window model =
    viewCells 2 window model


{-| Asks the server for more of the grid when the view comes within a cell of the edge of
what it has.
-}
updateViewBounds : Coord Units.UiPixels -> Model -> ( Model, List Effect )
updateViewBounds window model =
    case model.state of
        Loaded local ->
            if
                AsciiCollab.Grid.boundsContainsBounds
                    (viewCells 1 window model)
                    (AsciiCollab.LocalGrid.localGrid local).viewBounds
            then
                ( model, [] )

            else
                let
                    bounds =
                        requestedBounds window model
                in
                send (AsciiCollab.Types.ChangeViewBounds bounds)
                    { model
                        | state =
                            Loaded
                                (AsciiCollab.LocalGrid.update
                                    (AsciiCollab.Types.ClientChange (AsciiCollab.Types.ViewBoundsChange bounds []))
                                    local
                                )
                    }

        NotLoaded ->
            ( model, [] )


{-| Shows a place on the grid, with the cursor there.
-}
goTo : Coord Units.UiPixels -> Coord AsciiCollab.Types.AsciiUnit -> Model -> ( Model, List Effect )
goTo window position model =
    updateViewBounds window { model | viewPoint = pointOf position, cursor = setTextCursor position }



-- USERS AND LINKS


{-| Whose writing isn't shown: everyone hidden, except the one the mouse is over in the
list of them.
-}
hiddenUsers : Model -> AsciiCollab.LocalGrid.LocalGrid -> SeqSet AsciiCollab.Types.UserId
hiddenUsers model grid =
    let
        hidden : SeqSet AsciiCollab.Types.UserId
        hidden =
            SeqSet.union grid.hiddenUsers grid.adminHiddenUsers
    in
    case model.hovered of
        HoveringUser userId ->
            SeqSet.remove userId hidden

        HoveringGrid _ ->
            hidden

        HoveringNothing ->
            hidden


{-| Who wrote the character at this place in the window.
-}
authorAt : Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Maybe AsciiCollab.Types.UserId
authorAt window position model =
    case model.state of
        Loaded local ->
            let
                grid : AsciiCollab.LocalGrid.LocalGrid
                grid =
                    AsciiCollab.LocalGrid.localGrid local
            in
            AsciiCollab.Grid.authorAt (characterAt window position model) (hiddenUsers model grid) grid.grid

        NotLoaded ->
            Nothing


{-| The user whose writing is lit up.
-}
highlightedUser : Model -> Maybe AsciiCollab.Types.UserId
highlightedUser model =
    case model.contextMenu of
        Just { userId } ->
            Just userId

        Nothing ->
            case model.hovered of
                HoveringUser userId ->
                    Just userId

                HoveringGrid _ ->
                    Nothing

                HoveringNothing ->
                    Nothing


linkAt : Coord Units.UiPixels -> Coord Units.UiPixels -> Model -> Maybe AsciiCollab.Hyperlink.Hyperlink
linkAt window position model =
    case model.state of
        Loaded local ->
            let
                grid : AsciiCollab.LocalGrid.LocalGrid
                grid =
                    AsciiCollab.LocalGrid.localGrid local

                character : Coord AsciiCollab.Types.AsciiUnit
                character =
                    characterAt window position model

                start : Coord AsciiCollab.Types.AsciiUnit
                start =
                    Coord.minus (Coord.xy 50 0) character
            in
            AsciiCollab.Hyperlink.at character
                { start = start
                , row =
                    AsciiCollab.Grid.textIn
                        (AsciiCollab.Types.Bounds { min = start, max = Coord.plus (Coord.xy 50 0) character })
                        (hiddenUsers model grid)
                        grid.grid
                }

        NotLoaded ->
            Nothing


linkUnderMouse : Coord Units.UiPixels -> Model -> Maybe AsciiCollab.Hyperlink.Hyperlink
linkUnderMouse window model =
    case model.hovered of
        HoveringGrid position ->
            linkAt window position model

        HoveringUser _ ->
            Nothing

        HoveringNothing ->
            Nothing


followLink : Coord Units.UiPixels -> AsciiCollab.Hyperlink.Hyperlink -> Model -> ( Model, OutMsg )
followLink window link model =
    case link.route of
        AsciiCollab.Hyperlink.Coordinate position ->
            goTo window position model |> toOutMsg

        AsciiCollab.Hyperlink.NotifyMe ->
            ( { model | notifyMe = Form { status = Editing, email = "", frequency = Nothing } }, FocusEmail )

        AsciiCollab.Hyperlink.External address ->
            ( model, OpenPage address )


{-| Offers to hide whoever wrote a character, and lights up everything they wrote.
-}
highlightUser :
    App.Event AsciiCollab.Types.UiId
    -> AsciiCollab.Types.UserId
    -> Coord AsciiCollab.Types.AsciiUnit
    -> Model
    -> Model
highlightUser event userId at model =
    { model
        | contextMenu =
            if Maybe.map .userId model.contextMenu == Just userId then
                Nothing

            else
                Just { userId = userId, at = at }
        , highlightedAt = now event model
    }


now : App.Event AsciiCollab.Types.UiId -> Model -> Int
now event model =
    Maybe.map Time.posixToMillis event.time |> Maybe.withDefault model.now



-- THE MOUSE


press_ : App.Event AsciiCollab.Types.UiId -> Coord Units.UiPixels -> Model -> Press
press_ event position model =
    { start = position, startCharacter = characterAt event.size position model, current = position }


{-| The left button went down on the grid, this far from its top left corner.
-}
mouseDown : App.Event AsciiCollab.Types.UiId -> Coord Units.UiPixels -> Model -> Model
mouseDown event position model =
    { model | leftButton = Just (press_ event position model) }


middleMouseDown : App.Event AsciiCollab.Types.UiId -> Coord Units.UiPixels -> Model -> Model
middleMouseDown event position model =
    { model | middleButton = Just (press_ event position model) }


{-| The right button offers to hide whoever wrote the character it is pressed on.
-}
rightMouseDown : App.Event AsciiCollab.Types.UiId -> Coord Units.UiPixels -> Model -> Model
rightMouseDown event position model =
    case authorAt event.size position model of
        Just userId ->
            highlightUser event userId (characterAt event.size position model) model

        Nothing ->
            { model | contextMenu = Nothing }


{-| Let go close to where it was pressed: a click rather than a drag.
-}
isClick : Press -> Bool
isClick press =
    distance press.start press.current < 5


distance : Coord Units.UiPixels -> Coord Units.UiPixels -> Float
distance a b =
    let
        ( dx, dy ) =
            Coord.minus a b |> Coord.toTuple
    in
    sqrt (toFloat (dx * dx + dy * dy))


{-| The mouse moved `by` this much. `over` is the innermost of the app's elements it is over
now, and where on it.
-}
mouseMoved :
    App.Event AsciiCollab.Types.UiId
    -> { over : Maybe ( AsciiCollab.Types.UiId, Coord Units.UiPixels ), by : Coord Units.UiPixels }
    -> Model
    -> ( Model, List Effect )
mouseMoved event { over, by } model =
    let
        moved : Maybe Press -> Maybe Press
        moved =
            Maybe.map (\press -> { press | current = Coord.plus by press.current })

        hovered : Hovered
        hovered =
            case over of
                Just ( AsciiCollab.Types.GridArea, position ) ->
                    HoveringGrid position

                Just ( AsciiCollab.Types.UnhideButton userId, _ ) ->
                    HoveringUser userId

                Just ( AsciiCollab.Types.YouTag, _ ) ->
                    case model.state of
                        Loaded local ->
                            HoveringUser (AsciiCollab.LocalGrid.localGrid local).user

                        NotLoaded ->
                            HoveringNothing

                Just _ ->
                    HoveringNothing

                Nothing ->
                    HoveringNothing

        model2 : Model
        model2 =
            { model
                | leftButton = moved model.leftButton
                , middleButton = moved model.middleButton
                , hovered = hovered
            }
    in
    updateViewBounds
        event.size
        { model2
            | cursor =
                case model2.leftButton of
                    Just press ->
                        if model2.tool == AsciiCollab.Types.SelectTool then
                            cursorSelection press.startCharacter (characterAt event.size press.current model2)

                        else
                            model2.cursor

                    Nothing ->
                        model2.cursor
        }


mouseUp : App.Event AsciiCollab.Types.UiId -> Model -> ( Model, OutMsg )
mouseUp event model =
    case model.leftButton of
        Just press ->
            let
                character : Coord AsciiCollab.Types.AsciiUnit
                character =
                    characterAt event.size press.current model

                released : Model
                released =
                    { model
                        | leftButton = Nothing
                        , viewPoint =
                            if model.middleButton == Nothing then
                                currentViewPoint model

                            else
                                model.viewPoint
                        , cursor =
                            if cursorEnabled model && isClick press then
                                setTextCursor character

                            else
                                model.cursor
                        , contextMenu =
                            if isClick press then
                                Nothing

                            else
                                model.contextMenu
                        , lastLeftUp = Just { at = now event model, position = press.current }
                    }

                isDoubleClick : Bool
                isDoubleClick =
                    case model.lastLeftUp of
                        Just last ->
                            (now event model - last.at < 1000) && (distance last.position press.current < 10)

                        Nothing ->
                            False
            in
            case
                if isClick press && (event.ctrl || isDoubleClick) then
                    linkAt event.size press.current released

                else
                    Nothing
            of
                Just link ->
                    followLink event.size link released

                Nothing ->
                    if isClick press && model.tool == AsciiCollab.Types.HighlightTool then
                        case authorAt event.size press.current released of
                            Just userId ->
                                ( highlightUser event userId character released, NoOutMsg )

                            Nothing ->
                                ( released, NoOutMsg )

                    else
                        ( released, NoOutMsg )

        Nothing ->
            ( model, NoOutMsg )


middleMouseUp : App.Event AsciiCollab.Types.UiId -> Model -> ( Model, OutMsg )
middleMouseUp event model =
    case model.middleButton of
        Just press ->
            let
                released : Model
                released =
                    { model
                        | middleButton = Nothing
                        , viewPoint = currentViewPoint model

                        -- A drag with the left button too goes on from here.
                        , leftButton = Maybe.map (\left -> { left | start = left.current }) model.leftButton
                    }
            in
            case
                if isClick press then
                    linkAt event.size press.current released

                else
                    Nothing
            of
                Just link ->
                    followLink event.size link released

                Nothing ->
                    ( released, NoOutMsg )

        Nothing ->
            ( model, NoOutMsg )


{-| The shape of the mouse cursor over the grid.
-}
mouseCursor : Coord Units.UiPixels -> Model -> Cursor
mouseCursor window model =
    if linkUnderMouse window model /= Nothing then
        Cursor.Pointer

    else if cursorEnabled model then
        Cursor.Text

    else
        Cursor.Arrow


onClick : App.Event AsciiCollab.Types.UiId -> AsciiCollab.Types.UiId -> Model -> ( Model, OutMsg )
onClick event uiId model =
    case uiId of
        AsciiCollab.Types.GridArea ->
            ( model, NoOutMsg )

        AsciiCollab.Types.ZoomButton zoom ->
            updateViewBounds event.size { model | zoom = zoom } |> toOutMsg

        AsciiCollab.Types.ToolButton tool ->
            ( { model | tool = tool }, NoOutMsg )

        AsciiCollab.Types.UndoButton ->
            ( localChange AsciiCollab.Types.LocalUndo model, NoOutMsg )

        AsciiCollab.Types.RedoButton ->
            ( localChange AsciiCollab.Types.LocalRedo model, NoOutMsg )

        AsciiCollab.Types.CopyButton ->
            copy model

        AsciiCollab.Types.CutButton ->
            cut model

        AsciiCollab.Types.YouTag ->
            ( model, NoOutMsg )

        AsciiCollab.Types.UnhideButton userId ->
            ( localChange (AsciiCollab.Types.LocalUnhideUser userId) { model | hovered = HoveringNothing }, NoOutMsg )

        AsciiCollab.Types.HideButton { userId, at } ->
            ( localChange (AsciiCollab.Types.LocalHideUser userId at) { model | contextMenu = Nothing }, NoOutMsg )

        AsciiCollab.Types.NotifyBackdrop ->
            ( { model | notifyMe = NotShown }, FocusGrid [] )

        AsciiCollab.Types.NotifyForm ->
            ( model, NoOutMsg )

        AsciiCollab.Types.EmailInput ->
            ( model, NoOutMsg )

        AsciiCollab.Types.FrequencyButton frequency ->
            ( updateForm (\form -> { form | frequency = Just frequency }) model, NoOutMsg )

        AsciiCollab.Types.SubmitButton ->
            submit model |> toOutMsg

        AsciiCollab.Types.CancelButton ->
            ( { model | notifyMe = NotShown }, FocusGrid [] )



-- EMAIL NOTIFICATIONS


updateForm :
    ({ status : SubmitStatus, email : String, frequency : Maybe AsciiCollab.Types.Frequency }
     -> { status : SubmitStatus, email : String, frequency : Maybe AsciiCollab.Types.Frequency }
    )
    -> Model
    -> Model
updateForm change model =
    case model.notifyMe of
        Form form ->
            { model | notifyMe = Form (change form) }

        NotShown ->
            model

        Confirmed ->
            model

        SubmitFailed ->
            model


{-| There are no sliders to move.
-}
onSlide : App.Event AsciiCollab.Types.UiId -> AsciiCollab.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event AsciiCollab.Types.UiId -> AsciiCollab.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ text model =
    ( updateForm (\form -> { form | email = text }) model, NoOutMsg )


submit : Model -> ( Model, List Effect )
submit model =
    case model.notifyMe of
        Form form ->
            if form.status == SendingToBackend then
                ( model, [] )

            else
                case
                    Maybe.map2
                        (\email frequency -> { email = email, frequency = frequency })
                        (parseEmailAddress (String.trim form.email))
                        form.frequency
                of
                    Just validated ->
                        send
                            (AsciiCollab.Types.NotifyMeSubmitted validated)
                            { model | notifyMe = Form { form | status = SendingToBackend } }

                    Nothing ->
                        ( { model | notifyMe = Form { form | status = EditingWithError } }, [] )

        NotShown ->
            ( model, [] )

        Confirmed ->
            ( model, [] )

        SubmitFailed ->
            ( model, [] )


frequencyToString : AsciiCollab.Types.Frequency -> String
frequencyToString frequency =
    case frequency of
        AsciiCollab.Types.Every3Hours ->
            "Every 3 hours"

        AsciiCollab.Types.Every12Hours ->
            "Every 12 hours"

        AsciiCollab.Types.Daily ->
            "Once a day"

        AsciiCollab.Types.Weekly ->
            "Once a week"

        AsciiCollab.Types.Monthly ->
            "Once a month"



-- THE KEYBOARD


{-| Whether there is a cursor to type at: not with the highlight tool, or behind the form for
email notifications.
-}
cursorEnabled : Model -> Bool
cursorEnabled model =
    (model.tool /= AsciiCollab.Types.HighlightTool) && (model.notifyMe == NotShown)


{-| Keys type on the grid while the app has the focus, unless the form for email
notifications is in front of it.
-}
onKey : String -> App.Event AsciiCollab.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey clipboard event press model =
    if event.hasFocus && model.notifyMe == NotShown then
        if event.ctrl then
            ctrlKey clipboard press.key model

        else if cursorEnabled model then
            ( key event.shift press.key model, NoOutMsg )

        else
            ( model, NoOutMsg )

    else
        ( model, NoOutMsg )


ctrlKey : String -> Keyboard.Key -> Model -> ( Model, OutMsg )
ctrlKey clipboard pressed model =
    case pressed of
        Keyboard.Character "z" ->
            ( localChange AsciiCollab.Types.LocalUndo model, NoOutMsg )

        Keyboard.Character "Z" ->
            ( localChange AsciiCollab.Types.LocalRedo model, NoOutMsg )

        Keyboard.Character "y" ->
            ( localChange AsciiCollab.Types.LocalRedo model, NoOutMsg )

        Keyboard.Character "c" ->
            copy model

        Keyboard.Character "x" ->
            cut model

        Keyboard.Character "v" ->
            ( if cursorEnabled model then
                changeText clipboard model

              else
                model
            , NoOutMsg
            )

        _ ->
            ( model, NoOutMsg )


key : Bool -> Keyboard.Key -> Model -> Model
key shift pressed model =
    let
        moveCursor : Int -> Int -> Model
        moveCursor dx dy =
            { model | cursor = moveTextCursor shift (Coord.xy dx dy) model.cursor }
    in
    case pressed of
        Keyboard.Character text ->
            changeText text model

        Keyboard.Spacebar ->
            changeText " " model

        Keyboard.Enter ->
            { model | cursor = cursorNewLine model.cursor }

        Keyboard.Backspace ->
            let
                back : TextCursor
                back =
                    moveTextCursor False (Coord.xy -1 0) model.cursor
            in
            changeText " " { model | cursor = back } |> (\m -> { m | cursor = back })

        Keyboard.Delete ->
            clearSelection model

        Keyboard.ArrowLeft ->
            moveCursor -1 0

        Keyboard.ArrowRight ->
            moveCursor 1 0

        Keyboard.ArrowUp ->
            moveCursor 0 -1

        Keyboard.ArrowDown ->
            moveCursor 0 1

        _ ->
            model


isLoaded : Model -> Bool
isLoaded model =
    case model.state of
        Loaded _ ->
            True

        NotLoaded ->
            False


selectedText : Model -> String
selectedText model =
    case model.state of
        Loaded local ->
            let
                grid : AsciiCollab.LocalGrid.LocalGrid
                grid =
                    AsciiCollab.LocalGrid.localGrid local
            in
            AsciiCollab.Grid.textIn (cursorBounds model.cursor) (hiddenUsers model grid) grid.grid

        NotLoaded ->
            ""


copy : Model -> ( Model, OutMsg )
copy model =
    if cursorEnabled model && isLoaded model then
        ( model, Copy (selectedText model) )

    else
        ( model, NoOutMsg )


cut : Model -> ( Model, OutMsg )
cut model =
    copy model |> Tuple.mapFirst (\_ -> clearSelection model)


{-| Writes spaces over the selection, and leaves it selected.
-}
clearSelection : Model -> Model
clearSelection model =
    if cursorEnabled model then
        let
            (AsciiCollab.Types.Bounds { min, max }) =
                cursorBounds model.cursor

            ( width, height ) =
                Coord.minus min max |> Coord.plus (Coord.xy 1 1) |> Coord.toTuple
        in
        changeText
            (String.repeat width " " |> List.repeat height |> String.join "\n")
            { model | cursor = setTextCursor min }
            |> (\m -> { m | cursor = model.cursor })

    else
        model


{-| ascii-collab.app takes at most this many characters at once.
-}
maxTextLength : Int
maxTextLength =
    5000


{-| Writes text (typed, or pasted) at the cursor, each line under the one before, and moves the
cursor to its end. After a pause it starts a new undo step first.
-}
changeText : String -> Model -> Model
changeText text model =
    let
        lines : List String
        lines =
            String.left maxTextLength text |> String.replace "\u{000D}" "" |> String.lines

        withUndoPoint : Model
        withUndoPoint =
            if model.now - model.lastUndoPoint > 2000 then
                localChange AsciiCollab.Types.LocalAddUndo { model | lastUndoPoint = model.now }

            else
                model
    in
    if not (isLoaded model) || String.isEmpty text then
        model

    else
        AsciiCollab.Grid.textToChanges model.cursor.position lines
            |> List.foldl
                (\change m -> localChange (AsciiCollab.Types.LocalGridChange change) m)
                { withUndoPoint
                    | cursor =
                        moveTextCursor
                            False
                            (Coord.xy
                                (List.reverse lines |> List.head |> Maybe.withDefault "" |> String.length)
                                (List.length lines - 1)
                            )
                            model.cursor
                }


{-| A change made here: shown at once, and sent with the next tick.
-}
localChange : AsciiCollab.Types.LocalChange -> Model -> Model
localChange change model =
    case model.state of
        Loaded local ->
            { model
                | state = Loaded (AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange change) local)
                , pendingChanges = model.pendingChanges ++ [ change ]
            }

        NotLoaded ->
            model



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen, Layout.EighthScreen ]


view : Ui.LazyCache UiId -> Coord Units.UiPixels -> Bool -> Maybe Time.Posix -> Model -> Ui.Element UiId
view lazyCache window focused time model =
    let
        canvas : Coord Units.UiPixels
        canvas =
            canvasSize window

        ( width, height ) =
            Coord.toTuple canvas
    in
    Ui.el
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (Ui.inFrontClipped canvas
            (case model.state of
                Loaded local ->
                    let
                        grid : AsciiCollab.LocalGrid.LocalGrid
                        grid =
                            AsciiCollab.LocalGrid.localGrid local

                        toolbar : Ui.Element UiId
                        toolbar =
                            toolbarView (width - 16) grid model

                        toolbarTop : Int
                        toolbarTop =
                            height - 8 - Coord.yRaw (Ui.size toolbar)

                        users : Ui.Element UiId
                        users =
                            usersView window grid model
                    in
                    [ ( Coord.origin
                      , Ui.elWithId (UiId.AsciiCollab AsciiCollab.Types.GridArea)
                            { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                            (gridView lazyCache window focused time grid model)
                      )
                    , ( Coord.origin, placeView model )
                    , ( Coord.xy (width - Coord.xRaw (Ui.size users)) 0, users )
                    , centered width toolbarTop toolbar
                    ]
                        ++ (if isOffline model then
                                [ centered width
                                    (toolbarTop - 8 - Coord.yRaw (Ui.size offlineWarning))
                                    offlineWarning
                                ]

                            else
                                []
                           )
                        ++ (case model.contextMenu of
                                Just { userId, at } ->
                                    [ ( characterPosition window (Coord.plus (Coord.xy 1 1) at) model
                                      , contextMenuView (userId == grid.user) userId at
                                      )
                                    ]

                                Nothing ->
                                    []
                           )
                        ++ notifyMeView canvas model

                NotLoaded ->
                    [ ( Coord.origin
                      , Ui.triangles
                            { size = canvas
                            , triangles =
                                Sprite.rectangle
                                    Color.white
                                    { topLeft = Coord.origin, bottomRight = canvas }
                                    Coord.origin
                                    canvas
                            }
                      )
                    , ( Coord.xy 8 8, Ui.colorText Color.black (loadingText model) )
                    ]
            )
        )


loadingText : Model -> String
loadingText model =
    case model.connection of
        Connected ->
            "Loading"

        Connecting ->
            "Loading"

        WaitingForId ->
            "Loading"

        Disconnected { reason } ->
            if reason == "" then
                "Loading"

            else
                "Can't reach ascii-collab.app (" ++ reason ++ "), trying again"

        Outdated version ->
            "ascii-collab has a new version ("
                ++ String.fromInt version
                ++ ", this app knows "
                ++ String.fromInt appVersion
                ++ "). Update Elm OS to keep using it."


centered : Int -> Int -> Ui.Element UiId -> ( Coord Units.UiPixels, Ui.Element UiId )
centered width top element =
    ( Coord.xy ((width - Coord.xRaw (Ui.size element)) // 2) top, element )


{-| Something typed hasn't reached the server in 10 seconds.
-}
isOffline : Model -> Bool
isOffline model =
    case model.unacked of
        oldest :: _ ->
            model.now - oldest.sentAt > 10000

        [] ->
            False


panelStyle : Ui.Style
panelStyle =
    Ui.BorderAndFill { borderWidth = 1, borderColor = Color.outlineColor, fillColor = Color.fillColor }


offlineWarning : Ui.Element UiId
offlineWarning =
    Ui.el
        { pad = Ui.padXY 8 6
        , style = Ui.BorderAndFill { borderWidth = 1, borderColor = Color.errorColor, fillColor = Color.fillColor }
        }
        (Ui.text "Unable to reach server. Your changes will be sent when it answers.")


{-| The place in the middle of the window, which the website has in its address. Written on
the grid like this, it is a link to it.
-}
placeView : Model -> Ui.Element UiId
placeView model =
    let
        { x, y } =
            currentViewPoint model
    in
    Ui.el
        { pad = Ui.padXY 6 2, style = panelStyle }
        (Ui.monoText
            ("x="
                ++ String.fromInt (floor (x / toFloat charWidth))
                ++ "&y="
                ++ String.fromInt (floor (y / toFloat charHeight))
            )
        )


contextMenuView : Bool -> AsciiCollab.Types.UserId -> Coord AsciiCollab.Types.AsciiUnit -> Ui.Element UiId
contextMenuView isYou userId at =
    if isYou then
        Ui.el { pad = Ui.padXY 8 6, style = panelStyle } (Ui.text "You")

    else
        Ui.button
            { id = UiId.AsciiCollab (AsciiCollab.Types.HideButton { userId = userId, at = at }), pad = Ui.padXY 8 6 }
            (Ui.text "Hide user")



-- TOOLBAR


toolbarView : Int -> AsciiCollab.LocalGrid.LocalGrid -> Model -> Ui.Element UiId
toolbarView maxWidth grid model =
    let
        tool : AsciiCollab.Types.Tool -> Ui.Element UiId -> Ui.RadioOption UiId
        tool id icon =
            { id = UiId.AsciiCollab (AsciiCollab.Types.ToolButton id), isSelected = model.tool == id, label = icon }

        action : AsciiCollab.Types.UiId -> Bool -> Sprites.Name -> Ui.Element UiId
        action id isEnabled icon =
            Ui.selectableButton
                { id = UiId.AsciiCollab id, pad = Ui.padXY 7 7 }
                False
                (iconView
                    (Sprite.wholeSprite
                        (if isEnabled then
                            Color.textColor

                         else
                            Color.outlineColor
                        )
                        icon
                        Coord.origin
                    )
                )
    in
    Ui.el
        { pad = Ui.padXY 6 6, style = panelStyle }
        (wrappedRow (maxWidth - 12)
            [ Ui.radioRow (Ui.padXY 7 7)
                (List.map
                    (\zoom ->
                        { id = UiId.AsciiCollab (AsciiCollab.Types.ZoomButton zoom)
                        , isSelected = model.zoom == zoom
                        , label = Ui.center { size = iconSize } (Ui.text (String.fromInt zoom ++ "x"))
                        }
                    )
                    [ 1, 2, 3 ]
                )
            , Ui.radioRow (Ui.padXY 7 7)
                [ tool
                    AsciiCollab.Types.DragTool
                    (iconView (Sprite.wholeSprite Color.textColor Sprites.IconDrag Coord.origin))
                , tool AsciiCollab.Types.SelectTool selectIcon
                , tool AsciiCollab.Types.HighlightTool highlightIcon
                ]
            , Ui.row 2
                [ action AsciiCollab.Types.UndoButton (not (List.isEmpty grid.undoHistory)) Sprites.IconUndo
                , action AsciiCollab.Types.RedoButton (not (List.isEmpty grid.redoHistory)) Sprites.IconRedo
                ]
            , Ui.row 2
                [ action AsciiCollab.Types.CopyButton (cursorEnabled model) Sprites.IconCopy
                , action AsciiCollab.Types.CutButton (cursorEnabled model) Sprites.IconCut
                ]
            ]
        )


{-| A row, going on in another under it where it would be wider than `maxWidth`.
-}
wrappedRow : Int -> List (Ui.Element UiId) -> Ui.Element UiId
wrappedRow maxWidth elements =
    List.foldl
        (\element rows ->
            case rows of
                row :: rest ->
                    if Coord.xRaw (Ui.size (Ui.row 10 (List.reverse (element :: row)))) > maxWidth then
                        [ element ] :: rows

                    else
                        (element :: row) :: rest

                [] ->
                    [ [ element ] ]
        )
        []
        elements
        |> List.reverse
        |> List.map (\row -> Ui.row 10 (List.reverse row))
        |> Ui.column 8


iconSize : Coord Units.UiPixels
iconSize =
    Coord.xy 22 22


iconView : List (Sprite.Triangle Units.UiPixels) -> Ui.Element UiId
iconView triangles =
    Ui.triangles { size = iconSize, triangles = triangles }


iconRectangle : Color -> ( Int, Int ) -> ( Int, Int ) -> List (Sprite.Triangle Units.UiPixels)
iconRectangle color ( x, y ) ( width, height ) =
    Sprite.rectangle color { topLeft = Coord.origin, bottomRight = iconSize } (Coord.xy x y) (Coord.xy width height)


{-| A dashed square.
-}
selectIcon : Ui.Element UiId
selectIcon =
    List.concatMap
        (\at ->
            iconRectangle Color.textColor ( at, 0 ) ( 4, 2 )
                ++ iconRectangle Color.textColor ( at, 20 ) ( 4, 2 )
                ++ iconRectangle Color.textColor ( 0, at ) ( 2, 4 )
                ++ iconRectangle Color.textColor ( 20, at ) ( 2, 4 )
        )
        [ 0, 6, 12, 18 ]
        |> iconView


{-| Writing by three users, in their colours.
-}
highlightIcon : Ui.Element UiId
highlightIcon =
    iconRectangle Color.asciiCollabIconRed ( 0, 2 ) ( 13, 6 )
        ++ iconRectangle Color.asciiCollabIconPurple ( 4, 8 ) ( 14, 6 )
        ++ iconRectangle Color.asciiCollabIconGreen ( 0, 14 ) ( 22, 6 )
        |> iconView



-- USERS


usersView : Coord Units.UiPixels -> AsciiCollab.LocalGrid.LocalGrid -> Model -> Ui.Element UiId
usersView window grid model =
    let
        -- With the highlight tool, whoever wrote what the mouse is over is marked here too.
        active : Maybe AsciiCollab.Types.UserId
        active =
            case model.hovered of
                HoveringGrid position ->
                    if model.tool == AsciiCollab.Types.HighlightTool then
                        authorAt window position model

                    else
                        highlightedUser model

                HoveringUser _ ->
                    highlightedUser model

                HoveringNothing ->
                    highlightedUser model

        hidden : List AsciiCollab.Types.UserId
        hidden =
            SeqSet.diff grid.hiddenUsers grid.adminHiddenUsers |> SeqSet.toList
    in
    Ui.el
        { pad = Ui.padXY 4 4, style = panelStyle }
        (Ui.column 4
            (Ui.elWithId (UiId.AsciiCollab AsciiCollab.Types.YouTag)
                { pad = Ui.padXY 6 3
                , style =
                    if active == Just grid.user then
                        Ui.FillOnly Color.highlightColor

                    else
                        Ui.NoBorderOrFill
                }
                (Ui.row 6 [ colorSquare grid.user, Ui.text "You" ])
                :: (if List.isEmpty hidden then
                        []

                    else
                        Ui.text "Hidden"
                            :: List.map
                                (\userId ->
                                    Ui.selectableButton
                                        { id = UiId.AsciiCollab (AsciiCollab.Types.UnhideButton userId)
                                        , pad = Ui.padXY 6 3
                                        }
                                        (active == Just userId)
                                        (Ui.row 6 [ colorSquare userId, Ui.text "Unhide" ])
                                )
                                hidden
                   )
            )
        )


colorSquare : AsciiCollab.Types.UserId -> Ui.Element UiId
colorSquare userId =
    let
        squareSize : Coord Units.UiPixels
        squareSize =
            Coord.xy 20 20
    in
    Ui.triangles
        { size = squareSize
        , triangles =
            Sprite.rectangle
                (userColor { brightness = 1, lighter = 0 } userId)
                { topLeft = Coord.origin, bottomRight = squareSize }
                Coord.origin
                squareSize
        }



-- THE FORM FOR EMAIL NOTIFICATIONS


notifyMeView : Coord Units.UiPixels -> Model -> List ( Coord Units.UiPixels, Ui.Element UiId )
notifyMeView canvas model =
    let
        width : Quantity Int Units.UiPixels
        width =
            Units.ui (min 420 (Coord.xRaw canvas - 34))

        paragraph : Color -> String -> Ui.Element UiId
        paragraph color text =
            Ui.customTextWrapped
                App.bodySize
                width
                [ { text = text, color = color, font = App.sans, decorations = [], link = Nothing } ]

        button : AsciiCollab.Types.UiId -> String -> Ui.Element UiId
        button id label =
            Ui.button { id = UiId.AsciiCollab id, pad = Ui.padXY 8 4 } (Ui.text label)

        shown : List (Ui.Element UiId) -> List ( Coord Units.UiPixels, Ui.Element UiId )
        shown rows =
            let
                form : Ui.Element UiId
                form =
                    Ui.elWithId (UiId.AsciiCollab AsciiCollab.Types.NotifyForm)
                        { pad = Ui.padXY 16 16, style = panelStyle }
                        (Ui.column 10 rows)

                ( formWidth, formHeight ) =
                    Coord.toTuple (Ui.size form)
            in
            [ ( Coord.origin
              , Ui.elWithId (UiId.AsciiCollab AsciiCollab.Types.NotifyBackdrop)
                    { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                    (Ui.triangles
                        { size = canvas
                        , triangles =
                            Sprite.rectangle
                                Color.asciiCollabShade
                                { topLeft = Coord.origin, bottomRight = canvas }
                                Coord.origin
                                canvas
                        }
                    )
              )
            , ( Coord.xy
                    (max 0 ((Coord.xRaw canvas - formWidth) // 2))
                    (max 0 ((Coord.yRaw canvas - formHeight) // 2))
              , form
              )
            ]
    in
    case model.notifyMe of
        NotShown ->
            []

        Confirmed ->
            shown
                [ paragraph Color.textColor "Email confirmed! You should now receive notifications."
                , button AsciiCollab.Types.CancelButton "Done"
                ]

        SubmitFailed ->
            shown
                [ paragraph Color.textColor "Something went wrong... try again later maybe?"
                , button AsciiCollab.Types.CancelButton "Close"
                ]

        Form form ->
            [ [ Ui.text "Email address"
              , Ui.textInput
                    { id = UiId.AsciiCollab AsciiCollab.Types.EmailInput
                    , style = { font = App.sans, fontSize = App.bodySize, width = width, masked = False }
                    , isValid = form.status /= EditingWithError || parseEmailAddress (String.trim form.email) /= Nothing
                    }
              , paragraph Color.textColor "How often do you want to be shown changes people have made?"
              , Ui.radioColumn (Ui.padXY 8 3)
                    (List.map
                        (\frequency ->
                            { id = UiId.AsciiCollab (AsciiCollab.Types.FrequencyButton frequency)
                            , isSelected = form.frequency == Just frequency
                            , label = Ui.text (frequencyToString frequency)
                            }
                        )
                        [ AsciiCollab.Types.Every3Hours
                        , AsciiCollab.Types.Every12Hours
                        , AsciiCollab.Types.Daily
                        , AsciiCollab.Types.Weekly
                        , AsciiCollab.Types.Monthly
                        ]
                    )
              , Ui.row 12
                    [ button AsciiCollab.Types.SubmitButton
                        (case form.status of
                            Editing ->
                                "Submit"

                            EditingWithError ->
                                "Submit"

                            SendingToBackend ->
                                "Sending..."

                            WaitingOnConfirmation ->
                                "Try again"
                        )
                    , button AsciiCollab.Types.CancelButton "Cancel"
                    ]
              ]
            , case form.status of
                Editing ->
                    []

                EditingWithError ->
                    formError form |> List.map (paragraph Color.errorColor)

                SendingToBackend ->
                    []

                WaitingOnConfirmation ->
                    [ paragraph
                        Color.textColor
                        "A confirmation email has been sent. Click on the link in it to begin getting notifications. If you don't see it, check your spam folder."
                    ]
            ]
                |> List.concat
                |> shown


formError : { a | email : String, frequency : Maybe AsciiCollab.Types.Frequency } -> List String
formError form =
    if String.trim form.email == "" then
        [ "Email missing" ]

    else if parseEmailAddress (String.trim form.email) == Nothing then
        [ "Invalid email" ]

    else if form.frequency == Nothing then
        [ "Choose how often you want emails" ]

    else
        []



-- THE GRID


gridView :
    Ui.LazyCache UiId
    -> Coord Units.UiPixels
    -> Bool
    -> Maybe Time.Posix
    -> AsciiCollab.LocalGrid.LocalGrid
    -> Model
    -> Ui.Element UiId
gridView lazyCache window focused time grid model =
    let
        canvas : Coord Units.UiPixels
        canvas =
            canvasSize window

        layer : List (Sprite.Triangle Units.UiPixels) -> ( Coord Units.UiPixels, Ui.Element UiId )
        layer triangles =
            ( Coord.origin, Ui.triangles { size = canvas, triangles = triangles } )

        hidden : SeqSet AsciiCollab.Types.UserId
        hidden =
            hiddenUsers model grid

        hiddenList : List AsciiCollab.Types.UserId
        hiddenList =
            SeqSet.toList hidden

        style : AsciiCollab.Types.CellStyle
        style =
            { zoom = model.zoom, showColors = model.tool == AsciiCollab.Types.HighlightTool }

        shownCells : List ( Coord Units.UiPixels, AsciiCollab.Types.Cell )
        shownCells =
            AsciiCollab.Grid.cellsIn (viewCells 0 window model) grid.grid
                |> List.map
                    (\( ( x, y ), cell ) ->
                        ( characterPosition
                            window
                            (Coord.xy (x * AsciiCollab.Grid.cellSize) (y * AsciiCollab.Grid.cellSize))
                            model
                        , cell
                        )
                    )
    in
    Ui.inFrontClipped canvas
        (layer
            (Sprite.rectangle Color.white { topLeft = Coord.origin, bottomRight = canvas } Coord.origin canvas
                ++ (if cursorEnabled model then
                        cursorTriangles window focused grid.user model

                    else
                        []
                   )
            )
            :: List.map
                (\( position, cell ) -> ( position, Ui.lazy3 lazyCache cellView style hiddenList cell ))
                shownCells
            ++ (case highlightedUser model of
                    Just userId ->
                        List.filter (\( _, cell ) -> AsciiCollab.Grid.hasChangesBy userId cell) shownCells
                            |> List.map
                                (\( position, cell ) ->
                                    ( position
                                    , cellTriangles
                                        model.zoom
                                        (\author ->
                                            if author == Just userId then
                                                Just { lighter = pulse time userId model }

                                            else
                                                Nothing
                                        )
                                        (AsciiCollab.Grid.flatten hidden cell)
                                    )
                                )

                    Nothing ->
                        []
               )
            ++ (case linkUnderMouse window model of
                    Just link ->
                        [ layer (linkTriangles window hidden grid link model) ]

                    Nothing ->
                        []
               )
        )


{-| 16 by 16 characters. Only the cells that changed since the last frame are made again
(Ui.lazy3).
-}
cellView : AsciiCollab.Types.CellStyle -> List AsciiCollab.Types.UserId -> AsciiCollab.Types.Cell -> Ui.Element UiId
cellView style hidden cell =
    let
        characters : Array ( Maybe AsciiCollab.Types.UserId, AsciiCollab.Types.Ascii )
        characters =
            AsciiCollab.Grid.flatten (SeqSet.fromList hidden) cell
    in
    if style.showColors then
        cellTriangles style.zoom (Maybe.map (\_ -> { lighter = 0 })) characters

    else
        Ui.triangles
            { size = cellPixels style.zoom
            , triangles =
                Array.toIndexedList characters
                    |> List.concatMap
                        (\( index, ( _, ascii ) ) -> characterTriangles style.zoom Color.black index ascii)
            }


cellPixels : Int -> Coord Units.UiPixels
cellPixels zoom =
    Coord.xy (AsciiCollab.Grid.cellSize * charWidth * zoom) (AsciiCollab.Grid.cellSize * charHeight * zoom)


{-| A cell's characters on their authors' colours, those that `highlight` gives something for.
-}
cellTriangles :
    Int
    -> (Maybe AsciiCollab.Types.UserId -> Maybe { lighter : Float })
    -> Array ( Maybe AsciiCollab.Types.UserId, AsciiCollab.Types.Ascii )
    -> Ui.Element UiId
cellTriangles zoom highlight characters =
    let
        size : Coord Units.UiPixels
        size =
            cellPixels zoom

        shown :
            List
                { index : Int
                , ascii : AsciiCollab.Types.Ascii
                , userId : AsciiCollab.Types.UserId
                , lighter : Float
                }
        shown =
            Array.toIndexedList characters
                |> List.filterMap
                    (\( index, ( author, ascii ) ) ->
                        Maybe.map2
                            (\userId { lighter } ->
                                { index = index, ascii = ascii, userId = userId, lighter = lighter }
                            )
                            author
                            (highlight author)
                    )

        -- One rectangle for each run of characters by the same user.
        runs : List { index : Int, length : Int, userId : AsciiCollab.Types.UserId, lighter : Float }
        runs =
            List.foldl
                (\character acc ->
                    let
                        new =
                            { index = character.index
                            , length = 1
                            , userId = character.userId
                            , lighter = character.lighter
                            }
                    in
                    case acc of
                        run :: rest ->
                            if
                                (run.userId == character.userId)
                                    && (run.index + run.length == character.index)
                                    && (modBy AsciiCollab.Grid.cellSize character.index /= 0)
                            then
                                { run | length = run.length + 1 } :: rest

                            else
                                new :: acc

                        [] ->
                            [ new ]
                )
                []
                shown
    in
    Ui.triangles
        { size = size
        , triangles =
            List.concatMap
                (\run ->
                    Sprite.rectangle
                        (userColor { brightness = 1, lighter = run.lighter } run.userId)
                        { topLeft = Coord.origin, bottomRight = size }
                        (indexPosition zoom run.index)
                        (Coord.xy (run.length * charWidth * zoom) (charHeight * zoom))
                )
                runs
                ++ List.concatMap
                    (\character ->
                        if character.ascii == AsciiCollab.Grid.space then
                            []

                        else
                            characterTriangles
                                zoom
                                (userColor { brightness = 0.3, lighter = character.lighter } character.userId)
                                character.index
                                character.ascii
                    )
                    shown
        }


{-| Where a cell's character is in the cell.
-}
indexPosition : Int -> Int -> Coord Units.UiPixels
indexPosition zoom index =
    Coord.xy
        (modBy AsciiCollab.Grid.cellSize index * charWidth * zoom)
        (index // AsciiCollab.Grid.cellSize * charHeight * zoom)


characterTriangles : Int -> Color -> Int -> AsciiCollab.Types.Ascii -> List (Sprite.Triangle Units.UiPixels)
characterTriangles zoom color index ascii =
    zoomedCharacter zoom color (indexPosition zoom index) (AsciiCollab.Grid.toChar ascii)


zoomedCharacter : Int -> Color -> Coord Units.UiPixels -> Char -> List (Sprite.Triangle Units.UiPixels)
zoomedCharacter zoom color position char =
    Sprite.monoChar color Coord.origin char
        |> Sprite.scaleAndMove (toFloat zoom) (Coord.toTuple position |> Tuple.mapBoth toFloat toFloat)


{-| The selection's outline, with the character that typing goes to filled in while the app
has the keyboard focus. Drawn under the text.
-}
cursorTriangles :
    Coord Units.UiPixels
    -> Bool
    -> AsciiCollab.Types.UserId
    -> Model
    -> List (Sprite.Triangle Units.UiPixels)
cursorTriangles window focused userId model =
    let
        (AsciiCollab.Types.Bounds bounds) =
            cursorBounds model.cursor

        topLeft : Coord Units.UiPixels
        topLeft =
            characterPosition window bounds.min model

        ( width, height ) =
            Coord.minus topLeft (characterPosition window (Coord.plus (Coord.xy 1 1) bounds.max) model) |> Coord.toTuple

        thickness : Int
        thickness =
            3 * model.zoom

        rectangle : Coord Units.UiPixels -> Coord Units.UiPixels -> List (Sprite.Triangle Units.UiPixels)
        rectangle =
            Sprite.rectangle
                (userColor { brightness = 1, lighter = 0 } userId)
                { topLeft = Coord.origin, bottomRight = canvasSize window }
    in
    rectangle topLeft (Coord.xy width thickness)
        ++ rectangle (Coord.plus (Coord.xy 0 (height - thickness)) topLeft) (Coord.xy width thickness)
        ++ rectangle topLeft (Coord.xy thickness height)
        ++ rectangle (Coord.plus (Coord.xy (width - thickness) 0) topLeft) (Coord.xy thickness height)
        ++ (if focused then
                rectangle
                    (characterPosition window model.cursor.position model)
                    (Coord.xy (charWidth * model.zoom) (charHeight * model.zoom))

            else
                []
           )


{-| A link in blue, underlined, over how it is drawn otherwise.
-}
linkTriangles :
    Coord Units.UiPixels
    -> SeqSet AsciiCollab.Types.UserId
    -> AsciiCollab.LocalGrid.LocalGrid
    -> AsciiCollab.Hyperlink.Hyperlink
    -> Model
    -> List (Sprite.Triangle Units.UiPixels)
linkTriangles window hidden grid link model =
    let
        position : Coord Units.UiPixels
        position =
            characterPosition window link.position model
    in
    (AsciiCollab.Grid.textIn
        (AsciiCollab.Types.Bounds
            { min = link.position, max = Coord.plus (Coord.xy (link.length - 1) 0) link.position }
        )
        hidden
        grid.grid
        |> String.toList
        |> List.indexedMap
            (\index char ->
                zoomedCharacter model.zoom
                    Color.asciiCollabLinkColor
                    (Coord.plus (Coord.xy (index * charWidth * model.zoom) 0) position)
                    char
            )
        |> List.concat
    )
        ++ Sprite.rectangle
            Color.asciiCollabLinkColor
            { topLeft = Coord.origin, bottomRight = canvasSize window }
            (Coord.plus (Coord.xy 0 (16 * model.zoom)) position)
            (Coord.xy (link.length * charWidth * model.zoom) model.zoom)


{-| How much lighter the writing of the user that is lit up is now: it goes back and forth
every 1.5 seconds, starting a moment after they were picked.
-}
pulse : Maybe Time.Posix -> AsciiCollab.Types.UserId -> Model -> Float
pulse time userId model =
    let
        elapsed : Float
        elapsed =
            Maybe.map Time.posixToMillis time
                |> Maybe.withDefault model.highlightedAt
                |> (\ms -> max 0 (ms - model.highlightedAt - 300))
                |> toFloat
    in
    (cos (elapsed * 2 * pi / 1500) - 1)
        * (if (userLch userId).luminance > 80 then
            10

           else
            -10
          )


{-| ascii-collab's colour for a user (its Shaders.userColor), in CIE LCH.
-}
userLch : AsciiCollab.Types.UserId -> { luminance : Float, chroma : Float, hue : Float }
userLch (AsciiCollab.Types.UserId rawId) =
    let
        n =
            toFloat (rawId + 125)

        fraction v =
            v - toFloat (floor v)
    in
    { luminance = fraction (n * 0.5219) * 20 + 75
    , chroma = fraction (n * 0.4237) * 60
    , hue = degrees (n * 101.93)
    }


{-| A user's colour in sRGB, with `lighter` added to its luminance, times `brightness` (its
text is the colour times 0.3).
-}
userColor : { brightness : Float, lighter : Float } -> AsciiCollab.Types.UserId -> Color
userColor { brightness, lighter } userId =
    let
        { luminance, chroma, hue } =
            userLch userId

        labA =
            cos hue * chroma

        labB =
            sin hue * chroma

        delta =
            6 / 29

        lab2xyz t =
            if t > delta then
                t ^ 3

            else
                3 * delta ^ 2 * (t - 4 / 29)

        startY =
            (luminance + lighter + 16) / 116

        y =
            lab2xyz startY

        x =
            lab2xyz (startY + labA / 500) * 0.95047

        z =
            lab2xyz (startY - labB / 200) * 1.08883

        xyz2rgb r =
            if r <= 0.00304 then
                12.92 * r

            else
                1.055 * r ^ (1 / 2.4) - 0.055

        channel a b c =
            clamp 0 1 (xyz2rgb (a * x + b * y + c * z)) * brightness
    in
    Color.rgb
        (channel 3.2404542 -1.5371385 -0.4985314)
        (channel -0.969266 1.8760108 0.041556)
        (channel 0.0556434 -0.2040259 1.0572252)


{-| Where typing goes and what is selected, as ascii-collab's Cursor.elm has it.

`position` is the character the next one typed goes on, and `size` how far away the
other corner of the selection is (0, 0: one character). Enter goes to `startingColumn`.
-}
type alias TextCursor =
    { position : Coord AsciiCollab.Types.AsciiUnit
    , startingColumn : Int
    , size : Coord AsciiCollab.Types.AsciiUnit
    }


setTextCursor : Coord AsciiCollab.Types.AsciiUnit -> TextCursor
setTextCursor position =
    { position = position, startingColumn = Coord.xRaw position, size = Coord.origin }


{-| The arrow keys: with shift, the other corner of the selection stays.
-}
moveTextCursor : Bool -> Coord AsciiCollab.Types.AsciiUnit -> TextCursor -> TextCursor
moveTextCursor isShiftDown offset cursor =
    { cursor
        | position = Coord.plus offset cursor.position
        , size =
            if isShiftDown then
                Coord.minus offset cursor.size

            else
                Coord.origin
    }


cursorNewLine : TextCursor -> TextCursor
cursorNewLine cursor =
    { cursor
        | position = Coord.xy cursor.startingColumn (Coord.yRaw cursor.position + 1)
        , size = Coord.origin
    }


{-| Everything between two corners, the cursor at the second.
-}
cursorSelection : Coord AsciiCollab.Types.AsciiUnit -> Coord AsciiCollab.Types.AsciiUnit -> TextCursor
cursorSelection start end =
    { position = end
    , startingColumn = min (Coord.xRaw start) (Coord.xRaw end)
    , size = Coord.minus end start
    }


cursorBounds : TextCursor -> AsciiCollab.Types.Bounds AsciiCollab.Types.AsciiUnit
cursorBounds cursor =
    let
        other : Coord AsciiCollab.Types.AsciiUnit
        other =
            Coord.plus cursor.size cursor.position
    in
    AsciiCollab.Types.Bounds
        { min = Coord.componentMin other cursor.position
        , max = Coord.componentMax other cursor.position
        }


{-| Reads an email address the way MartinSStewart/elm-email's EmailAddress.fromString does
(ascii-collab's server gets it in parts), in lower case.
-}
parseEmailAddress : String -> Maybe AsciiCollab.Types.EmailAddress
parseEmailAddress text =
    case String.split "@" (String.toLower text) of
        [ beforeAt, afterAt ] ->
            case ( String.split "+" beforeAt, String.split "." afterAt ) of
                ( localPart :: tags, domain :: tld ) ->
                    if
                        (String.length beforeAt <= 64)
                            && List.all isLocalPart (localPart :: tags)
                            && not (String.isEmpty domain)
                            && String.all (\char -> Char.isAlphaNum char || char == '-') domain
                            && not (List.isEmpty tld)
                            && List.all isTld tld
                    then
                        Just
                            (AsciiCollab.Types.EmailAddress
                                { localPart = localPart, tags = tags, domain = domain, tld = tld }
                            )

                    else
                        Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


{-| Unlike elm-email, not an empty one.
-}
isLocalPart : String -> Bool
isLocalPart part =
    not (String.isEmpty part)
        && (String.trim part == part)
        && not (String.startsWith "." part)
        && not (String.endsWith "." part)
        && not (String.contains ".." part)
        && String.all (\char -> char /= '\\' && char /= '"') part


isTld : String -> Bool
isTld part =
    String.length part >= 2 && String.all (\char -> Char.isAlpha char || char == '-') part
