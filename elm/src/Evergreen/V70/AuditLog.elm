module Evergreen.V70.AuditLog exposing (..)

{-| What the program was told and what it asked the host to do, in words, for months: to look back at what
an app has been up to, or at what came before something that went wrong. The Code app's Msgs tab shows it
(Replay.elm).

MsgHistory.elm has the last two minutes, whole. This keeps a line of text for each msg and effect, and none
for those that come all the time while nothing happens (frames, mouse moves...). What a line leaves out:

  - The contents of answers, messages and files: only how big they were.
  - What was typed: only how many characters, and where. It may be a password, and a log is
    something to show to others.
  - Passwords, keys, and the headers of requests, which have cookies and tokens. The addresses are whole.

A line that comes again within minutes is counted rather than added. The newest lines are in the Model, and the others
in parts that are LargeData, so they are on the disk until they are looked at. The oldest part is forgotten when
all are more than `maxSize`.

Only `update`'s effects are in it: not those that Persist.elm adds to save the Model, nor those of drawing.

An `Entry` is text and numbers, so that a change to the Msgs or the effects needs no migration of it.

-}

import Bytes exposing (Bytes)
import Date exposing (Date)
import Evergreen.V63.Effect
import Evergreen.V69.Network.Types
import LargeData exposing (LargeData)
import Time


type AuditLog
    = AuditLog
        { -- Newest first.
          recent : List Entry
        , recentSize : Int

        -- The older ones, the newest part first.
        , parts : List Part
        , nextId : Int

        -- The first entry since the program started, until it is told the time. The time in the Model is that
        -- of when it was last running.
        , untimedFrom : Maybe Int
        }


type alias Part =
    { -- The oldest entry in it.
      first : EntryId

    -- The earliest time in it.
    , from : Maybe Time.Posix
    , size : Int

    -- Newest first.
    , entries : LargeData Entries
    }


{-| What is in a LargeData has to have a name, for tools/wire.
-}
type alias Entries =
    List Entry


type alias Entry =
    { id : EntryId
    , source : Source
    , text : String

    -- When it first came, and last, as it may have come more often.
    , from : Maybe Time.Posix
    , to : Maybe Time.Posix
    , count : Int

    -- What was sent or received, all times together.
    , bytes : Int
    }


{-| Later ones are higher.
-}
type EntryId
    = EntryId Int


type Source
    = -- The mouse and the keyboard.
      User
    | -- Anything else that the host told.
      Host
    | -- What the program asked of the host.
      Asked


empty : AuditLog
empty =
    AuditLog { recent = [], recentSize = 0, parts = [], nextId = 0, untimedFrom = Nothing }



-- WHAT AN EFFECT IS
-- READING IT


{-| A page of the entries that a search finds, while it is looked for: `read` goes through one part at a time.
-}
type alias Reader =
    { -- In lower case. An entry has all of them.
      words : List String

    -- Nothing that began after this.
    , upTo : Maybe Time.Posix

    -- Only entries before this one are left to look at. Nothing: all are.
    , before : Maybe EntryId

    -- Newest first.
    , found : List Entry
    , state : ReaderState
    }


type ReaderState
    = Reading
    | PageFull
    | AtEnd
