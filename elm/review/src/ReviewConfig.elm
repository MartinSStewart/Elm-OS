module ReviewConfig exposing (config)

{-| Do not rename the ReviewConfig module or the config function, because
`elm-review` will look for these.

Adapted from at-chat's review config. The Lamdera, elm-ui and at-chat specific
rules (BackendOnly, NoInvalidTypesInToBackend, NoUnhandledFileHashes,
OpaqueTypes, RunUnsafeAtStartup, NoRedundantUiAttributes) were left out.

To add packages that contain rules, add them to this review project using

    `elm install author/packagename`

when inside the directory containing this file.

-}

import Docs.ReviewAtDocs
import EncoderDecoderNaming
import ExposeAllRecordFields
import NoConfusingPrefixOperator
import NoDebug.TodoOrToString
import NoExposingEverything
import NoImportingEverything
import NoKvFold
import NoMissingTypeAnnotation
import NoMissingTypeConstructor
import NoMissingTypeExpose
import NoModuleOnExposedNames
import NoSimpleLetBody
import NoStaleReferences
import NoUnused.CustomTypeConstructors
import NoUnused.Dependencies
import NoUnused.Exports
import NoUnused.Modules
import NoUnused.Parameters
import NoUnused.Patterns
import NoUnused.Variables
import OnlyOwnUiIds
import QualifiedImports
import Review.Rule exposing (Rule)
import ReviewPipelineStyles
import ReviewPipelineStyles.Fixes
import SafeLargeData
import Simplify
import SimplifyUi


config : List Rule
config =
    -- elm/src/Evergreen is frozen copies of old types, and the migrations between
    -- them, which tools/wire writes (`make migration`). elm/src/Generated is written by
    -- tools/wire too (`make`): checked in so what it uses counts as used.
    -- src/Compiler, src/Common, src/Data and src/Extra are the Elm formatter: a copy of
    -- part of eco's compiler (tools/format/README.md), kept close to eco's code so fixes
    -- can be copied across, so it isn't held to these rules. src/WireGen is tools/wire's
    -- code generators, which the program itself doesn't use (tools/wire/cli runs them).
    -- src/Assets is tools/assets/gen.js's modules for the files in elm/assets.
    -- src/AtChat is at-chat's own code (its types and local-state logic), copied by
    -- tools/at-chat/copy.sh and cut down: kept as at-chat writes it, so a new version can be
    -- copied over it.
    List.map
        (Review.Rule.ignoreErrorsForDirectories
            [ "src/Evergreen/", "src/Generated/", "src/Compiler/", "src/Common/", "src/Data/", "src/Extra/", "src/WireGen/", "src/Assets/", "src/AtChat/" ]
        )
        rules
        ++ [ onlyOwnUiIds, safeLargeData, noKvFold, noDebug ]


{-| Not held to the list of ignored directories, as some are apps' code (src/AtChat). Main
makes the ids of the system's own elements, and passes every app's around.
src/Generated/ModelTree.elm, which tools/wire writes, reads and makes any value the Model has.
-}
onlyOwnUiIds : Rule
onlyOwnUiIds =
    OnlyOwnUiIds.rule
        [ { moduleName = "DebugInfo"
          , variants =
                [ "RetryJobButton"
                , "StopJobButton"
                , "TestSoundButton"
                , "BrightnessDownButton"
                , "BrightnessUpButton"
                , "VolumeDownButton"
                , "VolumeUpButton"
                , "MuteButton"
                ]
          }
        , { moduleName = "Notifications", variants = [ "NotificationButton" ] }
        , { moduleName = "PictureZoom", variants = [ "PictureZoomOverlay" ] }
        , { moduleName = "SavedPictures", variants = [ "SaveablePicture", "SavePictureButton" ] }
        ]
        |> Review.Rule.ignoreErrorsForDirectories [ "src/Evergreen/", "src/Generated/", "tests/" ]
        |> Review.Rule.ignoreErrorsForFiles [ "src/Main.elm" ]


{-| Not held to the list of ignored directories either, for the same reason: only the OS's own
modules that need the rest of LargeData are left out, by name.
-}
safeLargeData : Rule
safeLargeData =
    SafeLargeData.rule
        |> Review.Rule.ignoreErrorsForDirectories [ "src/Evergreen/", "src/Generated/", "src/WireGen/", "src/Assets/", "tests/" ]
        |> Review.Rule.ignoreErrorsForFiles
            [ "src/Wire.elm", "src/Drawing.elm", "src/HostMessage.elm", "src/AudioFile.elm", "src/Pieces.elm", "src/Persist.elm", "src/Main.elm", "src/Interpreter/Native.elm" ]


