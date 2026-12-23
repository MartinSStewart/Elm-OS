module Evergreen.V59.WorldMap.Api exposing (..)

{-| The two free servers the World map app asks, neither of which needs a key.

Map pictures are OpenStreetMap's standard tiles. Their policy
(<https://operations.osmfoundation.org/policies/tiles/>): credit OpenStreetMap on the map,
name the app in User-Agent, keep tiles for at least 7 days, and only fetch what is being
looked at (no downloading ahead).

Search is komoot's Photon (<https://photon.komoot.io>), over OpenStreetMap's data, which is
there for occasional searches: one is only sent when Enter or Search is pressed.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Hex
import Json.Decode


{-| A place found. `area` is the rectangle it covers, if it is more than a point.
-}
type alias Place =
    { name : String
    , detail : String
    , lat : Float
    , lon : Float
    , area : Maybe { west : Float, north : Float, east : Float, south : Float }
    }
