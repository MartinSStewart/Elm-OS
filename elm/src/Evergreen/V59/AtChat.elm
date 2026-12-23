module Evergreen.V59.AtChat exposing (..)

{-| at-chat (<https://at-chat.app>), Martin's chat app, as an Elm OS app: log in with an email
code, read and write in the servers' channels and in direct messages, live.

It speaks Lamdera's WebSocket protocol to at-chat's backend, the way the website's frontend
does, with at-chat's own types and local-state code (elm/src/AtChat, copied from at-chat by a
script and cut down to what this needs). Those types must be the deployed version's
(`appVersion`): when at-chat deploys a newer one, this says to update Elm OS and stops.

-}

import Array
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V54.Units
import Evergreen.V56.Effect
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V57.WebViewer.Picture
import Evergreen.V59.AtChat.ChannelName
import Evergreen.V59.AtChat.CustomEmoji
import Evergreen.V59.AtChat.DmChannel
import Evergreen.V59.AtChat.Effect.Time
import Evergreen.V59.AtChat.EmailAddress
import Evergreen.V59.AtChat.Emoji
import Evergreen.V59.AtChat.Encryption
import Evergreen.V59.AtChat.FileName
import Evergreen.V59.AtChat.FileStatus
import Evergreen.V59.AtChat.GuildName
import Evergreen.V59.AtChat.Id
import Evergreen.V59.AtChat.Local
import Evergreen.V59.AtChat.LocalState
import Evergreen.V59.AtChat.Message
import Evergreen.V59.AtChat.MessageArray
import Evergreen.V59.AtChat.PersonName
import Evergreen.V59.AtChat.Protocol
import Evergreen.V59.AtChat.RichText
import Evergreen.V59.AtChat.SetViewing
import Evergreen.V59.AtChat.Thread
import Evergreen.V59.AtChat.Types
import Evergreen.V59.AtChat.Url
import Evergreen.V59.AtChat.User
import Evergreen.V59.AtChat.UserAgent
import Evergreen.V59.AtChat.UserSession
import Evergreen.V59.AtChat.VisibleMessages
import Evergreen.V59.AtChat.X25519
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.NonemptySet exposing (NonemptySet)
import Evergreen.V59.NonemptyString exposing (NonemptyString)
import Evergreen.V59.Sprite
import Evergreen.V59.TextInput
import Evergreen.V59.Ui
import Evergreen.V59.UiId exposing (UiId)
import Hex
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Time
import Wire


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
    , -- Encrypted messages decrypted, by Encryption.hash of their ciphertext; Nothing for one
      -- that doesn't decrypt.
      decrypted : SeqDict Int (Maybe Content)
    , -- Counts the messages this app encrypted: each gets its own IV from it.
      ivCounter : Int
    , -- The attached pictures of the conversation that is open, and the servers' icons, by
      -- their addresses.
      pictures : SeqDict String { number : Int, state : PictureState, key : Maybe Bytes }
    , pictureCounter : Int
    }


type PictureState
    = PictureLoading
    | PictureLoaded (LargeData Evergreen.V57.WebViewer.Picture.Picture)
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
    | EnterCode Evergreen.V59.AtChat.EmailAddress.EmailAddress (Maybe String)
    | EnterTwoFactorCode (Maybe String)
    | EnterName (Maybe String)


type alias LoggedInData =
    { local : Evergreen.V59.AtChat.Local.Local Evergreen.V59.AtChat.Protocol.LocalMsg Evergreen.V59.AtChat.LocalState.LocalState
    , selected : Maybe Evergreen.V59.AtChat.Id.GuildOrDmId

    -- The thread open in `selected`: the message it hangs off.
    , thread : Maybe (Evergreen.V59.AtChat.Id.Id Evergreen.V59.AtChat.Id.ChannelMessageId)

    -- The message whose buttons (reply, react, edit...) show, by its number in the
    -- conversation that is open.
    , selectedMessage : Maybe Int
    , composing : Composing
    }


{-| What the message box writes.
-}
type Composing
    = NewMessage
    | ReplyingTo Int
    | Editing Int
    | ConfirmingDelete Int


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
    }



-- CONNECTING
-- SENDING AND RECEIVING


{-| What an encrypted message decrypts to.
-}
type alias Content =
    Evergreen.V59.AtChat.Message.MessageContent (Evergreen.V59.AtChat.Id.Id Evergreen.V59.AtChat.Id.UserId) (Evergreen.V59.AtChat.Id.Id Evergreen.V59.AtChat.Id.ChannelId)



-- END-TO-END ENCRYPTION
-- PICTURES
-- EVENTS (see App.Handlers)
-- VIEW