{-| Not held to the list of ignored directories either. The ones left out turn a Kv into something
that is read back as the same Kv, or show it as a tree.
-}
noKvFold : Rule
noKvFold =
    NoKvFold.rule
        |> Review.Rule.ignoreErrorsForDirectories [ "src/Evergreen/", "src/Generated/" ]
        |> Review.Rule.ignoreErrorsForFiles [ "src/Wire.elm", "src/Pieces.elm", "src/ModelTree.elm" ]


{-| Debug.toString shows what is in an opaque type, such as the text boxes of every app
(Ui.UiState), so src/AtChat is held to this one, being an app's code.
-}
noDebug : Rule
noDebug =
    NoDebug.TodoOrToString.rule
        |> Review.Rule.ignoreErrorsForDirectories
            [ "src/Evergreen/", "src/Generated/", "src/Compiler/", "src/Common/", "src/Data/", "src/Extra/", "src/WireGen/", "src/Assets/" ]


rules : List Rule
rules =
    -- Elmboy.elm is elmboy, by Manuel Fuchs: unused code is taken out of it, but it isn't
    -- rewritten in Elm OS's style.
    [ ExposeAllRecordFields.rule |> Review.Rule.ignoreErrorsForFiles [ "src/Elmboy.elm" ]
    , NoStaleReferences.rule |> Review.Rule.ignoreErrorsForFiles [ "src/Elmboy.elm" ]

    -- Sprite's font styles (Bold, Italic, BoldItalic) are kept for when the UI uses them.
    -- AsciiCollab/Types.elm copies ascii-collab's types whole: a custom type's tags in
    -- Wire3 depend on all of its constructors, used here or not.
    -- UiId.elm's `Lazy` is only made by the code tools/wire generates for Ui.lazy.
    , NoUnused.CustomTypeConstructors.rule []
        |> Review.Rule.ignoreErrorsForFiles
            [ "src/Sprite.elm"
            , "src/Inspect.elm"
            , "src/AsciiCollab/Types.elm"
            , "src/UiId.elm"
            ]
    , NoUnused.Patterns.rule
    , Docs.ReviewAtDocs.rule
    , NoConfusingPrefixOperator.rule
    , NoExposingEverything.rule
    , QualifiedImports.rule
    , NoImportingEverything.rule []
    , NoMissingTypeAnnotation.rule
    , NoMissingTypeExpose.rule
    , NoSimpleLetBody.rule
    , NoUnused.Dependencies.rule

    -- Persist.program is used by build/wire/src/ElmOs.elm, Wire's and Pieces' functions by
    -- the codecs, and UiSource by every view: tools/wire writes those uses. ModelTree's are
    -- for src/Generated/ModelTree.elm, which uses those of the types the Model has now.
    -- Drawing is what draws the pictures saved in Paint and the Vector editor, for code to use (or not). Nonempty and NonemptyArray
    -- are kept whole, like a package, whichever of their functions are used. Rules is only used
    -- by tools/rules, which isn't checked here.
    , NoUnused.Exports.rule
        |> Review.Rule.ignoreErrorsForDirectories [ "src/Rules/" ]
        |> Review.Rule.ignoreErrorsForFiles [ "src/Persist.elm", "src/Wire.elm", "src/Pieces.elm", "src/Nonempty.elm", "src/NonemptyArray.elm", "src/UiSource.elm", "src/ModelTree.elm", "src/Drawing.elm", "src/Inspect.elm" ]
    , NoUnused.Modules.rule
        |> Review.Rule.ignoreErrorsForDirectories [ "src/Rules/" ]
        |> Review.Rule.ignoreErrorsForFiles [ "src/UiSource.elm", "src/Nonempty.elm", "src/NonemptyArray.elm" ]
    , NoUnused.Parameters.rule
        -- Unsafe.unreachable recurses on purpose, to crash with a stack overflow.
        |> Review.Rule.ignoreErrorsForFiles [ "src/Unsafe.elm" ]
    , ReviewPipelineStyles.rule
        [ ReviewPipelineStyles.forbid ReviewPipelineStyles.leftPizzaPipelines
            |> ReviewPipelineStyles.andTryToFixThemBy ReviewPipelineStyles.Fixes.convertingToParentheticalApplication
            |> ReviewPipelineStyles.andCallThem "forbidden <| pipeline"
        , ReviewPipelineStyles.forbid ReviewPipelineStyles.leftCompositionPipelines
            |> ReviewPipelineStyles.andCallThem "forbidden << composition"
        , ReviewPipelineStyles.forbid ReviewPipelineStyles.rightCompositionPipelines
            |> ReviewPipelineStyles.andCallThem "forbidden >> composition"
        ]
        |> Review.Rule.ignoreErrorsForFiles [ "src/Elmboy.elm" ]
    , Simplify.rule Simplify.defaults
    , NoModuleOnExposedNames.rule
    , NoMissingTypeConstructor.rule
    , NoUnused.Variables.rule
    , EncoderDecoderNaming.rule
    , SimplifyUi.rule
    ]
