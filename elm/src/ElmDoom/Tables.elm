module ElmDoom.Tables exposing (finecosine, finesine, finetangent, tantoangle)

{-| Doom's trigonometry tables (tables.c), exactly as the C source has them: the game's
results depend on their every bit, so they aren't computed.

  - `finesine i`: sine of fine angle i (8192 to a circle), fixed-point, for i from 0 to
    10239 (the table runs a quarter circle past a full one, so cosine can share it).
  - `finecosine i`: `finesine (i + 2048)`.
  - `finetangent i`: for i from 0 to 4095, angles from -90 to +90 degrees.
  - `tantoangle i`: the angle (BAM, unsigned) whose tangent is i / 2048, i from 0 to 2048.

Each returns 0 outside its range, where the C source would read past its array.

They are in elm/assets/ElmDoom/tables.bin, one after another, as big-endian 32-bit integers
(elm-doom has them as 16,000 lines of Elm). They are from id Software's linuxdoom-1.10 source.

@docs finecosine, finesine, finetangent, tantoangle

-}

import Assets.ElmDoom
import Bytes
import Bytes.Decode
import FlatArray exposing (FlatArray)
import LargeData


{-| Sine of a fine angle, fixed-point.
-}
finesine : Int -> Int
finesine i =
    Maybe.withDefault 0 (FlatArray.get i finesineTable)


finesineTable : FlatArray Int
finesineTable =
    table 0 10240 Bytes.Decode.signedInt32


{-| Cosine of a fine angle, fixed-point.
-}
finecosine : Int -> Int
finecosine i =
    finesine (i + 2048)


{-| Tangent of a fine angle, fixed-point.
-}
finetangent : Int -> Int
finetangent i =
    Maybe.withDefault 0 (FlatArray.get i finetangentTable)


finetangentTable : FlatArray Int
finetangentTable =
    table 10240 4096 Bytes.Decode.signedInt32


{-| The angle whose tangent is i / 2048.
-}
tantoangle : Int -> Int
tantoangle i =
    Maybe.withDefault 0 (FlatArray.get i tantoangleTable)


tantoangleTable : FlatArray Int
tantoangleTable =
    table 14336 2049 Bytes.Decode.unsignedInt32


{-| `count` numbers, from the `first`th in the file.
-}
table : Int -> Int -> (Bytes.Endianness -> Bytes.Decode.Decoder Int) -> FlatArray Int
table first count number =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( count, [] )
            (\( left, numbers ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (FlatArray.fromList (List.reverse numbers)))

                else
                    Bytes.Decode.map (\n -> Bytes.Decode.Loop ( left - 1, n :: numbers )) (number Bytes.BE)
            )
        )
        (LargeData.slice (4 * first) (4 * (first + count)) Assets.ElmDoom.tables_bin)
        |> Maybe.withDefault FlatArray.empty
