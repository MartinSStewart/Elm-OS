module AtChat exposing
    ( Connection
    , LoggedInData
    , LoginStep
    , Model
    , OutMsg(..)
    , State
    , formInputStyle
    , gotRandomBytes
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , socketId
    , textInputStyle
    , tick
    , view
    , webSocketClosed
    , webSocketMessage
    , webSocketOpened
    , webSocketsOpen
    , windowSizes
    )

{-| at-chat (<https://at-chat.app>), Martin's chat app, as an Elm OS app: log in with an email
code, read and write in the servers' channels and in direct messages, live.

It speaks Lamdera's WebSocket protocol to at-chat's backend, the way the website's frontend
does, with at-chat's own types and local-state code (elm/src/AtChat, copied from at-chat by a
script and cut down to what this needs). Those types must be the deployed version's
(`appVersion`): when at-chat deploys a newer one, this says to update Elm OS and stops.

-}

import App
import AtChat.ChannelName
import AtChat.CustomEmoji
import AtChat.DmChannel
import AtChat.Effect.Time
import AtChat.EmailAddress
import AtChat.FrontendExtra
import AtChat.GuildName
import AtChat.Id
import AtChat.List.Nonempty
import AtChat.Local
import AtChat.LocalState
import AtChat.Message
import AtChat.MessageArray
import AtChat.PersonName
import AtChat.Protocol
import AtChat.RichText
import AtChat.SetViewing
import AtChat.String.Nonempty
import AtChat.Types
import AtChat.Url
import AtChat.User
import AtChat.UserAgent
import AtChat.UserSession
import AtChat.VisibleMessages
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Effect exposing (Effect)
import Hex
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import SeqDict
import Sprite
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units
import Wire
import WireCodecs


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { connection : Connection

    -- 16 random bytes in hex, from /dev/urandom: who this computer is to the server.
    , clientId : Maybe String
    , -- As the server set it, `name=value`. It is what keeps the login.
      sessionCookie : Maybe String
    , nextSeq : Int
    , -- Sent, but the server hasn't said it got them: sent again after a reconnect.
      unacked : List { seq : Int, data : Bytes }
    , lastSent : Int
    , now : Int
    , state : State
    , email : String
    , code : String
    , name : String
    , draft : String
    , -- In a narrow window only the list or the conversation shows.
      showingSidebar : Bool
    }


type Connection
    = Disconnected { reason : String, retryAt : Int }
    | WaitingForId
    | Connecting
    | Connected
      -- The server runs a newer at-chat than these types: nothing more is sent.
    | Outdated Int


type State
    = CheckingLogin
    | LoginForm LoginStep
    | LoggedIn LoggedInData


type LoginStep
    = EnterEmail (Maybe String)
    | EnterCode AtChat.EmailAddress.EmailAddress (Maybe String)
    | EnterTwoFactorCode (Maybe String)
    | EnterName (Maybe String)


type alias LoggedInData =
    { local : AtChat.Local.Local AtChat.Protocol.LocalMsg AtChat.LocalState.LocalState
    , selected : Maybe AtChat.Id.GuildOrDmId
    }


{-| What the app asks of the OS. Main does what each one says (`atChatApp`).
-}
type OutMsg
    = NoOutMsg
    | Host (List Effect)
    | HostAndScroll (List Effect)
    | ClearDraft (List Effect)


init : Model
init =
    { connection = Disconnected { reason = "", retryAt = 0 }
    , clientId = Nothing
    , sessionCookie = Nothing
    , nextSeq = 1
    , unacked = []
    , lastSent = 0
    , now = 0
    , state = CheckingLogin
    , email = ""
    , code = ""
    , name = ""
    , draft = ""
    , showingSidebar = True
    }


{-| The version of at-chat that elm/src/AtChat's types are: Lamdera's app version, which is
also the number of at-chat's newest Evergreen folder (src/Evergreen/V428).
-}
appVersion : Int
appVersion =
    428


socketId : String
socketId =
    "at-chat"


url : String
url =
    "wss://at-chat.app/_w"


userAgent : AtChat.UserAgent.UserAgent
userAgent =
    { browser = AtChat.UserAgent.UnknownBrowser, device = AtChat.UserAgent.Linux }



-- CONNECTING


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
            , [ Effect.ReadBytes { path = "/dev/urandom", offset = 0, length = 16 } ]
            )


{-| The 16 random bytes asked for in `connect` (the ascii-collab app asks for some the same way:
whichever asked, each app that is waiting takes them).
-}
gotRandomBytes : Maybe String -> Model -> ( Model, List Effect )
gotRandomBytes hex model =
    case model.connection of
        WaitingForId ->
            case hex of
                Just id ->
                    connect { model | clientId = Just id }

                Nothing ->
                    ( { model | connection = Disconnected { reason = "couldn't read /dev/urandom", retryAt = model.now + retryDelay } }
                    , []
                    )

        Disconnected _ ->
            ( model, [] )

        Connecting ->
            ( model, [] )

        Connected ->
            ( model, [] )

        Outdated _ ->
            ( model, [] )


{-| Milliseconds before connecting again.
-}
retryDelay : Int
retryDelay =
    3000


{-| After a restart: the sockets still open. A program before this one may have had the
connection, and the host kept it; otherwise it is gone.
-}
webSocketsOpen : List String -> Model -> ( Model, List Effect )
webSocketsOpen ids model =
    if List.member socketId ids then
        ( model, [] )

    else
        case model.connection of
            Outdated _ ->
                ( model, [] )

            Disconnected _ ->
                ( model, [] )

            WaitingForId ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, [] )

            Connecting ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, [] )

            Connected ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, [] )


webSocketOpened : List ( String, String ) -> Model -> ( Model, OutMsg )
webSocketOpened headers model =
    case model.clientId of
        Just clientId ->
            let
                firstSeq : Int
                firstSeq =
                    List.head model.unacked |> Maybe.map .seq |> Maybe.withDefault model.nextSeq

                announce : Bytes
                announce =
                    Bytes.Encode.encode
                        (Bytes.Encode.sequence
                            [ Bytes.Encode.unsignedInt8 3
                            , hexToBytes clientId
                            , Bytes.Encode.unsignedInt32 Bytes.BE firstSeq
                            ]
                        )

                connected : Model
                connected =
                    { model
                        | connection = Connected
                        , sessionCookie =
                            case sessionCookie headers of
                                Just cookie ->
                                    Just cookie

                                Nothing ->
                                    model.sessionCookie
                    }

                ( sent, effects ) =
                    case model.state of
                        LoggedIn _ ->
                            -- Whatever changed while this was away.
                            send (AtChat.Protocol.ReloadDataRequest AtChat.Protocol.InitialLoadRequested_None) connected

                        CheckingLogin ->
                            send (AtChat.Protocol.CheckLoginRequest AtChat.Protocol.InitialLoadRequested_None) connected

                        LoginForm _ ->
                            ( connected, [] )
            in
            ( sent
            , Host
                (socketSend announce
                    :: List.map (\{ data } -> socketSend data) model.unacked
                    ++ effects
                )
            )

        Nothing ->
            ( model, Host [ Effect.WebSocketClose socketId ] )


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


