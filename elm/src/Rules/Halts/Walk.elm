module Rules.Halts.Walk exposing (Call, Definition, Function, Target(..), Walked, isSkipped, walk)

{-| Goes through a function as if it were called with arguments nothing is known about, once for
each way it can go, and notes each call it makes that could lead back to it: what it is
given, and what has to hold for the code to get there.

Functions in a `let` that don't call themselves, and lambdas, are gone through where they are
called. A function that is given to one of another module is taken to be called with parts of that
one's other arguments, as far as its type says so: `List.map` can't get an element from anywhere
but its list. One that is stored in something is taken to be called with anything.

-}

import Compiler.IR.Source
import Data.Graph
import Dict exposing (Dict)
import Rules.Ast
import Rules.Halts.Term
import Set exposing (Set)


{-| The function walked, which has number 0, or one in it that can call itself. The variable for
its first argument is `String.fromInt number ++ "$0"`. `inside` has the functions around it.
-}
type alias Function =
    { number : Int
    , name : String
    , region : Rules.Ast.Region
    , skipped : Bool
    , arguments : Int
    , inside : List { number : Int, arguments : Int }
    }


type alias Call =
    { from : Int
    , to : Target
    , region : Rules.Ast.Region
    , arguments : List Rules.Halts.Term.Term
    , facts : Rules.Halts.Term.Facts
    }


type Target
    = Here Int
      -- A top level function of the module.
    | TopLevel String


{-| `finished` is whether it all could be looked at.
-}
type alias Walked =
    { functions : List Function
    , calls : List Call
    , finished : Bool

    -- The number it is, if it is one and has no arguments.
    , number : Maybe Int
    }


type alias Expr =
    Rules.Ast.Expr Rules.Ast.Region Rules.Ast.Typed


type alias Pattern =
    Rules.Ast.Pattern Rules.Ast.Region Rules.Ast.Typed


type alias Definition =
    Rules.Ast.Definition Rules.Ast.Region Rules.Ast.Typed


type alias LetDefinition =
    Rules.Ast.LetDefinition Rules.Ast.Region Rules.Ast.Typed


type Value
    = Plain Rules.Halts.Term.Term
      -- One that takes so many arguments, at least 1, and what it does when it has them.
    | FunctionValue Int (Context -> List Value -> State -> ( Value, State ))


{-| Where the code is that is looked at: the function it is in, and what holds there.
-}
type alias Context =
    { moduleName : String
    , function : Function
    , facts : Rules.Halts.Term.Facts
    }


type alias State =
    { calls : List Call
    , waiting : List Waiting
    , found : List Function
    , nextNumber : Int
    , stepsLeft : Int
    , number : Maybe Int
    }


{-| A function to look at: its code, with the names it can use.
-}
type alias Waiting =
    { function : Function
    , definition : Definition
    , names : Names
    , facts : Rules.Halts.Term.Facts
    }


type alias Names =
    Dict String Named


type Named
    = Given Value
      -- One of the functions in a `let` that can call themselves.
    | Recursive Function


{-| How many expressions to look at in a top level function, counting one again for each call of
the function it is in.
-}
maxSteps : Int
maxSteps =
    200000


walk : String -> Bool -> Definition -> Walked
walk moduleName skipped definition =
    let
        function : Function
        function =
            { number = 0
            , name = definition.name
            , region = definition.region
            , skipped = skipped
            , arguments = List.length definition.arguments
            , inside = []
            }

        state : State
        state =
            { calls = []
            , waiting = []
            , found = [ function ]
            , nextNumber = 1
            , stepsLeft = maxSteps
            , number = Nothing
            }
    in
    if skipped then
        { functions = [ function ], calls = [], finished = True, number = Nothing }

    else
        walkWaiting maxSteps
            moduleName
            { state
                | waiting =
                    [ { function = function
                      , definition = definition
                      , names = Dict.empty
                      , facts = Rules.Halts.Term.noFacts
                      }
                    ]
            }


walkWaiting : Int -> String -> State -> Walked
walkWaiting stepsLeft moduleName state =
    case state.waiting of
        next :: rest ->
            if stepsLeft <= 0 then
                { functions = List.reverse state.found
                , calls = List.reverse state.calls
                , finished = False
                , number = state.number
                }

            else
                walkWaiting (stepsLeft - 1) moduleName (walkFunction moduleName next { state | waiting = rest })

        [] ->
            { functions = List.reverse state.found
            , calls = List.reverse state.calls
            , finished = state.stepsLeft > 0
            , number = state.number
            }


walkFunction : String -> Waiting -> State -> State
walkFunction moduleName { function, definition, names, facts } state =
    let
        arguments : List Value
        arguments =
            List.range 0 (function.arguments - 1)
                |> List.map
                    (\index ->
                        Plain
                            (Rules.Halts.Term.variable (String.fromInt function.number ++ "$" ++ String.fromInt index))
                    )

        ( bound, known ) =
            bindAll definition.arguments arguments ( names, facts )

        context : Context
        context =
            { moduleName = moduleName, function = function, facts = known }

        ( result, after ) =
            expr bound definition.body context state
    in
    case ( function.number, function.arguments, result ) of
        ( 0, 0, Plain term ) ->
            { after | number = Rules.Halts.Term.wholeNumber term }

        _ ->
            toTerm context result after |> Tuple.second



