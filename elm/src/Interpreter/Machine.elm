module Interpreter.Machine exposing (Call, Found, Key, Machine, Opened, State, Status(..), advance, call, canOpen, find, keyOf, mostInner, open, valueOf)

{-| Runs Elm code a little at a time. What it is doing is a value, as everything in Elm, so it can
do some steps for each frame, and the rest of Elm OS keeps running meanwhile.
-}

import Dict exposing (Dict)
import Inspect
import Interpreter.Native
import Interpreter.Program
import Interpreter.Types
import Set exposing (Set)


type alias Machine =
    { program : Interpreter.Program.Program
    , status : Status
    , steps : Int
    , opened : Opened

    -- The code whose expressions are looked at: the function's of `open`.
    , home : Maybe Interpreter.Types.Code

    -- The function whose calls are kept, for `find`, and those calls in the order they were made.
    , wanted : Maybe String
    , found : Dict Int Found
    }


type Status
    = Running State
    | Finished Interpreter.Types.Value
      -- Why it can't go on
    | Stuck String


{-| A function and what it is called with.
-}
type alias Call =
    { function : Interpreter.Types.Value, arguments : List Interpreter.Types.Value }


{-| A call, and what it gave if it is done.
-}
type alias Found =
    { call : Call, result : Maybe Interpreter.Types.Value }


{-| An expression by where it is in its module's text.
-}
type alias Key =
    ( ( Int, Int ), ( Int, Int ) )


{-| What was seen of the call that is looked at. A function written inside it has the values of its first call.
-}
type alias Opened =
    { values : Dict Key Interpreter.Types.Value

    -- The calls it makes, by where the function called is.
    , calls : Dict Key Call

    -- The calls of each function written inside it, such as the one it gives `List.map`: the last first,
    -- and only the first `mostInner` of them.
    , inner : Dict Key (List Call)

    -- The branches of `if` and `case` that were taken.
    , branches : Set Key
    }


type State
    = Evaluate Interpreter.Types.Expression Interpreter.Types.Scope Next
    | Give Interpreter.Types.Value Next
    | Apply Interpreter.Types.Value (List Interpreter.Types.Value) Next
    | Paused Pause


{-| What to do with a value once there is one.
-}
type Next
    = Done
    | Note Key Next
    | ArgumentsOf (List Interpreter.Types.Expression) Interpreter.Types.Scope Key Next
    | ArgumentsLeft Interpreter.Types.Value (List Interpreter.Types.Expression) Interpreter.Types.Scope (List Interpreter.Types.Value) Key Next
    | ApplyRest (List Interpreter.Types.Value) Next
      -- The same after a body that is looked at, which gave a function: what its last call is called with.
    | ApplyRestSeen Interpreter.Types.Expression (List Interpreter.Types.Value) Next
    | OperatorRight Interpreter.Types.Native Interpreter.Types.Expression Interpreter.Types.Scope Next
    | OperatorBoth Interpreter.Types.Native Interpreter.Types.Value Next
    | AndRight Interpreter.Types.Expression Interpreter.Types.Scope Next
    | OrRight Interpreter.Types.Expression Interpreter.Types.Scope Next
    | Branch Interpreter.Types.Expression Interpreter.Types.Expression Interpreter.Types.Scope Next
    | Bind Interpreter.Types.Pattern (List Interpreter.Types.LetPart) Interpreter.Types.Expression Interpreter.Types.Scope Next
    | Match (List ( Interpreter.Types.Pattern, Interpreter.Types.Expression )) Interpreter.Types.Scope Next
    | FieldOf String Next
    | UpdateFields (List ( String, Interpreter.Types.Expression )) Interpreter.Types.Scope Next
    | FieldsLeft
        (Dict String Interpreter.Types.Value)
        String
        (List
            ( String
            , Interpreter.Types.Expression
            )
        )
        Interpreter.Types.Scope
        Next
    | ItemsLeft IsList (List Interpreter.Types.Expression) Interpreter.Types.Scope (List Interpreter.Types.Value) Next
    | KeepGlobal String Next
    | Looping Loop Next
      -- The call that `find` found, by its number, gives this.
    | GaveResult Int Next


{-| A function of List that is run here (Interpreter.Types.Loop), while its function works on the first of
`left`: what is left to call it with, and what it gave so far, the last first.
-}
type alias Loop =
    { kind : Interpreter.Types.Loop
    , function : Interpreter.Types.Value
    , left : List (List Interpreter.Types.Value)
    , done : List Interpreter.Types.Value
    }


type IsList
    = IsList
    | IsTuple


{-| Why `run` stopped: something that is kept outside of it.
-}
type Pause
    = OutOfSteps State
    | NeedsGlobal String String Next
    | StoreGlobal String Interpreter.Types.Value Next
    | SawValue Key Interpreter.Types.Value Next
    | SawCall Key Interpreter.Types.Value (List Interpreter.Types.Value) Next
    | SawRest Interpreter.Types.Expression Interpreter.Types.Value (List Interpreter.Types.Value) Next
    | TookBranch Key State
    | SawInner Interpreter.Types.Code Interpreter.Types.Value (List Interpreter.Types.Value) Next
    | FoundCall Interpreter.Types.Value (List Interpreter.Types.Value) Next
    | FoundResult Int Interpreter.Types.Value Next
    | CallsProgram
        (List Inspect.Value
         -> Maybe Inspect.Value
        )
        Interpreter.Types.Value
        (List Interpreter.Types.Value)
        Next
    | Ended Interpreter.Types.Value
    | Failed String


