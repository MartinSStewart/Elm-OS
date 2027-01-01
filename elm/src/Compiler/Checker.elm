module Compiler.Checker exposing (FieldSite, Problem, RecordType, Result, Typed, WithTypes, check, checkDeclarations, checkWithTypes, decodeInterface, encodeInterface, fieldSites, packageName)

import Array exposing (Array)
import Bytes.Decode
import Bytes.Encode
import Compiler.Canonicalize.Error as CanonicalizeError
import Compiler.Canonicalize.ImportError as ImportError
import Compiler.Canonicalize.Module as Canonicalize
import Compiler.Core.Annotation as A
import Compiler.Core.Name as Name
import Compiler.Elm.ModuleName as ModuleName
import Compiler.Elm.Package as Pkg
import Compiler.IR.Canonical as Can
import Compiler.IR.Canonical.Interface as I
import Compiler.IR.Source as Src
import Compiler.IR.Typed.TypeVars as Vars
import Compiler.Lexer.Primitives as P
import Compiler.Nitpick.Error as PatternError
import Compiler.Nitpick.PatternMatches as PatternMatches
import Compiler.Parse.Declaration as Declaration
import Compiler.Parse.Error as SyntaxError
import Compiler.Parse.Module as Parse
import Compiler.Reporting.Doc as D
import Compiler.Reporting.Render.Code as Code
import Compiler.Reporting.Render.Type.Localizer as Localizer
import Compiler.Reporting.Report as Report
import Compiler.Reporting.Result as ReportingResult
import Compiler.Type.Constrain.Erased.Module as TypeErased
import Compiler.Type.Constrain.Typed.Module as TypeRecording
import Compiler.Type.Declarations as Declarations
import Compiler.Type.Error as TypeError
import Compiler.Type.Solve as Solve
import Compiler.Type.State.IO as IO exposing (IO)
import Compiler.Type.Type as Type
import Compiler.Type.UnionFind as UnionFind
import Data.Map as DMap
import Data.NonEmptyList as NE
import Data.OneOrMore as OneOrMore
import Data.Set as EverySet
import Dict exposing (Dict)
import Set exposing (Set)


type alias Problem =
    { title : String, region : A.Region, message : String }


type alias Result =
    { name : ModuleName.Raw
    , imports : List ModuleName.Raw
    , problems : List Problem
    , interface : Maybe I.Interface
    , annotations : Dict Name.Name (Can.Annotation Name.Name)

    -- The module as parsed, when it parses.
    , source : Maybe Src.Module
    }


check : Parse.ProjectType -> Pkg.Name -> Dict ModuleName.Raw I.Interface -> String -> Result
check projectType pkg ifaces text =
    (checkWith Whole projectType pkg ifaces text).result


{-| `checkWithTypes`, but of only the top level values `names`: the others are taken to be what
their annotations say (each needs one), and no interface is made. Much faster for a big module, when
the others were checked before.
-}
checkDeclarations :
    Parse.ProjectType
    -> Pkg.Name
    -> Dict ModuleName.Raw I.Interface
    -> Set Name.Name
    -> String
    -> WithTypes
checkDeclarations projectType pkg ifaces names text =
    checkWith (Only names) projectType pkg ifaces text


{-| `check`, and also every record field the module names, with its record's type (see
`fieldSites`), and what `Rules.Check` makes its tree with types from.
-}
type alias WithTypes =
    { result : Result
    , fields : List FieldSite

    -- For a module that parses and whose types are right.
    , typed : Maybe Typed
    }


{-| The module as parsed, with its layout, and as the type checker takes it, with the type of
each node by the node's id. A type is only worked out when asked for: doing that for all of
Main.elm takes half as long as its type check, as each has the whole Model written out.
-}
type alias Typed =
    { parsed : Parse.Module
    , canonical : Can.Module
    , typeOf : Int -> Maybe (() -> Can.Type Name.Name)
    }


checkWithTypes : Parse.ProjectType -> Pkg.Name -> Dict ModuleName.Raw I.Interface -> String -> WithTypes
checkWithTypes =
    checkWith WithFieldsAndTypes


untyped : Result -> WithTypes
untyped result =
    { result = result, fields = [], typed = Nothing }


{-| What to check: all of the module, also for the fields and types in `WithTypes`, or those of only
these values.
-}
type Work
    = Whole
    | WithFieldsAndTypes
    | Only (Set Name.Name)


