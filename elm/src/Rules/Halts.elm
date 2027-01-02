module Rules.Halts exposing (Collected, rule)

{-| Reports functions that may call themselves for ever, which would lock up all of Elm OS.

Nobody can tell that for every function, so this one also reports some that do stop. Each call has
to get closer to an end in a way that can be seen:

    -- a part of a value, or a shorter list, string, Dict...
    sum list =
        case list of
            first :: rest ->
                first + sum rest

            [] ->
                0

    -- a number that gets closer to one it is compared with
    indexOf wanted index array =
        if index >= Array.length array then
            Nothing

        else if Array.get index array == Just wanted then
            Just index

        else
            indexOf wanted (index + 1) array

    -- or a number of steps left
    path stepsLeft from to =
        if stepsLeft <= 0 then
            Nothing

        else
            ... path (stepsLeft - 1) next to

A function whose comment starts with `SkipHaltCheck` isn't checked, nor are those in it.
A comment before a function in a `let` works too.

It doesn't see whether a function is slow, or whether other modules' functions stop, such as
`Bytes.Decode.loop`. Modules can't import each other in a circle, so only functions of
one module can call each other.

Rules.Halts.Walk finds the calls and what they are given, Rules.Halts.Term knows
what is smaller than what, and Rules.Halts.SizeChange puts the calls together.

-}

import Dict exposing (Dict)
import Rules.Ast
import Rules.Halts.SizeChange
import Rules.Halts.Term
import Rules.Halts.Walk
import Rules.Rule
import Set exposing (Set)


{-| What a declaration has of functions that call others of the module, or themselves. `unfinished`
is where it is, if it has too much code to look at, and `positive` whether it is a number that is 1 or
more.
-}
type alias Collected =
    { functions : List Rules.Halts.SizeChange.Function
    , calls : List Rules.Halts.SizeChange.Call
    , unfinished : Maybe Rules.Ast.Region
    , positive : Bool
    }


{-| `isChecked` is given a module's name. What isn't checked isn't looked at either, as it takes a
while.
-}
rule : (String -> Bool) -> Rules.Rule.Rule () Collected Rules.Ast.Region Rules.Ast.Typed
rule isChecked =
    { name = "Halts"
    , collectHeader = \_ -> ()
    , collectDeclaration =
        \moduleName declaration ->
            if isChecked moduleName then
                collect moduleName declaration

            else
                nothing
    , check =
        \modules ->
            let
                positive : Set String
                positive =
                    List.concatMap
                        (\( moduleName, { declarations } ) ->
                            List.filter (\( _, declaration ) -> declaration.positive) declarations
                                |> List.map (\( name, _ ) -> moduleName ++ "." ++ name)
                        )
                        modules
                        |> Set.fromList
            in
            List.concatMap
                (\( moduleName, { declarations } ) -> check (\name -> Set.member name positive) moduleName declarations)
                modules
    }


nothing : Collected
nothing =
    { functions = [], calls = [], unfinished = Nothing, positive = False }



-- CHECK


check :
    (String -> Bool)
    -> String
    -> List ( String, Collected )
    -> List (Rules.Rule.Found Rules.Ast.Region Rules.Ast.Typed)
check isPositive moduleName declarations =
    let
        found : String -> Rules.Rule.Error -> Rules.Rule.Found Rules.Ast.Region Rules.Ast.Typed
        found declaration error =
            { moduleName = moduleName, declaration = Just declaration, error = error, fix = Nothing }
    in
    List.filterMap
        (\( name, { unfinished } ) -> Maybe.map (\region -> found name (tooBig name region)) unfinished)
        declarations
        ++ (Rules.Halts.SizeChange.problems isPositive
                (List.concatMap (\( _, { functions } ) -> functions) declarations)
                (List.concatMap (\( _, { calls } ) -> calls) declarations)
                |> List.map (\problem -> found (declarationOf problem.from) (endless problem))
           )


{-| The top level function that one with this id is in.
-}
declarationOf : String -> String
declarationOf id =
    String.split "/" id |> List.head |> Maybe.withDefault id


tooBig : String -> Rules.Ast.Region -> Rules.Rule.Error
tooBig name region =
    { region = region
    , message = "`" ++ name ++ "` has too much code to tell whether it stops."
    , details = [ "Split it up, so that the functions that call themselves are on their own.", skipHint ]
    }


endless : Rules.Halts.SizeChange.Problem -> Rules.Rule.Error
endless problem =
    { region = problem.region
    , message =
        case problem.functions of
            [ only ] ->
                "`" ++ only ++ "` may call itself for ever."

            _ ->
                String.join ", " (List.map (\name -> "`" ++ name ++ "`") problem.functions)
                    ++ " may call each other for ever."
    , details =
        [ "Nothing in this call is sure to be closer to an end than before. Give it a part of a value it has, a shorter list or string, or a number that gets closer to one it is compared with first."
        , "If there is no such thing, give it the steps it has left as an `Int`: it stops at 0 or less, and each call gives 1 less."
        , skipHint
        ]
    }


