module Doom.Wads exposing (Offer, Packed, maxBytes, offers, unpack)

{-| The WADs (Doom's game data) the app offers, none of which come with Elm OS, and getting a WAD out of what was
downloaded.
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import ElmDoom.Wad
import LargeData exposing (LargeData)
import Zip


{-| `file` is what the WAD's name in the zip file ends with. A WAD that `patches` another is only what is different in
it: `patches` is where that other one is from.
-}
type alias Offer =
    { name : String, about : String, address : String, file : String, patches : Maybe String }


offers : List Offer
offers =
    [ { name = "Freedoom"
      , about = "A whole game that people made for Doom's engine, free to use. 24 MB."
      , address = "https://github.com/freedoom/freedoom/releases/download/v0.13.0/freedoom-0.13.0.zip"
      , file = "freedoom1.wad"
      , patches = Nothing
      }
    , { name = "Doom shareware"
      , about = "The first of the original's three episodes, which id Software gave away. 2 MB."
      , address = shareware
      , file = "doom1.wad"
      , patches = Nothing
      }
    , { name = "Doom, Evan's edition"
      , about = "Doom shareware with Evan Czaplicki in it, by sjalq."
      , address = "https://github.com/sjalq/elm-doom/releases/download/mods-1/evan.wad"
      , file = ".wad"
      , patches = Just shareware
      }
    ]


shareware : String
shareware =
    "https://archive.org/download/DoomsharewareEpisode/doom.ZIP"


{-| The biggest download it takes: Freedoom's is 24 MB.
-}
maxBytes : Int
maxBytes =
    128 * 1024 * 1024


{-| A file that was downloaded, a WAD or a zip file with one in it. `file` is as an Offer's, and `patches` the WAD it
patches.
-}
type alias Packed =
    { download : LargeData Bytes, file : String, patches : Maybe (LargeData Bytes) }


{-| The WAD, which is ready to be played. For a worker (Workers.elm), as it takes a while. The error follows a colon.
-}
unpack : Packed -> Result String Bytes
unpack { download, file, patches } =
    let
        bytes : Bytes
        bytes =
            LargeData.get download
    in
    (if Bytes.Decode.decode (Bytes.Decode.string 2) bytes == Just "PK" then
        case
            Zip.entries bytes
                |> Maybe.withDefault []
                |> List.filter (\entry -> String.endsWith file (String.toLower entry.name))
        of
            entry :: _ ->
                Zip.contents entry bytes |> Result.fromMaybe "the zip file is broken."

            [] ->
                Err "there is no WAD in the zip file."

     else
        Ok bytes
    )
        |> Result.andThen
            (\found ->
                case patches of
                    Just whole ->
                        Result.map2
                            (\patch wad -> ElmDoom.Wad.toBytes (ElmDoom.Wad.patch patch wad))
                            (ElmDoom.Wad.fromBytes found)
                            (ElmDoom.Wad.fromBytes (LargeData.get whole))
                            |> Result.mapError (\problem -> problem ++ ".")

                    Nothing ->
                        case ElmDoom.Wad.fromBytes found |> Result.map ElmDoom.Wad.kind of
                            Ok ElmDoom.Wad.Iwad ->
                                Ok found

                            Ok ElmDoom.Wad.Pwad ->
                                Err "it only changes another WAD, and isn't a whole game."

                            Err _ ->
                                Err "it isn't a WAD (Doom's game data), nor a zip file with one."
            )
