module Evergreen.V56.Email exposing (..)

{-| The email app: link an account, then list the inbox and read messages. Read only:
nothing is sent, deleted or marked as read (it uses EXAMINE and BODY.PEEK).

It speaks IMAP over TLS (port 993) with a user name and an app password. The host only
moves bytes (Effect.TlsOpen, host/init/src/tls\_socket.rs); the protocol is here, parsed
by Email.Imap. There is no connection kept open: each refresh or message opened is a
short session that logs in, reads what it needs and leaves.

The password is kept in the Model, so it is saved with the rest of it on the data disk,
not encrypted. Gmail and Outlook only accept an app password, not the account's
own, and Outlook.com has turned that off for many accounts.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Encode
import Dict exposing (Dict)
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Email.Imap
import Evergreen.V54.Units
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.Email.Types
import Evergreen.V56.Sprite
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Evergreen.V56.WebViewer
import Evergreen.V56.WebViewer.Types
import Quantity exposing (Quantity)


type alias Model =
    { account : Maybe Account
    , inbox : List Summary

    -- How many messages the inbox had when it was listed last, of which `inbox` has the
    -- newest.
    , total : Int

    -- The messages read, by UID, so that they open at once. Those that leave `inbox` go.
    , read : Dict Int Message
    , page : Page
    , session : Maybe Session
    , sessionCount : Int

    -- A message was opened while the inbox was being listed: list it again afterwards.
    , listDue : Bool
    , error : Maybe String
    }


type alias Account =
    { server : String
    , address : String
    , password : String
    }


type alias Summary =
    { uid : Int
    , from : String
    , subject : String
    , date : String
    , seen : Bool
    }


{-| The list, or a message in it by its UID. What was read of it is in `read`; `failed` is
why it couldn't be.
-}
type Page
    = InboxPage
    | MessagePage { uid : Int, failed : Maybe String }


{-| A message's text, as the website viewer shows a page, and the names of the files with
it. A picture is only its alternative text (`pictures`): fetching it would tell the sender
that the message was read.
-}
type alias Message =
    { blocks : List Evergreen.V56.WebViewer.Types.Block
    , pictures : Array String
    , attachments : List String
    }


{-| One trip to the server: connect, log in, read, leave.
-}
type alias Session =
    { id : String
    , job : Job
    , stage : Stage
    , buffer : String
    , exists : Int
    , results : List Evergreen.V29.Email.Imap.Fetched
    , startedAt : Maybe Int
    }


type Job
    = ListInbox
    | ListOlder
    | ReadMessage Int


type Stage
    = Connecting
    | WaitingForGreeting
    | LoggingIn
    | Selecting
    | Fetching


init : Model
init =
    { account = Nothing
    , inbox = []
    , total = 0
    , read = Dict.empty
    , page = InboxPage
    , session = Nothing
    , sessionCount = 0
    , listDue = False
    , error = Nothing
    }



-- UPDATE
-- VIEW
