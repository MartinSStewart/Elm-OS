module Evergreen.V74.AtChat exposing (..)

{-| at-chat (<https://at-chat.app>), Martin's chat app, as an Elm OS app: log in with an email
code, read and write in the servers' channels and in direct messages, live. The Discord servers
and Slack workspaces linked to the account (on the website) show like at-chat's own.

It speaks Lamdera's WebSocket protocol to at-chat's backend, the way the website's frontend
does, with at-chat's own types and local-state code (elm/src/AtChat, copied from at-chat by a
script and cut down to what this needs). Those types must be the deployed version's
(`appVersion`): when at-chat deploys a newer one, this says to update Elm OS and stops.

-}

import Array
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.AtChat.ChannelName
import Evergreen.V59.AtChat.Discord
import Evergreen.V59.AtChat.Effect.Lamdera
import Evergreen.V59.AtChat.Effect.Time
import Evergreen.V59.AtChat.EmailAddress
import Evergreen.V59.AtChat.Encryption
import Evergreen.V59.AtChat.FileName
import Evergreen.V59.AtChat.GuildName
import Evergreen.V59.AtChat.Local
import Evergreen.V59.AtChat.MembersAndOwner
import Evergreen.V59.AtChat.PersonName
import Evergreen.V59.AtChat.Slack
import Evergreen.V59.AtChat.Url
import Evergreen.V59.AtChat.UserAgent
import Evergreen.V59.AtChat.X25519
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.NonemptyDict exposing (NonemptyDict)
import Evergreen.V59.NonemptySet exposing (NonemptySet)
import Evergreen.V59.NonemptyString exposing (NonemptyString)
import Evergreen.V59.OneOrGreater exposing (OneOrGreater)
import Evergreen.V62.Opus
import Evergreen.V63.Effect
import Evergreen.V64.AtChat.CustomEmoji
import Evergreen.V64.AtChat.FileStatus
import Evergreen.V64.AtChat.Sticker
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.LiveVideo exposing (LiveVideo)
import Evergreen.V64.Opus.Encoder
import Evergreen.V65.AtChat.Call
import Evergreen.V65.AtChat.DmChannel
import Evergreen.V65.AtChat.Emoji
import Evergreen.V65.AtChat.Id
import Evergreen.V65.AtChat.LinkedAndOtherDiscordUsers
import Evergreen.V65.AtChat.Message
import Evergreen.V65.AtChat.MessageArray
import Evergreen.V65.AtChat.MuteSettings
import Evergreen.V65.AtChat.RichText
import Evergreen.V65.AtChat.SetViewing
import Evergreen.V65.AtChat.Thread
import Evergreen.V65.AtChat.User
import Evergreen.V65.AtChat.UserSession
import Evergreen.V65.AtChat.VisibleMessages
import Evergreen.V65.Microphone exposing (Microphone)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V67.TextInputMultiline
import Evergreen.V70.Audio
import Evergreen.V70.VideoFile exposing (VideoFile)
import Evergreen.V71.Ui
import Evergreen.V71.WebViewer.Picture
import Evergreen.V74.AtChat.LocalState
import Evergreen.V74.AtChat.Protocol
import Evergreen.V74.AtChat.Types
import Evergreen.V74.OneOrGreater
import Evergreen.V74.UiId exposing (UiId)
import Hex
import Json.Decode
import LargeData exposing (LargeData)
import Quantity
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Time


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
    , -- The servers whose heading was pressed, folding or unfolding them: at-chat's start open,
      -- Discord's and Slack's, which can be many and large, folded.
      toggledServers : SeqSet Evergreen.V65.AtChat.Id.AnyGuildId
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
      call : Maybe Evergreen.V65.AtChat.Call.CallId
    , -- What the server calls this connection (YouConnected): a call's room asks for it.
      lamderaId : Maybe String
    , -- The sound of the call: each person's Opus decoder, by who sent it ("<userId> <clientId>"),
      -- and when what they said so far stops playing.
      callVoices : SeqDict String { decoder : Evergreen.V62.Opus.Decoder, playsUntil : Int }
    , -- What was heard lately, 20 ms a piece, each from when it plays.
      callSound : List { startAt : Int, source : Evergreen.V70.Audio.Source }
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
    | MicrophoneOn { name : Maybe String, input : Microphone, encoder : Evergreen.V64.Opus.Encoder.Encoder, sent : Int }


type PictureState
    = PictureLoading
    | PictureLoaded Evergreen.V71.WebViewer.Picture.Stored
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
    { local : Evergreen.V59.AtChat.Local.Local Evergreen.V74.AtChat.Protocol.LocalMsg Evergreen.V74.AtChat.LocalState.LocalState
    , selected : Maybe Evergreen.V65.AtChat.Id.AnyGuildOrDmId

    -- The thread open in `selected`: the message it hangs off.
    , thread : Maybe (Evergreen.V65.AtChat.Id.Id Evergreen.V65.AtChat.Id.ChannelMessageId)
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
      calls : SeqDict Evergreen.V65.AtChat.Call.CallId CallPeers
    }


{-| A channel or a direct message, or one of their threads.
-}
type alias ConversationId =
    ( Evergreen.V65.AtChat.Id.AnyGuildOrDmId
    , Maybe (Evergreen.V65.AtChat.Id.Id Evergreen.V65.AtChat.Id.ChannelMessageId)
    )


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
      box : Evergreen.V74.AtChat.Types.UiId
    , -- Where the @ or # is in its text.
      at : Int
    , trigger : Char
    , -- What follows it, up to the cursor.
      query : String
    , -- Which match the arrow keys are at.
      chosen : Int
    }


type alias CallPeers =
    SeqDict
        ( Evergreen.V65.AtChat.Id.Id Evergreen.V65.AtChat.Id.UserId
        , Evergreen.V59.AtChat.Effect.Lamdera.ClientId
        )
        Evergreen.V65.AtChat.Call.RemoteCallData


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
    | Uploaded Evergreen.V64.AtChat.FileStatus.FileHash
    | UploadFailed String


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
    , toggledServers = SeqSet.empty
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



-- CONNECTING
-- SENDING AND RECEIVING
-- CALLS


{-| What an encrypted message decrypts to.
-}
type alias Content =
    Evergreen.V65.AtChat.Message.MessageContent (Evergreen.V65.AtChat.Id.Id Evergreen.V65.AtChat.Id.UserId) (Evergreen.V65.AtChat.Id.Id Evergreen.V65.AtChat.Id.ChannelId)


emptyComposer : Composer
emptyComposer =
    { draft = "", replyTo = Nothing, editing = Nothing, attachments = SeqDict.empty }



-- END-TO-END ENCRYPTION


{-| A conversation's encrypted messages decrypted.
-}
type alias Decrypted =
    SeqDict (Evergreen.V59.AtChat.Encryption.EncryptedData Content) (Maybe Content)



-- ATTACHMENTS
-- PICTURES
-- EVENTS (see App.Handlers)
-- SUGGESTIONS: a name typed after @ or #
-- SCROLLING (Main tells the app where its conversation is scrolled to)
-- VIEW
