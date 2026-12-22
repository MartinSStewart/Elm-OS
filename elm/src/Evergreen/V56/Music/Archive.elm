module Evergreen.V56.Music.Archive exposing (..)

{-| Music from the Internet Archive's netlabels collection, whose labels publish under
Creative Commons licences: searching it, and listing an album's MP3s.
<https://archive.org/developers/md-read.html>
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict
import Json.Decode


type alias Album =
    { identifier : String, title : String, artist : String, licence : String }


type alias Track =
    { title : String, artist : String, url : String }
