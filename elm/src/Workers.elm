module Workers exposing (Answer(..), Job(..), run)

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
import Bytes exposing (Bytes)
import Chess.Bot
import Chess.Rules
import Doom.Wads
import LargeData exposing (LargeData)
import TypeCheck.Run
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
      -- A game's data out of what the Doom app downloaded. (Named to come after SelfTest.)
    | UnpackWad Doom.Wads.Packed


type Answer
    = SelfTestDone { count : Int, sum : Int }
    | TypeChecked TypeCheck.Run.Checked
    | TypeCheckedRules TypeCheck.Run.RulesChecked
    | PictureDecoded (Result String WebViewer.Picture.Picture)
    | StudiedPicture (Result String WebViewer.Picture.Studied)
    | ChessMoved (Maybe Chess.Rules.Move)
      -- ShieldFile's file, encrypted, or Nothing for a key that isn't 32 bytes.
    | ShieldedFile (Maybe Bytes)
    | WadUnpacked (Result String Bytes)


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