checkWith : Work -> Parse.ProjectType -> Pkg.Name -> Dict ModuleName.Raw I.Interface -> String -> WithTypes
checkWith work projectType pkg ifaces text =
    let
        source =
            Code.toSource text

        problems reports =
            List.map toProblem (NE.toList reports)

        parsed : Result.Result SyntaxError.Module Parse.Module
        parsed =
            P.fromByteStringWithRows (Parse.chompModule projectType) SyntaxError.ModuleBadEnd text
    in
    case Parse.checkParsed projectType parsed of
        Err err ->
            let
                syntaxProblems =
                    problems (NE.singleton (SyntaxError.toReport source err))
            in
            -- The rest is still checked, with what didn't parse as holes (Src.BadSyntax),
            -- so that the problems elsewhere still show while code is being typed.
            case Parse.fromByteStringRecovering projectType text of
                Ok modul ->
                    let
                        checked : WithTypes
                        checked =
                            checkParsed work pkg ifaces text source problems Nothing modul

                        result : Result
                        result =
                            checked.result
                    in
                    { checked | result = { result | problems = syntaxProblems ++ result.problems } }

                Err _ ->
                    untyped
                        { name = ""
                        , imports = []
                        , problems = syntaxProblems
                        , interface = Nothing
                        , annotations = Dict.empty
                        , source = Nothing
                        }

        Ok modul ->
            checkParsed work pkg ifaces text source problems (Result.toMaybe parsed) modul


checkParsed work pkg ifaces text source problems parsed modul =
    let
        base =
            { name = Src.getName modul
            , imports = List.map Src.getImportName (srcImports modul)
            , problems = []
            , interface = Nothing
            , annotations = Dict.empty
            , source = Just modul
            }
    in
    case missingImports ifaces modul of
        first :: others ->
            untyped { base | problems = problems (NE.map (ImportError.toReport source) (NE.Nonempty first others)) }

        [] ->
            canonicalizeAndCheck work text source problems base pkg ifaces parsed modul


type alias Recorded =
    { solved : Result.Result (NE.Nonempty TypeError.Error) (Dict Name.Name (Can.Annotation Name.Name))
    , fields : List FieldSite
    , typed : Maybe Typed
    }


{-| The module as parsed, with only these values of its declarations.
-}
onlyParsed : Set Name.Name -> Parse.Module -> Parse.Module
onlyParsed names module_ =
    { module_
        | decls =
            List.filter
                (\( _, declaration ) ->
                    case declaration of
                        Declaration.Value _ (A.At _ (Src.Value { name })) ->
                            Set.member (A.toValue (Tuple.second name)) names

                        _ ->
                            False
                )
                module_.decls
    }


canonicalizeAndCheck work text source problems base pkg ifaces parsed modul =
    case ReportingResult.run (Canonicalize.canonicalize pkg ifaces modul) of
        Err errs ->
            untyped
                { base
                    | problems =
                        problems
                            (NE.map (CanonicalizeError.toReport source) (OneOrMore.destruct NE.Nonempty errs))
                }

        Ok canonical ->
            let
                patterns =
                    case PatternMatches.check canonical of
                        Ok () ->
                            []

                        Err errs ->
                            problems (NE.map (PatternError.toReport source) errs)

                record :
                    { module_ : Can.Module, others : Type.Constraint -> Type.Constraint }
                    -> Maybe Parse.Module
                    -> Recorded
                record { module_, others } parsedPart =
                    let
                        (Can.Module { decls }) =
                            module_
                    in
                    TypeRecording.constrainRecording module_
                        |> IO.andThen
                            (\( constraint, nodeIds ) ->
                                Solve.runShared (others constraint)
                                    |> IO.andThen
                                        (\answer ->
                                            IO.traverseList
                                                (readSite nodeIds.mapping)
                                                (sitesOfDecls (Array.fromList (String.lines text)) decls [])
                                                |> IO.andThen
                                                    (\found ->
                                                        readTypes answer parsedPart module_ nodeIds.mapping
                                                            |> IO.map
                                                                (\typed ->
                                                                    { solved = answer
                                                                    , fields = List.filterMap identity found
                                                                    , typed = typed
                                                                    }
                                                                )
                                                    )
                                        )
                            )
                        |> IO.unsafePerformIO

                recorded : Recorded
                recorded =
                    case work of
                        Only names ->
                            record (Declarations.only names canonical) (Maybe.map (onlyParsed names) parsed)

                        WithFieldsAndTypes ->
                            record { module_ = canonical, others = identity } parsed

                        Whole ->
                            { solved =
                                TypeErased.constrain canonical
                                    |> IO.andThen Solve.runShared
                                    |> IO.unsafePerformIO
                            , fields = []
                            , typed = Nothing
                            }
            in
            { result =
                case recorded.solved of
                    Ok annotations ->
                        { base
                            | problems = patterns
                            , interface =
                                case work of
                                    Only _ ->
                                        Nothing

                                    Whole ->
                                        Just (I.fromModule pkg canonical annotations)

                                    WithFieldsAndTypes ->
                                        Just (I.fromModule pkg canonical annotations)
                            , annotations = annotations
                        }

                    Err errs ->
                        let
                            allErrs =
                                case work of
                                    Only names ->
                                        everyError (\name -> Set.member name names) canonical errs

                                    Whole ->
                                        everyError (\_ -> True) canonical errs

                                    WithFieldsAndTypes ->
                                        everyError (\_ -> True) canonical errs
                        in
                        { base
                            | problems =
                                problems (NE.map (TypeError.toReport source (Localizer.fromModule modul)) allErrs)
                                    ++ patterns
                        }
            , fields = recorded.fields
            , typed = recorded.typed
            }