-- VALUES


{-| Something nothing is known about.
-}
newUnknown : State -> ( Rules.Halts.Term.Term, State )
newUnknown state =
    ( Rules.Halts.Term.unknown state.nextNumber, { state | nextNumber = state.nextNumber + 1 } )


unknownValue : a -> State -> ( Value, State )
unknownValue _ state =
    newUnknown state |> Tuple.mapFirst Plain


{-| `walkOne` for each, the first first.
-}
each : (a -> State -> ( b, State )) -> List a -> State -> ( List b, State )
each walkOne list state =
    List.foldl
        (\item ( done, soFar ) -> walkOne item soFar |> Tuple.mapFirst (\result -> result :: done))
        ( [], state )
        list
        |> Tuple.mapFirst List.reverse


{-| A value that goes somewhere it can't be followed. A function there may be called with anything.
-}
toTerm : Context -> Value -> State -> ( Rules.Halts.Term.Term, State )
toTerm context value state =
    case value of
        Plain term ->
            ( term, state )

        FunctionValue count _ ->
            let
                ( arguments, before ) =
                    each unknownValue (List.repeat count ()) state
            in
            returnedBy context value arguments before


{-| What a function gives, for the one it is passed to.
-}
returnedBy : Context -> Value -> List Value -> State -> ( Rules.Halts.Term.Term, State )
returnedBy context function arguments state =
    let
        ( result, after ) =
            apply context function arguments state
    in
    case result of
        Plain term ->
            ( Rules.Halts.Term.returned term, after )

        FunctionValue count give ->
            -- One that takes more arguments than its type says it does.
            let
                ( more, before ) =
                    each unknownValue (List.repeat count ()) after
            in
            give context more before |> Tuple.second |> newUnknown


{-| SkipHaltCheck: a type has only so many arguments, and what a function does goes through `expr`.
-}
apply : Context -> Value -> List Value -> State -> ( Value, State )
apply context function arguments state =
    if List.isEmpty arguments then
        ( function, state )

    else
        case function of
            Plain term ->
                each (toTerm context) arguments state
                    |> Tuple.mapFirst (\terms -> Plain (Rules.Halts.Term.applied "call" Nothing (term :: terms)))

            FunctionValue count give ->
                if List.length arguments < count then
                    ( FunctionValue
                        (count - List.length arguments)
                        (\there more -> give (withFactsOf context there) (arguments ++ more))
                    , state
                    )

                else
                    let
                        ( result, after ) =
                            give context (List.take count arguments) state
                    in
                    apply context result (List.drop (max 1 count) arguments) after


{-| SkipHaltCheck: a type has only so many arguments.

One of these, as an `if` or a `case` gives.
-}
either : List Value -> Value
either values =
    let
        terms : List Rules.Halts.Term.Term
        terms =
            List.filterMap
                (\value ->
                    case value of
                        Plain term ->
                            Just term

                        FunctionValue _ _ ->
                            Nothing
                )
                values
    in
    if List.length terms == List.length values then
        Plain (Rules.Halts.Term.choice terms)

    else
        FunctionValue 1
            (\context arguments state ->
                each (\value -> apply context value arguments) values state |> Tuple.mapFirst either
            )


{-| A function written here: a lambda, or one in a `let`.
-}
closure : Names -> Context -> List Pattern -> Expr -> Value
closure names made patterns body =
    FunctionValue (List.length patterns)
        (\context arguments ->
            let
                ( bound, known ) =
                    bindAll patterns arguments ( names, (withFactsOf made context).facts )
            in
            expr bound body { context | facts = known }
        )


{-| Where a function is called, that was made (or given its first arguments) where `made` is. Both
what held there and what holds here do, so this has the longer of the two.
-}
withFactsOf : Context -> Context -> Context
withFactsOf made context =
    if List.length made.facts.atLeastZero > List.length context.facts.atLeastZero then
        { context | facts = made.facts }

    else
        context


{-| A function that may lead back to the one that is looked at.
-}
callable :
    Rules.Ast.Region
    -> Target
    -> Int
    -> (Context -> List Value -> State -> ( List Rules.Halts.Term.Term, State ))
    -> (List Rules.Halts.Term.Term -> Rules.Halts.Term.Term)
    -> Context
    -> State
    -> ( Value, State )
callable region target count toTerms result context state =
    let
        call : Context -> List Value -> State -> ( Value, State )
        call there arguments before =
            let
                ( terms, after ) =
                    toTerms there arguments before
            in
            ( Plain (result terms)
            , { after
                | calls =
                    { from = there.function.number
                    , to = target
                    , region = region
                    , arguments = terms
                    , facts = there.facts
                    }
                        :: after.calls
              }
            )
    in
    if count <= 0 then
        call context [] state

    else
        ( FunctionValue count call, state )



-- EXPRESSIONS


{-| SkipHaltCheck: `state.stepsLeft` gets lower each time.
-}
expr : Names -> Expr -> Context -> State -> ( Value, State )
expr names (Rules.Ast.Expr { region, info, node }) context state =
    if state.stepsLeft <= 0 then
        unknownValue () state

    else
        exprNode names region info node context { state | stepsLeft = state.stepsLeft - 1 }


