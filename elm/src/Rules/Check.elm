module Rules.Check exposing (Interfaces, Problem, check, parse)

{-| Makes the trees the code rules read: parsed only, or with the types eco's type checker
finds (Compiler.Checker does the same check without keeping them).

eco's checker works on a tree of its own (Compiler.IR.Canonical), where the parentheses,
comments and layout are gone, so its types are matched to the source by region and kind of
node. Any node left without a type is an error here, so a rule never misses one.

-}

import Array
import Compiler.Canonicalize.Environment
import Compiler.Canonicalize.Environment.Foreign
import Compiler.Canonicalize.LocalEnvironment
import Compiler.Canonicalize.Module
import Compiler.Canonicalize.Type
import Compiler.Checker
import Compiler.Core.Annotation
import Compiler.Elm.ModuleName
import Compiler.Elm.Package
import Compiler.IR.Canonical
import Compiler.IR.Canonical.Interface
import Compiler.IR.Source
import Compiler.Lexer.Primitives
import Compiler.Parse.Error
import Compiler.Parse.Module
import Compiler.Reporting.Result
import Compiler.Type.Constrain.Typed.Module
import Compiler.Type.Solve
import Compiler.Type.State.IO
import Compiler.Type.Type
import Data.Map
import Dict exposing (Dict)
import Rules.Ast
import Rules.FromSource


type alias Interfaces =
    Dict String Compiler.IR.Canonical.Interface.Interface


type alias Problem =
    Compiler.Checker.Problem


projectType : Compiler.Parse.Module.ProjectType
projectType =
    Compiler.Parse.Module.Application


package : Compiler.Elm.Package.Name
package =
    Compiler.Checker.packageName "author" "project"


parseSource : String -> Result Compiler.Parse.Error.Module Compiler.Parse.Module.Module
parseSource text =
    Compiler.Lexer.Primitives.fromByteStringWithRows (Compiler.Parse.Module.chompModule projectType) Compiler.Parse.Error.ModuleBadEnd text


{-| The module's problems, for a text that doesn't parse or check.
-}
problems : Interfaces -> String -> List Problem
problems interfaces text =
    case (Compiler.Checker.check projectType package interfaces text).problems of
        [] ->
            [ { title = "NO TYPES", region = Compiler.Core.Annotation.one, message = "The type checker finds no problem here, but the code rules couldn't get its types." } ]

        found ->
            found


{-| `text` (in one piece: Formatter.flat) as a tree without types.
-}
parse : String -> Result (List Problem) Rules.Ast.ParsedModule
parse text =
    case parseSource text of
        Ok module_ ->
            Ok
                (Rules.FromSource.convert
                    { expr = \_ _ -> (), pattern = \_ _ -> (), annotation = \_ -> (), resolve = \_ -> Nothing }
                    text
                    module_
                )

        Err _ ->
            Err (problems Dict.empty text)


{-| `text` (in one piece: Formatter.flat) as a tree with types, and its interface, given those
of the modules it imports.
-}
check : Interfaces -> String -> Result (List Problem) ( Rules.Ast.CheckedModule, Compiler.IR.Canonical.Interface.Interface )
check interfaces text =
    let
        parsed : Result Compiler.Parse.Error.Module Compiler.Parse.Module.Module
        parsed =
            parseSource text
    in
    case ( parsed, Compiler.Parse.Module.checkParsed projectType parsed ) of
        ( Ok module_, Ok source ) ->
            if importsKnown interfaces source then
                case checkSource interfaces text module_ source of
                    Just checked ->
                        Ok checked

                    Nothing ->
                        Err (problems interfaces text)

            else
                Err (problems interfaces text)

        _ ->
            Err (problems interfaces text)


{-| eco's canonicalizer needs an interface for each import.
-}
importsKnown : Interfaces -> Compiler.IR.Source.Module -> Bool
importsKnown interfaces (Compiler.IR.Source.Module source) =
    List.all (\import_ -> Dict.member (Compiler.IR.Source.getImportName import_) interfaces) source.imports