nothingSeen : Opened
nothingSeen =
    { values = Dict.empty, calls = Dict.empty, inner = Dict.empty, branches = Set.empty }


{-| How many calls are kept of each function written inside the one that is looked at.
-}
mostInner : Int
mostInner =
    100


{-| Runs the call, without keeping what it sees.
-}
call : Interpreter.Program.Program -> Call -> Machine
call program { function, arguments } =
    { program = program
    , status = Running (Apply function arguments Done)
    , steps = 0
    , opened = nothingSeen
    , home = Nothing
    , wanted = Nothing
    , found = Dict.empty
    }


{-| Runs the call, keeping the calls of the function with this name, such as "Paint.onClick", or
"onClick" for those of any module.
-}
find : String -> Interpreter.Program.Program -> Call -> Machine
find name program from =
    let
        machine : Machine
        machine =
            call program from
    in
    { machine | wanted = Just name }


{-| How many calls `find` keeps.
-}
mostFound : Int
mostFound =
    1000


{-| Runs the call, keeping the value of each expression in the function.
-}
open : Interpreter.Program.Program -> Call -> Machine
open program { function, arguments } =
    { program = program
    , status =
        case invoke True function arguments Done of
            Ok state ->
                Running state

            Err problem ->
                Stuck problem
    , steps = 0
    , opened = nothingSeen
    , home =
        case function of
            Interpreter.Types.Function (Interpreter.Types.Closure { code }) _ ->
                Just code

            _ ->
                Nothing
    , wanted = Nothing
    , found = Dict.empty
    }


{-| A top-level value, worked out here and now: for small ones.
-}
valueOf :
    String
    -> String
    -> Interpreter.Program.Program
    -> Maybe ( Interpreter.Program.Program, Interpreter.Types.Value )
valueOf module_ name program =
    let
        go : Int -> Machine -> Maybe ( Interpreter.Program.Program, Interpreter.Types.Value )
        go times machine =
            case machine.status of
                Finished value ->
                    Just ( machine.program, value )

                Running _ ->
                    if times <= 0 then
                        Nothing

                    else
                        go (times - 1) (advance 1000 machine)

                Stuck _ ->
                    Nothing
    in
    go 100
        { program = program
        , status = Running (Paused (NeedsGlobal module_ name Done))
        , steps = 0
        , opened = nothingSeen
        , home = Nothing
        , wanted = Nothing
        , found = Dict.empty
        }


{-| Whether there is Elm code to look at: not for a kernel function, or one that needs more arguments.
-}
canOpen : Call -> Bool
canOpen { function, arguments } =
    case function of
        Interpreter.Types.Function (Interpreter.Types.Closure { code }) had ->
            List.length had + List.length arguments >= List.length code.parameters

        _ ->
            False


{-| At most this many steps further. Stops early after reading a module.
-}
advance : Int -> Machine -> Machine
advance budget machine =
    if budget <= 0 then
        machine

    else
        case machine.status of
            Running state ->
                let
                    ( left, pause ) =
                        run machine.wanted
                            machine.program.globals
                            (if machine.wanted == Nothing then
                                machine.program.calls

                             else
                                -- A call of it can be in any of them.
                                Inspect.noCalls
                            )
                            budget
                            state

                    after : Machine
                    after =
                        { machine | steps = machine.steps + budget - left }

                    opened : Opened
                    opened =
                        machine.opened
                in
                case pause of
                    OutOfSteps next ->
                        { after | status = Running next }

                    NeedsGlobal module_ name next ->
                        let
                            -- Reading a big module takes a frame's time by itself.
                            leftAfter : Interpreter.Program.Program -> Int
                            leftAfter program =
                                if Dict.size program.modules > Dict.size machine.program.modules then
                                    0

                                else
                                    left
                        in
                        case Interpreter.Program.global module_ name machine.program of
                            Interpreter.Program.Known program value ->
                                advance
                                    (min (budget - 1) (leftAfter program))
                                    { after | program = program, status = Running (Give value next) }

                            Interpreter.Program.ToEvaluate program body ->
                                advance (min (budget - 1) (leftAfter program))
                                    { after
                                        | program = program
                                        , status =
                                            Running
                                                (Evaluate
                                                    body
                                                    { locals = Dict.empty, isOpened = False }
                                                    (KeepGlobal (module_ ++ "." ++ name) next)
                                                )
                                    }

                            Interpreter.Program.Missing problem ->
                                { after | status = Stuck problem }

                    StoreGlobal name value next ->
                        advance
                            (min (budget - 1) left)
                            { after
                                | program = Interpreter.Program.store name value machine.program
                                , status = Running (Give value next)
                            }

                    SawValue key value next ->
                        advance
                            (min (budget - 1) left)
                            { after
                                | opened = { opened | values = Dict.insert key value opened.values }
                                , status = Running (Give value next)
                            }

                    SawCall key function arguments next ->
                        advance (min (budget - 1) left)
                            { after
                                | opened =
                                    { opened
                                        | calls =
                                            Dict.insert
                                                key
                                                { function = function, arguments = arguments }
                                                opened.calls
                                    }
                                , status = Running (Apply function arguments next)
                            }

                    SawRest body function arguments next ->
                        advance (min (budget - 1) left)
                            { after
                                | opened =
                                    case lastCall opened.values body of
                                        Just key ->
                                            { opened
                                                | calls =
                                                    Dict.insert
                                                        key
                                                        { function = function, arguments = arguments }
                                                        opened.calls
                                            }

                                        Nothing ->
                                            opened
                                , status = Running (Apply function arguments next)
                            }

                    TookBranch key next ->
                        advance
                            (min (budget - 1) left)
                            { after
                                | opened = { opened | branches = Set.insert key opened.branches }
                                , status = Running next
                            }

                    SawInner code function arguments next ->
                        let
                            key : Key
                            key =
                                keyOf code.body.region

                            isHere : Bool
                            isHere =
                                Maybe.map (isInside code) machine.home |> Maybe.withDefault False

                            before : List Call
                            before =
                                Dict.get key opened.inner |> Maybe.withDefault []
                        in
                        advance (min (budget - 1) left)
                            { after
                                | opened =
                                    if isHere && List.length before < mostInner then
                                        { opened
                                            | inner =
                                                Dict.insert
                                                    key
                                                    ({ function = function, arguments = arguments } :: before)
                                                    opened.inner
                                        }

                                    else
                                        opened
                                , status =
                                    -- The values in it are kept for its first call.
                                    invoke
                                        (isHere
                                            && canOpen { function = function, arguments = arguments }
                                            && List.isEmpty before
                                        )
                                        function
                                        arguments
                                        next
                                        |> applied
                                        |> Running
                            }

                    FoundCall function arguments next ->
                        let
                            number : Int
                            number =
                                Dict.size machine.found
                        in
                        advance (min (budget - 1) left)
                            { after
                                | found =
                                    Dict.insert
                                        number
                                        { call = { function = function, arguments = arguments }, result = Nothing }
                                        machine.found
                                , wanted =
                                    if number + 1 < mostFound then
                                        machine.wanted

                                    else
                                        Nothing
                                , status =
                                    invoke False function arguments (GaveResult number next)
                                        |> applied
                                        |> Running
                            }

                    FoundResult number value next ->
                        advance (min (budget - 1) left)
                            { after
                                | found =
                                    Dict.update
                                        number
                                        (Maybe.map (\found -> { found | result = Just value }))
                                        machine.found
                                , status = Running (Give value next)
                            }

                    CallsProgram native function arguments next ->
                        advance (min (budget - programCallSteps) (left - programCallSteps))
                            { after
                                | status =
                                    Running
                                        (case native (List.map Interpreter.Native.toInspect arguments) of
                                            Just value ->
                                                Give (Interpreter.Types.Shared value) next

                                            Nothing ->
                                                applied (invoke False function arguments next)
                                        )
                            }

                    Ended value ->
                        { after | status = Finished value }

                    Failed problem ->
                        { after | status = Stuck problem }

            Finished _ ->
                machine

            Stuck _ ->
                machine


