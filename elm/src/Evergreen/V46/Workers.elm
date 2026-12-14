module Evergreen.V46.Workers exposing (..)

{-| The functions that can run in a worker process, beside the program (Async.elm),
so a slow one doesn't hold up frames.

To add one: a `Job` variant with its arguments, an `Answer` variant with its result,
and a case in `run` that calls it. Then `Async.run id (Workers.YourJob a b c)` starts
it, and the answer comes back as a Msg with that id (Main.AsyncResponse).

A worker is this same build started again, so `run` calls the real functions. Jobs
and answers go between the two processes as bytes, with the Wire3 codecs tools/wire
writes for them (WireCodecs.elm), so their types can't hold functions.

-}

import Bytes exposing (Bytes)
import Evergreen.V39.TypeCheck.Run
import Evergreen.V46.WebViewer.Picture
import LargeData exposing (LargeData)


type Job
    = -- Adds up the numbers: what the QEMU tests run, to see that workers work.
      SelfTest (List Int)
      -- The Code app's type check of one module (TypeCheck.elm).
    | TypeCheck Evergreen.V39.TypeCheck.Run.Job
      -- A picture the web viewer fetched (a PNG or JPEG file), to decode: the HTTP
      -- body's handle, so the bytes stay in their file rather than in the Model.
    | DecodePicture (LargeData Bytes)
