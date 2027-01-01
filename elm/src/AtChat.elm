module AtChat exposing
    ( Actions
    , Attachment
    , CallPeers
    , CallVideoId
    , CallVideoSource
    , Composer
    , Connection
    , Content
    , ConversationId
    , Decrypted
    , Edit
    , LoggedInData
    , LoginStep
    , Mention
    , MicrophoneState
    , Model
    , OutMsg(..)
    , PictureState(..)
    , Request(..)
    , Scroll(..)
    , State
    , UploadState
    , audio
    , callClosed
    , callPacket
    , callSocketId
    , documentPreview
    , documentSegments
    , filePicked
    , formInputStyle
    , gotPicture
    , gotPictureResponse
    , gotRandomBytes
    , gotShieldedFile
    , gotUploadResponse
    , init
    , inputSegments
    , isInCall
    , messagesScrolled
    , microphoneFailed
    , microphoneSound
    , microphoneUsed
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , openLink
    , picturePixels
    , privateKeyInputStyle
    , searchInputStyle
    , sidebarWidthFor
    , socketId
    , textBoxState
    , tick
    , videoFiles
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

import AesGcm
import App
import Array
import Assets.Drawings
import AtChat.Call
import AtChat.ChannelName
import AtChat.CustomEmoji
import AtChat.DmChannel
import AtChat.Effect.Lamdera
import AtChat.Effect.Time
import AtChat.EmailAddress
import AtChat.Emoji
import AtChat.Encryption
import AtChat.FileName
import AtChat.FileStatus
import AtChat.FrontendExtra
import AtChat.GuildName
import AtChat.Id
import AtChat.Local
import AtChat.LocalState
import AtChat.MembersAndOwner
import AtChat.Message
import AtChat.MessageArray
import AtChat.MuteSettings
import AtChat.PersonName
import AtChat.Protocol
import AtChat.RichText
import AtChat.Serialize
import AtChat.SetViewing
import AtChat.Sticker
import AtChat.Thread
import AtChat.Types
import AtChat.Url
import AtChat.User
import AtChat.UserAgent
import AtChat.UserSession
import AtChat.VisibleMessages
import AtChat.X25519
import Audio exposing (Audio)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Drawing
import Effect exposing (Effect)
import Hex
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import LiveVideo exposing (LiveVideo)
import Microphone exposing (Microphone)
import Nonempty exposing (Nonempty(..))
import NonemptyDict
import NonemptySet exposing (NonemptySet)
import NonemptyString exposing (NonemptyString)
import OneOrGreater
import Opus
import Opus.Encoder
import Quantity
import Scrollbar
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Sha256
import Sprite
import TextInput
import TextInputMultiline
import Time
import Ui
import UiId exposing (UiId)
import Units
import VideoFile exposing (VideoFile)
import WebViewer.Picture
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
    , -- In a narrow window only the list or the conversation shows.
      showingSidebar : Bool
    , -- When the server was last told this user is typing.
      lastTypingSent : Int
    , -- What the list of servers, channels and people is narrowed down to.
      search : String
    , -- End-to-end encrypted direct messages: the private key as typed, and once it is this
      -- account's, the key itself (base64, as the website shows it). Kept unencrypted, like the
      -- Email app's password.
      privateKeyDraft : String
    , privateKey : Maybe String
    , privateKeyError : Maybe String
    , -- The AES key of each encrypted conversation, by the other person (HKDF of the X25519
      -- shared secret), so the key agreement runs once.
      dmKeys : SeqDict Int Bytes
    , -- Encrypted messages decrypted, by the other person and the whole encrypted message;
      -- Nothing for one that doesn't decrypt. By less than that, the server could have a message
      -- of one conversation shown in another.
      decrypted : SeqDict Int Decrypted
    , -- Counts the messages this app encrypted: each gets its own IV from it.
      ivCounter : Int
    , -- The attached pictures of the conversation that is open, and the servers' icons, by
      -- their addresses.
      pictures : SeqDict String { number : Int, state : PictureState, key : Maybe Bytes }
    , pictureCounter : Int
    , -- Counts the files sent: each upload's number, which its answer comes back with.
      uploadCounter : Int
    , -- The call joined: its room's socket is open, or opening.
      call : Maybe AtChat.Call.CallId
    , -- What the server calls this connection (YouConnected): a call's room asks for it.
      lamderaId : Maybe String
    , -- The sound of the call: each person's Opus decoder, by who sent it ("<userId> <clientId>"),
      -- and when what they said so far stops playing.
      callVoices : SeqDict String { decoder : Opus.Decoder, playsUntil : Int }
    , -- What was heard lately, 20 ms a piece, each from when it plays.
      callSound : List { startAt : Int, source : Audio.Source }
    , -- The cameras and screens the others in the call send.
      callVideos : SeqDict CallVideoId LiveVideo
    , -- Counts them: each gets a LiveVideo.number of its own.
      callVideoCounter : Int
    , -- The one shown big, by that number.
      bigCallVideo : Maybe Int
    , microphone : MicrophoneState
    }


{-| What a video in the call shows, and whose it is ("<userId> <clientId>").
-}
type alias CallVideoId =
    { sender : String, source : CallVideoSource }


type CallVideoSource
    = Camera
    | Screen


type MicrophoneState
    = -- Or why it can't be on.
      MicrophoneOff (Maybe String)
      -- What it is called, once the host has said, and how many packets were sent since it is on.
    | MicrophoneOn { name : Maybe String, input : Microphone, encoder : Opus.Encoder.Encoder, sent : Int }


type PictureState
    = PictureLoading
    | PictureLoaded WebViewer.Picture.Stored
    | PictureFailed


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

    -- The thread open in `selected`: the message it hangs off.
    , thread : Maybe (AtChat.Id.Id AtChat.Id.ChannelMessageId)
    , -- What is being written in each conversation, kept while another one is looked at.
      composers : SeqDict ConversationId Composer
    , -- The message whose Delete button was pressed once: pressing it again deletes it.
      confirmingDelete : Maybe Int
    , -- The message jumped to from the reply above another, by its number.
      highlighted : Maybe Int
    , -- The messages whose spoilers were pressed, by their numbers.
      revealed : SeqSet Int
    , -- Whether the conversation was scrolled up last time it was scrolled, and how many
      -- messages came in below since.
      scrolledUp : Bool
    , newBelow : Int
    , -- The name being typed after @ or #, whose matches show above the box.
      mention : Maybe Mention
    , -- Who is in each call going on, by the call.
      calls : SeqDict AtChat.Call.CallId CallPeers
    }


{-| A channel or a direct message, or one of their threads.
-}
type alias ConversationId =
    ( AtChat.Id.GuildOrDmId, Maybe (AtChat.Id.Id AtChat.Id.ChannelMessageId) )


{-| What is being written in one conversation.
-}
type alias Composer =
    { -- The text in the message box.
      draft : String
    , -- The number of the message it replies to.
      replyTo : Maybe Int
    , -- The message being edited where it is in the list, apart from the box below.
      editing : Maybe Edit
    , -- The files that go with the next message, by their number in it: the message's text
      -- has [!1] where the first one is.
      attachments : SeqDict Int Attachment
    }


type alias Edit =
    { number : Int, text : String }


{-| A name being typed after @ (a person) or # (a channel).
-}
type alias Mention =
    { -- The box it is typed in.
      box : AtChat.Types.UiId
    , -- Where the @ or # is in its text.
      at : Int
    , trigger : Char
    , -- What follows it, up to the cursor.
      query : String
    , -- Which match the arrow keys are at.
      chosen : Int
    }


type alias CallPeers =
    SeqDict ( AtChat.Id.Id AtChat.Id.UserId, AtChat.Effect.Lamdera.ClientId ) AtChat.Call.RemoteCallData


{-| A file picked to go with a message. In an encrypted direct message it is sent encrypted with
a key of its own, `key`, which goes inside the encrypted message.
-}
type alias Attachment =
    { name : String
    , mimeType : String
    , size : Int
    , imageSize : Maybe ( Int, Int )
    , key : Maybe Bytes
    , upload : Int
    , state : UploadState
    }


type UploadState
    = Encrypting
    | Uploading
    | Uploaded AtChat.FileStatus.FileHash
    | UploadFailed String


{-| What a message being sent is: a new one, maybe replying to another, or a new text for
one that was sent.
-}
type Writing
    = NewOne (Maybe Int)
    | Edited Int


{-| What the app asks of the OS. Main does what each one says (`atChatApp`).
-}
type OutMsg
    = NoOutMsg
    | Do Actions


type alias Actions =
    { effects : List Effect
    , requests : List Request
    , scroll : Scroll
    , -- Puts these in these text boxes (see `textBoxState`).
      setText : List ( AtChat.Types.UiId, TextInput.State )
    , -- The text box that gets the focus, if the app has it or nothing does.
      focus : Maybe AtChat.Types.UiId
    , openLink : Maybe String
    , -- Goes to the clipboard.
      copy : Maybe String
    }


{-| Fetching and decoding the attached pictures, which Main does like for the Bluesky app.
-}
type Request
    = FetchPicture Int String
    | -- The key is an encrypted file's: the worker decrypts it first.
      DecodePicture Int (Maybe Bytes) (LargeData Bytes)
      -- The file picker, to pick a file to send.
    | PickFile
      -- A file to encrypt with AES-256-GCM in a worker (Workers.ShieldFile), by its upload's number.
    | ShieldFile Int { key : Bytes, iv : Bytes } (LargeData Bytes)
      -- A POST of a file to the server, by its upload's number.
    | Upload Int { url : String, headers : List ( String, String ), body : LargeData Bytes }


{-| How the conversation's viewport moves after a change. The model before the change is
there for Main to see how tall the conversation was.
-}
type Scroll
    = NoScroll
    | ScrollToBottom
      -- New messages came in: stay at the bottom if it was there, else stay put.
    | FollowNewMessages Model
      -- Older messages came in above: keep what is in view where it is.
    | KeepNewestInPlace Model
      -- This many UI pixels further down, or up if less than 0.
    | ScrollBy Int
      -- So that this many UI pixels of the messages are above the view: a jump to a message.
    | ScrollTo Int
      -- As little as it takes to show the messages between these, in a view this tall.
    | ScrollToShow { top : Int, bottom : Int, height : Int }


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
    , showingSidebar = True
    , lastTypingSent = 0
    , search = ""
    , privateKeyDraft = ""
    , privateKey = Nothing
    , privateKeyError = Nothing
    , dmKeys = SeqDict.empty
    , decrypted = SeqDict.empty
    , ivCounter = 0
    , pictures = SeqDict.empty
    , pictureCounter = 0
    , uploadCounter = 0
    , call = Nothing
    , lamderaId = Nothing
    , callVoices = SeqDict.empty
    , callSound = []
    , callVideos = SeqDict.empty
    , callVideoCounter = 0
    , bigCallVideo = Nothing
    , microphone = MicrophoneOff Nothing
    }


{-| The version of at-chat that elm/src/AtChat's types are: Lamdera's app version, which is
also the number of at-chat's newest Evergreen folder (src/Evergreen/V428). `make same-messages`
checks that they are.
-}
appVersion : Int
appVersion =
    428


socketId : Effect.SocketId
socketId =
    Effect.SocketId "at-chat"


serverUrl : String
serverUrl =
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
                    , url = serverUrl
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
                    ( { model
                        | connection =
                            Disconnected
                                { reason = "couldn't read /dev/urandom", retryAt = model.now + retryDelay }
                      }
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
webSocketsOpen : List Effect.SocketId -> Model -> ( Model, List Effect )
webSocketsOpen ids modelBefore =
    let
        ( model, effects ) =
            if List.member callSocketId ids then
                ( modelBefore, [] )

            else
                callClosed modelBefore
    in
    if List.member socketId ids then
        ( model, effects )

    else
        case model.connection of
            Outdated _ ->
                -- This may be the Elm OS that knows the newer one.
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, effects )

            Disconnected _ ->
                ( model, effects )

            WaitingForId ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, effects )

            Connecting ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, effects )

            Connected ->
                ( { model | connection = Disconnected { reason = "", retryAt = 0 } }, effects )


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
            , host
                (socketSend announce
                    :: List.map (\{ data } -> socketSend data) model.unacked
                    ++ effects
                )
            )

        Nothing ->
            ( model, host [ Effect.WebSocketClose socketId ] )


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
            -- To the server, whoever isn't connected has left the call too.
            endCall { model | connection = Disconnected { reason = reason, retryAt = model.now + retryDelay } }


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
            (\i ->
                String.slice (i * 2) (i * 2 + 2) hex
                    |> Hex.fromString
                    |> Result.withDefault 0
                    |> Bytes.Encode.unsignedInt8
            )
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
                    , WireCodecs.encodeInt appVersion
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
                        WireCodecs.decodeInt
                            |> Bytes.Decode.andThen
                                (\version ->
                                    -- What is left, read once the version is known to be ours.
                                    Bytes.Decode.map
                                        (ToFrontend version)
                                        (Bytes.Decode.bytes (length - 1 - varIntLength version))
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
    Bytes.width (Bytes.Encode.encode (WireCodecs.encodeInt n))


host : List Effect -> OutMsg
host effects =
    Do { noActions | effects = effects }


noActions : Actions
noActions =
    { effects = []
    , requests = []
    , scroll = NoScroll
    , setText = []
    , focus = Nothing
    , openLink = Nothing
    , copy = Nothing
    }


{-| `host`, and this box of the login form is emptied and focused.
-}
emptyInput : AtChat.Types.UiId -> List Effect -> OutMsg
emptyInput id effects =
    Do { noActions | effects = effects, setText = [ ( id, textAtEnd "" ) ], focus = Just id }


{-| The text with the cursor after it.
-}
textAtEnd : String -> TextInput.State
textAtEnd text =
    { cursorPosition = String.length text, cursorSize = 0, text = text }


{-| What a text box of this app holds after `setText`, at this window size.
-}
textBoxState : Coord Units.UiPixels -> Model -> AtChat.Types.UiId -> TextInput.State -> Ui.ElementState
textBoxState windowSize model id state =
    let
        rich :
            (Coord Units.UiPixels -> AtChat.LocalState.LocalState -> String -> Ui.RichTextInput UiId)
            -> Ui.ElementState
        rich input =
            case model.state of
                LoggedIn data ->
                    Ui.richTextInputState (input windowSize (AtChat.Local.model data.local) state.text) state

                CheckingLogin ->
                    oneLine

                LoginForm _ ->
                    oneLine

        oneLine : Ui.ElementState
        oneLine =
            let
                empty : TextInput.Model
                empty =
                    TextInput.init
            in
            Ui.TextInputState { empty | current = state }
    in
    if id == AtChat.Types.MessageInput then
        rich (messageInput "")

    else if id == AtChat.Types.EditInput then
        rich editInput

    else
        oneLine


{-| `host`, and the conversation moves as `scroll` says.
-}
hostAndScroll : Scroll -> List Effect -> OutMsg
hostAndScroll scroll effects =
    Do { noActions | effects = effects, scroll = scroll }


webSocketMessage : Bytes -> Model -> ( Model, OutMsg )
webSocketMessage data model =
    case Bytes.Decode.decode (decodeFromServer (Bytes.width data)) data of
        Just (ToFrontend version rest) ->
            if version == appVersion then
                case Bytes.Decode.decode WireCodecs.decodeAtChatToFrontend rest of
                    Just toFrontend ->
                        updateFromBackend toFrontend model |> withE2ee |> withPictures

                    Nothing ->
                        ( model, host [ Effect.Log "at-chat: couldn't read a message from the server" ] )

            else
                endCall { model | connection = Outdated version }
                    |> Tuple.mapSecond (\effects -> host (Effect.WebSocketClose socketId :: effects))

        Just (Ack seq) ->
            ( { model | unacked = List.filter (\sent -> sent.seq > seq) model.unacked }, NoOutMsg )

        Just OtherMessage ->
            ( model, NoOutMsg )

        Nothing ->
            ( model, host [ Effect.Log "at-chat: couldn't read a message from the server" ] )


loggedIn : AtChat.Protocol.LoginData -> Maybe AtChat.Id.GuildOrDmId -> Model -> ( Model, OutMsg )
loggedIn loginData selected model =
    let
        local : AtChat.LocalState.LocalState
        local =
            AtChat.FrontendExtra.loginDataToLocalState AtChat.Effect.Time.utc userAgent loginData

        model2 : Model
        model2 =
            { model
                | state =
                    LoggedIn
                        { local = AtChat.Local.init local
                        , selected = Nothing
                        , thread = Nothing
                        , composers = SeqDict.empty
                        , confirmingDelete = Nothing
                        , highlighted = Nothing
                        , revealed = SeqSet.empty
                        , scrolledUp = False
                        , newBelow = 0
                        , mention = Nothing
                        , calls = SeqDict.map (\_ peers -> NonemptyDict.toSeqDict peers) loginData.voiceChatPeers
                        }
                , code = ""
            }
    in
    case selected of
        Just guildOrDmId ->
            select guildOrDmId Nothing model2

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
                    ( { model | state = LoginForm (EnterTwoFactorCode Nothing), code = "" }
                    , emptyInput AtChat.Types.CodeInput []
                    )

                AtChat.Protocol.NeedsAccountSetup ->
                    ( { model | state = LoginForm (EnterName Nothing), name = "" }
                    , emptyInput AtChat.Types.NameInput []
                    )

                AtChat.Protocol.RecoveryPasswordInvalid ->
                    ( { model | state = mapLoginError "That password isn't right." model.state }, NoOutMsg )

                AtChat.Protocol.UserIsDeleted ->
                    ( { model | state = LoginForm (EnterEmail (Just "This account was deleted.")) }, NoOutMsg )

        AtChat.Protocol.GetLoginTokenRateLimited ->
            ( { model | state = LoginForm (EnterEmail (Just "Too many tries. Wait a few minutes and try again.")) }
            , NoOutMsg
            )

        AtChat.Protocol.SignupsDisabledResponse ->
            ( { model | state = LoginForm (EnterEmail (Just "at-chat isn't taking new accounts right now.")) }
            , NoOutMsg
            )

        AtChat.Protocol.LoggedOutSession ->
            endCall { model | state = LoginForm (EnterEmail Nothing) } |> Tuple.mapSecond host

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
                    , hostAndScroll (scrollAfterResponse model localChange) []
                    )
                        |> andThen (encryptOldMessages localChange)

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
                                    | local =
                                        AtChat.Local.updateFromBackend
                                            AtChat.FrontendExtra.changeUpdate
                                            Nothing
                                            localMsg
                                            data.local
                                    , calls = callsAfter localMsg data.calls
                                }
                        , callVideos = callVideosAfter localMsg model.callVideos
                      }
                    , hostAndScroll (FollowNewMessages model) []
                    )
                        |> andThen (callJoined localMsg)

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Protocol.ReloadDataResponse result ->
            case result of
                Ok loginData ->
                    case model.state of
                        LoggedIn before ->
                            loggedIn loginData Nothing model
                                |> Tuple.mapFirst
                                    (mapLoggedIn (\reloaded -> { reloaded | composers = before.composers }))
                                |> andThen
                                    (\model2 ->
                                        case before.selected of
                                            Just selected ->
                                                select selected before.thread model2

                                            Nothing ->
                                                ( model2, NoOutMsg )
                                    )

                        CheckingLogin ->
                            loggedIn loginData Nothing model

                        LoginForm _ ->
                            loggedIn loginData Nothing model

                Err () ->
                    ( { model | state = LoginForm (EnterEmail Nothing) }, NoOutMsg )

        AtChat.Protocol.YouConnected (AtChat.Effect.Lamdera.ClientId lamderaId) ->
            ( { model | lamderaId = Just lamderaId }, NoOutMsg )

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


{-| What the server's answer to a change made here does to the conversation's place: the
newest messages of one just opened show at the bottom, an older page keeps what was in view.
-}
scrollAfterResponse : Model -> AtChat.Protocol.LocalChange -> Scroll
scrollAfterResponse before localChange =
    case localChange of
        AtChat.Protocol.Local_CurrentlyViewing _ _ ->
            ScrollToBottom

        AtChat.Protocol.Local_LoadChannelMessages _ _ _ ->
            KeepNewestInPlace before

        AtChat.Protocol.Local_LoadThreadMessages _ _ _ _ ->
            KeepNewestInPlace before

        _ ->
            FollowNewMessages before


andThen : (Model -> ( Model, OutMsg )) -> ( Model, OutMsg ) -> ( Model, OutMsg )
andThen next ( model, first ) =
    let
        ( model2, second ) =
            next model
    in
    ( model2, combine first second )


{-| Both, the second's scroll and focus winning.
-}
combine : OutMsg -> OutMsg -> OutMsg
combine first second =
    case ( first, second ) of
        ( NoOutMsg, _ ) ->
            second

        ( _, NoOutMsg ) ->
            first

        ( Do a, Do b ) ->
            Do
                { effects = a.effects ++ b.effects
                , requests = a.requests ++ b.requests
                , scroll =
                    case b.scroll of
                        NoScroll ->
                            a.scroll

                        _ ->
                            b.scroll
                , setText = a.setText ++ b.setText
                , focus = Maybe.withDefault a.focus (Maybe.map Just b.focus)
                , openLink = Maybe.withDefault a.openLink (Maybe.map Just b.openLink)
                , copy = Maybe.withDefault a.copy (Maybe.map Just b.copy)
                }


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


{-| A change made here: shown at once, and sent. The server's answer replaces it.
-}
changeLocally : Time.Posix -> AtChat.Protocol.LocalChange -> LoggedInData -> Model -> ( Model, List Effect )
changeLocally time change data model =
    let
        userId : AtChat.Id.Id AtChat.Id.UserId
        userId =
            (AtChat.Local.model data.local).localUser.session.userId

        ( changeId, local2 ) =
            AtChat.Local.update
                AtChat.FrontendExtra.changeUpdate
                time
                (AtChat.Protocol.LocalChange userId change)
                data.local
    in
    send
        (AtChat.Protocol.LocalModelChangeRequest changeId change)
        { model | state = LoggedIn { data | local = local2 } }



-- CALLS


{-| The socket of the call joined. Joining a call is opening it: the server then tells everyone.
-}
callSocketId : Effect.SocketId
callSocketId =
    Effect.SocketId "at-chat-call"


{-| A conversation's call: a channel's, or a direct message's.
-}
callOf : AtChat.Id.GuildOrDmId -> AtChat.Call.CallId
callOf guildOrDmId =
    case guildOrDmId of
        AtChat.Id.GuildOrDmId_Guild id ->
            AtChat.Call.GuildRoomId id

        AtChat.Id.GuildOrDmId_Dm id ->
            AtChat.Call.DmRoomId id


{-| The address of a call's room. A direct message's room is named by both people, so that it is
the same at both ends.
-}
callUrl : AtChat.Id.Id AtChat.Id.UserId -> String -> AtChat.Call.CallId -> String
callUrl userId lamderaId callId =
    let
        room : String
        room =
            case callId of
                AtChat.Call.DmRoomId { otherUserId } ->
                    String.fromInt (min (AtChat.Id.toInt userId) (AtChat.Id.toInt otherUserId))
                        ++ "-"
                        ++ String.fromInt (max (AtChat.Id.toInt userId) (AtChat.Id.toInt otherUserId))

                AtChat.Call.GuildRoomId id ->
                    "guild-" ++ AtChat.Id.toString id.guildId ++ "-" ++ AtChat.Id.toString id.channelId

        encodedId : String
        encodedId =
            lamderaId
                |> String.replace "+" "%2B"
                |> String.replace "/" "%2F"
                |> String.replace "=" "%3D"
    in
    "wss://at-chat.app/file/websocket/" ++ room ++ "?clientId=" ++ encodedId


{-| Who is in which call, after a change the server sent.
-}
callsAfter : AtChat.Protocol.LocalMsg -> SeqDict AtChat.Call.CallId CallPeers -> SeqDict AtChat.Call.CallId CallPeers
callsAfter localMsg calls =
    let
        withPeers : AtChat.Call.ConnectionId -> (CallPeers -> CallPeers) -> SeqDict AtChat.Call.CallId CallPeers
        withPeers { roomId } change =
            let
                peers : CallPeers
                peers =
                    change (SeqDict.get roomId calls |> Maybe.withDefault SeqDict.empty)
            in
            if SeqDict.isEmpty peers then
                SeqDict.remove roomId calls

            else
                SeqDict.insert roomId peers calls
    in
    case localMsg of
        AtChat.Protocol.ServerChange (AtChat.Protocol.Server_VoiceChatChange change) ->
            case change of
                AtChat.Call.Server_OtherJoined _ connection callData ->
                    withPeers connection (SeqDict.insert connection.otherClientId callData)

                AtChat.Call.Server_Left _ connection ->
                    withPeers connection (SeqDict.remove connection.otherClientId)

                AtChat.Call.Server_SetRemoteCallData connection callData ->
                    withPeers connection (SeqDict.insert connection.otherClientId callData)

                AtChat.Call.Server_YouJoined _ _ ->
                    calls

                AtChat.Call.Server_RecordingChanged _ _ ->
                    calls

        AtChat.Protocol.ServerChange _ ->
            calls

        AtChat.Protocol.LocalChange _ _ ->
            calls


{-| The videos without those of someone who left the call or stopped sending them.
-}
callVideosAfter : AtChat.Protocol.LocalMsg -> SeqDict CallVideoId LiveVideo -> SeqDict CallVideoId LiveVideo
callVideosAfter localMsg videos =
    let
        keep : AtChat.Call.ConnectionId -> AtChat.Call.RemoteCallData -> SeqDict CallVideoId LiveVideo
        keep { otherClientId } callData =
            SeqDict.filter
                (\{ sender, source } _ -> sender /= senderLabel otherClientId || sendsVideo source callData)
                videos
    in
    case localMsg of
        AtChat.Protocol.ServerChange (AtChat.Protocol.Server_VoiceChatChange change) ->
            case change of
                AtChat.Call.Server_OtherJoined _ connection callData ->
                    keep connection callData

                AtChat.Call.Server_Left _ connection ->
                    keep connection { audioInputEnabled = False, videoInputEnabled = False, screenShareEnabled = False }

                AtChat.Call.Server_SetRemoteCallData connection callData ->
                    keep connection callData

                AtChat.Call.Server_YouJoined _ _ ->
                    videos

                AtChat.Call.Server_RecordingChanged _ _ ->
                    videos

        AtChat.Protocol.ServerChange _ ->
            videos

        AtChat.Protocol.LocalChange _ _ ->
            videos


sendsVideo : CallVideoSource -> AtChat.Call.RemoteCallData -> Bool
sendsVideo source callData =
    case source of
        Camera ->
            callData.videoInputEnabled

        Screen ->
            callData.screenShareEnabled


{-| What each packet in a call says about who sent it.
-}
senderLabel : ( AtChat.Id.Id AtChat.Id.UserId, AtChat.Effect.Lamdera.ClientId ) -> String
senderLabel ( userId, AtChat.Effect.Lamdera.ClientId clientId ) =
    AtChat.Id.toString userId ++ " " ++ clientId


{-| Once in a call, everyone is told what this app sends: no picture, and sound if the microphone is on.
-}
callJoined : AtChat.Protocol.LocalMsg -> Model -> ( Model, OutMsg )
callJoined localMsg model =
    case model.state of
        LoggedIn data ->
            if isYouJoined localMsg then
                tellWhatIsSent data model |> Tuple.mapSecond host

            else
                ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


tellWhatIsSent : LoggedInData -> Model -> ( Model, List Effect )
tellWhatIsSent data model =
    changeLocally
        (Time.millisToPosix model.now)
        (AtChat.Protocol.Local_VoiceChatChange
            (AtChat.Call.Local_SetRemoteCallData
                { audioInputEnabled = microphoneIsOn model, videoInputEnabled = False, screenShareEnabled = False }
            )
        )
        data
        model


isInCall : Model -> Bool
isInCall model =
    model.call /= Nothing


microphoneIsOn : Model -> Bool
microphoneIsOn model =
    case model.microphone of
        MicrophoneOn _ ->
            True

        MicrophoneOff _ ->
            False


{-| In a call, turns the microphone on or off, and tells the others.
-}
toggleMicrophone : Model -> ( Model, OutMsg )
toggleMicrophone model =
    if microphoneIsOn model then
        changeMicrophone (MicrophoneOff Nothing) model

    else
        changeMicrophone
            (MicrophoneOn { name = Nothing, input = Microphone.init, encoder = Opus.Encoder.init, sent = 0 })
            model


changeMicrophone : MicrophoneState -> Model -> ( Model, OutMsg )
changeMicrophone microphone model =
    case ( model.state, model.call ) of
        ( LoggedIn data, Just _ ) ->
            let
                changed : Model
                changed =
                    { model | microphone = microphone }
            in
            tellWhatIsSent data changed
                |> Tuple.mapSecond (\effects -> host (Effect.Microphone (microphoneIsOn changed) :: effects))

        _ ->
            ( model, NoOutMsg )


{-| Which microphone it is.
-}
microphoneUsed : String -> Model -> Model
microphoneUsed name model =
    case model.microphone of
        MicrophoneOn on ->
            { model | microphone = MicrophoneOn { on | name = Just name } }

        MicrophoneOff _ ->
            model


{-| There is no microphone, or it was pulled out.
-}
microphoneFailed : String -> Model -> ( Model, OutMsg )
microphoneFailed reason model =
    changeMicrophone (MicrophoneOff (Just reason)) model


{-| The next 20 ms from the microphone go to the others in the call, as a packet like those `callPacket` reads.
-}
microphoneSound : { sampleRate : Int, samples : Bytes } -> Model -> ( Model, List Effect )
microphoneSound sound model =
    case ( model.microphone, model.state, Maybe.map2 Tuple.pair model.call model.lamderaId ) of
        ( MicrophoneOn on, LoggedIn data, Just ( _, lamderaId ) ) ->
            let
                ( samples, newInput ) =
                    Microphone.louder sound on.input

                ( opus, newEncoder ) =
                    Opus.Encoder.encode samples on.encoder

                label : String
                label =
                    senderLabel
                        ( (AtChat.Local.model data.local).localUser.session.userId
                        , AtChat.Effect.Lamdera.ClientId lamderaId
                        )
            in
            ( { model | microphone = MicrophoneOn { on | input = newInput, encoder = newEncoder, sent = on.sent + 1 } }
            , [ Effect.WebSocketSend
                    { id = callSocketId
                    , data =
                        Bytes.Encode.encode
                            (Bytes.Encode.sequence
                                [ Bytes.Encode.unsignedInt8 (Bytes.Encode.getStringWidth label)
                                , Bytes.Encode.string label
                                , -- Sound
                                  Bytes.Encode.unsignedInt8 1
                                , -- It doesn't need the ones before it
                                  Bytes.Encode.unsignedInt8 1
                                , -- For a video, its codec
                                  Bytes.Encode.unsignedInt8 0
                                , -- When it was heard, in microseconds
                                  Bytes.Encode.float64 Bytes.BE (toFloat (on.sent * 20000))
                                , Bytes.Encode.bytes opus
                                ]
                            )
                    }
              ]
            )

        _ ->
            -- It was turned off just now, or before this program started.
            ( model, [ Effect.Microphone False ] )


