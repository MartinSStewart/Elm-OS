module Evergreen.V70.ElmDoom.Angle exposing (..)

{-| Binary angle measurement (`angle_t`, tables.h): a full circle is 2^32, held as an
unsigned 32-bit value in [0, 2^32). Adding and subtracting wrap around, as in C.

Fine angles index the trigonometry tables: 8192 to the circle, so an angle's fine angle
is its top 13 bits (`toFine`).

@docs Angle, ang45, ang90, ang180, ang270, angMax
@docs add, sub, neg, wrap, toSigned
@docs fineangles, finemask, angletofineshift, toFine
@docs sine, cosine
@docs slopeRange, slopeBits, dbits, slopeDiv

-}

import Evergreen.V70.ElmDoom.Fixed exposing (Fixed)


{-| A binary angle, unsigned.
-}
type alias Angle =
    Int


{-| ANG45.
-}
ang45 : Angle
ang45 =
    0x20000000


{-| ANG90.
-}
ang90 : Angle
ang90 =
    0x40000000


{-| ANG180.
-}
ang180 : Angle
ang180 =
    0x80000000


{-| ANG270.
-}
ang270 : Angle
ang270 =
    0xC0000000


{-| ANGLE\_MAX: the biggest angle, just short of a full circle.
-}
angMax : Angle
angMax =
    0xFFFFFFFF
