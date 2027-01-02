module AsyncTest exposing (suite)

import Async
import Bytes.Encode
import Effect exposing (Effect)
import Expect
import HostMessage
import LargeData
import Main
import SeqDict
import Test exposing (Test)
import Wire
import WireCodecs
import Workers


{-| The program after the host's message.
-}
receive : HostMessage.ToElm -> Main.Model -> ( Main.Model, List Effect )
receive message model =
    Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) model


{-| Under ELMOS\_TEST=1, Main starts a SelfTest job.
-}
testing : ( Main.Model, List Effect )
testing =
    receive (HostMessage.Files "cmdline" [ ( "/proc/cmdline", Just "quiet ELMOS_TEST=1" ) ]) Main.persistConfig.init


selfTest : Workers.Job
selfTest =
    Workers.SelfTest (List.range 1 1000)


suite : Test
suite =
    Test.describe "Async"
        [ Test.test "a worker runs the job it is sent, and the program reads its answer"
            (\() ->
                Wire.toBytes (WireCodecs.encodeJob (Workers.SelfTest [ 1, 2, 3, 4 ]))
                    |> Main.persistConfig.runJob
                    |> .answer
                    |> LargeData.set
                    |> Async.answer
                    |> Expect.equal (Ok (Workers.SelfTestDone { count = 4, sum = 10 }))
            )
        , Test.test "a job from another build gets an answer nobody can read"
            (\() ->
                Bytes.Encode.encode (Bytes.Encode.unsignedInt8 200)
                    |> Main.persistConfig.runJob
                    |> .answer
                    |> LargeData.set
                    |> Async.answer
                    |> Result.toMaybe
                    |> Expect.equal Nothing
            )
        , Test.test "a job started is kept in the Model until its answer comes"
            (\() ->
                let
                    ( started, _ ) =
                        testing

                    answer =
                        Wire.toBytes (WireCodecs.encodeAnswer (Workers.SelfTestDone { count = 1000, sum = 500500 }))

                    ( answered, _ ) =
                        receive (HostMessage.AsyncAnswer "async_selftest" (LargeData.set answer)) started
                in
                Expect.equal
                    ( SeqDict.toList started.asyncJobs, SeqDict.toList answered.asyncJobs )
                    ( [ ( "async_selftest", selfTest ) ], [] )
            )
        , Test.test "a job whose worker ran out of memory is kept and listed, and not restarted on its own"
            (\() ->
                let
                    ( started, _ ) =
                        testing

                    ( killed, _ ) =
                        receive (HostMessage.AsyncOutOfMemory "async_selftest") started
                in
                Expect.equal
                    ( SeqDict.keys killed.asyncJobs, killed.outOfMemory, Main.persistConfig.restartJobs [] killed )
                    ( [ "async_selftest" ], [ "async_selftest" ], [] )
            )
        , Test.test "after a restart, a job the host isn't running starts again"
            (\() ->
                let
                    ( started, _ ) =
                        testing
                in
                Expect.equal
                    ( Main.persistConfig.restartJobs [] started
                    , Main.persistConfig.restartJobs [ "async_selftest" ] started
                    )
                    ( [ Effect.Async { id = "async_selftest", job = selfTest } ], [] )
            )
        , Test.test "a worker that crashed isn't waited for any more"
            (\() ->
                let
                    ( started, _ ) =
                        testing

                    ( failed, _ ) =
                        receive (HostMessage.AsyncFailed "async_selftest" "the worker didn't answer: killed") started
                in
                Expect.equal (SeqDict.toList failed.asyncJobs) []
            )
        ]