keyOf : Interpreter.Types.Region -> Key
keyOf { row, column, endRow, endColumn } =
    ( ( row, column ), ( endRow, endColumn ) )


run : Maybe String -> Dict String Interpreter.Types.Value -> Inspect.Calls -> Int -> State -> ( Int, Pause )
run wanted globals calls left state =
    case state of
        Paused pause ->
            ( left, pause )

        _ ->
            if left <= 0 then
                ( 0, OutOfSteps state )

            else
                run wanted globals calls (left - 1) (step wanted globals calls state)


step : Maybe String -> Dict String Interpreter.Types.Value -> Inspect.Calls -> State -> State
step wanted globals calls state =
    case state of
        Evaluate { region, node } scope next ->
            evaluate globals
                node
                scope
                (if scope.isOpened then
                    Note (keyOf region) next

                 else
                    next
                )

        Give value next ->
            give globals value next

        Apply function arguments next ->
            case tracedBody function of
                Just code ->
                    Paused (SawInner code function arguments next)

                Nothing ->
                    case wanted of
                        Just name ->
                            if isCalled name function && canOpen { function = function, arguments = arguments } then
                                Paused (FoundCall function arguments next)

                            else
                                applied (invoke False function arguments next)

                        Nothing ->
                            case callInProgram calls function arguments of
                                Just native ->
                                    Paused (CallsProgram native function arguments next)

                                Nothing ->
                                    applied (invoke False function arguments next)

        Paused _ ->
            state


{-| How many steps a call in the running program counts as.
-}
programCallSteps : Int
programCallSteps =
    100


callInProgram :
    Inspect.Calls
    -> Interpreter.Types.Value
    -> List Interpreter.Types.Value
    -> Maybe (List Inspect.Value -> Maybe Inspect.Value)
callInProgram calls function arguments =
    case function of
        Interpreter.Types.Function (Interpreter.Types.Closure { name, code }) [] ->
            if List.length arguments == List.length code.parameters then
                Dict.get name calls

            else
                Nothing

        _ ->
            Nothing


isCalled : String -> Interpreter.Types.Value -> Bool
isCalled wanted function =
    case function of
        Interpreter.Types.Function (Interpreter.Types.Closure { name }) _ ->
            name == wanted || String.endsWith ("." ++ wanted) name

        _ ->
            False


applied : Result String State -> State
applied result =
    case result of
        Ok state ->
            state

        Err problem ->
            Paused (Failed problem)


{-| Whether the first is written inside the second.
-}
isInside : Interpreter.Types.Code -> Interpreter.Types.Code -> Bool
isInside inner outer =
    let
        place : Interpreter.Types.Region
        place =
            inner.body.region

        around : Interpreter.Types.Region
        around =
            outer.body.region
    in
    (inner.module_ == outer.module_)
        && (( place.row, place.column ) >= ( around.row, around.column ))
        && (( place.endRow, place.endColumn ) <= ( around.endRow, around.endColumn ))


