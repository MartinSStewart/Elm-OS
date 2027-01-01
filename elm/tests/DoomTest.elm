module DoomTest exposing (suite)

import AudioFile
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Doom
import Doom.Controls
import Doom.Types
import Doom.Wads
import Duration
import ElmDoom.Audio.Music
import ElmDoom.Event
import Expect
import FlatArray
import LargeData
import Test exposing (Test)
import TestEvent
import Zip


{-| A WAD with one lump, TEST, of 300 bytes.
-}
wad : Bytes
wad =
    encode
        [ Bytes.Encode.string "IWAD"
        , uint32 1
        , uint32 312
        , Bytes.Encode.string (String.repeat 150 "ab")
        , uint32 12
        , uint32 300
        , Bytes.Encode.string "TEST"
        , uint32 0
        ]


{-| Made by Python's zipfile: readme.txt ("hello"), stored, and game/DOOM1.WAD, `wad`, deflated.
-}
zipFile : Bytes
zipFile =
    fromHex
        """
504b03041400000000000000215c86a6103605000000050000000a000000726561646d652e74787468656c6c6f504b030414
00000008000000215c226d56d01f000000480100000e00000067616d652f444f4f4d312e574144f30c777461646060b00012
8949a39058c8030c331d609885b8068700990c00504b010214031400000000000000215c86a6103605000000050000000a00
00000000000000000000800100000000726561646d652e747874504b010214031400000008000000215c226d56d01f000000
480100000e000000000000000000000080012d00000067616d652f444f4f4d312e574144504b050600000000020002007400
0000780000000000
"""


encode : List Bytes.Encode.Encoder -> Bytes
encode parts =
    Bytes.Encode.encode (Bytes.Encode.sequence parts)


uint32 : Int -> Bytes.Encode.Encoder
uint32 =
    Bytes.Encode.unsignedInt32 Bytes.LE


uint16 : Int -> Bytes.Encode.Encoder
uint16 =
    Bytes.Encode.unsignedInt16 Bytes.LE


bytesOf : List Int -> Bytes
bytesOf values =
    encode (List.map Bytes.Encode.unsignedInt8 values)


fromHex : String -> Bytes
fromHex text =
    let
        digits : List Char -> List Int -> List Int
        digits left done =
            case left of
                high :: low :: rest ->
                    digits rest (16 * digit high + digit low :: done)

                _ ->
                    List.reverse done

        digit : Char -> Int
        digit char =
            if Char.isDigit char then
                Char.toCode char - 48

            else
                Char.toCode char - 87
    in
    bytesOf (digits (List.filter Char.isHexDigit (String.toList text)) [])


{-| A song of Doom's of one note, a second long, on instruments that are all the same plain tone.
-}
song : Bytes
song =
    let
        wave : List Int
        wave =
            [ 1, 0xF0, 0, 0, 0, 0 ]

        voice : List Int
        voice =
            wave ++ 0 :: wave ++ [ 0, 0, 0 ]

        notes : List Int
        notes =
            [ -- Play note 60 on channel 0, as loud as can be, and wait 140 ticks.
              0x90
            , 60 + 128
            , 127
            , 0x81
            , 0x0C

            -- The end.
            , 0x60
            ]
    in
    ElmDoom.Audio.Music.toFile
        { instruments =
            encode
                [ Bytes.Encode.string "#OPL_II#"
                , Bytes.Encode.bytes (bytesOf (List.concat (List.repeat 175 ([ 0, 0, 128, 0 ] ++ voice ++ voice))))
                , Bytes.Encode.bytes (bytesOf (List.repeat (175 * 32) 0))
                ]
        , notes =
            encode
                [ Bytes.Encode.string "MUS"
                , Bytes.Encode.unsignedInt8 0x1A
                , uint16 (List.length notes)
                , uint16 16
                , uint16 1
                , uint16 0
                , uint16 0
                , uint16 0
                , Bytes.Encode.bytes (bytesOf notes)
                ]
        }