{-| The type errors of a module that Solve.runShared found some in: it can miss those that are about
the same type alias as another.
-}
everyError : (Name.Name -> Bool) -> Can.Module -> NE.Nonempty TypeError.Error -> NE.Nonempty TypeError.Error
everyError wanted canonical found =
    case Declarations.check wanted canonical of
        Err errs ->
            errs

        Ok _ ->
            found


readTypes :
    Result.Result error answer
    -> Maybe Parse.Module
    -> Can.Module
    -> Array (Maybe Vars.Variable)
    -> IO (Maybe Typed)
readTypes solved parsed canonical mapping =
    case ( solved, parsed ) of
        ( Ok _, Just module_ ) ->
            IO.later Type.toAnnotation
                |> IO.map
                    (\toType ->
                        Just
                            { parsed = module_
                            , canonical = canonical
                            , typeOf =
                                \id ->
                                    Array.get id mapping
                                        |> Maybe.andThen identity
                                        |> Maybe.map (\variable () -> annotationType (toType variable))
                            }
                    )

        ( Err _, _ ) ->
            IO.pure Nothing

        ( Ok _, Nothing ) ->
            IO.pure Nothing


annotationType : Can.Annotation Name.Name -> Can.Type Name.Name
annotationType (Can.Forall _ tipe) =
    tipe


{-| The imports `ifaces` has no interface for, as Builder.Build reports them (kernel
modules need none).
-}
missingImports : Dict ModuleName.Raw I.Interface -> Src.Module -> List ImportError.Error
missingImports ifaces modul =
    let
        imports =
            srcImports modul

        unimported =
            EverySet.diff
                (EverySet.fromList identity (Dict.keys ifaces))
                (EverySet.fromList identity (List.map Src.getImportName imports))
    in
    List.filterMap
        (\(Src.Import ( _, A.At region name ) _ _) ->
            if Dict.member name ifaces || Name.isKernel name then
                Nothing

            else
                Just
                    (ImportError.Error
                        { region = region, name = name, unimportedModules = unimported, problem = ImportError.NotFound }
                    )
        )
        imports


srcImports : Src.Module -> List Src.Import
srcImports (Src.Module data) =
    data.imports


toProblem : Report.Report -> Problem
toProblem (Report.Report props) =
    { title = props.title, region = props.region, message = D.toString props.doc }


encodeInterface : I.Interface -> Bytes.Encode.Encoder
encodeInterface =
    I.encodeInterface


decodeInterface : Bytes.Decode.Decoder I.Interface
decodeInterface =
    I.decodeInterface


packageName : String -> String -> Pkg.Name
packageName author project =
    ( author, project )



-- RECORD FIELDS


{-| A record field named in a module's code: in `model.name`, `.name`, `{ model | name = x }`,
`{ name = x }` or the pattern `{ name }`. Where its name is, and the type of the record it
belongs to, as the type check worked it out.
-}
type alias FieldSite =
    { field : String
    , region : A.Region
    , record : RecordType
    }


{-| What the type check knows about a record: the type aliases that name it, the outermost
first, as (module, alias), its fields, and whether it is closed (an extensible record, such
as the argument of `getName : { a | name : String } -> String`, isn't: it can be any record
with those fields).
-}
type alias RecordType =
    { aliases : List ( String, String )
    , fields : List String
    , closed : Bool
    }


{-| Every record field named in the module whose text is `text`, with its record's type.
This checks the module as `check` does (see `checkWithTypes`), keeping which type variable
stands for each expression and pattern. None
if the module doesn't get as far as its types being checked (a syntax error, a name that
isn't defined...); a type error elsewhere doesn't stop it.
-}
fieldSites : Parse.ProjectType -> Pkg.Name -> Dict ModuleName.Raw I.Interface -> String -> List FieldSite
fieldSites projectType pkg ifaces text =
    (checkWith WithFieldsAndTypes projectType pkg ifaces text).fields