exprNode :
    Names
    -> Rules.Ast.Region
    -> Rules.Ast.Typed
    -> Rules.Ast.ExprNode Rules.Ast.Region Rules.Ast.Typed
    -> Context
    -> State
    -> ( Value, State )
exprNode names region info node context state =
    let
        constant : Rules.Halts.Term.Constant -> ( Value, State )
        constant value =
            ( Plain (Rules.Halts.Term.constant value), state )

        fieldTerms :
            List (Rules.Ast.Field Rules.Ast.Region Rules.Ast.Typed)
            -> State
            -> ( List ( String, Rules.Halts.Term.Term ), State )
        fieldTerms =
            each (\field soFar -> exprTerm names context field.value soFar |> Tuple.mapFirst (Tuple.pair field.name))
    in
    case node of
        Rules.Ast.CharLiteral text ->
            constant (Rules.Halts.Term.Text ("'" ++ text))

        Rules.Ast.StringLiteral { text } ->
            constant (Rules.Halts.Term.Text text)

        Rules.Ast.IntLiteral value _ ->
            constant (Rules.Halts.Term.Number value)

        Rules.Ast.FloatLiteral value _ ->
            constant (Rules.Halts.Term.Decimal value)

        Rules.Ast.Name reference ->
            nameValue names region info reference.name context state

        Rules.Ast.OperatorFunction operator ->
            ( FunctionValue 2 (\there arguments -> binary there operator arguments), state )

        Rules.Ast.Negate inside ->
            exprTerm names context inside state
                |> Tuple.mapFirst (\term -> Plain (Rules.Halts.Term.applied "Basics.negate" Nothing [ term ]))

        Rules.Ast.Operators _ first rest ->
            operators (expr names first)
                (List.map (\part -> { operator = part.operator, right = expr names part.right }) rest)
                context
                state

        Rules.Ast.Lambda _ patterns body ->
            ( closure names context patterns body, state )

        Rules.Ast.Call _ function arguments ->
            let
                ( called, before ) =
                    expr names function context state

                ( values, after ) =
                    each (\argument -> expr names argument context) arguments before
            in
            apply context called values after

        Rules.Ast.If first others else_ ->
            branches
                names
                (first :: List.map (\{ condition, then_ } -> { condition = condition, then_ = then_ }) others)
                else_
                context
                state

        Rules.Ast.Let definitions body ->
            let
                ( bound, known, after ) =
                    letDefinitions names definitions context state
            in
            expr bound body { context | facts = known } after

        Rules.Ast.Case _ subject cases ->
            let
                ( term, after ) =
                    exprTerm names context subject state
            in
            List.foldl
                (\{ pattern, body } ( done, facts, soFar ) ->
                    let
                        ( bound, known ) =
                            bind pattern (Plain term) ( names, facts )

                        ( result, afterThis ) =
                            expr bound body { context | facts = known } soFar
                    in
                    ( result :: done, fails pattern term facts, afterThis )
                )
                ( [], context.facts, after )
                cases
                |> (\( done, _, last ) -> ( either (List.reverse done), last ))

        Rules.Ast.Accessor field ->
            ( FunctionValue 1
                (\there arguments before ->
                    each (toTerm there) arguments before
                        |> Tuple.mapFirst
                            (\terms ->
                                Plain
                                    (Rules.Halts.Term.part
                                        (Rules.Halts.Term.Field field)
                                        (Rules.Halts.Term.choice terms)
                                    )
                            )
                )
            , state
            )

        Rules.Ast.Access record field ->
            exprTerm names context record state
                |> Tuple.mapFirst (\term -> Plain (Rules.Halts.Term.part (Rules.Halts.Term.Field field.name) term))

        Rules.Ast.RecordUpdate _ updated fields _ ->
            let
                ( term, before ) =
                    exprTerm names context updated state
            in
            fieldTerms fields before
                |> Tuple.mapFirst (\terms -> Plain (Rules.Halts.Term.record (Just term) (Dict.fromList terms)))

        Rules.Ast.RecordLiteral _ fields _ ->
            fieldTerms fields state
                |> Tuple.mapFirst (\terms -> Plain (Rules.Halts.Term.record Nothing (Dict.fromList terms)))

        Rules.Ast.ListLiteral _ list _ ->
            each (exprTerm names context) list state |> Tuple.mapFirst (\terms -> Plain (Rules.Halts.Term.items terms))

        Rules.Ast.Unit ->
            ( Plain (Rules.Halts.Term.tuple []), state )

        Rules.Ast.Tuple _ first second others ->
            each (exprTerm names context) (first :: second :: others) state
                |> Tuple.mapFirst (\terms -> Plain (Rules.Halts.Term.tuple terms))

        Rules.Ast.Shader _ ->
            unknownValue () state

        Rules.Ast.UnparsedExpr _ ->
            unknownValue () state


exprTerm : Names -> Context -> Expr -> State -> ( Rules.Halts.Term.Term, State )
exprTerm names context expression state =
    let
        ( value, after ) =
            expr names expression context state
    in
    toTerm context value after


