module Evergreen.V66.AsciiCollab exposing (..)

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

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V58.Sprites
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Effect
import Evergreen.V64.AsciiCollab.LocalGrid
import Evergreen.V64.AsciiCollab.Types
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V66.Ui
import Evergreen.V66.UiId exposing (UiId)
import Hex
import Quantity exposing (Quantity)
import SeqSet exposing (SeqSet)
import Time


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
    , tool : Evergreen.V64.AsciiCollab.Types.Tool
    , leftButton : Maybe Press
    , middleButton : Maybe Press
    , lastLeftUp : Maybe { at : Int, position : Coord Evergreen.V54.Units.UiPixels }
    , hovered : Hovered

    -- The character that was clicked to see who wrote it.
    , contextMenu :
        Maybe
            { userId : Evergreen.V64.AsciiCollab.Types.UserId
            , at : Coord Evergreen.V64.AsciiCollab.Types.AsciiUnit
            }

    -- When the user whose writing is lit up was picked, for its pulse.
    , highlightedAt : Int
    , notifyMe : NotifyMe
    , pendingChanges : List Evergreen.V64.AsciiCollab.Types.LocalChange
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
    { start : Coord Evergreen.V54.Units.UiPixels
    , startCharacter : Coord Evergreen.V64.AsciiCollab.Types.AsciiUnit
    , current : Coord Evergreen.V54.Units.UiPixels
    }


{-| What the mouse is over.
-}
type Hovered
    = HoveringNothing
    | HoveringGrid (Coord Evergreen.V54.Units.UiPixels)
    | HoveringUser Evergreen.V64.AsciiCollab.Types.UserId


{-| The form for getting an email when the grid changes, opened by a link on the grid.
-}
type NotifyMe
    = NotShown
    | Form { status : SubmitStatus, email : String, frequency : Maybe Evergreen.V64.AsciiCollab.Types.Frequency }
    | Confirmed
    | SubmitFailed


type SubmitStatus
    = Editing
    | EditingWithError
    | SendingToBackend
    | WaitingOnConfirmation


type State
    = NotLoaded
    | Loaded Evergreen.V64.AsciiCollab.LocalGrid.LocalModel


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
    , tool = Evergreen.V64.AsciiCollab.Types.DragTool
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
startPoint : Coord Evergreen.V64.AsciiCollab.Types.AsciiUnit
startPoint =
    Evergreen.V64.Coord.xy 123 44



-- OPENING AND CLOSING
-- SENDING AND RECEIVING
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
pointOf : Coord Evergreen.V64.AsciiCollab.Types.AsciiUnit -> { x : Float, y : Float }
pointOf position =
    { x = toFloat (Evergreen.V64.Coord.xRaw position * charWidth)
    , y = toFloat (Evergreen.V64.Coord.yRaw position * charHeight)
    }



-- USERS AND LINKS
-- THE MOUSE
-- EMAIL NOTIFICATIONS
-- THE KEYBOARD
-- VIEW
-- TOOLBAR
-- USERS
-- THE FORM FOR EMAIL NOTIFICATIONS
-- THE GRID


{-| Where typing goes and what is selected, as ascii-collab's Cursor.elm has it.

`position` is the character the next one typed goes on, and `size` how far away the
other corner of the selection is (0, 0: one character). Enter goes to `startingColumn`.
-}
type alias TextCursor =
    { position : Coord Evergreen.V64.AsciiCollab.Types.AsciiUnit
    , startingColumn : Int
    , size : Coord Evergreen.V64.AsciiCollab.Types.AsciiUnit
    }


setTextCursor : Coord Evergreen.V64.AsciiCollab.Types.AsciiUnit -> TextCursor
setTextCursor position =
    { position = position, startingColumn = Evergreen.V64.Coord.xRaw position, size = Evergreen.V64.Coord.origin }
