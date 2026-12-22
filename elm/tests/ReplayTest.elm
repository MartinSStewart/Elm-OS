module ReplayTest exposing (suite)

{-| Replaying the message log after a restart is quick (Persist.elm): the slow part of a
program's start is left to Main.draw, which replaying doesn't call.
-}

import Effect exposing (Effect)
import Expect
import HostMessage
import Main
import Test exposing (Test)


{-| How many textures the program sends, by `update` and by `draw`, when the host says it has started.
-}
texturesAtStart : { update : Int, draw : Int }
texturesAtStart =
    let
        msg : Main.Msg
        msg =
            Main.persistConfig.fromHost
                (Ok (HostMessage.System { kernel = "", cpu = "", commit = "", build = "", restarts = [] }))

        ( model, updateEffects ) =
            Main.persistConfig.update msg Main.persistConfig.init

        ( _, drawEffects ) =
            Main.persistConfig.draw msg model
    in
    { update = countTextures updateEffects, draw = countTextures drawEffects }


countTextures : List Effect -> Int
countTextures effects =
    List.filter
        (\effect ->
            case effect of
                Effect.WriteTexture _ ->
                    True

                _ ->
                    False
        )
        effects
        |> List.length


suite : Test
suite =
    Test.test "the texture atlas is made for a program that starts, not for each start in the log"
        (\_ ->
            texturesAtStart
                |> Expect.all
                    [ \textures -> textures.update |> Expect.equal 0
                    , \textures -> textures.draw |> Expect.greaterThan 0
                    ]
        )