checkSource :
    Interfaces
    -> String
    -> Compiler.Parse.Module.Module
    -> Compiler.IR.Source.Module
    -> Maybe ( Rules.Ast.CheckedModule, Compiler.IR.Canonical.Interface.Interface )
checkSource interfaces text module_ ((Compiler.IR.Source.Module sourceData) as source) =
    case
        ( Compiler.Reporting.Result.run (Compiler.Canonicalize.Module.canonicalize package interfaces source)
        , Compiler.Reporting.Result.run
            (Compiler.Canonicalize.Environment.Foreign.createInitialEnv (Compiler.Elm.ModuleName.Canonical package (Compiler.IR.Source.getName source)) interfaces sourceData.imports
                |> Compiler.Reporting.Result.andThen (Compiler.Canonicalize.LocalEnvironment.add source)
            )
        )
    of
        ( Ok ((Compiler.IR.Canonical.Module canonicalData) as canonical), Ok ( env, _, _ ) ) ->
            let
                ( solved, types ) =
                    Compiler.Type.Constrain.Typed.Module.constrainRecording canonical
                        |> Compiler.Type.State.IO.andThen
                            (\( constraint, nodeIds ) ->
                                Compiler.Type.Solve.run constraint
                                    |> Compiler.Type.State.IO.andThen
                                        (\answer ->
                                            Array.toIndexedList nodeIds.mapping
                                                |> List.filterMap (\( id, variable ) -> Maybe.map (Tuple.pair id) variable)
                                                |> Compiler.Type.Type.toCanTypes
                                                |> Compiler.Type.State.IO.map (\found -> ( answer, Dict.fromList found ))
                                        )
                            )
                        |> Compiler.Type.State.IO.unsafePerformIO
            in
            case solved of
                Ok annotations ->
                    typedModule env (addDecls canonicalData.decls { exprs = Dict.empty, patterns = Dict.empty, types = types }) text module_
                        |> Maybe.map
                            (\tree -> ( tree, Compiler.IR.Canonical.Interface.fromModule package canonical annotations ))

                Err _ ->
                    Nothing

        _ ->
            Nothing


typedModule : Compiler.Canonicalize.Environment.Env -> Nodes -> String -> Compiler.Parse.Module.Module -> Maybe Rules.Ast.CheckedModule
typedModule env nodes text module_ =
    let
        tree : Rules.Ast.Module Rules.Ast.Region (Maybe Rules.Ast.Typed)
        tree =
            Rules.FromSource.convert
                { expr = \kind region -> Dict.get ( exprKind kind, regionKey region ) nodes.exprs
                , pattern = \kind region -> Dict.get ( patternKind kind, regionKey region ) nodes.patterns
                , annotation = Maybe.map (\tipe -> { tipe = tipe, origin = typeOrigin tipe })
                , resolve = \tipe -> Compiler.Canonicalize.Type.canonicalize env tipe |> Compiler.Reporting.Result.run |> Result.toMaybe
                }
                text
                module_
    in
    if List.all (\declaration -> List.all (\info -> info /= Nothing) (Rules.Ast.infos declaration)) tree.declarations then
        Just
            (Rules.Ast.mapModule
                { region = identity
                , info = Maybe.withDefault { tipe = Compiler.IR.Canonical.TUnit, origin = Rules.Ast.Local }
                , reference = \_ _ reference -> reference
                , expr = \_ -> Nothing
                }
                tree
            )

    else
        Nothing


typeOrigin : Compiler.IR.Canonical.Type String -> Rules.Ast.Origin
typeOrigin tipe =
    case tipe of
        Compiler.IR.Canonical.TType home _ _ ->
            Rules.Ast.DefinedIn (rawName home)

        Compiler.IR.Canonical.TAlias home _ _ _ ->
            Rules.Ast.DefinedIn (rawName home)

        _ ->
            Rules.Ast.Local


rawName : Compiler.Elm.ModuleName.Canonical -> String
rawName (Compiler.Elm.ModuleName.Canonical _ name) =
    name



-- THE TYPE CHECKER'S NODES


type alias Key =
    ( Int, ( ( Int, Int ), ( Int, Int ) ) )