skipHint : String
skipHint =
    "If it always stops, but for a reason that can't be seen here, start its comment with `SkipHaltCheck` and say why."



-- COLLECT


collect : String -> Rules.Ast.Declaration Rules.Ast.Region Rules.Ast.Typed -> Collected
collect moduleName declaration =
    case declaration of
        Rules.Ast.ValueDeclaration { docs, definition } ->
            let
                walked : Rules.Halts.Walk.Walked
                walked =
                    Rules.Halts.Walk.walk
                        moduleName
                        (Maybe.map Rules.Halts.Walk.isSkipped docs |> Maybe.withDefault False)
                        definition

                functions : Dict Int Rules.Halts.Walk.Function
                functions =
                    List.filter (\function -> not (isSkipped function walked.functions)) walked.functions
                        |> List.map (\function -> ( function.number, function ))
                        |> Dict.fromList

                calls : List Rules.Halts.Walk.Call
                calls =
                    List.filterMap
                        (\call ->
                            let
                                to : Rules.Halts.Walk.Target
                                to =
                                    if call.to == Rules.Halts.Walk.TopLevel definition.name then
                                        Rules.Halts.Walk.Here 0

                                    else
                                        call.to
                            in
                            if Dict.member call.from functions && isCallable to functions then
                                Just { call | to = to }

                            else
                                Nothing
                        )
                        walked.calls
            in
            if List.isEmpty calls && walked.finished then
                { nothing | positive = Maybe.withDefault 0 walked.number >= 1 }

            else
                { functions = List.map (toFunction definition.name) (Dict.values functions)
                , calls = toCalls definition.name functions calls
                , unfinished =
                    if walked.finished then
                        Nothing

                    else
                        Just definition.region
                , positive = Maybe.withDefault 0 walked.number >= 1
                }

        Rules.Ast.CustomTypeDeclaration _ ->
            nothing

        Rules.Ast.AliasDeclaration _ ->
            nothing

        Rules.Ast.PortDeclaration _ ->
            nothing

        Rules.Ast.UnparsedDeclaration _ ->
            nothing


isSkipped : Rules.Halts.Walk.Function -> List Rules.Halts.Walk.Function -> Bool
isSkipped function all =
    function.skipped
        || List.any (\other -> other.skipped && List.any (\around -> around.number == other.number) function.inside) all


isCallable : Rules.Halts.Walk.Target -> Dict Int Rules.Halts.Walk.Function -> Bool
isCallable target functions =
    case target of
        Rules.Halts.Walk.Here number ->
            Dict.member number functions

        Rules.Halts.Walk.TopLevel _ ->
            True


{-| `declaration` is the name of the top level function.
-}
idOf : String -> Int -> String
idOf declaration number =
    if number == 0 then
        declaration

    else
        declaration ++ "/" ++ String.fromInt number


toFunction : String -> Rules.Halts.Walk.Function -> Rules.Halts.SizeChange.Function
toFunction declaration function =
    { id = idOf declaration function.number
    , name = function.name
    , region = function.region
    , inside =
        List.map
            (\around -> { id = idOf declaration around.number, arguments = around.arguments })
            function.inside
    }


toCalls : String -> Dict Int Rules.Halts.Walk.Function -> List Rules.Halts.Walk.Call -> List Rules.Halts.SizeChange.Call
toCalls declaration functions calls =
    let
        limitsOf : Dict Int (List Rules.Halts.Term.Linear)
        limitsOf =
            Dict.map (\_ function -> limits function calls) functions
    in
    List.map
        (\call ->
            let
                inLimits : List Rules.Halts.SizeChange.Change
                inLimits =
                    if call.to == Rules.Halts.Walk.Here call.from then
                        Dict.get call.from limitsOf
                            |> Maybe.withDefault []
                            |> List.indexedMap (limitChanges (idOf declaration call.from) call)
                            |> List.concat

                    else
                        []

                to : String
                to =
                    case call.to of
                        Rules.Halts.Walk.Here number ->
                            idOf declaration number

                        Rules.Halts.Walk.TopLevel name ->
                            name
            in
            { from = idOf declaration call.from
            , to = to
            , region = call.region
            , changes =
                List.indexedMap
                    (\index argument ->
                        changes call.facts (toPath declaration) (to ++ "$" ++ String.fromInt index) argument
                    )
                    call.arguments
                    |> List.concat
                    |> (\found -> found ++ inLimits)
            }
        )
        calls
        |> List.foldl
            (\call (( done, found ) as before) ->
                let
                    key : ( String, String )
                    key =
                        ( call.from, call.to )
                in
                -- The same call again adds nothing.
                if List.member call.changes (Dict.get key done |> Maybe.withDefault []) then
                    before

                else
                    ( Dict.update key (\others -> Just (call.changes :: Maybe.withDefault [] others)) done
                    , call :: found
                    )
            )
            ( Dict.empty, [] )
        |> Tuple.second
        |> List.reverse


