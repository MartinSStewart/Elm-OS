module TypeCheck.Changes exposing (values)

{-| What changed between two texts of a module, as far as the type check needs to know.
-}

import Set exposing (Set)


{-| The top level values whose code is new or changed, if only those can have type errors when
`before` had none. `Nothing` when more changed: the imports, a type, the annotation of a value or
one that is gone, as the others may use those.

The texts are only told apart by their lines, so a line at the start of a comment or a multi-line
string can be taken for a declaration. That does no harm: the whole module is checked later
anyway.

-}
values : String -> String -> Maybe (List String)
values before after =
    let
        old : Set String
        old =
            Set.fromList (pieces before)

        new : Set String
        new =
            Set.fromList (pieces after)

        ( added, gone ) =
            ( Set.diff new old |> Set.toList |> List.map kind, Set.diff old new |> Set.toList |> List.map kind )

        oldNames : Set String
        oldNames =
            Set.toList old |> List.filterMap (\piece -> nameOf (kind piece)) |> Set.fromList

        addedValues : Set String
        addedValues =
            List.filterMap valueName added |> Set.fromList

        othersUnaffected : Kind -> Bool
        othersUnaffected piece =
            case piece of
                Annotation name ->
                    not (Set.member name oldNames)

                Value _ ->
                    True

                Comment ->
                    True

                Other ->
                    False

        stillThere : Kind -> Bool
        stillThere piece =
            case piece of
                Annotation _ ->
                    False

                Value name ->
                    Set.member name addedValues

                Comment ->
                    True

                Other ->
                    False
    in
    if List.all othersUnaffected added && List.all stillThere gone then
        Just (Set.toList addedValues)

    else
        Nothing


type Kind
    = Annotation String
    | Value String
    | Comment
      -- The module line, an import, a type, a port...
    | Other


nameOf : Kind -> Maybe String
nameOf piece =
    case piece of
        Annotation name ->
            Just name

        Value name ->
            Just name

        Comment ->
            Nothing

        Other ->
            Nothing


valueName : Kind -> Maybe String
valueName piece =
    case piece of
        Annotation _ ->
            Nothing

        Value name ->
            Just name

        Comment ->
            Nothing

        Other ->
            Nothing


kind : String -> Kind
kind piece =
    case String.words piece of
        first :: rest ->
            if List.member first [ "module", "port", "effect", "import", "type", "infix" ] then
                Other

            else if String.any Char.isLower (String.left 1 first) then
                if List.head rest == Just ":" then
                    Annotation first

                else
                    Value first

            else
                Comment

        [] ->
            Comment


{-| The text cut before each line that starts at the left edge, without the empty lines after each
piece.
-}
pieces : String -> List String
pieces text =
    String.lines text
        |> List.foldl
            (\line ( piece, done ) ->
                if line == "" || String.startsWith " " line then
                    ( line :: piece, done )

                else
                    ( [ line ], joined piece :: done )
            )
            ( [], [] )
        |> (\( piece, done ) -> joined piece :: done)


joined : List String -> String
joined reversed =
    List.reverse reversed |> String.join "\n" |> String.trimRight