type alias Nodes =
    { exprs : Dict Key Rules.Ast.Typed
    , patterns : Dict Key Rules.Ast.Typed

    -- By eco's number for the node.
    , types : Dict Int (Compiler.IR.Canonical.Type String)
    }


regionKey : Compiler.Core.Annotation.Region -> ( ( Int, Int ), ( Int, Int ) )
regionKey (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startRow startColumn) (Compiler.Core.Annotation.Position endRow endColumn)) =
    ( ( startRow, startColumn ), ( endRow, endColumn ) )


exprKind : Rules.FromSource.ExprKind -> Int
exprKind kind =
    case kind of
        Rules.FromSource.CharKind ->
            0

        Rules.FromSource.StringKind ->
            1

        Rules.FromSource.IntKind ->
            2

        Rules.FromSource.FloatKind ->
            3

        Rules.FromSource.NameKind ->
            4

        Rules.FromSource.OperatorFunctionKind ->
            5

        Rules.FromSource.NegateKind ->
            6

        Rules.FromSource.OperatorsKind ->
            7

        Rules.FromSource.LambdaKind ->
            8

        Rules.FromSource.CallKind ->
            9

        Rules.FromSource.IfKind ->
            10

        Rules.FromSource.LetKind ->
            11

        Rules.FromSource.CaseKind ->
            12

        Rules.FromSource.AccessorKind ->
            13

        Rules.FromSource.AccessKind ->
            14

        Rules.FromSource.UpdateKind ->
            15

        Rules.FromSource.RecordKind ->
            16

        Rules.FromSource.ListKind ->
            17

        Rules.FromSource.UnitKind ->
            18

        Rules.FromSource.TupleKind ->
            19

        Rules.FromSource.ShaderKind ->
            20

        Rules.FromSource.UnparsedKind ->
            21


patternKind : Rules.FromSource.PatternKind -> Int
patternKind kind =
    case kind of
        Rules.FromSource.AnythingPatternKind ->
            0

        Rules.FromSource.VariablePatternKind ->
            1

        Rules.FromSource.RecordPatternKind ->
            2

        Rules.FromSource.AsPatternKind ->
            3

        Rules.FromSource.UnitPatternKind ->
            4

        Rules.FromSource.TuplePatternKind ->
            5

        Rules.FromSource.ConstructorPatternKind ->
            6

        Rules.FromSource.ListPatternKind ->
            7

        Rules.FromSource.ConsPatternKind ->
            8

        Rules.FromSource.CharPatternKind ->
            9

        Rules.FromSource.StringPatternKind ->
            10

        Rules.FromSource.IntPatternKind ->
            11

        Rules.FromSource.UnparsedPatternKind ->
            12


addExprNode : Rules.FromSource.ExprKind -> Rules.Ast.Origin -> Compiler.Core.Annotation.Region -> Int -> Nodes -> Nodes
addExprNode kind origin region id nodes =
    case Dict.get id nodes.types of
        Just tipe ->
            -- A `let` with several groups of definitions is a node for each, all with the type of
            -- its body.
            { nodes | exprs = Dict.insert ( exprKind kind, regionKey region ) { tipe = tipe, origin = origin } nodes.exprs }

        Nothing ->
            nodes


addPatternNode : Rules.FromSource.PatternKind -> Rules.Ast.Origin -> Compiler.Core.Annotation.Region -> Int -> Nodes -> Nodes
addPatternNode kind origin region id nodes =
    case Dict.get id nodes.types of
        Just tipe ->
            { nodes
                | patterns =
                    Dict.insert ( patternKind kind, regionKey region ) { tipe = tipe, origin = origin } nodes.patterns
            }

        Nothing ->
            nodes


addDecls : Compiler.IR.Canonical.Decls -> Nodes -> Nodes
addDecls decls nodes =
    case decls of
        Compiler.IR.Canonical.Declare def rest ->
            addDecls rest (addDef def nodes)

        Compiler.IR.Canonical.DeclareRec def defs rest ->
            addDecls rest (List.foldl addDef nodes (def :: defs))

        Compiler.IR.Canonical.SaveTheEnvironment ->
            nodes


