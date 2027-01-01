module TypeCheckWorker exposing (answerAll, checked, checkedBuild, searchFrame, shown)

{-| The Code app's type check for the tests, with each job a frame gives done at once, as
a worker process would (Workers.run), and its answer taken in.
-}

import Code
import Code.Fields
import Effect exposing (Effect)
import TypeCheck
import TypeCheck.Changes
import TypeCheck.Saved
import Ui
import Workers


answerAll :
    (String -> Maybe String)
    -> ( TypeCheck.TypeCheckCache, List ( String, Workers.Job ) )
    -> TypeCheck.TypeCheckCache
answerAll moduleText ( cache, jobs ) =
    List.foldl
        (\( id, job ) acc ->
            let
                notTypeCheck : String -> TypeCheck.TypeCheckCache
                notTypeCheck why =
                    TypeCheck.answer isCurrent id (Err why) acc

                isCurrent : String -> String -> Bool
                isCurrent module_ text =
                    moduleText module_ == Just text
            in
            case Workers.run job of
                Workers.TypeChecked found ->
                    TypeCheck.answer isCurrent id (Ok found) acc

                Workers.TypeCheckedRules found ->
                    TypeCheck.rulesAnswer id (Ok found) acc

                Workers.SelfTestDone _ ->
                    notTypeCheck "not a type check"

                Workers.PictureDecoded _ ->
                    notTypeCheck "not a type check"

                Workers.ChessMoved _ ->
                    notTypeCheck "not a type check"

                Workers.GoAnalysed _ ->
                    notTypeCheck "not a type check"

                Workers.StudiedPicture _ ->
                    notTypeCheck "not a type check"

                Workers.ShieldedFile _ ->
                    notTypeCheck "not a type check"

                Workers.WadUnpacked _ ->
                    notTypeCheck "not a type check"

                Workers.SyncthingListRead _ ->
                    notTypeCheck "not a type check"

                Workers.SyncthingFileRead _ ->
                    notTypeCheck "not a type check"
        )
        cache
        jobs


{-| A module `B` with this text, in the Code app.
-}
shown : Int -> String -> TypeCheck.Shown
shown revision text =
    { module_ = "B", revision = revision, text = \() -> text, source = \() -> TypeCheck.Changes.fromText text }


{-| Frames (a second apart, so the check doesn't wait) until `shown` is checked: the
cache, and how many of the frames sent jobs.
-}
checked : (String -> Maybe String) -> TypeCheck.Shown -> TypeCheck.TypeCheckCache -> ( TypeCheck.TypeCheckCache, Int )
checked moduleText module_ start =
    let
        -- With the code rules' errors.
        isDone : Maybe TypeCheck.Check -> Bool
        isDone latest =
            case latest of
                Just found ->
                    case found.rules of
                        TypeCheck.Saved.RulesDone _ ->
                            found.revision == module_.revision

                        TypeCheck.Saved.RulesWaiting _ ->
                            False

                Nothing ->
                    False

        go : Int -> Int -> TypeCheck.TypeCheckCache -> ( TypeCheck.TypeCheckCache, Int )
        go left sending cache =
            if left <= 0 || isDone (TypeCheck.latest module_.module_ cache) then
                ( cache, sending )

            else
                let
                    ( next, jobs ) =
                        TypeCheck.frame 1000 moduleText (Just module_) cache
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
searchFrame :
    (String -> Maybe String)
    -> List String
    -> Code.Fields.Target
    -> TypeCheck.TypeCheckCache
    -> TypeCheck.TypeCheckCache
searchFrame moduleText modules target cache =
    TypeCheck.searchFrame moduleText modules (Just target) cache |> answerAll moduleText


{-| Frames until the build asked for (Code.Types.BuildButton) goes to the host or fails, once
its modules are checked.
-}
checkedBuild : Code.Model -> Maybe ( Code.Model, List Effect )
checkedBuild model =
    let
        moduleText : String -> Maybe String
        moduleText name =
            Code.moduleText name model

        go : Int -> TypeCheck.TypeCheckCache -> Maybe ( Code.Model, List Effect )
        go left cache =
            if left <= 0 then
                Nothing

            else
                case Code.startCheckedBuild cache model of
                    Just started ->
                        Just started

                    Nothing ->
                        Code.typeCheckFrame False 1000 Nothing Ui.init model cache
                            |> answerAll moduleText
                            |> go (left - 1)
    in
    go 30 TypeCheck.emptyCache
