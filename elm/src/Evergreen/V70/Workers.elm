module Evergreen.V70.Workers exposing (..)

{-| The functions that can run in a worker process, beside the program (Async.elm),
so a slow one doesn't hold up frames.

To add one: a `Job` variant with its arguments, an `Answer` variant with its result,
and a case in `run` that calls it. Then `Async.run id (Workers.YourJob a b c)` starts
it, and the answer comes back as a Msg with that id (Main.AsyncResponse).

A worker is this same build started again, so `run` calls the real functions. Jobs
and answers go between the two processes as bytes, with the Wire3 codecs tools/wire
writes for them (WireCodecs.elm), so their types can't hold functions.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Evergreen.V59.Chess.Bot
import Evergreen.V59.Chess.Rules
import Evergreen.V64.WebViewer.Picture
import Evergreen.V66.TypeCheck.Run
import Evergreen.V67.Syncthing.Protocol
import Evergreen.V68.GoGame.Bot
import Evergreen.V69.Syncthing.Types
import Evergreen.V70.AudioFile exposing (AudioFile)
import Evergreen.V70.Doom.Wads
import Evergreen.V70.VideoFile exposing (VideoFile)
import LargeData exposing (LargeData)


type Job
    = -- Adds up the numbers: what the QEMU tests run, to see that workers work.
      SelfTest (List Int)
      -- The Code app's type check of one module (TypeCheck.elm).
    | TypeCheck Evergreen.V66.TypeCheck.Run.Job
      -- The same, but of only some of its top level values.
    | TypeCheckDeclarations Evergreen.V66.TypeCheck.Run.DeclarationsJob
      -- The code rules (Rules.Config), over what they collected from modules (TypeCheck.elm).
    | TypeCheckRules Evergreen.V66.TypeCheck.Run.RulesJob
      -- A picture an app fetched (a PNG, JPEG or WebP file), to decode and shrink to at most
      -- this many pixels across and down: the HTTP body's handle, so the bytes stay in
      -- their file rather than in the Model.
    | DecodePicture Int (LargeData Bytes)
      -- A picture being saved (SavedPictures.elm), to decode and read what it says about itself.
    | StudyPicture (LargeData Bytes)
      -- A list of files that a Syncthing device sent, to pick out those that an app opens. (Named to
      -- come after SelfTest.)
    | SyncthingList (LargeData Bytes)
      -- A song, a video or a game from a Syncthing device, to read. Going through all of a long
      -- one takes too long for the program. (Named to come after SelfTest.)
    | SyncthingRead Evergreen.V69.Syncthing.Types.Kind (LargeData Bytes)
      -- An encrypted picture (at-chat's end-to-end encrypted direct messages): AES-256-GCM
      -- with this key, then decoded as DecodePicture does. (Named to come after SelfTest,
      -- whose number host/protocol/examples.json holds.)
    | UnlockPicture Int Bytes (LargeData Bytes)
      -- A file to send in one of at-chat's end-to-end encrypted direct messages: AES-256-GCM with
      -- this key and IV, as the IV, the ciphertext and the tag. (Named to come after SelfTest.)
    | ShieldFile { key : Bytes, iv : Bytes } (LargeData Bytes)
      -- The computer's next move in a chess game. (Named to come last in the alphabet, as
      -- that is how variants are numbered, and host/protocol/examples.json has a SelfTest.)
    | WorkOutChessMove Evergreen.V59.Chess.Bot.Job
      -- The Go app's look at a position, by its neural network. (Named to come after
      -- WorkOutChessMove.)
    | WorkOutGoMove Evergreen.V68.GoGame.Bot.Job
      -- A game's data out of what the Doom app downloaded. (Named to come after SelfTest.)
    | UnpackWad Evergreen.V70.Doom.Wads.Packed