{-| Where the function is that the expression ended with calling, or that it is.
-}
lastCall : Dict Key Interpreter.Types.Value -> Interpreter.Types.Expression -> Maybe Key
lastCall seen expression =
    let
        firstThatRan : List Interpreter.Types.Expression -> Maybe Key
        firstThatRan branches =
            List.filter (\branch -> Dict.member (keyOf branch.region) seen) branches
                |> List.head
                |> Maybe.andThen (lastCall seen)
    in
    case expression.node of
        Interpreter.Types.Call called _ ->
            Just (keyOf called.region)

        Interpreter.Types.Let _ body ->
            lastCall seen body

        Interpreter.Types.If _ then_ else_ ->
            firstThatRan [ then_, else_ ]

        Interpreter.Types.Case _ branches ->
            firstThatRan (List.map Tuple.second branches)

        _ ->
            Just (keyOf expression.region)


{-| The code of a function that was made in a call that was looked at: this one, or one around it.
-}
tracedBody : Interpreter.Types.Value -> Maybe Interpreter.Types.Code
tracedBody function =
    case function of
        Interpreter.Types.Function (Interpreter.Types.Closure { scope, code }) _ ->
            if scope.isOpened then
                Just code

            else
                Nothing

        _ ->
            Nothing


evaluate : Dict String Interpreter.Types.Value -> Interpreter.Types.Node -> Interpreter.Types.Scope -> Next -> State
evaluate globals node scope next =
    case node of
        Interpreter.Types.Literal value ->
            Give value next

        Interpreter.Types.Local name ->
            case Dict.get name scope.locals of
                Just value ->
                    Give value next

                Nothing ->
                    Paused (Failed ("There's no value for " ++ name))

        Interpreter.Types.Global { module_, name, fullName } ->
            case Dict.get fullName globals of
                Just value ->
                    Give value next

                Nothing ->
                    Paused (NeedsGlobal module_ name next)

        Interpreter.Types.Lambda code ->
            Give
                (Interpreter.Types.Function
                    (Interpreter.Types.Closure { name = "", code = code, scope = scope, siblings = [], loop = Nothing })
                    []
                )
                next

        Interpreter.Types.Call called arguments ->
            let
                calledScope : Interpreter.Types.Scope
                calledScope =
                    if isName called then
                        -- The call says it.
                        { scope | isOpened = False }

                    else
                        scope
            in
            case atOnce globals called calledScope of
                Just function ->
                    argumentsNext globals function arguments scope [] (keyOf called.region) next

                Nothing ->
                    Evaluate called calledScope (ArgumentsOf arguments scope (keyOf called.region) next)

        Interpreter.Types.Operator native first second ->
            case atOnce globals first scope of
                Just value ->
                    give globals value (OperatorRight native second scope next)

                Nothing ->
                    Evaluate first scope (OperatorRight native second scope next)

        Interpreter.Types.And first second ->
            Evaluate first scope (AndRight second scope next)

        Interpreter.Types.Or first second ->
            Evaluate first scope (OrRight second scope next)

        Interpreter.Types.If condition then_ else_ ->
            case atOnce globals condition scope of
                Just value ->
                    give globals value (Branch then_ else_ scope next)

                Nothing ->
                    Evaluate condition scope (Branch then_ else_ scope next)

        Interpreter.Types.Let parts body ->
            letNext parts body scope next

        Interpreter.Types.Case value branches ->
            case atOnce globals value scope of
                Just found ->
                    give globals found (Match branches scope next)

                Nothing ->
                    Evaluate value scope (Match branches scope next)

        Interpreter.Types.Access record field ->
            Evaluate record scope (FieldOf field next)

        Interpreter.Types.Update record fields ->
            Evaluate record scope (UpdateFields fields scope next)

        Interpreter.Types.RecordOf fields ->
            fieldsNext globals Dict.empty fields scope next

        Interpreter.Types.TupleOf items ->
            itemsNext globals IsTuple items scope [] next

        Interpreter.Types.ListOf items ->
            itemsNext globals IsList items scope [] next

        Interpreter.Types.Broken what ->
            Paused (Failed ("The debugger can't run " ++ what))


{-| What takes no steps to work out: names and fields. Nothing in the call that is looked at, where each
value is kept.
-}
atOnce :
    Dict String Interpreter.Types.Value
    -> Interpreter.Types.Expression
    -> Interpreter.Types.Scope
    -> Maybe Interpreter.Types.Value
atOnce globals expression scope =
    if scope.isOpened then
        Nothing

    else
        case expression.node of
            Interpreter.Types.Local name ->
                Dict.get name scope.locals

            Interpreter.Types.Literal value ->
                Just value

            Interpreter.Types.Global { fullName } ->
                Dict.get fullName globals

            Interpreter.Types.Access record field ->
                case atOnce globals record scope of
                    Just value ->
                        Interpreter.Native.access field value

                    Nothing ->
                        Nothing

            _ ->
                Nothing


isName : Interpreter.Types.Expression -> Bool
isName expression =
    case expression.node of
        Interpreter.Types.Global _ ->
            True

        Interpreter.Types.Local _ ->
            True

        _ ->
            False


