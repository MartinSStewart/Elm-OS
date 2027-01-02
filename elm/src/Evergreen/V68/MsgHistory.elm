module Evergreen.V68.MsgHistory exposing (..)

{-| The msgs the program got lately, each with the Model from just before it, for the Code
app's Msgs tab (Replay.elm). Nothing is copied: Elm values never change, so a Model kept here shares all but what a msg
changed with the ones after it. 8,400 msgs in a minute, 3,600 of them frames, took 13 MB.

It is part of the Model but never saved (tools/wire saves it as empty), and starts empty after
a restart.

-}

import Evergreen.V68.Inspect
import Time


type MsgHistory
    = MsgHistory
        { recording : Bool
        , nextNumber : Int

        -- Newest first. When `recent` is full, or a minute old, it becomes `older`, whose msgs
        -- are forgotten, so a msg doesn't cost going through the list. By age too, as a Model can
        -- hold much that no later one has, and few msgs come while nothing happens.
        , recent : List Entry
        , recentCount : Int
        , recentSince : Maybe Time.Posix
        , older : List Entry

        -- Twice this many are kept at most (`shorten`).
        , halfFull : Int

        -- The first msg after the last saved snapshot of the Model, and after the one before that.
        , afterSnapshot : Int
        , afterOlderSnapshot : Int
        }


type alias Entry =
    { number : Int
    , time : Maybe Time.Posix

    -- One of the many that come while nothing much happens: a frame, a mouse move...
    , isRoutine : Bool
    , msg : Evergreen.V68.Inspect.Value

    -- What the msg doesn't say in words: which key a key code is.
    , note : String
    , changes : () -> List Evergreen.V68.Inspect.Change

    -- What Main.updateModel was given, and the Model it gave.
    , updateMsg : Evergreen.V68.Inspect.Value
    , before : Evergreen.V68.Inspect.Value
    , after : Evergreen.V68.Inspect.Value

    -- What can be called with values of those two Models.
    , callsBefore : Evergreen.V68.Inspect.Calls
    , callsAfter : Evergreen.V68.Inspect.Calls
    }


{-| It has room for 10,000: over a minute, with a frame and a mouse move 60 times a second.
-}
empty : MsgHistory
empty =
    MsgHistory
        { recording = True
        , nextNumber = 1
        , recent = []
        , recentCount = 0
        , recentSince = Nothing
        , older = []
        , halfFull = 5000
        , afterSnapshot = 1
        , afterOlderSnapshot = 1
        }
