module Code.Undo exposing (Change(..), Outcome(..), Shared, describe, undo)

{-| Undoing a change to several modules (a rename or a move) in all of them at once, from
whichever it is undone in. Each module's own history (CodeEditor.Step) has its part of the change
as one step, with the change's id.

What changed in the modules since stays. A rename is undone by renaming back, so code written
since that uses the new name follows too. A move is undone by taking each module's part of it out of
its history.

-}

import Code.Merge
import Code.Tree
import CodeEditor
import SeqDict exposing (SeqDict)
import Set exposing (Set)


{-| A change to several modules, the modules it changed, and whether it is undone at the moment.
-}
type alias Shared =
    { change : Change, modules : List String, undone : Bool }


type Change
    = Renamed { module_ : String, from : String, to : String }
    | Moved { name : String, from : String, to : String }


{-| The editors (by module) after undoing a change, or why it can't be. An editor with no text
is a module to delete.
-}
type Outcome
    = Undone (SeqDict String CodeEditor.Model)
      -- These modules changed since where the change did, and undoing it would lose that.
    | WouldLose (List String)
    | Impossible String


{-| `editorOf` gives a module's text with its history. With `losing`, changes since that are in the
way are lost.
-}
undo : { losing : Bool } -> Int -> Shared -> List ( String, String ) -> (String -> Maybe CodeEditor.Model) -> Outcome
undo { losing } id shared texts editorOf =
    case shared.change of
        Renamed { module_, from, to } ->
            case Code.Tree.renameTexts { module_ = module_, name = to, newName = from } texts of
                Ok changed ->
                    let
                        newTexts : SeqDict String String
                        newTexts =
                            SeqDict.fromList changed

                        names : Set String
                        names =
                            Set.fromList (shared.modules ++ List.map Tuple.first changed)
                    in
                    Set.toList names
                        |> List.filterMap
                            (\name ->
                                editorOf name
                                    |> Maybe.map
                                        (\editor ->
                                            let
                                                text : String
                                                text =
                                                    SeqDict.get name newTexts
                                                        |> Maybe.withDefault (CodeEditor.text editor)
                                            in
                                            ( name
                                            , case CodeEditor.withoutShared id editor of
                                                CodeEditor.WithoutShared without ->
                                                    if sameButForLayout text (CodeEditor.text without) then
                                                        -- the longer name had a line broken
                                                        -- (Formatter.shortLines), which it wasn't
                                                        without

                                                    else
                                                        CodeEditor.replaceDifferences text without

                                                CodeEditor.ChangedSince _ ->
                                                    CodeEditor.replaceDifferences text editor
                                            )
                                        )
                            )
                        |> SeqDict.fromList
                        |> Undone

                Err problem ->
                    Impossible problem

        Moved _ ->
            let
                parts : List ( String, Maybe Part )
                parts =
                    List.map (\name -> ( name, editorOf name |> Maybe.andThen (partOf id) )) shared.modules

                clashing : List String
                clashing =
                    List.filterMap
                        (\( name, part ) ->
                            case part of
                                Just (Clash _ _) ->
                                    Just name

                                Just (Clean _) ->
                                    Nothing

                                Nothing ->
                                    Nothing
                        )
                        parts
            in
            if List.any (\( _, part ) -> part == Nothing) parts then
                Impossible "Too much has changed since."

            else if not (List.isEmpty clashing) && not losing then
                WouldLose clashing

            else
                List.filterMap
                    (\( name, part ) ->
                        case part of
                            Just (Clean editor) ->
                                Just ( name, editor )

                            Just (Clash editor changed) ->
                                Just
                                    ( name
                                    , CodeEditor.replaceDifferences
                                        (Code.Merge.merge
                                            (\_ theirs -> Just theirs)
                                            { base = changed.after
                                            , ours = CodeEditor.text editor
                                            , theirs = changed.before
                                            }
                                        ).text
                                        editor
                                    )

                            Nothing ->
                                Nothing
                    )
                    parts
                    |> SeqDict.fromList
                    |> Undone


type Part
    = Clean CodeEditor.Model
    | Clash CodeEditor.Model { before : String, after : String }


sameButForLayout : String -> String -> Bool
sameButForLayout a b =
    String.concat (String.words a) == String.concat (String.words b)


{-| A module's part of the change undone, if its history still has it.
-}
partOf : Int -> CodeEditor.Model -> Maybe Part
partOf id editor =
    if CodeEditor.hasShared id editor then
        case CodeEditor.withoutShared id editor of
            CodeEditor.WithoutShared without ->
                Just (Clean without)

            CodeEditor.ChangedSince changed ->
                Just (Clash editor changed)

    else
        Nothing


{-| The change as in "Undid renaming a to b".
-}
describe : Change -> String
describe change =
    case change of
        Renamed { from, to } ->
            "renaming " ++ from ++ " to " ++ to

        Moved { name, to } ->
            "moving " ++ name ++ " to " ++ to