letNext : List Interpreter.Types.LetPart -> Interpreter.Types.Expression -> Interpreter.Types.Scope -> Next -> State
letNext parts body scope next =
    case parts of
        (Interpreter.Types.LetValue pattern value) :: rest ->
            Evaluate value scope (Bind pattern rest body scope next)

        (Interpreter.Types.LetFunctions functions) :: rest ->
            letNext rest body { scope | locals = withSiblings functions scope } next

        [] ->
            Evaluate body scope next


withSiblings : List ( String, Interpreter.Types.Code ) -> Interpreter.Types.Scope -> Dict String Interpreter.Types.Value
withSiblings siblings scope =
    List.foldl
        (\( name, code ) locals ->
            Dict.insert
                name
                (Interpreter.Types.Function
                    (Interpreter.Types.Closure
                        { name = name, code = code, scope = scope, siblings = siblings, loop = Nothing }
                    )
                    []
                )
                locals
        )
        scope.locals
        siblings


fieldsNext :
    Dict String Interpreter.Types.Value
    -> Dict String Interpreter.Types.Value
    -> List ( String, Interpreter.Types.Expression )
    -> Interpreter.Types.Scope
    -> Next
    -> State
fieldsNext globals done fields scope next =
    case fields of
        ( name, value ) :: rest ->
            case atOnce globals value scope of
                Just found ->
                    fieldsNext globals (Dict.insert name found done) rest scope next

                Nothing ->
                    Evaluate value scope (FieldsLeft done name rest scope next)

        [] ->
            Give (Interpreter.Types.Record done) next


itemsNext :
    Dict String Interpreter.Types.Value
    -> IsList
    -> List Interpreter.Types.Expression
    -> Interpreter.Types.Scope
    -> List Interpreter.Types.Value
    -> Next
    -> State
itemsNext globals kind items scope done next =
    case items of
        item :: rest ->
            case atOnce globals item scope of
                Just found ->
                    itemsNext globals kind rest scope (found :: done) next

                Nothing ->
                    Evaluate item scope (ItemsLeft kind rest scope done next)

        [] ->
            Give
                (case kind of
                    IsList ->
                        Interpreter.Types.List (List.reverse done)

                    IsTuple ->
                        Interpreter.Types.Tuple (List.reverse done)
                )
                next


argumentsNext :
    Dict String Interpreter.Types.Value
    -> Interpreter.Types.Value
    -> List Interpreter.Types.Expression
    -> Interpreter.Types.Scope
    -> List Interpreter.Types.Value
    -> Key
    -> Next
    -> State
argumentsNext globals function arguments scope done key next =
    case arguments of
        argument :: rest ->
            case atOnce globals argument scope of
                Just found ->
                    argumentsNext globals function rest scope (found :: done) key next

                Nothing ->
                    Evaluate argument scope (ArgumentsLeft function rest scope done key next)

        [] ->
            if scope.isOpened then
                Paused (SawCall key function (List.reverse done) next)

            else
                Apply function (List.reverse done) next


give : Dict String Interpreter.Types.Value -> Interpreter.Types.Value -> Next -> State
give globals value next =
    case next of
        Done ->
            Paused (Ended value)

        Note key after ->
            Paused (SawValue key value after)

        KeepGlobal name after ->
            Paused (StoreGlobal name value after)

        GaveResult number after ->
            Paused (FoundResult number value after)

        ArgumentsOf arguments scope key after ->
            argumentsNext globals value arguments scope [] key after

        ArgumentsLeft function arguments scope done key after ->
            argumentsNext globals function arguments scope (value :: done) key after

        ApplyRest arguments after ->
            Apply value arguments after

        ApplyRestSeen body arguments after ->
            Paused (SawRest body value arguments after)

        OperatorRight native second scope after ->
            case atOnce globals second scope of
                Just found ->
                    Give found (OperatorBoth native value after)

                Nothing ->
                    Evaluate second scope (OperatorBoth native value after)

        OperatorBoth native first after ->
            case native.run [ first, value ] of
                Ok result ->
                    Give result after

                Err problem ->
                    if List.any Interpreter.Native.hasUnavailable [ first, value ] then
                        Give unavailable after

                    else
                        Paused (Failed (problem ++ " in " ++ native.name))

        AndRight second scope after ->
            case Interpreter.Native.look value of
                Interpreter.Types.Bool False ->
                    Give value after

                _ ->
                    if Interpreter.Native.isUnavailable value then
                        Give value after

                    else
                        Evaluate second scope after

        OrRight second scope after ->
            case Interpreter.Native.look value of
                Interpreter.Types.Bool True ->
                    Give value after

                _ ->
                    if Interpreter.Native.isUnavailable value then
                        Give value after

                    else
                        Evaluate second scope after

        Branch then_ else_ scope after ->
            case Interpreter.Native.look value of
                Interpreter.Types.Bool True ->
                    take then_ scope after

                Interpreter.Types.Bool False ->
                    take else_ scope after

                _ ->
                    if Interpreter.Native.isUnavailable value then
                        Give value after

                    else
                        Paused (Failed "The `if` got something else than a Bool")

        Bind pattern parts body scope after ->
            case bindAlways pattern value scope.locals of
                Just locals ->
                    letNext parts body { scope | locals = locals } after

                Nothing ->
                    Paused (Failed "A pattern in a `let` doesn't fit its value")

        Match branches scope after ->
            case matching (Interpreter.Native.look value) branches scope.locals of
                Fits locals body ->
                    take body { scope | locals = locals } after

                CantTell ->
                    Give unavailable after

                FitsNone ->
                    Paused (Failed ("The debugger can't look into " ++ unseen value ++ ", which a `case` does here"))

        FieldOf field after ->
            case Interpreter.Native.access field value of
                Just found ->
                    Give found after

                Nothing ->
                    if Interpreter.Native.isUnavailable value then
                        Give value after

                    else
                        Paused (Failed ("The debugger can't get ." ++ field ++ " of " ++ unseen value))

        UpdateFields fields scope after ->
            case Interpreter.Native.look value of
                Interpreter.Types.Record known ->
                    fieldsNext globals known fields scope after

                _ ->
                    if Interpreter.Native.isUnavailable value then
                        Give value after

                    else
                        Paused (Failed ("The debugger can't change a field of " ++ unseen value))

        FieldsLeft done name fields scope after ->
            fieldsNext globals (Dict.insert name value done) fields scope after

        ItemsLeft kind items scope done after ->
            itemsNext globals kind items scope (value :: done) after

        Looping loop after ->
            loopGave value loop after


