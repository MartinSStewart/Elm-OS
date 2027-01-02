module Interpreter.Program exposing (Global(..), Program, global, preview, program, store)

{-| The program the interpreter runs: the text of its modules, and what has been made of them so far.
A module is only parsed once something in it is used.
-}

import Dict exposing (Dict)
import Inspect
import Interpreter.Native
import Interpreter.Syntax
import Interpreter.Types


type alias Program =
    { -- The text of a module by its name.
      source : String -> Maybe String
    , modules : Dict String Interpreter.Syntax.Module

    -- Top-level values and functions by module and name, such as "Paint.onClick".
    , globals : Dict String Interpreter.Types.Value

    -- The functions it calls in the running program, rather than going through their code.
    , calls : Inspect.Calls
    }


type Global
    = Known Program Interpreter.Types.Value
      -- A value without arguments, to be worked out and then kept with `store`.
    | ToEvaluate Program Interpreter.Types.Expression
    | Missing String


program : (String -> Maybe String) -> Program
program source =
    { source = source, modules = Dict.empty, globals = Dict.empty, calls = Inspect.noCalls }


store : String -> Interpreter.Types.Value -> Program -> Program
store name value before =
    { before | globals = Dict.insert name value before.globals }


preview : Interpreter.Types.Value -> String
preview value =
    Inspect.preview (Interpreter.Native.toInspect value)


{-| A value or function by its module and name.
-}
global : String -> String -> Program -> Global
global moduleName name before =
    let
        fullName : String
        fullName =
            moduleName ++ "." ++ name

        known : Program -> Interpreter.Types.Value -> Global
        known after value =
            Known (store fullName value after) value
    in
    case Interpreter.Native.native fullName of
        Just native ->
            if native.arity == 0 then
                case native.run [] of
                    Ok value ->
                        known before value

                    Err problem ->
                        Missing problem

            else
                known before (Interpreter.Types.Function (Interpreter.Types.Builtin native) [])

        Nothing ->
            case loadModule maxDepth moduleName before of
                Err problem ->
                    Missing problem

                Ok ( after, module_ ) ->
                    case Dict.get name module_.values of
                        Just value ->
                            let
                                code : Interpreter.Types.Code
                                code =
                                    Interpreter.Syntax.code module_ value
                            in
                            if List.isEmpty code.parameters then
                                ToEvaluate after code.body

                            else
                                known after
                                    (Interpreter.Types.Function
                                        (Interpreter.Types.Closure
                                            { name = fullName
                                            , code = code
                                            , scope = { locals = Dict.empty, isOpened = False }
                                            , siblings = []
                                            , loop = loopOf fullName
                                            }
                                        )
                                        []
                                    )

                        Nothing ->
                            case Dict.get name module_.constructors of
                                Just (Interpreter.Syntax.VariantOf 0) ->
                                    known after (Interpreter.Types.Variant name [])

                                Just (Interpreter.Syntax.VariantOf arity) ->
                                    known
                                        after
                                        (Interpreter.Types.Function (Interpreter.Types.Constructor name arity) [])

                                Just (Interpreter.Syntax.RecordOf fields) ->
                                    known
                                        after
                                        (Interpreter.Types.Function (Interpreter.Types.RecordConstructor fields) [])

                                Nothing ->
                                    Missing ("The debugger can't run " ++ fullName)


loopOf : String -> Maybe Interpreter.Types.Loop
loopOf fullName =
    case fullName of
        "List.map" ->
            Just Interpreter.Types.MapLoop

        "List.map2" ->
            Just Interpreter.Types.MapLoop

        "List.foldl" ->
            Just Interpreter.Types.FoldLoop

        "List.foldr" ->
            Just Interpreter.Types.FoldFromEndLoop

        "List.filter" ->
            Just Interpreter.Types.FilterLoop

        "List.any" ->
            Just Interpreter.Types.AnyLoop

        _ ->
            Nothing


{-| How many modules can import one another in a row, more than there are.
-}
maxDepth : Int
maxDepth =
    10000


loadModule : Int -> String -> Program -> Result String ( Program, Interpreter.Syntax.Module )
loadModule stepsLeft name before =
    if stepsLeft <= 0 then
        Err ("The modules that " ++ name ++ " needs go too deep")

    else
        case Dict.get name before.modules of
            Just module_ ->
                Ok ( before, module_ )

            Nothing ->
                case before.source name of
                    Nothing ->
                        Err ("The debugger has no source code for the module " ++ name)

                    Just text ->
                        case Interpreter.Syntax.load (\other -> Dict.get other before.modules) name text of
                            Ok module_ ->
                                Ok ( { before | modules = Dict.insert name module_ before.modules }, module_ )

                            Err [] ->
                                Err ("The source code of the module " ++ name ++ " doesn't parse")

                            Err needed ->
                                loadAll (stepsLeft - 1) needed before
                                    |> Result.andThen (loadModule (stepsLeft - 1) name)


loadAll : Int -> List String -> Program -> Result String Program
loadAll stepsLeft names before =
    if stepsLeft <= 0 then
        Ok before

    else
        case names of
            name :: rest ->
                loadModule (stepsLeft - 1) name before |> Result.andThen (\( after, _ ) -> loadAll stepsLeft rest after)

            [] ->
                Ok before