{-| The app after the button for Doom shareware was pressed, and what it asked for.
-}
downloading : ( Doom.Model, Doom.OutMsg )
downloading =
    Doom.onClick TestEvent.event (Doom.Types.DownloadButton 1) Doom.init


unpackWith : Maybe Bytes -> Bytes -> Result String Bytes
unpackWith patches bytes =
    Doom.Wads.unpack { download = LargeData.set bytes, file = "doom1.wad", patches = Maybe.map LargeData.set patches }


suite : Test
suite =
    Test.describe "Doom"
        [ Test.test "the files in a zip file, stored and compressed"
            (\_ ->
                Zip.entries zipFile
                    |> Maybe.map (List.map (\entry -> ( entry.name, Zip.contents entry zipFile )))
                    |> Expect.equal
                        (Just
                            [ ( "readme.txt", Just (encode [ Bytes.Encode.string "hello" ]) )
                            , ( "game/DOOM1.WAD", Just wad )
                            ]
                        )
            )
        , Test.test "a zip file cut short has none"
            (\_ ->
                Bytes.Decode.decode (Bytes.Decode.bytes 200) zipFile
                    |> Maybe.andThen Zip.entries
                    |> Expect.equal Nothing
            )
        , Test.test "a WAD comes out of a zip file, or is what was downloaded"
            (\_ -> List.map (unpackWith Nothing) [ zipFile, wad ] |> Expect.equal [ Ok wad, Ok wad ])
        , Test.test "a web page isn't a WAD"
            (\_ -> unpackWith Nothing (encode [ Bytes.Encode.string "<html>Not found</html>" ]) |> Expect.err)
        , Test.test "a download becomes a game"
            (\_ ->
                case downloading of
                    ( model, Doom.Requests [ Doom.HttpGet number _ ] ) ->
                        Doom.gotWad number (Ok wad) model
                            |> .games
                            |> List.map (\game -> ( game.name, LargeData.get game.wad ))
                            |> Expect.equal [ ( "Doom shareware", wad ) ]

                    _ ->
                        Expect.fail "It didn't ask for one download"
            )
        , Test.test "an answer to an older download is ignored"
            (\_ ->
                Doom.gotWad -1 (Ok wad) (Tuple.first downloading)
                    |> .games
                    |> Expect.equal []
            )
        , Test.test "a key that another action has is swapped"
            (\_ ->
                let
                    bindings =
                        Doom.Controls.bind
                            Doom.Types.Forward
                            (Doom.Controls.inputOf Doom.Types.Back Doom.Controls.modern)
                            Doom.Controls.modern
                in
                List.map
                    (\action -> Doom.Controls.inputText (Doom.Controls.inputOf action bindings))
                    [ Doom.Types.Forward, Doom.Types.Back ]
                    |> Expect.equal [ "S", "W" ]
            )
        , Test.test "keys have Doom's numbers"
            (\_ ->
                -- W, Space, left Ctrl, the up arrow, and one Doom has no use for.
                List.map Doom.Controls.keyCode [ 17, 57, 29, 103, 125 ]
                    |> Expect.equal
                        [ Just (Char.toCode 'w')
                        , Just 32
                        , Just ElmDoom.Event.keyRCtrl
                        , Just ElmDoom.Event.keyUpArrow
                        , Nothing
                        ]
            )
        , Test.test "a song is as long as its notes"
            (\_ ->
                AudioFile.fromBytes (LargeData.set song)
                    |> Result.map (\file -> Duration.inMilliseconds (AudioFile.duration file))
                    |> Result.withDefault 0
                    |> Expect.within (Expect.Absolute 10) 1000
            )
        , Test.test "a song's note is heard"
            (\_ ->
                case ElmDoom.Audio.Music.next (ElmDoom.Audio.Music.startAt song 1) of
                    Just ( samples, _ ) ->
                        FlatArray.toList samples
                            |> List.map abs
                            |> List.maximum
                            |> Maybe.withDefault 0
                            |> Expect.greaterThan 0.01

                    Nothing ->
                        Expect.fail "It is over already"
            )
        ]