{-| Starts a function of List, if its arguments are of the kind it takes.
-}
startLoop : Interpreter.Types.Loop -> List Interpreter.Types.Value -> Next -> Maybe State
startLoop kind arguments next =
    let
        fold : (List Interpreter.Types.Value -> List (List Interpreter.Types.Value)) -> Maybe State
        fold inOrder =
            case arguments of
                [ function, first, items ] ->
                    itemsOf items
                        |> Maybe.map
                            (\found ->
                                loopNext
                                    { kind = kind, function = function, left = inOrder found, done = [ first ] }
                                    next
                            )

                _ ->
                    Nothing

        each : Maybe State
        each =
            case arguments of
                [ function, items ] ->
                    itemsOf items
                        |> Maybe.map
                            (\found ->
                                loopNext
                                    { kind = kind
                                    , function = function
                                    , left = List.map List.singleton found
                                    , done = []
                                    }
                                    next
                            )

                [ function, items, others ] ->
                    Maybe.map2
                        (\found otherFound ->
                            loopNext
                                { kind = kind
                                , function = function
                                , left = List.map2 (\a b -> [ a, b ]) found otherFound
                                , done = []
                                }
                                next
                        )
                        (itemsOf items)
                        (itemsOf others)

                _ ->
                    Nothing
    in
    case kind of
        Interpreter.Types.FoldLoop ->
            fold (List.map List.singleton)

        Interpreter.Types.FoldFromEndLoop ->
            fold (List.foldl (\item found -> [ item ] :: found) [])

        Interpreter.Types.MapLoop ->
            each

        Interpreter.Types.FilterLoop ->
            each

        Interpreter.Types.AnyLoop ->
            each


itemsOf : Interpreter.Types.Value -> Maybe (List Interpreter.Types.Value)
itemsOf value =
    case value of
        Interpreter.Types.List items ->
            Just items

        Interpreter.Types.Shared _ ->
            case Interpreter.Native.look value of
                Interpreter.Types.List items ->
                    Just items

                _ ->
                    Nothing

        _ ->
            Nothing


loopNext : Loop -> Next -> State
loopNext loop next =
    let
        isFold : Bool
        isFold =
            loop.kind == Interpreter.Types.FoldLoop || loop.kind == Interpreter.Types.FoldFromEndLoop
    in
    case loop.left of
        arguments :: _ ->
            Apply loop.function
                (if isFold then
                    arguments ++ loop.done

                 else
                    arguments
                )
                (Looping loop next)

        [] ->
            Give
                (case loop.kind of
                    Interpreter.Types.AnyLoop ->
                        Interpreter.Types.Bool False

                    Interpreter.Types.MapLoop ->
                        Interpreter.Types.List (List.reverse loop.done)

                    Interpreter.Types.FilterLoop ->
                        Interpreter.Types.List (List.reverse loop.done)

                    Interpreter.Types.FoldLoop ->
                        List.head loop.done |> Maybe.withDefault unavailable

                    Interpreter.Types.FoldFromEndLoop ->
                        List.head loop.done |> Maybe.withDefault unavailable
                )
                next


{-| The function gave this for the first of those left.
-}
loopGave : Interpreter.Types.Value -> Loop -> Next -> State
loopGave value loop next =
    let
        rest : List (List Interpreter.Types.Value)
        rest =
            List.drop 1 loop.left

        ifBool : (Bool -> State) -> State
        ifBool then_ =
            case Interpreter.Native.look value of
                Interpreter.Types.Bool bool ->
                    then_ bool

                _ ->
                    if Interpreter.Native.isUnavailable value then
                        Give value next

                    else
                        Paused (Failed "The `if` got something else than a Bool")
    in
    case loop.kind of
        Interpreter.Types.MapLoop ->
            loopNext { loop | left = rest, done = value :: loop.done } next

        Interpreter.Types.FoldLoop ->
            loopNext { loop | left = rest, done = [ value ] } next

        Interpreter.Types.FoldFromEndLoop ->
            loopNext { loop | left = rest, done = [ value ] } next

        Interpreter.Types.FilterLoop ->
            ifBool
                (\isKept ->
                    loopNext
                        { loop
                            | left = rest
                            , done =
                                if isKept then
                                    List.concat (List.take 1 loop.left) ++ loop.done

                                else
                                    loop.done
                        }
                        next
                )

        Interpreter.Types.AnyLoop ->
            ifBool
                (\isFound ->
                    if isFound then
                        Give value next

                    else
                        loopNext { loop | left = rest } next
                )