nameValue : Names -> Rules.Ast.Region -> Rules.Ast.Typed -> String -> Context -> State -> ( Value, State )
nameValue names region info written context state =
    let
        -- Only for names that aren't local, as `tipe` takes a while for those of a big type.
        schemeOf : () -> Rules.Halts.Term.Scheme
        schemeOf () =
            case info.scheme of
                Just own ->
                    own

                Nothing ->
                    info.tipe ()

        count : () -> Int
        count () =
            Rules.Halts.Term.argumentTypes (schemeOf ()) |> Tuple.first |> List.length

        value : Int -> (List Rules.Halts.Term.Term -> Rules.Halts.Term.Term) -> Value
        value arguments make =
            if arguments <= 0 then
                Plain (make [])

            else
                FunctionValue
                    arguments
                    (\there values before ->
                        each (toTerm there) values before |> Tuple.mapFirst (\terms -> Plain (make terms))
                    )
    in
    case info.origin of
        Rules.Ast.Local ->
            case Dict.get written names of
                Just (Given known) ->
                    ( known, state )

                Just (Recursive function) ->
                    callable region
                        (Here function.number)
                        function.arguments
                        (\there -> each (toTerm there))
                        (Rules.Halts.Term.applied ("let " ++ String.fromInt function.number) Nothing)
                        context
                        state

                Nothing ->
                    unknownValue () state

        Rules.Ast.ConstructorOf { typeName } ->
            if typeName == "Bool" then
                ( Plain (Rules.Halts.Term.constant (Rules.Halts.Term.Truth (written == "True"))), state )

            else
                ( value (count ()) (Rules.Halts.Term.constructed written), state )

        Rules.Ast.DefinedIn home ->
            let
                fullName : String
                fullName =
                    home ++ "." ++ written

                scheme : Rules.Halts.Term.Scheme
                scheme =
                    schemeOf ()
            in
            if String.any Char.isUpper (String.left 1 written) then
                ( value (count ()) (Rules.Halts.Term.applied fullName Nothing), state )

            else if home == context.moduleName then
                callable
                    region
                    (TopLevel written)
                    (count ())
                    (argumentTerms scheme)
                    (Rules.Halts.Term.applied fullName (Just scheme))
                    context
                    state

            else
                case count () of
                    0 ->
                        ( Plain (Rules.Halts.Term.applied fullName (Just scheme) []), state )

                    arguments ->
                        ( FunctionValue arguments (foreign fullName scheme), state )


{-| A call of another module's function, which can call the functions it is given.
-}
foreign : String -> Rules.Halts.Term.Scheme -> Context -> List Value -> State -> ( Value, State )
foreign fullName scheme context arguments state =
    case ( fullName, arguments ) of
        ( "Basics.always", first :: _ ) ->
            ( first, state )

        ( "Basics.identity", [ same ] ) ->
            ( same, state )

        _ ->
            argumentTerms scheme context arguments state
                |> Tuple.mapFirst (\terms -> Plain (Rules.Halts.Term.applied fullName (Just scheme) terms))


{-| The arguments of a function with this type, which can call those that are functions with parts
of the others.
-}
argumentTerms : Rules.Halts.Term.Scheme -> Context -> List Value -> State -> ( List Rules.Halts.Term.Term, State )
argumentTerms scheme context arguments =
    let
        typed : List ( Rules.Halts.Term.Scheme, Value )
        typed =
            List.map2 Tuple.pair (Rules.Halts.Term.argumentTypes scheme |> Tuple.first) arguments
    in
    each
        (\( tipe, value ) state ->
            case value of
                Plain term ->
                    ( term, state )

                FunctionValue _ _ ->
                    case Rules.Halts.Term.argumentTypes tipe of
                        ( [], _ ) ->
                            toTerm context value state

                        ( given, _ ) ->
                            let
                                ( values, after ) =
                                    each (givenTo typed) given state
                            in
                            returnedBy context value values after
        )
        typed


{-| What a function of another module, with these arguments, gives to a function among them that
takes a `tipe`. All the values of a type variable it has come from the arguments.
-}
givenTo : List ( Rules.Halts.Term.Scheme, Value ) -> Rules.Halts.Term.Scheme -> State -> ( Value, State )
givenTo arguments tipe state =
    case Rules.Halts.Term.typeVariable tipe of
        Just wanted ->
            let
                from : List ( Rules.Halts.Term.Scheme, Value )
                from =
                    List.filter
                        (\( argumentType, _ ) ->
                            Set.member
                                wanted
                                (Rules.Halts.Term.typeVariables
                                    (Tuple.second (Rules.Halts.Term.argumentTypes argumentType))
                                )
                        )
                        arguments

                -- The arguments of that type.
                same : List Rules.Halts.Term.Term
                same =
                    List.filterMap
                        (\( argumentType, value ) ->
                            case value of
                                Plain term ->
                                    if argumentType == tipe then
                                        Just term

                                    else
                                        Nothing

                                FunctionValue _ _ ->
                                    Nothing
                        )
                        from

                -- Those that have such values in them.
                containers : List ( Rules.Halts.Term.Term, Int )
                containers =
                    List.filterMap
                        (\( argumentType, value ) ->
                            case value of
                                Plain term ->
                                    Maybe.map (Tuple.pair term) (Rules.Halts.Term.placeOf wanted argumentType)

                                FunctionValue _ _ ->
                                    Nothing
                        )
                        from
            in
            if List.isEmpty from then
                unknownValue () state

            else if List.length same == List.length from then
                ( Plain (Rules.Halts.Term.choice same), state )

            else if List.length containers == List.length from then
                ( Plain (Rules.Halts.Term.member state.nextNumber containers)
                , { state | nextNumber = state.nextNumber + 1 }
                )

            else
                unknownValue () state

        Nothing ->
            unknownValue () state


