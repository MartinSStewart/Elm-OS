module LargeDataAsset exposing (main)

{-| `LargeData.asset` (`make test-largedata`): a value a program was built with, read from
$ECO_LARGE_DATA_ASSETS, which the Makefile fills with one file, the text "hello asset"; one
check a line, "ok" or "FAIL". A snapshot that reaches it (`store`) copies it to
$ECO_LARGE_DATA_DIR, which the Makefile checks. With no such file, `asset` stops the program.
-}

import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Bytes.Encode as BE
import LargeData exposing (LargeData)


encodeText : String -> Bytes
encodeText s =
    BE.encode (BE.sequence [ BE.unsignedInt32 Bytes.BE (BE.getStringWidth s), BE.string s ])


textDecoder : BD.Decoder String
textDecoder =
    BD.unsignedInt32 Bytes.BE |> BD.andThen BD.string


sha : String
sha =
    "7c1f8a18a1a018b79fa4b9b20f834d836cea7189ba10ecad04de40b077bdcadc"


hello : LargeData String
hello =
    LargeData.asset "Text" (BD.decode textDecoder) (sha ++ "-u-0")


check : String -> Bool -> String
check name ok =
    (if ok then
        "ok "

     else
        "FAIL "
    )
        ++ name


run : () -> List String
run () =
    let
        read =
            LargeData.get hello

        again =
            LargeData.set "hello asset"

        key =
            LargeData.store "Text" 0 encodeText textDecoder hello
    in
    [ check "an asset is read from its file" (read == "hello asset")
    , check "set of an equal value gives the asset's handle" (again == hello)
    , check "a snapshot keeps the asset's file" (String.startsWith sha key)
    , check "it still reads" (LargeData.get hello == "hello asset")
    ]


main : Program () () ()
main =
    Platform.worker
        { init = \_ -> ( Debug.log (String.join "\n" ("" :: run ())) (), Cmd.none )
        , update = \_ m -> ( m, Cmd.none )
        , subscriptions = \_ -> Sub.none
        }
