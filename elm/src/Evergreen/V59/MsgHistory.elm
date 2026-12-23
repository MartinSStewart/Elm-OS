module Evergreen.V59.MsgHistory exposing (..)

{-| The msgs the program got lately, each with the Model from just before it, for the Replay
app. Nothing is copied: Elm values never change, so a Model kept here shares all but what a msg
changed with the ones after it. 8,400 msgs in a minute, 3,600 of them frames, took 13 MB.

It is part of the Model but never saved (tools/wire saves it as empty), and starts empty after
a restart.

-}

import Evergreen.V59.Inspect
import Time


type MsgHistory
    = MsgHistory
        { recording : Bool
        , nextNumber : Int

        -- Newest first. When `recent` is full it becomes `older`, whose msgs are forgotten, so
        -- a msg doesn't cost going through the list.
        , recent : List Entry
        , recentCount : Int
        , older : List Entry
        }


type alias Entry =
    { number : Int
    , time : Maybe Time.Posix

    -- One of the many that come while nothing much happens: a frame, a mouse move...
    , isRoutine : Bool
    , msg : Evergreen.V59.Inspect.Value

    -- What the msg doesn't say in words: which key a key code is.
    , note : String
    , changes : () -> List Evergreen.V59.Inspect.Change

    -- What Main.updateModel was given, and the Model it gave.
    , updateMsg : Evergreen.V59.Inspect.Value
    , before : Evergreen.V59.Inspect.Value
    , after : Evergreen.V59.Inspect.Value
    }


empty : MsgHistory
empty =
    MsgHistory { recording = True, nextNumber = 1, recent = [], recentCount = 0, older = [] }