isYouJoined : AtChat.Protocol.LocalMsg -> Bool
isYouJoined localMsg =
    case localMsg of
        AtChat.Protocol.ServerChange (AtChat.Protocol.Server_VoiceChatChange (AtChat.Call.Server_YouJoined _ _)) ->
            True

        AtChat.Protocol.ServerChange _ ->
            False

        AtChat.Protocol.LocalChange _ _ ->
            False


{-| Joins the open conversation's call, or leaves it. Joining another call leaves the one before.
-}
toggleCall : Model -> ( Model, OutMsg )
toggleCall model =
    case model.state of
        LoggedIn data ->
            case Maybe.map2 Tuple.pair model.lamderaId data.selected of
                Just ( lamderaId, guildOrDmId ) ->
                    let
                        callId : AtChat.Call.CallId
                        callId =
                            callOf guildOrDmId

                        ( left, leaveEffects ) =
                            leaveCall data model
                    in
                    if model.call == Just callId then
                        ( left, host leaveEffects )

                    else
                        ( { left | call = Just callId }
                        , host
                            (leaveEffects
                                ++ [ Effect.WebSocketOpen
                                        { id = callSocketId
                                        , url =
                                            callUrl
                                                (AtChat.Local.model data.local).localUser.session.userId
                                                lamderaId
                                                callId
                                        , headers =
                                            case model.sessionCookie of
                                                Just cookie ->
                                                    [ ( "Cookie", cookie ) ]

                                                Nothing ->
                                                    []
                                        }
                                   ]
                            )
                        )

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


leaveCall : LoggedInData -> Model -> ( Model, List Effect )
leaveCall data model =
    case model.call of
        Just _ ->
            let
                ( left, effects ) =
                    changeLocally
                        (Time.millisToPosix model.now)
                        (AtChat.Protocol.Local_VoiceChatChange (AtChat.Call.Local_Leave (Time.millisToPosix model.now)))
                        data
                        model
            in
            endCall left |> Tuple.mapSecond (\endEffects -> endEffects ++ effects)

        Nothing ->
            ( model, [] )


{-| The call's socket closed: by the server, or the network.
-}
callClosed : Model -> ( Model, List Effect )
callClosed model =
    ( { model
        | call = Nothing
        , callVoices = SeqDict.empty
        , callSound = []
        , callVideos = SeqDict.empty
        , bigCallVideo = Nothing
        , microphone = MicrophoneOff Nothing
      }
    , if microphoneIsOn model then
        [ Effect.Microphone False ]

      else
        []
    )


{-| Closes the call's socket, if there is a call.
-}
endCall : Model -> ( Model, List Effect )
endCall model =
    case model.call of
        Just _ ->
            callClosed model |> Tuple.mapSecond (\effects -> Effect.WebSocketClose callSocketId :: effects)

        Nothing ->
            ( model, [] )


{-| A piece of sound or picture from someone in the call: who sent it (its label's length, then the
label), what it is (0 camera, 1 sound, 2 screen), whether it is a key frame, its codec, its time
(8 bytes), then the data. Sound is Opus, which plays a little after it comes, so that pieces that
come late still follow on.
-}
callPacket : Bytes -> Model -> ( Model, OutMsg )
callPacket packet model =
    let
        decoder : Bytes.Decode.Decoder { sender : String, kind : Int, data : Bytes }
        decoder =
            Bytes.Decode.unsignedInt8
                |> Bytes.Decode.andThen
                    (\labelLength ->
                        Bytes.Decode.map4 (\sender kind _ data -> { sender = sender, kind = kind, data = data })
                            (Bytes.Decode.string labelLength)
                            Bytes.Decode.unsignedInt8
                            (Bytes.Decode.bytes 10)
                            (Bytes.Decode.bytes (Bytes.width packet - labelLength - 12))
                    )
    in
    case Bytes.Decode.decode decoder packet |> Maybe.andThen (\found -> Maybe.map (\_ -> found) model.call) of
        Just { sender, kind, data } ->
            case kind of
                0 ->
                    callPicture { sender = sender, source = Camera } data model

                1 ->
                    ( callVoice sender data model, NoOutMsg )

                2 ->
                    callPicture { sender = sender, source = Screen } data model

                _ ->
                    ( model, NoOutMsg )

        Nothing ->
            ( model, NoOutMsg )


{-| The next picture of a video in the call.
-}
callPicture : CallVideoId -> Bytes -> Model -> ( Model, OutMsg )
callPicture id data model =
    let
        video : LiveVideo
        video =
            SeqDict.get id model.callVideos |> Maybe.withDefault (LiveVideo.init model.callVideoCounter)

        newVideo : LiveVideo
        newVideo =
            LiveVideo.addPicture data video
    in
    ( { model
        | callVideos = SeqDict.insert id newVideo model.callVideos
        , callVideoCounter = max model.callVideoCounter (LiveVideo.number newVideo + 1)
      }
    , if LiveVideo.size newVideo == LiveVideo.size video then
        NoOutMsg

      else
        -- The messages get less room.
        hostAndScroll (FollowNewMessages model) []
    )


{-| The next 20 ms of what someone in the call says.
-}
callVoice : String -> Bytes -> Model -> Model
callVoice sender opus model =
    let
        voice : { decoder : Opus.Decoder, playsUntil : Int }
        voice =
            SeqDict.get sender model.callVoices |> Maybe.withDefault { decoder = Opus.init, playsUntil = 0 }

        ( samples, decoder ) =
            Opus.decode opus voice.decoder

        -- Starts again a little ahead when it has fallen behind, or got too far ahead.
        startAt : Int
        startAt =
            if voice.playsUntil < model.now || voice.playsUntil > model.now + 500 then
                model.now + callDelay

            else
                voice.playsUntil
    in
    { model
        | callVoices =
            SeqDict.insert sender
                { decoder = decoder, playsUntil = startAt + List.length samples // 48 }
                model.callVoices
        , callSound =
            { startAt = startAt, source = Audio.fromSamples 48000 samples }
                :: List.filter (\piece -> piece.startAt > model.now - 1000) model.callSound
    }


{-| Milliseconds between a call's sound coming and playing.
-}
callDelay : Int
callDelay =
    100


{-| The call's videos that can be shown, for `Sprite.video`.
-}
videoFiles : Model -> List VideoFile
videoFiles model =
    SeqDict.values model.callVideos
        |> List.filter (\video -> LiveVideo.size video /= Nothing)
        |> List.map VideoFile.live


{-| The call's sound.
-}
audio : App.AppAudio Model
audio =
    App.AppAudio soundNow


soundNow : Model -> Audio
soundNow model =
    Audio.group (List.map (\piece -> Audio.audio piece.source (Time.millisToPosix piece.startAt)) model.callSound)


{-| Opens a channel or a direct message, or one of its threads: the server sends its newest
messages.
-}
select : AtChat.Id.GuildOrDmId -> Maybe (AtChat.Id.Id AtChat.Id.ChannelMessageId) -> Model -> ( Model, OutMsg )
select guildOrDmId thread model =
    case model.state of
        LoggedIn data ->
            let
                local : AtChat.LocalState.LocalState
                local =
                    AtChat.Local.model data.local

                anyId : AtChat.Id.AnyGuildOrDmId
                anyId =
                    AtChat.Id.GuildOrDmId guildOrDmId

                viewing : AtChat.SetViewing.SetViewing
                viewing =
                    case ( guildOrDmId, thread ) of
                        ( AtChat.Id.GuildOrDmId_Guild id, Nothing ) ->
                            AtChat.SetViewing.ViewChannel
                                { id = id
                                , channelHeaderTab = Nothing
                                , previouslyLastViewedMessage =
                                    AtChat.LocalState.previouslyLastViewedMessage
                                        anyId
                                        local
                                }
                                AtChat.UserSession.EmptyPlaceholder

                        ( AtChat.Id.GuildOrDmId_Guild id, Just threadId ) ->
                            AtChat.SetViewing.ViewChannelThread
                                { id = { guildId = id.guildId, channelId = id.channelId, threadId = threadId }
                                , previouslyLastViewedMessage =
                                    AtChat.LocalState.previouslyLastViewedThreadMessage
                                        anyId
                                        threadId
                                        local
                                }
                                AtChat.UserSession.EmptyPlaceholder

                        ( AtChat.Id.GuildOrDmId_Dm id, Nothing ) ->
                            AtChat.SetViewing.ViewDm
                                { id = id
                                , channelHeaderTab = Nothing
                                , previouslyLastViewedMessage =
                                    AtChat.LocalState.previouslyLastViewedMessage
                                        anyId
                                        local
                                }
                                AtChat.UserSession.EmptyPlaceholder

                        ( AtChat.Id.GuildOrDmId_Dm id, Just threadId ) ->
                            AtChat.SetViewing.ViewDmThread
                                { id = { otherUserId = id.otherUserId, threadId = threadId }
                                , previouslyLastViewedMessage =
                                    AtChat.LocalState.previouslyLastViewedThreadMessage
                                        anyId
                                        threadId
                                        local
                                }
                                AtChat.UserSession.EmptyPlaceholder

                composer : Composer
                composer =
                    composerAt ( guildOrDmId, thread ) data

                ( selectedModel, effects ) =
                    changeLocally
                        (Time.millisToPosix model.now)
                        (AtChat.Protocol.Local_CurrentlyViewing { markMessagesAsViewed = True } viewing)
                        { data
                            | selected = Just guildOrDmId
                            , thread = thread
                            , confirmingDelete = Nothing
                            , highlighted = Nothing
                            , revealed = SeqSet.empty
                            , scrolledUp = False
                            , newBelow = 0
                            , mention = Nothing
                        }
                        { model | showingSidebar = False }
            in
            ( selectedModel
            , Do
                { noActions
                    | effects = effects
                    , scroll = ScrollToBottom
                    , setText =
                        ( AtChat.Types.MessageInput, textAtEnd composer.draft )
                            :: (case composer.editing of
                                    Just edit ->
                                        [ ( AtChat.Types.EditInput, textAtEnd edit.text ) ]

                                    Nothing ->
                                        []
                               )
                    , focus = Just AtChat.Types.MessageInput
                }
            )
                |> withE2ee
                |> withPictures

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| What is open: its messages, and how to name one of them to the server.
-}
type alias Conversation messageId =
    { name : String
    , messages : AtChat.MessageArray.MessageArray messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
    , visibleMessages : AtChat.VisibleMessages.VisibleMessages messageId
    , route : AtChat.Id.Id messageId -> AtChat.Id.ThreadRouteWithMessage
    , replyRoute : Maybe (AtChat.Id.Id messageId) -> AtChat.Message.ThreadRouteWithRepliedTo
    , threadRoute : AtChat.Id.ThreadRoute
    , -- Who typed in it, and when; `editing` is the message they are editing, if not a new one.
      typing : List Typist
    }


type alias Typist =
    { userId : AtChat.Id.Id AtChat.Id.UserId, editing : Maybe Int, time : Time.Posix }


type Open
    = OpenChannel AtChat.Id.GuildOrDmId (Conversation AtChat.Id.ChannelMessageId)
      -- The message the thread hangs off, if it is loaded, and the thread.
    | OpenThread AtChat.Id.GuildOrDmId (Maybe ThreadRoot) (Conversation AtChat.Id.ThreadMessageId)


{-| The message a thread hangs off, and the message it replied to in the channel.
-}
type alias ThreadRoot =
    { message : ChannelMessage, repliedTo : AtChat.Id.Id AtChat.Id.ChannelMessageId -> Maybe ChannelMessage }


type alias ChannelMessage =
    AtChat.Message.Message AtChat.Id.ChannelMessageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)


{-| What an encrypted message decrypts to.
-}
type alias Content =
    AtChat.Message.MessageContent (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)


type alias Typed =
    { threadRoute : AtChat.Id.ThreadRouteWithMaybeMessage, time : Time.Posix }


opened : LoggedInData -> Maybe Open
opened data =
    let
        local : AtChat.LocalState.LocalState
        local =
            AtChat.Local.model data.local
    in
    Maybe.andThen
        (\guildOrDmId ->
            let
                found :
                    Maybe
                        { name : String
                        , messages : AtChat.MessageArray.MessageArray AtChat.Id.ChannelMessageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
                        , visibleMessages : AtChat.VisibleMessages.VisibleMessages AtChat.Id.ChannelMessageId
                        , threads : SeqDict (AtChat.Id.Id AtChat.Id.ChannelMessageId) AtChat.Thread.FrontendThread
                        , typed : List ( AtChat.Id.Id AtChat.Id.UserId, Typed )
                        }
                found =
                    case guildOrDmId of
                        AtChat.Id.GuildOrDmId_Guild { guildId, channelId } ->
                            SeqDict.get guildId local.guilds
                                |> Maybe.andThen
                                    (\guild ->
                                        SeqDict.get channelId guild.channels
                                            |> Maybe.map
                                                (\channel ->
                                                    { name = "# " ++ AtChat.ChannelName.toString channel.name
                                                    , messages = channel.messages
                                                    , visibleMessages = channel.visibleMessages
                                                    , threads = channel.threads
                                                    , typed =
                                                        SeqDict.toList guild.lastTypedAt
                                                            |> List.filter
                                                                (\( _, typed ) -> typed.channelId == channelId)
                                                            |> List.map
                                                                (\( userId, typed ) ->
                                                                    ( userId
                                                                    , { threadRoute = typed.threadRoute
                                                                      , time = typed.time
                                                                      }
                                                                    )
                                                                )
                                                    }
                                                )
                                    )

                        AtChat.Id.GuildOrDmId_Dm { otherUserId } ->
                            let
                                dmChannel : AtChat.DmChannel.FrontendDmChannel
                                dmChannel =
                                    SeqDict.get otherUserId local.dmChannels
                                        |> Maybe.withDefault AtChat.DmChannel.frontendInit
                            in
                            Just
                                { name = userName local otherUserId
                                , messages = dmChannel.messages
                                , visibleMessages = dmChannel.visibleMessages
                                , threads = dmChannel.threads
                                , typed = SeqDict.toList dmChannel.lastTypedAt
                                }

                myId : AtChat.Id.Id AtChat.Id.UserId
                myId =
                    local.localUser.session.userId

                typing :
                    (AtChat.Id.ThreadRouteWithMaybeMessage -> Maybe (Maybe Int))
                    -> List ( AtChat.Id.Id AtChat.Id.UserId, Typed )
                    -> List Typist
                typing inHere typed =
                    List.filterMap
                        (\( userId, { threadRoute, time } ) ->
                            if userId == myId then
                                Nothing

                            else
                                Maybe.map
                                    (\editing -> { userId = userId, editing = editing, time = time })
                                    (inHere threadRoute)
                        )
                        typed
            in
            Maybe.map
                (\channel ->
                    case data.thread of
                        Nothing ->
                            OpenChannel
                                guildOrDmId
                                { name = channel.name
                                , messages = channel.messages
                                , visibleMessages = channel.visibleMessages
                                , route = AtChat.Id.NoThreadWithMessage
                                , replyRoute =
                                    \replyTo ->
                                        AtChat.Message.NoThreadWithRepliedTo
                                            (case replyTo of
                                                Just id ->
                                                    AtChat.Message.RepliedToMessage id

                                                Nothing ->
                                                    AtChat.Message.NoReply
                                            )
                                , threadRoute = AtChat.Id.NoThread
                                , typing =
                                    typing
                                        (\threadRoute ->
                                            case threadRoute of
                                                AtChat.Id.NoThreadWithMaybeMessage editing ->
                                                    Just (Maybe.map AtChat.Id.toInt editing)

                                                AtChat.Id.ViewThreadWithMaybeMessage _ _ ->
                                                    Nothing
                                        )
                                        channel.typed
                                }

                        Just threadId ->
                            let
                                thread : AtChat.Thread.FrontendThread
                                thread =
                                    SeqDict.get threadId channel.threads |> Maybe.withDefault AtChat.Thread.frontendInit
                            in
                            OpenThread
                                guildOrDmId
                                (AtChat.MessageArray.get threadId channel.messages
                                    |> Maybe.map
                                        (\message ->
                                            { message = message
                                            , repliedTo = \id -> AtChat.MessageArray.get id channel.messages
                                            }
                                        )
                                )
                                { name = "Thread in " ++ channel.name
                                , messages = thread.messages
                                , visibleMessages = thread.visibleMessages
                                , route = AtChat.Id.ViewThreadWithMessage threadId
                                , replyRoute = AtChat.Message.ViewThreadWithRepliedTo threadId
                                , threadRoute = AtChat.Id.ViewThread threadId
                                , typing =
                                    typing
                                        (\threadRoute ->
                                            case threadRoute of
                                                AtChat.Id.NoThreadWithMaybeMessage _ ->
                                                    Nothing

                                                AtChat.Id.ViewThreadWithMaybeMessage typedIn editing ->
                                                    if typedIn == threadId then
                                                        Just (Maybe.map AtChat.Id.toInt editing)

                                                    else
                                                        Nothing
                                        )
                                        channel.typed
                                }
                )
                found
        )
        data.selected


{-| Threads that have messages, and how many, by the message they hang off.
-}
threadCounts : LoggedInData -> SeqDict (AtChat.Id.Id AtChat.Id.ChannelMessageId) Int
threadCounts data =
    let
        local : AtChat.LocalState.LocalState
        local =
            AtChat.Local.model data.local

        threads : SeqDict (AtChat.Id.Id AtChat.Id.ChannelMessageId) AtChat.Thread.FrontendThread
        threads =
            case data.selected of
                Just (AtChat.Id.GuildOrDmId_Guild { guildId, channelId }) ->
                    SeqDict.get guildId local.guilds
                        |> Maybe.andThen (\guild -> SeqDict.get channelId guild.channels)
                        |> Maybe.map .threads
                        |> Maybe.withDefault SeqDict.empty

                Just (AtChat.Id.GuildOrDmId_Dm { otherUserId }) ->
                    SeqDict.get otherUserId local.dmChannels |> Maybe.map .threads |> Maybe.withDefault SeqDict.empty

                Nothing ->
                    SeqDict.empty
    in
    threads
        |> SeqDict.map (\_ thread -> AtChat.MessageArray.length thread.messages)
        |> SeqDict.filter (\_ count -> count > 0)


emptyComposer : Composer
emptyComposer =
    { draft = "", replyTo = Nothing, editing = Nothing, attachments = SeqDict.empty }


composerAt : ConversationId -> LoggedInData -> Composer
composerAt conversationId data =
    SeqDict.get conversationId data.composers |> Maybe.withDefault emptyComposer


{-| The open conversation's.
-}
composerOf : LoggedInData -> Composer
composerOf data =
    case data.selected of
        Just selected ->
            composerAt ( selected, data.thread ) data

        Nothing ->
            emptyComposer


mapComposer : (Composer -> Composer) -> LoggedInData -> LoggedInData
mapComposer change data =
    case data.selected of
        Just selected ->
            { data
                | composers =
                    SeqDict.insert
                        ( selected, data.thread )
                        (change (composerAt ( selected, data.thread ) data))
                        data.composers
            }

        Nothing ->
            data


{-| at-chat's RichText.maxLength: the longest message the server takes.
-}
maxMessageLength : Int
maxMessageLength =
    2000


{-| The message box's text, sent as a new message or a reply.
-}
sendDraft : Maybe Int -> App.Event AtChat.Types.UiId -> Model -> ( Model, OutMsg )
sendDraft utcOffsetMinutes event model =
    case model.state of
        LoggedIn data ->
            let
                composer : Composer
                composer =
                    composerOf data
            in
            case
                Maybe.map3 (\open text files -> ( open, text, files ))
                    (opened data)
                    (sendable composer.draft)
                    (readyAttachments composer)
            of
                Just ( open, text, files ) ->
                    let
                        sent : LoggedInData
                        sent =
                            mapComposer
                                (\before -> { before | draft = "", replyTo = Nothing, attachments = SeqDict.empty })
                                { data
                                    | confirmingDelete = Nothing
                                    , scrolledUp = False
                                    , newBelow = 0
                                    , mention = Nothing
                                }
                    in
                    sendWriting utcOffsetMinutes event (NewOne composer.replyTo) text files open sent model
                        |> thenDo
                            { noActions
                                | setText = [ ( AtChat.Types.MessageInput, textAtEnd "" ) ]
                                , focus = Just AtChat.Types.MessageInput
                                , scroll = ScrollToBottom
                            }

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| The text to send, unless there is none, or more than the server takes.
-}
sendable : String -> Maybe NonemptyString
sendable text =
    let
        trimmed : String
        trimmed =
            String.trim text
    in
    if String.length trimmed > maxMessageLength then
        Nothing

    else
        NonemptyString.fromString trimmed


{-| These actions too, if the change was made: not when it was stopped for want of a key.
-}
thenDo : Actions -> ( Model, OutMsg ) -> ( Model, OutMsg )
thenDo actions ( model, outMsg ) =
    case outMsg of
        NoOutMsg ->
            ( model, outMsg )

        Do _ ->
            ( model, combine outMsg (Do actions) )


{-| A new message, or an edit, sent to the server: `data` is how the app is once it is sent.
Nothing happens in an encrypted direct message without the key.
-}
sendWriting :
    Maybe Int
    -> App.Event AtChat.Types.UiId
    -> Writing
    -> NonemptyString
    -> SeqDict (AtChat.Id.Id AtChat.FileStatus.FileId) AtChat.FileStatus.Attachment
    -> Open
    -> LoggedInData
    -> Model
    -> ( Model, OutMsg )
sendWriting utcOffsetMinutes event writing text files open data model =
    let
        time : Time.Posix
        time =
            Maybe.withDefault (Time.millisToPosix model.now) event.time

        timeZone : AtChat.Effect.Time.Zone
        timeZone =
            zone utcOffsetMinutes

        local : AtChat.LocalState.LocalState
        local =
            AtChat.Local.model data.local

        -- In an encrypted direct message: Nothing without the key.
        encrypted : Maybe (Maybe ( AtChat.Protocol.LocalChange, Model ))
        encrypted =
            case openDm open of
                Just otherUserId ->
                    if isEncrypted local otherUserId then
                        Just
                            (dmKey local otherUserId model
                                |> Maybe.map
                                    (\key ->
                                        case open of
                                            OpenChannel _ conversation ->
                                                encryptedChange
                                                    time
                                                    timeZone
                                                    local
                                                    key
                                                    otherUserId
                                                    text
                                                    files
                                                    writing
                                                    conversation
                                                    model

                                            OpenThread _ _ conversation ->
                                                encryptedChange
                                                    time
                                                    timeZone
                                                    local
                                                    key
                                                    otherUserId
                                                    text
                                                    files
                                                    writing
                                                    conversation
                                                    model
                                    )
                            )

                    else
                        Nothing

                Nothing ->
                    Nothing

        sendChange : AtChat.Protocol.LocalChange -> Model -> ( Model, OutMsg )
        sendChange change model1 =
            let
                ( model2, effects ) =
                    changeLocally time change data model1
            in
            ( model2, host effects ) |> withE2ee
    in
    case encrypted of
        Just (Just ( change, model1 )) ->
            sendChange change model1

        Just Nothing ->
            ( { model | privateKeyError = Just "Enter your private key to send in this encrypted conversation." }
            , NoOutMsg
            )

        Nothing ->
            sendChange
                (case open of
                    OpenChannel guildOrDmId conversation ->
                        composedChange time timeZone guildOrDmId text files writing conversation

                    OpenThread guildOrDmId _ conversation ->
                        composedChange time timeZone guildOrDmId text files writing conversation
                )
                model


composedChange :
    Time.Posix
    -> AtChat.Effect.Time.Zone
    -> AtChat.Id.GuildOrDmId
    -> NonemptyString
    -> SeqDict (AtChat.Id.Id AtChat.FileStatus.FileId) AtChat.FileStatus.Attachment
    -> Writing
    -> Conversation messageId
    -> AtChat.Protocol.LocalChange
composedChange time timeZone guildOrDmId text files writing conversation =
    case writing of
        NewOne replyTo ->
            AtChat.Protocol.Local_SendMessage
                time
                timeZone
                guildOrDmId
                text
                (conversation.replyRoute (Maybe.map AtChat.Id.fromInt replyTo))
                files
                []

        Edited id ->
            AtChat.Protocol.Local_SendEditMessage
                time
                timeZone
                guildOrDmId
                (conversation.route (AtChat.Id.fromInt id))
                text
                (case AtChat.MessageArray.get (AtChat.Id.fromInt id) conversation.messages of
                    Just (AtChat.Message.UserTextMessage message) ->
                        message.content.attachedFiles

                    _ ->
                        SeqDict.empty
                )


loadOlder : Model -> ( Model, OutMsg )
loadOlder model =
    case model.state of
        LoggedIn data ->
            let
                older : Maybe AtChat.Protocol.LocalChange
                older =
                    case opened data of
                        Just (OpenChannel guildOrDmId { visibleMessages }) ->
                            if AtChat.Id.toInt visibleMessages.oldest > 0 && not visibleMessages.loadingMessages then
                                Just
                                    (AtChat.Protocol.Local_LoadChannelMessages
                                        guildOrDmId
                                        (AtChat.VisibleMessages.PageBefore visibleMessages.oldest)
                                        AtChat.UserSession.EmptyPlaceholder
                                    )

                            else
                                Nothing

                        Just (OpenThread guildOrDmId _ { visibleMessages }) ->
                            case data.thread of
                                Just threadId ->
                                    if
                                        AtChat.Id.toInt visibleMessages.oldest
                                            > 0
                                            && not visibleMessages.loadingMessages
                                    then
                                        Just
                                            (AtChat.Protocol.Local_LoadThreadMessages
                                                guildOrDmId
                                                threadId
                                                (AtChat.VisibleMessages.PageBefore visibleMessages.oldest)
                                                AtChat.UserSession.EmptyPlaceholder
                                            )

                                    else
                                        Nothing

                                Nothing ->
                                    Nothing

                        Nothing ->
                            Nothing
            in
            case older of
                Just change ->
                    changeLocally (Time.millisToPosix model.now) change data model |> Tuple.mapSecond host

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| A change to the message `id` of the conversation that is open: reacting, deleting...
-}
changeMessage :
    (AtChat.Id.AnyGuildOrDmId -> AtChat.Id.ThreadRouteWithMessage -> AtChat.Protocol.LocalChange)
    -> Int
    -> Model
    -> ( Model, OutMsg )
changeMessage toChange id model =
    case model.state of
        LoggedIn data ->
            let
                change : Maybe AtChat.Protocol.LocalChange
                change =
                    case opened data of
                        Just (OpenChannel guildOrDmId conversation) ->
                            Just
                                (toChange
                                    (AtChat.Id.GuildOrDmId guildOrDmId)
                                    (conversation.route (AtChat.Id.fromInt id))
                                )

                        Just (OpenThread guildOrDmId _ conversation) ->
                            Just
                                (toChange
                                    (AtChat.Id.GuildOrDmId guildOrDmId)
                                    (conversation.route (AtChat.Id.fromInt id))
                                )

                        Nothing ->
                            Nothing
            in
            case change of
                Just change2 ->
                    changeLocally (Time.millisToPosix model.now) change2 data model |> Tuple.mapSecond host

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


quickReactions : List String
quickReactions =
    [ "👍", "❤️", "😂", "😮", "😢", "🎉" ]


{-| The reactions of message `id` of the conversation that is open, and whether this user is
among each one's.
-}
reactionsOf : Int -> LoggedInData -> List ( AtChat.Emoji.EmojiOrCustomEmoji, { count : Int, mine : Bool } )
reactionsOf id data =
    let
        myId : AtChat.Id.Id AtChat.Id.UserId
        myId =
            (AtChat.Local.model data.local).localUser.session.userId

        fromMessage :
            AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) channelId
            -> List ( AtChat.Emoji.EmojiOrCustomEmoji, { count : Int, mine : Bool } )
        fromMessage message =
            case message of
                AtChat.Message.UserTextMessage message2 ->
                    reactionList myId message2.reactions

                AtChat.Message.UserJoinedMessage _ _ reactions _ ->
                    reactionList myId reactions

                _ ->
                    []
    in
    case opened data of
        Just (OpenChannel _ conversation) ->
            AtChat.MessageArray.get (AtChat.Id.fromInt id) conversation.messages
                |> Maybe.map fromMessage
                |> Maybe.withDefault []

        Just (OpenThread _ _ conversation) ->
            AtChat.MessageArray.get (AtChat.Id.fromInt id) conversation.messages
                |> Maybe.map fromMessage
                |> Maybe.withDefault []

        Nothing ->
            []


reactionList :
    AtChat.Id.Id AtChat.Id.UserId
    -> SeqDict AtChat.Emoji.EmojiOrCustomEmoji (NonemptySet (AtChat.Id.Id AtChat.Id.UserId))
    -> List ( AtChat.Emoji.EmojiOrCustomEmoji, { count : Int, mine : Bool } )
reactionList myId reactions =
    SeqDict.toList reactions
        |> List.map
            (\( emoji, users ) ->
                let
                    set : SeqSet (AtChat.Id.Id AtChat.Id.UserId)
                    set =
                        NonemptySet.toSeqSet users
                in
                ( emoji, { count = SeqSet.size set, mine = SeqSet.member myId set } )
            )


{-| Adds this user's reaction, or takes it back.
-}
toggleReaction : Int -> AtChat.Emoji.EmojiOrCustomEmoji -> Model -> ( Model, OutMsg )
toggleReaction id emoji model =
    case model.state of
        LoggedIn data ->
            let
                mine : Bool
                mine =
                    reactionsOf id data |> List.any (\( reacted, reaction ) -> reacted == emoji && reaction.mine)
            in
            changeMessage
                (\anyId route ->
                    if mine then
                        AtChat.Protocol.Local_RemoveReactionEmoji anyId route emoji

                    else
                        AtChat.Protocol.Local_AddReactionEmoji anyId route emoji
                )
                id
                model

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| How many of the newest messages Up in the empty box looks at for one of one's own to edit
(at-chat's editPreviousMessageLookback).
-}
editLookback : Int
editLookback =
    5


