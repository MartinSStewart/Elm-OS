module TypeCheck.Run exposing (Checked, DeclarationsJob, Job, Problem, RulesChecked, RulesJob, applicationPackage, check, checkDeclarations, checkRules, empty, interfaces, textHash)

{-| One module's type check, as a worker process runs it (Workers.elm): the job carries
the module's text and the interfaces of the Elm OS modules it imports, encoded, and the
packages' come from Generated/PackageInterfaces.elm, read once by each worker. TypeCheck.elm
decides what to check, and when.
-}

import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code.Annotate
import Code.Fields
import Compiler.Checker
import Compiler.Core.Annotation
import Compiler.IR.Canonical.Interface
import Compiler.IR.Source
import Compiler.Parse.Module
import Dict exposing (Dict)
import Formatter
import Rules.Ast
import Rules.Check
import Rules.Run
import Set
import TypeCheck.Packages


{-| A module to check: its text, and each Elm OS module it imports with its interface
(Checker.encodeInterface). `fields`: also find the record fields it names, with their
records' types (Checker.checkWithTypes), and the annotations its top level values without
one would get.
-}
type alias Job =
    { text : String
    , imports : List ( String, Bytes )
    , fields : Bool
    }


{-| What the check found: the text's `textHash` (so an answer can be told apart from one
for another text), the module's interface (encoded; empty when it has problems), the
modules it imports, the type aliases of records it has, its problems, and with `fields` the annotations and the fields. `collected` is what the code rules need to know
about the module (`Nothing` when it has problems).
-}
type alias Checked =
    { hash : Int
    , interface : Bytes
    , imports : List String
    , aliases : List Code.Fields.KnownAlias
    , problems : List Problem
    , inferred : Dict String Code.Annotate.Inferred
    , fields : List Compiler.Checker.FieldSite
    , collected : Maybe Rules.Run.Collected
    }


{-| One of eco's error reports: its title, where it is (lines and columns from 1, the end
column just past the last character) and its message, as eco words it.
-}
type alias Problem =
    { title : String
    , startLine : Int
    , startColumn : Int
    , endLine : Int
    , endColumn : Int
    , message : String
    }


check : Job -> Checked
check job =
    let
        -- Flat: eco's parser takes minutes over a String built from thousands of pieces
        -- (see Formatter.format).
        text : String
        text =
            Formatter.flat job.text

        ifaces : Rules.Check.Interfaces
        ifaces =
            interfaces job.imports
    in
    toChecked job
        (Compiler.Checker.checkWithTypes Compiler.Parse.Module.Application applicationPackage ifaces text)
        (Rules.Check.typed ifaces text)


{-| A module of which only the top level values `names` need checking: the others were checked
before, and `text` has only their annotations (TypeCheck.Changes).
-}
type alias DeclarationsJob =
    { text : String
    , imports : List ( String, Bytes )
    , names : List String
    }


{-| As `check`, but of those values only, and without the interface.
-}
checkDeclarations : DeclarationsJob -> Checked
checkDeclarations job =
    let
        text : String
        text =
            Formatter.flat job.text

        ifaces : Rules.Check.Interfaces
        ifaces =
            interfaces job.imports
    in
    toChecked { text = job.text, imports = job.imports, fields = True }
        (Compiler.Checker.checkDeclarations
            Compiler.Parse.Module.Application
            applicationPackage
            ifaces
            (Set.fromList job.names)
            text
        )
        (Rules.Check.typed ifaces text)


{-| Every interface a check can use: the packages', and those (encoded) of the Elm OS modules it
imports.
-}
interfaces : List ( String, Bytes ) -> Rules.Check.Interfaces
interfaces imports =
    List.foldl
        (\( name, encoded ) acc ->
            case decodeInterface encoded of
                Just interface ->
                    Dict.insert name interface acc

                Nothing ->
                    acc
        )
        TypeCheck.Packages.interfaces
        imports