addDef : Compiler.IR.Canonical.Def -> Nodes -> Nodes
addDef def nodes =
    case def of
        Compiler.IR.Canonical.Def _ arguments body ->
            addExpr body (List.foldl addPattern nodes arguments)

        Compiler.IR.Canonical.TypedDef _ _ arguments body _ ->
            addExpr body (List.foldl (\( argument, _ ) -> addPattern argument) nodes arguments)


{-| Where a constructor is from, given the type its annotation says it makes: a record alias's
makes a record.
-}
constructorOrigin : Compiler.Elm.ModuleName.Canonical -> Compiler.IR.Canonical.Annotation String -> Rules.Ast.Origin
constructorOrigin home (Compiler.IR.Canonical.Forall _ tipe) =
    case resultType tipe of
        Compiler.IR.Canonical.TType _ typeName _ ->
            Rules.Ast.ConstructorOf { moduleName = rawName home, typeName = typeName }

        _ ->
            Rules.Ast.DefinedIn (rawName home)


resultType : Compiler.IR.Canonical.Type String -> Compiler.IR.Canonical.Type String
resultType tipe =
    case tipe of
        Compiler.IR.Canonical.TLambda _ _ result ->
            resultType result

        _ ->
            tipe


addExpr : Compiler.IR.Canonical.Expr -> Nodes -> Nodes
addExpr (Compiler.Core.Annotation.At region info) nodes =
    let
        add : Rules.FromSource.ExprKind -> Nodes
        add kind =
            addExprNode kind Rules.Ast.Local region info.id nodes

        name : Rules.Ast.Origin -> Nodes
        name origin =
            addExprNode Rules.FromSource.NameKind origin region info.id nodes
    in
    case info.node of
        Compiler.IR.Canonical.VarLocal _ ->
            name Rules.Ast.Local

        Compiler.IR.Canonical.VarTopLevel home _ ->
            name (Rules.Ast.DefinedIn (rawName home))

        Compiler.IR.Canonical.VarKernel kernel module_ _ ->
            name (Rules.Ast.DefinedIn (kernel ++ ".Kernel." ++ module_))

        Compiler.IR.Canonical.VarForeign home _ _ ->
            name (Rules.Ast.DefinedIn (rawName home))

        Compiler.IR.Canonical.VarCtor _ home _ _ annotation ->
            name (constructorOrigin home annotation)

        Compiler.IR.Canonical.VarDebug _ _ _ ->
            name (Rules.Ast.DefinedIn "Debug")

        Compiler.IR.Canonical.VarOperator _ _ _ _ ->
            add Rules.FromSource.OperatorFunctionKind

        Compiler.IR.Canonical.Chr _ ->
            add Rules.FromSource.CharKind

        Compiler.IR.Canonical.Str _ ->
            add Rules.FromSource.StringKind

        Compiler.IR.Canonical.Int _ ->
            add Rules.FromSource.IntKind

        Compiler.IR.Canonical.Float _ ->
            add Rules.FromSource.FloatKind

        Compiler.IR.Canonical.List items ->
            List.foldl addExpr (add Rules.FromSource.ListKind) items

        Compiler.IR.Canonical.Negate inner ->
            addExpr inner (add Rules.FromSource.NegateKind)

        Compiler.IR.Canonical.Binop _ _ _ _ left right ->
            addExpr right (addExpr left (add Rules.FromSource.OperatorsKind))

        Compiler.IR.Canonical.Lambda arguments body ->
            addExpr body (List.foldl addPattern (add Rules.FromSource.LambdaKind) arguments)

        Compiler.IR.Canonical.Call function arguments ->
            List.foldl addExpr (addExpr function (add Rules.FromSource.CallKind)) arguments

        Compiler.IR.Canonical.If branches else_ ->
            addExpr else_
                (List.foldl (\( condition, then_ ) soFar -> addExpr then_ (addExpr condition soFar)) (add Rules.FromSource.IfKind) branches)

        Compiler.IR.Canonical.Let def body ->
            addExpr body (addDef def (add Rules.FromSource.LetKind))

        Compiler.IR.Canonical.LetRec defs body ->
            addExpr body (List.foldl addDef (add Rules.FromSource.LetKind) defs)

        Compiler.IR.Canonical.LetDestruct pattern value body ->
            addExpr body (addExpr value (addPattern pattern (add Rules.FromSource.LetKind)))

        Compiler.IR.Canonical.Case subject branches ->
            List.foldl (\(Compiler.IR.Canonical.CaseBranch pattern body) soFar -> addExpr body (addPattern pattern soFar))
                (addExpr subject (add Rules.FromSource.CaseKind))
                branches

        Compiler.IR.Canonical.Accessor _ ->
            add Rules.FromSource.AccessorKind

        Compiler.IR.Canonical.Access record _ ->
            addExpr record (add Rules.FromSource.AccessKind)

        Compiler.IR.Canonical.Update record fields ->
            Data.Map.foldl (\_ (Compiler.IR.Canonical.FieldUpdate _ value) -> addExpr value) (addExpr record (add Rules.FromSource.UpdateKind)) fields

        Compiler.IR.Canonical.Record fields ->
            Data.Map.foldl (\_ value -> addExpr value) (add Rules.FromSource.RecordKind) fields

        Compiler.IR.Canonical.Unit ->
            add Rules.FromSource.UnitKind

        Compiler.IR.Canonical.Tuple first second third ->
            List.foldl addExpr (add Rules.FromSource.TupleKind) (first :: second :: listOf third)

        Compiler.IR.Canonical.Shader _ _ ->
            add Rules.FromSource.ShaderKind

        Compiler.IR.Canonical.Hole ->
            add Rules.FromSource.UnparsedKind