{-| Edits the newest message of one's own among the last few, if there is one.
-}
editLast : Maybe Int -> App.Event AtChat.Types.UiId -> Model -> ( Model, OutMsg )
editLast utcOffsetMinutes event model =
    case model.state of
        LoggedIn data ->
            let
                myId : AtChat.Id.Id AtChat.Id.UserId
                myId =
                    (AtChat.Local.model data.local).localUser.session.userId

                newestOfMine : Conversation messageId -> Maybe Int
                newestOfMine conversation =
                    AtChat.MessageArray.toList conversation.messages
                        |> List.reverse
                        |> List.take editLookback
                        |> List.filter
                            (\( _, message ) ->
                                case readable (decryptedIn data model) message of
                                    AtChat.Message.UserTextMessage content ->
                                        content.createdBy == myId

                                    _ ->
                                        False
                            )
                        |> List.head
                        |> Maybe.map (\( id, _ ) -> AtChat.Id.toInt id)

                number : Maybe Int
                number =
                    case opened data of
                        Just (OpenChannel _ conversation) ->
                            newestOfMine conversation

                        Just (OpenThread _ _ conversation) ->
                            newestOfMine conversation

                        Nothing ->
                            Nothing
            in
            case number of
                Just id ->
                    startEditing utcOffsetMinutes event id model

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| Starts editing message `id`: its text, as at-chat writes it, goes in a box where the message
is, which is scrolled into view.
-}
startEditing : Maybe Int -> App.Event AtChat.Types.UiId -> Int -> Model -> ( Model, OutMsg )
startEditing utcOffsetMinutes event id model =
    case model.state of
        LoggedIn data ->
            let
                local : AtChat.LocalState.LocalState
                local =
                    AtChat.Local.model data.local

                text : Maybe String
                text =
                    case opened data of
                        Just (OpenChannel _ conversation) ->
                            messageText (zone utcOffsetMinutes) local (decryptedIn data model) id conversation

                        Just (OpenThread _ _ conversation) ->
                            messageText (zone utcOffsetMinutes) local (decryptedIn data model) id conversation

                        Nothing ->
                            Nothing
            in
            case text of
                Just text2 ->
                    let
                        composer : Composer
                        composer =
                            composerOf data

                        edit : Edit
                        edit =
                            case composer.editing of
                                Just already ->
                                    if already.number == id then
                                        already

                                    else
                                        { number = id, text = text2 }

                                Nothing ->
                                    { number = id, text = text2 }

                        editing : Model
                        editing =
                            { model
                                | state =
                                    LoggedIn
                                        (mapComposer (\before -> { before | editing = Just edit })
                                            { data
                                                | confirmingDelete = Nothing
                                                , highlighted = Nothing
                                                , mention = Nothing
                                            }
                                        )
                            }
                    in
                    ( editing
                    , Do
                        { noActions
                            | setText = [ ( AtChat.Types.EditInput, textAtEnd edit.text ) ]
                            , focus = Just AtChat.Types.EditInput
                            , scroll = showMessage utcOffsetMinutes event.size id editing
                        }
                    )

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| Stops editing, leaving the message as it was, and goes back to the message box.
-}
cancelEdit : Model -> ( Model, OutMsg )
cancelEdit model =
    ( mapLoggedIn
        (\data -> mapComposer (\composer -> { composer | editing = Nothing }) { data | mention = Nothing })
        model
    , Do { noActions | focus = Just AtChat.Types.MessageInput, scroll = FollowNewMessages model }
    )


{-| Sends the edit, if it changed anything, and goes back to the message box. With nothing
written, or more than the server takes, the box stays open.
-}
saveEdit : Maybe Int -> App.Event AtChat.Types.UiId -> Model -> ( Model, OutMsg )
saveEdit utcOffsetMinutes event model =
    case model.state of
        LoggedIn data ->
            case Maybe.map2 Tuple.pair (opened data) (composerOf data).editing of
                Just ( open, edit ) ->
                    case sendable edit.text of
                        Just text ->
                            let
                                local : AtChat.LocalState.LocalState
                                local =
                                    AtChat.Local.model data.local

                                before : Maybe String
                                before =
                                    case open of
                                        OpenChannel _ conversation ->
                                            messageText
                                                (zone utcOffsetMinutes)
                                                local
                                                (decryptedIn data model)
                                                edit.number
                                                conversation

                                        OpenThread _ _ conversation ->
                                            messageText
                                                (zone utcOffsetMinutes)
                                                local
                                                (decryptedIn data model)
                                                edit.number
                                                conversation

                                done : LoggedInData
                                done =
                                    mapComposer
                                        (\composer -> { composer | editing = Nothing })
                                        { data | mention = Nothing }
                            in
                            if before == Just (NonemptyString.toString text) then
                                cancelEdit model

                            else
                                sendWriting
                                    utcOffsetMinutes
                                    event
                                    (Edited edit.number)
                                    text
                                    SeqDict.empty
                                    open
                                    done
                                    model
                                    |> thenDo
                                        { noActions
                                            | focus = Just AtChat.Types.MessageInput
                                            , scroll = FollowNewMessages model
                                        }

                        Nothing ->
                            ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


messageText :
    AtChat.Effect.Time.Zone
    -> AtChat.LocalState.LocalState
    -> Decrypted
    -> Int
    -> Conversation messageId
    -> Maybe String
messageText timeZone local decrypted id conversation =
    case AtChat.MessageArray.get (AtChat.Id.fromInt id) conversation.messages |> Maybe.map (readable decrypted) of
        Just (AtChat.Message.UserTextMessage message) ->
            Just
                (AtChat.RichText.toString
                    timeZone
                    False
                    (AtChat.User.allUsers local.localUser)
                    (channelNames local)
                    message.content.content
                )

        _ ->
            Nothing


channelNames :
    AtChat.LocalState.LocalState
    -> SeqDict ( AtChat.Id.Id AtChat.Id.ChannelId, Maybe (AtChat.Id.Id AtChat.Id.ChannelMessageId) ) { name : String }
channelNames local =
    SeqDict.values local.guilds
        |> List.concatMap (\guild -> SeqDict.toList guild.channels)
        |> List.map
            (\( channelId, channel ) -> ( ( channelId, Nothing ), { name = AtChat.ChannelName.toString channel.name } ))
        |> SeqDict.fromList


{-| While writing in a box (the message box, or the one editing a message): the others see
"typing..." or that the message is being edited, told at most every 3 seconds.
-}
wroteInBox : App.Event AtChat.Types.UiId -> Maybe Int -> String -> Model -> ( Model, OutMsg )
wroteInBox event editedNumber text model =
    case model.state of
        LoggedIn data ->
            let
                now : Int
                now =
                    Maybe.map Time.posixToMillis event.time |> Maybe.withDefault model.now

                writing : Writing
                writing =
                    case editedNumber of
                        Just number ->
                            Edited number

                        Nothing ->
                            NewOne Nothing

                change : Maybe AtChat.Protocol.LocalChange
                change =
                    case opened data of
                        Just (OpenChannel guildOrDmId conversation) ->
                            Just (typingChange (Time.millisToPosix now) guildOrDmId writing conversation)

                        Just (OpenThread guildOrDmId _ conversation) ->
                            Just (typingChange (Time.millisToPosix now) guildOrDmId writing conversation)

                        Nothing ->
                            Nothing
            in
            case change of
                Just change2 ->
                    if now - model.lastTypingSent >= 3000 && String.trim text /= "" then
                        changeLocally (Time.millisToPosix now) change2 data { model | lastTypingSent = now }
                            |> Tuple.mapSecond host

                    else
                        ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


typingChange : Time.Posix -> AtChat.Id.GuildOrDmId -> Writing -> Conversation messageId -> AtChat.Protocol.LocalChange
typingChange time guildOrDmId writing conversation =
    case writing of
        Edited id ->
            AtChat.Protocol.Local_MemberEditTyping
                time
                (AtChat.Id.GuildOrDmId guildOrDmId)
                (conversation.route (AtChat.Id.fromInt id))

        NewOne _ ->
            AtChat.Protocol.Local_MemberTyping time ( AtChat.Id.GuildOrDmId guildOrDmId, conversation.threadRoute )


{-| The login form's button, or Enter in its box.
-}
submit : Model -> ( Model, OutMsg )
submit model =
    case model.state of
        LoginForm (EnterEmail _) ->
            case AtChat.EmailAddress.fromString (String.trim model.email) of
                Just email ->
                    send
                        (AtChat.Protocol.GetLoginTokenRequest email)
                        { model | state = LoginForm (EnterCode email Nothing), code = "" }
                        |> Tuple.mapSecond (emptyInput AtChat.Types.CodeInput)

                Nothing ->
                    ( { model | state = LoginForm (EnterEmail (Just "That isn't an email address.")) }, NoOutMsg )

        LoginForm (EnterCode _ _) ->
            sendCode AtChat.Protocol.LoginWithTokenRequest model

        LoginForm (EnterTwoFactorCode _) ->
            sendCode AtChat.Protocol.LoginWithTwoFactorRequest model

        LoginForm (EnterName _) ->
            case AtChat.PersonName.fromString (String.trim model.name) of
                Ok name ->
                    send
                        (AtChat.Protocol.FinishUserCreationRequest
                            AtChat.Protocol.InitialLoadRequested_None
                            name
                            userAgent
                        )
                        model
                        |> Tuple.mapSecond host

                Err error ->
                    ( { model | state = LoginForm (EnterName (Just error)) }, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoggedIn _ ->
            ( model, NoOutMsg )


sendCode :
    (AtChat.Protocol.InitialLoadRequest -> Int -> AtChat.UserAgent.UserAgent -> AtChat.Protocol.ToBackend)
    -> Model
    -> ( Model, OutMsg )
sendCode toBackend model =
    case String.toInt (String.filter Char.isDigit model.code) of
        Just code ->
            send (toBackend AtChat.Protocol.InitialLoadRequested_None code userAgent) model |> Tuple.mapSecond host

        Nothing ->
            ( { model | state = mapLoginError "The code is the number in the email." model.state }, NoOutMsg )



-- END-TO-END ENCRYPTION


{-| What at-chat's website feeds HKDF, with the X25519 shared secret (its encryption_to_js
port, elm-pkg-js/stuff.js).
-}
e2eeInfo : Bytes
e2eeInfo =
    Bytes.Encode.encode (Bytes.Encode.string "at-chat dm e2ee v1")


zeros : Int -> Bytes
zeros count =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.repeat count (Bytes.Encode.unsignedInt8 0)))


{-| The AES key of the conversation with someone: HKDF-SHA256 of the X25519 secret this
account's private key and their public key share.
-}
deriveDmKey : String -> AtChat.X25519.PublicKey -> Maybe Bytes
deriveDmKey privateKeyText otherPublicKey =
    case AtChat.X25519.privateKeyFromString privateKeyText of
        Ok privateKey ->
            AtChat.X25519.sharedSecret privateKey otherPublicKey
                |> Maybe.map
                    (\secret ->
                        Sha256.hkdf { salt = zeros 32, info = e2eeInfo } (AtChat.X25519.sharedSecretToBytes secret)
                    )

        Err _ ->
            Nothing


decryptContent : Bytes -> AtChat.Encryption.EncryptedData Content -> Maybe Content
decryptContent keyBytes (AtChat.Encryption.EncryptedData data) =
    AesGcm.key keyBytes
        |> Maybe.andThen (\key -> AesGcm.decrypt key data)
        |> Maybe.andThen
            (\bytes ->
                AtChat.Serialize.decodeFromBytesWithoutVersion AtChat.Message.contentAndEmbedsCodec bytes
                    |> Result.toMaybe
            )


{-| A conversation's encrypted messages decrypted.
-}
type alias Decrypted =
    SeqDict (AtChat.Encryption.EncryptedData Content) (Maybe Content)


{-| The open conversation's; none for a channel.
-}
decryptedIn : LoggedInData -> Model -> Decrypted
decryptedIn data model =
    opened data
        |> Maybe.andThen openDm
        |> Maybe.map (\otherUserId -> decryptedWith otherUserId model)
        |> Maybe.withDefault SeqDict.empty


decryptedWith : AtChat.Id.Id AtChat.Id.UserId -> Model -> Decrypted
decryptedWith otherUserId model =
    SeqDict.get (AtChat.Id.toInt otherUserId) model.decrypted |> Maybe.withDefault SeqDict.empty


{-| An encrypted message as the plain one it decrypts to, once it has been.
-}
readable :
    Decrypted
    -> AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
    -> AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
readable decrypted message =
    case message of
        AtChat.Message.EncryptedUserTextMessage data ->
            case SeqDict.get data.content decrypted of
                Just (Just content) ->
                    AtChat.Message.UserTextMessage
                        { createdAt = data.createdAt
                        , createdBy = data.createdBy
                        , content = content
                        , reactions = data.reactions
                        , editedAt = data.editedAt
                        , repliedTo = data.repliedTo
                        , drawings = data.drawings
                        }

                Just Nothing ->
                    message

                Nothing ->
                    message

        AtChat.Message.UserTextMessage _ ->
            message

        AtChat.Message.UserJoinedMessage _ _ _ _ ->
            message

        AtChat.Message.DeletedMessage _ ->
            message

        AtChat.Message.CallStarted _ ->
            message

        AtChat.Message.GameStarted _ ->
            message


encryptedContent :
    AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) channelId
    -> Maybe (AtChat.Encryption.EncryptedData Content)
encryptedContent message =
    case message of
        AtChat.Message.EncryptedUserTextMessage data ->
            Just data.content

        AtChat.Message.UserTextMessage _ ->
            Nothing

        AtChat.Message.UserJoinedMessage _ _ _ _ ->
            Nothing

        AtChat.Message.DeletedMessage _ ->
            Nothing

        AtChat.Message.CallStarted _ ->
            Nothing

        AtChat.Message.GameStarted _ ->
            Nothing


{-| The other person of an open direct message.
-}
openDm : Open -> Maybe (AtChat.Id.Id AtChat.Id.UserId)
openDm open =
    let
        dm : AtChat.Id.GuildOrDmId -> Maybe (AtChat.Id.Id AtChat.Id.UserId)
        dm guildOrDmId =
            case guildOrDmId of
                AtChat.Id.GuildOrDmId_Dm { otherUserId } ->
                    Just otherUserId

                AtChat.Id.GuildOrDmId_Guild _ ->
                    Nothing
    in
    case open of
        OpenChannel guildOrDmId _ ->
            dm guildOrDmId

        OpenThread guildOrDmId _ _ ->
            dm guildOrDmId


{-| Whether the open direct message is end-to-end encrypted.
-}
isEncrypted : AtChat.LocalState.LocalState -> AtChat.Id.Id AtChat.Id.UserId -> Bool
isEncrypted local otherUserId =
    case SeqDict.get otherUserId local.dmChannels |> Maybe.map .e2ee of
        Just (AtChat.DmChannel.E2eeEnabled _) ->
            True

        Just (AtChat.DmChannel.E2eeDisabled _) ->
            False

        Just (AtChat.DmChannel.E2eeRequestedBy _) ->
            False

        Just (AtChat.DmChannel.E2eeDeclinedBy _) ->
            False

        Nothing ->
            False


{-| The open direct message's AES key: from dmKeys, or worked out now if the private key is
known.
-}
dmKey : AtChat.LocalState.LocalState -> AtChat.Id.Id AtChat.Id.UserId -> Model -> Maybe Bytes
dmKey local otherUserId model =
    case SeqDict.get (AtChat.Id.toInt otherUserId) model.dmKeys of
        Just key ->
            Just key

        Nothing ->
            Maybe.map2 deriveDmKey
                model.privateKey
                (SeqDict.get otherUserId (AtChat.User.allUsers local.localUser) |> Maybe.andThen .publicKey)
                |> Maybe.andThen identity


{-| Decrypts the open conversation's encrypted messages that aren't yet, and keeps its key.
-}
withE2ee : ( Model, OutMsg ) -> ( Model, OutMsg )
withE2ee ( model, outMsg ) =
    case model.state of
        LoggedIn data ->
            let
                local : AtChat.LocalState.LocalState
                local =
                    AtChat.Local.model data.local
            in
            case opened data |> Maybe.andThen (\open -> Maybe.map (Tuple.pair open) (openDm open)) of
                Just ( open, otherUserId ) ->
                    case dmKey local otherUserId model of
                        Just key ->
                            let
                                before : Decrypted
                                before =
                                    decryptedWith otherUserId model

                                encrypted : List (AtChat.Encryption.EncryptedData Content)
                                encrypted =
                                    (case open of
                                        OpenChannel _ conversation ->
                                            AtChat.MessageArray.toList conversation.messages
                                                |> List.filterMap (\( _, message ) -> encryptedContent message)

                                        OpenThread _ root conversation ->
                                            (Maybe.andThen (\rootData -> encryptedContent rootData.message) root
                                                |> Maybe.map List.singleton
                                                |> Maybe.withDefault []
                                            )
                                                ++ (AtChat.MessageArray.toList conversation.messages
                                                        |> List.filterMap (\( _, message ) -> encryptedContent message)
                                                   )
                                    )
                                        |> List.filter (\content -> not (SeqDict.member content before))
                            in
                            ( { model
                                | dmKeys = SeqDict.insert (AtChat.Id.toInt otherUserId) key model.dmKeys
                                , decrypted =
                                    if List.isEmpty encrypted then
                                        model.decrypted

                                    else
                                        SeqDict.insert
                                            (AtChat.Id.toInt otherUserId)
                                            (List.foldl
                                                (\content -> SeqDict.insert content (decryptContent key content))
                                                before
                                                encrypted
                                            )
                                            model.decrypted
                              }
                            , outMsg
                            )

                        Nothing ->
                            ( model, outMsg )

                Nothing ->
                    ( model, outMsg )

        CheckingLogin ->
            ( model, outMsg )

        LoginForm _ ->
            ( model, outMsg )


{-| Once this account accepts encryption, the server hands back the conversation's messages
written so far, for the website to encrypt and send back: this does the same.
-}
encryptOldMessages : AtChat.Protocol.LocalChange -> Model -> ( Model, OutMsg )
encryptOldMessages localChange model =
    case model.state of
        LoggedIn data ->
            case localChange of
                AtChat.Protocol.Local_AcceptE2ee _ _ (AtChat.UserSession.FilledInByBackend conversations) ->
                    let
                        local : AtChat.LocalState.LocalState
                        local =
                            AtChat.Local.model data.local

                        encryptConversation :
                            ( AtChat.Id.Viewing_DmId, AtChat.Protocol.ChannelDataToEncrypt )
                            -> ( Model, List Effect )
                            -> ( Model, List Effect )
                        encryptConversation ( dmId, conversation ) ( model1, effects ) =
                            case dmKey local dmId.otherUserId model1 of
                                Just key ->
                                    let
                                        messages : List ( AtChat.Id.ThreadRouteWithMessage, Content )
                                        messages =
                                            List.map
                                                (\( messageId, content ) ->
                                                    ( AtChat.Id.NoThreadWithMessage messageId, content )
                                                )
                                                (SeqDict.toList conversation.channel)
                                                ++ List.concatMap
                                                    (\( threadId, thread ) ->
                                                        List.map
                                                            (\( messageId, content ) ->
                                                                ( AtChat.Id.ViewThreadWithMessage threadId messageId
                                                                , content
                                                                )
                                                            )
                                                            (SeqDict.toList thread)
                                                    )
                                                    (SeqDict.toList conversation.threads)

                                        ( encrypted, model2 ) =
                                            List.foldl
                                                (\( route, content ) ( list, model3 ) ->
                                                    let
                                                        ( iv, model4 ) =
                                                            nextIv model3
                                                    in
                                                    ( ( route
                                                      , fileHashes content
                                                      , encryptWith
                                                            key
                                                            iv
                                                            (AtChat.Serialize.encodeToBytesWithoutVersion
                                                                AtChat.Message.contentAndEmbedsCodec
                                                                content
                                                            )
                                                      )
                                                        :: list
                                                    , model4
                                                    )
                                                )
                                                ( [], model1 )
                                                messages

                                        ( model5, newEffects ) =
                                            case model2.state of
                                                LoggedIn data2 ->
                                                    changeLocally
                                                        (Time.millisToPosix model2.now)
                                                        (AtChat.Protocol.Local_EncryptOldMessages
                                                            dmId
                                                            (List.reverse encrypted)
                                                        )
                                                        data2
                                                        model2

                                                CheckingLogin ->
                                                    ( model2, [] )

                                                LoginForm _ ->
                                                    ( model2, [] )
                                    in
                                    ( model5, effects ++ newEffects )

                                Nothing ->
                                    ( model1, effects )
                    in
                    SeqDict.toList conversations
                        |> List.foldl encryptConversation ( model, [] )
                        |> Tuple.mapSecond host

                _ ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


fileHashes : Content -> SeqSet AtChat.FileStatus.FileHash
fileHashes content =
    SeqDict.values content.attachedFiles
        |> List.filterMap
            (\attachment ->
                case attachment of
                    AtChat.FileStatus.Stored file ->
                        Just file.fileHash

                    AtChat.FileStatus.PeerToPeer _ ->
                        Nothing
            )
        |> SeqSet.fromList


{-| Accepting, declining or cancelling the open direct message's encryption request.
-}
e2eeChange : (AtChat.Id.Viewing_DmId -> AtChat.Protocol.LocalChange) -> Model -> ( Model, OutMsg )
e2eeChange change model =
    case model.state of
        LoggedIn data ->
            case opened data |> Maybe.andThen openDm of
                Just otherUserId ->
                    changeLocally
                        (Time.millisToPosix model.now)
                        (change { otherUserId = otherUserId })
                        data
                        { model | privateKeyError = Nothing }
                        |> Tuple.mapSecond host

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| 12 bytes no other message of this key has had: an HMAC of this app's counter under this
connection's random id (GCM needs an IV used once, not a secret one).
-}
nextIv : Model -> ( Bytes, Model )
nextIv model =
    let
        mac : Bytes
        mac =
            Sha256.hmacSha256
                (Bytes.Encode.encode (Bytes.Encode.string (Maybe.withDefault "" model.clientId)))
                (Bytes.Encode.encode
                    (Bytes.Encode.sequence
                        [ Bytes.Encode.string (String.fromInt model.ivCounter ++ " " ++ String.fromInt model.now) ]
                    )
                )
    in
    ( Bytes.Decode.decode (Bytes.Decode.bytes 12) mac |> Maybe.withDefault (zeros 12)
    , { model | ivCounter = model.ivCounter + 1 }
    )


encryptWith : Bytes -> Bytes -> Bytes -> AtChat.Encryption.EncryptedData a
encryptWith keyBytes iv plainBytes =
    case AesGcm.key keyBytes of
        Just key ->
            AtChat.Encryption.EncryptedData (AesGcm.encrypt key iv plainBytes)

        Nothing ->
            AtChat.Encryption.EncryptedData plainBytes


{-| A new message, reply or edit in an encrypted direct message, the way the website sends
one: the content encrypted with elm-serialize's codec, and a line for the push
notification, encrypted too.
-}
encryptedChange :
    Time.Posix
    -> AtChat.Effect.Time.Zone
    -> AtChat.LocalState.LocalState
    -> Bytes
    -> AtChat.Id.Id AtChat.Id.UserId
    -> NonemptyString
    -> SeqDict (AtChat.Id.Id AtChat.FileStatus.FileId) AtChat.FileStatus.Attachment
    -> Writing
    -> Conversation messageId
    -> Model
    -> ( AtChat.Protocol.LocalChange, Model )
encryptedChange time timeZone local key otherUserId text files writing conversation model =
    let
        richText : Nonempty (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
        richText =
            AtChat.RichText.fromNonemptyString timeZone (AtChat.User.allUsers local.localUser) (channelNames local) text

        editing :
            Maybe
                ( Int
                , AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
                )
        editing =
            case writing of
                Edited id ->
                    AtChat.MessageArray.get (AtChat.Id.fromInt id) conversation.messages |> Maybe.map (Tuple.pair id)

                NewOne _ ->
                    Nothing

        content : Content
        content =
            { content = richText
            , embeds = Array.empty
            , attachedFiles =
                case Maybe.map (\( _, message ) -> readable (decryptedWith otherUserId model) message) editing of
                    Just (AtChat.Message.UserTextMessage message) ->
                        message.content.attachedFiles

                    _ ->
                        files
            }

        ( iv, model2 ) =
            nextIv model

        ( notificationIv, model3 ) =
            nextIv model2

        encrypted : AtChat.Encryption.EncryptedData Content
        encrypted =
            encryptWith
                key
                iv
                (AtChat.Serialize.encodeToBytesWithoutVersion AtChat.Message.contentAndEmbedsCodec content)

        new : Maybe (AtChat.Id.Id messageId) -> AtChat.Protocol.LocalChange
        new replyTo =
            AtChat.Protocol.Local_SendEncryptedMessage
                time
                { otherUserId = otherUserId }
                (SeqDict.values files
                    |> List.filterMap
                        (\attachment ->
                            case attachment of
                                AtChat.FileStatus.Stored file ->
                                    Just file.fileHash

                                AtChat.FileStatus.PeerToPeer _ ->
                                    Nothing
                        )
                    |> SeqSet.fromList
                )
                encrypted
                (encryptWith
                    key
                    notificationIv
                    (Bytes.Encode.encode
                        (Bytes.Encode.string (String.left 200 (plainText local (Nonempty.toList richText))))
                    )
                )
                (conversation.replyRoute replyTo)
    in
    ( case writing of
        NewOne replyTo ->
            new (Maybe.map AtChat.Id.fromInt replyTo)

        Edited id ->
            AtChat.Protocol.Local_SendEncryptedEditMessage
                time
                { otherUserId = otherUserId }
                (conversation.route (AtChat.Id.fromInt id))
                (case Maybe.map Tuple.second editing of
                    Just (AtChat.Message.EncryptedUserTextMessage message) ->
                        message.fileHashes

                    _ ->
                        SeqSet.empty
                )
                encrypted
    , model3
    )



-- ATTACHMENTS


{-| The biggest file at-chat takes (its FileStatus.maxUploadSize).
-}
maxUploadSize : Int
maxUploadSize =
    100 * 1024 * 1024


{-| A file picked in the file picker (FilePicker.elm), to go with the message being written:
it is uploaded now, encrypted first in an encrypted direct message, and [!n] goes in the text
where it is.
-}
filePicked :
    { name : String, mimeType : String, bytes : LargeData Bytes, imageSize : Maybe ( Int, Int ) }
    -> Model
    -> ( Model, OutMsg )
filePicked file model =
    case model.state of
        LoggedIn data ->
            case opened data of
                Just open ->
                    let
                        local : AtChat.LocalState.LocalState
                        local =
                            AtChat.Local.model data.local

                        composer : Composer
                        composer =
                            composerOf data

                        number : Int
                        number =
                            (SeqDict.keys composer.attachments |> List.maximum |> Maybe.withDefault 0) + 1

                        size : Int
                        size =
                            LargeData.width file.bytes

                        reference : String
                        reference =
                            "[!" ++ String.fromInt number ++ "]"

                        draft : String
                        draft =
                            if
                                String.isEmpty composer.draft
                                    || String.endsWith " " composer.draft
                                    || String.endsWith "\n" composer.draft
                            then
                                composer.draft ++ reference

                            else
                                composer.draft ++ " " ++ reference

                        attach : Maybe Bytes -> UploadState -> List Request -> ( Model, OutMsg )
                        attach key state requests =
                            ( mapLoggedIn
                                (mapComposer
                                    (\before ->
                                        { before
                                            | draft = draft
                                            , attachments =
                                                SeqDict.insert
                                                    number
                                                    { name = file.name
                                                    , mimeType = file.mimeType
                                                    , size = size
                                                    , imageSize = file.imageSize
                                                    , key = key
                                                    , upload = model.uploadCounter
                                                    , state = state
                                                    }
                                                    before.attachments
                                        }
                                    )
                                )
                                { model | uploadCounter = model.uploadCounter + 1 }
                            , Do
                                { noActions
                                    | requests = requests
                                    , setText = [ ( AtChat.Types.MessageInput, textAtEnd draft ) ]
                                    , focus = Just AtChat.Types.MessageInput
                                    , scroll = FollowNewMessages model
                                }
                            )

                        -- Nothing when it isn't encrypted; Just Nothing without the key.
                        encryption : Maybe (Maybe Bytes)
                        encryption =
                            case openDm open of
                                Just otherUserId ->
                                    if isEncrypted local otherUserId then
                                        Just (dmKey local otherUserId model)

                                    else
                                        Nothing

                                Nothing ->
                                    Nothing
                    in
                    if size > maxUploadSize then
                        attach Nothing (UploadFailed "It is bigger than 100 MB") []

                    else
                        case encryption of
                            Just (Just conversationKey) ->
                                let
                                    key : Bytes
                                    key =
                                        fileKey conversationKey model
                                in
                                attach
                                    (Just key)
                                    Encrypting
                                    [ ShieldFile model.uploadCounter
                                        { key = key
                                        , iv =
                                            Sha256.hmacSha256 key (Bytes.Encode.encode (Bytes.Encode.string "iv"))
                                                |> firstBytes 12
                                        }
                                        file.bytes
                                    ]

                            Just Nothing ->
                                ( { model
                                    | privateKeyError =
                                        Just
                                            "Enter your private key to send files in this encrypted conversation."
                                  }
                                , NoOutMsg
                                )

                            Nothing ->
                                attach
                                    Nothing
                                    Uploading
                                    [ Upload model.uploadCounter
                                        { url = fileDomain ++ "/file/upload"
                                        , headers = ( "Content-Type", file.mimeType ) :: cookieHeader model
                                        , body = file.bytes
                                        }
                                    ]

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| A file's own key, for an encrypted direct message: made from the conversation's key, which
nobody else has, and what makes this file different from every other one this app sent.
-}
fileKey : Bytes -> Model -> Bytes
fileKey conversationKey model =
    Sha256.hmacSha256
        conversationKey
        (Bytes.Encode.encode
            (Bytes.Encode.string
                ("file "
                    ++ String.fromInt model.uploadCounter
                    ++ " "
                    ++ String.fromInt model.now
                    ++ " "
                    ++ Maybe.withDefault "" model.clientId
                )
            )
        )


firstBytes : Int -> Bytes -> Bytes
firstBytes count bytes =
    Bytes.Decode.decode (Bytes.Decode.bytes count) bytes |> Maybe.withDefault (zeros count)


fileDomain : String
fileDomain =
    "https://at-chat.app"


{-| Uploads are the logged in user's: the server knows them by the session cookie.
-}
cookieHeader : Model -> List ( String, String )
cookieHeader model =
    case model.sessionCookie of
        Just cookie ->
            [ ( "Cookie", cookie ) ]

        Nothing ->
            []


