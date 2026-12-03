module Compiler.Checker exposing (Problem, Result, check, decodeInterface, encodeInterface, packageName)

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
import Compiler.Nitpick.Error as PatternError
import Compiler.Nitpick.PatternMatches as PatternMatches
import Compiler.Parse.Error as SyntaxError
import Compiler.Parse.Module as Parse
import Compiler.Reporting.Doc as D
import Compiler.Reporting.Render.Code as Code
import Compiler.Reporting.Render.Type.Localizer as Localizer
import Compiler.Reporting.Report as Report
import Compiler.Reporting.Result as ReportingResult
import Compiler.Type.Constrain.Erased.Module as TypeErased
import Compiler.Type.Error as TypeError
import Compiler.Type.Solve as Solve
import Compiler.Type.State.IO as IO
import Data.NonEmptyList as NE
import Data.OneOrMore as OneOrMore
import Data.Set as EverySet
import Dict exposing (Dict)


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
    let
        source =
            Code.toSource text

        problems reports =
            List.map toProblem (NE.toList reports)
    in
    case Parse.fromByteString projectType text of
        Err err ->
            { name = "", imports = [], problems = problems (NE.singleton (SyntaxError.toReport source err)), interface = Nothing, annotations = Dict.empty, source = Nothing }

        Ok modul ->
            let
                base =
                    { name = Src.getName modul, imports = List.map Src.getImportName (srcImports modul), problems = [], interface = Nothing, annotations = Dict.empty, source = Just modul }
            in
            case missingImports ifaces modul of
                first :: others ->
                    { base | problems = problems (NE.map (ImportError.toReport source) (NE.Nonempty first others)) }

                [] ->
                    canonicalizeAndCheck source problems base pkg ifaces modul


canonicalizeAndCheck source problems base pkg ifaces modul =
    case ReportingResult.run (Canonicalize.canonicalize pkg ifaces modul) of
        Err errs ->
            { base | problems = problems (NE.map (CanonicalizeError.toReport source) (OneOrMore.destruct NE.Nonempty errs)) }

        Ok canonical ->
            let
                patterns =
                    case PatternMatches.check canonical of
                        Ok () ->
                            []

                        Err errs ->
                            problems (NE.map (PatternError.toReport source) errs)
            in
            case TypeErased.constrain canonical |> IO.andThen Solve.run |> IO.unsafePerformIO of
                Ok annotations ->
                    { base | problems = patterns, interface = Just (I.fromModule pkg canonical annotations), annotations = annotations }

                Err errs ->
                    { base | problems = problems (NE.map (TypeError.toReport source (Localizer.fromModule modul)) errs) ++ patterns }


{-| The imports `ifaces` has no interface for, as Builder.Build reports them (kernel
modules need none).
-}
missingImports : Dict ModuleName.Raw I.Interface -> Src.Module -> List ImportError.Error
missingImports ifaces modul =
    let
        imports =
            srcImports modul

        unimported =
            EverySet.diff (EverySet.fromList identity (Dict.keys ifaces)) (EverySet.fromList identity (List.map Src.getImportName imports))
    in
    List.filterMap
        (\(Src.Import ( _, A.At region name ) _ _) ->
            if Dict.member name ifaces || Name.isKernel name then
                Nothing

            else
                Just (ImportError.Error { region = region, name = name, unimportedModules = unimported, problem = ImportError.NotFound })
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
