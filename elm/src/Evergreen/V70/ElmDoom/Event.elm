module Evergreen.V70.ElmDoom.Event exposing (..)

{-| What the player does (event\_t, d\_event.h), as the game's responders see it:
keys by Doom's key codes (doomdef.h), the mouse by its movement and buttons.

Key codes: printable keys are their lower-case ASCII code (`Char.toCode 'a'`, `32`
for space); the others are the constants here. Whoever hosts the game turns its own
keyboard events into these (in a browser: `KeyboardEvent.key`).

@docs Event
@docs keyRightArrow, keyLeftArrow, keyUpArrow, keyDownArrow, keyEscape, keyEnter, keyTab
@docs keyF1, keyF2, keyF3, keyF4, keyF5, keyF6, keyF7, keyF8, keyF9, keyF10, keyF11, keyF12
@docs keyBackspace, keyPause, keyEquals, keyMinus, keyRShift, keyRCtrl, keyRAlt
@docs keyCapsLock, keyScrollLock, keyNumLock

-}


{-| ev\_keydown, ev\_keyup, ev\_mouse. `Mouse buttons dx dy`: `buttons` is a bit per button
(1 left, 2 right, 4 middle), `dx`/`dy` the movement since the last mouse event, in the
host's mouse units, positive right and forwards (up), as the C source's data2/data3.
-}
type Event
    = KeyDown Int
    | KeyUp Int
    | Mouse Int Int Int
