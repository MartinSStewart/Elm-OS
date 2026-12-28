module Evergreen.V70.Doom.Controls exposing (..)

{-| Doom's controls: which key or mouse button does what, and how the app's Controls page changes them. In
DOS they were changed in a program outside the game, so Doom's own menus don't have them.

Two actions never share a key. Binding a key that another action has swaps the two.

-}

import Evergreen.V70.Doom.Types
import Evergreen.V70.ElmDoom.Config
import Evergreen.V70.ElmDoom.Event


{-| What Doom has for no key or button.
-}
nothing : Int
nothing =
    -1


{-| DOS Doom's: the arrows move and turn, Ctrl fires and Space opens doors. Holding Alt, or the right button,
makes turning move sideways instead.
-}
classic : Evergreen.V70.ElmDoom.Config.Bindings
classic =
    Evergreen.V70.ElmDoom.Config.defaultBindings


{-| As games are played now, with WASD and the mouse. No mouse button makes the mouse move sideways or forward.
-}
modern : Evergreen.V70.ElmDoom.Config.Bindings
modern =
    { classic
        | up = Char.toCode 'w'
        , down = Char.toCode 's'
        , strafeLeft = Char.toCode 'a'
        , strafeRight = Char.toCode 'd'
        , use = Char.toCode 'e'
        , mouseStrafe = nothing
        , mouseForward = nothing
    }
