module Rules.Check exposing (Interfaces, Problem, check, parse, typed)

{-| Makes the trees the code rules read: parsed only, or with the types eco's type checker
finds (Compiler.Checker.checkWithTypes).

eco's checker works on a tree of its own (Compiler.IR.Canonical), where the parentheses,
comments and layout are gone, so its types are matched to the source by region and kind of
node. Any node left without a type is an error here, so a rule never misses one.

-}

import Compiler.Canonicalize.Environment
import Compiler.Canonicalize.Environment.Foreign
import Compiler.Canonicalize.LocalEnvironment
import Compiler.Canonicalize.Type
import Compiler.Checker
import Compiler.Core.Annotation
import Compiler.Elm.ModuleName
import Compiler.Elm.Package
import Compiler.IR.Canonical
import Compiler.IR.Canonical.Interface
import Compiler.IR.Source
import Compiler.Parse.Module
import Compiler.Reporting.Result
import Data.Map
import Dict exposing (Dict)
import Rules.Ast
import Rules.FromSource


type alias Interfaces =
    Dict String Compiler.IR.Canonical.Interface.Interface


type alias Problem =
    Compiler.Checker.Problem


package : Compiler.Elm.Package.Name
package =
    Compiler.Checker.packageName "author" "project"


{-| The module's problems, for a text that doesn't parse or check.
-}
problems : Compiler.Checker.Result -> List Problem
problems result =
    case result.problems of
        [] ->
            [ { title = "NO TYPES"
              , region = Compiler.Core.Annotation.one
              , message = "The type checker finds no problem here, but the code rules couldn't get its types."
              }
            ]

        found ->
            found


{-| `text` (in one piece: Formatter.flat) as a tree without types.
-}
parse : String -> Result (List Problem) Rules.Ast.ParsedModule
parse text =
    case Rules.FromSource.parse text of
        Ok module_ ->
            Ok module_

        Err _ ->
            Err (problems (Compiler.Checker.check Rules.FromSource.projectType package Dict.empty text))


{-| `text` (in one piece: Formatter.flat) as a tree with types, and its interface, given those
of the modules it imports.
-}
check :
    Interfaces
    -> String
    -> Result (List Problem) ( Rules.Ast.CheckedModule, Compiler.IR.Canonical.Interface.Interface )
check interfaces text =
    let
        checked : Compiler.Checker.WithTypes
        checked =
            Compiler.Checker.checkWithTypes Rules.FromSource.projectType package interfaces text
    in
    case ( typed interfaces text checked, checked.result.interface ) of
        ( Just tree, Just interface ) ->
            Ok ( tree, interface )

        _ ->
            Err (problems checked.result)


{-| The tree with types, from what the type checker found in `text` with `interfaces`: nothing
if it isn't right.
-}
typed : Interfaces -> String -> Compiler.Checker.WithTypes -> Maybe Rules.Ast.CheckedModule
typed interfaces text checked =
    case ( checked.typed, checked.result.source ) of
        ( Just found, Just ((Compiler.IR.Source.Module sourceData) as source) ) ->
            let
                (Compiler.IR.Canonical.Module canonicalData) =
                    found.canonical
            in
            case
                Compiler.Reporting.Result.run
                    (Compiler.Canonicalize.Environment.Foreign.createInitialEnv
                        canonicalData.name
                        interfaces
                        sourceData.imports
                        |> Compiler.Reporting.Result.andThen (Compiler.Canonicalize.LocalEnvironment.add source)
                    )
            of
                Ok ( env, _, _ ) ->
                    typedModule env
                        (addDecls
                            canonicalData.decls
                            { exprs = Dict.empty
                            , patterns = Dict.empty
                            , annotations = checked.result.annotations
                            , typeOf = found.typeOf
                            }
                        )
                        text
                        found.parsed

                Err _ ->
                    Nothing

        _ ->
            Nothing


typedModule :
    Compiler.Canonicalize.Environment.Env
    -> Nodes
    -> String
    -> Compiler.Parse.Module.Module
    -> Maybe Rules.Ast.CheckedModule
typedModule env nodes text module_ =
    let
        tree : Rules.Ast.Module Rules.Ast.Region (Maybe Rules.Ast.Typed)
        tree =
            Rules.FromSource.convert
                { expr = \kind region -> Dict.get ( exprKind kind, regionKey region ) nodes.exprs
                , pattern = \kind region -> Dict.get ( patternKind kind, regionKey region ) nodes.patterns
                , annotation = Maybe.map (\tipe -> { tipe = \() -> tipe, origin = typeOrigin tipe, scheme = Nothing })
                , resolve =
                    \tipe ->
                        Compiler.Canonicalize.Type.canonicalize env tipe
                            |> Compiler.Reporting.Result.run
                            |> Result.toMaybe
                }
                text
                module_
    in
    if List.all (\declaration -> List.all isTyped (Rules.Ast.infos declaration)) tree.declarations then
        Just
            (Rules.Ast.mapModule
                { region = identity
                , info =
                    \_ ->
                        Maybe.withDefault
                            { tipe = \() -> Compiler.IR.Canonical.TUnit, origin = Rules.Ast.Local, scheme = Nothing }
                , reference = \_ _ reference -> reference
                , expr = \_ -> Nothing
                }
                tree
            )

    else
        Nothing


