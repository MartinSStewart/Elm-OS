module Code.Suggest exposing (Input, Item, namesOf, suggest)

{-| Autocomplete for the Code app: what could be typed where the cursor is. Module names
(modules are written in full: `Json.Encode.string`), what a module defines (after
`Module.`), a name of the open module or a local name in scope there (typed without a
qualifier, given as `localNames`), or a record's field.

The search is a loose one: letters can be in the wrong case (`youtube` finds `YouTube`),
parts of a module's name can be left out (`Youtube.SearchInput` finds
`YouTube.Types.SearchInput`), a name can be typed by the starts of its words (`sI` finds
`searchInput`) or some of its letters, and one letter can be wrong, missing or swapped.
What matches closest comes first (`matchCost`).

A name typed without a module doesn't look inside other modules: that would mean reading
all of them after every key. With a module (or part of one) only the modules that match
it are read.

Another module's names are found by looking at its lines for what starts at the left edge
(`name :`, `type Name`, `type alias Name`, `port name :`, and the `= Constructor` and
`| Constructor` lines of a custom type), so a long module costs next to nothing. Of those,
the ones its `module` line exposes are offered.

-}

import CodeEditor.Header
import Compiler.Lexer.Identifier
import ElmSyntax
import Set exposing (Set)


{-| A suggestion: the text that replaces the `replace` characters before the cursor.
-}
type alias Item =
    { text : String
    , replace : Int
    }


