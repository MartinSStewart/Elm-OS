module Async exposing (answer, run, runJob)

{-| Running a slow function in a worker process (host/init/src/workers.rs), so the
program keeps drawing frames meanwhile. The functions it can run are listed in
Workers.elm, as `Workers.Job`s.

    Async.run "async_typecheck" (Workers.TypeCheck modules)

The answer comes back from the host like an HTTP response, as a message with the same
id (HostMessage.AsyncAnswer, or AsyncFailed), which `answer` reads. Main keeps the jobs
waiting for an answer in its Model (`asyncJobs`), so a restart, a power cut or a switch
to a newer build (whose migration migrates them) doesn't lose one: Persist starts them
again. A job is pure, so it gives the same answer. The only error is a worker that
crashed (ran out of memory, say), which isn't started again.

-}

import Bytes exposing (Bytes)
import Bytes.Encode as BE
import Effect exposing (Effect)
import Wire
import WireCodecs
import Workers


{-| Runs the job in a worker, answered with this id.
-}
run : String -> Workers.Job -> Effect
run id job =
    Effect.Async { id = id, job = job }


{-| What a worker does with a job's bytes (Persist.Config's `runJob`). A job that
can't be read (one from another build, which the host shouldn't send) gets an empty
answer, which `answer` can't read either.
-}
runJob : Bytes -> Bytes
runJob job =
    case Wire.fromBytes WireCodecs.decodeJob job of
        Just decoded ->
            Wire.toBytes (WireCodecs.encodeAnswer (Workers.run decoded))

        Nothing ->
            BE.encode (BE.sequence [])


{-| A worker's answer (HostMessage.AsyncAnswer's bytes).
-}
answer : Bytes -> Result String Workers.Answer
answer bytes =
    case Wire.fromBytes WireCodecs.decodeAnswer bytes of
        Just decoded ->
            Ok decoded

        Nothing ->
            Err "the worker's answer couldn't be read (it ran another build)"