toChecked :
    Job
    -> Compiler.Checker.WithTypes
    -> (Compiler.Checker.WithTypes -> Maybe Rules.Ast.CheckedModule)
    -> Checked
toChecked job checked toTree =
    { hash = textHash job.text
    , interface =
        case checked.result.interface of
            Just interface ->
                Bytes.Encode.encode (Compiler.Checker.encodeInterface interface)

            Nothing ->
                empty
    , imports = checked.result.imports
    , aliases =
        Maybe.map2 (\source interface -> Code.Fields.aliasesOfInterface (Compiler.IR.Source.getName source) interface)
            checked.result.source
            checked.result.interface
            |> Maybe.withDefault []
    , problems = List.map toProblem checked.result.problems
    , inferred =
        if job.fields then
            Maybe.map (\source -> Code.Annotate.inferred source checked.result.annotations) checked.result.source
                |> Maybe.withDefault Dict.empty

        else
            Dict.empty
    , fields =
        if job.fields then
            checked.fields

        else
            []
    , collected =
        if List.isEmpty checked.result.problems then
            toTree checked |> Maybe.map Rules.Run.collect

        else
            Nothing
    }


empty : Bytes
empty =
    Bytes.Encode.encode (Bytes.Encode.sequence [])


{-| The code rules (Rules.Config), over what they `collected` from modules: the errors in
the module `shown`, with its text and the interfaces of the modules it imports as in a `Job`,
or in all of them.
-}
type alias RulesJob =
    { collected : List ( String, Rules.Run.Collected )
    , shown : Maybe { module_ : String, text : String, imports : List ( String, Bytes ) }
    }


{-| The errors, each with its module, and the module shown's text with those fixed that can be.
-}
type alias RulesChecked =
    { problems : List ( String, Problem )
    , fixed : Maybe String
    }


checkRules : RulesJob -> RulesChecked
checkRules job =
    let
        found : Rules.Run.Found
        found =
            Rules.Run.run
                { modules = job.collected
                , shown =
                    Maybe.map
                        (\{ module_, text, imports } ->
                            { module_ = module_, text = Formatter.flat text, interfaces = interfaces imports }
                        )
                        job.shown
                }
    in
    { problems =
        List.map
            (\{ module_, rule, region, message } ->
                ( module_
                , { title = rule
                  , startLine = region.start.row
                  , startColumn = region.start.column
                  , endLine = region.end.row
                  , endColumn = region.end.column
                  , message = message
                  }
                )
            )
            found.errors
    , fixed = found.fixed
    }


{-| An interface `check` encoded; `Nothing` for an empty one (a module with problems).
-}
decodeInterface : Bytes -> Maybe Compiler.IR.Canonical.Interface.Interface
decodeInterface encoded =
    if Bytes.width encoded == 0 then
        Nothing

    else
        Bytes.Decode.decode Compiler.Checker.decodeInterface encoded


{-| The package an application's modules are in, as eco names it.
-}
applicationPackage : ( String, String )
applicationPackage =
    Compiler.Checker.packageName "author" "project"


toProblem : Compiler.Checker.Problem -> Problem
toProblem problem =
    let
        (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startLine startColumn) (Compiler.Core.Annotation.Position endLine endColumn)) =
            problem.region
    in
    { title = problem.title
    , startLine = startLine
    , startColumn = startColumn
    , endLine = endLine
    , endColumn = endColumn
    , message = problem.message
    }


{-| A text's FNV-1a hash over its characters, the same on both of eco's backends (the
JavaScript one's Bitwise works on signed 32-bit numbers, the native one's on 64-bit).
-}
textHash : String -> Int
textHash text =
    String.foldl
        (\char h ->
            unsigned32 (Bitwise.xor (unsigned32 (Bitwise.shiftLeftBy 24 h + h * 403)) (Char.toCode char))
        )
        2166136261
        text


unsigned32 : Int -> Int
unsigned32 n =
    let
        low : Int
        low =
            Bitwise.and n 0xFFFFFFFF
    in
    if low < 0 then
        low + 4294967296

    else
        low