branches :
    Names
    -> List { condition : Expr, then_ : Expr }
    -> Expr
    -> Context
    -> State
    -> ( Value, State )
branches names conditions else_ context state =
    let
        ( done, facts, before ) =
            List.foldl
                (\{ condition, then_ } ( soFar, known, stateBefore ) ->
                    let
                        ( term, afterCondition ) =
                            exprTerm names { context | facts = known } condition stateBefore

                        ( result, after ) =
                            expr
                                names
                                then_
                                { context | facts = Rules.Halts.Term.assume term True known }
                                afterCondition
                    in
                    ( result :: soFar, Rules.Halts.Term.assume term False known, after )
                )
                ( [], context.facts, state )
                conditions

        ( last, end ) =
            expr names else_ { context | facts = facts } before
    in
    ( either (List.reverse (last :: done)), end )



-- OPERATORS


type alias Walk =
    Context -> State -> ( Value, State )


{-| `a + b * c`, which the tree has in the order it is written: eco puts those that bind tighter
together by the operators' precedences, and so does this.
-}
operators : Walk -> List { operator : String, right : Walk } -> Walk
operators first rest =
    let
        ( stack, last ) =
            List.foldl
                (\{ operator, right } ( waiting, left ) ->
                    let
                        ( below, whole ) =
                            combine (Just operator) waiting left
                    in
                    ( ( whole, operator ) :: below, right )
                )
                ( [], first )
                rest
    in
    combine Nothing stack last |> Tuple.second


{-| Applies the operators on the left that bind tighter than the next one, if there is one.
-}
combine : Maybe String -> List ( Walk, String ) -> Walk -> ( List ( Walk, String ), Walk )
combine next waiting right =
    case waiting of
        ( left, operator ) :: below ->
            let
                isFirst : Bool
                isFirst =
                    case next of
                        Just after ->
                            let
                                own : { strength : Int, toTheRight : Bool }
                                own =
                                    precedence operator

                                others : { strength : Int, toTheRight : Bool }
                                others =
                                    precedence after
                            in
                            own.strength > others.strength || (own.strength == others.strength && not own.toTheRight)

                        Nothing ->
                            True
            in
            if isFirst then
                combine next below (operation operator left right)

            else
                ( waiting, right )

        [] ->
            ( [], right )


precedence : String -> { strength : Int, toTheRight : Bool }
precedence operator =
    case operator of
        "<|" ->
            { strength = 0, toTheRight = True }

        "|>" ->
            { strength = 0, toTheRight = False }

        "||" ->
            { strength = 2, toTheRight = True }

        "&&" ->
            { strength = 3, toTheRight = True }

        "++" ->
            { strength = 5, toTheRight = True }

        "::" ->
            { strength = 5, toTheRight = True }

        "|=" ->
            { strength = 5, toTheRight = False }

        "+" ->
            { strength = 6, toTheRight = False }

        "-" ->
            { strength = 6, toTheRight = False }

        "|." ->
            { strength = 6, toTheRight = False }

        "*" ->
            { strength = 7, toTheRight = False }

        "/" ->
            { strength = 7, toTheRight = False }

        "//" ->
            { strength = 7, toTheRight = False }

        "</>" ->
            { strength = 7, toTheRight = True }

        "<?>" ->
            { strength = 8, toTheRight = False }

        "^" ->
            { strength = 8, toTheRight = True }

        "<<" ->
            { strength = 9, toTheRight = False }

        ">>" ->
            { strength = 9, toTheRight = True }

        _ ->
            -- Comparisons, which can't be beside each other.
            { strength = 4, toTheRight = False }


operation : String -> Walk -> Walk -> Walk
operation operator left right context state =
    let
        ( first, between ) =
            left context state

        ( second, after ) =
            right
                (case first of
                    Plain term ->
                        -- The right side is only looked at if the left one doesn't decide it.
                        if operator == "&&" then
                            { context | facts = Rules.Halts.Term.assume term True context.facts }

                        else if operator == "||" then
                            { context | facts = Rules.Halts.Term.assume term False context.facts }

                        else
                            context

                    FunctionValue _ _ ->
                        context
                )
                between
    in
    binary context operator [ first, second ] after


