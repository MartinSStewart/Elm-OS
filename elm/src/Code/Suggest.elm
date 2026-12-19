module Code.Suggest exposing (Input, Item, namesOf, suggest)

{-| Autocomplete for the Code app: what could be typed where the cursor is. Module names
(after `import`, and as the start of a qualified name) and what a module defines (after
`Module.`, or a name typed in the module itself).

A module's names are found by looking at its lines for what starts at the left edge
(`name :`, `type Name`, `type alias Name`, `port name :`, and the `= Constructor` and
`| Constructor` lines of a custom type), so a long module costs next to nothing. It doesn't
look at what a module exposes: everything it defines is offered.

-}

import Code.Index


{-| A suggestion: the text that replaces the `replace` characters before the cursor.
-}
type alias Item =
    { text : String
    , replace : Int
    }


type alias Input =
    { -- The cursor's line, up to the cursor.
      before : String
    , -- The module's `import` lines (and what is above them).
      header : String
    , thisModule : String
    , moduleNames : List String
    , textOf : String -> Maybe String
    }


maxItems : Int
maxItems =
    8


{-| What to offer for the name being typed before the cursor, best first (Tab picks the
first). Nothing is offered in a comment or a string, after a record's dot, or for one
letter of an unqualified name.
-}
suggest : Input -> List Item
suggest input =
    let
        trimmed : String
        trimmed =
            String.trimLeft input.before

        typed : String
        typed =
            typedWord input.before
    in
    if String.startsWith "--" trimmed || inString input.before then
        []

    else if String.startsWith "import " trimmed then
        if String.contains " as " trimmed || String.contains " exposing" trimmed || String.contains " " (String.trim (String.dropLeft 7 trimmed)) then
            []

        else
            input.moduleNames
                |> List.filter (\name -> String.startsWith typed name && name /= typed)
                |> List.take maxItems
                |> List.map (\name -> { text = name, replace = String.length typed })

    else
        let
            parts : List String
            parts =
                String.split "." typed

            prefix : String
            prefix =
                List.drop (List.length parts - 1) parts |> String.concat

            qualifier : List String
            qualifier =
                List.take (List.length parts - 1) parts

            imports : List Code.Index.Import
            imports =
                Code.Index.imports input.header
        in
        if not (List.all startsUpper qualifier) then
            []

        else if List.isEmpty qualifier then
            if String.length prefix < 2 || not (startsLetter prefix) then
                []

            else
                let
                    local : List String
                    local =
                        input.textOf input.thisModule |> Maybe.map namesOf |> Maybe.withDefault []

                    exposedNames : List String
                    exposedNames =
                        List.concatMap
                            (\import_ ->
                                case import_.exposing_ of
                                    Code.Index.ExposesSome names _ ->
                                        names

                                    Code.Index.ExposesAll ->
                                        input.textOf import_.module_ |> Maybe.map namesOf |> Maybe.withDefault []

                                    Code.Index.ExposesNone ->
                                        []
                            )
                            imports
                in
                finish
                    typed
                    (List.map (\name -> { text = name, replace = String.length prefix }) (local ++ exposedNames)
                        ++ importedNames imports typed
                    )

        else
            let
                qualified : String
                qualified =
                    String.join "." qualifier

                defined : List String
                defined =
                    case List.filter (\import_ -> usedAs import_ == qualified) imports of
                        import_ :: _ ->
                            input.textOf import_.module_ |> Maybe.map namesOf |> Maybe.withDefault []

                        [] ->
                            []
            in
            finish
                typed
                (List.map (\name -> { text = name, replace = String.length prefix }) defined
                    ++ importedNames imports typed
                )


{-| The names the items start with, as typed: the ones that start with what was typed,
without what already is typed, once each, in order.
-}
finish : String -> List Item -> List Item
finish typed items =
    items
        |> List.filter (\item -> String.startsWith (String.right item.replace typed) item.text && item.text /= String.right item.replace typed)
        |> List.sortBy (\item -> ( item.replace, item.text ))
        |> dedupe
        |> List.take maxItems


