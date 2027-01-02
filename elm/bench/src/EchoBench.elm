module EchoBench exposing (main)

{-| Times EchoCanceller.elm natively, on noise played and heard: `make bench-echo`.
-}

import EchoCanceller
import FlatArray exposing (FlatArray)
import Task
import Time


pieces : Int
pieces =
    500


noise : Int -> FlatArray Float
noise seed =
    FlatArray.initialize
        EchoCanceller.pieceLength
        (\i -> toFloat (modBy 2001 ((i + seed * 977) * 7919 + i * i * 31) - 1000) / 5000)


main : Program () () ()
main =
    let
        go : Int -> EchoCanceller.EchoCanceller -> Float -> Float
        go left canceller sum =
            if left <= 0 then
                sum

            else
                let
                    played : FlatArray Float
                    played =
                        noise left

                    ( out, next ) =
                        EchoCanceller.clean { heard = FlatArray.map (\x -> x * 0.5) played, played = played } canceller
                in
                go (left - 1) next (sum + FlatArray.foldl (\x s -> s + x * x) 0 out)
    in
    Platform.worker
        { init =
            \() ->
                ( ()
                , Time.now
                    |> Task.andThen
                        (\t0 ->
                            let
                                sum : Float
                                sum =
                                    go pieces EchoCanceller.init 0
                            in
                            Task.succeed sum
                                |> Task.andThen
                                    (\s ->
                                        Time.now
                                            |> Task.map
                                                (\t1 ->
                                                    Debug.log
                                                        "left"
                                                        ( s
                                                        , toFloat (Time.posixToMillis t1 - Time.posixToMillis t0)
                                                            / toFloat pieces
                                                        )
                                                )
                                    )
                        )
                    |> Task.perform (\_ -> ())
                )
        , update = \() () -> ( (), Cmd.none )
        , subscriptions = \() -> Sub.none
        }