isTyped : Maybe Rules.Ast.Typed -> Bool
isTyped info =
    case info of
        Just _ ->
            True

        Nothing ->
            False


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

    -- Of the module's own top level values.
    , annotations : Dict String (Compiler.IR.Canonical.Annotation String)

    -- By eco's number for the node.
    , typeOf : Int -> Maybe (() -> Compiler.IR.Canonical.Type String)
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


addExprNode :
    Rules.FromSource.ExprKind
    -> Rules.Ast.Origin
    -> Maybe (Compiler.IR.Canonical.Type String)
    -> Compiler.Core.Annotation.Region
    -> Int
    -> Nodes
    -> Nodes
addExprNode kind origin scheme region id nodes =
    case nodes.typeOf id of
        Just tipe ->
            -- A `let` with several groups of definitions is a node for each, all with the type of
            -- its body.
            { nodes
                | exprs =
                    Dict.insert
                        ( exprKind kind, regionKey region )
                        { tipe = tipe, origin = origin, scheme = scheme }
                        nodes.exprs
            }

        Nothing ->
            nodes


addPatternNode :
    Rules.FromSource.PatternKind
    -> Rules.Ast.Origin
    -> Compiler.Core.Annotation.Region
    -> Int
    -> Nodes
    -> Nodes
addPatternNode kind origin region id nodes =
    case nodes.typeOf id of
        Just tipe ->
            { nodes
                | patterns =
                    Dict.insert
                        ( patternKind kind, regionKey region )
                        { tipe = tipe, origin = origin, scheme = Nothing }
                        nodes.patterns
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


schemeOf : Compiler.IR.Canonical.Annotation String -> Compiler.IR.Canonical.Type String
schemeOf (Compiler.IR.Canonical.Forall _ tipe) =
    tipe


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
            addExprNode kind Rules.Ast.Local Nothing region info.id nodes

        name : Rules.Ast.Origin -> Maybe (Compiler.IR.Canonical.Annotation String) -> Nodes
        name origin annotation =
            addExprNode Rules.FromSource.NameKind origin (Maybe.map schemeOf annotation) region info.id nodes
    in
    case info.node of
        Compiler.IR.Canonical.VarLocal _ ->
            name Rules.Ast.Local Nothing

        Compiler.IR.Canonical.VarTopLevel home topLevel ->
            name (Rules.Ast.DefinedIn (rawName home)) (Dict.get topLevel nodes.annotations)

        Compiler.IR.Canonical.VarKernel kernel module_ _ ->
            name (Rules.Ast.DefinedIn (kernel ++ ".Kernel." ++ module_)) Nothing

        Compiler.IR.Canonical.VarForeign home _ annotation ->
            name (Rules.Ast.DefinedIn (rawName home)) (Just annotation)

        Compiler.IR.Canonical.VarCtor _ home _ _ annotation ->
            name (constructorOrigin home annotation) (Just annotation)

        Compiler.IR.Canonical.VarDebug _ _ _ ->
            name (Rules.Ast.DefinedIn "Debug") Nothing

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
                (List.foldl
                    (\( condition, then_ ) soFar -> addExpr then_ (addExpr condition soFar))
                    (add Rules.FromSource.IfKind)
                    branches
                )

        Compiler.IR.Canonical.Let def body ->
            addExpr body (addDef def (add Rules.FromSource.LetKind))

        Compiler.IR.Canonical.LetRec defs body ->
            addExpr body (List.foldl addDef (add Rules.FromSource.LetKind) defs)

        Compiler.IR.Canonical.LetDestruct pattern value body ->
            addExpr body (addExpr value (addPattern pattern (add Rules.FromSource.LetKind)))

        Compiler.IR.Canonical.Case subject branches ->
            List.foldl
                (\(Compiler.IR.Canonical.CaseBranch pattern body) soFar -> addExpr body (addPattern pattern soFar))
                (addExpr subject (add Rules.FromSource.CaseKind))
                branches

        Compiler.IR.Canonical.Accessor _ ->
            add Rules.FromSource.AccessorKind

        Compiler.IR.Canonical.Access record _ ->
            addExpr record (add Rules.FromSource.AccessKind)

        Compiler.IR.Canonical.Update record fields ->
            Data.Map.foldl
                (\_ (Compiler.IR.Canonical.FieldUpdate _ value) -> addExpr value)
                (addExpr record (add Rules.FromSource.UpdateKind))
                fields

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