type alias Input =
    { -- The cursor's line, up to the cursor.
      before : String
    , -- What that line starts inside of (a comment or a string that goes over lines).
      state : ElmSyntax.State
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


{-| A name that matches what was typed. `cost` is how far from it (0 for the same), and
`plain` whether what was typed is just the start of it.
-}
type alias Candidate =
    { text : String
    , replace : Int
    , cost : Int
    , kind : Kind
    , plain : Bool
    }


{-| A local name or a record's field, something a module defines, or a module. Of two that
match as well, the earlier comes first.
-}
type Kind
    = LocalName
    | ModuleValue
    | ModuleName


maxItems : Int
maxItems =
    8


{-| No more modules than this are read for their names, the ones whose names match best.
-}
maxModulesRead : Int
maxModulesRead =
    24


{-| What to offer for the name being typed before the cursor, best first (Tab picks the
first). After a record's dot (`model.`, `.`), and after the `{`, `|` or `,` of a record or
an update (`{ model | `), that is a record field. Nothing is offered in a comment or a
string, for a number, on a keyword (`in` is not the start of `init`), or for one letter of
an unqualified name that isn't a field.
-}
suggest : Input -> List Item
suggest input =
    let
        typed : String
        typed =
            typedWord input.before
    in
    if
        typed
            == ""
            || startsDigit typed
            || not (String.endsWith typed (ElmSyntax.codeOnly input.state input.before))
    then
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
        best typed prefix (candidates input typed qualifier prefix)


candidates : Input -> String -> List String -> String -> List Candidate
candidates input typed qualifier prefix =
    if List.isEmpty qualifier then
        unqualified input typed prefix

    else if qualifier == [ "" ] then
        -- A field's function: `.count`.
        fieldCandidates input prefix

    else if List.member "" qualifier then
        -- `..`, or the dot of `(f x).`.
        []

    else if List.all startsUpper qualifier then
        qualifiedValues input (modulesLike input qualifier) typed prefix
            ++ moduleCandidates input typed

    else if startsUpper prefix then
        -- No record field starts with a capital letter, so a module typed in lower case.
        qualifiedValues input (modulesLike input qualifier) typed prefix
            ++ moduleCandidates input typed

    else
        -- A record's field: `model.count`. Or a module in the wrong case: `list.map`.
        fieldCandidates input prefix
            ++ qualifiedValues input (List.filter (hasParts qualifier) (modulesLike input qualifier)) typed prefix


unqualified : Input -> String -> String -> List Candidate
unqualified input typed prefix =
    if Compiler.Lexer.Identifier.isReservedWord prefix then
        []

    else
        let
            beforeWord : String
            beforeWord =
                String.dropRight (String.length typed) input.before |> String.trimRight

            names : () -> List Candidate
            names () =
                if String.length prefix < 2 || not (startsLetter prefix) then
                    []

                else
                    List.filterMap (named LocalName prefix) input.localNames
                        ++ moduleCandidates input typed
        in
        if not (startsLower prefix) then
            names ()

        else if
            (String.endsWith "|" beforeWord && not (String.endsWith "||" beforeWord))
                || String.endsWith "{" beforeWord
        then
            -- A field of a record or an update: `{ count`, `{ model | count`.
            fieldCandidates input prefix

        else if String.endsWith "," beforeWord then
            -- A record's or an update's next field, or a list's or a tuple's next item.
            fieldCandidates input prefix ++ names ()

        else
            names ()


{-| The closest of the candidates, once each. A name that is already typed isn't offered,
and then only the longer names that start with it are.
-}
best : String -> String -> List Candidate -> List Item
best typed prefix found =
    let
        others : List Candidate
        others =
            List.filter (\candidate -> candidate.text /= String.right candidate.replace typed) found

        alreadyTyped : Bool
        alreadyTyped =
            List.length others /= List.length found
    in
    (if alreadyTyped then
        List.filter .plain others

     else
        others
    )
        |> List.sortBy
            (\candidate ->
                ( candidate.cost
                , kindOrder candidate.kind
                , ( if prefix == "" then
                        0

                    else
                        String.length candidate.text
                  , candidate.text
                  )
                )
            )
        |> List.foldl
            (\candidate ( seen, items ) ->
                if Set.member ( candidate.text, candidate.replace ) seen then
                    ( seen, items )

                else
                    ( Set.insert ( candidate.text, candidate.replace ) seen
                    , { text = candidate.text, replace = candidate.replace } :: items
                    )
            )
            ( Set.empty, [] )
        |> Tuple.second
        |> List.reverse
        |> List.take maxItems


kindOrder : Kind -> Int
kindOrder kind =
    case kind of
        LocalName ->
            0

        ModuleValue ->
            1

        ModuleName ->
            2


{-| A name of the module or a field, if it matches the `prefix` typed, which it replaces.
-}
named : Kind -> String -> String -> Maybe Candidate
named kind prefix name =
    Maybe.map
        (\cost ->
            { text = name
            , replace = String.length prefix
            , cost = cost
            , kind = kind
            , plain = String.startsWith prefix name
            }
        )
        (matchCost prefix name)


fieldCandidates : Input -> String -> List Candidate
fieldCandidates input prefix =
    List.filterMap (named LocalName prefix) (input.fieldNames ())


{-| The modules whose name has the parts of `qualifier` in it, in order, the closest
first, each with its cost.
-}
modulesLike : Input -> List String -> List ( Int, String )
modulesLike input qualifier =
    List.filterMap
        (\module_ ->
            Maybe.map
                (\cost -> ( cost, module_ ))
                (pathCost 2 qualifier (String.split "." module_))
        )
        (input.moduleNames ++ input.packageModules)
        |> List.sort
        |> List.take maxModulesRead


{-| Whether the module's name has each part of `qualifier` as it is, but for the case of
the letters, in order.
-}
hasParts : List String -> ( Int, String ) -> Bool
hasParts qualifier ( _, module_ ) =
    allIn (List.map String.toLower qualifier) (String.split "." (String.toLower module_))


allIn : List String -> List String -> Bool
allIn wanted parts =
    case wanted of
        [] ->
            True

        first :: others ->
            case parts of
                part :: rest ->
                    if part == first then
                        allIn others rest

                    else
                        allIn wanted rest

                [] ->
                    False


{-| What the modules (each with how well it matches the qualifier typed) expose that
matches the `prefix` typed after it. A suggestion from the module that was typed replaces
only the name, and any other replaces the module too.
-}
qualifiedValues : Input -> List ( Int, String ) -> String -> String -> List Candidate
qualifiedValues input modules typed prefix =
    let
        typedQualifier : String
        typedQualifier =
            String.dropRight (String.length prefix) typed

        -- Right after a dot every name matches, so only the closest modules' are offered.
        wanted : List ( Int, String )
        wanted =
            if prefix == "" then
                List.filter (\( cost, _ ) -> Just cost == Maybe.map Tuple.first (List.head modules)) modules

            else
                modules
    in
    List.concatMap
        (\( moduleCost, module_ ) ->
            let
                names : List String
                names =
                    case input.packageNames module_ of
                        Just exposed ->
                            exposed

                        Nothing ->
                            input.textOf module_ |> Maybe.map exposedNamesOf |> Maybe.withDefault []

                asTyped : Bool
                asTyped =
                    module_ ++ "." == typedQualifier
            in
            List.filterMap
                (\name ->
                    Maybe.map
                        (\cost ->
                            { text =
                                if asTyped then
                                    name

                                else
                                    module_ ++ "." ++ name
                            , replace =
                                if asTyped then
                                    String.length prefix

                                else
                                    String.length typed
                            , cost = cost + moduleCost
                            , kind = ModuleValue
                            , plain = String.startsWith typed (module_ ++ "." ++ name)
                            }
                        )
                        (matchCost prefix name)
                )
                names
        )
        wanted


{-| The modules (by their full names) that match `typed`.
-}
moduleCandidates : Input -> String -> List Candidate
moduleCandidates input typed =
    let
        parts : List String
        parts =
            String.split "." typed
    in
    List.filterMap
        (\module_ ->
            Maybe.map
                (\cost ->
                    { text = module_
                    , replace = String.length typed
                    , cost = cost
                    , kind = ModuleName
                    , plain = String.startsWith typed module_
                    }
                )
                (pathCost 1 parts (String.split "." module_))
        )
        (input.moduleNames ++ input.packageModules)


{-| The cost of matching each of the `typed` parts with one of a module name's
`segments`, in order, the cheapest way. A segment skipped costs 2, and each one after the
last that matched costs `leftOver`.
-}
pathCost : Int -> List String -> List String -> Maybe Int
pathCost leftOver typed segments =
    case typed of
        [] ->
            Just (leftOver * List.length segments)

        part :: otherParts ->
            case segments of
                segment :: rest ->
                    let
                        here : Maybe Int
                        here =
                            matchCost part segment
                                |> Maybe.andThen
                                    (\cost -> Maybe.map ((+) cost) (pathCost leftOver otherParts rest))

                        later : Maybe Int
                        later =
                            Maybe.map ((+) 2) (pathCost leftOver typed rest)
                    in
                    cheapest here later

                [] ->
                    Nothing


cheapest : Maybe Int -> Maybe Int -> Maybe Int
cheapest a b =
    case a of
        Just costA ->
            case b of
                Just costB ->
                    Just (min costA costB)

                Nothing ->
                    a

        Nothing ->
            b


{-| How far `name` is from what was typed for it: 0 if it is the same, more the looser
they match, `Nothing` if they don't. The loose ways need more letters typed, or every name
would match. Typing a lower case letter for a capital first letter (or the other way
around) counts for more, as it is then another kind of name.
-}
matchCost : String -> String -> Maybe Int
matchCost typed name =
    if typed == "" || typed == name then
        Just 0

    else
        Maybe.map
            (\cost ->
                if startsUpper typed == startsUpper name then
                    cost

                else
                    cost + 2
            )
            (looseCost typed name)


looseCost : String -> String -> Maybe Int
looseCost typed name =
    let
        lowerTyped : String
        lowerTyped =
            String.toLower typed

        lowerName : String
        lowerName =
            String.toLower name

        length : Int
        length =
            String.length typed
    in
    if lowerTyped == lowerName then
        Just 1

    else if String.startsWith typed name then
        Just 2

    else if String.startsWith lowerTyped lowerName then
        Just 3

    else if length < 2 then
        Nothing

    else if byWords (String.toList lowerTyped) False (letters name) then
        Just 5

    else if length < 3 then
        Nothing

    else if String.contains lowerTyped lowerName then
        Just 7

    else if fromWordStart (String.toList lowerTyped) (letters name) then
        Just 8

    else if
        length
            >= 4
            && String.left 1 lowerTyped
            == String.left 1 lowerName
            && oneTypo (String.toList lowerTyped) (String.toList lowerName)
    then
        Just 9

    else
        Nothing


{-| A name's characters in lower case, each with whether a word of it starts there: at the
start, after `_` and at a capital letter after a small one.
-}
letters : String -> List ( Char, Bool )
letters name =
    String.foldl
        (\c ( previous, done ) ->
            ( c
            , ( Char.toLower c
              , previous == '_' || (Char.isUpper c && not (Char.isUpper previous))
              )
                :: done
            )
        )
        ( '_', [] )
        name
        |> Tuple.second
        |> List.reverse


{-| Whether the typed characters each follow the one before or start a later word (`sinp`
for `searchInput`). `following` is whether the one before matched right here.
-}
byWords : List Char -> Bool -> List ( Char, Bool ) -> Bool
byWords typed following chars =
    case typed of
        [] ->
            True

        t :: otherTyped ->
            case chars of
                ( c, startsWord ) :: rest ->
                    if c == t && (following || startsWord) then
                        byWords otherTyped True rest

                    else
                        byWords typed False rest

                [] ->
                    False


{-| Whether the typed characters are in the name in order, the first one at the start of a
word.
-}
fromWordStart : List Char -> List ( Char, Bool ) -> Bool
fromWordStart typed chars =
    case typed of
        [] ->
            True

        first :: otherTyped ->
            case chars of
                ( c, startsWord ) :: rest ->
                    if c == first && startsWord then
                        inOrder otherTyped (List.map Tuple.first rest)

                    else
                        fromWordStart typed rest

                [] ->
                    False


inOrder : List Char -> List Char -> Bool
inOrder typed chars =
    case typed of
        [] ->
            True

        t :: otherTyped ->
            case chars of
                c :: rest ->
                    if c == t then
                        inOrder otherTyped rest

                    else
                        inOrder typed rest

                [] ->
                    False


{-| Whether `typed` is the start of `name` but for one character wrong, extra or missing,
or two swapped.
-}
oneTypo : List Char -> List Char -> Bool
oneTypo typed name =
    case typed of
        [] ->
            True

        t :: otherTyped ->
            case name of
                c :: rest ->
                    if c == t then
                        oneTypo otherTyped rest

                    else
                        startsAs otherTyped rest
                            || startsAs otherTyped name
                            || startsAs typed rest
                            || swapped t otherTyped c rest

                [] ->
                    List.isEmpty otherTyped


swapped : Char -> List Char -> Char -> List Char -> Bool
swapped typedFirst typedRest nameFirst nameRest =
    case typedRest of
        typedSecond :: otherTyped ->
            case nameRest of
                nameSecond :: otherName ->
                    typedSecond == nameFirst && nameSecond == typedFirst && startsAs otherTyped otherName

                [] ->
                    False

        [] ->
            False


startsAs : List Char -> List Char -> Bool
startsAs start chars =
    String.startsWith (String.fromList start) (String.fromList chars)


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


startsDigit : String -> Bool
startsDigit text =
    case String.uncons text of
        Just ( c, _ ) ->
            Char.isDigit c

        Nothing ->
            False


{-| What a module's text defines at its top level: functions and ports with a type
annotation, types, type aliases and constructors.
-}
namesOf : String -> List String
namesOf text =
    List.map .name (definitionsOf (String.split "\n" text))


{-| What `namesOf` finds, of what the module exposes.
-}
exposedNamesOf : String -> List String
exposedNamesOf text =
    let
        lines : List String
        lines =
            String.split "\n" text
    in
    case CodeEditor.Header.exposing_ (\n -> List.head (List.drop n lines)) of
        CodeEditor.Header.ExposingAll ->
            List.map .name (definitionsOf lines)

        CodeEditor.Header.ExposingNames exposed ->
            let
                names : Set String
                names =
                    Set.fromList (List.map Tuple.first exposed)

                withVariants : Set String
                withVariants =
                    Set.fromList (List.map Tuple.first (List.filter Tuple.second exposed))
            in
            definitionsOf lines
                |> List.filter
                    (\definition ->
                        case definition.variantOf of
                            Just typeName ->
                                Set.member typeName withVariants

                            Nothing ->
                                Set.member definition.name names
                    )
                |> List.map .name


{-| A top level name, and for a constructor the type it is one of.
-}
type alias Definition =
    { name : String
    , variantOf : Maybe String
    }


definitionsOf : List String -> List Definition
definitionsOf lines =
    List.foldl
        (\line ( inType, found ) ->
            if String.startsWith "    = " line || String.startsWith "    | " line then
                case wordOf (String.dropLeft 6 line) of
                    Just name ->
                        if startsUpper name then
                            ( inType, { name = name, variantOf = inType } :: found )

                        else
                            ( inType, found )

                    Nothing ->
                        ( inType, found )

            else if String.startsWith " " line || line == "" then
                ( inType, found )

            else if String.startsWith "type alias " line then
                ( Nothing, addName (wordOf (String.dropLeft 11 line)) found )

            else if String.startsWith "type " line then
                let
                    typeName : Maybe String
                    typeName =
                        wordOf (String.dropLeft 5 line)
                in
                ( typeName, addName typeName found )

            else if String.startsWith "port module " line || String.startsWith "module " line then
                ( Nothing, found )

            else if String.startsWith "port " line then
                ( Nothing, addName (annotated (String.dropLeft 5 line)) found )

            else
                ( Nothing, addName (annotated line) found )
        )
        ( Nothing, [] )
        lines
        |> Tuple.second
        |> List.reverse


addName : Maybe String -> List Definition -> List Definition
addName maybeName found =
    case maybeName of
        Just name ->
            { name = name, variantOf = Nothing } :: found

        Nothing ->
            found


{-| `name : Type`, with the name starting with a lowercase letter.
-}
annotated : String -> Maybe String
annotated line =
    case wordOf line of
        Just name ->
            if String.startsWith " :" (String.dropLeft (String.length name) line) && startsLower name then
                Just name

            else
                Nothing

        Nothing ->
            Nothing


wordOf : String -> Maybe String
wordOf text =
    let
        chars : List Char
        chars =
            String.toList text
    in
    case String.fromList (List.take (nameLength chars 0) chars) of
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
