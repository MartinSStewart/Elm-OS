module TypeCheck.Saved exposing
    ( Module
    , Modules
    , decodeBytes
    , decodeInt
    , decodeList
    , decodeModules
    , decodeProblem
    , decodeString
    , encodeBytes
    , encodeInt
    , encodeList
    , encodeModules
    , encodeProblem
    , encodeString
    , generated
    )

{-| What the type check keeps of the modules it checked, as Bytes: the Code app saves it with
the Model (TypeCheck.toSave), and `make` puts it in the build (tools/rules, CheckedCode.elm), so
the Code app starts with every module checked.
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code.Fields
import TypeCheck.Run


{-| The modules by name, each with a `stamp` higher than those it imports, and the highest of
those given out.
-}
type alias Modules =
    { stamps : Int, modules : List ( String, Module ) }


{-| The `hash` (TypeCheck.Run.textHash) and length of the text that was checked, the modules it
imports, and what was found: as in TypeCheck.Run.Checked.
-}
type alias Module =
    { hash : Int
    , length : Int
    , imports : List String
    , stamp : Int
    , interface : Bytes
    , aliases : List Code.Fields.KnownAlias
    , collected : Bytes
    , problems : List TypeCheck.Run.Problem
    }


{-| Bumped when the checker changes what an interface holds or how it is encoded, for
builds of uncommitted code.
-}
version : Int
version =
    5


encodeModules : Modules -> Bytes.Encode.Encoder
encodeModules { stamps, modules } =
    Bytes.Encode.sequence [ encodeInt version, encodeInt stamps, encodeList encodeModule modules ]


decodeModules : Bytes.Decode.Decoder Modules
decodeModules =
    decodeInt
        |> Bytes.Decode.andThen
            (\found ->
                if found == version then
                    Bytes.Decode.map2 Modules decodeInt (decodeList decodeModule)

                else
                    Bytes.Decode.fail
            )


encodeModule : ( String, Module ) -> Bytes.Encode.Encoder
encodeModule ( name, module_ ) =
    Bytes.Encode.sequence
        [ encodeString name
        , encodeInt module_.hash
        , encodeInt module_.length
        , encodeList encodeString module_.imports
        , encodeInt module_.stamp
        , encodeBytes module_.interface
        , encodeList encodeAlias module_.aliases
        , encodeBytes module_.collected
        , encodeList encodeProblem module_.problems
        ]


decodeModule : Bytes.Decode.Decoder ( String, Module )
decodeModule =
    Bytes.Decode.map5
        (\name hash length imports found ->
            ( name
            , { hash = hash
              , length = length
              , imports = imports
              , stamp = found.stamp
              , interface = found.interface
              , aliases = found.aliases
              , collected = found.collected
              , problems = found.problems
              }
            )
        )
        decodeString
        decodeInt
        decodeInt
        (decodeList decodeString)
        (Bytes.Decode.map5 (\stamp interface aliases collected problems -> { stamp = stamp, interface = interface, aliases = aliases, collected = collected, problems = problems })
            decodeInt
            decodeBytes
            (decodeList decodeAlias)
            decodeBytes
            (decodeList decodeProblem)
        )


encodeAlias : Code.Fields.KnownAlias -> Bytes.Encode.Encoder
encodeAlias known =
    Bytes.Encode.sequence
        [ encodeString known.module_
        , encodeString known.alias
        , encodeList encodeString known.fields
        , encodeInt
            (if known.closed then
                1

             else
                0
            )
        ]


decodeAlias : Bytes.Decode.Decoder Code.Fields.KnownAlias
decodeAlias =
    Bytes.Decode.map4 (\module_ alias fields closed -> { module_ = module_, alias = alias, fields = fields, closed = closed == 1 })
        decodeString
        decodeString
        (decodeList decodeString)
        decodeInt


encodeProblem : TypeCheck.Run.Problem -> Bytes.Encode.Encoder
encodeProblem problem =
    Bytes.Encode.sequence
        [ encodeString problem.title
        , encodeInt problem.startLine
        , encodeInt problem.startColumn
        , encodeInt problem.endLine
        , encodeInt problem.endColumn
        , encodeString problem.message
        ]


decodeProblem : Bytes.Decode.Decoder TypeCheck.Run.Problem
decodeProblem =
    Bytes.Decode.map5 (\title startLine startColumn endLine ( endColumn, message ) -> { title = title, startLine = startLine, startColumn = startColumn, endLine = endLine, endColumn = endColumn, message = message })
        decodeString
        decodeInt
        decodeInt
        decodeInt
        (Bytes.Decode.map2 Tuple.pair decodeInt decodeString)


encodeInt : Int -> Bytes.Encode.Encoder
encodeInt n =
    Bytes.Encode.unsignedInt32 Bytes.BE n


decodeInt : Bytes.Decode.Decoder Int
decodeInt =
    Bytes.Decode.unsignedInt32 Bytes.BE


encodeString : String -> Bytes.Encode.Encoder
encodeString text =
    Bytes.Encode.sequence [ encodeInt (Bytes.Encode.getStringWidth text), Bytes.Encode.string text ]


decodeString : Bytes.Decode.Decoder String
decodeString =
    decodeInt |> Bytes.Decode.andThen Bytes.Decode.string


encodeBytes : Bytes -> Bytes.Encode.Encoder
encodeBytes bytes =
    Bytes.Encode.sequence [ encodeInt (Bytes.width bytes), Bytes.Encode.bytes bytes ]


decodeBytes : Bytes.Decode.Decoder Bytes
decodeBytes =
    decodeInt |> Bytes.Decode.andThen Bytes.Decode.bytes


encodeList : (a -> Bytes.Encode.Encoder) -> List a -> Bytes.Encode.Encoder
encodeList encodeItem items =
    Bytes.Encode.sequence (encodeInt (List.length items) :: List.map encodeItem items)


decodeList : Bytes.Decode.Decoder a -> Bytes.Decode.Decoder (List a)
decodeList decodeItem =
    decodeInt
        |> Bytes.Decode.andThen
            (\count ->
                Bytes.Decode.loop ( count, [] )
                    (\( left, items ) ->
                        if left <= 0 then
                            Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse items))

                        else
                            Bytes.Decode.map (\item -> Bytes.Decode.Loop ( left - 1, item :: items )) decodeItem
                    )
            )


{-| A stand-in for each module made while building (by tools/wire), which has no text of
its own to check: one with the same interface.
-}
generated : String -> Maybe String
generated module_ =
    if module_ == "BuildInfo" then
        Just "module BuildInfo exposing (base, branch, commit, tree)\n\n\ncommit : String\ncommit =\n    \"\"\n\n\nbranch : String\nbranch =\n    \"\"\n\n\ntree : String\ntree =\n    \"\"\n\n\nbase : List ( String, Maybe String )\nbase =\n    []\n"

    else if module_ == "SourceCode" then
        Just "module SourceCode exposing (sourceCode)\n\nimport SeqDict exposing (SeqDict)\n\n\nsourceCode : SeqDict String String\nsourceCode =\n    SeqDict.empty\n"

    else
        Nothing
