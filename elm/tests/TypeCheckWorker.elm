module TypeCheckWorker exposing (answerAll, checked, searchFrame)

{-| The Code app's type check for the tests, with each job a frame gives done at once, as
a worker process would (Workers.run), and its answer taken in.
-}

import Code.Fields
import TypeCheck
import Workers


answerAll : (String -> Maybe String) -> ( TypeCheck.TypeCheckCache, List ( String, Workers.Job ) ) -> TypeCheck.TypeCheckCache
answerAll moduleText ( cache, jobs ) =
    List.foldl
        (\( id, job ) acc ->
            TypeCheck.answer moduleText
                id
                (case Workers.run job of
                    Workers.TypeChecked found ->
                        Ok found

                    Workers.SelfTestDone _ ->
                        Err "not a type check"

                    Workers.PictureDecoded _ ->
                        Err "not a type check"

                    Workers.ChessMoved _ ->
                        Err "not a type check"

                    Workers.StudiedPicture _ ->
                        Err "not a type check"
                )
                acc
        )
        cache
        jobs


{-| Frames (a second apart, so the check doesn't wait) until `shown` is checked: the
cache, and how many of the frames sent jobs.
-}
checked : (String -> Maybe String) -> TypeCheck.Shown -> TypeCheck.TypeCheckCache -> ( TypeCheck.TypeCheckCache, Int )
checked moduleText shown start =
    let
        go : Int -> Int -> TypeCheck.TypeCheckCache -> ( TypeCheck.TypeCheckCache, Int )
        go left sending cache =
            if left <= 0 || Maybe.map .revision (TypeCheck.latest shown.module_ cache) == Just shown.revision then
                ( cache, sending )

            else
                let
                    ( next, jobs ) =
                        TypeCheck.frame 1000 moduleText (Just shown) cache
                in
                go (left - 1)
                    (if List.isEmpty jobs then
                        sending

                     else
                        sending + 1
                    )
                    (answerAll moduleText ( next, jobs ))
    in
    go 30 0 start


{-| A frame's step in a look for a field's uses, with its jobs done.
-}
searchFrame : (String -> Maybe String) -> List String -> Code.Fields.Target -> TypeCheck.TypeCheckCache -> TypeCheck.TypeCheckCache
searchFrame moduleText modules target cache =
    TypeCheck.searchFrame moduleText modules (Just target) cache |> answerAll moduleText
