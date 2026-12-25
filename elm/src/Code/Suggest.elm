module Code.Suggest exposing (Input, Item, namesOf, suggest)

{-| Autocomplete for the Code app: what could be typed where the cursor is. Module names
(as the start of a qualified name, as modules are written in full: `Json.Encode.string`) and what a module defines (after
`Module.`), or a name of the open module or a local name in scope there (typed without a
qualifier, given as `localNames`).

Another module's names are found by looking at its lines for what starts at the left edge
(`name :`, `type Name`, `type alias Name`, `port name :`, and the `= Constructor` and
`| Constructor` lines of a custom type), so a long module costs next to nothing. It doesn't
look at what a module exposes: everything it defines is offered.

-}

import Compiler.Lexer.Identifier


{-| A suggestion: the text that replaces the `replace` characters before the cursor.
-}
type alias Item =
    { text : String
    , replace : Int
    }


type alias Input =
    { -- The cursor's line, up to the cursor.
      before : String
    , -- The names that can be written unqualified here: what the module defines and the
      -- local names in scope.
      localNames : List String
    , -- The record fields this could be (asked only after a dot that isn't a module's, or
      -- where a record's field name goes).
      fieldNames : () -> List String
    , moduleNames : List String
    , textOf : String -> Maybe String
    , -- The packages' modules (core's too), and what one exposes.
      packageModules : List String
    , packageNames : String -> Maybe (List String)
    }


maxItems : Int
maxItems =
    8


{-| What to offer for the name being typed before the cursor, best first (Tab picks the
first). After a record's dot (`model.`, `.`), and after the `{`, `|` or `,` of a record or
an update (`{ model | `), that is a record field. Nothing is offered in a comment or a
string, on a keyword (`in` is not the start of `init`), or for one letter of an
unqualified name that isn't a field.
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
        in
        if not (List.all startsUpper qualifier) then
            -- A record's field: `model.count`, `.count`, `(f x).count`.
            finish typed (fieldItems input prefix)

        else if List.isEmpty qualifier && Compiler.Lexer.Identifier.isReservedWord prefix then
            []

        else if List.isEmpty qualifier then
            let
                beforeWord : String
                beforeWord =
                    String.dropRight (String.length typed) input.before |> String.trimRight

                names : List Item
                names =
                    if String.length prefix < 2 || not (startsLetter prefix) then
                        []

                    else
                        List.map (\name -> { text = name, replace = String.length prefix }) input.localNames
                            ++ moduleItems (input.moduleNames ++ input.packageModules) typed
            in
            if not (startsLower prefix) then
                finish typed names

            else if (String.endsWith "|" beforeWord && not (String.endsWith "||" beforeWord)) || String.endsWith "{" beforeWord then
                -- A field of a record or an update: `{ count`, `{ model | count`.
                finish typed (fieldItems input prefix)

            else if String.endsWith "," beforeWord then
                -- A record's or an update's next field, or a list's or a tuple's next item.
                finish typed (fieldItems input prefix ++ names)

            else
                finish typed names

        else
            let
                qualified : String
                qualified =
                    String.join "." qualifier

                defined : List String
                defined =
                    case input.packageNames qualified of
                        Just names ->
                            names

                        Nothing ->
                            if List.member qualified input.moduleNames then
                                input.textOf qualified |> Maybe.map namesOf |> Maybe.withDefault []

                            else
                                []
            in
            finish
                typed
                (List.map (\name -> { text = name, replace = String.length prefix }) defined
                    ++ moduleItems (input.moduleNames ++ input.packageModules) typed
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


{-| The fields that `prefix` is the start of.
-}
fieldItems : Input -> String -> List Item
fieldItems input prefix =
    input.fieldNames ()
        |> List.filter (\name -> String.startsWith prefix name)
        |> List.map (\name -> { text = name, replace = String.length prefix })


{-| The modules (by their full names) that `typed` is the start of.
-}
moduleItems : List String -> String -> List Item
moduleItems moduleNames typed =
    moduleNames
        |> List.filter (\name -> String.startsWith typed name)
        |> List.map (\name -> { text = name, replace = String.length typed })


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


startsLower : String -> Bool
startsLower text =
    case String.uncons text of
        Just ( c, _ ) ->
            Char.isLower c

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
