module Evergreen.V64.LiveVideo exposing (..)

{-| A video that is being filmed: compressed pictures as they come from someone in a call. The newest is the one to
show, as soon as it is there, so a picture's time is only its number.

Keeps the pictures from the last one that can be decoded on its own, which is where a decoder has to start.

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import FlatArray exposing (FlatArray)


type LiveVideo
    = LiveVideo
        { -- Which one it is, of all there have been
          number : Int
        , -- The number of the picture to come
          count : Int
        , size : { width : Int, height : Int }
        , -- The newest first
          pictures : List { number : Int, data : Bytes }
        }