dedupe : List Item -> List Item
dedupe items =
    case items of
        a :: b :: rest ->
            if a == b then
                dedupe (b :: rest)

            else
                a :: dedupe (b :: rest)

        _ ->
            items


{-| The imported modules (by the name they are used by) that `typed` is the start of.
-}
importedNames : List Code.Index.Import -> String -> List Item
importedNames imports typed =
    imports
        |> List.map usedAs
        |> List.filter (\name -> String.startsWith typed name)
        |> List.map (\name -> { text = name, replace = String.length typed })


usedAs : Code.Index.Import -> String
usedAs import_ =
    Maybe.withDefault import_.module_ import_.alias_


{-| The name or dotted name being typed: the letters, digits, `_` and dots before the end.
-}
typedWord : String -> String
typedWord before =
    String.fromList (List.reverse (takeName (List.reverse (String.toList before)) []))


takeName : List Char -> List Char -> List Char
takeName reversed taken =
    case reversed of
        c :: rest ->
            if Char.isAlphaNum c || c == '_' || c == '.' then
                takeName rest (c :: taken)

            else
                List.reverse taken

        [] ->
            List.reverse taken


startsUpper : String -> Bool
startsUpper text =
    case String.uncons text of
        Just ( c, _ ) ->
            Char.isUpper c

        Nothing ->
            False


startsLetter : String -> Bool
startsLetter text =
    case String.uncons text of
        Just ( c, _ ) ->
            Char.isAlpha c

        Nothing ->
            False


{-| Whether the end of the line is inside a string (an odd number of quotes that aren't
escaped).
-}
inString : String -> Bool
inString line =
    let
        count : Int
        count =
            String.split "\"" line
                |> List.drop 1
                |> List.foldl
                    (\piece ( n, previous ) ->
                        ( if String.endsWith "\\" previous then
                            n

                          else
                            n + 1
                        , piece
                        )
                    )
                    ( 0, "" )
                |> Tuple.first
    in
    modBy 2 count == 1


{-| What a module's text defines at its top level: functions and ports with a type
annotation, types, type aliases and constructors.
-}
namesOf : String -> List String
namesOf text =
    String.split "\n" text |> List.filterMap nameOfLine


nameOfLine : String -> Maybe String
nameOfLine line =
    if String.startsWith "type alias " line then
        wordOf (String.dropLeft 11 line)

    else if String.startsWith "type " line then
        wordOf (String.dropLeft 5 line)

    else if String.startsWith "port module " line || String.startsWith "module " line then
        Nothing

    else if String.startsWith "port " line then
        annotated (String.dropLeft 5 line)

    else if String.startsWith "    = " line || String.startsWith "    | " line then
        wordOf (String.dropLeft 6 line)
            |> Maybe.andThen
                (\name ->
                    if startsUpper name then
                        Just name

                    else
                        Nothing
                )

    else
        annotated line


{-| `name : Type`, with the name starting with a lowercase letter.
-}
annotated : String -> Maybe String
annotated line =
    case wordOf line of
        Just name ->
            if
                String.startsWith " :" (String.dropLeft (String.length name) line)
                    && (String.uncons name |> Maybe.map (\( c, _ ) -> Char.isLower c) |> Maybe.withDefault False)
            then
                Just name

            else
                Nothing

        Nothing ->
            Nothing


wordOf : String -> Maybe String
wordOf text =
    case String.fromList (List.take (nameLength (String.toList text) 0) (String.toList text)) of
        "" ->
            Nothing

        word ->
            Just word


nameLength : List Char -> Int -> Int
nameLength chars n =
    case chars of
        c :: rest ->
            if Char.isAlphaNum c || c == '_' then
                nameLength rest (n + 1)

            else
                n

        [] ->
            n