{-| The session cookie in a `set-cookie` header, as `name=value`.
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
            (\i -> String.slice (i * 2) (i * 2 + 2) hex |> Hex.fromString |> Result.withDefault 0 |> Bytes.Encode.unsignedInt8)
        |> Bytes.Encode.sequence


{-| Every second (the host's Tick): ping, or connect again while the window is open.
-}
tick : Bool -> Time.Posix -> Model -> ( Model, List Effect )
tick isOpen time model =
    let
        model2 : Model
        model2 =
            { model | now = Time.posixToMillis time }
    in
    case model2.connection of
        Connected ->
            if model2.now - model2.lastSent >= 30000 then
                ( { model2 | lastSent = model2.now }
                , [ socketSend (Bytes.Encode.encode (Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 2, Bytes.Encode.unsignedInt8 1 ])) ]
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



-- SENDING AND RECEIVING


socketSend : Bytes -> Effect
socketSend data =
    Effect.WebSocketSend { id = socketId, data = data }


{-| Numbers a ToBackend and sends it, if connected; it is kept until the server says it
arrived, and sent again after a reconnect until then.
-}
send : AtChat.Protocol.ToBackend -> Model -> ( Model, List Effect )
send toBackend model =
    let
        data : Bytes
        data =
            Bytes.Encode.encode
                (Bytes.Encode.sequence
                    [ Bytes.Encode.unsignedInt8 0
                    , Wire.encodeInt appVersion
                    , WireCodecs.encodeAtChatToBackend toBackend
                    ]
                )

        numbered : Model
        numbered =
            { model
                | nextSeq = model.nextSeq + 1
                , unacked = model.unacked ++ [ { seq = model.nextSeq, data = data } ]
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
    = ToFrontend Int Bytes
    | Ack Int
    | OtherMessage


decodeFromServer : Int -> Bytes.Decode.Decoder FromServer
decodeFromServer length =
    Bytes.Decode.unsignedInt8
        |> Bytes.Decode.andThen
            (\tag ->
                case tag of
                    0 ->
                        Wire.decodeInt
                            |> Bytes.Decode.andThen
                                (\version ->
                                    -- What is left, read once the version is known to be ours.
                                    Bytes.Decode.map (ToFrontend version) (Bytes.Decode.bytes (length - 1 - varIntLength version))
                                )

                    4 ->
                        Bytes.Decode.map Ack (Bytes.Decode.unsignedInt32 Bytes.BE)

                    _ ->
                        Bytes.Decode.succeed OtherMessage
            )


{-| How many bytes Wire3 writes an Int as.
-}
varIntLength : Int -> Int
varIntLength n =
    Bytes.width (Bytes.Encode.encode (Wire.encodeInt n))


webSocketMessage : Bytes -> Model -> ( Model, OutMsg )
webSocketMessage data model =
    case Bytes.Decode.decode (decodeFromServer (Bytes.width data)) data of
        Just (ToFrontend version rest) ->
            if version == appVersion then
                case Bytes.Decode.decode WireCodecs.decodeAtChatToFrontend rest of
                    Just toFrontend ->
                        updateFromBackend toFrontend model

                    Nothing ->
                        ( model, Host [ Effect.Log "at-chat: couldn't read a message from the server" ] )

            else
                ( { model | connection = Outdated version }, Host [ Effect.WebSocketClose socketId ] )

        Just (Ack seq) ->
            ( { model | unacked = List.filter (\sent -> sent.seq > seq) model.unacked }, NoOutMsg )

        Just OtherMessage ->
            ( model, NoOutMsg )

        Nothing ->
            ( model, Host [ Effect.Log "at-chat: couldn't read a message from the server" ] )


loggedIn : AtChat.Protocol.LoginData -> Maybe AtChat.Id.GuildOrDmId -> Model -> ( Model, OutMsg )
loggedIn loginData selected model =
    let
        local : AtChat.LocalState.LocalState
        local =
            AtChat.FrontendExtra.loginDataToLocalState AtChat.Effect.Time.utc userAgent loginData

        model2 : Model
        model2 =
            { model | state = LoggedIn { local = AtChat.Local.init local, selected = Nothing }, code = "" }
    in
    case selected of
        Just guildOrDmId ->
            select guildOrDmId model2

        Nothing ->
            ( model2, NoOutMsg )


updateFromBackend : AtChat.Protocol.ToFrontend -> Model -> ( Model, OutMsg )
updateFromBackend toFrontend model =
    case toFrontend of
        AtChat.Protocol.CheckLoginResponse _ result ->
            case result of
                Ok loginData ->
                    loggedIn loginData Nothing model

                Err () ->
                    ( { model | state = LoginForm (EnterEmail Nothing) }, NoOutMsg )

        AtChat.Protocol.LoginWithTokenResponse result ->
            case result of
                AtChat.Protocol.LoginSuccess loginData ->
                    loggedIn loginData Nothing model

                AtChat.Protocol.LoginTokenInvalid _ ->
                    ( { model | state = mapLoginError "That code isn't right." model.state }, NoOutMsg )

                AtChat.Protocol.NeedsTwoFactorToken ->
                    ( { model | state = LoginForm (EnterTwoFactorCode Nothing), code = "" }, NoOutMsg )

                AtChat.Protocol.NeedsAccountSetup ->
                    ( { model | state = LoginForm (EnterName Nothing) }, NoOutMsg )

                AtChat.Protocol.RecoveryPasswordInvalid ->
                    ( { model | state = mapLoginError "That password isn't right." model.state }, NoOutMsg )

                AtChat.Protocol.UserIsDeleted ->
                    ( { model | state = LoginForm (EnterEmail (Just "This account was deleted.")) }, NoOutMsg )

        AtChat.Protocol.GetLoginTokenRateLimited ->
            ( { model | state = LoginForm (EnterEmail (Just "Too many tries. Wait a few minutes and try again.")) }, NoOutMsg )

        AtChat.Protocol.SignupsDisabledResponse ->
            ( { model | state = LoginForm (EnterEmail (Just "at-chat isn't taking new accounts right now.")) }, NoOutMsg )

        AtChat.Protocol.LoggedOutSession ->
            ( { model | state = LoginForm (EnterEmail Nothing) }, NoOutMsg )

        AtChat.Protocol.LocalChangeResponse changeId localChange ->
            case model.state of
                LoggedIn data ->
                    let
                        userId : AtChat.Id.Id AtChat.Id.UserId
                        userId =
                            (AtChat.Local.model data.local).localUser.session.userId
                    in
                    ( { model
                        | state =
                            LoggedIn
                                { data
                                    | local =
                                        AtChat.Local.updateFromBackend
                                            AtChat.FrontendExtra.changeUpdate
                                            (Just changeId)
                                            (AtChat.Protocol.LocalChange userId localChange)
                                            data.local
                                }
                      }
                    , if loadedSelected data.selected localChange then
                        HostAndScroll []

                      else
                        NoOutMsg
                    )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Protocol.ChangeBroadcast localMsg ->
            case model.state of
                LoggedIn data ->
                    ( { model
                        | state =
                            LoggedIn
                                { data
                                    | local = AtChat.Local.updateFromBackend AtChat.FrontendExtra.changeUpdate Nothing localMsg data.local
                                }
                      }
                    , if newMessageIn data.selected localMsg then
                        HostAndScroll []

                      else
                        NoOutMsg
                    )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Protocol.ReloadDataResponse result ->
            case result of
                Ok loginData ->
                    case model.state of
                        LoggedIn data ->
                            loggedIn loginData data.selected model

                        CheckingLogin ->
                            loggedIn loginData Nothing model

                        LoginForm _ ->
                            loggedIn loginData Nothing model

                Err () ->
                    ( { model | state = LoginForm (EnterEmail Nothing) }, NoOutMsg )

        AtChat.Protocol.YouConnected _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.AdminToFrontend _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.TwoFactorAuthenticationToFrontend _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.AiChatToFrontend _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.PeerToPeerDownloadResponse _ _ _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.PeerToPeerSendFileRequest _ _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.LinkDiscordResponse _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.LinkSlackResponse _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.ProfilePictureEditorToFrontend _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.GetPublicGoMatchResponse _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.ExportChannelResponse _ ->
            ( model, NoOutMsg )

        AtChat.Protocol.ImportChannelResponse _ _ ->
            ( model, NoOutMsg )


mapLoginError : String -> State -> State
mapLoginError error state =
    case state of
        LoginForm (EnterEmail _) ->
            LoginForm (EnterEmail (Just error))

        LoginForm (EnterCode email _) ->
            LoginForm (EnterCode email (Just error))

        LoginForm (EnterTwoFactorCode _) ->
            LoginForm (EnterTwoFactorCode (Just error))

        LoginForm (EnterName _) ->
            LoginForm (EnterName (Just error))

        CheckingLogin ->
            state

        LoggedIn _ ->
            state


{-| The server filled in the messages of the conversation that is open: show the newest.
-}
loadedSelected : Maybe AtChat.Id.GuildOrDmId -> AtChat.Protocol.LocalChange -> Bool
loadedSelected selected localChange =
    case localChange of
        AtChat.Protocol.Local_CurrentlyViewing _ (AtChat.SetViewing.ViewChannel data _) ->
            selected == Just (AtChat.Id.GuildOrDmId_Guild data.id)

        AtChat.Protocol.Local_CurrentlyViewing _ (AtChat.SetViewing.ViewDm data _) ->
            selected == Just (AtChat.Id.GuildOrDmId_Dm data.id)

        _ ->
            False


{-| Someone wrote in the conversation that is open.
-}
newMessageIn : Maybe AtChat.Id.GuildOrDmId -> AtChat.Protocol.LocalMsg -> Bool
newMessageIn selected localMsg =
    case localMsg of
        AtChat.Protocol.ServerChange (AtChat.Protocol.Server_SendMessage data) ->
            selected == Just data.guildOrDmId && isMainThread data.threadRoute

        AtChat.Protocol.LocalChange _ (AtChat.Protocol.Local_SendMessage _ _ guildOrDmId _ threadRoute _ _) ->
            selected == Just guildOrDmId && isMainThread threadRoute

        _ ->
            False


isMainThread : AtChat.Message.ThreadRouteWithRepliedTo -> Bool
isMainThread threadRoute =
    case threadRoute of
        AtChat.Message.NoThreadWithRepliedTo _ ->
            True

        AtChat.Message.ViewThreadWithRepliedTo _ _ ->
            False


{-| A change made here: shown at once, and sent. The server's answer replaces it.
-}
changeLocally : Time.Posix -> AtChat.Protocol.LocalChange -> LoggedInData -> Model -> ( Model, List Effect )
changeLocally time change data model =
    let
        userId : AtChat.Id.Id AtChat.Id.UserId
        userId =
            (AtChat.Local.model data.local).localUser.session.userId

        ( changeId, local2 ) =
            AtChat.Local.update AtChat.FrontendExtra.changeUpdate time (AtChat.Protocol.LocalChange userId change) data.local
    in
    send
        (AtChat.Protocol.LocalModelChangeRequest changeId change)
        { model | state = LoggedIn { data | local = local2 } }


{-| Opens a channel or a direct message: the server sends its newest messages.
-}
select : AtChat.Id.GuildOrDmId -> Model -> ( Model, OutMsg )
select guildOrDmId model =
    case model.state of
        LoggedIn data ->
            let
                local : AtChat.LocalState.LocalState
                local =
                    AtChat.Local.model data.local

                lastViewed : AtChat.UserSession.PreviouslyLastViewedMessage AtChat.Id.ChannelMessageId
                lastViewed =
                    AtChat.LocalState.previouslyLastViewedMessage (AtChat.Id.GuildOrDmId guildOrDmId) local

                viewing : AtChat.SetViewing.SetViewing
                viewing =
                    case guildOrDmId of
                        AtChat.Id.GuildOrDmId_Guild id ->
                            AtChat.SetViewing.ViewChannel
                                { id = id, channelHeaderTab = Nothing, previouslyLastViewedMessage = lastViewed }
                                AtChat.UserSession.EmptyPlaceholder

                        AtChat.Id.GuildOrDmId_Dm id ->
                            AtChat.SetViewing.ViewDm
                                { id = id, channelHeaderTab = Nothing, previouslyLastViewedMessage = lastViewed }
                                AtChat.UserSession.EmptyPlaceholder

                ( model2, effects ) =
                    changeLocally
                        (Time.millisToPosix model.now)
                        (AtChat.Protocol.Local_CurrentlyViewing { markMessagesAsViewed = True } viewing)
                        { data | selected = Just guildOrDmId }
                        { model | showingSidebar = False }
            in
            ( model2, HostAndScroll effects )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


sendDraft : App.Event -> Model -> ( Model, OutMsg )
sendDraft event model =
    case model.state of
        LoggedIn data ->
            case Maybe.map2 Tuple.pair data.selected (AtChat.String.Nonempty.fromString (String.trim model.draft)) of
                Just ( guildOrDmId, text ) ->
                    let
                        time : Time.Posix
                        time =
                            Maybe.withDefault (Time.millisToPosix model.now) event.time

                        ( model2, effects ) =
                            changeLocally
                                time
                                (AtChat.Protocol.Local_SendMessage
                                    time
                                    AtChat.Effect.Time.utc
                                    guildOrDmId
                                    text
                                    (AtChat.Message.NoThreadWithRepliedTo AtChat.Message.NoReply)
                                    SeqDict.empty
                                    []
                                )
                                data
                                { model | draft = "" }
                    in
                    ( model2, ClearDraft effects )

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


loadOlder : Model -> ( Model, OutMsg )
loadOlder model =
    case model.state of
        LoggedIn data ->
            case Maybe.andThen (\selected -> Maybe.map (Tuple.pair selected) (conversation selected (AtChat.Local.model data.local))) data.selected of
                Just ( guildOrDmId, { visibleMessages } ) ->
                    if AtChat.Id.toInt visibleMessages.oldest > 0 && not visibleMessages.loadingMessages then
                        changeLocally
                            (Time.millisToPosix model.now)
                            (AtChat.Protocol.Local_LoadChannelMessages
                                guildOrDmId
                                (AtChat.VisibleMessages.PageBefore visibleMessages.oldest)
                                AtChat.UserSession.EmptyPlaceholder
                            )
                            data
                            model
                            |> Tuple.mapSecond Host

                    else
                        ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| The login form's button, or Enter in its box.
-}
submit : Model -> ( Model, OutMsg )
submit model =
    case model.state of
        LoginForm (EnterEmail _) ->
            case AtChat.EmailAddress.fromString (String.trim model.email) of
                Just email ->
                    send (AtChat.Protocol.GetLoginTokenRequest email) { model | state = LoginForm (EnterCode email Nothing), code = "" }
                        |> Tuple.mapSecond Host

                Nothing ->
                    ( { model | state = LoginForm (EnterEmail (Just "That isn't an email address.")) }, NoOutMsg )

        LoginForm (EnterCode _ _) ->
            sendCode AtChat.Protocol.LoginWithTokenRequest model

        LoginForm (EnterTwoFactorCode _) ->
            sendCode AtChat.Protocol.LoginWithTwoFactorRequest model

        LoginForm (EnterName _) ->
            case AtChat.PersonName.fromString (String.trim model.name) of
                Ok name ->
                    send (AtChat.Protocol.FinishUserCreationRequest AtChat.Protocol.InitialLoadRequested_None name userAgent) model
                        |> Tuple.mapSecond Host

                Err error ->
                    ( { model | state = LoginForm (EnterName (Just error)) }, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoggedIn _ ->
            ( model, NoOutMsg )


sendCode : (AtChat.Protocol.InitialLoadRequest -> Int -> AtChat.UserAgent.UserAgent -> AtChat.Protocol.ToBackend) -> Model -> ( Model, OutMsg )
sendCode toBackend model =
    case String.toInt (String.filter Char.isDigit model.code) of
        Just code ->
            send (toBackend AtChat.Protocol.InitialLoadRequested_None code userAgent) model |> Tuple.mapSecond Host

        Nothing ->
            ( { model | state = mapLoginError "The code is the number in the email." model.state }, NoOutMsg )



-- EVENTS (see App.Handlers)


onAppOpen : App.Event -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    case model.connection of
        Disconnected _ ->
            connect model |> Tuple.mapSecond Host

        WaitingForId ->
            ( model, NoOutMsg )

        Connecting ->
            ( model, NoOutMsg )

        Connected ->
            ( model, NoOutMsg )

        Outdated _ ->
            ( model, NoOutMsg )


onAppClose : App.Event -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


onClick : App.Event -> AtChat.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id model =
    case id of
        AtChat.Types.SubmitButton ->
            submit model

        AtChat.Types.StartOverButton ->
            ( { model | state = LoginForm (EnterEmail Nothing), code = "" }, NoOutMsg )

        AtChat.Types.ChannelButton guildId channelId ->
            select (AtChat.Id.GuildOrDmId_Guild { guildId = AtChat.Id.fromInt guildId, channelId = AtChat.Id.fromInt channelId }) model

        AtChat.Types.DmButton otherUserId ->
            select (AtChat.Id.GuildOrDmId_Dm { otherUserId = AtChat.Id.fromInt otherUserId }) model

        AtChat.Types.BackButton ->
            ( { model | showingSidebar = True }, NoOutMsg )

        AtChat.Types.OlderMessagesButton ->
            loadOlder model

        AtChat.Types.SendButton ->
            sendDraft event model

        AtChat.Types.EmailInput ->
            ( model, NoOutMsg )

        AtChat.Types.CodeInput ->
            ( model, NoOutMsg )

        AtChat.Types.NameInput ->
            ( model, NoOutMsg )

        AtChat.Types.MessageInput ->
            ( model, NoOutMsg )

        AtChat.Types.SidebarViewport ->
            ( model, NoOutMsg )

        AtChat.Types.MessagesViewport ->
            ( model, NoOutMsg )

        AtChat.Types.MessageLink ->
            ( model, NoOutMsg )


{-| Enter sends what is in the focused box. With `NoOutMsg` a key goes on to the text box.
-}
onKey : App.Event -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if press.key == Keyboard.Enter && not event.shift then
        if event.uiState.focus == Just (UiId.AtChat AtChat.Types.MessageInput) then
            sendDraft event model

        else if
            List.member
                event.uiState.focus
                [ Just (UiId.AtChat AtChat.Types.EmailInput)
                , Just (UiId.AtChat AtChat.Types.CodeInput)
                , Just (UiId.AtChat AtChat.Types.NameInput)
                ]
        then
            submit model

        else
            ( model, NoOutMsg )

    else if press.key == Keyboard.Escape && not model.showingSidebar then
        ( { model | showingSidebar = True }, NoOutMsg )

    else
        ( model, NoOutMsg )


onSlide : App.Event -> AtChat.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event -> AtChat.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    case id of
        AtChat.Types.EmailInput ->
            ( { model | email = text }, NoOutMsg )

        AtChat.Types.CodeInput ->
            ( { model | code = text }, NoOutMsg )

        AtChat.Types.NameInput ->
            ( { model | name = text }, NoOutMsg )

        AtChat.Types.MessageInput ->
            ( { model | draft = text }, NoOutMsg )

        AtChat.Types.SubmitButton ->
            ( model, NoOutMsg )

        AtChat.Types.StartOverButton ->
            ( model, NoOutMsg )

        AtChat.Types.ChannelButton _ _ ->
            ( model, NoOutMsg )

        AtChat.Types.DmButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.BackButton ->
            ( model, NoOutMsg )

        AtChat.Types.OlderMessagesButton ->
            ( model, NoOutMsg )

        AtChat.Types.SendButton ->
            ( model, NoOutMsg )

        AtChat.Types.SidebarViewport ->
            ( model, NoOutMsg )

        AtChat.Types.MessagesViewport ->
            ( model, NoOutMsg )

        AtChat.Types.MessageLink ->
            ( model, NoOutMsg )



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen ]


windowPadding : Int
windowPadding =
    4


gap : Int
gap =
    6


sidebarWidth : Int
sidebarWidth =
    200


{-| Narrower than this, the list and the conversation take turns.
-}
twoColumnsWidth : Int
twoColumnsWidth =
    560


{-| The login form's boxes (Main reads it to select text with the mouse).
-}
formInputStyle : TextInput.Style
formInputStyle =
    { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = Units.ui 260, masked = False }


{-| The box messages are written in, as wide as the conversation.
-}
textInputStyle : Coord Units.UiPixels -> TextInput.Style
textInputStyle windowSize =
    { font = Sprite.Sans Sprite.Regular
    , fontSize = Sprite.Small
    , width = Units.ui (max 60 (conversationWidth windowSize - sendButtonWidth - gap))
    , masked = False
    }


sendButtonWidth : Int
sendButtonWidth =
    48


innerWidth : Coord Units.UiPixels -> Int
innerWidth windowSize =
    Coord.xRaw windowSize - 2 * windowPadding


innerHeight : Coord Units.UiPixels -> Int
innerHeight windowSize =
    Coord.yRaw windowSize - 2 * windowPadding


conversationWidth : Coord Units.UiPixels -> Int
conversationWidth windowSize =
    if innerWidth windowSize >= twoColumnsWidth then
        innerWidth windowSize - sidebarWidth - gap

    else
        innerWidth windowSize


view : Coord Units.UiPixels -> Maybe Int -> Model -> Ui.Element UiId
view windowSize utcOffsetMinutes model =
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.windowBorderAndFill }
        ((case model.connection of
            Outdated version ->
                outdatedView windowSize version

            _ ->
                case model.state of
                    CheckingLogin ->
                        Ui.column gap [ heading "at-chat", connectionStatus model ]

                    LoginForm step ->
                        loginView windowSize step model

                    LoggedIn data ->
                        loggedInView windowSize (zone utcOffsetMinutes) data model
         )
            |> Ui.fixed2
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


zone : Maybe Int -> AtChat.Effect.Time.Zone
zone utcOffsetMinutes =
    AtChat.Effect.Time.Zone (Maybe.withDefault 0 utcOffsetMinutes) []


heading : String -> Ui.Element id
heading title =
    Ui.customText Sprite.Small [ segment Color.textColor (Sprite.Sans Sprite.Bold) title ]


segment : Color -> Sprite.Font -> String -> Sprite.Segment
segment color font text =
    { text = text, color = color, font = font, decorations = [], link = Nothing }


wrapped : Int -> Color -> String -> Ui.Element id
wrapped width color text =
    Ui.customTextWrapped Sprite.Small (Units.ui width) [ segment color (Sprite.Sans Sprite.Regular) text ]


outdatedView : Coord Units.UiPixels -> Int -> Ui.Element UiId
outdatedView windowSize version =
    Ui.column
        gap
        [ heading "at-chat"
        , wrapped
            (innerWidth windowSize)
            Color.textColor
            ("at-chat has a new version ("
                ++ String.fromInt version
                ++ ", this app knows "
                ++ String.fromInt appVersion
                ++ "). Update Elm OS to keep using it."
            )
        ]


connectionStatus : Model -> Ui.Element id
connectionStatus model =
    case model.connection of
        Connected ->
            Ui.colorText Color.dimTextColor "Loading..."

        Connecting ->
            Ui.colorText Color.dimTextColor "Connecting..."

        WaitingForId ->
            Ui.colorText Color.dimTextColor "Connecting..."

        Disconnected { reason } ->
            Ui.colorText
                Color.errorColor
                (if reason == "" then
                    "Not connected"

                 else
                    "Not connected: " ++ reason
                )

        Outdated _ ->
            Ui.empty


loginView : Coord Units.UiPixels -> LoginStep -> Model -> Ui.Element UiId
loginView windowSize step model =
    let
        width : Int
        width =
            innerWidth windowSize

        form : String -> AtChat.Types.UiId -> String -> Maybe String -> List (Ui.Element UiId)
        form explanation inputId buttonLabel error =
            [ wrapped width Color.textColor explanation
            , Ui.row
                gap
                [ Ui.textInput { id = UiId.AtChat inputId, style = formInputStyle, isValid = True }
                , Ui.button { id = UiId.AtChat AtChat.Types.SubmitButton, pad = Ui.padXY 6 0 } (Ui.text buttonLabel)
                ]
            , case error of
                Just text ->
                    wrapped width Color.errorColor text

                Nothing ->
                    Ui.empty
            ]

        startOver : Ui.Element UiId
        startOver =
            Ui.button { id = UiId.AtChat AtChat.Types.StartOverButton, pad = Ui.padXY 6 0 } (Ui.text "Use another email")
    in
    Ui.column
        gap
        (heading "at-chat"
            :: (case step of
                    EnterEmail error ->
                        form "Log in with your email address: at-chat sends you a code." AtChat.Types.EmailInput "Send code" error

                    EnterCode email error ->
                        form
                            ("Type the code at-chat sent to " ++ AtChat.EmailAddress.toString email ++ ".")
                            AtChat.Types.CodeInput
                            "Log in"
                            error
                            ++ [ startOver ]

                    EnterTwoFactorCode error ->
                        form "Type the code from your authenticator app." AtChat.Types.CodeInput "Log in" error ++ [ startOver ]

                    EnterName error ->
                        form "This is a new account. What should people call you?" AtChat.Types.NameInput "Create account" error
               )
            ++ [ case model.connection of
                    Connected ->
                        Ui.empty

                    _ ->
                        connectionStatus model
               ]
        )


loggedInView : Coord Units.UiPixels -> AtChat.Effect.Time.Zone -> LoggedInData -> Model -> Ui.Element UiId
loggedInView windowSize timeZone data model =
    let
        local : AtChat.LocalState.LocalState
        local =
            AtChat.Local.model data.local
    in
    if innerWidth windowSize >= twoColumnsWidth then
        Ui.row
            gap
            [ sidebarView windowSize sidebarWidth data.selected local
            , conversationView windowSize timeZone False data local model
            ]

    else if model.showingSidebar || data.selected == Nothing then
        sidebarView windowSize (innerWidth windowSize) data.selected local

    else
        conversationView windowSize timeZone True data local model


{-| The servers with their channels, then the direct messages.
-}
sidebarView : Coord Units.UiPixels -> Int -> Maybe AtChat.Id.GuildOrDmId -> AtChat.LocalState.LocalState -> Ui.Element UiId
sidebarView windowSize width selected local =
    let
        item : AtChat.Types.UiId -> Bool -> Bool -> String -> Ui.Element UiId
        item id isSelected bold label =
            let
                font : Sprite.Font
                font =
                    if bold then
                        Sprite.Sans Sprite.Bold

                    else
                        Sprite.Sans Sprite.Regular
            in
            Ui.customText Sprite.Small [ segment Color.textColor font (Sprite.ellipsis Sprite.Small font (Units.ui (width - 12)) label) ]
                |> Ui.left (Units.ui (width - 12))
                |> Ui.customButton
                    { id = UiId.AtChat id
                    , pad = Ui.padXY 6 2
                    , inFront = []
                    , style =
                        if isSelected then
                            Ui.FillOnly Color.historySelectedRowColor

                        else
                            Ui.NoBorderOrFill
                    , borderAndFillFocus = Ui.BorderOnly { borderWidth = 2, borderColor = Color.highlightColor }
                    }

        isUnread : AtChat.Id.GuildOrDmId -> AtChat.MessageArray.MessageArray AtChat.Id.ChannelMessageId userId channelId -> Bool
        isUnread guildOrDmId messages =
            case SeqDict.get (AtChat.Id.GuildOrDmId guildOrDmId) local.localUser.user.lastViewedMessage of
                Just lastViewed ->
                    AtChat.MessageArray.length messages - 1 > AtChat.Id.toInt lastViewed

                Nothing ->
                    AtChat.MessageArray.length messages > 0

        guilds : List (Ui.Element UiId)
        guilds =
            SeqDict.toList local.guilds
                |> List.concatMap
                    (\( guildId, guild ) ->
                        Ui.el { pad = Ui.padXY 0 4, style = Ui.NoBorderOrFill } (Ui.colorText Color.dimTextColor (AtChat.GuildName.toString guild.name))
                            :: List.map
                                (\( channelId, channel ) ->
                                    let
                                        guildOrDmId : AtChat.Id.GuildOrDmId
                                        guildOrDmId =
                                            AtChat.Id.GuildOrDmId_Guild { guildId = guildId, channelId = channelId }
                                    in
                                    item
                                        (AtChat.Types.ChannelButton (AtChat.Id.toInt guildId) (AtChat.Id.toInt channelId))
                                        (selected == Just guildOrDmId)
                                        (isUnread guildOrDmId channel.messages)
                                        ("# " ++ AtChat.ChannelName.toString channel.name)
                                )
                                (SeqDict.toList guild.channels |> List.filter (\( _, channel ) -> channel.isArchived == Nothing))
                    )

        dms : List (Ui.Element UiId)
        dms =
            case SeqDict.toList local.dmChannels of
                [] ->
                    []

                list ->
                    Ui.el { pad = Ui.padXY 0 4, style = Ui.NoBorderOrFill } (Ui.colorText Color.dimTextColor "Direct messages")
                        :: List.map
                            (\( otherUserId, dmChannel ) ->
                                let
                                    guildOrDmId : AtChat.Id.GuildOrDmId
                                    guildOrDmId =
                                        AtChat.Id.GuildOrDmId_Dm { otherUserId = otherUserId }
                                in
                                item
                                    (AtChat.Types.DmButton (AtChat.Id.toInt otherUserId))
                                    (selected == Just guildOrDmId)
                                    (isUnread guildOrDmId dmChannel.messages)
                                    (userName local otherUserId)
                            )
                            list
    in
    Ui.column 0 (guilds ++ dms)
        |> Ui.left (Units.ui width)
        |> Ui.viewport { id = UiId.AtChat AtChat.Types.SidebarViewport, viewportHeight = Units.ui (innerHeight windowSize) }


userName : AtChat.LocalState.LocalState -> AtChat.Id.Id AtChat.Id.UserId -> String
userName local userId =
    case SeqDict.get userId (AtChat.User.allUsers local.localUser) of
        Just user ->
            AtChat.PersonName.toString user.name

        Nothing ->
            "Someone"


type alias Conversation =
    { name : String
    , messages : AtChat.MessageArray.MessageArray AtChat.Id.ChannelMessageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
    , visibleMessages : AtChat.VisibleMessages.VisibleMessages AtChat.Id.ChannelMessageId
    }


conversation : AtChat.Id.GuildOrDmId -> AtChat.LocalState.LocalState -> Maybe Conversation
conversation guildOrDmId local =
    case guildOrDmId of
        AtChat.Id.GuildOrDmId_Guild { guildId, channelId } ->
            SeqDict.get guildId local.guilds
                |> Maybe.andThen (\guild -> SeqDict.get channelId guild.channels)
                |> Maybe.map
                    (\channel ->
                        { name = "# " ++ AtChat.ChannelName.toString channel.name
                        , messages = channel.messages
                        , visibleMessages = channel.visibleMessages
                        }
                    )

        AtChat.Id.GuildOrDmId_Dm { otherUserId } ->
            Just
                (case SeqDict.get otherUserId local.dmChannels of
                    Just dmChannel ->
                        { name = userName local otherUserId, messages = dmChannel.messages, visibleMessages = dmChannel.visibleMessages }

                    Nothing ->
                        { name = userName local otherUserId
                        , messages = AtChat.DmChannel.frontendInit.messages
                        , visibleMessages = AtChat.DmChannel.frontendInit.visibleMessages
                        }
                )


conversationView :
    Coord Units.UiPixels
    -> AtChat.Effect.Time.Zone
    -> Bool
    -> LoggedInData
    -> AtChat.LocalState.LocalState
    -> Model
    -> Ui.Element UiId
conversationView windowSize timeZone showBack data local model =
    let
        width : Int
        width =
            conversationWidth windowSize

        header : Ui.Element UiId
        header =
            Ui.row
                gap
                ((if showBack then
                    [ Ui.button { id = UiId.AtChat AtChat.Types.BackButton, pad = Ui.padXY 6 0 } (Ui.text "Back") ]

                  else
                    []
                 )
                    ++ [ heading
                            (case Maybe.andThen (\selected -> conversation selected local) data.selected of
                                Just { name } ->
                                    name

                                Nothing ->
                                    "at-chat"
                            )
                       , case model.connection of
                            Connected ->
                                Ui.empty

                            _ ->
                                connectionStatus model
                       ]
                )

        input : Ui.Element UiId
        input =
            Ui.row
                gap
                [ Ui.textInput { id = UiId.AtChat AtChat.Types.MessageInput, style = textInputStyle windowSize, isValid = True }
                , Ui.button { id = UiId.AtChat AtChat.Types.SendButton, pad = Ui.padXY 6 0 } (Ui.text "Send")
                ]

        messagesHeight : Int
        messagesHeight =
            innerHeight windowSize - Coord.yRaw (Ui.size header) - Coord.yRaw (Ui.size input) - 2 * gap
    in
    case Maybe.andThen (\selected -> conversation selected local) data.selected of
        Just conversation2 ->
            Ui.column
                gap
                [ header
                , messagesView width timeZone local conversation2
                    |> Ui.left (Units.ui width)
                    |> Ui.viewport { id = UiId.AtChat AtChat.Types.MessagesViewport, viewportHeight = Units.ui messagesHeight }
                , input
                ]

        Nothing ->
            Ui.column gap [ header, Ui.colorText Color.dimTextColor "Pick a channel or a person." ]


messagesView : Int -> AtChat.Effect.Time.Zone -> AtChat.LocalState.LocalState -> Conversation -> Ui.Element UiId
messagesView width timeZone local conversation2 =
    let
        loaded : List ( AtChat.Id.Id AtChat.Id.ChannelMessageId, AtChat.Message.Message AtChat.Id.ChannelMessageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId) )
        loaded =
            AtChat.MessageArray.toList conversation2.messages

        older : List (Ui.Element UiId)
        older =
            if conversation2.visibleMessages.loadingMessages then
                [ Ui.colorText Color.dimTextColor "Loading..." ]

            else if AtChat.Id.toInt conversation2.visibleMessages.oldest > 0 then
                [ Ui.button { id = UiId.AtChat AtChat.Types.OlderMessagesButton, pad = Ui.padXY 6 0 } (Ui.text "Older messages") ]

            else
                []
    in
    Ui.column
        gap
        (older
            ++ (if List.isEmpty loaded && not conversation2.visibleMessages.loadingMessages then
                    [ Ui.colorText Color.dimTextColor "No messages yet." ]

                else
                    List.filterMap (\( _, message ) -> messageView width timeZone local message) loaded
               )
        )


messageView :
    Int
    -> AtChat.Effect.Time.Zone
    -> AtChat.LocalState.LocalState
    -> AtChat.Message.Message AtChat.Id.ChannelMessageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
    -> Maybe (Ui.Element UiId)
messageView width timeZone local message =
    let
        byLine : AtChat.Id.Id AtChat.Id.UserId -> Time.Posix -> Ui.Element UiId
        byLine userId time =
            Ui.customText
                Sprite.Small
                [ segment Color.textColor (Sprite.Sans Sprite.Bold) (userName local userId)
                , segment Color.dimTextColor (Sprite.Sans Sprite.Regular) ("  " ++ timeToString timeZone time)
                ]

        note : String -> Ui.Element UiId
        note text =
            Ui.customTextWrapped Sprite.Small (Units.ui width) [ segment Color.dimTextColor (Sprite.Sans Sprite.Italic) text ]
    in
    case message of
        AtChat.Message.UserTextMessage data ->
            Ui.column
                0
                [ byLine data.createdBy data.createdAt
                , Ui.customTextWrapped
                    Sprite.Small
                    (Units.ui width)
                    (richTextSegments timeZone local plain (AtChat.List.Nonempty.toList data.content.content)
                        ++ (case data.editedAt of
                                Just _ ->
                                    [ segment Color.dimTextColor (Sprite.Sans Sprite.Regular) " (edited)" ]

                                Nothing ->
                                    []
                           )
                    )
                    |> Ui.links (UiId.AtChat AtChat.Types.MessageLink)
                ]
                |> Just

        AtChat.Message.EncryptedUserTextMessage data ->
            Ui.column 0 [ byLine data.createdBy data.createdAt, note "An encrypted message (this app can't read those)" ] |> Just

        AtChat.Message.UserJoinedMessage _ userId _ _ ->
            note (userName local userId ++ " joined") |> Just

        AtChat.Message.DeletedMessage _ ->
            note "A deleted message" |> Just

        AtChat.Message.CallStarted data ->
            note (userName local data.startedBy ++ " started a call") |> Just

        AtChat.Message.GameStarted _ ->
            note "A game (this app can't show those)" |> Just


timeToString : AtChat.Effect.Time.Zone -> Time.Posix -> String
timeToString timeZone time =
    String.fromInt (AtChat.Effect.Time.toDay timeZone time)
        ++ " "
        ++ monthName (AtChat.Effect.Time.toMonth timeZone time)
        ++ " "
        ++ String.padLeft 2 '0' (String.fromInt (AtChat.Effect.Time.toHour timeZone time))
        ++ ":"
        ++ String.padLeft 2 '0' (String.fromInt (AtChat.Effect.Time.toMinute timeZone time))


monthName : Time.Month -> String
monthName month =
    case month of
        Time.Jan ->
            "Jan"

        Time.Feb ->
            "Feb"

        Time.Mar ->
            "Mar"

        Time.Apr ->
            "Apr"

        Time.May ->
            "May"

        Time.Jun ->
            "Jun"

        Time.Jul ->
            "Jul"

        Time.Aug ->
            "Aug"

        Time.Sep ->
            "Sep"

        Time.Oct ->
            "Oct"

        Time.Nov ->
            "Nov"

        Time.Dec ->
            "Dec"


{-| How the text around a piece of rich text looks.
-}
type alias TextStyle =
    { bold : Bool, italic : Bool, decorations : List Sprite.Decoration, color : Color }


plain : TextStyle
plain =
    { bold = False, italic = False, decorations = [], color = Color.textColor }


styleFont : TextStyle -> Sprite.Font
styleFont style =
    case ( style.bold, style.italic ) of
        ( True, True ) ->
            Sprite.Sans Sprite.BoldItalic

        ( True, False ) ->
            Sprite.Sans Sprite.Bold

        ( False, True ) ->
            Sprite.Sans Sprite.Italic

        ( False, False ) ->
            Sprite.Sans Sprite.Regular


styled : TextStyle -> String -> Sprite.Segment
styled style text =
    { text = text, color = style.color, font = styleFont style, decorations = style.decorations, link = Nothing }


{-| at-chat's rich text as text segments: bold, italic, code, links and mentions look like on
the website; spoilers are shown dimmed, block quotes and bullets with their markers.
-}
richTextSegments :
    AtChat.Effect.Time.Zone
    -> AtChat.LocalState.LocalState
    -> TextStyle
    -> List (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
    -> List Sprite.Segment
richTextSegments timeZone local style list =
    let
        inner : TextStyle -> AtChat.List.Nonempty.Nonempty (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)) -> List Sprite.Segment
        inner style2 nonempty =
            richTextSegments timeZone local style2 (AtChat.List.Nonempty.toList nonempty)

        lineBreak : AtChat.RichText.HasLeadingLineBreak -> List Sprite.Segment
        lineBreak hasLeadingLineBreak =
            case hasLeadingLineBreak of
                AtChat.RichText.HasLeadingLineBreak ->
                    [ styled style "\n" ]

                AtChat.RichText.NoLeadingLineBreak ->
                    []
    in
    List.concatMap
        (\richText ->
            case richText of
                AtChat.RichText.NormalText char rest ->
                    [ styled style (String.cons char rest) ]

                AtChat.RichText.UserMention userId ->
                    [ styled { style | color = Color.linkColor, bold = True } ("@" ++ userName local userId) ]

                AtChat.RichText.ChannelMention channelId _ ->
                    [ styled { style | color = Color.linkColor } ("#" ++ channelName local channelId) ]

                AtChat.RichText.Bold a ->
                    inner { style | bold = True } a

                AtChat.RichText.Italic a ->
                    inner { style | italic = True } a

                AtChat.RichText.Underline a ->
                    inner { style | decorations = Sprite.Underline :: style.decorations } a

                AtChat.RichText.Strikethrough a ->
                    inner { style | decorations = Sprite.Strikethrough :: style.decorations } a

                AtChat.RichText.Spoiler a ->
                    inner { style | color = Color.dimTextColor } a

                AtChat.RichText.BlockQuote hasLeadingLineBreak a ->
                    lineBreak hasLeadingLineBreak
                        ++ styled { style | color = Color.dimTextColor } "| "
                        :: richTextSegments timeZone local { style | color = Color.dimTextColor } a

                AtChat.RichText.Heading _ hasLeadingLineBreak a ->
                    lineBreak hasLeadingLineBreak ++ inner { style | bold = True } a

                AtChat.RichText.Hyperlink address ->
                    [ link (AtChat.Url.toString address) (AtChat.Url.toString address) ]

                AtChat.RichText.MarkdownLink label address ->
                    [ link (AtChat.String.Nonempty.toString label) (AtChat.Url.toString address) ]

                AtChat.RichText.InlineCode char rest ->
                    [ { text = String.cons char rest, color = style.color, font = Sprite.Mono, decorations = [], link = Nothing } ]

                AtChat.RichText.CodeBlock _ code ->
                    [ { text = "\n" ++ code ++ "\n", color = style.color, font = Sprite.Mono, decorations = [], link = Nothing } ]

                AtChat.RichText.AttachedFile _ ->
                    [ styled { style | color = Color.dimTextColor } "[attached file]" ]

                AtChat.RichText.EscapedChar escaped ->
                    [ styled style (AtChat.RichText.escapedCharToString escaped) ]

                AtChat.RichText.Sticker _ ->
                    [ styled { style | color = Color.dimTextColor } "[sticker]" ]

                AtChat.RichText.CustomEmoji id ->
                    [ styled { style | color = Color.dimTextColor } (AtChat.CustomEmoji.idToString id) ]

                AtChat.RichText.BulletPoint hasLeadingLineBreak items ->
                    lineBreak hasLeadingLineBreak
                        ++ (AtChat.List.Nonempty.toList items
                                |> List.indexedMap
                                    (\index item ->
                                        (if index == 0 then
                                            styled style "• "

                                         else
                                            styled style "\n• "
                                        )
                                            :: richTextSegments timeZone local style item
                                    )
                                |> List.concat
                           )

                AtChat.RichText.Timestamp time ->
                    [ styled style (AtChat.RichText.dateAndTimeToString timeZone time) ]
        )
        list


link : String -> String -> Sprite.Segment
link label address =
    { text = label, color = Color.linkColor, font = Sprite.Sans Sprite.Regular, decorations = [ Sprite.Underline ], link = Just address }


channelName : AtChat.LocalState.LocalState -> AtChat.Id.Id AtChat.Id.ChannelId -> String
channelName local channelId =
    SeqDict.values local.guilds
        |> List.filterMap (\guild -> SeqDict.get channelId guild.channels)
        |> List.head
        |> Maybe.map (\channel -> AtChat.ChannelName.toString channel.name)
        |> Maybe.withDefault "channel"
