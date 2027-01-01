port module AtlasPng exposing (main)

{-| `make atlas`: the texture atlas as Elm makes it (Atlas.elm), every write, for
tools/atlas/run.js to put together into a PNG.
-}

import Atlas
import Bytes exposing (Bytes)
import Bytes.Decode as BD


port writes : List { left : Int, top : Int, width : Int, pixels : List Int } -> Cmd msg


byteList : Bytes -> List Int
byteList bytes =
    BD.decode
        (BD.loop ( Bytes.width bytes, [] )
            (\( left, done ) ->
                if left <= 0 then
                    BD.succeed (BD.Done (List.reverse done))

                else
                    BD.map (\b -> BD.Loop ( left - 1, b :: done )) BD.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []


main : Program () () ()
main =
    Platform.worker
        { init =
            \_ ->
                ( ()
                , writes
                    (List.map
                        (\w -> { left = w.left, top = w.top, width = w.width, pixels = byteList w.pixels })
                        (Atlas.writes ())
                    )
                )
        , update = \_ model -> ( model, Cmd.none )
        , subscriptions = \_ -> Sub.none
        }
