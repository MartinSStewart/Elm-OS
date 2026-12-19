module Evergreen.V53.Drawing exposing (..)

{-| Pictures saved in Paint and the Vector editor, for code to draw: each saved picture is
a function of the generated module Drawings (`drawingsModule`), named after it, such as
`Drawings.sprite_My_cat`, which `view` draws.

A saved picture is a file: a lossless WebP from Paint (WebPEncode), a JSON file from the Vector editor
(VectorEditor.Shape). The Model keeps it as `LargeData Bytes`, which a snapshot writes to
the program's own files under the SHA-256 of its bytes as Wire writes them (its length,
then itself). tools/assets/gen.js names each file of elm/assets the same way, so the key
in Drawings (`key`) finds the file either way: in the program's own files while the
picture is only saved here, and in the build's assets once a commit has put it in
elm/assets/Drawings (`assetPath`). So the same Drawings works before and after a commit.

-}

import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Bytes.Encode as BE
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Image exposing (Image)
import Evergreen.V29.Units exposing (UiPixels)
import Evergreen.V45.Sprite
import Evergreen.V53.Ui exposing (Element)
import LargeData exposing (LargeData)
import Wire


{-| A picture kept with Save: its file and the file's key (`save`), with its size.
-}
type alias Saved =
    { name : String
    , file : LargeData Bytes
    , key : String
    , width : Int
    , height : Int
    }



-- THE DRAWINGS MODULE