binary : Context -> String -> List Value -> State -> ( Value, State )
binary context operator arguments state =
    case ( operator, arguments ) of
        ( "|>", [ value, function ] ) ->
            apply context function [ value ] state

        ( "<|", [ function, value ] ) ->
            apply context function [ value ] state

        ( ">>", [ first, second ] ) ->
            ( composed first second, state )

        ( "<<", [ second, first ] ) ->
            ( composed first second, state )

        _ ->
            each (toTerm context) arguments state
                |> Tuple.mapFirst (\terms -> Plain (Rules.Halts.Term.applied operator Nothing terms))


composed : Value -> Value -> Value
composed first second =
    FunctionValue 1
        (\context arguments state ->
            let
                ( between, after ) =
                    apply context first arguments state
            in
            apply context second [ between ] after
        )



-- PATTERNS


bindAll : List Pattern -> List Value -> ( Names, Rules.Halts.Term.Facts ) -> ( Names, Rules.Halts.Term.Facts )
bindAll patterns values before =
    List.map2 Tuple.pair patterns values |> List.foldl (\( pattern, value ) -> bind pattern value) before


{-| The names a pattern gives to a value and its parts, and what holds as it matches.
-}
bind : Pattern -> Value -> ( Names, Rules.Halts.Term.Facts ) -> ( Names, Rules.Halts.Term.Facts )
bind (Rules.Ast.Pattern { node }) value ( names, facts ) =
    case value of
        FunctionValue _ _ ->
            case node of
                Rules.Ast.VariablePattern written ->
                    ( Dict.insert written (Given value) names, facts )

                _ ->
                    ( names, facts )

        Plain term ->
            let
                part :
                    Rules.Halts.Term.Part
                    -> Pattern
                    -> ( Names, Rules.Halts.Term.Facts )
                    -> ( Names, Rules.Halts.Term.Facts )
                part which pattern =
                    bind pattern (Plain (Rules.Halts.Term.part which term))

                equals : Rules.Halts.Term.Constant -> ( Names, Rules.Halts.Term.Facts )
                equals constant =
                    ( names, isConstant constant term True facts )

                length : Rules.Halts.Term.Linear
                length =
                    Rules.Halts.Term.collectionLength term
            in
            case node of
                Rules.Ast.AnythingPattern ->
                    ( names, facts )

                Rules.Ast.VariablePattern written ->
                    ( Dict.insert written (Given value) names, facts )

                Rules.Ast.RecordPattern fields _ ->
                    ( List.foldl
                        (\field ->
                            Dict.insert
                                field.name
                                (Given (Plain (Rules.Halts.Term.part (Rules.Halts.Term.Field field.name) term)))
                        )
                        names
                        fields
                    , facts
                    )

                Rules.Ast.AsPattern inside whole ->
                    bind inside value ( Dict.insert whole.name (Given value) names, facts )

                Rules.Ast.UnitPattern _ ->
                    ( names, facts )

                Rules.Ast.TuplePattern first second others ->
                    List.indexedMap
                        (\index pattern -> part (Rules.Halts.Term.Item index) pattern)
                        (first :: second :: others)
                        |> List.foldl (\bindPart soFar -> bindPart soFar) ( names, facts )

                Rules.Ast.ConstructorPattern constructor arguments ->
                    List.indexedMap
                        (\index pattern -> part (Rules.Halts.Term.Argument constructor.name index) pattern)
                        arguments
                        |> List.foldl (\bindPart soFar -> bindPart soFar)
                            ( names, constructorFacts constructor.name term facts )

                Rules.Ast.ListPattern patterns _ ->
                    List.foldl
                        (\pattern ( list, soFar ) ->
                            ( Rules.Halts.Term.part Rules.Halts.Term.Rest list
                            , bind pattern (Plain (Rules.Halts.Term.part Rules.Halts.Term.First list)) soFar
                            )
                        )
                        ( term
                        , ( names
                          , Rules.Halts.Term.isZero
                                (Rules.Halts.Term.plusConstant (toFloat -(List.length patterns)) length)
                                facts
                          )
                        )
                        patterns
                        |> Tuple.second

                Rules.Ast.ConsPattern first rest ->
                    ( names, Rules.Halts.Term.withFact (Rules.Halts.Term.plusConstant -1 length) facts )
                        |> part Rules.Halts.Term.First first
                        |> part Rules.Halts.Term.Rest rest

                Rules.Ast.CharPattern text ->
                    equals (Rules.Halts.Term.Text ("'" ++ text))

                Rules.Ast.StringPattern { text } ->
                    equals (Rules.Halts.Term.Text text)

                Rules.Ast.IntPattern number _ ->
                    equals (Rules.Halts.Term.Number number)

                Rules.Ast.UnparsedPattern _ ->
                    ( names, facts )


isConstant :
    Rules.Halts.Term.Constant
    -> Rules.Halts.Term.Term
    -> Bool
    -> Rules.Halts.Term.Facts
    -> Rules.Halts.Term.Facts
isConstant constant term =
    Rules.Halts.Term.assume (Rules.Halts.Term.applied "==" Nothing [ term, Rules.Halts.Term.constant constant ])


