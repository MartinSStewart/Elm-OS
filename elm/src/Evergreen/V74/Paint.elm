module Evergreen.V74.Paint exposing (..)

{-| A paint program: pick a colour, a brush and a tool, and draw on the canvas with the mouse.

The fill tool fills the pixels of the colour under the mouse that are joined to it, but only
those within `fillRadiusFactor` times the brush's radius (at least a pixel) from the mouse by walking distance. Dragging fills again from
wherever the mouse is, but only the colour that was under the mouse when it went down, and the
pixels the stroke has already filled count as that colour.

With Dither on, the pen and the fill tool paint only some of the pixels: those where a 4 x 4
Bayer matrix (`bayer`), repeated over the canvas, has a number below the dither level. A slider
sets the level, from 1 to 16 pixels of each 16. The fill tool reaches just as far as without it.

The canvas is any size up to `maxCanvasWidth` x `maxCanvasHeight` pixels (a pixel per UI pixel at a zoom
of 1), typed in the SizeInput box. It is kept as 32 x 32 pixel chunks (as in an Image), which
can stick out past its right and bottom edges: what is out there isn't painted, shown or
saved. It, and each canvas that can be undone or redone, is a grid of the chunks'
hashes, with their pixels kept once in `pixels`, so that a snapshot (and memory) holds each
different chunk once: changing a few chunks of a 9 MB canvas costs the history only those.
Pixels can be transparent, which the canvas shows as grey squares (`checkerboard`): the
transparent colour, beside the palette, rubs out with either tool, and Clear with it chosen
clears to transparent rather than white.
A stroke rebuilds the chunks it touches; Sprite.image draws the canvas (`canvasImage`). The window
shows the canvas through a box that takes what's left of the window (`boxSize`), zoomed by `zoom`
with its top left corner at `offset` in the box (UI pixels). The mouse positions that come
in are in the box. Choosing another size keeps the canvas' top left part, and that or opening a
picture zooms to show all of the canvas (`fit`). Ctrl+click (or the right button) picks up the
colour under the mouse.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V58.Sprites
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V59.OneOrGreater exposing (OneOrGreater)
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.Image exposing (Image)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V71.Paint.ColorSpace
import Evergreen.V71.Ui
import Evergreen.V74.OneOrGreater
import Evergreen.V74.Paint.ColorSpace
import Evergreen.V74.Paint.Types
import Evergreen.V74.UiId exposing (UiId)
import FlatArray
import Hex
import LargeData exposing (LargeData)
import Set exposing (Set)


type alias Model =
    { canvas : Canvas
    , color : Color

    -- The colour's channels in the space the sliders show (Paint.ColorSpace), 0 to 1. They
    -- are kept apart from the colour so that a grey doesn't lose its hue as you drag.
    , space : Evergreen.V74.Paint.Types.Space
    , channels : ( Float, Float, Float )

    -- The next click, anywhere, chooses the colour under the mouse (Main does it).
    , pickingColor : Bool
    , brush : Int -- the brush's radius, in canvas pixels
    , tool : Evergreen.V74.Paint.Types.Tool

    -- Whether the pen and the fill tool paint only some of the pixels (`isPainted`), and how
    -- many of each 16 they do then.
    , dithering : Bool
    , ditherLevel : OneOrGreater

    -- The canvases before the latest changes (newest first), and the ones undone.
    , undoable : List Canvas
    , redoable : List Canvas

    -- The pictures kept with Save (newest first), which the Load view opens.
    , saved : List Saved

    -- Whether the window shows the pictures to open instead of the canvas.
    , picking : Bool

    -- The saved picture whose Delete button was pressed once: pressing it again deletes it.
    , deleting : Maybe String

    -- The pixels of each chunk the canvases (not the saved ones) have, by its hash (Image.Chunk). A chunk
    -- is here once however many canvases (and places in them) have it, so a snapshot holds
    -- it once: most chunks of a canvas are the same as in the canvas before it, and a big
    -- blank canvas is one chunk. Chunks no canvas has any more are dropped (`prune`).
    , pixels : Dict ( Int, Int ) Bytes

    -- While the mouse is down on the canvas.
    , stroke : Maybe Stroke

    -- The canvas pixel drawn at last, which a shift click draws a line from.
    , lastPoint : Maybe ( Int, Int )

    -- Pixels of the box for each pixel of the canvas.
    , zoom : Float

    -- Where the canvas' top left corner is in the box, in UI pixels.
    , offset : ( Float, Float )

    -- The middle button is down, and moving the mouse moves the canvas.
    , panning : Bool
    }


{-| A picture kept with Save: the canvas as it was, as a lossless WebP file, under a name. The file
is LargeData, so it needn't stay in memory, and code can draw it (Drawing.elm).
-}
type alias Saved =
    Evergreen.V53.Drawing.Saved


{-| `width` x `height` pixels, as chunks, `chunksAcross` to a row, row by row, each chunk as
its hash: its pixels are in the Model's `pixels`.
-}
type alias Canvas =
    { width : Int
    , height : Int
    , chunks : Array ( Int, Int )
    }


type alias Stroke =
    { -- The canvas pixel the mouse was last at.
      at : ( Int, Int )

    -- Exactly where, as a pixel is more than one mouse step when zoomed out.
    , exact : ( Float, Float )

    -- The colour under the mouse when it went down (0xRRGGBBAA), which the fill tool replaces.
    , target : Int

    -- The pixels the fill tool has filled so far in this stroke, as y * the canvas width + x. The
    -- fill treats them as still being the target colour.
    , filled : Set Int
    }


init : Model
init =
    { canvas = blank 640 384
    , color = Evergreen.V57.Color.black
    , space = Evergreen.V74.Paint.Types.Rgb
    , channels = Evergreen.V74.Paint.ColorSpace.toChannels Evergreen.V74.Paint.Types.Rgb Evergreen.V57.Color.black
    , pickingColor = False
    , brush = 3
    , tool = Evergreen.V74.Paint.Types.Pen
    , dithering = False
    , ditherLevel = Evergreen.V74.OneOrGreater.atLeastOne (ditherLevels // 2)
    , undoable = []
    , redoable = []
    , saved = []
    , picking = False
    , deleting = Nothing
    , pixels = Dict.singleton blankChunk.hash blankChunk.pixels
    , stroke = Nothing
    , lastPoint = Nothing
    , zoom = 1
    , offset = ( 0, 0 )
    , panning = False
    }


chunkSize : Int
chunkSize =
    Evergreen.V64.Image.chunkSize


{-| How many chunks across and down a picture of this many pixels takes.
-}
chunksFor : Int -> Int -> ( Int, Int )
chunksFor width height =
    ( (width + chunkSize - 1) // chunkSize, (height + chunkSize - 1) // chunkSize )


{-| How many dither levels there are: one for each pixel of the `bayer` matrix.
-}
ditherLevels : Int
ditherLevels =
    16


{-| A white canvas: every chunk is `blankChunk`, which `pixels` always has.
-}
blank : Int -> Int -> Canvas
blank width height =
    let
        ( across, down ) =
            chunksFor width height
    in
    { width = width, height = height, chunks = Array.repeat (across * down) blankChunk.hash }


blankChunk : Evergreen.V64.Image.Chunk
blankChunk =
    Evergreen.V64.Image.chunkFromPixels
        (Array.repeat (chunkSize * chunkSize) (Evergreen.V57.Color.toInt Evergreen.V57.Color.white))



-- DRAWING
-- ZOOM AND PAN
-- SAVED PICTURES
-- CLICKS
-- VIEW