listOf : Maybe a -> List a
listOf maybe =
    case maybe of
        Just item ->
            [ item ]

        Nothing ->
            []


addPattern : Compiler.IR.Canonical.Pattern -> Nodes -> Nodes
addPattern (Compiler.Core.Annotation.At region info) nodes =
    let
        add : Rules.FromSource.PatternKind -> Nodes
        add kind =
            addPatternNode kind Rules.Ast.Local region info.id nodes
    in
    case info.node of
        Compiler.IR.Canonical.PAnything ->
            add Rules.FromSource.AnythingPatternKind

        Compiler.IR.Canonical.PVar _ ->
            add Rules.FromSource.VariablePatternKind

        Compiler.IR.Canonical.PRecord _ ->
            add Rules.FromSource.RecordPatternKind

        Compiler.IR.Canonical.PAlias inner _ ->
            addPattern inner (add Rules.FromSource.AsPatternKind)

        Compiler.IR.Canonical.PUnit ->
            add Rules.FromSource.UnitPatternKind

        Compiler.IR.Canonical.PTuple first second third ->
            List.foldl addPattern (add Rules.FromSource.TuplePatternKind) (first :: second :: listOf third)

        Compiler.IR.Canonical.PList items ->
            List.foldl addPattern (add Rules.FromSource.ListPatternKind) items

        Compiler.IR.Canonical.PCons first rest ->
            addPattern rest (addPattern first (add Rules.FromSource.ConsPatternKind))

        Compiler.IR.Canonical.PBool _ _ ->
            addPatternNode Rules.FromSource.ConstructorPatternKind
                (Rules.Ast.ConstructorOf { moduleName = "Basics", typeName = "Bool" })
                region
                info.id
                nodes

        Compiler.IR.Canonical.PChr _ ->
            add Rules.FromSource.CharPatternKind

        Compiler.IR.Canonical.PStr _ _ ->
            add Rules.FromSource.StringPatternKind

        Compiler.IR.Canonical.PInt _ ->
            add Rules.FromSource.IntPatternKind

        Compiler.IR.Canonical.PCtor constructor ->
            List.foldl (\(Compiler.IR.Canonical.PatternCtorArg _ _ argument) -> addPattern argument)
                (addPatternNode Rules.FromSource.ConstructorPatternKind
                    (Rules.Ast.ConstructorOf { moduleName = rawName constructor.home, typeName = constructor.type_ })
                    region
                    info.id
                    nodes
                )
                constructor.args