{-| What holds if a value is made with this constructor.
-}
constructorFacts : String -> Rules.Halts.Term.Term -> Rules.Halts.Term.Facts -> Rules.Halts.Term.Facts
constructorFacts constructor term facts =
    let
        notEmpty : Rules.Halts.Term.Term -> Rules.Halts.Term.Facts
        notEmpty collection =
            Rules.Halts.Term.withFact
                (Rules.Halts.Term.plusConstant -1 (Rules.Halts.Term.collectionLength collection))
                facts

        isIndex : Rules.Halts.Term.Term -> Rules.Halts.Term.Term -> Rules.Halts.Term.Facts
        isIndex index collection =
            facts
                |> Rules.Halts.Term.withFact (Rules.Halts.Term.linear index)
                |> Rules.Halts.Term.withFact
                    (Rules.Halts.Term.collectionLength collection
                        |> Rules.Halts.Term.minus (Rules.Halts.Term.linear index)
                        |> Rules.Halts.Term.plusConstant -1
                    )

        compared : String -> Rules.Halts.Term.Term -> Rules.Halts.Term.Term -> Rules.Halts.Term.Facts
        compared operator first second =
            Rules.Halts.Term.assume (Rules.Halts.Term.applied operator Nothing [ first, second ]) True facts
    in
    case ( constructor, Rules.Halts.Term.known term ) of
        ( "True", _ ) ->
            Rules.Halts.Term.assume term True facts

        ( "False", _ ) ->
            Rules.Halts.Term.assume term False facts

        ( "Just", Rules.Halts.Term.KnownCall function arguments ) ->
            case ( function, arguments ) of
                ( "Array.get", [ index, array ] ) ->
                    isIndex index array

                ( "FlatArray.get", [ index, array ] ) ->
                    isIndex index array

                ( "Dict.get", [ key, dict ] ) ->
                    Rules.Halts.Term.withMember key dict facts

                ( "SeqDict.get", [ key, dict ] ) ->
                    Rules.Halts.Term.withMember key dict facts

                ( _, [ collection ] ) ->
                    if
                        List.member
                            function
                            [ "List.head", "List.tail", "String.uncons", "List.maximum", "List.minimum" ]
                    then
                        notEmpty collection

                    else
                        facts

                _ ->
                    facts

        ( _, Rules.Halts.Term.KnownCall "Basics.compare" [ first, second ] ) ->
            case constructor of
                "LT" ->
                    compared "<" first second

                "GT" ->
                    compared ">" first second

                _ ->
                    compared "==" first second

        _ ->
            facts


{-| SkipHaltCheck: a pattern has only so many inside each other.

What holds in the branches after one, as its pattern didn't match.
-}
fails : Pattern -> Rules.Halts.Term.Term -> Rules.Halts.Term.Facts -> Rules.Halts.Term.Facts
fails (Rules.Ast.Pattern { node }) term facts =
    let
        length : Rules.Halts.Term.Linear
        length =
            Rules.Halts.Term.collectionLength term
    in
    case node of
        Rules.Ast.ListPattern [] _ ->
            Rules.Halts.Term.withFact (Rules.Halts.Term.plusConstant -1 length) facts

        Rules.Ast.ConsPattern first rest ->
            if matchesAll first && matchesAll rest then
                Rules.Halts.Term.isZero length facts

            else
                facts

        Rules.Ast.IntPattern number _ ->
            isConstant (Rules.Halts.Term.Number number) term False facts

        Rules.Ast.StringPattern { text } ->
            isConstant (Rules.Halts.Term.Text text) term False facts

        Rules.Ast.ConstructorPattern { name } _ ->
            -- Another constructor may have failed for what is in it.
            if name == "True" then
                Rules.Halts.Term.assume term False facts

            else if name == "False" then
                Rules.Halts.Term.assume term True facts

            else
                facts

        Rules.Ast.AsPattern inside _ ->
            fails inside term facts

        Rules.Ast.TuplePattern first second others ->
            case
                List.indexedMap Tuple.pair (first :: second :: others)
                    |> List.filter (\( _, pattern ) -> not (matchesAll pattern))
            of
                [ ( index, only ) ] ->
                    fails only (Rules.Halts.Term.part (Rules.Halts.Term.Item index) term) facts

                _ ->
                    facts

        _ ->
            facts


matchesAll : Pattern -> Bool
matchesAll (Rules.Ast.Pattern { node }) =
    case node of
        Rules.Ast.AnythingPattern ->
            True

        Rules.Ast.VariablePattern _ ->
            True

        _ ->
            False



-- LET


{-| The names a `let` gives, and what is known about them.
-}
letDefinitions : Names -> List LetDefinition -> Context -> State -> ( Names, Rules.Halts.Term.Facts, State )
letDefinitions names definitions context state =
    let
        givenBy : Dict String Int
        givenBy =
            List.indexedMap
                (\index definition -> List.map (\given -> ( given, index )) (namesGiven definition))
                definitions
                |> List.concat
                |> Dict.fromList
    in
    withCommentsBetween definitions
        |> List.indexedMap
            (\index definition ->
                ( definition
                , index
                , Set.toList (namesUsed definition) |> List.filterMap (\used -> Dict.get used givenBy)
                )
            )
        |> Data.Graph.stronglyConnComp
        |> List.foldl (letGroup context) ( names, context.facts, state )