{-| The path (as in Rules.Halts.SizeChange) of an argument, or a part of one.
-}
toPath : String -> Rules.Halts.Term.Term -> Maybe String
toPath declaration term =
    Rules.Halts.Term.rootPath term
        |> Maybe.andThen
            (\( variable, parts ) ->
                case String.split "$" variable |> List.map String.toInt of
                    [ Just number, Just index ] ->
                        Just
                            (idOf declaration number
                                ++ "$"
                                ++ String.fromInt index
                                ++ String.concat (List.map (\part -> "." ++ partName part) parts)
                            )

                    _ ->
                        Nothing
            )


partName : Rules.Halts.Term.Part -> String
partName part =
    case part of
        Rules.Halts.Term.Field name ->
            name

        Rules.Halts.Term.Item index ->
            String.fromInt index

        -- `rootPath` gives only those above.
        Rules.Halts.Term.Argument name _ ->
            name

        Rules.Halts.Term.First ->
            "first"

        Rules.Halts.Term.Rest ->
            "rest"


{-| How what a function is given, or a part of that (at the path `to`), compares with what the
one that calls it has.
-}
changes :
    Rules.Halts.Term.Facts
    -> (Rules.Halts.Term.Term -> Maybe String)
    -> String
    -> Rules.Halts.Term.Term
    -> List Rules.Halts.SizeChange.Change
changes facts pathOf to value =
    changesIn maxDepth facts pathOf to value


{-| How far into records and tuples to look.
-}
maxDepth : Int
maxDepth =
    4


changesIn :
    Int
    -> Rules.Halts.Term.Facts
    -> (Rules.Halts.Term.Term -> Maybe String)
    -> String
    -> Rules.Halts.Term.Term
    -> List Rules.Halts.SizeChange.Change
changesIn stepsLeft facts pathOf to value =
    let
        -- For everything `value` is made from.
        fromParts :
            (String -> Rules.Halts.Term.Term -> List Rules.Halts.SizeChange.Change)
            -> List Rules.Halts.SizeChange.Change
        fromParts changesFrom =
            Rules.Halts.Term.paths value
                |> List.concatMap
                    (\part -> Maybe.map (\from -> changesFrom from part) (pathOf part) |> Maybe.withDefault [])

        inLevels : List Rules.Halts.SizeChange.Change
        inLevels =
            fromParts (\from part -> fewerLevels { from = from, to = to } part value)
    in
    case pathOf value of
        Just from ->
            -- A field has at most the levels of the record it is in.
            Rules.Halts.SizeChange.Same from to []
                :: List.map
                    (\whole ->
                        Rules.Halts.SizeChange.Smaller
                            Rules.Halts.SizeChange.Levels
                            { from = whole, to = to, strictly = False, ifPositive = [] }
                    )
                    (pathsAround from)

        Nothing ->
            if stepsLeft <= 0 then
                inLevels

            else
                case Rules.Halts.Term.known value of
                    Rules.Halts.Term.KnownRecord updated fields ->
                        inLevels
                            ++ (case Maybe.andThen pathOf updated of
                                    Just from ->
                                        [ Rules.Halts.SizeChange.Same from to (List.map Tuple.first fields) ]

                                    Nothing ->
                                        []
                               )
                            ++ List.concatMap
                                (\( name, field ) -> changesIn (stepsLeft - 1) facts pathOf (to ++ "." ++ name) field)
                                fields

                    Rules.Halts.Term.KnownTuple parts ->
                        inLevels
                            ++ List.concat
                                (List.indexedMap
                                    (\index part ->
                                        changesIn (stepsLeft - 1) facts pathOf (to ++ "." ++ String.fromInt index) part
                                    )
                                    parts
                                )

                    _ ->
                        inLevels ++ fromParts (\from part -> smaller facts { from = from, to = to } part value)


{-| "go$0.rest" and "go$0" for "go$0.rest.1".
-}
pathsAround : String -> List String
pathsAround path =
    case String.split "." path of
        first :: others ->
            List.foldl (\part ( whole, found ) -> ( whole ++ "." ++ part, whole :: found )) ( first, [] ) others
                |> Tuple.second

        [] ->
            []


fewerLevels :
    { from : String, to : String }
    -> Rules.Halts.Term.Term
    -> Rules.Halts.Term.Term
    -> List Rules.Halts.SizeChange.Change
