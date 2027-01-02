module Evergreen.V63.ImageCache exposing (..)

{-| Where in the texture atlas (Atlas.elm) the pictures and the glyphs of text on the screen are. Each frame,
`place` finds everything the frame shows a place, writing what isn't there yet into the atlas.

Image chunks (Image.elm, and the emoji of Emoji.elm), by their hashes (`emojiKey` for emoji), have
64 x 64 places for 32 x 32 chunks. When those are full, the chunk shown longest ago makes way.

Glyphs, by their keys (Fonts.elm), are drawn the first time they are shown. They go on shelves: rows of
glyphs of about the same height. When there is no room they all go, and the ones on screen are drawn again.

Like Ui's LazyCache, it is never saved (tools/wire saves it as `empty`): after a restart
the atlas may be empty (after a reboot it is), and starting afresh writes whatever is
on screen into it again.

-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V56.Emoji
import Evergreen.V57.Image
import Evergreen.V63.Atlas
import Evergreen.V63.Effect
import Evergreen.V63.Image
import Evergreen.V63.Sprite


type ImageCache
    = ImageCache
        { -- By chunk hash: its place, and the last frame that showed it.
          places : Dict ( Int, Int ) { place : Int, shown : Int }
        , frame : Int
        , unused : List Int
        , glyphs : Glyphs
        }


{-| Where the glyphs are in the atlas (`x + y * 65536`), and the shelf with room left for each height (in
steps of `shelfStep`): where the next glyph on it goes. The next shelf goes at `bottom`.
-}
type alias Glyphs =
    { places : Dict Int Int, shelves : Dict Int { x : Int, y : Int }, bottom : Int }


noGlyphs : Glyphs
noGlyphs =
    { places = Dict.empty, shelves = Dict.empty, bottom = Evergreen.V63.Atlas.glyphsTop }


placesAcross : Int
placesAcross =
    Evergreen.V63.Atlas.width // Evergreen.V57.Image.chunkSize


placesDown : Int
placesDown =
    (Evergreen.V63.Atlas.height - Evergreen.V63.Atlas.picturesTop) // Evergreen.V57.Image.chunkSize


empty : ImageCache
empty =
    ImageCache
        { places = Dict.empty, frame = 0, unused = List.range 0 (placesAcross * placesDown - 1), glyphs = noGlyphs }
