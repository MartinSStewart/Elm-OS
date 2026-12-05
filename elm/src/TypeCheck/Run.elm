module TypeCheck.Run exposing (Checked, Job, Problem, applicationPackage, check, decodeInterface, packageInterfaces, textHash)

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
import Compiler.Checker as Checker
import Compiler.Core.Annotation as A
import Compiler.IR.Canonical.Interface as I
import Compiler.Parse.Module as Parse
import Dict exposing (Dict)
import Extra.Base64 as Base64
import Formatter
import Generated.PackageInterfaces


{-| A module to check: its text, and each Elm OS module it imports with its interface
(Checker.encodeInterface). `fields`: also find the record fields it names, with their
records' types (Checker.checkWithFields), and the annotations its top level values without
one would get.
-}
type alias Job =
    { text : String
    , imports : List ( String, Bytes )
    , fields : Bool
    }


{-| What the check found: the text's `textHash` (so an answer can be told apart from one
for another text), the module's interface (encoded; empty when it has problems), the
modules it imports, its problems, and with `fields` the annotations and the fields.
-}
type alias Checked =
    { hash : Int
    , interface : Bytes
    , imports : List String
    , problems : List Problem
    , inferred : Dict String Code.Annotate.Inferred
    , fields : List Checker.FieldSite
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

        ifaces : Dict String I.Interface
        ifaces =
            List.foldl
                (\( name, encoded ) acc ->
                    case decodeInterface encoded of
                        Just interface ->
                            Dict.insert name interface acc

                        Nothing ->
                            acc
                )
                packageInterfaces
                job.imports

        ( result, fields ) =
            if job.fields then
                Checker.checkWithFields Parse.Application applicationPackage ifaces text

            else
                ( Checker.check Parse.Application applicationPackage ifaces text, [] )
    in
    { hash = textHash job.text
    , interface =
        case result.interface of
            Just interface ->
                Bytes.Encode.encode (Checker.encodeInterface interface)

            Nothing ->
                Bytes.Encode.encode (Bytes.Encode.sequence [])
    , imports = result.imports
    , problems = List.map toProblem result.problems
    , inferred =
        case ( job.fields, result.source ) of
            ( True, Just source ) ->
                Code.Annotate.inferred source result.annotations

            _ ->
                Dict.empty
    , fields = fields
    }


{-| An interface `check` encoded; `Nothing` for an empty one (a module with problems).
-}
decodeInterface : Bytes -> Maybe I.Interface
decodeInterface encoded =
    if Bytes.width encoded == 0 then
        Nothing

    else
        Bytes.Decode.decode Checker.decodeInterface encoded


{-| The package an application's modules are in, as eco names it.
-}
applicationPackage : ( String, String )
applicationPackage =
    Checker.packageName "author" "project"


packageInterfaces : Dict String I.Interface
packageInterfaces =
    List.foldl
        (\( module_, encoded ) acc ->
            case Bytes.Decode.decode Checker.decodeInterface (Base64.toBytes encoded) of
                Just interface ->
                    Dict.insert module_ interface acc

                Nothing ->
                    acc
        )
        Dict.empty
        Generated.PackageInterfaces.interfaces


toProblem : Checker.Problem -> Problem
toProblem problem =
    let
        (A.Region (A.Position startLine startColumn) (A.Position endLine endColumn)) =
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