{-| A field where it is in the code, and the node whose type is its record's (or, for `.name`,
a function from its record).
-}
type alias RawSite =
    { field : String
    , region : A.Region
    , id : Int
    , accessor : Bool
    }


readSite : Array (Maybe Vars.Variable) -> RawSite -> IO (Maybe FieldSite)
readSite mapping site =
    case Array.get site.id mapping |> Maybe.andThen identity of
        Just var ->
            (if site.accessor then
                UnionFind.get var
                    |> IO.andThen
                        (\descriptor ->
                            case descriptor.content of
                                Vars.Structure (Vars.Fun1 argument _) ->
                                    recordType [] [] argument

                                Vars.Structure (Vars.FunL argument _ _) ->
                                    recordType [] [] argument

                                _ ->
                                    IO.pure { aliases = [], fields = [], closed = False }
                        )

             else
                recordType [] [] var
            )
                |> IO.map (\record -> Just { field = site.field, region = site.region, record = record })

        Nothing ->
            IO.pure Nothing


{-| Reads a record's type from its type variable: the aliases on the outside, then the fields,
following the rest of the record (`Record1`'s extension) to its end.
-}
recordType : List ( String, String ) -> List String -> Vars.Variable -> IO RecordType
recordType aliases fields var =
    UnionFind.get var
        |> IO.andThen
            (\descriptor ->
                case descriptor.content of
                    Vars.Alias (ModuleName.Canonical _ home) name _ real ->
                        recordType
                            (if List.isEmpty fields then
                                aliases ++ [ ( home, name ) ]

                             else
                                aliases
                            )
                            fields
                            real

                    Vars.Structure (Vars.Record1 more rest) ->
                        recordType
                            aliases
                            (fields ++ List.filter (\f -> not (List.member f fields)) (Dict.keys more))
                            rest

                    Vars.Structure Vars.EmptyRecord1 ->
                        IO.pure { aliases = aliases, fields = fields, closed = True }

                    _ ->
                        IO.pure { aliases = aliases, fields = fields, closed = False }
            )


sitesOfDecls : Array String -> Can.Decls -> List RawSite -> List RawSite
sitesOfDecls rows decls acc =
    case decls of
        Can.Declare def rest ->
            sitesOfDecls rows rest (sitesOfDef rows def acc)

        Can.DeclareRec def defs rest ->
            sitesOfDecls rows rest (List.foldl (sitesOfDef rows) acc (def :: defs))

        Can.SaveTheEnvironment ->
            acc


sitesOfDef : Array String -> Can.Def -> List RawSite -> List RawSite
sitesOfDef rows def acc =
    case def of
        Can.Def _ patterns body ->
            sitesOfExpr rows body (List.foldl (sitesOfPattern rows) acc patterns)

        Can.TypedDef _ _ patterns body _ ->
            sitesOfExpr rows body (List.foldl (\( pattern, _ ) -> sitesOfPattern rows pattern) acc patterns)


sitesOfExpr : Array String -> Can.Expr -> List RawSite -> List RawSite
sitesOfExpr rows (A.At region info) acc =
    let
        expr : Can.Expr -> List RawSite -> List RawSite
        expr =
            sitesOfExpr rows

        exprs : List Can.Expr -> List RawSite -> List RawSite
        exprs list soFar =
            List.foldl expr soFar list
    in
    case info.node of
        Can.List items ->
            exprs items acc

        Can.Negate inner ->
            expr inner acc

        Can.Binop _ _ _ _ left right ->
            exprs [ left, right ] acc

        Can.Lambda patterns body ->
            expr body (List.foldl (sitesOfPattern rows) acc patterns)

        Can.Call function arguments ->
            exprs (function :: arguments) acc

        Can.If branches final ->
            expr final (List.foldl (\( condition, then_ ) -> exprs [ condition, then_ ]) acc branches)

        Can.Let def body ->
            expr body (sitesOfDef rows def acc)

        Can.LetRec defs body ->
            expr body (List.foldl (sitesOfDef rows) acc defs)

        Can.LetDestruct pattern value body ->
            exprs [ value, body ] (sitesOfPattern rows pattern acc)

        Can.Case subject branches ->
            List.foldl
                (\(Can.CaseBranch pattern body) -> \soFar -> expr body (sitesOfPattern rows pattern soFar))
                (expr subject acc)
                branches

        Can.Accessor field ->
            let
                (A.Region (A.Position row column) end) =
                    region
            in
            { field = field, region = A.Region (A.Position row (column + 1)) end, id = info.id, accessor = True } :: acc

        Can.Access record (A.At fieldRegion field) ->
            expr record ({ field = field, region = fieldRegion, id = (A.toValue record).id, accessor = False } :: acc)

        Can.Update record fields ->
            DMap.foldl
                (\(A.At fieldRegion field) (Can.FieldUpdate _ value) soFar ->
                    expr value ({ field = field, region = fieldRegion, id = info.id, accessor = False } :: soFar)
                )
                (expr record acc)
                fields

        Can.Record fields ->
            DMap.foldl
                (\(A.At fieldRegion field) value soFar ->
                    expr value ({ field = field, region = fieldRegion, id = info.id, accessor = False } :: soFar)
                )
                acc
                fields

        Can.Tuple a b c ->
            exprs (a :: b :: Maybe.withDefault [] (Maybe.map List.singleton c)) acc

        Can.VarLocal _ ->
            acc

        Can.VarTopLevel _ _ ->
            acc

        Can.VarKernel _ _ _ ->
            acc

        Can.VarForeign _ _ _ ->
            acc

        Can.VarCtor _ _ _ _ _ ->
            acc

        Can.VarDebug _ _ _ ->
            acc

        Can.VarOperator _ _ _ _ ->
            acc

        Can.Chr _ ->
            acc

        Can.Str _ ->
            acc

        Can.Int _ ->
            acc

        Can.Float _ ->
            acc

        Can.Unit ->
            acc

        Can.Shader _ _ ->
            acc

        Can.Hole ->
            acc


sitesOfPattern : Array String -> Can.Pattern -> List RawSite -> List RawSite
sitesOfPattern rows (A.At region info) acc =
    let
        pattern : Can.Pattern -> List RawSite -> List RawSite
        pattern =
            sitesOfPattern rows
    in
    case info.node of
        Can.PRecord fields ->
            -- The pattern keeps only the names, so they are found in its text.
            List.foldl
                (\field soFar ->
                    case nameIn rows region field of
                        Just fieldRegion ->
                            { field = field, region = fieldRegion, id = info.id, accessor = False } :: soFar

                        Nothing ->
                            soFar
                )
                acc
                fields

        Can.PAlias inner _ ->
            pattern inner acc

        Can.PTuple a b c ->
            List.foldl pattern acc (a :: b :: Maybe.withDefault [] (Maybe.map List.singleton c))

        Can.PList items ->
            List.foldl pattern acc items

        Can.PCons head tail ->
            pattern tail (pattern head acc)

        Can.PCtor ctor ->
            List.foldl (\(Can.PatternCtorArg _ _ arg) -> pattern arg) acc ctor.args

        Can.PAnything ->
            acc

        Can.PVar _ ->
            acc

        Can.PUnit ->
            acc

        Can.PBool _ _ ->
            acc

        Can.PChr _ ->
            acc

        Can.PStr _ _ ->
            acc

        Can.PInt _ ->
            acc


{-| Where `name` is written, as a whole word, in the part of the text `region` covers.
-}
nameIn : Array String -> A.Region -> String -> Maybe A.Region
nameIn rows (A.Region (A.Position startRow startColumn) (A.Position endRow endColumn)) name =
    List.range startRow endRow
        |> List.filterMap
            (\row ->
                Array.get (row - 1) rows
                    |> Maybe.andThen
                        (\line ->
                            let
                                from : Int
                                from =
                                    if row == startRow then
                                        startColumn - 1

                                    else
                                        0

                                to : Int
                                to =
                                    if row == endRow then
                                        endColumn - 1

                                    else
                                        String.length line
                            in
                            String.indexes name line
                                |> List.filter
                                    (\index ->
                                        index
                                            >= from
                                            && index
                                            + String.length name
                                            <= to
                                            && not (isNameChar (String.slice (index - 1) index line))
                                            && not
                                                (isNameChar
                                                    (String.slice
                                                        (index + String.length name)
                                                        (index + String.length name + 1)
                                                        line
                                                    )
                                                )
                                    )
                                |> List.head
                                |> Maybe.map
                                    (\index ->
                                        A.Region
                                            (A.Position row (index + 1))
                                            (A.Position row (index + 1 + String.length name))
                                    )
                        )
            )
        |> List.head


isNameChar : String -> Bool
isNameChar char =
    case String.uncons char of
        Just ( c, _ ) ->
            Char.isAlphaNum c || c == '_'

        Nothing ->
            False
