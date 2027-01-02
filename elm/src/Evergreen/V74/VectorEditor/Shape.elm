module Evergreen.V74.VectorEditor.Shape exposing (..)

{-| A vector drawing's layers, what their modifiers make of them, how their curves become points and triangles, and the file
a saved one is (for elm/assets, see Drawing.elm): JSON text, so a commit's diff can be
read.

    { "layers":
        [ { "color": "ff8000ff"
          , "paths": [ [ [ x, y, previousX, previousY, nextX, nextY ], ... ], ... ]
          , "modifiers":
                [ { "type": "mirror", "enabled": true, "point": [ x, y ], "degrees": 90 }
                , { "type": "copy", "enabled": true, "copies": 2, "offset": [ x, y ] }
                ]
          }
        ]
    }

`color` is 0xRRGGBBAA in hex; each node is its position and its two handles (from the
position), in the drawing's own units. "modifiers" is left out of a layer without any. The
file also has "version": 2. Files without it
were saved when the frame's top left corner was at (-28, -128) rather than at the origin,
and `decode` moves them to match.

-}

import Array exposing (Array)
import Evergreen.V49.VectorEditor.Fill
import Evergreen.V57.Color exposing (Color)
import Evergreen.V59.OneOrGreater exposing (OneOrGreater)
import Evergreen.V74.OneOrGreater
import Hex
import Json.Decode
import Json.Encode


type alias Layer =
    { paths : List (List Node)
    , color : Color

    -- What makes the shape out of the paths, applied in this order (`traced`).
    , modifiers : List Modifier
    }


{-| Like a modifier in Blender: it changes the shape, not the points that are edited. One that
isn't enabled does nothing.
-}
type alias Modifier =
    { enabled : Bool, kind : ModifierKind }


type ModifierKind
    = Mirror MirrorLine
      -- This many more of the shape, each `offset` on from the one before.
    | Copy { copies : OneOrGreater, offset : Evergreen.V49.VectorEditor.Fill.Point }


{-| A line through `point`, turned `degrees` anticlockwise from level. What is on its far side
(the right of it at 90 degrees, under it at 0) is left out, and what is on the near side is
mirrored across it.
-}
type alias MirrorLine =
    { point : Evergreen.V49.VectorEditor.Fill.Point, degrees : Int }


{-| A node of a layer: which of its paths, and where in it.
-}
type alias NodeId =
    { pathIndex : Int, nodeIndex : Int }


type alias Node =
    { position : Evergreen.V49.VectorEditor.Fill.Point

    -- The handles are where the curve leaves and arrives, from the position.
    , handlePrevious : Evergreen.V49.VectorEditor.Fill.Point
    , handleNext : Evergreen.V49.VectorEditor.Fill.Point
    }



-- MODIFIERS
-- SVG
-- FILE