take : Interpreter.Types.Expression -> Interpreter.Types.Scope -> Next -> State
take branch scope next =
    if scope.isOpened then
        Paused (TookBranch (keyOf branch.region) (Evaluate branch scope next))

    else
        Evaluate branch scope next


unseen : Interpreter.Types.Value -> String
unseen value =
    case Interpreter.Native.look value of
        Interpreter.Types.Function function _ ->
            Interpreter.Native.describe function

        _ ->
            Interpreter.Program.preview value


{-| What a `case`, an `if` or a function gives that needs a value that is gone (Inspect.unavailable): that
value again, so that the rest still runs.
-}
unavailable : Interpreter.Types.Value
unavailable =
    Interpreter.Types.Shared Inspect.unavailable


type Matching
    = Fits (Dict String Interpreter.Types.Value) Interpreter.Types.Expression
    | FitsNone
      -- It depends on a value that is gone.
    | CantTell


matching :
    Interpreter.Types.Value
    -> List ( Interpreter.Types.Pattern, Interpreter.Types.Expression )
    -> Dict String Interpreter.Types.Value
    -> Matching
matching value branches locals =
    case branches of
        ( pattern, body ) :: rest ->
            case bind pattern value locals of
                Just bound ->
                    Fits bound body

                Nothing ->
                    if needsUnavailable pattern value then
                        CantTell

                    else
                        matching value rest locals

        [] ->
            FitsNone


{-| SkipHaltCheck: a pattern has only so many inside each other.

Whether the pattern looks into a value that is gone.
-}
needsUnavailable : Interpreter.Types.Pattern -> Interpreter.Types.Value -> Bool
needsUnavailable pattern value =
    let
        -- Not if one of the others doesn't fit anyway.
        inAny : List Interpreter.Types.Pattern -> List Interpreter.Types.Value -> Bool
        inAny patterns values =
            List.map2 Tuple.pair patterns values
                |> List.filter (\( inner, item ) -> bind inner item Dict.empty == Nothing)
                |> (\misfits ->
                        not (List.isEmpty misfits) && List.all (\( inner, item ) -> needsUnavailable inner item) misfits
                   )
    in
    case pattern of
        Interpreter.Types.Anything ->
            False

        Interpreter.Types.Named _ ->
            False

        Interpreter.Types.Fields _ ->
            Interpreter.Native.isUnavailable value

        Interpreter.Types.Alias inner _ ->
            needsUnavailable inner value

        Interpreter.Types.TuplePattern patterns ->
            case Interpreter.Native.look value of
                Interpreter.Types.Tuple items ->
                    inAny patterns items

                _ ->
                    Interpreter.Native.isUnavailable value

        Interpreter.Types.ListPattern patterns ->
            case Interpreter.Native.look value of
                Interpreter.Types.List items ->
                    List.length patterns == List.length items && inAny patterns items

                _ ->
                    Interpreter.Native.isUnavailable value

        Interpreter.Types.ConsPattern first rest ->
            case Interpreter.Native.look value of
                Interpreter.Types.List (item :: items) ->
                    inAny [ first, rest ] [ item, Interpreter.Types.List items ]

                _ ->
                    Interpreter.Native.isUnavailable value

        Interpreter.Types.VariantPattern name patterns ->
            case Interpreter.Native.look value of
                Interpreter.Types.Variant variant arguments ->
                    variant == name && inAny patterns arguments

                _ ->
                    Interpreter.Native.isUnavailable value

        Interpreter.Types.LiteralPattern _ ->
            Interpreter.Native.isUnavailable value


{-| `bind` for a `let` or a function's argument, where the pattern always fits: what it names in a value that
is gone is gone too.
-}
bindAlways :
    Interpreter.Types.Pattern
    -> Interpreter.Types.Value
    -> Dict String Interpreter.Types.Value
    -> Maybe (Dict String Interpreter.Types.Value)
bindAlways pattern value locals =
    case bind pattern value locals of
        Just bound ->
            Just bound

        Nothing ->
            if needsUnavailable pattern value then
                Just (List.foldl (\name found -> Dict.insert name unavailable found) locals (namesIn pattern))

            else
                Nothing


namesIn : Interpreter.Types.Pattern -> List String
namesIn pattern =
    case pattern of
        Interpreter.Types.Anything ->
            []

        Interpreter.Types.Named name ->
            [ name ]

        Interpreter.Types.Fields fields ->
            fields

        Interpreter.Types.Alias inner name ->
            name :: namesIn inner

        Interpreter.Types.TuplePattern patterns ->
            List.concatMap namesIn patterns

        Interpreter.Types.ListPattern patterns ->
            List.concatMap namesIn patterns

        Interpreter.Types.ConsPattern first rest ->
            namesIn first ++ namesIn rest

        Interpreter.Types.VariantPattern _ patterns ->
            List.concatMap namesIn patterns

        Interpreter.Types.LiteralPattern _ ->
            []


argumentsAlways :
    List Interpreter.Types.Pattern
    -> List Interpreter.Types.Value
    -> Dict String Interpreter.Types.Value
    -> Maybe (Dict String Interpreter.Types.Value)
argumentsAlways patterns values locals =
    List.map2 Tuple.pair patterns values
        |> List.foldl (\( pattern, value ) found -> Maybe.andThen (bindAlways pattern value) found) (Just locals)


{-| The locals with those the pattern names, or Nothing if the value isn't like the pattern.
-}
bind :
    Interpreter.Types.Pattern
    -> Interpreter.Types.Value
    -> Dict String Interpreter.Types.Value
    -> Maybe (Dict String Interpreter.Types.Value)