{-| A worker's answer to a `ShieldFile`: the file encrypted, to upload.
-}
gotShieldedFile : Int -> Maybe (LargeData Bytes) -> Model -> ( Model, OutMsg )
gotShieldedFile upload result model =
    case result of
        Just cipherText ->
            ( setUploadState upload Uploading model
            , Do
                { noActions
                    | requests =
                        [ Upload upload
                            { url = fileDomain ++ "/file/upload-encrypted"
                            , headers = ( "Content-Type", "application/octet-stream" ) :: cookieHeader model
                            , body =
                                -- No thumbnail: its length, 0, then the file.
                                Bytes.Encode.sequence
                                    [ Bytes.Encode.unsignedInt32 Bytes.BE 0
                                    , Bytes.Encode.bytes (LargeData.get cipherText)
                                    ]
                                    |> Bytes.Encode.encode
                                    |> LargeData.set
                            }
                        ]
                }
            )

        Nothing ->
            ( setUploadState upload (UploadFailed "It couldn't be encrypted") model, NoOutMsg )


{-| The server's answer to an `Upload`: where the file is now.
-}
gotUploadResponse : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, OutMsg )
gotUploadResponse upload result model =
    ( setUploadState
        upload
        (case result of
            Ok response ->
                case
                    Effect.bodyToString response.body
                        |> Maybe.andThen
                            (\text ->
                                Json.Decode.decodeString (Json.Decode.field "hash" Json.Decode.string) text
                                    |> Result.toMaybe
                            )
                of
                    Just hash ->
                        if response.status >= 200 && response.status < 300 then
                            Uploaded (AtChat.FileStatus.fileHash hash)

                        else
                            UploadFailed ("The server said " ++ String.fromInt response.status)

                    Nothing ->
                        UploadFailed ("The server said " ++ String.fromInt response.status)

            Err error ->
                UploadFailed (Effect.httpErrorToString error)
        )
        model
    , NoOutMsg
    )


setUploadState : Int -> UploadState -> Model -> Model
setUploadState upload state model =
    mapLoggedIn
        (\data ->
            { data
                | composers =
                    SeqDict.map
                        (\_ composer ->
                            { composer
                                | attachments =
                                    SeqDict.map
                                        (\_ attachment ->
                                            if attachment.upload == upload then
                                                { attachment | state = state }

                                            else
                                                attachment
                                        )
                                        composer.attachments
                            }
                        )
                        data.composers
            }
        )
        model


{-| The message box's text without the places of these files.
-}
withoutAttachments : SeqDict Int Attachment -> String -> String
withoutAttachments attachments text =
    List.foldl
        (\number sofar -> String.replace ("[!" ++ String.fromInt number ++ "]") "" sofar)
        text
        (SeqDict.keys attachments)


{-| The files picked, once all are uploaded; Nothing while any isn't.
-}
readyAttachments : Composer -> Maybe (SeqDict (AtChat.Id.Id AtChat.FileStatus.FileId) AtChat.FileStatus.Attachment)
readyAttachments composer =
    SeqDict.toList composer.attachments
        |> List.foldr
            (\( number, attachment ) sofar ->
                case attachment.state of
                    Uploaded hash ->
                        Maybe.map
                            (\files ->
                                ( AtChat.Id.fromInt number
                                , AtChat.FileStatus.Stored
                                    { fileName = AtChat.FileName.fromString attachment.name
                                    , fileSize = attachment.size
                                    , metadata =
                                        Maybe.map
                                            (\( width, height ) ->
                                                AtChat.FileStatus.FileMetadata_Image
                                                    { imageSize = Coord.xy width height
                                                    , orientation = Nothing
                                                    , gpsLocation = Nothing
                                                    , cameraOwner = Nothing
                                                    , exposureTime = Nothing
                                                    , fNumber = Nothing
                                                    , focalLength = Nothing
                                                    , isoSpeedRating = Nothing
                                                    , make = Nothing
                                                    , model = Nothing
                                                    , software = Nothing
                                                    , userComment = Nothing
                                                    }
                                            )
                                            attachment.imageSize
                                    , contentType = AtChat.FileStatus.contentType attachment.mimeType
                                    , fileHash = hash
                                    , isEncrypted =
                                        case attachment.key of
                                            Just key ->
                                                AtChat.FileStatus.IsEncrypted
                                                    (AtChat.FileStatus.AesPrivateKey key)
                                                    AtChat.FileStatus.NoEncryptedThumbnail

                                            Nothing ->
                                                AtChat.FileStatus.IsNotEncrypted
                                    }
                                )
                                    :: files
                            )
                            sofar

                    Encrypting ->
                        Nothing

                    Uploading ->
                        Nothing

                    UploadFailed _ ->
                        Nothing
            )
            (Just [])
        |> Maybe.map SeqDict.fromList



-- PICTURES


{-| The largest an attached picture is decoded at, across and down.
-}
picturePixels : Int
picturePixels =
    600


{-| The addresses of the attached pictures in the conversation that is open, by message and
file number, and the addresses of the files to open in the web viewer.
-}
type alias AttachedFile =
    { fileId : Int, name : String, size : Int, pictureUrl : Maybe String, pictureKey : Maybe Bytes, url : Maybe String }


attachedFiles : AtChat.Message.Message messageId userId channelId -> List AttachedFile
attachedFiles message =
    case message of
        AtChat.Message.UserTextMessage data ->
            SeqDict.toList data.content.attachedFiles
                |> List.map
                    (\( fileId, attachment ) ->
                        case attachment of
                            AtChat.FileStatus.Stored file ->
                                let
                                    url : String
                                    url =
                                        "https://at-chat.app/file/"
                                            ++ String.fromInt (AtChat.FileStatus.contentTypeToInt file.contentType)
                                            ++ "/"
                                            ++ AtChat.FileStatus.fileHashToString file.fileHash

                                    picture : Maybe String
                                    picture =
                                        if isShownPicture file.contentType then
                                            case file.metadata of
                                                Just (AtChat.FileStatus.FileMetadata_Image { imageSize }) ->
                                                    if AtChat.FileStatus.hasThumbnailImage imageSize then
                                                        Just
                                                            ("https://at-chat.app/file/t/"
                                                                ++ AtChat.FileStatus.fileHashToString file.fileHash
                                                            )

                                                    else
                                                        Just url

                                                Just (AtChat.FileStatus.FileMetadata_Video _) ->
                                                    Just url

                                                Nothing ->
                                                    Just url

                                        else
                                            Nothing
                                in
                                case file.isEncrypted of
                                    AtChat.FileStatus.IsNotEncrypted ->
                                        { fileId = AtChat.Id.toInt fileId
                                        , name = AtChat.FileName.toString file.fileName
                                        , size = file.fileSize
                                        , pictureUrl = picture
                                        , pictureKey = Nothing
                                        , url = Just url
                                        }

                                    AtChat.FileStatus.IsEncrypted (AtChat.FileStatus.AesPrivateKey key) thumbnail ->
                                        -- Its ciphertext, as at-chat's service worker fetches it: the
                                        -- browser's thumbnail if it made one, else the whole file.
                                        { fileId = AtChat.Id.toInt fileId
                                        , name = AtChat.FileName.toString file.fileName
                                        , size = file.fileSize
                                        , pictureUrl =
                                            if isShownPicture file.contentType then
                                                case thumbnail of
                                                    AtChat.FileStatus.HasEncryptedThumbnail ->
                                                        Just
                                                            ("https://at-chat.app/file/t/"
                                                                ++ AtChat.FileStatus.fileHashToString file.fileHash
                                                            )

                                                    AtChat.FileStatus.NoEncryptedThumbnail ->
                                                        Just
                                                            ("https://at-chat.app/file/136/"
                                                                ++ AtChat.FileStatus.fileHashToString file.fileHash
                                                            )

                                            else
                                                Nothing
                                        , pictureKey = Just key
                                        , url = Nothing
                                        }

                            AtChat.FileStatus.PeerToPeer file ->
                                { fileId = AtChat.Id.toInt fileId
                                , name = AtChat.FileName.toString file.fileName
                                , size = file.fileSize
                                , pictureUrl = Nothing
                                , pictureKey = Nothing
                                , url = Nothing
                                }
                    )

        _ ->
            []


{-| Whether an attached file is shown as a picture. SVG isn't: nothing here draws it, so it is
a file link.
-}
isShownPicture : AtChat.FileStatus.ContentType -> Bool
isShownPicture contentType =
    (AtChat.FileStatus.contentTypeType contentType == AtChat.FileStatus.Image)
        && (contentType /= AtChat.FileStatus.contentType "image/svg+xml")


wantedPictures : Model -> List ( String, Maybe Bytes )
wantedPictures model =
    case model.state of
        LoggedIn data ->
            let
                decrypted : Decrypted
                decrypted =
                    decryptedIn data model

                pictures :
                    AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
                    -> List ( String, Maybe Bytes )
                pictures message =
                    attachedFiles (readable decrypted message)
                        |> List.filterMap (\file -> Maybe.map (\url -> ( url, file.pictureKey )) file.pictureUrl)

                fromConversation : Conversation messageId -> List ( String, Maybe Bytes )
                fromConversation conversation =
                    AtChat.MessageArray.toList conversation.messages
                        |> List.concatMap (\( _, message ) -> pictures message)

                local : AtChat.LocalState.LocalState
                local =
                    AtChat.Local.model data.local

                -- Guilds', and everyone's this account has a direct message with or sees a
                -- message of.
                icons : List ( String, Maybe Bytes )
                icons =
                    (List.map .icon (SeqDict.values local.guilds)
                        ++ List.map (userIcon local) (SeqDict.keys local.dmChannels)
                        ++ List.map (userIcon local) authors
                    )
                        |> List.filterMap (Maybe.map (\icon -> ( guildIconUrl icon, Nothing )))

                authorsOf : Conversation messageId -> List (AtChat.Id.Id AtChat.Id.UserId)
                authorsOf conversation =
                    AtChat.MessageArray.toList conversation.messages
                        |> List.filterMap (\( _, message ) -> messageAuthor message)

                authors : List (AtChat.Id.Id AtChat.Id.UserId)
                authors =
                    case opened data of
                        Just (OpenChannel _ conversation) ->
                            authorsOf conversation

                        Just (OpenThread _ root conversation) ->
                            (Maybe.andThen (\rootData -> messageAuthor rootData.message) root
                                |> Maybe.map List.singleton
                                |> Maybe.withDefault []
                            )
                                ++ authorsOf conversation

                        Nothing ->
                            []
            in
            icons
                ++ (case opened data of
                        Just (OpenChannel _ conversation) ->
                            fromConversation conversation

                        Just (OpenThread _ root conversation) ->
                            (Maybe.map (\{ message } -> pictures message) root |> Maybe.withDefault [])
                                ++ fromConversation conversation

                        Nothing ->
                            []
                   )

        CheckingLogin ->
            []

        LoginForm _ ->
            []


{-| Fetches the pictures the open conversation shows that aren't here, and forgets the others.
-}
withPictures : ( Model, OutMsg ) -> ( Model, OutMsg )
withPictures ( model, outMsg ) =
    let
        wanted : SeqDict String (Maybe Bytes)
        wanted =
            SeqDict.fromList (wantedPictures model)

        kept : SeqDict String { number : Int, state : PictureState, key : Maybe Bytes }
        kept =
            SeqDict.filter (\url _ -> SeqDict.member url wanted) model.pictures

        new : List ( String, Maybe Bytes )
        new =
            SeqDict.toList wanted |> List.filter (\( url, _ ) -> not (SeqDict.member url kept))

        numbered : List ( String, Int )
        numbered =
            List.indexedMap (\index ( url, _ ) -> ( url, model.pictureCounter + index )) new
    in
    ( { model
        | pictures =
            List.foldl
                (\( url, number ) ->
                    SeqDict.insert
                        url
                        { number = number
                        , state = PictureLoading
                        , key = SeqDict.get url wanted |> Maybe.andThen identity
                        }
                )
                kept
                numbered
        , pictureCounter = model.pictureCounter + List.length new
      }
    , case numbered of
        [] ->
            outMsg

        _ ->
            combine
                outMsg
                (Do { noActions | requests = List.map (\( url, number ) -> FetchPicture number url) numbered })
    )


pictureNumbered : Int -> Model -> Maybe { number : Int, state : PictureState, key : Maybe Bytes }
pictureNumbered number model =
    SeqDict.values model.pictures
        |> List.filter (\picture -> picture.number == number)
        |> List.head


setPicture : Int -> PictureState -> Model -> Model
setPicture number state model =
    { model
        | pictures =
            SeqDict.map
                (\_ picture ->
                    if picture.number == number then
                        { picture | state = state }

                    else
                        picture
                )
                model.pictures
    }


