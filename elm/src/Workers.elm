module Workers exposing (Answer(..), Job(..), SyncthingFile(..), run)

{-| The functions that can run in a worker process, beside the program (Async.elm),
so a slow one doesn't hold up frames.

To add one: a `Job` variant with its arguments, an `Answer` variant with its result,
and a case in `run` that calls it. Then `Async.run id (Workers.YourJob a b c)` starts
it, and the answer comes back as a Msg with that id (Main.AsyncResponse).

A worker is this same build started again, so `run` calls the real functions. Jobs
and answers go between the two processes as bytes, with the Wire3 codecs tools/wire
writes for them (WireCodecs.elm), so their types can't hold functions.

-}

import AesGcm
import Array exposing (Array)
import Assets.GoGame
import AudioFile exposing (AudioFile)
import Bytes exposing (Bytes)
import Chess.Bot
import Chess.Rules
import Doom.Wads
import GameBoy.Rom
import GoGame.Bot
import LargeData exposing (LargeData)
import Syncthing.Protocol
import Syncthing.Types
import TypeCheck.Run
import VideoFile exposing (VideoFile)
import WebViewer.Picture


type Job
    = -- Adds up the numbers: what the QEMU tests run, to see that workers work.
      SelfTest (List Int)
      -- The Code app's type check of one module (TypeCheck.elm).
    | TypeCheck TypeCheck.Run.Job
      -- The same, but of only some of its top level values.
    | TypeCheckDeclarations TypeCheck.Run.DeclarationsJob
      -- The code rules (Rules.Config), over what they collected from modules (TypeCheck.elm).
    | TypeCheckRules TypeCheck.Run.RulesJob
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
    | SyncthingRead Syncthing.Types.Kind (LargeData Bytes)
      -- An encrypted picture (at-chat's end-to-end encrypted direct messages): AES-256-GCM
      -- with this key, then decoded as DecodePicture does. (Named to come after SelfTest,
      -- whose number host/protocol/examples.json holds.)
    | UnlockPicture Int Bytes (LargeData Bytes)
      -- A file to send in one of at-chat's end-to-end encrypted direct messages: AES-256-GCM with
      -- this key and IV, as the IV, the ciphertext and the tag. (Named to come after SelfTest.)
    | ShieldFile { key : Bytes, iv : Bytes } (LargeData Bytes)
      -- The computer's next move in a chess game. (Named to come last in the alphabet, as
      -- that is how variants are numbered, and host/protocol/examples.json has a SelfTest.)
    | WorkOutChessMove Chess.Bot.Job
      -- The Go app's look at a position, by its neural network. (Named to come after
      -- WorkOutChessMove.)
    | WorkOutGoMove GoGame.Bot.Job
      -- A game's data out of what the Doom app downloaded. (Named to come after SelfTest.)
    | UnpackWad Doom.Wads.Packed


type Answer
    = SelfTestDone { count : Int, sum : Int }
    | TypeChecked TypeCheck.Run.Checked
    | TypeCheckedRules TypeCheck.Run.RulesChecked
    | PictureDecoded (Result String WebViewer.Picture.Picture)
    | StudiedPicture (Result String WebViewer.Picture.Studied)
    | ChessMoved (Maybe Chess.Rules.Move)
      -- Nothing if the network's file can't be read.
    | GoAnalysed (Maybe GoGame.Bot.Analysis)
      -- Nothing if it can't be read.
    | SyncthingListRead (Maybe Syncthing.Protocol.FileList)
    | SyncthingFileRead (Result String SyncthingFile)
      -- ShieldFile's file, encrypted, or Nothing for a key that isn't 32 bytes.
    | ShieldedFile (Maybe Bytes)
    | WadUnpacked (Result String Bytes)


type SyncthingFile
    = Song AudioFile
    | Video VideoFile
    | Game (LargeData (Array Int))


run : Job -> Answer
run job =
    case job of
        SelfTest numbers ->
            SelfTestDone { count = List.length numbers, sum = List.sum numbers }

        TypeCheck check ->
            TypeChecked (TypeCheck.Run.check check)

        TypeCheckDeclarations check ->
            TypeChecked (TypeCheck.Run.checkDeclarations check)

        TypeCheckRules rules ->
            TypeCheckedRules (TypeCheck.Run.checkRules rules)

        UnpackWad packed ->
            WadUnpacked (Doom.Wads.unpack packed)

        DecodePicture limit body ->
            PictureDecoded (WebViewer.Picture.decode limit (LargeData.get body))

        StudyPicture body ->
            StudiedPicture (WebViewer.Picture.study (LargeData.get body))

        SyncthingList body ->
            SyncthingListRead
                (Syncthing.Protocol.readList (\path -> Syncthing.Types.kindOf path /= Nothing) (LargeData.get body))

        SyncthingRead kind body ->
            SyncthingFileRead
                (case kind of
                    Syncthing.Types.Song ->
                        AudioFile.fromBytes body |> Result.map Song

                    Syncthing.Types.Video ->
                        VideoFile.fromBytes body |> Result.map Video

                    Syncthing.Types.Game ->
                        GameBoy.Rom.fromBytes (LargeData.get body) |> Result.map (\rom -> Game (LargeData.set rom))

                    Syncthing.Types.Picture ->
                        Err "pictures are read by StudyPicture"

                    Syncthing.Types.Midi ->
                        Err "MIDI is read when opened"

                    Syncthing.Types.Text ->
                        Err "text isn't read before it is opened"
                )

        UnlockPicture limit key body ->
            case AesGcm.key key |> Maybe.andThen (\aes -> AesGcm.decrypt aes (LargeData.get body)) of
                Just plain ->
                    PictureDecoded (WebViewer.Picture.decode limit plain)

                Nothing ->
                    PictureDecoded (Err "This picture couldn't be decrypted.")

        ShieldFile { key, iv } file ->
            ShieldedFile (AesGcm.key key |> Maybe.map (\aes -> AesGcm.encrypt aes iv (LargeData.get file)))

        WorkOutChessMove chess ->
            ChessMoved (Chess.Bot.choose chess)

        WorkOutGoMove go ->
            GoAnalysed (GoGame.Bot.judge Assets.GoGame.katago_b6c96_bin go)