{-| A comment between two definitions comes after the first in the tree: this puts it before the
second, which it is about.
-}
withCommentsBetween : List LetDefinition -> List LetDefinition
withCommentsBetween definitions =
    List.map2
        (\previous letDefinition ->
            case letDefinition of
                Rules.Ast.LetDefinition { comments, definition } ->
                    Rules.Ast.LetDefinition
                        { comments = { comments | before = commentsAfter previous ++ comments.before }
                        , definition = definition
                        }

                Rules.Ast.LetDestructuring _ ->
                    letDefinition

                Rules.Ast.UnparsedLet _ ->
                    letDefinition
        )
        (Nothing :: List.map Just definitions)
        definitions


commentsAfter : Maybe LetDefinition -> List Compiler.IR.Source.FComment
commentsAfter previous =
    case previous of
        Just (Rules.Ast.LetDefinition { comments }) ->
            comments.after

        Just (Rules.Ast.LetDestructuring { comments }) ->
            comments.after

        Just (Rules.Ast.UnparsedLet _) ->
            []

        Nothing ->
            []


letGroup :
    Context
    -> Data.Graph.SCC LetDefinition
    -> ( Names, Rules.Halts.Term.Facts, State )
    -> ( Names, Rules.Halts.Term.Facts, State )
letGroup outside group ( names, facts, state ) =
    let
        context : Context
        context =
            { outside | facts = facts }
    in
    case group of
        Data.Graph.AcyclicSCC (Rules.Ast.LetDefinition { definition }) ->
            let
                ( value, after ) =
                    if List.isEmpty definition.arguments then
                        expr names definition.body context state

                    else
                        ( closure names context definition.arguments definition.body, state )
            in
            ( Dict.insert definition.name (Given value) names, facts, after )

        Data.Graph.AcyclicSCC (Rules.Ast.LetDestructuring { pattern, body }) ->
            let
                ( value, after ) =
                    expr names body context state

                ( bound, known ) =
                    bind pattern value ( names, facts )
            in
            ( bound, known, after )

        Data.Graph.AcyclicSCC (Rules.Ast.UnparsedLet _) ->
            ( names, facts, state )

        Data.Graph.CyclicSCC first others ->
            recursiveGroup context (first :: others) names state


{-| Functions in a `let` that can call themselves, or each other. They are looked at later, as
functions of their own.
-}
recursiveGroup : Context -> List LetDefinition -> Names -> State -> ( Names, Rules.Halts.Term.Facts, State )
recursiveGroup context definitions names state =
    let
        functions : List ( Function, Definition )
        functions =
            List.filterMap
                (\letDefinition ->
                    case letDefinition of
                        Rules.Ast.LetDefinition { comments, definition } ->
                            Just ( List.any isSkipComment comments.before, definition )

                        Rules.Ast.LetDestructuring _ ->
                            Nothing

                        Rules.Ast.UnparsedLet _ ->
                            Nothing
                )
                definitions
                |> List.indexedMap
                    (\index ( skipped, definition ) ->
                        ( { number = state.nextNumber + index
                          , name = definition.name
                          , region = definition.region
                          , skipped = skipped
                          , arguments = List.length definition.arguments
                          , inside =
                                { number = context.function.number, arguments = context.function.arguments }
                                    :: context.function.inside
                          }
                        , definition
                        )
                    )

        bound : Names
        bound =
            List.foldl (\( function, _ ) -> Dict.insert function.name (Recursive function)) names functions
    in
    ( bound
    , context.facts
    , { state
        | nextNumber = state.nextNumber + List.length functions
        , found = List.foldl (\( function, _ ) found -> function :: found) state.found functions
        , waiting =
            List.map
                (\( function, definition ) ->
                    { function = function, definition = definition, names = bound, facts = context.facts }
                )
                functions
                ++ state.waiting
      }
    )


isSkipComment : Compiler.IR.Source.FComment -> Bool
isSkipComment comment =
    case comment of
        Compiler.IR.Source.BlockComment first others ->
            isSkipped (String.join "\n" (first :: others))

        Compiler.IR.Source.LineComment text ->
            isSkipped text


{-| Whether a function's comment says to leave it out.
-}
isSkipped : String -> Bool
isSkipped comment =
    String.startsWith "SkipHaltCheck" (String.trimLeft comment)


namesGiven : LetDefinition -> List String
namesGiven definition =
    case definition of
        Rules.Ast.LetDefinition own ->
            [ own.definition.name ]

        Rules.Ast.LetDestructuring { pattern } ->
            Rules.Ast.patternNames pattern

        Rules.Ast.UnparsedLet _ ->
            []


namesUsed : LetDefinition -> Set String
namesUsed definition =
    let
        used : Expr -> Set String
        used body =
            Rules.Ast.expressionsIn body
                |> List.filterMap
                    (\(Rules.Ast.Expr { info, node }) ->
                        case ( node, info.origin ) of
                            ( Rules.Ast.Name reference, Rules.Ast.Local ) ->
                                Just reference.name

                            _ ->
                                Nothing
                    )
                |> Set.fromList
    in
    case definition of
        Rules.Ast.LetDefinition own ->
            used own.definition.body

        Rules.Ast.LetDestructuring { body } ->
            used body

        Rules.Ast.UnparsedLet _ ->
            Set.empty