{-| The answer to a `FetchPicture`.
-}
gotPictureResponse : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, OutMsg )
gotPictureResponse number result model =
    case result of
        Ok response ->
            case pictureNumbered number model of
                Just picture ->
                    if response.status >= 200 && response.status < 300 then
                        ( model, Do { noActions | requests = [ DecodePicture number picture.key response.body ] } )

                    else
                        ( setPicture number PictureFailed model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Err _ ->
            ( setPicture number PictureFailed model, NoOutMsg )


{-| A worker's answer to a `DecodePicture`.
-}
gotPicture : Int -> Result String WebViewer.Picture.Picture -> Model -> ( Model, OutMsg )
gotPicture number result model =
    ( setPicture
        number
        (case result of
            Ok picture ->
                PictureLoaded (WebViewer.Picture.store picture)

            Err _ ->
                PictureFailed
        )
        model
    , hostAndScroll (FollowNewMessages model) []
    )



-- EVENTS (see App.Handlers)


onAppOpen : App.Event AtChat.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen event model =
    (case model.connection of
        Disconnected _ ->
            connect model |> Tuple.mapSecond host

        WaitingForId ->
            ( model, NoOutMsg )

        Connecting ->
            ( model, NoOutMsg )

        Connected ->
            ( model, NoOutMsg )

        Outdated _ ->
            ( model, NoOutMsg )
    )
        |> thenFocusMessageBox event


onAppClose : App.Event AtChat.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    -- The call goes on, but nobody should be heard without seeing that the microphone is on.
    if microphoneIsOn model then
        toggleMicrophone model

    else
        ( model, NoOutMsg )


mapLoggedIn : (LoggedInData -> LoggedInData) -> Model -> Model
mapLoggedIn change model =
    case model.state of
        LoggedIn data ->
            { model | state = LoggedIn (change data) }

        CheckingLogin ->
            model

        LoginForm _ ->
            model


{-| Clicks. Writing needs to know where this computer is (`utcOffsetMinutes`), for the
times in messages. Afterwards the message box has the focus again (`focusAfterClick`), so
that typing goes on.
-}
onClick : Maybe Int -> App.Event AtChat.Types.UiId -> AtChat.Types.UiId -> Model -> ( Model, OutMsg )
onClick utcOffsetMinutes event id model =
    let
        ( model2, outMsg ) =
            clicked utcOffsetMinutes event id (mapLoggedIn (forgetOnClick id) model)
    in
    case focusAfterClick event id model2 of
        Just box ->
            ( model2, focusUnlessFocused box outMsg )

        Nothing ->
            ( model2, outMsg )


{-| A click somewhere else takes back the first press of Delete, and the highlight of a jump.
-}
forgetOnClick : AtChat.Types.UiId -> LoggedInData -> LoggedInData
forgetOnClick id data =
    { data
        | confirmingDelete =
            if Maybe.map AtChat.Types.DeleteButton data.confirmingDelete == Just id then
                data.confirmingDelete

            else
                Nothing
        , highlighted = Nothing
    }


focusUnlessFocused : AtChat.Types.UiId -> OutMsg -> OutMsg
focusUnlessFocused box outMsg =
    case outMsg of
        NoOutMsg ->
            Do { noActions | focus = Just box }

        Do actions ->
            if actions.focus == Nothing then
                Do { actions | focus = Just box }

            else
                outMsg


thenFocusMessageBox : App.Event AtChat.Types.UiId -> ( Model, OutMsg ) -> ( Model, OutMsg )
thenFocusMessageBox event ( model, outMsg ) =
    if showsConversation event model then
        ( model, focusUnlessFocused AtChat.Types.MessageInput outMsg )

    else
        ( model, outMsg )


{-| Whether the window shows a conversation (in a narrow one, the list takes turns with it).
-}
showsConversation : App.Event AtChat.Types.UiId -> Model -> Bool
showsConversation event model =
    case model.state of
        LoggedIn data ->
            data.selected /= Nothing && (innerWidth event.size >= twoColumnsWidth || not model.showingSidebar)

        CheckingLogin ->
            False

        LoginForm _ ->
            False


{-| Which box has the focus after a click: the message box, or the one editing a message when
that message is clicked. Nothing where a box was clicked, where something else takes over
(the file picker, the web viewer), and for a scroll bar being dragged.
-}
focusAfterClick : App.Event AtChat.Types.UiId -> AtChat.Types.UiId -> Model -> Maybe AtChat.Types.UiId
focusAfterClick event id model =
    if
        keepsFocus id
            || event.focus
            == Just AtChat.Types.MessagesViewport
            || event.focus
            == Just AtChat.Types.SidebarViewport
    then
        Nothing

    else if showsConversation event model then
        case model.state of
            LoggedIn data ->
                case (composerOf data).editing of
                    Just edit ->
                        if id == AtChat.Types.MessageHover edit.number then
                            Just AtChat.Types.EditInput

                        else
                            Just AtChat.Types.MessageInput

                    Nothing ->
                        Just AtChat.Types.MessageInput

            CheckingLogin ->
                Nothing

            LoginForm _ ->
                Nothing

    else
        Nothing


keepsFocus : AtChat.Types.UiId -> Bool
keepsFocus id =
    case id of
        AtChat.Types.PictureButton _ _ ->
            True

        AtChat.Types.MessageLink _ ->
            True

        _ ->
            List.member id
                [ AtChat.Types.EmailInput
                , AtChat.Types.CodeInput
                , AtChat.Types.NameInput
                , AtChat.Types.MessageInput
                , AtChat.Types.EditInput
                , AtChat.Types.SearchInput
                , AtChat.Types.PrivateKeyInput
                , AtChat.Types.PrivateKeyButton
                , AtChat.Types.SubmitButton
                , AtChat.Types.StartOverButton
                , AtChat.Types.AttachButton
                ]


clicked : Maybe Int -> App.Event AtChat.Types.UiId -> AtChat.Types.UiId -> Model -> ( Model, OutMsg )
clicked utcOffsetMinutes event id model =
    case id of
        AtChat.Types.SubmitButton ->
            submit model

        AtChat.Types.StartOverButton ->
            ( { model | state = LoginForm (EnterEmail Nothing), code = "" }, NoOutMsg )

        AtChat.Types.ChannelButton guildId channelId ->
            select
                (AtChat.Id.GuildOrDmId_Guild
                    { guildId = AtChat.Id.fromInt guildId, channelId = AtChat.Id.fromInt channelId }
                )
                Nothing
                model

        AtChat.Types.DmButton otherUserId ->
            select (AtChat.Id.GuildOrDmId_Dm { otherUserId = AtChat.Id.fromInt otherUserId }) Nothing model

        AtChat.Types.ThreadListButton guildId channelId threadId ->
            select
                (AtChat.Id.GuildOrDmId_Guild
                    { guildId = AtChat.Id.fromInt guildId, channelId = AtChat.Id.fromInt channelId }
                )
                (Just (AtChat.Id.fromInt threadId))
                model

        AtChat.Types.DmThreadListButton otherUserId threadId ->
            select
                (AtChat.Id.GuildOrDmId_Dm { otherUserId = AtChat.Id.fromInt otherUserId })
                (Just (AtChat.Id.fromInt threadId))
                model

        AtChat.Types.BackButton ->
            case model.state of
                LoggedIn data ->
                    case ( data.selected, data.thread ) of
                        ( Just selected, Just _ ) ->
                            select selected Nothing model

                        ( Just _, Nothing ) ->
                            ( { model | showingSidebar = True }, NoOutMsg )

                        ( Nothing, _ ) ->
                            ( { model | showingSidebar = True }, NoOutMsg )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.OlderMessagesButton ->
            loadOlder model

        AtChat.Types.SendButton ->
            sendDraft utcOffsetMinutes event model

        AtChat.Types.CallButton ->
            toggleCall model

        AtChat.Types.MicrophoneButton ->
            toggleMicrophone model

        AtChat.Types.CallVideoButton number ->
            ( { model
                | bigCallVideo =
                    if model.bigCallVideo == Just number then
                        Nothing

                    else
                        Just number
              }
            , hostAndScroll (FollowNewMessages model) []
            )

        AtChat.Types.AttachButton ->
            case model.state of
                LoggedIn _ ->
                    ( model, Do { noActions | requests = [ PickFile ] } )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.RemoveAttachmentButton number ->
            case model.state of
                LoggedIn data ->
                    let
                        composer : Composer
                        composer =
                            composerOf data

                        draft : String
                        draft =
                            withoutAttachments
                                (SeqDict.filter (\key _ -> key == number) composer.attachments)
                                composer.draft
                    in
                    ( mapLoggedIn
                        (mapComposer
                            (\before ->
                                { before | draft = draft, attachments = SeqDict.remove number before.attachments }
                            )
                        )
                        model
                    , Do
                        { noActions
                            | setText = [ ( AtChat.Types.MessageInput, textAtEnd draft ) ]
                            , focus = Just AtChat.Types.MessageInput
                            , scroll = FollowNewMessages model
                        }
                    )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.CancelButton ->
            ( mapLoggedIn (mapComposer (\composer -> { composer | replyTo = Nothing })) model
            , hostAndScroll (FollowNewMessages model) []
            )

        AtChat.Types.SaveEditButton ->
            saveEdit utcOffsetMinutes event model

        AtChat.Types.CancelEditButton ->
            cancelEdit model

        AtChat.Types.MessageHover _ ->
            ( model, NoOutMsg )

        AtChat.Types.ReplyButton number ->
            ( mapLoggedIn (mapComposer (\composer -> { composer | replyTo = Just number })) model
            , hostAndScroll (FollowNewMessages model) []
            )

        AtChat.Types.ThreadButton number ->
            case model.state of
                LoggedIn data ->
                    case data.selected of
                        Just selected ->
                            select selected (Just (AtChat.Id.fromInt number)) model

                        Nothing ->
                            ( model, NoOutMsg )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.EditButton number ->
            startEditing utcOffsetMinutes event number model

        AtChat.Types.DeleteButton number ->
            case model.state of
                LoggedIn data ->
                    if data.confirmingDelete == Just number then
                        changeMessage AtChat.Protocol.Local_DeleteMessage
                            number
                            (mapLoggedIn (\data2 -> { data2 | confirmingDelete = Nothing }) model)

                    else
                        ( mapLoggedIn (\data2 -> { data2 | confirmingDelete = Just number }) model, NoOutMsg )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.QuickReaction number index ->
            case List.drop index quickReactions |> List.head of
                Just emoji ->
                    toggleReaction
                        number
                        (AtChat.Emoji.EmojiOrCustomEmoji_Emoji (AtChat.Emoji.UnicodeEmoji emoji))
                        model

                Nothing ->
                    ( model, NoOutMsg )

        AtChat.Types.ReactionButton number index ->
            case model.state of
                LoggedIn data ->
                    case List.drop index (reactionsOf number data) |> List.head of
                        Just ( emoji, _ ) ->
                            toggleReaction number emoji model

                        Nothing ->
                            ( model, NoOutMsg )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.PictureButton number fileId ->
            case model.state of
                LoggedIn data ->
                    let
                        files : List AttachedFile
                        files =
                            case opened data of
                                Just (OpenChannel _ conversation) ->
                                    AtChat.MessageArray.get (AtChat.Id.fromInt number) conversation.messages
                                        |> Maybe.map attachedFiles
                                        |> Maybe.withDefault []

                                Just (OpenThread _ root conversation) ->
                                    (AtChat.MessageArray.get (AtChat.Id.fromInt number) conversation.messages
                                        |> Maybe.map attachedFiles
                                        |> Maybe.withDefault []
                                    )
                                        ++ (Maybe.map (\{ message } -> attachedFiles message) root
                                                |> Maybe.withDefault []
                                           )

                                Nothing ->
                                    []
                    in
                    case List.filter (\file -> file.fileId == fileId) files |> List.filterMap .url |> List.head of
                        Just url ->
                            ( model, Do { noActions | openLink = Just url } )

                        Nothing ->
                            ( model, NoOutMsg )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.JumpButton _ repliedTo ->
            jumpTo utcOffsetMinutes event repliedTo model

        AtChat.Types.AuthorButton userId ->
            select (AtChat.Id.GuildOrDmId_Dm { otherUserId = AtChat.Id.fromInt userId }) Nothing model

        AtChat.Types.CopyButton number ->
            case model.state of
                LoggedIn data ->
                    let
                        local : AtChat.LocalState.LocalState
                        local =
                            AtChat.Local.model data.local

                        text : Maybe String
                        text =
                            case opened data of
                                Just (OpenChannel _ conversation) ->
                                    messageText
                                        (zone utcOffsetMinutes)
                                        local
                                        (decryptedIn data model)
                                        number
                                        conversation

                                Just (OpenThread _ _ conversation) ->
                                    messageText
                                        (zone utcOffsetMinutes)
                                        local
                                        (decryptedIn data model)
                                        number
                                        conversation

                                Nothing ->
                                    Nothing
                    in
                    ( model, Do { noActions | copy = text } )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.UnreadButton number ->
            -- Unread from this one on: the one before it was the last seen.
            changeMessage AtChat.Protocol.Local_SetLastViewed (number - 1) model

        AtChat.Types.SuggestionButton index ->
            insertSuggestion index event model

        AtChat.Types.NewMessagesButton ->
            ( mapLoggedIn (\data -> { data | scrolledUp = False, newBelow = 0 }) model
            , hostAndScroll ScrollToBottom []
            )

        AtChat.Types.EmailInput ->
            ( model, NoOutMsg )

        AtChat.Types.CodeInput ->
            ( model, NoOutMsg )

        AtChat.Types.NameInput ->
            ( model, NoOutMsg )

        AtChat.Types.MessageInput ->
            ( model, NoOutMsg )

        AtChat.Types.EditInput ->
            ( model, NoOutMsg )

        AtChat.Types.SearchInput ->
            ( model, NoOutMsg )

        AtChat.Types.PrivateKeyInput ->
            ( model, NoOutMsg )

        AtChat.Types.AcceptE2eeButton ->
            if model.privateKey == Nothing then
                ( { model | privateKeyError = Just "Enter your private key first." }, NoOutMsg )

            else
                e2eeChange
                    (\dmId ->
                        AtChat.Protocol.Local_AcceptE2ee
                            dmId
                            (Time.millisToPosix model.now)
                            AtChat.UserSession.EmptyPlaceholder
                    )
                    model

        AtChat.Types.DeclineE2eeButton ->
            e2eeChange AtChat.Protocol.Local_DeclineE2eeRequest model

        AtChat.Types.CancelE2eeButton ->
            e2eeChange AtChat.Protocol.Local_DeclineE2eeRequestAsInitiator model

        AtChat.Types.RequestE2eeButton ->
            e2eeChange AtChat.Protocol.Local_RequestE2ee model

        AtChat.Types.PrivateKeyButton ->
            case model.state of
                LoggedIn data ->
                    case
                        AtChat.User.privateKeyForAccount
                            model.privateKeyDraft
                            (AtChat.Local.model data.local).localUser.user
                    of
                        Ok _ ->
                            withE2ee
                                ( { model
                                    | privateKey = Just (String.trim model.privateKeyDraft)
                                    , privateKeyDraft = ""
                                    , privateKeyError = Nothing
                                    , dmKeys = SeqDict.empty
                                    , decrypted = SeqDict.empty
                                  }
                                , NoOutMsg
                                )

                        Err error ->
                            ( { model | privateKeyError = Just error }, NoOutMsg )

                CheckingLogin ->
                    ( model, NoOutMsg )

                LoginForm _ ->
                    ( model, NoOutMsg )

        AtChat.Types.SidebarViewport ->
            ( model, NoOutMsg )

        AtChat.Types.MessagesViewport ->
            ( model, NoOutMsg )

        AtChat.Types.MessageLink _ ->
            ( model, NoOutMsg )


{-| Keys the app uses before the focused box does; with `NoOutMsg` a key goes on to the box.

  - Enter sends, saves an edit or takes the chosen suggestion (Shift+Enter is a new line, and
    so is Enter inside a ``` block that isn't closed).
  - Up in the empty message box edits one's last message.
  - Escape closes the suggestions, then stops an edit or a reply, then leaves a thread (or a
    narrow window's conversation), then marks everything read.
  - Page Up and Page Down scroll the conversation.
  - Ctrl+K goes to the search box, where Enter opens the first match.

-}
onKey : Maybe Int -> App.Event AtChat.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey utcOffsetMinutes event press model =
    case model.state of
        LoggedIn data ->
            loggedInKey utcOffsetMinutes event press data model

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            if
                (press.key == Keyboard.Enter)
                    && not event.shift
                    && List.member
                        event.focus
                        [ Just AtChat.Types.EmailInput
                        , Just AtChat.Types.CodeInput
                        , Just AtChat.Types.NameInput
                        ]
            then
                submit model

            else
                ( model, NoOutMsg )


loggedInKey : Maybe Int -> App.Event AtChat.Types.UiId -> App.KeyPress -> LoggedInData -> Model -> ( Model, OutMsg )
loggedInKey utcOffsetMinutes event press data model =
    case
        Maybe.andThen
            (\mention -> suggestionKey event press (suggestions data mention) mention model)
            (mentionFocused event data)
    of
        Just handled ->
            handled

        Nothing ->
            let
                enter : Bool
                enter =
                    press.key == Keyboard.Enter && not event.shift

                page : Int
                page =
                    innerHeight event.size * 2 // 3
            in
            if event.ctrl && (press.key == Keyboard.Character "k" || press.key == Keyboard.Character "K") then
                ( { model | showingSidebar = True }, Do { noActions | focus = Just AtChat.Types.SearchInput } )

            else if press.key == Keyboard.PageUp then
                ( mapLoggedIn (\data2 -> { data2 | scrolledUp = True }) model, hostAndScroll (ScrollBy -page) [] )

            else if press.key == Keyboard.PageDown then
                ( model, hostAndScroll (ScrollBy page) [] )

            else if event.focus == Just AtChat.Types.SearchInput then
                searchKey utcOffsetMinutes event press model

            else if event.focus == Just AtChat.Types.PrivateKeyInput && enter then
                onClick utcOffsetMinutes event AtChat.Types.PrivateKeyButton model

            else if event.focus == Just AtChat.Types.EditInput && enter then
                if inCodeBlock AtChat.Types.EditInput event then
                    ( model, NoOutMsg )

                else
                    saveEdit utcOffsetMinutes event model

            else if event.focus == Just AtChat.Types.MessageInput && enter then
                if inCodeBlock AtChat.Types.MessageInput event then
                    ( model, NoOutMsg )

                else
                    sendDraft utcOffsetMinutes event model

            else if
                (event.focus == Just AtChat.Types.MessageInput)
                    && (press.key == Keyboard.ArrowUp)
                    && not event.shift
                    && not event.ctrl
                    && String.isEmpty (composerOf data).draft
            then
                editLast utcOffsetMinutes event model

            else if press.key == Keyboard.Escape then
                escape utcOffsetMinutes event data model

            else
                ( model, NoOutMsg )


{-| Whether the cursor of a box is inside a block of code that hasn't been closed, where Enter
is a new line.
-}
inCodeBlock : AtChat.Types.UiId -> App.Event AtChat.Types.UiId -> Bool
inCodeBlock box event =
    let
        state : TextInput.State
        state =
            boxText box event
    in
    modBy 2 (List.length (String.indexes "```" (String.left state.cursorPosition state.text))) == 1


boxText : AtChat.Types.UiId -> App.Event AtChat.Types.UiId -> TextInput.State
boxText box event =
    (Ui.getTextInputMultiline (UiId.AtChat box) event).input.current


escape : Maybe Int -> App.Event AtChat.Types.UiId -> LoggedInData -> Model -> ( Model, OutMsg )
escape utcOffsetMinutes event data model =
    let
        composer : Composer
        composer =
            composerOf data

        narrow : Bool
        narrow =
            innerWidth event.size < twoColumnsWidth

        backToBox : Model -> ( Model, OutMsg )
        backToBox model2 =
            ( model2, Do { noActions | focus = Just AtChat.Types.MessageInput, scroll = FollowNewMessages model } )
    in
    if data.selected == Nothing || (narrow && model.showingSidebar) then
        ( model, NoOutMsg )

    else if composer.editing /= Nothing then
        cancelEdit model

    else if composer.replyTo /= Nothing then
        backToBox (mapLoggedIn (mapComposer (\before -> { before | replyTo = Nothing })) model)

    else if data.confirmingDelete /= Nothing || data.highlighted /= Nothing then
        backToBox (mapLoggedIn (\before -> { before | confirmingDelete = Nothing, highlighted = Nothing }) model)

    else if data.thread /= Nothing || narrow then
        onClick utcOffsetMinutes event AtChat.Types.BackButton model

    else
        markRead data model


{-| Marks the open conversation read, taking the line over its new messages away.
-}
markRead : LoggedInData -> Model -> ( Model, OutMsg )
markRead data model =
    let
        newest : Maybe Int
        newest =
            case opened data of
                Just (OpenChannel _ conversation) ->
                    newestNumber conversation

                Just (OpenThread _ _ conversation) ->
                    newestNumber conversation

                Nothing ->
                    Nothing

        box : OutMsg
        box =
            Do { noActions | focus = Just AtChat.Types.MessageInput }
    in
    case ( previouslyViewed (AtChat.Local.model data.local), newest ) of
        ( Just viewed, Just last ) ->
            if viewed < last then
                changeMessage AtChat.Protocol.Local_SetLastViewed last model
                    |> Tuple.mapSecond (combine box)

            else
                ( model, box )

        _ ->
            ( model, box )


newestNumber : Conversation messageId -> Maybe Int
newestNumber conversation =
    AtChat.MessageArray.toList conversation.messages
        |> List.reverse
        |> List.head
        |> Maybe.map (\( id, _ ) -> AtChat.Id.toInt id)


{-| The last message seen before the open conversation was opened (or since it was marked):
the newer ones are under the "new" line. -1 means none of them was seen.
-}
previouslyViewed : AtChat.LocalState.LocalState -> Maybe Int
previouslyViewed local =
    let
        of_ : AtChat.UserSession.PreviouslyLastViewedMessage messageId -> Maybe Int
        of_ previous =
            case previous of
                AtChat.UserSession.PreviouslyLastViewedMessage id ->
                    Just (AtChat.Id.toInt id)

                AtChat.UserSession.DontCare ->
                    Nothing
    in
    case local.localUser.currentlyViewing of
        AtChat.UserSession.Viewing_Dm data ->
            of_ data.previouslyLastViewedMessage

        AtChat.UserSession.Viewing_DmThread data ->
            of_ data.previouslyLastViewedMessage

        AtChat.UserSession.Viewing_Channel data ->
            of_ data.previouslyLastViewedMessage

        AtChat.UserSession.Viewing_ChannelThread data ->
            of_ data.previouslyLastViewedMessage

        AtChat.UserSession.Viewing_DiscordDm _ ->
            Nothing

        AtChat.UserSession.Viewing_DiscordChannel _ ->
            Nothing

        AtChat.UserSession.Viewing_DiscordChannelThread _ ->
            Nothing

        AtChat.UserSession.Viewing_SlackChannel _ ->
            Nothing

        AtChat.UserSession.Viewing_SlackChannelThread _ ->
            Nothing

        AtChat.UserSession.Viewing_SlackDm _ ->
            Nothing

        AtChat.UserSession.Viewing_SlackDmThread _ ->
            Nothing

        AtChat.UserSession.Viewing_None ->
            Nothing

        AtChat.UserSession.Viewing_Overview ->
            Nothing


searchKey : Maybe Int -> App.Event AtChat.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
searchKey utcOffsetMinutes event press model =
    case model.state of
        LoggedIn data ->
            if press.key == Keyboard.Enter then
                case
                    List.filterMap
                        .id
                        (sidebarEntries Nothing (sidebarWidthFor event.size) data model (AtChat.Local.model data.local))
                        |> List.head
                of
                    Just first ->
                        onClick utcOffsetMinutes event first { model | search = "" }
                            |> Tuple.mapSecond
                                (combine (Do { noActions | setText = [ ( AtChat.Types.SearchInput, textAtEnd "" ) ] }))

                    Nothing ->
                        ( model, Do noActions )

            else if press.key == Keyboard.Escape then
                ( { model | search = "" }
                , Do
                    { noActions
                        | setText = [ ( AtChat.Types.SearchInput, textAtEnd "" ) ]
                        , focus =
                            Just
                                (if showsConversation event model then
                                    AtChat.Types.MessageInput

                                 else
                                    AtChat.Types.SearchInput
                                )
                    }
                )

            else
                ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )



-- SUGGESTIONS: a name typed after @ or #


{-| The suggestions of the focused box.
-}
mentionFocused : App.Event AtChat.Types.UiId -> LoggedInData -> Maybe Mention
mentionFocused event data =
    Maybe.andThen
        (\mention ->
            if event.focus == Just mention.box then
                Just mention

            else
                Nothing
        )
        data.mention


suggestionKey :
    App.Event AtChat.Types.UiId
    -> App.KeyPress
    -> List String
    -> Mention
    -> Model
    -> Maybe ( Model, OutMsg )
suggestionKey event press matches mention model =
    let
        count : Int
        count =
            List.length matches

        choose : Int -> ( Model, OutMsg )
        choose step =
            ( mapLoggedIn
                (\data -> { data | mention = Just { mention | chosen = modBy count (mention.chosen + step) } })
                model
            , Do noActions
            )
    in
    if count == 0 then
        Nothing

    else if press.key == Keyboard.ArrowUp then
        Just (choose -1)

    else if press.key == Keyboard.ArrowDown then
        Just (choose 1)

    else if (press.key == Keyboard.Enter && not event.shift) || press.key == Keyboard.Tab then
        Just (insertSuggestion mention.chosen event model)

    else if press.key == Keyboard.Escape then
        Just ( mapLoggedIn (\data -> { data | mention = Nothing }) model, hostAndScroll (FollowNewMessages model) [] )

    else
        Nothing


{-| The name being typed after @ or # just before the cursor, if any.
-}
mentionIn : AtChat.Types.UiId -> TextInput.State -> Maybe Mention
mentionIn box state =
    let
        before : String
        before =
            String.left state.cursorPosition state.text

        latest : Char -> Maybe ( Int, Char )
        latest trigger =
            String.indexes (String.fromChar trigger) before
                |> List.reverse
                |> List.head
                |> Maybe.map (\at -> ( at, trigger ))
    in
    if state.cursorSize /= 0 then
        Nothing

    else
        case List.filterMap latest [ '@', '#' ] |> List.sortBy (\( at, _ ) -> -at) |> List.head of
            Just ( at, trigger ) ->
                let
                    query : String
                    query =
                        String.dropLeft (at + 1) before

                    startsWord : Bool
                    startsWord =
                        at == 0 || List.member (String.slice (at - 1) at before) [ " ", "\n" ]
                in
                if startsWord && String.length query <= 32 && not (String.contains "\n" query) then
                    Just { box = box, at = at, trigger = trigger, query = query, chosen = 0 }

                else
                    Nothing

            Nothing ->
                Nothing


{-| The names that fit what is typed: people in the server (or in the direct message) after @,
the server's channels after #. Ones that start with it come first.
-}
suggestions : LoggedInData -> Mention -> List String
suggestions data mention =
    let
        local : AtChat.LocalState.LocalState
        local =
            AtChat.Local.model data.local

        names : List String
        names =
            case data.selected of
                Just (AtChat.Id.GuildOrDmId_Guild { guildId }) ->
                    case SeqDict.get guildId local.guilds of
                        Just guild ->
                            if mention.trigger == '@' then
                                List.map (userName local) (AtChat.MembersAndOwner.membersAndOwner guild.membersAndOwner)

                            else
                                SeqDict.values guild.channels
                                    |> List.filter (\channel -> channel.isArchived == Nothing)
                                    |> List.map (\channel -> AtChat.ChannelName.toString channel.name)

                        Nothing ->
                            []

                Just (AtChat.Id.GuildOrDmId_Dm { otherUserId }) ->
                    if mention.trigger == '@' then
                        userName local local.localUser.session.userId
                            :: (if otherUserId == local.localUser.session.userId then
                                    []

                                else
                                    [ userName local otherUserId ]
                               )

                    else
                        []

                Nothing ->
                    []

        rank : String -> Maybe Int
        rank name =
            if name == mention.query then
                Nothing

            else if String.startsWith mention.query name then
                Just 0

            else if String.startsWith (String.toLower mention.query) (String.toLower name) then
                Just 1

            else if String.contains (String.toLower mention.query) (String.toLower name) then
                Just 2

            else
                Nothing
    in
    names
        |> List.filterMap (\name -> Maybe.map (\found -> ( found, name )) (rank name))
        |> List.sortBy (\( found, name ) -> ( found, String.toLower name ))
        |> List.take maxSuggestions
        |> List.map Tuple.second


maxSuggestions : Int
maxSuggestions =
    8


{-| Puts the match at `index` where the name being typed is, in the box it is typed in.
-}
insertSuggestion : Int -> App.Event AtChat.Types.UiId -> Model -> ( Model, OutMsg )
insertSuggestion index event model =
    case model.state of
        LoggedIn data ->
            case
                Maybe.andThen
                    (\mention ->
                        List.drop index (suggestions data mention) |> List.head |> Maybe.map (Tuple.pair mention)
                    )
                    data.mention
            of
                Just ( mention, name ) ->
                    let
                        state : TextInput.State
                        state =
                            boxText mention.box event

                        start : String
                        start =
                            String.left mention.at state.text ++ String.fromChar mention.trigger ++ name ++ " "

                        filled : TextInput.State
                        filled =
                            { cursorPosition = String.length start
                            , cursorSize = 0
                            , text = start ++ String.dropLeft state.cursorPosition state.text
                            }
                    in
                    ( mapLoggedIn (\data2 -> setBoxText mention.box filled.text { data2 | mention = Nothing }) model
                    , Do
                        { noActions
                            | setText = [ ( mention.box, filled ) ]
                            , focus = Just mention.box
                            , scroll = FollowNewMessages model
                        }
                    )

                Nothing ->
                    ( model, NoOutMsg )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


{-| What the message box, or the box editing a message, has in it.
-}
setBoxText : AtChat.Types.UiId -> String -> LoggedInData -> LoggedInData
setBoxText box text data =
    if box == AtChat.Types.EditInput then
        mapComposer
            (\composer -> { composer | editing = Maybe.map (\edit -> { edit | text = text }) composer.editing })
            data

    else
        mapComposer (\composer -> { composer | draft = text }) data


{-| Typing in the message box, or in the one editing a message.
-}
typedInBox : App.Event AtChat.Types.UiId -> AtChat.Types.UiId -> String -> Model -> ( Model, OutMsg )
typedInBox event box text model =
    case model.state of
        LoggedIn data ->
            let
                before : Composer
                before =
                    composerOf data

                typed : LoggedInData
                typed =
                    setBoxText
                        box
                        text
                        { data | mention = mentionIn box (boxText box event), confirmingDelete = Nothing }

                -- Whether the box or the suggestions over it got taller or shorter: the
                -- conversation then keeps showing the newest message.
                moved : Bool
                moved =
                    boxSize event.size data box before
                        /= boxSize event.size typed box (composerOf typed)
                        || data.mention
                        /= typed.mention

                editedNumber : Maybe Int
                editedNumber =
                    if box == AtChat.Types.EditInput then
                        Maybe.map .number before.editing

                    else
                        Nothing
            in
            wroteInBox event editedNumber text { model | state = LoggedIn typed }
                |> (\( written, outMsg ) ->
                        if moved then
                            ( written, combine outMsg (hostAndScroll (FollowNewMessages model) []) )

                        else
                            ( written, outMsg )
                   )

        CheckingLogin ->
            ( model, NoOutMsg )

        LoginForm _ ->
            ( model, NoOutMsg )


boxSize : Coord Units.UiPixels -> LoggedInData -> AtChat.Types.UiId -> Composer -> Coord Units.UiPixels
boxSize windowSize data box composer =
    let
        local : AtChat.LocalState.LocalState
        local =
            AtChat.Local.model data.local
    in
    (if box == AtChat.Types.EditInput then
        editInput windowSize local (Maybe.map .text composer.editing |> Maybe.withDefault "")

     else
        messageInput "" windowSize local composer.draft
    )
        |> Ui.richTextInput
        |> Ui.size



-- SCROLLING (Main tells the app where its conversation is scrolled to)


{-| The conversation was scrolled: near the top, the messages before are asked for.
-}
messagesScrolled : { scrolled : Float, maxScroll : Float } -> Model -> ( Model, OutMsg )
messagesScrolled { scrolled, maxScroll } model =
    let
        scrolledUp : Bool
        scrolledUp =
            scrolled < maxScroll - 8

        placed : Model
        placed =
            mapLoggedIn
                (\data ->
                    { data
                        | scrolledUp = scrolledUp
                        , newBelow =
                            if scrolledUp then
                                data.newBelow

                            else
                                0
                    }
                )
                model
    in
    if scrolled <= 40 then
        loadOlder placed

    else
        ( placed, NoOutMsg )


{-| A link in a message's text that is for this app: a channel mention, or a hidden spoiler.
Nothing for any other link.
-}
openLink : String -> Model -> Maybe ( Model, OutMsg )
openLink url model =
    case String.split "/" url of
        [ "at-chat:channel", channelId ] ->
            case model.state of
                LoggedIn data ->
                    Maybe.andThen
                        (\id ->
                            SeqDict.toList (AtChat.Local.model data.local).guilds
                                |> List.filter (\( _, guild ) -> SeqDict.member (AtChat.Id.fromInt id) guild.channels)
                                |> List.head
                                |> Maybe.map
                                    (\( guildId, _ ) ->
                                        select
                                            (AtChat.Id.GuildOrDmId_Guild
                                                { guildId = guildId, channelId = AtChat.Id.fromInt id }
                                            )
                                            Nothing
                                            model
                                    )
                        )
                        (String.toInt channelId)

                CheckingLogin ->
                    Nothing

                LoginForm _ ->
                    Nothing

        [ "at-chat:spoiler", number ] ->
            Maybe.map
                (\message ->
                    ( mapLoggedIn (\data -> { data | revealed = SeqSet.insert message data.revealed }) model
                    , Do { noActions | focus = Just AtChat.Types.MessageInput }
                    )
                )
                (String.toInt number)

        _ ->
            Nothing


onSlide : App.Event AtChat.Types.UiId -> AtChat.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event AtChat.Types.UiId -> AtChat.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput event id text model =
    case id of
        AtChat.Types.EmailInput ->
            ( { model | email = text }, NoOutMsg )

        AtChat.Types.CodeInput ->
            ( { model | code = text }, NoOutMsg )

        AtChat.Types.NameInput ->
            ( { model | name = text }, NoOutMsg )

        AtChat.Types.MessageInput ->
            typedInBox event AtChat.Types.MessageInput text model

        AtChat.Types.EditInput ->
            typedInBox event AtChat.Types.EditInput text model

        AtChat.Types.SearchInput ->
            ( { model | search = text }, NoOutMsg )

        AtChat.Types.PrivateKeyInput ->
            ( { model | privateKeyDraft = text }, NoOutMsg )

        AtChat.Types.PrivateKeyButton ->
            ( model, NoOutMsg )

        AtChat.Types.AcceptE2eeButton ->
            ( model, NoOutMsg )

        AtChat.Types.DeclineE2eeButton ->
            ( model, NoOutMsg )

        AtChat.Types.CancelE2eeButton ->
            ( model, NoOutMsg )

        AtChat.Types.RequestE2eeButton ->
            ( model, NoOutMsg )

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

        AtChat.Types.AttachButton ->
            ( model, NoOutMsg )

        AtChat.Types.CallButton ->
            ( model, NoOutMsg )

        AtChat.Types.MicrophoneButton ->
            ( model, NoOutMsg )

        AtChat.Types.CallVideoButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.SaveEditButton ->
            ( model, NoOutMsg )

        AtChat.Types.CancelEditButton ->
            ( model, NoOutMsg )

        AtChat.Types.JumpButton _ _ ->
            ( model, NoOutMsg )

        AtChat.Types.AuthorButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.CopyButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.UnreadButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.SuggestionButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.NewMessagesButton ->
            ( model, NoOutMsg )

        AtChat.Types.RemoveAttachmentButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.CancelButton ->
            ( model, NoOutMsg )

        AtChat.Types.SidebarViewport ->
            ( model, NoOutMsg )

        AtChat.Types.MessagesViewport ->
            ( model, NoOutMsg )

        AtChat.Types.MessageLink _ ->
            ( model, NoOutMsg )

        AtChat.Types.MessageHover _ ->
            ( model, NoOutMsg )

        AtChat.Types.ReplyButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.ThreadButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.EditButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.DeleteButton _ ->
            ( model, NoOutMsg )

        AtChat.Types.QuickReaction _ _ ->
            ( model, NoOutMsg )

        AtChat.Types.ReactionButton _ _ ->
            ( model, NoOutMsg )

        AtChat.Types.PictureButton _ _ ->
            ( model, NoOutMsg )

        AtChat.Types.ThreadListButton _ _ _ ->
            ( model, NoOutMsg )

        AtChat.Types.DmThreadListButton _ _ ->
            ( model, NoOutMsg )



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen ]


{-| Only room for the window's border: what is in it goes to the screen's edge.
-}
windowPadding : Int
windowPadding =
    1


gap : Int
gap =
    6


sidebarWidth : Int
sidebarWidth =
    280


{-| Narrower than this, the list and the conversation take turns.
-}
twoColumnsWidth : Int
twoColumnsWidth =
    560


{-| How wide the list of servers and people is: a column beside the conversation, or the whole
window when it is narrow.
-}
sidebarWidthFor : Coord Units.UiPixels -> Int
sidebarWidthFor windowSize =
    if innerWidth windowSize >= twoColumnsWidth then
        sidebarWidth

    else
        innerWidth windowSize


{-| The login form's boxes (Main reads it to select text with the mouse).
-}
formInputStyle : TextInput.Style
formInputStyle =
    { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = Units.ui 260, masked = False }


{-| The box messages are written in: beside its buttons, and as tall as what is in it, up to
8 lines.
-}
messageInput : String -> Coord Units.UiPixels -> AtChat.LocalState.LocalState -> String -> Ui.RichTextInput UiId
messageInput placeholder windowSize local text =
    { id = UiId.AtChat AtChat.Types.MessageInput
    , width = Units.ui (max 60 (conversationWidth windowSize - 2 * buttonWidth - 2 * gap))
    , fontSize = Sprite.Small
    , minLines = 1
    , maxLines = 8
    , placeholder = placeholder
    , segments = inputSegments (AtChat.User.allUsers local.localUser) (channelNames local) text
    }


{-| The box a message is edited in, in the message's place.
-}
editInput : Coord Units.UiPixels -> AtChat.LocalState.LocalState -> String -> Ui.RichTextInput UiId
editInput windowSize local text =
    { id = UiId.AtChat AtChat.Types.EditInput
    , width = Units.ui (max 60 (conversationWidth windowSize - messageIconSize - 8))
    , fontSize = Sprite.Small
    , minLines = 1
    , maxLines = 16
    , placeholder = ""
    , segments = inputSegments (AtChat.User.allUsers local.localUser) (channelNames local) text
    }


{-| Where a message is in the list of the open conversation, and how tall the view of the list
is.
-}
messagePlace : Maybe Int -> Coord Units.UiPixels -> Int -> Model -> Maybe { top : Int, height : Int, viewHeight : Int }
messagePlace utcOffsetMinutes windowSize number model =
    case model.state of
        LoggedIn data ->
            let
                parts : ConversationParts
                parts =
                    conversationParts Nothing
                        windowSize
                        (zone utcOffsetMinutes)
                        (innerWidth windowSize < twoColumnsWidth)
                        data
                        (AtChat.Local.model data.local)
                        model
            in
            placeOf number parts.messagesHeight 0 parts.items

        CheckingLogin ->
            Nothing

        LoginForm _ ->
            Nothing


placeOf : Int -> Int -> Int -> List MessageItem -> Maybe { top : Int, height : Int, viewHeight : Int }
placeOf number viewHeight above items =
    case items of
        [] ->
            Nothing

        item :: rest ->
            let
                height : Int
                height =
                    Coord.yRaw (Ui.size item.view)
            in
            if item.number == Just number then
                Just { top = above, height = height, viewHeight = viewHeight }

            else
                placeOf number viewHeight (above + height + gap) rest


{-| As little scrolling as shows all of a message (the one being edited).
-}
showMessage : Maybe Int -> Coord Units.UiPixels -> Int -> Model -> Scroll
showMessage utcOffsetMinutes windowSize number model =
    case messagePlace utcOffsetMinutes windowSize number model of
        Just place ->
            ScrollToShow { top = place.top, bottom = place.top + place.height, height = place.viewHeight }

        Nothing ->
            NoScroll


{-| Goes to a message and marks it, a third of the way down the view. One from before what is
loaded needs older messages first.
-}
jumpTo : Maybe Int -> App.Event AtChat.Types.UiId -> Int -> Model -> ( Model, OutMsg )
jumpTo utcOffsetMinutes event number model =
    let
        marked : Model
        marked =
            mapLoggedIn (\data -> { data | highlighted = Just number, scrolledUp = True }) model
    in
    case messagePlace utcOffsetMinutes event.size number marked of
        Just place ->
            ( marked, hostAndScroll (ScrollTo (place.top - place.viewHeight // 3)) [] )

        Nothing ->
            loadOlder marked


{-| The size of the buttons beside the message box, in the title row and over a hovered message.
-}
buttonWidth : Int
buttonWidth =
    40


{-| As tall as the message box with one line in it, which is 4 UI pixels around that line.
-}
buttonHeight : Int
buttonHeight =
    Quantity.unwrap (Sprite.lineHeight Sprite.Small) + 8


buttonIconSize : Int
buttonIconSize =
    22


{-| A button `buttonWidth` wide, or wider if what it shows needs it, with that in its middle.
-}
sizedButton : AtChat.Types.UiId -> Ui.Element UiId -> Ui.Element UiId
sizedButton id content =
    Ui.button
        { id = UiId.AtChat id, pad = Ui.noPadding }
        (Ui.center { size = Coord.xy (max buttonWidth (Coord.xRaw (Ui.size content) + 16)) buttonHeight } content)


{-| A button of that size showing an icon.
-}
bigIconButton : Maybe DrawnOn -> AtChat.Types.UiId -> Color -> AtChat.Types.Icon -> Ui.Element UiId
bigIconButton screen id color icon =
    sizedButton id (iconOf screen buttonIconSize color icon)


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


{-| What drawing needs besides the model: what the last frame drew, and the display's scale.
-}
type alias DrawnOn =
    { lazyCache : Ui.LazyCache UiId, uiScale : Units.UiScale }


{-| One of at-chat's icons, this wide and high. With no screen (where only sizes are wanted) it
is a space as big, as an icon takes a while to draw.
-}
iconOf : Maybe DrawnOn -> Int -> Color -> AtChat.Types.Icon -> Ui.Element UiId
iconOf screen width color icon =
    case screen of
        Just { lazyCache, uiScale } ->
            Ui.lazy4 lazyCache iconPicture uiScale width color icon

        Nothing ->
            Ui.elWithSize
                { size = Coord.xy width width, pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                (\_ -> Ui.empty)


iconPicture : Units.UiScale -> Int -> Color -> AtChat.Types.Icon -> Ui.Element UiId
iconPicture uiScale width color icon =
    Drawing.smooth { width = width, tint = color, uiScale = uiScale }
        (case icon of
            AtChat.Types.ReplyIcon ->
                Assets.Drawings.sprite_Icon_reply

            AtChat.Types.HashtagIcon ->
                Assets.Drawings.sprite_Icon_hashtag

            AtChat.Types.PencilIcon ->
                Assets.Drawings.sprite_Icon_pencil

            AtChat.Types.CopyIcon ->
                Assets.Drawings.sprite_Icon_copyFilled

            AtChat.Types.BackwardIcon ->
                Assets.Drawings.sprite_Icon_backward

            AtChat.Types.DeleteIcon ->
                Assets.Drawings.sprite_Icon_delete

            AtChat.Types.AttachmentIcon ->
                Assets.Drawings.sprite_Icon_attachment

            AtChat.Types.SendIcon ->
                Assets.Drawings.sprite_Icon_sendMessage

            AtChat.Types.ArrowLeftIcon ->
                Assets.Drawings.sprite_Icon_arrowLeft

            AtChat.Types.CloseIcon ->
                Assets.Drawings.sprite_Icon_x

            AtChat.Types.PhoneIcon ->
                Assets.Drawings.sprite_Icon_phone

            AtChat.Types.MicrophoneIcon ->
                Assets.Drawings.sprite_Icon_microphone

            AtChat.Types.LockIcon ->
                Assets.Drawings.sprite_Icon_lockClosed
        )


{-| A button showing an icon.
-}
iconButton : Maybe DrawnOn -> AtChat.Types.UiId -> Int -> Color -> AtChat.Types.Icon -> Ui.Element UiId
iconButton screen id width color icon =
    Ui.button { id = UiId.AtChat id, pad = Ui.padXY 4 1 } (iconOf screen width color icon)


view : DrawnOn -> Coord Units.UiPixels -> Maybe Int -> Model -> Ui.Element UiId
view screen windowSize utcOffsetMinutes model =
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        ((case model.connection of
            Outdated version ->
                outdatedView windowSize version

            _ ->
                case model.state of
                    CheckingLogin ->
                        centered windowSize [ heading "at-chat", connectionStatus model ]

                    LoginForm step ->
                        loginView windowSize step model

                    LoggedIn data ->
                        loggedInView screen windowSize (zone utcOffsetMinutes) data model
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
            min 360 (innerWidth windowSize)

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
            Ui.button
                { id = UiId.AtChat AtChat.Types.StartOverButton, pad = Ui.padXY 6 0 }
                (Ui.text "Use another email")
    in
    centered windowSize
        (heading "at-chat"
            :: (case step of
                    EnterEmail error ->
                        form
                            "Log in with your email address: at-chat sends you a code."
                            AtChat.Types.EmailInput
                            "Login"
                            error

                    EnterCode email error ->
                        form
                            ("Type the code at-chat sent to " ++ AtChat.EmailAddress.toString email ++ ".")
                            AtChat.Types.CodeInput
                            "Log in"
                            error
                            ++ [ startOver ]

                    EnterTwoFactorCode error ->
                        form "Type the code from your authenticator app." AtChat.Types.CodeInput "Log in" error
                            ++ [ startOver ]

                    EnterName error ->
                        form
                            "This is a new account. What should people call you?"
                            AtChat.Types.NameInput
                            "Create account"
                            error
               )
            ++ [ case model.connection of
                    Connected ->
                        Ui.empty

                    _ ->
                        connectionStatus model
               ]
        )


{-| One under the other, in the middle of the window, as at-chat's login page is.
-}
centered : Coord Units.UiPixels -> List (Ui.Element id) -> Ui.Element id
centered windowSize elements =
    Ui.column gap (List.map (Ui.centerX (Units.ui (innerWidth windowSize))) elements)
        |> Ui.center { size = Coord.xy (innerWidth windowSize) (innerHeight windowSize) }


loggedInView : DrawnOn -> Coord Units.UiPixels -> AtChat.Effect.Time.Zone -> LoggedInData -> Model -> Ui.Element UiId
loggedInView screen windowSize timeZone data model =
    let
        local : AtChat.LocalState.LocalState
        local =
            AtChat.Local.model data.local
    in
    if innerWidth windowSize >= twoColumnsWidth then
        Ui.rowTop
            gap
            [ sidebarView screen windowSize (sidebarWidthFor windowSize) data model local
            , conversationView screen windowSize timeZone False data local model
            ]

    else if model.showingSidebar || data.selected == Nothing then
        sidebarView screen windowSize (sidebarWidthFor windowSize) data model local

    else
        conversationView screen windowSize timeZone True data local model


{-| The search box, then the servers with their channels and threads, then the direct messages.
-}
sidebarView :
    DrawnOn
    -> Coord Units.UiPixels
    -> Int
    -> LoggedInData
    -> Model
    -> AtChat.LocalState.LocalState
    -> Ui.Element UiId
sidebarView screen windowSize width data model local =
    let
        search : Ui.Element UiId
        search =
            Ui.textInput { id = UiId.AtChat AtChat.Types.SearchInput, style = searchInputStyle width, isValid = True }
    in
    Ui.column
        gap
        [ withPlaceholder (String.isEmpty model.search) "Search (Ctrl+K)" search
        , (case List.map .view (sidebarEntries (Just screen) width data model local) of
            [] ->
                [ Ui.colorText Color.dimTextColor "Nothing matches." ]

            list ->
                list
          )
            |> Ui.column 0
            |> Ui.left (Units.ui width)
            |> Ui.viewport
                { id = UiId.AtChat AtChat.Types.SidebarViewport
                , viewportHeight = Units.ui (innerHeight windowSize - Coord.yRaw (Ui.size search) - gap)
                }
        ]


{-| A box with dim words in it while it is empty.
-}
withPlaceholder : Bool -> String -> Ui.Element UiId -> Ui.Element UiId
withPlaceholder isEmpty words box =
    if isEmpty then
        let
            boxWidth : Int
            boxWidth =
                Coord.xRaw (Ui.size box)
        in
        Ui.inFront
            [ ( Coord.origin, box )
            , ( Coord.xy placeholderLeft placeholderTop
              , Ui.colorText
                    Color.dimTextColor
                    (Sprite.ellipsis
                        Sprite.Small
                        (Sprite.Sans Sprite.Regular)
                        (Units.ui (boxWidth - 2 * placeholderLeft))
                        words
                    )
              )
            ]

    else
        box


{-| Where the text of an empty box starts, from its corner: past its border and its cursor.
-}
placeholderLeft : Int
placeholderLeft =
    7


placeholderTop : Int
placeholderTop =
    4


{-| A line of the list: what pressing it opens (Nothing for a heading), and how it looks.
-}
type alias SidebarEntry =
    { id : Maybe AtChat.Types.UiId, view : Ui.Element UiId }


{-| What there is to see in a channel or a conversation.
-}
type Notification
    = Quiet
    | Unread
      -- A direct message, or a message that mentions this user: how many.
    | Mentioned Int


sidebarEntries : Maybe DrawnOn -> Int -> LoggedInData -> Model -> AtChat.LocalState.LocalState -> List SidebarEntry
sidebarEntries screen width data model local =
    let
        query : String
        query =
            String.toLower (String.trim model.search)

        matches : String -> Bool
        matches text =
            String.contains query (String.toLower text)

        user : AtChat.User.FrontendCurrentUser
        user =
            local.localUser.user

        myId : AtChat.Id.Id AtChat.Id.UserId
        myId =
            local.localUser.session.userId

        heading_ : Ui.Element UiId -> SidebarEntry
        heading_ content =
            { id = Nothing, view = Ui.el { pad = Ui.padXY 0 4, style = Ui.NoBorderOrFill } content }

        -- Like the website: threads that are open, unread or had a message in the last week,
        -- the five newest; every thread that matches a search.
        threadEntries :
            AtChat.Id.GuildOrDmId
            -> AtChat.MessageArray.MessageArray AtChat.Id.ChannelMessageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
            -> SeqDict (AtChat.Id.Id AtChat.Id.ChannelMessageId) AtChat.Thread.FrontendThread
            -> Bool
            -> (AtChat.Id.Id AtChat.Id.ChannelMessageId -> Int -> Notification)
            -> (Int -> AtChat.Types.UiId)
            -> List { entry : SidebarEntry, notification : Notification, order : Int }
        threadEntries guildOrDmId channelMessages threads parentMatches notificationOf buttonId =
            SeqDict.toList threads
                |> List.filterMap
                    (\( threadId, thread ) ->
                        let
                            isSelected : Bool
                            isSelected =
                                data.selected == Just guildOrDmId && data.thread == Just threadId

                            unreadCount : Int
                            unreadCount =
                                case
                                    SeqDict.get
                                        ( AtChat.Id.GuildOrDmId guildOrDmId, threadId )
                                        user.lastViewedThreadMessage
                                of
                                    Just lastViewed ->
                                        max
                                            0
                                            (AtChat.MessageArray.length thread.messages
                                                - 1
                                                - AtChat.Id.toInt lastViewed
                                            )

                                    Nothing ->
                                        0

                            notification : Notification
                            notification =
                                notificationOf threadId unreadCount

                            lastMessageAt : Int
                            lastMessageAt =
                                lastMessageTime thread.messages

                            name : String
                            name =
                                case AtChat.MessageArray.get threadId channelMessages of
                                    Just (AtChat.Message.UserTextMessage message) ->
                                        plainText local (Nonempty.toList message.content.content)

                                    Just _ ->
                                        "A thread"

                                    Nothing ->
                                        "A thread"

                            shown : Bool
                            shown =
                                if query == "" then
                                    isSelected
                                        || notification
                                        /= Quiet
                                        || model.now
                                        - lastMessageAt
                                        < 7
                                        * 24
                                        * 60
                                        * 60
                                        * 1000

                                else
                                    parentMatches || matches name
                        in
                        if shown then
                            Just
                                { entry =
                                    sidebarRow
                                        screen
                                        width
                                        (buttonId (AtChat.Id.toInt threadId))
                                        isSelected
                                        16
                                        Nothing
                                        name
                                        notification
                                , notification = notification
                                , order =
                                    if isSelected then
                                        0

                                    else
                                        -lastMessageAt
                                }

                        else
                            Nothing
                    )
                |> List.sortBy .order
                |> (if query == "" then
                        List.take 5

                    else
                        identity
                   )

        guildPosition : AtChat.Id.Id AtChat.Id.GuildId -> Int
        guildPosition guildId =
            List.indexedMap Tuple.pair user.guildOrder
                |> List.filter (\( _, anyId ) -> anyId == AtChat.Id.AnyGuild_Guild guildId)
                |> List.head
                |> Maybe.map Tuple.first
                |> Maybe.withDefault (List.length user.guildOrder)

        guilds : List SidebarEntry
        guilds =
            SeqDict.toList local.guilds
                |> List.sortBy (\( guildId, _ ) -> guildPosition guildId)
                |> List.concatMap
                    (\( guildId, guild ) ->
                        let
                            guildName : String
                            guildName =
                                AtChat.GuildName.toString guild.name

                            guildMatches : Bool
                            guildMatches =
                                matches guildName

                            channels : List SidebarEntry
                            channels =
                                SeqDict.toList guild.channels
                                    |> List.filter (\( _, channel ) -> channel.isArchived == Nothing)
                                    |> List.filterMap
                                        (\( channelId, channel ) ->
                                            let
                                                guildOrDmId : AtChat.Id.GuildOrDmId
                                                guildOrDmId =
                                                    AtChat.Id.GuildOrDmId_Guild
                                                        { guildId = guildId, channelId = channelId }

                                                nameOfChannel : String
                                                nameOfChannel =
                                                    AtChat.ChannelName.toString channel.name

                                                channelMatches : Bool
                                                channelMatches =
                                                    guildMatches || matches nameOfChannel

                                                notification : Notification
                                                notification =
                                                    channelNotification
                                                        local
                                                        guildId
                                                        channelId
                                                        AtChat.Id.NoThread
                                                        (unreadCountOf
                                                            (AtChat.Id.GuildOrDmId guildOrDmId)
                                                            user
                                                            channel.messages
                                                        )

                                                threads :
                                                    List
                                                        { entry : SidebarEntry
                                                        , notification : Notification
                                                        , order : Int
                                                        }
                                                threads =
                                                    threadEntries
                                                        guildOrDmId
                                                        channel.messages
                                                        channel.threads
                                                        channelMatches
                                                        (\threadId count ->
                                                            channelNotification
                                                                local
                                                                guildId
                                                                channelId
                                                                (AtChat.Id.ViewThread threadId)
                                                                count
                                                        )
                                                        (AtChat.Types.ThreadListButton
                                                            (AtChat.Id.toInt guildId)
                                                            (AtChat.Id.toInt channelId)
                                                        )
                                            in
                                            if channelMatches || not (List.isEmpty threads) then
                                                Just
                                                    { -- at-chat's order: ones with mentions, then unread ones, then the rest, each by name.
                                                      order =
                                                        ( List.foldl
                                                            (\found lowest -> min lowest (rankOf found))
                                                            (rankOf notification)
                                                            (List.map .notification threads)
                                                        , String.toLower nameOfChannel
                                                        )
                                                    , entries =
                                                        sidebarRow screen
                                                            width
                                                            (AtChat.Types.ChannelButton
                                                                (AtChat.Id.toInt guildId)
                                                                (AtChat.Id.toInt channelId)
                                                            )
                                                            (data.selected
                                                                == Just guildOrDmId
                                                                && data.thread
                                                                == Nothing
                                                            )
                                                            0
                                                            (Just AtChat.Types.HashtagIcon)
                                                            nameOfChannel
                                                            notification
                                                            :: List.map .entry threads
                                                    }

                                            else
                                                Nothing
                                        )
                                    |> List.sortBy .order
                                    |> List.concatMap .entries
                        in
                        if List.isEmpty channels then
                            []

                        else
                            heading_
                                (Ui.row
                                    6
                                    [ iconView model.pictures listIconSize guild.icon guildName
                                    , Ui.colorText Color.dimTextColor guildName |> besideIcon [ Ui.empty ]
                                    ]
                                )
                                :: channels
                    )

        dmChannels : List ( AtChat.Id.Id AtChat.Id.UserId, AtChat.DmChannel.FrontendDmChannel )
        dmChannels =
            -- The conversation with oneself is always there, as at-chat shows it.
            SeqDict.toList
                (if SeqDict.member myId local.dmChannels then
                    local.dmChannels

                 else
                    SeqDict.insert myId AtChat.DmChannel.frontendInit local.dmChannels
                )
                |> List.sortBy (\( _, dmChannel ) -> -(lastMessageTime dmChannel.messages))

        dms : List SidebarEntry
        dms =
            dmChannels
                |> List.concatMap
                    (\( otherUserId, dmChannel ) ->
                        let
                            guildOrDmId : AtChat.Id.GuildOrDmId
                            guildOrDmId =
                                AtChat.Id.GuildOrDmId_Dm { otherUserId = otherUserId }

                            name : String
                            name =
                                userName local otherUserId

                            unreadCount : Int
                            unreadCount =
                                unreadCountOf (AtChat.Id.GuildOrDmId guildOrDmId) user dmChannel.messages
                                    + SeqDict.foldl
                                        (\threadId thread count ->
                                            count
                                                + (case
                                                    SeqDict.get
                                                        ( AtChat.Id.GuildOrDmId guildOrDmId, threadId )
                                                        user.lastViewedThreadMessage
                                                   of
                                                    Just lastViewed ->
                                                        max
                                                            0
                                                            (AtChat.MessageArray.length thread.messages
                                                                - 1
                                                                - AtChat.Id.toInt lastViewed
                                                            )

                                                    Nothing ->
                                                        0
                                                  )
                                        )
                                        0
                                        dmChannel.threads

                            muted : AtChat.MuteSettings.IsMuted
                            muted =
                                SeqDict.get otherUserId user.muteSettings.mutedDms
                                    |> Maybe.map .mutedChannel
                                    |> Maybe.withDefault AtChat.MuteSettings.IsNotMuted

                            notification : Notification
                            notification =
                                if unreadCount == 0 then
                                    Quiet

                                else
                                    case muted of
                                        AtChat.MuteSettings.IsNotMuted ->
                                            Mentioned unreadCount

                                        AtChat.MuteSettings.IsPartiallyMuted ->
                                            Unread

                                        AtChat.MuteSettings.IsFullyMuted ->
                                            Quiet

                            threads : List { entry : SidebarEntry, notification : Notification, order : Int }
                            threads =
                                threadEntries
                                    guildOrDmId
                                    dmChannel.messages
                                    dmChannel.threads
                                    (matches name)
                                    (\_ count ->
                                        if count > 0 then
                                            Unread

                                        else
                                            Quiet
                                    )
                                    (AtChat.Types.DmThreadListButton (AtChat.Id.toInt otherUserId))
                        in
                        if matches name || not (List.isEmpty threads) then
                            dmRow width
                                model
                                local
                                otherUserId
                                dmChannel
                                (data.selected == Just guildOrDmId && data.thread == Nothing)
                                notification
                                :: List.map .entry threads

                        else
                            []
                    )
                |> (\list ->
                        if List.isEmpty list then
                            []

                        else
                            heading_ (Ui.colorText Color.dimTextColor "Direct messages") :: list
                   )
    in
    guilds ++ dms


rankOf : Notification -> Int
rankOf notification =
    case notification of
        Mentioned _ ->
            0

        Unread ->
            1

        Quiet ->
            2


unreadCountOf :
    AtChat.Id.AnyGuildOrDmId
    -> AtChat.User.FrontendCurrentUser
    -> AtChat.MessageArray.MessageArray AtChat.Id.ChannelMessageId userId channelId
    -> Int
unreadCountOf guildOrDmId user messages =
    case SeqDict.get guildOrDmId user.lastViewedMessage of
        Just lastViewed ->
            max 0 (AtChat.MessageArray.length messages - 1 - AtChat.Id.toInt lastViewed)

        Nothing ->
            AtChat.MessageArray.length messages


{-| What a channel, or one of its threads, has to show, as at-chat decides it: mentions count
(every message does in a server set to notify of all), else it is unread; muted ones show less.
-}
channelNotification :
    AtChat.LocalState.LocalState
    -> AtChat.Id.Id AtChat.Id.GuildId
    -> AtChat.Id.Id AtChat.Id.ChannelId
    -> AtChat.Id.ThreadRoute
    -> Int
    -> Notification
channelNotification local guildId channelId threadRoute count =
    let
        user : AtChat.User.FrontendCurrentUser
        user =
            local.localUser.user

        mutedGuild : Maybe AtChat.MuteSettings.MutedGuild
        mutedGuild =
            SeqDict.get guildId user.muteSettings.mutedGuilds

        mutedChannel : Maybe AtChat.MuteSettings.MutedChannel
        mutedChannel =
            Maybe.andThen (\muted -> SeqDict.get channelId muted.channels) mutedGuild

        levels : List AtChat.MuteSettings.IsMuted
        levels =
            [ Maybe.map .mutedGuild mutedGuild
            , Maybe.map .mutedChannel mutedChannel
            , case threadRoute of
                AtChat.Id.NoThread ->
                    Nothing

                AtChat.Id.ViewThread threadId ->
                    Maybe.andThen (\muted -> SeqDict.get threadId muted.mutedThreads) mutedChannel
            ]
                |> List.filterMap identity

        mentions : Int
        mentions =
            SeqDict.get guildId user.directMentions
                |> Maybe.andThen (\found -> SeqDict.get ( channelId, threadRoute ) (NonemptyDict.toSeqDict found))
                |> Maybe.map OneOrGreater.toInt
                |> Maybe.withDefault 0

        unmuted : Notification
        unmuted =
            if SeqSet.member guildId user.notifyOnAllMessages && count > 0 then
                Mentioned count

            else if mentions > 0 then
                Mentioned mentions

            else if count > 0 then
                Unread

            else
                Quiet
    in
    if List.member AtChat.MuteSettings.IsFullyMuted levels then
        Quiet

    else if List.member AtChat.MuteSettings.IsPartiallyMuted levels then
        case unmuted of
            Mentioned found ->
                Mentioned found

            Unread ->
                Quiet

            Quiet ->
                Quiet

    else
        unmuted


lastMessageTime : AtChat.MessageArray.MessageArray messageId userId channelId -> Int
lastMessageTime messages =
    AtChat.MessageArray.get (AtChat.Id.fromInt (AtChat.MessageArray.length messages - 1)) messages
        |> Maybe.map (\message -> Time.posixToMillis (AtChat.Message.createdAt message))
        |> Maybe.withDefault 0


{-| A button of the list, filled when it is what is open.
-}
listButton : AtChat.Types.UiId -> Bool -> Int -> Ui.Element UiId -> Ui.Element UiId
listButton id isSelected indent content =
    Ui.customButton
        { id = UiId.AtChat id
        , pad = { left = 6 + indent, right = 6, top = 2, bottom = 2 }
        , inFront = []
        , style =
            if isSelected then
                Ui.FillOnly Color.gitSelectedRowColor

            else
                Ui.NoBorderOrFill
        , borderAndFillFocus = Ui.BorderOnly { borderWidth = 2, borderColor = Color.highlightColor }
        }
        content


boldWhen : Bool -> Sprite.Font
boldWhen bold =
    if bold then
        Sprite.Sans Sprite.Bold

    else
        Sprite.Sans Sprite.Regular


{-| A line of text cut short to `width`.
-}
cutText : Int -> Sprite.Font -> Color -> String -> Ui.Element id
cutText width font color text =
    Ui.customText Sprite.Small [ segment color font (Sprite.ellipsis Sprite.Small font (Units.ui width) text) ]


badgeView : Int -> Ui.Element id
badgeView count =
    Ui.el { pad = Ui.padXY 4 0, style = Ui.FillOnly Color.atChatBadgeColor }
        (Ui.colorText Color.white (String.fromInt (min 99 count)))


badgeOf : Notification -> Maybe (Ui.Element UiId)
badgeOf notification =
    case notification of
        Mentioned count ->
            Just (badgeView count)

        Unread ->
            Nothing

        Quiet ->
            Nothing


sidebarRow :
    Maybe DrawnOn
    -> Int
    -> AtChat.Types.UiId
    -> Bool
    -> Int
    -> Maybe AtChat.Types.Icon
    -> String
    -> Notification
    -> SidebarEntry
sidebarRow screen width id isSelected indent icon label notification =
    let
        inner : Int
        inner =
            width - 12 - indent - iconSpace

        iconSpace : Int
        iconSpace =
            case icon of
                Just _ ->
                    18

                Nothing ->
                    0

        badge : Maybe (Ui.Element UiId)
        badge =
            badgeOf notification

        labelWidth : Int
        labelWidth =
            inner - Maybe.withDefault 0 (Maybe.map (\element -> Coord.xRaw (Ui.size element) + 6) badge)

        name : Ui.Element UiId
        name =
            cutText labelWidth (boldWhen (notification /= Quiet)) Color.textColor label
                |> Ui.left (Units.ui labelWidth)

        picture : List (Ui.Element UiId)
        picture =
            case icon of
                Just found ->
                    [ iconOf screen 14 Color.dimTextColor found ]

                Nothing ->
                    []
    in
    { id = Just id
    , view =
        listButton id
            isSelected
            indent
            (Ui.row 4
                (picture
                    ++ (case badge of
                            Just element ->
                                [ Ui.row 6 [ name, element ] ]

                            Nothing ->
                                [ name ]
                       )
                )
            )
    }


{-| A direct message in the list: who, how long ago, and the start of the last message, as
at-chat's list shows.
-}
dmRow :
    Int
    -> Model
    -> AtChat.LocalState.LocalState
    -> AtChat.Id.Id AtChat.Id.UserId
    -> AtChat.DmChannel.FrontendDmChannel
    -> Bool
    -> Notification
    -> SidebarEntry
dmRow width model local otherUserId dmChannel isSelected notification =
    let
        name : String
        name =
            userName local otherUserId

        textWidth : Int
        textWidth =
            width - 12 - listIconSize - 6

        time : Ui.Element UiId
        time =
            case lastMessageTime dmChannel.messages of
                0 ->
                    Ui.empty

                at ->
                    Ui.colorText Color.dimTextColor (elapsed (model.now - at))

        nameWidth : Int
        nameWidth =
            textWidth - Coord.xRaw (Ui.size time) - 6

        badge : Ui.Element UiId
        badge =
            Maybe.withDefault Ui.empty (badgeOf notification)

        previewWidth : Int
        previewWidth =
            textWidth - Coord.xRaw (Ui.size badge) - 6

        lines : Ui.Element UiId
        lines =
            Ui.column 2
                [ Ui.row
                    6
                    [ cutText nameWidth (boldWhen (notification /= Quiet)) Color.textColor name
                        |> Ui.left (Units.ui nameWidth)
                    , time
                    ]
                , Ui.row 6
                    [ cutText
                        previewWidth
                        (Sprite.Sans Sprite.Regular)
                        Color.dimTextColor
                        (dmPreview model local otherUserId dmChannel)
                        |> Ui.left (Units.ui previewWidth)
                    , badge
                    ]
                ]

        id : AtChat.Types.UiId
        id =
            AtChat.Types.DmButton (AtChat.Id.toInt otherUserId)
    in
    { id = Just id
    , view =
        listButton id
            isSelected
            0
            (Ui.row 6 [ iconView model.pictures listIconSize (userIcon local otherUserId) name, lines ])
    }


{-| How long ago, in one short word.
-}
elapsed : Int -> String
elapsed milliseconds =
    let
        minutes : Int
        minutes =
            milliseconds // 60000
    in
    if minutes < 1 then
        "now"

    else if minutes < 60 then
        String.fromInt minutes ++ "m"

    else if minutes < 24 * 60 then
        String.fromInt (minutes // 60) ++ "h"

    else if minutes < 7 * 24 * 60 then
        String.fromInt (minutes // (24 * 60)) ++ "d"

    else if minutes < 365 * 24 * 60 then
        String.fromInt (minutes // (7 * 24 * 60)) ++ "w"

    else
        String.fromInt (minutes // (365 * 24 * 60)) ++ "y"


dmPreview :
    Model
    -> AtChat.LocalState.LocalState
    -> AtChat.Id.Id AtChat.Id.UserId
    -> AtChat.DmChannel.FrontendDmChannel
    -> String
dmPreview model local otherUserId dmChannel =
    let
        myId : AtChat.Id.Id AtChat.Id.UserId
        myId =
            local.localUser.session.userId

        typingNow : List Bool
        typingNow =
            SeqDict.toList dmChannel.lastTypedAt
                |> List.filter
                    (\( userId, typed ) -> userId /= myId && model.now - Time.posixToMillis typed.time < typingWindow)
                |> List.map
                    (\( _, typed ) ->
                        case typed.threadRoute of
                            AtChat.Id.NoThreadWithMaybeMessage editing ->
                                editing /= Nothing

                            AtChat.Id.ViewThreadWithMaybeMessage _ editing ->
                                editing /= Nothing
                    )

        from : AtChat.Id.Id AtChat.Id.UserId -> String
        from userId =
            if userId == myId then
                "You: "

            else
                ""
    in
    case typingNow of
        editing :: _ ->
            if editing then
                "editing..."

            else
                "typing..."

        [] ->
            case
                AtChat.MessageArray.get
                    (AtChat.Id.fromInt (AtChat.MessageArray.length dmChannel.messages - 1))
                    dmChannel.messages
                    |> Maybe.map (readable (decryptedWith otherUserId model))
            of
                Just (AtChat.Message.UserTextMessage message) ->
                    from message.createdBy ++ plainText local (Nonempty.toList message.content.content)

                Just (AtChat.Message.EncryptedUserTextMessage message) ->
                    from message.createdBy ++ "An encrypted message"

                Just (AtChat.Message.UserJoinedMessage _ userId _ _) ->
                    userName local userId ++ " joined"

                Just (AtChat.Message.DeletedMessage _) ->
                    "A deleted message"

                Just (AtChat.Message.CallStarted message) ->
                    userName local message.startedBy ++ " started a call"

                Just (AtChat.Message.GameStarted _) ->
                    "A game"

                Nothing ->
                    ""


{-| The search box above the list, as wide as the list.
-}
searchInputStyle : Int -> TextInput.Style
searchInputStyle width =
    { font = Sprite.Sans Sprite.Regular
    , fontSize = Sprite.Small
    , width = Units.ui width
    , masked = False
    }


{-| Text halfway down the icon it follows, if any.
-}
besideIcon : List (Ui.Element id) -> Ui.Element id -> Ui.Element id
besideIcon icon text =
    case icon of
        [] ->
            text

        _ :: _ ->
            Ui.el { pad = Ui.padXY 0 ((listIconSize - Coord.yRaw (Ui.size text)) // 2), style = Ui.NoBorderOrFill } text


{-| at-chat's sizes: guild and direct message icons in its guild column are 50 pixels,
the picture beside a message 40.
-}
listIconSize : Int
listIconSize =
    50


messageIconSize : Int
messageIconSize =
    40


{-| A guild's or person's picture, or their initials (up to three, as at-chat shows) while
there is none.
-}
iconView :
    SeqDict String { number : Int, state : PictureState, key : Maybe Bytes }
    -> Int
    -> Maybe AtChat.FileStatus.FileHash
    -> String
    -> Ui.Element id
iconView pictures size icon name =
    let
        initials : Ui.Element id
        initials =
            Ui.elWithSize
                { size = Coord.xy size size, pad = Ui.noPadding, style = Ui.FillOnly Color.atChatIconColor }
                (\inner ->
                    String.replace "-" " " name
                        |> String.filter (\char -> Char.isAlphaNum char || char == ' ')
                        |> String.words
                        |> List.take 3
                        |> List.map (String.left 1)
                        |> String.concat
                        |> String.toUpper
                        |> Ui.text
                        |> Ui.center { size = inner }
                )
    in
    case icon |> Maybe.map guildIconUrl |> Maybe.andThen (\url -> SeqDict.get url pictures) of
        Just { state } ->
            case state of
                PictureLoaded picture ->
                    Ui.shrunkPicture ( size, size ) picture |> Ui.center { size = Coord.xy size size }

                PictureLoading ->
                    initials

                PictureFailed ->
                    initials

        Nothing ->
            initials


guildIconUrl : AtChat.FileStatus.FileHash -> String
guildIconUrl hash =
    "https://at-chat.app/file/"
        ++ String.fromInt (AtChat.FileStatus.contentTypeToInt AtChat.FileStatus.pngContent)
        ++ "/"
        ++ AtChat.FileStatus.fileHashToString hash


{-| A message's text without its formatting, on one line, for the snippet above a reply.
-}
plainText :
    AtChat.LocalState.LocalState
    -> List (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
    -> String
plainText local list =
    List.map
        (\richText ->
            case richText of
                AtChat.RichText.NormalText char rest ->
                    String.cons char rest

                AtChat.RichText.UserMention userId ->
                    "@" ++ userName local userId

                AtChat.RichText.ChannelMention channelId thread ->
                    case SeqDict.get ( channelId, thread ) (channelNames local) of
                        Just channel ->
                            "#" ++ channel.name

                        Nothing ->
                            "#?"

                AtChat.RichText.Bold a ->
                    plainText local (Nonempty.toList a)

                AtChat.RichText.Italic a ->
                    plainText local (Nonempty.toList a)

                AtChat.RichText.Underline a ->
                    plainText local (Nonempty.toList a)

                AtChat.RichText.Strikethrough a ->
                    plainText local (Nonempty.toList a)

                AtChat.RichText.Spoiler _ ->
                    "(spoiler)"

                AtChat.RichText.BlockQuote _ a ->
                    plainText local a ++ " "

                AtChat.RichText.Heading _ _ a ->
                    plainText local (Nonempty.toList a) ++ " "

                AtChat.RichText.Hyperlink url ->
                    AtChat.Url.toString url

                AtChat.RichText.MarkdownLink alias _ ->
                    NonemptyString.toString alias

                AtChat.RichText.InlineCode char rest ->
                    String.cons char rest

                AtChat.RichText.CodeBlock _ code ->
                    code

                AtChat.RichText.AttachedFile _ ->
                    "📎"

                AtChat.RichText.EscapedChar char ->
                    AtChat.RichText.escapedCharToString char

                AtChat.RichText.Sticker _ ->
                    "(sticker)"

                AtChat.RichText.CustomEmoji _ ->
                    "(emoji)"

                AtChat.RichText.BulletPoint _ items ->
                    Nonempty.toList items
                        |> List.map (\item -> plainText local item)
                        |> String.join ", "

                AtChat.RichText.Timestamp _ ->
                    "(time)"
        )
        list
        |> String.concat
        |> String.replace "\n" " "


userIcon : AtChat.LocalState.LocalState -> AtChat.Id.Id AtChat.Id.UserId -> Maybe AtChat.FileStatus.FileHash
userIcon local userId =
    SeqDict.get userId (AtChat.User.allUsers local.localUser) |> Maybe.andThen .icon


userName : AtChat.LocalState.LocalState -> AtChat.Id.Id AtChat.Id.UserId -> String
userName local userId =
    case SeqDict.get userId (AtChat.User.allUsers local.localUser) of
        Just user ->
            AtChat.PersonName.toString user.name

        Nothing ->
            "Someone"


{-| Joins or leaves the open conversation's call, and in it, turns the microphone on or off.
-}
callButtons : Maybe DrawnOn -> LoggedInData -> Model -> List (Ui.Element UiId)
callButtons screen data model =
    case data.selected of
        Just guildOrDmId ->
            if model.call == Just (callOf guildOrDmId) then
                [ callButton screen AtChat.Types.CallButton AtChat.Types.PhoneIcon Color.errorColor "Leave call"
                , if microphoneIsOn model then
                    callButton screen AtChat.Types.MicrophoneButton AtChat.Types.MicrophoneIcon Color.textColor "Mute"

                  else
                    callButton
                        screen
                        AtChat.Types.MicrophoneButton
                        AtChat.Types.MicrophoneIcon
                        Color.dimTextColor
                        "Unmute"
                ]

            else
                [ bigIconButton screen AtChat.Types.CallButton Color.textColor AtChat.Types.PhoneIcon ]

        Nothing ->
            []


callButton : Maybe DrawnOn -> AtChat.Types.UiId -> AtChat.Types.Icon -> Color -> String -> Ui.Element UiId
callButton screen id icon color text =
    sizedButton id (Ui.row 4 [ iconOf screen buttonIconSize color icon, Ui.text text ])


{-| The cameras and screens in the open conversation's call, in as much of this width and height as they need: all of
them, or the one that was made big.
-}
callVideosView : Coord Units.UiPixels -> AtChat.LocalState.LocalState -> LoggedInData -> Model -> List (Ui.Element UiId)
callVideosView area local data model =
    let
        ofPeer :
            ( ( AtChat.Id.Id AtChat.Id.UserId, AtChat.Effect.Lamdera.ClientId ), AtChat.Call.RemoteCallData )
            -> List { name : String, video : LiveVideo }
        ofPeer ( peer, callData ) =
            List.filterMap
                (\source ->
                    case SeqDict.get { sender = senderLabel peer, source = source } model.callVideos of
                        Just video ->
                            if sendsVideo source callData && LiveVideo.size video /= Nothing then
                                Just { name = userName local (Tuple.first peer), video = video }

                            else
                                Nothing

                        Nothing ->
                            Nothing
                )
                [ Screen, Camera ]

        all : List { name : String, video : LiveVideo }
        all =
            case Maybe.map callOf data.selected of
                Just callId ->
                    if model.call == Just callId then
                        SeqDict.get callId data.calls
                            |> Maybe.withDefault SeqDict.empty
                            |> SeqDict.toList
                            |> List.concatMap ofPeer

                    else
                        []

                Nothing ->
                    []
    in
    case ( all, List.filter (\{ video } -> Just (LiveVideo.number video) == model.bigCallVideo) all ) of
        ( [], _ ) ->
            []

        ( _, big :: _ ) ->
            [ callVideoView (Coord.xy (Coord.xRaw area) (Coord.yRaw area * 7 // 10)) big ]

        ( _, [] ) ->
            let
                height : Int
                height =
                    Coord.yRaw area * 35 // 100

                -- As wide as a camera's picture at most, and with room for all of them beside each other or below.
                tileOf : Int -> Coord Units.UiPixels
                tileOf columns =
                    let
                        rows : Int
                        rows =
                            (List.length all + columns - 1) // columns

                        tileHeight : Int
                        tileHeight =
                            min
                                ((height - gap * (rows - 1)) // rows)
                                ((Coord.xRaw area - gap * (columns - 1)) // columns * 9 // 16)
                    in
                    Coord.xy (tileHeight * 16 // 9) tileHeight

                best : { columns : Int, tile : Coord Units.UiPixels }
                best =
                    List.range 1 (List.length all)
                        |> List.map (\columns -> { columns = columns, tile = tileOf columns })
                        |> List.foldl
                            (\option found ->
                                if Coord.yRaw option.tile > Coord.yRaw found.tile then
                                    option

                                else
                                    found
                            )
                            { columns = 1, tile = tileOf 1 }
            in
            List.range 0 ((List.length all - 1) // best.columns)
                |> List.map
                    (\row ->
                        List.drop (row * best.columns) all
                            |> List.take best.columns
                            |> List.map (callVideoView best.tile)
                            |> Ui.row gap
                    )


{-| A video in the middle of a black box this big, with whose it is in the corner.
-}
callVideoView : Coord Units.UiPixels -> { name : String, video : LiveVideo } -> Ui.Element UiId
callVideoView size { name, video } =
    let
        file : VideoFile
        file =
            VideoFile.live video

        own : { width : Int, height : Int }
        own =
            VideoFile.size file

        scale : Float
        scale =
            min
                (toFloat (Coord.xRaw size) / toFloat (max 1 own.width))
                (toFloat (Coord.yRaw size) / toFloat (max 1 own.height))

        shown : Coord Units.UiPixels
        shown =
            Coord.xy (round (toFloat own.width * scale)) (round (toFloat own.height * scale))

        picture : List (Sprite.Triangle Units.UiPixels)
        picture =
            Sprite.video file (VideoFile.duration file) shown
                |> Sprite.scaleAndMove 1
                    ( toFloat ((Coord.xRaw size - Coord.xRaw shown) // 2)
                    , toFloat ((Coord.yRaw size - Coord.yRaw shown) // 2)
                    )
    in
    Ui.inFrontClipped size
        [ ( Coord.origin
          , Ui.customButton
                { id = UiId.AtChat (AtChat.Types.CallVideoButton (LiveVideo.number video))
                , pad = Ui.noPadding
                , inFront = []
                , style = Ui.NoBorderOrFill
                , borderAndFillFocus = Ui.NoBorderOrFill
                }
                (Ui.triangles
                    { size = size
                    , triangles =
                        Sprite.rectangle Color.black { topLeft = Coord.origin, bottomRight = size } Coord.origin size
                            ++ picture
                    }
                )
          )
        , ( Coord.origin
          , Ui.el { pad = Ui.padXY 4 0, style = Ui.FillOnly Color.black }
                (Ui.colorText Color.white
                    (Sprite.ellipsis Sprite.Small (Sprite.Sans Sprite.Regular) (Units.ui (Coord.xRaw size - 8)) name)
                )
          )
        ]


{-| Which microphone the others hear, and how loud it is now.
-}
microphoneLine : Int -> Maybe String -> Microphone -> Ui.Element UiId
microphoneLine width maybeName input =
    let
        levelSize : Coord Units.UiPixels
        levelSize =
            Coord.xy 100 10

        rectangle : Color -> Int -> List (Sprite.Triangle Units.UiPixels)
        rectangle color right =
            Sprite.rectangle color { topLeft = Coord.origin, bottomRight = levelSize } Coord.origin (Coord.xy right 10)
    in
    case maybeName of
        Just name ->
            Ui.row
                gap
                [ Ui.el { pad = Ui.padXY 0 4, style = Ui.NoBorderOrFill }
                    (Ui.triangles
                        { size = levelSize
                        , triangles =
                            rectangle Color.black (Coord.xRaw levelSize)
                                ++ rectangle
                                    Color.microphoneLevelColor
                                    (round (input.loudness * toFloat (Coord.xRaw levelSize)))
                        }
                    )
                , Ui.colorText Color.dimTextColor
                    (Sprite.ellipsis
                        Sprite.Small
                        (Sprite.Sans Sprite.Regular)
                        (Units.ui (width - Coord.xRaw levelSize - gap))
                        name
                    )
                ]

        Nothing ->
            Ui.colorText Color.dimTextColor "Starting the microphone..."


{-| Who is in the open conversation's call, if one is going on.
-}
callLines : Int -> AtChat.LocalState.LocalState -> LoggedInData -> Model -> List (Ui.Element UiId)
callLines width local data model =
    case data.selected of
        Just guildOrDmId ->
            let
                callId : AtChat.Call.CallId
                callId =
                    callOf guildOrDmId

                others : List String
                others =
                    SeqDict.get callId data.calls
                        |> Maybe.withDefault SeqDict.empty
                        |> SeqDict.keys
                        |> List.map (\( userId, _ ) -> userName local userId)

                names : List String
                names =
                    if model.call == Just callId then
                        (if microphoneIsOn model then
                            "you"

                         else
                            "you (muted)"
                        )
                            :: others

                    else
                        others
            in
            if List.isEmpty names then
                []

            else
                Ui.text
                    (Sprite.ellipsis
                        Sprite.Small
                        (Sprite.Sans Sprite.Regular)
                        (Units.ui width)
                        ("In the call: " ++ String.join ", " names)
                    )
                    :: (case model.microphone of
                            MicrophoneOff (Just reason) ->
                                [ wrapped width Color.errorColor ("The microphone doesn't work: " ++ reason) ]

                            MicrophoneOff Nothing ->
                                []

                            MicrophoneOn { name, input } ->
                                [ microphoneLine width name input ]
                       )

        Nothing ->
            []


{-| The conversation's header, its messages and the box they are written with: also what tells
where a message is, to scroll to it.
-}
type alias ConversationParts =
    { header : Ui.Element UiId
    , items : List MessageItem
    , composer : Ui.Element UiId
    , messagesHeight : Int
    }


{-| A part of the list of messages: a message (by its number), or a line between them.
-}
type alias MessageItem =
    { number : Maybe Int, view : Ui.Element UiId }


conversationView :
    DrawnOn
    -> Coord Units.UiPixels
    -> AtChat.Effect.Time.Zone
    -> Bool
    -> LoggedInData
    -> AtChat.LocalState.LocalState
    -> Model
    -> Ui.Element UiId
conversationView screen windowSize timeZone narrow data local model =
    let
        parts : ConversationParts
        parts =
            conversationParts (Just screen) windowSize timeZone narrow data local model
    in
    case opened data of
        Just _ ->
            Ui.column gap
                [ parts.header
                , List.map .view parts.items
                    |> Ui.column gap
                    |> Ui.left (Units.ui (conversationWidth windowSize))
                    |> Ui.viewport
                        { id = UiId.AtChat AtChat.Types.MessagesViewport
                        , viewportHeight = Units.ui parts.messagesHeight
                        }
                , parts.composer
                ]

        Nothing ->
            Ui.column gap [ parts.header, Ui.colorText Color.dimTextColor "Pick a channel or a person." ]


conversationParts :
    Maybe DrawnOn
    -> Coord Units.UiPixels
    -> AtChat.Effect.Time.Zone
    -> Bool
    -> LoggedInData
    -> AtChat.LocalState.LocalState
    -> Model
    -> ConversationParts
conversationParts screen windowSize timeZone narrow data local model =
    let
        width : Int
        width =
            conversationWidth windowSize

        open : Maybe Open
        open =
            opened data

        title : String
        title =
            case open of
                Just (OpenChannel _ conversation) ->
                    conversation.name

                Just (OpenThread _ _ conversation) ->
                    conversation.name

                Nothing ->
                    "at-chat"

        header : Ui.Element UiId
        header =
            Ui.column 2
                (titleRow
                    :: callLines width local data model
                    ++ callVideosView (Coord.xy width (innerHeight windowSize)) local data model
                )

        titleRow : Ui.Element UiId
        titleRow =
            Ui.row
                gap
                ((if narrow || data.thread /= Nothing then
                    [ bigIconButton screen AtChat.Types.BackButton Color.textColor AtChat.Types.ArrowLeftIcon ]

                  else
                    []
                 )
                    ++ (if String.startsWith "# " title then
                            [ Ui.row 2
                                [ iconOf screen 14 Color.textColor AtChat.Types.HashtagIcon
                                , heading
                                    (Sprite.ellipsis
                                        Sprite.Small
                                        (Sprite.Sans Sprite.Bold)
                                        (Units.ui (width - 270))
                                        (String.dropLeft 2 title)
                                    )
                                ]
                            ]

                        else
                            [ heading
                                (Sprite.ellipsis Sprite.Small (Sprite.Sans Sprite.Bold) (Units.ui (width - 270)) title)
                            ]
                       )
                    ++ callButtons screen data model
                    ++ [ case model.connection of
                            Connected ->
                                Ui.empty

                            _ ->
                                connectionStatus model
                       ]
                )

        typists : List Typist
        typists =
            (case open of
                Just (OpenChannel _ conversation) ->
                    conversation.typing

                Just (OpenThread _ _ conversation) ->
                    conversation.typing

                Nothing ->
                    []
            )
                |> List.filter (\{ time } -> model.now - Time.posixToMillis time < typingWindow)

        composer : Ui.Element UiId
        composer =
            composerView screen windowSize data local open typists model

        messagesHeight : Int
        messagesHeight =
            innerHeight windowSize - Coord.yRaw (Ui.size header) - Coord.yRaw (Ui.size composer) - 2 * gap

        context : MessageContext
        context =
            { width = width
            , screen = screen
            , encrypted = []
            , windowSize = windowSize
            , timeZone = timeZone
            , local = local
            , data = data
            , composer = composerOf data
            , editedByOthers = List.filterMap .editing typists
            , pictures = model.pictures
            , threads = threadCounts data
            , inThread = data.thread /= Nothing
            , decrypted = decryptedIn data model
            }

        items : List MessageItem
        items =
            case open of
                Just (OpenChannel _ conversation) ->
                    messageItems context Nothing conversation

                Just (OpenThread _ root conversation) ->
                    messageItems context root conversation

                Nothing ->
                    []
    in
    { header = header, items = items, composer = composer, messagesHeight = messagesHeight }


{-| Under the messages: what goes with the next one, who is typing, and the box it is written in.
-}
composerView :
    Maybe DrawnOn
    -> Coord Units.UiPixels
    -> LoggedInData
    -> AtChat.LocalState.LocalState
    -> Maybe Open
    -> List Typist
    -> Model
    -> Ui.Element UiId
composerView screen windowSize data local open typists model =
    let
        width : Int
        width =
            conversationWidth windowSize

        composer : Composer
        composer =
            composerOf data

        newMessagesLine : List (Ui.Element UiId)
        newMessagesLine =
            if data.newBelow > 0 then
                [ Ui.button
                    { id = UiId.AtChat AtChat.Types.NewMessagesButton, pad = Ui.padXY 6 0 }
                    (Ui.text
                        ((if data.newBelow == 1 then
                            "1 new message"

                          else
                            String.fromInt data.newBelow ++ " new messages"
                         )
                            ++ ". Jump to the bottom."
                        )
                    )
                ]

            else
                []

        replyLine : List (Ui.Element UiId)
        replyLine =
            case composer.replyTo of
                Just number ->
                    [ Ui.row
                        gap
                        [ iconOf screen 14 Color.dimTextColor AtChat.Types.ReplyIcon
                        , cutText
                            (width - 80)
                            (Sprite.Sans Sprite.Regular)
                            Color.dimTextColor
                            ("Reply to " ++ authorName local open number)
                        , iconButton screen AtChat.Types.CancelButton 14 Color.textColor AtChat.Types.CloseIcon
                        ]
                    ]

                Nothing ->
                    []

        counter : Ui.Element UiId
        counter =
            characterCounter composer.draft

        typingRow : Ui.Element UiId
        typingRow =
            Ui.row
                gap
                [ cutText
                    (width - Coord.xRaw (Ui.size counter) - gap)
                    (Sprite.Sans Sprite.Regular)
                    Color.dimTextColor
                    (typingText local typists)
                    |> Ui.left (Units.ui (width - Coord.xRaw (Ui.size counter) - gap))
                , counter
                ]

        suggestionLines : List (Ui.Element UiId)
        suggestionLines =
            case data.mention of
                Just mention ->
                    if mention.box == AtChat.Types.MessageInput then
                        suggestionList width data mention

                    else
                        []

                Nothing ->
                    []

        placeholder : String
        placeholder =
            case open of
                Just (OpenThread _ _ _) ->
                    "Write a message in this thread"

                Just (OpenChannel (AtChat.Id.GuildOrDmId_Guild _) conversation) ->
                    "Write a message in " ++ String.replace "# " "#" conversation.name

                Just (OpenChannel (AtChat.Id.GuildOrDmId_Dm { otherUserId }) conversation) ->
                    if otherUserId == local.localUser.session.userId then
                        "Write a message to yourself"

                    else
                        "Write a message to " ++ conversation.name

                Nothing ->
                    ""
    in
    Ui.column
        2
        (e2eeLines width local open model
            ++ attachmentLines width composer
            ++ newMessagesLine
            ++ suggestionLines
            ++ replyLine
            ++ [ typingRow
               , Ui.rowBottom
                    gap
                    [ Ui.richTextInput (messageInput placeholder windowSize local composer.draft)
                    , bigIconButton screen AtChat.Types.AttachButton Color.textColor AtChat.Types.AttachmentIcon
                    , bigIconButton screen AtChat.Types.SendButton Color.textColor AtChat.Types.SendIcon
                    ]
               ]
        )


{-| Shown once a message is close to the longest the server takes, as at-chat shows it.
-}
characterCounter : String -> Ui.Element id
characterCounter text =
    let
        left : Int
        left =
            maxMessageLength - String.length text
    in
    if left <= 900 then
        Ui.colorText
            (if left < 0 then
                Color.errorColor

             else
                Color.dimTextColor
            )
            (String.fromInt left ++ "/" ++ String.fromInt maxMessageLength)

    else
        Ui.empty


suggestionList : Int -> LoggedInData -> Mention -> List (Ui.Element UiId)
suggestionList width data mention =
    List.indexedMap
        (\index name ->
            Ui.customButton
                { id = UiId.AtChat (AtChat.Types.SuggestionButton index)
                , pad = Ui.padXY 6 1
                , inFront = []
                , style =
                    if index == mention.chosen then
                        Ui.FillOnly Color.gitSelectedRowColor

                    else
                        Ui.NoBorderOrFill
                , borderAndFillFocus = Ui.BorderOnly { borderWidth = 2, borderColor = Color.highlightColor }
                }
                (cutText
                    (width - 12)
                    (Sprite.Sans Sprite.Regular)
                    Color.textColor
                    (String.fromChar mention.trigger ++ name)
                    |> Ui.left (Units.ui (width - 12))
                )
        )
        (suggestions data mention)


{-| How long after someone was last heard typing they still are: the website tells the server
every 7 seconds (at-chat's typingDebouncerDelay, and a second more).
-}
typingWindow : Int
typingWindow =
    8000


typingText : AtChat.LocalState.LocalState -> List Typist -> String
typingText local typists =
    case
        List.filter (\typist -> typist.editing == Nothing) typists
            |> List.map (\{ userId } -> userName local userId)
    of
        [] ->
            " "

        [ one ] ->
            one ++ " is typing..."

        [ one, two ] ->
            one ++ " and " ++ two ++ " are typing..."

        [ one, two, three ] ->
            one ++ ", " ++ two ++ " and " ++ three ++ " are typing..."

        _ ->
            "Several people are typing..."


authorName : AtChat.LocalState.LocalState -> Maybe Open -> Int -> String
authorName local open number =
    case open of
        Just (OpenChannel _ conversation) ->
            authorOf local number conversation

        Just (OpenThread _ _ conversation) ->
            authorOf local number conversation

        Nothing ->
            "someone"


{-| Above the message box: the files that go with the next message, and how far each upload is.
-}
attachmentLines : Int -> Composer -> List (Ui.Element UiId)
attachmentLines width composer =
    SeqDict.toList composer.attachments
        |> List.map
            (\( number, attachment ) ->
                let
                    ( color, status ) =
                        case attachment.state of
                            Encrypting ->
                                ( Color.dimTextColor, "encrypting" )

                            Uploading ->
                                ( Color.dimTextColor, "uploading" )

                            Uploaded _ ->
                                ( Color.dimTextColor, sizeToString attachment.size )

                            UploadFailed reason ->
                                ( Color.errorColor, "not sent: " ++ reason )
                in
                Ui.row
                    gap
                    [ Ui.colorText
                        color
                        (Sprite.ellipsis
                            Sprite.Small
                            (Sprite.Sans Sprite.Regular)
                            (Units.ui (width - 80))
                            ("[!" ++ String.fromInt number ++ "] " ++ attachment.name ++ ", " ++ status)
                        )
                    , Ui.button
                        { id = UiId.AtChat (AtChat.Types.RemoveAttachmentButton number), pad = Ui.padXY 6 0 }
                        (Ui.text "Remove")
                    ]
            )


{-| Above the box of a direct message: what its end-to-end encryption needs from the user.
-}
e2eeLines : Int -> AtChat.LocalState.LocalState -> Maybe Open -> Model -> List (Ui.Element UiId)
e2eeLines width local open model =
    let
        line : Color -> String -> Ui.Element UiId
        line color text =
            wrapped width color text

        -- Only when both people have a key (the website's private key setting).
        requestButton : List (Ui.Element UiId)
        requestButton =
            case
                Maybe.map2
                    Tuple.pair
                    model.privateKey
                    (open
                        |> Maybe.andThen openDm
                        |> Maybe.andThen
                            (\otherUserId -> SeqDict.get otherUserId (AtChat.User.allUsers local.localUser))
                        |> Maybe.andThen .publicKey
                    )
            of
                Just _ ->
                    Ui.button
                        { id = UiId.AtChat AtChat.Types.RequestE2eeButton, pad = Ui.padXY 6 0 }
                        (Ui.text "Ask to encrypt this conversation")
                        :: error

                Nothing ->
                    []

        keyBox : Ui.Element UiId
        keyBox =
            Ui.row
                gap
                [ Ui.textInput
                    { id = UiId.AtChat AtChat.Types.PrivateKeyInput, style = privateKeyInputStyle, isValid = True }
                , Ui.button { id = UiId.AtChat AtChat.Types.PrivateKeyButton, pad = Ui.padXY 6 0 } (Ui.text "Use key")
                ]

        error : List (Ui.Element UiId)
        error =
            case model.privateKeyError of
                Just text ->
                    [ line Color.errorColor text ]

                Nothing ->
                    []
    in
    case open |> Maybe.andThen openDm of
        Just otherUserId ->
            case SeqDict.get otherUserId local.dmChannels |> Maybe.map .e2ee of
                Just (AtChat.DmChannel.E2eeEnabled _) ->
                    if model.privateKey == Nothing then
                        line
                            Color.dimTextColor
                            "This conversation is end-to-end encrypted. To read and write in it, enter your private key (the website shows it under encryption):"
                            :: keyBox
                            :: error

                    else
                        error

                Just (AtChat.DmChannel.E2eeRequestedBy ( userId, _ )) ->
                    -- In the conversation with oneself, one's own request is accepted as at-chat does.
                    if userId == local.localUser.session.userId && otherUserId /= userId then
                        line
                            Color.dimTextColor
                            ("Waiting for " ++ userName local otherUserId ++ " to accept end-to-end encryption.")
                            :: Ui.button
                                { id = UiId.AtChat AtChat.Types.CancelE2eeButton, pad = Ui.padXY 6 0 }
                                (Ui.text "Cancel the request")
                            :: error

                    else
                        line Color.dimTextColor (userName local userId ++ " asked to turn on end-to-end encryption.")
                            :: (if model.privateKey == Nothing then
                                    [ line
                                        Color.dimTextColor
                                        "To accept, first enter your private key (the website shows it under encryption):"
                                    , keyBox
                                    ]

                                else
                                    []
                               )
                            ++ Ui.row
                                gap
                                [ Ui.button
                                    { id = UiId.AtChat AtChat.Types.AcceptE2eeButton, pad = Ui.padXY 6 0 }
                                    (Ui.text "Accept")
                                , Ui.button
                                    { id = UiId.AtChat AtChat.Types.DeclineE2eeButton, pad = Ui.padXY 6 0 }
                                    (Ui.text "Decline")
                                ]
                            :: error

                Just (AtChat.DmChannel.E2eeDeclinedBy declinedBy) ->
                    if declinedBy == local.localUser.session.userId then
                        requestButton

                    else
                        [ line Color.dimTextColor (userName local declinedBy ++ " declined end-to-end encryption.") ]

                Just (AtChat.DmChannel.E2eeDisabled _) ->
                    requestButton

                Nothing ->
                    []

        Nothing ->
            []


{-| The private key box: masked, as it is a secret.
-}
privateKeyInputStyle : TextInput.Style
privateKeyInputStyle =
    { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = Units.ui 260, masked = True }


authorOf : AtChat.LocalState.LocalState -> Int -> Conversation messageId -> String
authorOf local id conversation =
    case AtChat.MessageArray.get (AtChat.Id.fromInt id) conversation.messages of
        Just message ->
            case messageAuthor message of
                Just userId ->
                    userName local userId

                Nothing ->
                    "a message"

        Nothing ->
            "a message"


messageAuthor : AtChat.Message.Message messageId userId channelId -> Maybe userId
messageAuthor message =
    case message of
        AtChat.Message.UserTextMessage data ->
            Just data.createdBy

        AtChat.Message.EncryptedUserTextMessage data ->
            Just data.createdBy

        AtChat.Message.UserJoinedMessage _ userId _ _ ->
            Just userId

        AtChat.Message.DeletedMessage _ ->
            Nothing

        AtChat.Message.CallStarted data ->
            Just data.startedBy

        AtChat.Message.GameStarted _ ->
            Nothing


type alias MessageContext =
    { width : Int
    , screen : Maybe DrawnOn
    , -- The messages that are end-to-end encrypted.
      encrypted : List Int
    , windowSize : Coord Units.UiPixels
    , timeZone : AtChat.Effect.Time.Zone
    , local : AtChat.LocalState.LocalState
    , data : LoggedInData
    , composer : Composer
    , -- The messages someone else is editing right now.
      editedByOthers : List Int
    , pictures : SeqDict String { number : Int, state : PictureState, key : Maybe Bytes }
    , threads : SeqDict (AtChat.Id.Id AtChat.Id.ChannelMessageId) Int
    , inThread : Bool
    , decrypted : Decrypted
    }


{-| The messages as the list draws them, with a line where the day changes and one over the
new ones.
-}
messageItems : MessageContext -> Maybe ThreadRoot -> Conversation messageId -> List MessageItem
messageItems context root conversation =
    let
        loaded :
            List
                ( AtChat.Id.Id messageId
                , AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
                )
        loaded =
            AtChat.MessageArray.toList conversation.messages |> List.map (Tuple.mapSecond (readable context.decrypted))

        plainItem : Ui.Element UiId -> MessageItem
        plainItem element =
            { number = Nothing, view = element }

        start : List MessageItem
        start =
            if AtChat.Id.toInt conversation.visibleMessages.oldest == 0 && not context.inThread then
                [ plainItem (Ui.colorText Color.dimTextColor (startText context conversation.name)) ]

            else
                []

        older : List MessageItem
        older =
            if conversation.visibleMessages.loadingMessages then
                [ plainItem (Ui.colorText Color.dimTextColor "Loading...") ]

            else if AtChat.Id.toInt conversation.visibleMessages.oldest > 0 then
                [ plainItem
                    (Ui.button
                        { id = UiId.AtChat AtChat.Types.OlderMessagesButton, pad = Ui.padXY 6 0 }
                        (Ui.text "Older messages")
                    )
                ]

            else
                []

        -- The message a thread hangs off, shown above it (its buttons aren't, as its number is
        -- in the channel).
        rootView : List MessageItem
        rootView =
            case root of
                Just { message, repliedTo } ->
                    [ plainItem
                        (Ui.el
                            { pad = Ui.padXY 0 4, style = Ui.NoBorderOrFill }
                            (withAuthorIcon
                                context
                                Nothing
                                message
                                (\narrow ->
                                    messageBody
                                        narrow
                                        Nothing
                                        (\replyId -> repliedTo replyId |> Maybe.map (readable context.decrypted))
                                        (readable context.decrypted message)
                                        |> Ui.column 2
                                )
                            )
                        )
                    ]

                Nothing ->
                    []

        lookUp :
            AtChat.Id.Id messageId
            -> Maybe (AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
        lookUp replyId =
            AtChat.MessageArray.get replyId conversation.messages |> Maybe.map (readable context.decrypted)

        -- Those that came encrypted get a lock.
        withLocks : MessageContext
        withLocks =
            { context
                | encrypted =
                    AtChat.MessageArray.toList conversation.messages
                        |> List.filterMap
                            (\( id, message ) ->
                                case message of
                                    AtChat.Message.EncryptedUserTextMessage _ ->
                                        Just (AtChat.Id.toInt id)

                                    _ ->
                                        Nothing
                            )
            }

        -- The last message seen before; -1 when none was.
        viewed : Maybe Int
        viewed =
            previouslyViewed context.local

        body : List MessageItem
        body =
            List.foldl
                (\( id, message ) walk ->
                    let
                        number : Int
                        number =
                            AtChat.Id.toInt id

                        day : ( Int, Time.Month, Int )
                        day =
                            dayOf context.timeZone (AtChat.Message.createdAt message)

                        newDay : Bool
                        newDay =
                            walk.day /= Just day

                        firstNew : Bool
                        firstNew =
                            case viewed of
                                Just seen ->
                                    walk.previous <= seen && seen < number

                                Nothing ->
                                    False

                        line : List MessageItem
                        line =
                            if newDay || firstNew then
                                [ plainItem
                                    (dividerLine context.width
                                        firstNew
                                        (if newDay then
                                            dayLabel day

                                         else
                                            ""
                                        )
                                    )
                                ]

                            else
                                []

                        item : MessageItem
                        item =
                            { number = Just number, view = messageView withLocks number lookUp message }
                    in
                    { day = Just day, previous = number, items = item :: List.reverse line ++ walk.items }
                )
                { day = Nothing, previous = -1, items = [] }
                loaded
                |> .items
                |> List.reverse
    in
    start
        ++ rootView
        ++ older
        ++ (if List.isEmpty loaded && not conversation.visibleMessages.loadingMessages then
                [ plainItem (Ui.colorText Color.dimTextColor "No messages yet.") ]

            else
                body
           )


startText : MessageContext -> String -> String
startText context name =
    case context.data.selected of
        Just (AtChat.Id.GuildOrDmId_Dm { otherUserId }) ->
            if otherUserId == context.local.localUser.session.userId then
                "This is the start of a conversation with yourself"

            else
                "This is the start of your conversation with " ++ name

        Just (AtChat.Id.GuildOrDmId_Guild _) ->
            "This is the start of " ++ String.replace "# " "#" name

        Nothing ->
            ""


dayOf : AtChat.Effect.Time.Zone -> Time.Posix -> ( Int, Time.Month, Int )
dayOf timeZone time =
    ( AtChat.Effect.Time.toYear timeZone time
    , AtChat.Effect.Time.toMonth timeZone time
    , AtChat.Effect.Time.toDay timeZone time
    )


{-| A date as at-chat writes it, such as "December 26, 2026".
-}
dayLabel : ( Int, Time.Month, Int ) -> String
dayLabel ( year, month, day ) =
    fullMonthName month ++ " " ++ String.fromInt day ++ ", " ++ String.fromInt year


fullMonthName : Time.Month -> String
fullMonthName month =
    case month of
        Time.Jan ->
            "January"

        Time.Feb ->
            "February"

        Time.Mar ->
            "March"

        Time.Apr ->
            "April"

        Time.May ->
            "May"

        Time.Jun ->
            "June"

        Time.Jul ->
            "July"

        Time.Aug ->
            "August"

        Time.Sep ->
            "September"

        Time.Oct ->
            "October"

        Time.Nov ->
            "November"

        Time.Dec ->
            "December"


{-| A line across the list with `label` in its middle: red with "new" over the first new
message.
-}
dividerLine : Int -> Bool -> String -> Ui.Element UiId
dividerLine width isNew label =
    let
        color : Color
        color =
            if isNew then
                Color.atChatBadgeColor

            else
                Color.outlineColor

        words : Ui.Element UiId
        words =
            Ui.row
                6
                (List.filterMap identity
                    [ if label == "" then
                        Nothing

                      else
                        Just (Ui.colorText Color.dimTextColor label)
                    , if isNew then
                        Just (Ui.colorText Color.atChatBadgeColor "new")

                      else
                        Nothing
                    ]
                )

        rule : Int -> Ui.Element UiId
        rule length =
            Ui.elWithSize
                { size = Coord.xy (max 0 length) 1, pad = Ui.noPadding, style = Ui.FillOnly color }
                (\_ -> Ui.empty)

        side : Int
        side =
            (width - Coord.xRaw (Ui.size words) - 12) // 2
    in
    Ui.row 6 [ rule side, words, rule side ]


{-| A message and its thread's size. Its buttons show at its top right while the mouse is over
it, as on at-chat.
-}
messageView :
    MessageContext
    -> Int
    ->
        (AtChat.Id.Id messageId
         -> Maybe (AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
        )
    -> AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
    -> Ui.Element UiId
messageView context number lookUp message =
    let
        myId : AtChat.Id.Id AtChat.Id.UserId
        myId =
            context.local.localUser.session.userId

        isMine : Bool
        isMine =
            messageAuthor message == Just myId

        isText : Bool
        isText =
            case message of
                AtChat.Message.UserTextMessage _ ->
                    True

                _ ->
                    False

        mentionsMe : Bool
        mentionsMe =
            case message of
                AtChat.Message.UserTextMessage data ->
                    SeqSet.member myId (AtChat.RichText.mentionsUser data.content.content)

                _ ->
                    False

        beingEdited : Bool
        beingEdited =
            Maybe.map .number context.composer.editing == Just number

        threadSize : Maybe Int
        threadSize =
            if context.inThread then
                Nothing

            else
                SeqDict.get (AtChat.Id.fromInt number) context.threads

        smallButton : AtChat.Types.UiId -> String -> Ui.Element UiId
        smallButton id label =
            Ui.button { id = UiId.AtChat id, pad = Ui.padXY 4 0 } (Ui.text label)

        toolButton : AtChat.Types.UiId -> AtChat.Types.Icon -> Ui.Element UiId
        toolButton id icon =
            bigIconButton context.screen id Color.textColor icon

        buttons : Ui.Element UiId
        buttons =
            Ui.el
                { pad = Ui.noPadding, style = Ui.FillOnly Color.fillColor }
                (Ui.row
                    0
                    (List.indexedMap
                        (\index emoji -> sizedButton (AtChat.Types.QuickReaction number index) (Ui.text emoji))
                        quickReactions
                        ++ (if isText then
                                [ toolButton (AtChat.Types.ReplyButton number) AtChat.Types.ReplyIcon ]

                            else
                                []
                           )
                        -- With a thread, the button under the message opens it.
                        ++ (if context.inThread || threadSize /= Nothing then
                                []

                            else
                                [ toolButton (AtChat.Types.ThreadButton number) AtChat.Types.HashtagIcon ]
                           )
                        ++ (if isMine && isText then
                                [ toolButton (AtChat.Types.EditButton number) AtChat.Types.PencilIcon ]

                            else
                                []
                           )
                        ++ (if isText then
                                [ toolButton (AtChat.Types.CopyButton number) AtChat.Types.CopyIcon ]

                            else
                                []
                           )
                        ++ [ toolButton (AtChat.Types.UnreadButton number) AtChat.Types.BackwardIcon ]
                        ++ (if isMine && isText then
                                [ if context.data.confirmingDelete == Just number then
                                    sizedButton (AtChat.Types.DeleteButton number) (Ui.text "Really delete?")

                                  else
                                    bigIconButton
                                        context.screen
                                        (AtChat.Types.DeleteButton number)
                                        Color.errorColor
                                        AtChat.Types.DeleteIcon
                                ]

                            else
                                []
                           )
                    )
                )

        content : Ui.Element UiId
        content =
            Ui.left (Units.ui context.width)
                (withAuthorIcon context
                    (Just number)
                    message
                    (\narrow ->
                        Ui.column 2
                            (messageBody narrow (Just number) lookUp message
                                ++ (case threadSize of
                                        Just size ->
                                            [ smallButton
                                                (AtChat.Types.ThreadButton number)
                                                (if size == 1 then
                                                    "1 reply in its thread"

                                                 else
                                                    String.fromInt size ++ " replies in its thread"
                                                )
                                            ]

                                        Nothing ->
                                            []
                                   )
                            )
                    )
                )

        -- The one replied to or jumped to, or one that mentions this user, has a background.
        marked : Ui.Element UiId
        marked =
            if context.composer.replyTo == Just number || context.data.highlighted == Just number then
                Ui.el { pad = Ui.noPadding, style = Ui.FillOnly Color.atChatHighlightColor } content

            else if mentionsMe then
                Ui.el { pad = Ui.noPadding, style = Ui.FillOnly Color.atChatMentionColor } content

            else
                content
    in
    if beingEdited then
        marked

    else
        Ui.showOnHover
            (UiId.AtChat (AtChat.Types.MessageHover number))
            ( Coord.xy (max 0 (context.width - Coord.xRaw (Ui.size buttons) - Scrollbar.width)) 0, buttons )
            marked


{-| A message with its author's picture to its left, as at-chat shows it: `content` gets the
context with the width that is left. Pressing the picture of a message with a number opens a
direct message with its author.
-}
withAuthorIcon :
    MessageContext
    -> Maybe Int
    -> AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) channelId
    -> (MessageContext -> Ui.Element UiId)
    -> Ui.Element UiId
withAuthorIcon context number message content =
    let
        icon : Ui.Element UiId
        icon =
            case messageAuthor message of
                Just userId ->
                    let
                        picture : Ui.Element UiId
                        picture =
                            iconView
                                context.pictures
                                messageIconSize
                                (userIcon context.local userId)
                                (userName context.local userId)
                    in
                    case number of
                        Just number2 ->
                            Ui.customButton
                                { id = UiId.AtChat (AtChat.Types.AuthorButton number2)
                                , pad = Ui.noPadding
                                , inFront = []
                                , style = Ui.NoBorderOrFill
                                , borderAndFillFocus =
                                    Ui.BorderOnly
                                        { borderWidth = 2, borderColor = Color.highlightColor }
                                }
                                picture

                        Nothing ->
                            picture

                Nothing ->
                    Ui.elWithSize
                        { size = Coord.xy messageIconSize 1, pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                        (\_ -> Ui.empty)
    in
    Ui.rowTop 8 [ icon, content { context | width = context.width - messageIconSize - 8 } ]


{-| What it replies to, who wrote it and when, its text (or the box it is edited in), its files
and (if `number` is given) its reactions.
-}
messageBody :
    MessageContext
    -> Maybe Int
    ->
        (AtChat.Id.Id messageId
         -> Maybe (AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
        )
    -> AtChat.Message.Message messageId (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId)
    -> List (Ui.Element UiId)
messageBody context number lookUp message =
    let
        local : AtChat.LocalState.LocalState
        local =
            context.local

        byLine : AtChat.Id.Id AtChat.Id.UserId -> Time.Posix -> Ui.Element UiId
        byLine userId time =
            let
                words : Ui.Element UiId
                words =
                    Ui.customText
                        Sprite.Small
                        (segment Color.textColor (Sprite.Sans Sprite.Bold) (userName local userId)
                            :: segment
                                Color.dimTextColor
                                (Sprite.Sans Sprite.Regular)
                                ("  " ++ timeToString context.timeZone time)
                            :: (if
                                    Maybe.map (\number2 -> List.member number2 context.editedByOthers) number
                                        == Just True
                                then
                                    [ segment Color.dimTextColor (Sprite.Sans Sprite.Italic) "  (editing...)" ]

                                else
                                    []
                               )
                        )
            in
            if Maybe.map (\number2 -> List.member number2 context.encrypted) number == Just True then
                Ui.row 4 [ words, iconOf context.screen 12 Color.dimTextColor AtChat.Types.LockIcon ]

            else
                words

        note : String -> Ui.Element UiId
        note text =
            Ui.customTextWrapped
                Sprite.Small
                (Units.ui context.width)
                [ segment Color.dimTextColor (Sprite.Sans Sprite.Italic) text ]

        reactionsRow : List (Ui.Element UiId)
        reactionsRow =
            case number of
                Just number2 ->
                    case reactionsOf number2 context.data of
                        [] ->
                            []

                        reactions ->
                            [ Ui.row
                                4
                                (List.indexedMap
                                    (\index ( emoji, { count, mine } ) ->
                                        Ui.customButton
                                            { id = UiId.AtChat (AtChat.Types.ReactionButton number2 index)
                                            , pad = Ui.padXY 4 0
                                            , inFront = []
                                            , style =
                                                if mine then
                                                    Ui.BorderAndFill
                                                        { borderWidth = 1
                                                        , borderColor = Color.highlightColor
                                                        , fillColor = Color.gitSelectedRowColor
                                                        }

                                                else
                                                    Ui.BorderOnly { borderWidth = 1, borderColor = Color.outlineColor }
                                            , borderAndFillFocus =
                                                Ui.BorderOnly
                                                    { borderWidth = 1, borderColor = Color.highlightColor }
                                            }
                                            (Ui.text (emojiToString emoji ++ " " ++ String.fromInt count))
                                    )
                                    reactions
                                )
                            ]

                Nothing ->
                    []

        replyPreview : AtChat.Id.Id messageId -> Ui.Element UiId
        replyPreview replyId =
            let
                words : String
                words =
                    case lookUp replyId of
                        Just (AtChat.Message.UserTextMessage replied) ->
                            userName local replied.createdBy
                                ++ ": "
                                ++ plainText local (Nonempty.toList replied.content.content)

                        Just _ ->
                            "a message"

                        Nothing ->
                            "an older message"

                text : Ui.Element UiId
                text =
                    Ui.row
                        4
                        [ iconOf context.screen 14 Color.dimTextColor AtChat.Types.ReplyIcon
                        , cutText (context.width - 18) (Sprite.Sans Sprite.Regular) Color.dimTextColor words
                        ]
            in
            case number of
                Just number2 ->
                    Ui.customButton
                        { id = UiId.AtChat (AtChat.Types.JumpButton number2 (AtChat.Id.toInt replyId))
                        , pad = Ui.noPadding
                        , inFront = []
                        , style = Ui.NoBorderOrFill
                        , borderAndFillFocus = Ui.BorderOnly { borderWidth = 1, borderColor = Color.highlightColor }
                        }
                        text

                Nothing ->
                    text

        repliedTo : AtChat.Message.RepliedTo messageId -> List (Ui.Element UiId)
        repliedTo reply =
            case reply of
                AtChat.Message.NoReply ->
                    []

                AtChat.Message.RepliedToMessage replyId ->
                    [ replyPreview replyId ]

                AtChat.Message.RepliedToGame _ _ ->
                    [ note "A reply to a game" ]

        editBox : Edit -> List (Ui.Element UiId)
        editBox edit =
            Ui.richTextInput (editInput context.windowSize local edit.text)
                :: (case context.data.mention of
                        Just mention ->
                            if mention.box == AtChat.Types.EditInput then
                                suggestionList context.width context.data mention

                            else
                                []

                        Nothing ->
                            []
                   )
                ++ [ Ui.row
                        gap
                        [ Ui.colorText Color.dimTextColor "Enter to save, Escape to cancel"
                        , Ui.button
                            { id = UiId.AtChat AtChat.Types.CancelEditButton, pad = Ui.padXY 6 0 }
                            (Ui.text "Cancel")
                        , Ui.button
                            { id = UiId.AtChat AtChat.Types.SaveEditButton, pad = Ui.padXY 6 0 }
                            (Ui.text "Save")
                        , characterCounter edit.text
                        ]
                   ]

        richText :
            Nonempty (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
            -> Maybe Time.Posix
            -> Ui.Element UiId
        richText content editedAt =
            let
                style : TextStyle
                style =
                    { plain
                        | hiddenSpoiler =
                            if SeqSet.member (Maybe.withDefault -1 number) context.data.revealed then
                                Nothing

                            else
                                Just ("at-chat:spoiler/" ++ String.fromInt (Maybe.withDefault -1 number))
                    }
            in
            Ui.customTextWrapped
                Sprite.Small
                (Units.ui context.width)
                (richTextSegments
                    context.timeZone
                    { user = userName local, channel = channelName local }
                    style
                    (Nonempty.toList content)
                    ++ (case editedAt of
                            Just _ ->
                                [ segment Color.dimTextColor (Sprite.Sans Sprite.Regular) " (edited)" ]

                            Nothing ->
                                []
                       )
                )
                |> Ui.links (UiId.AtChat (AtChat.Types.MessageLink (Maybe.withDefault -1 number)))
    in
    case message of
        AtChat.Message.UserTextMessage data ->
            repliedTo data.repliedTo
                ++ (byLine data.createdBy data.createdAt
                        :: (case context.composer.editing of
                                Just edit ->
                                    if number == Just edit.number then
                                        editBox edit

                                    else
                                        [ richText data.content.content data.editedAt ]

                                Nothing ->
                                    [ richText data.content.content data.editedAt ]
                           )
                   )
                ++ List.map (fileView context number) (attachedFiles message)
                ++ reactionsRow

        AtChat.Message.EncryptedUserTextMessage data ->
            [ byLine data.createdBy data.createdAt, note "An encrypted message (this app can't read those)" ]

        AtChat.Message.UserJoinedMessage _ userId _ _ ->
            note (userName local userId ++ " joined") :: reactionsRow

        AtChat.Message.DeletedMessage _ ->
            [ note "Message deleted" ]

        AtChat.Message.CallStarted data ->
            [ note (userName local data.startedBy ++ " started a call") ]

        AtChat.Message.GameStarted _ ->
            [ note "A game (this app can't show those)" ]


emojiToString : AtChat.Emoji.EmojiOrCustomEmoji -> String
emojiToString emoji =
    case emoji of
        AtChat.Emoji.EmojiOrCustomEmoji_Emoji (AtChat.Emoji.UnicodeEmoji text) ->
            text

        AtChat.Emoji.EmojiOrCustomEmoji_CustomEmoji id ->
            AtChat.CustomEmoji.idToString id


{-| An attached file: a picture is shown (pressing it opens it in the web viewer), another file
is named, as a link.
-}
fileView : MessageContext -> Maybe Int -> AttachedFile -> Ui.Element UiId
fileView context number file =
    let
        label : Ui.Element UiId
        label =
            Ui.row
                4
                [ iconOf context.screen 14 Color.dimTextColor AtChat.Types.AttachmentIcon
                , Ui.customText
                    Sprite.Small
                    [ { text =
                            Sprite.ellipsis
                                Sprite.Small
                                (Sprite.Sans Sprite.Regular)
                                (Units.ui (context.width - 18))
                                (file.name ++ " (" ++ sizeToString file.size ++ ")")
                      , color =
                            if file.url == Nothing then
                                Color.dimTextColor

                            else
                                Color.linkColor
                      , font = Sprite.Sans Sprite.Regular
                      , decorations = []
                      , link = file.url
                      }
                    ]
                    |> Ui.links (UiId.AtChat (AtChat.Types.MessageLink (Maybe.withDefault -1 number)))
                ]

        picture : Maybe (Ui.Element UiId)
        picture =
            file.pictureUrl
                |> Maybe.andThen (\url -> SeqDict.get url context.pictures)
                |> Maybe.andThen
                    (\entry ->
                        case entry.state of
                            PictureLoaded data ->
                                Just (Ui.shrunkPicture ( min context.width 400, 300 ) data)

                            PictureLoading ->
                                Just (Ui.colorText Color.dimTextColor "Loading a picture...")

                            PictureFailed ->
                                Nothing
                    )
    in
    case ( picture, number ) of
        ( Just picture2, Just number2 ) ->
            Ui.customButton
                { id = UiId.AtChat (AtChat.Types.PictureButton number2 file.fileId)
                , pad = Ui.noPadding
                , inFront = []
                , style = Ui.NoBorderOrFill
                , borderAndFillFocus = Ui.BorderOnly { borderWidth = 2, borderColor = Color.highlightColor }
                }
                picture2

        ( Just picture2, Nothing ) ->
            picture2

        ( Nothing, _ ) ->
            label


sizeToString : Int -> String
sizeToString bytes =
    if bytes < 1024 then
        String.fromInt bytes ++ " bytes"

    else if bytes < 1024 * 1024 then
        String.fromInt (bytes // 1024) ++ " kB"

    else
        String.fromInt (bytes // (1024 * 1024)) ++ " MB"


timeToString : AtChat.Effect.Time.Zone -> Time.Posix -> String
timeToString timeZone time =
    String.padLeft 2 '0' (String.fromInt (AtChat.Effect.Time.toHour timeZone time))
        ++ ":"
        ++ String.padLeft 2 '0' (String.fromInt (AtChat.Effect.Time.toMinute timeZone time))


{-| How the text around a piece of rich text looks.
-}
type alias TextStyle =
    { bold : Bool
    , italic : Bool
    , decorations : List Sprite.Decoration
    , color : Color
    , -- While spoilers are hidden, the link that shows them.
      hiddenSpoiler : Maybe String
    }


plain : TextStyle
plain =
    { bold = False, italic = False, decorations = [], color = Color.textColor, hiddenSpoiler = Nothing }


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
the website; spoilers are hidden until pressed, block quotes and bullets have their markers.
-}
richTextSegments :
    AtChat.Effect.Time.Zone
    -> { user : AtChat.Id.Id AtChat.Id.UserId -> String, channel : AtChat.Id.Id AtChat.Id.ChannelId -> String }
    -> TextStyle
    -> List (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
    -> List Sprite.Segment
richTextSegments timeZone names style list =
    let
        inner :
            TextStyle
            -> Nonempty (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
            -> List Sprite.Segment
        inner style2 nonempty =
            richTextSegments timeZone names style2 (Nonempty.toList nonempty)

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
                    [ styled { style | color = Color.linkColor, bold = True } ("@" ++ names.user userId) ]

                AtChat.RichText.ChannelMention channelId _ ->
                    [ link
                        ("#" ++ names.channel channelId)
                        ("at-chat:channel/" ++ String.fromInt (AtChat.Id.toInt channelId))
                    ]

                AtChat.RichText.Bold a ->
                    inner { style | bold = True } a

                AtChat.RichText.Italic a ->
                    inner { style | italic = True } a

                AtChat.RichText.Underline a ->
                    inner { style | decorations = Sprite.Underline :: style.decorations } a

                AtChat.RichText.Strikethrough a ->
                    inner { style | decorations = Sprite.Strikethrough :: style.decorations } a

                AtChat.RichText.Spoiler a ->
                    case style.hiddenSpoiler of
                        Just show ->
                            [ link "[spoiler]" show ]

                        Nothing ->
                            inner { style | color = Color.dimTextColor } a

                AtChat.RichText.BlockQuote hasLeadingLineBreak a ->
                    lineBreak hasLeadingLineBreak
                        ++ styled { style | color = Color.dimTextColor } "| "
                        :: richTextSegments timeZone names { style | color = Color.dimTextColor } a

                AtChat.RichText.Heading _ hasLeadingLineBreak a ->
                    lineBreak hasLeadingLineBreak ++ inner { style | bold = True } a

                AtChat.RichText.Hyperlink address ->
                    [ link (AtChat.Url.toString address) (AtChat.Url.toString address) ]

                AtChat.RichText.MarkdownLink label address ->
                    [ link (NonemptyString.toString label) (AtChat.Url.toString address) ]

                AtChat.RichText.InlineCode char rest ->
                    [ { text = String.cons char rest
                      , color = style.color
                      , font = Sprite.Mono
                      , decorations = []
                      , link = Nothing
                      }
                    ]

                AtChat.RichText.CodeBlock _ code ->
                    -- The code has the line breaks next to its ``` in it.
                    [ { text = "\n" ++ withoutOuterLineBreaks code ++ "\n"
                      , color = style.color
                      , font = Sprite.Mono
                      , decorations = []
                      , link = Nothing
                      }
                    ]

                AtChat.RichText.AttachedFile _ ->
                    -- The files are shown under the text.
                    []

                AtChat.RichText.EscapedChar escaped ->
                    [ styled style (AtChat.RichText.escapedCharToString escaped) ]

                AtChat.RichText.Sticker _ ->
                    [ styled { style | color = Color.dimTextColor } "[sticker]" ]

                AtChat.RichText.CustomEmoji id ->
                    [ styled { style | color = Color.dimTextColor } (AtChat.CustomEmoji.idToString id) ]

                AtChat.RichText.BulletPoint hasLeadingLineBreak items ->
                    lineBreak hasLeadingLineBreak
                        ++ (Nonempty.toList items
                                |> List.indexedMap
                                    (\index item ->
                                        (if index == 0 then
                                            styled style "• "

                                         else
                                            styled style "\n• "
                                        )
                                            :: richTextSegments timeZone names style item
                                    )
                                |> List.concat
                           )

                AtChat.RichText.Timestamp time ->
                    [ styled style (AtChat.RichText.dateAndTimeToString timeZone time) ]
        )
        list


{-| Without a line break at its start and one at its end.
-}
withoutOuterLineBreaks : String -> String
withoutOuterLineBreaks text =
    let
        start : String
        start =
            if String.startsWith "\n" text then
                String.dropLeft 1 text

            else
                text
    in
    if String.endsWith "\n" start then
        String.dropRight 1 start

    else
        start


{-| The text of the message box or the in-place editor, cut up as it looks while it is typed (Ui.richTextInput):
the formatting it will have when it is sent, with the markup that makes it dimmed. The time zone doesn't matter:
a time in the text is read and written back in the same one.
-}
inputSegments :
    SeqDict (AtChat.Id.Id AtChat.Id.UserId) { a | name : AtChat.PersonName.PersonName }
    -> SeqDict ( AtChat.Id.Id AtChat.Id.ChannelId, Maybe (AtChat.Id.Id AtChat.Id.ChannelMessageId) ) { name : String }
    -> String
    -> List TextInputMultiline.Segment
inputSegments users channels text =
    case NonemptyString.fromString text of
        Just nonempty ->
            AtChat.RichText.fromNonemptyString AtChat.Effect.Time.utc users channels nonempty
                |> Nonempty.toList
                |> richInputSegments
                    { user =
                        \userId ->
                            SeqDict.get userId users |> Maybe.map (\user -> AtChat.PersonName.toString user.name)
                    , channel = \channel -> SeqDict.get channel channels |> Maybe.map .name
                    }
                    plain
                    Nothing

        Nothing ->
            []


{-| `inputSegments` of a text that isn't a message (the Text editor's): nobody and no channel is
mentioned in it, and only a ``` block goes on past the end of a line, so a long text is quick.
-}
documentSegments : String -> List TextInputMultiline.Segment
documentSegments text =
    let
        plainSegment : String -> TextInputMultiline.Segment
        plainSegment part =
            { text = part
            , shown = Nothing
            , font = styleFont plain
            , color = plain.color
            , background = Nothing
            , decorations = []
            }
    in
    documentParts text
        |> List.map
            (\part ->
                if String.any canBeMarkup part then
                    inputSegments noUsers noChannels part

                else
                    [ plainSegment part ]
            )
        |> List.intersperse [ plainSegment "\n" ]
        |> List.concat


noUsers : SeqDict (AtChat.Id.Id AtChat.Id.UserId) { name : AtChat.PersonName.PersonName }
noUsers =
    SeqDict.empty


noChannels :
    SeqDict
        ( AtChat.Id.Id AtChat.Id.ChannelId
        , Maybe (AtChat.Id.Id AtChat.Id.ChannelMessageId)
        )
        { name : String }
noChannels =
    SeqDict.empty


{-| How a text that isn't a message (the Text editor's) looks once it is written, as at-chat shows a
message that was sent: `documentSegments` without the markup. It is in blocks to stack, as one text
has one size and a `# heading` or `## heading` is bigger than what is around it.
-}
documentPreview : String -> List { fontSize : Sprite.FontSize, segments : List Sprite.Segment }
documentPreview text =
    documentParts text
        |> List.map
            (\part ->
                case NonemptyString.fromString part of
                    Just nonempty ->
                        let
                            parsed =
                                AtChat.RichText.fromNonemptyString AtChat.Effect.Time.utc noUsers noChannels nonempty
                                    |> Nonempty.toList
                        in
                        { fontSize = previewSize parsed
                        , segments =
                            richTextSegments AtChat.Effect.Time.utc { user = \_ -> "", channel = \_ -> "" } plain parsed
                        }

                    Nothing ->
                        { fontSize = Sprite.Small, segments = [] }
            )
        |> List.foldr
            (\block below ->
                case below of
                    next :: rest ->
                        if next.fontSize == block.fontSize then
                            { block | segments = block.segments ++ styled plain "\n" :: next.segments } :: rest

                        else
                            block :: below

                    [] ->
                        [ block ]
            )
            []


{-| A line that is a `# ` or `## ` heading is bigger in the Text editor's preview.
-}
previewSize : List (AtChat.RichText.RichText userId channelId) -> Sprite.FontSize
previewSize parsed =
    case parsed of
        [ AtChat.RichText.Heading level _ _ ] ->
            case level of
                AtChat.RichText.H1 ->
                    Sprite.VeryBig

                AtChat.RichText.H2 ->
                    Sprite.Big

                AtChat.RichText.H3 ->
                    Sprite.Small

                AtChat.RichText.Small ->
                    Sprite.Small

        _ ->
            Sprite.Small


{-| Whether a character can be part of something `inputSegments` shows in another way than plain
text. Most lines have none, and needn't be parsed.
-}
canBeMarkup : Char -> Bool
canBeMarkup char =
    -- Custom emoji and stickers are sent as invisible characters, all past the letters.
    String.contains (String.fromChar char) "*_~|`#>[<:\\" || Char.toCode char >= 0x2000


{-| The lines of a text, those of a ``` block together. One that isn't closed is no block.
-}
documentParts : String -> List String
documentParts text =
    let
        ( parts, open ) =
            List.foldl
                (\line ( done, block ) ->
                    if List.isEmpty block then
                        if List.length (String.indexes "```" line) == 1 then
                            ( done, [ line ] )

                        else
                            ( line :: done, [] )

                    else if String.contains "```" line then
                        ( String.join "\n" (List.reverse (line :: block)) :: done, [] )

                    else
                        ( done, line :: block )
                )
                ( [], [] )
                (String.split "\n" text)
    in
    List.reverse (open ++ parts)


{-| `inputSegments` of a part of the text, with the look and background around it. Unlike `richTextSegments`,
it keeps every character that was typed (AtChat.RichText.toString gives the same text).
-}
richInputSegments :
    { user : AtChat.Id.Id AtChat.Id.UserId -> Maybe String
    , channel : ( AtChat.Id.Id AtChat.Id.ChannelId, Maybe (AtChat.Id.Id AtChat.Id.ChannelMessageId) ) -> Maybe String
    }
    -> TextStyle
    -> Maybe Color
    -> List (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
    -> List TextInputMultiline.Segment
richInputSegments names style background list =
    let
        typed : TextStyle -> String -> TextInputMultiline.Segment
        typed style2 text =
            { text = text
            , shown = Nothing
            , font = styleFont style2
            , color = style2.color
            , background = background
            , decorations = style2.decorations
            }

        markup : String -> TextInputMultiline.Segment
        markup text =
            typed { plain | color = Color.dimTextColor } text

        -- What is sent as a code, which would be invisible characters if it was shown.
        picture : String -> String -> TextInputMultiline.Segment
        picture shown text =
            let
                typedSegment : TextInputMultiline.Segment
                typedSegment =
                    markup text
            in
            { typedSegment | shown = Just shown }

        code : String -> TextInputMultiline.Segment
        code text =
            let
                typedSegment : TextInputMultiline.Segment
                typedSegment =
                    typed style text
            in
            { typedSegment | font = Sprite.Mono, background = Just Color.inputCodeColor }

        mention : String -> TextInputMultiline.Segment
        mention text =
            let
                typedSegment : TextInputMultiline.Segment
                typedSegment =
                    typed { style | color = Color.linkColor } text
            in
            { typedSegment | background = Just Color.inputMentionColor }

        between :
            String
            -> TextStyle
            -> Maybe Color
            -> Nonempty (AtChat.RichText.RichText (AtChat.Id.Id AtChat.Id.UserId) (AtChat.Id.Id AtChat.Id.ChannelId))
            -> List TextInputMultiline.Segment
        between symbol style2 background2 nonempty =
            markup symbol :: richInputSegments names style2 background2 (Nonempty.toList nonempty) ++ [ markup symbol ]

        lineBreak : AtChat.RichText.HasLeadingLineBreak -> String
        lineBreak hasLeadingLineBreak =
            case hasLeadingLineBreak of
                AtChat.RichText.HasLeadingLineBreak ->
                    "\n"

                AtChat.RichText.NoLeadingLineBreak ->
                    ""
    in
    List.concatMap
        (\richText ->
            case richText of
                AtChat.RichText.NormalText char rest ->
                    [ typed style (String.cons char rest) ]

                AtChat.RichText.UserMention userId ->
                    case names.user userId of
                        Just name ->
                            [ mention ("@" ++ name) ]

                        Nothing ->
                            []

                AtChat.RichText.ChannelMention channelId thread ->
                    case names.channel ( channelId, thread ) of
                        Just name ->
                            [ mention ("#" ++ name) ]

                        Nothing ->
                            []

                AtChat.RichText.Bold a ->
                    between "*" { style | bold = True } background a

                AtChat.RichText.Italic a ->
                    between "_" { style | italic = True } background a

                AtChat.RichText.Underline a ->
                    between "__" { style | decorations = Sprite.Underline :: style.decorations } background a

                AtChat.RichText.Strikethrough a ->
                    between "~~" { style | decorations = Sprite.Strikethrough :: style.decorations } background a

                AtChat.RichText.Spoiler a ->
                    between "||" style (Just Color.inputSpoilerColor) a

                AtChat.RichText.BlockQuote hasLeadingLineBreak a ->
                    markup (lineBreak hasLeadingLineBreak ++ "> ")
                        :: List.concatMap
                            (\typedSegment ->
                                -- Every line of the quote starts with the marker.
                                String.split "\n" typedSegment.text
                                    |> List.map (\line -> { typedSegment | text = line })
                                    |> List.intersperse (markup "\n> ")
                            )
                            (richInputSegments names style background a)

                AtChat.RichText.Heading level hasLeadingLineBreak a ->
                    markup (lineBreak hasLeadingLineBreak ++ AtChat.RichText.headingLevelToMarker level)
                        :: richInputSegments names { style | bold = True } background (Nonempty.toList a)

                AtChat.RichText.Hyperlink address ->
                    [ typed { style | color = Color.linkColor } (AtChat.Url.toString address) ]

                AtChat.RichText.MarkdownLink label address ->
                    [ markup "["
                    , typed { style | color = Color.linkColor } (NonemptyString.toString label)
                    , markup ("](" ++ AtChat.Url.toString address ++ ")")
                    ]

                AtChat.RichText.InlineCode char rest ->
                    [ markup "`", code (String.cons char rest), markup "`" ]

                AtChat.RichText.CodeBlock language text ->
                    [ markup
                        (case language of
                            AtChat.RichText.Language language2 ->
                                "```" ++ NonemptyString.toString language2 ++ "\n"

                            AtChat.RichText.NoLanguage ->
                                "```"
                        )
                    , code text
                    , markup "```"
                    ]

                AtChat.RichText.AttachedFile fileId ->
                    [ markup
                        (AtChat.RichText.attachedFilePrefix
                            ++ AtChat.Id.toString fileId
                            ++ AtChat.RichText.attachedFileSuffix
                        )
                    ]

                AtChat.RichText.EscapedChar escaped ->
                    [ markup "\\", typed style (AtChat.RichText.escapedCharToString escaped) ]

                AtChat.RichText.Sticker id ->
                    -- On a line of its own, with an empty one after it.
                    [ markup "\n", picture "[sticker]" (AtChat.Sticker.toBase4 (AtChat.Id.toInt id)), markup "\n\n" ]

                AtChat.RichText.CustomEmoji id ->
                    [ picture "❓" (AtChat.CustomEmoji.idToString id) ]

                AtChat.RichText.BulletPoint hasLeadingLineBreak items ->
                    Nonempty.toList items
                        |> List.indexedMap
                            (\index item ->
                                markup
                                    (if index == 0 then
                                        lineBreak hasLeadingLineBreak ++ "* "

                                     else
                                        "\n* "
                                    )
                                    :: richInputSegments names style background item
                            )
                        |> List.concat

                AtChat.RichText.Timestamp time ->
                    [ markup (AtChat.RichText.dateAndTimeToString AtChat.Effect.Time.utc time) ]
        )
        list


link : String -> String -> Sprite.Segment
link label address =
    { text = label
    , color = Color.linkColor
    , font = Sprite.Sans Sprite.Regular
    , decorations = [ Sprite.Underline ]
    , link = Just address
    }


channelName : AtChat.LocalState.LocalState -> AtChat.Id.Id AtChat.Id.ChannelId -> String
channelName local channelId =
    SeqDict.values local.guilds
        |> List.filterMap (\guild -> SeqDict.get channelId guild.channels)
        |> List.head
        |> Maybe.map (\channel -> AtChat.ChannelName.toString channel.name)
        |> Maybe.withDefault "channel"
