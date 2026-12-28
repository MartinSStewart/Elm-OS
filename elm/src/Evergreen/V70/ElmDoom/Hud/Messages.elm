module Evergreen.V70.ElmDoom.Hud.Messages exposing (..)

{-| The heads-up messages (hu\_stuff.c, hu\_lib.c): the player's message line at the
top, and the level's name on the automap.

Chat isn't translated: it only happens in a netgame (the 't' key, the destination
keys, the chat macros, the incoming chat characters of HU\_Ticker). Of HU\_Responder
only what works outside chat is here: Enter shows the last message again.

The original draws the message straight onto the screen each frame and erases it
(HU\_Erase, copying the view border back from the back screen) for four frames after
it changes or goes away, so `erase` and `drawer` must be given the screen as the last
frame left it.

@docs Model, init, start, forceNextMessage
@docs ticker, responder
@docs ViewWindow, erase, drawer
@docs title

-}

import Array exposing (Array)
import Evergreen.V70.ElmDoom.Defs exposing (GameMode(..))
import Evergreen.V70.ElmDoom.Event exposing (Event(..))
import Evergreen.V70.ElmDoom.Play.Env exposing (Env)
import Evergreen.V70.ElmDoom.Video as Video exposing (Framebuffer, Patch)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)
import Evergreen.V70.ElmDoom.World as World exposing (World)


{-| The message line's state, the level title line, and the font.
-}
type Model
    = Model State


type alias State =
    { font : Array (Maybe Patch)
    , fontHeight : Int
    , messageOn : Bool
    , dontFuckWithMe : Bool
    , notToBeFuckedWith : Bool
    , counter : Int
    , message : Line
    , messageLaston : Bool
    , title : Line
    , chat : Line
    , chatLaston : Bool
    }


{-| hu\_textline\_t: where it is, its text, and for how many more frames HU\_Erase
erases it (`needsupdate`).
-}
type alias Line =
    { x : Int
    , y : Int
    , text : List Char
    , needsupdate : Int
    }
