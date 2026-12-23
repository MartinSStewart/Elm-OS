module Evergreen.V59.Mp4 exposing (..)

{-| Reads MP4 files (ISO 14496-12, and QuickTime's `.mov`, which it comes from): what tracks a
video or a sound file has, and where each of their pictures and pieces of sound is.

The file is read through a function that gives a part of it, so it never has to be in memory
whole. Its description of where things are is packed in a way that is slow to look something up
in, so `tracks` goes through it once and makes a table with a fixed number of bytes for each
sample (what MP4 calls a picture or a piece of sound).

Read are H.264 video of the usual kind (8 bits, 4:2:0) and AAC sound, the pair almost every MP4 has.
Not read: files in fragments, as streaming services send them.

@docs isMp4, tracks, Tracks, VideoTrack, AudioTrack
@docs sampleAt, pictureAt, keyPictureAt, Sample, Picture

-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration exposing (Duration)
import FlatArray exposing (FlatArray)
import LargeData exposing (LargeData)


type alias VideoTrack =
    { -- Of the pictures, in pixels as they are to be shown before they are turned, so an anamorphic one's
      -- width isn't that of its picture
      width : Int
    , height : Int
    , -- Quarter turns clockwise to show it with, as phones record
      turns : Int
    , -- The colours of HD video (BT.709), not of older video (BT.601)
      bt709 : Bool
    , -- They use all of 0 to 255, not 16 to 235
      fullRange : Bool
    , -- H.264's parameter sets, each with a start code
      parameterSets : Bytes
    , -- How many bytes the length in front of each part of a picture takes
      lengthSize : Int
    , duration : Duration
    , pictureCount : Int
    , -- `pictureSize` bytes a picture, in the order they are to be decoded in: see `pictureAt`
      table : LargeData Bytes
    }



-- BOXES
-- TRACKS
-- TABLES
