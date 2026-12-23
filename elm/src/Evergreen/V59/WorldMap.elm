module Evergreen.V59.WorldMap exposing (..)

{-| The World map app: OpenStreetMap's map, which drags and zooms, and a search for places
(Map/Api.elm has the servers and what they ask of those who use them).

The place looked at is kept as `x` and `y`, fractions of the way across the world's Web
Mercator square. At a zoom level the square is `256 * 2 ^ zoom` pixels wide, cut into
tiles of 256, a pixel of which is drawn as a UI pixel.

`fetchTiles` runs after every message while the window is open (Main.update), so whatever
moved the map, the tiles in sight that aren't there get asked for, two at a time.

-}

import Array
import Bytes exposing (Bytes)
import Evergreen.V54.Units
import Evergreen.V56.Effect
import Evergreen.V57.Color
import Evergreen.V57.Layout
import Evergreen.V57.WebViewer.Picture
import Evergreen.V59.Coord exposing (Coord)
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.Sprite
import Evergreen.V59.TextInput
import Evergreen.V59.Ui
import Evergreen.V59.UiId exposing (UiId)
import Evergreen.V59.WorldMap.Api
import Evergreen.V59.WorldMap.Types
import Json.Decode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { x : Float
    , y : Float
    , zoom : Int

    -- Scrolling on the touchpad that hasn't added up to a zoom level yet.
    , zoomScrolled : Float
    , dragging : Bool
    , tiles : SeqDict TileId Tile

    -- When OpenStreetMap last refused a tile (status 403 or 429).
    , refused : Maybe Int
    , typed : String
    , search : Search
    , searches : Int

    -- What the map was last asked to show, marked on it.
    , marker : Maybe Marker
    }


{-| A place picked from a search, or where a picture from the Media viewer was taken, with a small
copy of it to show there.
-}
type alias Marker =
    { place : Evergreen.V59.WorldMap.Api.Place
    , picture : Maybe (LargeData Evergreen.V57.WebViewer.Picture.Picture)
    }


type alias TileId =
    { zoom : Int, x : Int, y : Int }


{-| A map tile: its picture if it has arrived, when it was last asked for (ms), and how
that request is doing. An old picture stays while it is asked for again.
-}
type alias Tile =
    { picture : Maybe (LargeData Evergreen.V57.WebViewer.Picture.Picture)
    , asked : Int
    , state : TileState
    }


type TileState
    = Pending
    | Done
    | Failed


type Search
    = NoSearch
    | Searching Int String
    | Found String (List Evergreen.V59.WorldMap.Api.Place)
    | SearchFailed String


init : Model
init =
    -- Europe, roughly.
    { x = 0.52
    , y = 0.34
    , zoom = 4
    , zoomScrolled = 0
    , dragging = False
    , tiles = SeqDict.empty
    , refused = Nothing
    , typed = ""
    , search = NoSearch
    , searches = 0
    , marker = Nothing
    }



-- THE MAP'S PLACE
-- EVENTS (see App.Handlers)
-- SEARCH
-- ANSWERS
-- TILES
-- VIEW
