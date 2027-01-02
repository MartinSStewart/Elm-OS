module Async exposing (JobDone, answer, run, runJob)

{-| Running a slow function in a worker process (host/init/src/workers.rs), so the
program keeps drawing frames meanwhile. The functions it can run are listed in
Workers.elm, as `Workers.Job`s.

    Async.run "async_typecheck" (Workers.TypeCheck modules)

The answer comes back from the host like an HTTP response, as a message with the same
id (HostMessage.AsyncAnswer, or AsyncFailed), which `answer` reads. Main keeps the jobs
waiting for an answer in its Model (`asyncJobs`), so a restart, a power cut or a switch
to a newer build (whose migration migrates them) doesn't lose one: Persist starts them
again. A job is pure, so it gives the same answer.

An app always gets its answer, or none: never an error. If the computer runs out of
memory and the kernel kills the worker (HostMessage.AsyncOutOfMemory), Main's low-memory
warning lists the job, to run again or stop; a stopped job is never answered. A worker
that crashes (a bug) is logged and its job dropped, unanswered.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Effect exposing (Effect)
import LargeData exposing (LargeData)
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
answer, which `answer` can't read either. LargeData in the answer is written to its files here, in
the worker.
-}
runJob : Bytes -> JobDone
runJob job =
    case Wire.fromBytes WireCodecs.decodeJob job of
        Just decoded ->
            let
                done : Bytes
                done =
                    Wire.toBytes (WireCodecs.encodeAnswer (Workers.run decoded))
            in
            { answer = done, large = Wire.afterSnapshot done [] }

        Nothing ->
            { answer = Bytes.Encode.encode (Bytes.Encode.sequence [])
            , large = Bytes.Encode.encode (Bytes.Encode.sequence [])
            }


{-| A job's answer in bytes, and the files that the LargeData in it is in.
-}
type alias JobDone =
    { answer : Bytes, large : Bytes }


{-| A worker's answer (HostMessage.AsyncAnswer's bytes, in a file when they are big).
-}
answer : LargeData Bytes -> Result String Workers.Answer
answer bytes =
    case Wire.fromBytes WireCodecs.decodeAnswer (LargeData.get bytes) of
        Just decoded ->
            Ok decoded

        Nothing ->
            Err "can't happen (a bug)"