bind pattern value locals =
    case pattern of
        Interpreter.Types.Anything ->
            Just locals

        Interpreter.Types.Named name ->
            Just (Dict.insert name value locals)

        Interpreter.Types.Fields fields ->
            bindFields fields value locals

        Interpreter.Types.Alias inner name ->
            bind inner value (Dict.insert name value locals)

        Interpreter.Types.TuplePattern patterns ->
            case Interpreter.Native.look value of
                Interpreter.Types.Tuple items ->
                    bindAll patterns items locals

                _ ->
                    Nothing

        Interpreter.Types.ListPattern patterns ->
            case Interpreter.Native.look value of
                Interpreter.Types.List items ->
                    bindAll patterns items locals

                _ ->
                    Nothing

        Interpreter.Types.ConsPattern first rest ->
            case Interpreter.Native.look value of
                Interpreter.Types.List (item :: items) ->
                    bind first item locals |> Maybe.andThen (bind rest (Interpreter.Types.List items))

                _ ->
                    Nothing

        Interpreter.Types.VariantPattern name patterns ->
            case Interpreter.Native.look value of
                Interpreter.Types.Variant variant arguments ->
                    if variant == name then
                        bindAll patterns arguments locals

                    else
                        Nothing

                _ ->
                    Nothing

        Interpreter.Types.LiteralPattern literal ->
            if Interpreter.Native.equal literal value then
                Just locals

            else
                Nothing


bindAll :
    List Interpreter.Types.Pattern
    -> List Interpreter.Types.Value
    -> Dict String Interpreter.Types.Value
    -> Maybe (Dict String Interpreter.Types.Value)
bindAll patterns values locals =
    case patterns of
        pattern :: restPatterns ->
            case values of
                value :: restValues ->
                    case bind pattern value locals of
                        Just bound ->
                            bindAll restPatterns restValues bound

                        Nothing ->
                            Nothing

                [] ->
                    Nothing

        [] ->
            if List.isEmpty values then
                Just locals

            else
                Nothing


bindFields :
    List String
    -> Interpreter.Types.Value
    -> Dict String Interpreter.Types.Value
    -> Maybe (Dict String Interpreter.Types.Value)
bindFields fields value locals =
    case fields of
        field :: rest ->
            case Interpreter.Native.access field value of
                Just found ->
                    bindFields rest value (Dict.insert field found locals)

                Nothing ->
                    Nothing

        [] ->
            Just locals


{-| The function with these arguments after those it has: run, or waiting for more.
-}
invoke : Bool -> Interpreter.Types.Value -> List Interpreter.Types.Value -> Next -> Result String State
invoke isOpened value new next =
    case value of
        Interpreter.Types.Function function had ->
            let
                arity : Int
                arity =
                    arityOf function

                count : Int
                count =
                    List.length had + List.length new
            in
            if count < arity then
                Ok (Give (Interpreter.Types.Function function (List.foldl (::) had new)) next)

            else
                let
                    arguments : List Interpreter.Types.Value
                    arguments =
                        List.foldl (::) new had

                    after : Next
                    after =
                        if count == arity then
                            next

                        else
                            case function of
                                Interpreter.Types.Closure { code } ->
                                    if isOpened then
                                        ApplyRestSeen code.body (List.drop arity arguments) next

                                    else
                                        ApplyRest (List.drop arity arguments) next

                                _ ->
                                    ApplyRest (List.drop arity arguments) next

                    now : List Interpreter.Types.Value
                    now =
                        if count == arity then
                            arguments

                        else
                            List.take arity arguments
                in
                case function of
                    Interpreter.Types.Closure { name, code, scope, siblings, loop } ->
                        let
                            run_ : () -> Result String State
                            run_ () =
                                case
                                    argumentsAlways
                                        code.parameters
                                        now
                                        (withSiblings siblings { scope | isOpened = False })
                                of
                                    Just locals ->
                                        Ok (Evaluate code.body { locals = locals, isOpened = isOpened } after)

                                    Nothing ->
                                        Err ("The debugger can't look into an argument of " ++ name)
                        in
                        case loop of
                            Just kind ->
                                if isOpened then
                                    run_ ()

                                else
                                    case startLoop kind now after of
                                        Just state ->
                                            Ok state

                                        Nothing ->
                                            run_ ()

                            Nothing ->
                                run_ ()

                    Interpreter.Types.Builtin native ->
                        case native.run now of
                            Ok result ->
                                Ok (Give result after)

                            Err problem ->
                                if List.any Interpreter.Native.hasUnavailable now then
                                    Ok (Give unavailable after)

                                else
                                    Err (problem ++ " in " ++ native.name)

                    Interpreter.Types.Constructor name _ ->
                        Ok (Give (Interpreter.Types.Variant name now) after)

                    Interpreter.Types.RecordConstructor fields ->
                        Ok (Give (Interpreter.Types.Record (List.map2 Tuple.pair fields now |> Dict.fromList)) after)

        _ ->
            if Interpreter.Native.isUnavailable value then
                Ok (Give unavailable next)

            else
                Err ("The debugger can't call " ++ Interpreter.Program.preview value)


arityOf : Interpreter.Types.Function -> Int
arityOf function =
    case function of
        Interpreter.Types.Closure { code } ->
            List.length code.parameters

        Interpreter.Types.Builtin { arity } ->
            arity

        Interpreter.Types.Constructor _ arity ->
            arity

        Interpreter.Types.RecordConstructor fields ->
            List.length fields
