module LargeDataMigratedGet exposing (main)

{-| `get` of a value `migrate` passed on must stop the program (`make test-largedata`):
only the newer types' codec reads it, so that every value is migrated the same way.
-}

import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Bytes.Encode as BE
import LargeData


encodeText : String -> Bytes
encodeText s =
    BE.encode (BE.sequence [ BE.unsignedInt32 Bytes.BE (BE.getStringWidth s), BE.string s ])


textDecoder : BD.Decoder String
textDecoder =
    BD.unsignedInt32 Bytes.BE |> BD.andThen BD.string


main : Program () () ()
main =
    Platform.worker
        { init =
            \_ ->
                let
                    key =
                        LargeData.store "Text" 7 encodeText textDecoder (LargeData.set "hello")

                    read : Maybe Int
                    read =
                        LargeData.stored { typeName = "Old", current = True } (BD.decode textDecoder) key
                            |> Maybe.map (LargeData.migrate >> LargeData.get)
                in
                ( Debug.log "read" read |> always (), Cmd.none )
        , update = \_ m -> ( m, Cmd.none )
        , subscriptions = \_ -> Sub.none
        }
