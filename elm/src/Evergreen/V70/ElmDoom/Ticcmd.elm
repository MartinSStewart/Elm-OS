module Evergreen.V70.ElmDoom.Ticcmd exposing (..)

{-| What a player does in one tic (ticcmd\_t, d\_ticcmd.h): the input the game runs on,
recorded in demos.

@docs Ticcmd, empty
@docs btAttack, btUse, btSpecial, btSpecialMask, btChange, btWeaponMask, btWeaponShift
@docs btsPause, btsSaveGame, btsSaveMask, btsSaveShift

-}


{-| `forwardmove` and `sidemove` are signed chars (-128 to 127), `angleturn` a short
whose high byte is what turns (in BAM >> 16), `buttons` the BT\_ bits.
-}
type alias Ticcmd =
    { forwardmove : Int
    , sidemove : Int
    , angleturn : Int
    , consistancy : Int
    , chatchar : Int
    , buttons : Int
    }


{-| Doing nothing.
-}
empty : Ticcmd
empty =
    { forwardmove = 0, sidemove = 0, angleturn = 0, consistancy = 0, chatchar = 0, buttons = 0 }