fewerLevels { from, to } before value =
    case Rules.Halts.Term.levelsBelow before value of
        Just levels ->
            if levels >= 0 then
                [ Rules.Halts.SizeChange.Smaller
                    Rules.Halts.SizeChange.Levels
                    { from = from, to = to, strictly = levels >= 1, ifPositive = [] }
                ]

            else
                []

        Nothing ->
            []


smaller :
    Rules.Halts.Term.Facts
    -> { from : String, to : String }
    -> Rules.Halts.Term.Term
    -> Rules.Halts.Term.Term
    -> List Rules.Halts.SizeChange.Change
smaller facts { from, to } before value =
    let
        counted :
            Rules.Halts.SizeChange.Kind
            -> (Rules.Halts.Term.Term -> Rules.Halts.Term.Linear)
            -> List Rules.Halts.SizeChange.Change
        counted kind count =
            comparison facts (count before) (count value)
                |> List.map
                    (\{ strictly, ifPositive } ->
                        Rules.Halts.SizeChange.Smaller
                            kind
                            { from = from, to = to, strictly = strictly, ifPositive = ifPositive }
                    )
    in
    counted Rules.Halts.SizeChange.Length Rules.Halts.Term.collectionLength
        ++ counted Rules.Halts.SizeChange.Number Rules.Halts.Term.linear


{-| Whether a number gets smaller, or at least not bigger. If it doesn't, it may if some top level
numbers are 1 or more: a loop often takes steps of a size that has a name.
-}
comparison :
    Rules.Halts.Term.Facts
    -> Rules.Halts.Term.Linear
    -> Rules.Halts.Term.Linear
    -> List { strictly : Bool, ifPositive : List String }
comparison facts before after =
    let
        values : Set String
        values =
            Set.empty |> Rules.Halts.Term.topLevelNumbers before |> Rules.Halts.Term.topLevelNumbers after

        withThese : Rules.Halts.Term.Facts -> Maybe Bool
        withThese known =
            if Rules.Halts.Term.provesSmaller known before after then
                Just True

            else if
                List.all
                    (\option -> Rules.Halts.Term.prove known (Rules.Halts.Term.minus option before))
                    (Rules.Halts.Term.alternatives 4 after)
            then
                Just False

            else
                Nothing

        always : Maybe Bool
        always =
            withThese facts

        ifPositive : Maybe Bool
        ifPositive =
            if Set.isEmpty values || always == Just True then
                Nothing

            else
                withThese (Rules.Halts.Term.withPositive values facts)
    in
    List.filterMap identity
        [ Maybe.map (\strictly -> { strictly = strictly, ifPositive = [] }) always
        , if ifPositive == always then
            Nothing

          else
            Maybe.map (\strictly -> { strictly = strictly, ifPositive = Set.toList values }) ifPositive
        ]


{-| The numbers that are known to be 1 or more where a function calls itself, and that are made of
its arguments: `last - index` if that is in an `if index < last`.
-}
limits : Rules.Halts.Walk.Function -> List Rules.Halts.Walk.Call -> List Rules.Halts.Term.Linear
limits function calls =
    let
        own : Set String
        own =
            List.range 0 (function.arguments - 1)
                |> List.map (\index -> String.fromInt function.number ++ "$" ++ String.fromInt index)
                |> Set.fromList
    in
    List.filter (\call -> call.from == function.number && call.to == Rules.Halts.Walk.Here function.number) calls
        |> List.concatMap (\call -> call.facts.atLeastZero)
        |> List.filter
            (\sum ->
                let
                    { names, newest } =
                        Rules.Halts.Term.linearNames sum
                in
                not (Set.isEmpty (Set.intersect own names)) && newest < max 1 function.number
            )
        |> List.map (Rules.Halts.Term.plusConstant 1)
        |> List.map (\sum -> ( Rules.Halts.Term.linearName sum, sum ))
        |> Dict.fromList
        |> Dict.values
        |> List.take maxLimits


maxLimits : Int
maxLimits =
    20


limitChanges : String -> Rules.Halts.Walk.Call -> Int -> Rules.Halts.Term.Linear -> List Rules.Halts.SizeChange.Change
limitChanges id call index limit =
    let
        values : Dict String Rules.Halts.Term.Term
        values =
            List.indexedMap
                (\argument value -> ( String.fromInt call.from ++ "$" ++ String.fromInt argument, value ))
                call.arguments
                |> Dict.fromList

        path : String
        path =
            id ++ "!" ++ String.fromInt index
    in
    comparison call.facts limit (Rules.Halts.Term.substituteLinear values limit)
        |> List.map
            (\{ strictly, ifPositive } ->
                Rules.Halts.SizeChange.Smaller
                    Rules.Halts.SizeChange.Limit
                    { from = path, to = path, strictly = strictly, ifPositive = ifPositive }
            )
