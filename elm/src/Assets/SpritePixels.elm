module Assets.SpritePixels exposing (pictures)

{-| Written by tools/wire: the values of elm/assets' SpritePixels, made when the program was
built, each read from its file the first time it is used.
-}

import AssetKeys
import LargeData exposing (LargeData)
import Sprites
import Wire


{-| elm/assets' SpritePixels.pictures (structure 1705872050).
-}
pictures : LargeData (List ( Sprites.Name, { width : Int, height : Int, rgba : String }, { width : Int, height : Int, rgba : String } ))
pictures =
    Wire.asset "List.List ( Sprites.Name, { width : Basics.Int, height : Basics.Int, rgba : String.String }, { width : Basics.Int, height : Basics.Int, rgba : String.String } )" Wire.fail AssetKeys.k_SpritePixels_pictures
