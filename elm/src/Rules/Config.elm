module Rules.Config exposing (FromDeclaration(..), FromHeader(..), inBuild, inCodeApp, inMake)

{-| The code rules Elm OS's own code is held to, where each runs, and the modules each one leaves
out.
-}

import Rules.AllConstructors
import Rules.AllRecordFields
import Rules.CodecNames
import Rules.Halts
import Rules.Local
import Rules.ModuleHeaders
import Rules.NoDebug
import Rules.OnlyOwnUiIds
import Rules.Operators
import Rules.QualifiedImports
import Rules.Rule
import Rules.Simplify
import Rules.SimplifyUi
import Rules.StaleReferences
import Rules.UnusedCode
import Rules.UnusedExports


{-| What the rules collect from a module's header: a variant for each kind there is.
-}
type FromHeader
    = NoHeader
    | QualifiedImportsHeader (List Rules.QualifiedImports.FromImport)
    | UnusedCodeHeader Rules.UnusedCode.Header
    | UnusedExportsHeader Rules.UnusedExports.Header
    | ModuleHeadersHeader Rules.ModuleHeaders.Header


{-| What they collect from a declaration. `Local` is for all the rules that need one declaration at a
time (Rules.Local).
-}
type FromDeclaration
    = Halts Rules.Halts.Collected
    | OnlyOwnUiIds Rules.OnlyOwnUiIds.Collected
    | QualifiedImports Rules.QualifiedImports.FromDeclaration
    | Local (List Rules.Local.Problem)
    | UnusedCode Rules.UnusedCode.FromDeclaration
    | UnusedExports Rules.UnusedExports.FromDeclaration
    | ModuleHeaders Rules.ModuleHeaders.FromDeclaration
    | AllConstructors Rules.AllConstructors.FromDeclaration


{-| Where a rule runs.
-}
type Runs
    = -- Everywhere, and "Build and run" doesn't build with an error of it.
      BeforeBuilds
      -- In the Code app, but not before a build, so that half finished code can be tried.
    | InCodeApp
      -- Only in `make rules`, which has every module and the tests.
    | InMake


type alias Rule =
    { rule : Rules.Rule.AnyRule FromHeader FromDeclaration, reportsIn : String -> Bool, runs : Runs }


{-| The rules, where those that don't run before a build find nothing.
-}
inBuild : List { rule : Rules.Rule.AnyRule FromHeader FromDeclaration, reportsIn : String -> Bool }
inBuild =
    only
        (\runs ->
            case runs of
                BeforeBuilds ->
                    True

                InCodeApp ->
                    False

                InMake ->
                    False
        )


{-| The rules, where those that don't run in the Code app find nothing.
-}
inCodeApp : List { rule : Rules.Rule.AnyRule FromHeader FromDeclaration, reportsIn : String -> Bool }
inCodeApp =
    only
        (\runs ->
            case runs of
                BeforeBuilds ->
                    True

                InCodeApp ->
                    True

                InMake ->
                    False
        )


inMake : List { rule : Rules.Rule.AnyRule FromHeader FromDeclaration, reportsIn : String -> Bool }
inMake =
    only (\_ -> True)


{-| The others stay in the list, as what was collected is in the rules' order.
-}
only : (Runs -> Bool) -> List { rule : Rules.Rule.AnyRule FromHeader FromDeclaration, reportsIn : String -> Bool }
only isWanted =
    List.map
        (\{ rule, reportsIn, runs } ->
            { rule =
                if isWanted runs then
                    rule

                else
                    Rules.Rule.quiet rule
            , reportsIn = reportsIn
            }
        )
        rules


{-| Each rule, with whether it reports errors in a module. It collects from every module, as
what it finds in one can matter in another.
-}
rules : List Rule
rules =
    [ { rule =
            Rules.OnlyOwnUiIds.rule systemIds
                |> Rules.Rule.lift
                    { wrapHeader = \() -> NoHeader
                    , unwrapHeader = noHeader
                    , wrapDeclaration = OnlyOwnUiIds
                    , unwrapDeclaration = onlyOwnUiIds
                    }
                |> Rules.Rule.CheckedRule
      , -- Main makes the ids of the system's own elements, and passes every app's around.
        -- Generated.ModelTree reads and makes any value the Model has.
        reportsIn =
            \moduleName -> moduleName /= "Main" && not (List.any (isIn moduleName) [ "Evergreen", "Generated" ])
      , runs = BeforeBuilds
      }
    , { rule =
            Rules.Rule.CheckedRuleAndTests
                (Rules.Rule.lift qualifiedImportsWraps Rules.QualifiedImports.rule)
                (Rules.Rule.liftTests qualifiedImportsWraps Rules.QualifiedImports.testsCollector)
      , reportsIn = isInOurStyle
      , runs = BeforeBuilds
      }
    , { rule =
            Rules.Halts.rule isInOurStyle
                |> Rules.Rule.lift
                    { wrapHeader = \() -> NoHeader
                    , unwrapHeader = noHeader
                    , wrapDeclaration = Halts
                    , unwrapDeclaration = halts
                    }
                |> Rules.Rule.CheckedRule
      , reportsIn = isInOurStyle
      , runs = BeforeBuilds
      }

    -- Also for src/AtChat, being an app's code: Debug.toString shows what is in an opaque type.
    , { rule =
            Rules.Rule.CheckedRuleAndTests
                (Rules.Rule.lift localWraps (Rules.Local.rule Rules.NoDebug.rule))
                (Rules.Rule.liftTests localWraps (Rules.Local.testsCollector Rules.NoDebug.inTests))
      , reportsIn = \moduleName -> isInOurStyle moduleName || isIn moduleName "AtChat"
      , runs = BeforeBuilds
      }
    , { rule =
            Rules.UnusedCode.rule
                |> Rules.Rule.lift
                    { wrapHeader = UnusedCodeHeader
                    , unwrapHeader = unusedCodeHeader
                    , wrapDeclaration = UnusedCode
                    , unwrapDeclaration = unusedCode
                    }
                |> Rules.Rule.ParsedRule

      -- Unsafe.unreachable only calls itself, on purpose.
      , reportsIn = \moduleName -> isInOurStyle moduleName && moduleName /= "Unsafe"
      , runs = InCodeApp
      }
    , { rule =
            Rules.Rule.CheckedRuleAndTests
                (Rules.Rule.lift unusedExportsWraps Rules.UnusedExports.rule)
                (Rules.Rule.liftTests unusedExportsWraps Rules.UnusedExports.testsCollector)
      , reportsIn =
            \moduleName ->
                isInOurStyle moduleName && not (List.member moduleName exposesUnused) && not (isIn moduleName "Rules")
      , runs = InMake
      }
    , { rule =
            Rules.ModuleHeaders.rule
                |> Rules.Rule.lift
                    { wrapHeader = ModuleHeadersHeader
                    , unwrapHeader = moduleHeadersHeader
                    , wrapDeclaration = ModuleHeaders
                    , unwrapDeclaration = moduleHeaders
                    }
                |> Rules.Rule.ParsedRule
      , reportsIn = isInOurStyle
      , runs = InCodeApp
      }
    , { rule =
            Rules.AllConstructors.rule
                |> Rules.Rule.lift
                    { wrapHeader = \() -> NoHeader
                    , unwrapHeader = noHeader
                    , wrapDeclaration = AllConstructors
                    , unwrapDeclaration = allConstructors
                    }
                |> Rules.Rule.CheckedRule
      , reportsIn = isInOurStyle
      , runs = InCodeApp
      }
    , { rule = Rules.Rule.CheckedRule (Rules.Rule.lift localWraps (Rules.Local.rule Rules.AllRecordFields.rule))
      , reportsIn = isInStyleBut [ "Elmboy" ]
      , runs = InCodeApp
      }

    -- Opus keeps libopus's names (x1 and x2, t0 and t1, ...), so that it can be checked against
    -- the C.
    , localRule Rules.StaleReferences.rule (isInStyleBut [ "Elmboy", "Opus", "Opus.Encoder" ])
    , localRule Rules.Operators.rule (isInStyleBut [ "Elmboy" ])
    , localRule Rules.CodecNames.rule isInOurStyle
    , localRule Rules.Simplify.rule isInOurStyle
    , localRule Rules.SimplifyUi.rule isInOurStyle
    ]


localRule : Rules.Local.LocalRule () -> (String -> Bool) -> Rule
localRule rule reportsIn =
    { rule = Rules.Rule.ParsedRule (Rules.Rule.lift localWraps (Rules.Local.rule rule))
    , reportsIn = reportsIn
    , runs = InCodeApp
    }


{-| Frozen and generated code, and code copied from elsewhere that is kept close to the
original, so changes to that can be copied across: Compiler, Common, Data and Extra are eco's
(tools/format/README.md), and AtChat is at-chat's (tools/at-chat/copy.sh). WireGen is
tools/wire's, which the program doesn't use, and Assets is what tools/assets/gen.js writes.
-}
notInOurStyle : List String
notInOurStyle =
    [ "Evergreen", "Generated", "Compiler", "Common", "Data", "Extra", "WireGen", "Assets", "AtChat", "ElmDoom" ]


isInOurStyle : String -> Bool
isInOurStyle moduleName =
    not (List.any (isIn moduleName) notInOurStyle)


{-| `others` are modules in our style but for this. Elmboy is elmboy, by Manuel Fuchs: unused code
is taken out of it, but it isn't rewritten in Elm OS's style.
-}
isInStyleBut : List String -> String -> Bool
isInStyleBut others moduleName =
    isInOurStyle moduleName && not (List.member moduleName others)


{-| Modules that expose things nothing in elm/src uses, or make types only others make values of:

  - The build's own modules use Persist, Wire, Pieces, UiSource, ModelTree and UiId's `Lazy`:
    tools/wire writes those uses.
  - Drawing draws the pictures saved in Paint and the Vector editor, for code to use (or not).
  - Nonempty and NonemptyArray are kept whole, like a package.
  - Sprite's font styles are kept for when the UI uses them.
  - AsciiCollab.Types copies ascii-collab's types whole: a custom type's tags in Wire3 depend on
    all of its constructors, used here or not.
  - Rules' modules (left out as a folder) are used by tools/rules too, which isn't checked.

-}
exposesUnused : List String
exposesUnused =
    [ "Persist"
    , "Snapshot"
    , "Wire"
    , "Pieces"
    , "UiSource"
    , "ModelTree"
    , "UiId"
    , "Drawing"
    , "Nonempty"
    , "NonemptyArray"
    , "Sprite"
    , "Inspect"
    , "AsciiCollab.Types"
    ]


isIn : String -> String -> Bool
isIn moduleName folder =
    String.startsWith (folder ++ ".") moduleName


systemIds : List Rules.OnlyOwnUiIds.SystemIds
systemIds =
    [ { moduleName = "SystemInfo"
      , variants =
            [ "RetryJobButton"
            , "StopJobButton"
            , "TestSoundButton"
            , "OlderSoundDriverButton"
            , "BrightnessDownButton"
            , "BrightnessUpButton"
            , "VolumeDownButton"
            , "VolumeUpButton"
            , "MuteButton"
            ]
      }
    , { moduleName = "Notifications", variants = [ "NotificationButton" ] }
    , { moduleName = "FilePicker", variants = [ "FilePicker" ] }
    , { moduleName = "PictureZoom", variants = [ "PictureZoomOverlay" ] }
    , { moduleName = "SavedPictures", variants = [ "SaveablePicture", "SavePictureButton" ] }
    ]



-- TAKING OUT WHAT A RULE COLLECTED


type alias Wraps header declaration =
    { wrapHeader : header -> FromHeader
    , unwrapHeader : FromHeader -> Maybe header
    , wrapDeclaration : declaration -> FromDeclaration
    , unwrapDeclaration : FromDeclaration -> Maybe declaration
    }


localWraps : Wraps () (List Rules.Local.Problem)
localWraps =
    { wrapHeader = \() -> NoHeader, unwrapHeader = noHeader, wrapDeclaration = Local, unwrapDeclaration = local }


qualifiedImportsWraps : Wraps (List Rules.QualifiedImports.FromImport) Rules.QualifiedImports.FromDeclaration
qualifiedImportsWraps =
    { wrapHeader = QualifiedImportsHeader
    , unwrapHeader = qualifiedImportsHeader
    , wrapDeclaration = QualifiedImports
    , unwrapDeclaration = qualifiedImports
    }


unusedExportsWraps : Wraps Rules.UnusedExports.Header Rules.UnusedExports.FromDeclaration
unusedExportsWraps =
    { wrapHeader = UnusedExportsHeader
    , unwrapHeader = unusedExportsHeader
    , wrapDeclaration = UnusedExports
    , unwrapDeclaration = unusedExports
    }


noHeader : FromHeader -> Maybe ()
noHeader header =
    case header of
        NoHeader ->
            Just ()

        QualifiedImportsHeader _ ->
            Nothing

        UnusedCodeHeader _ ->
            Nothing

        UnusedExportsHeader _ ->
            Nothing

        ModuleHeadersHeader _ ->
            Nothing


qualifiedImportsHeader : FromHeader -> Maybe (List Rules.QualifiedImports.FromImport)
qualifiedImportsHeader header =
    case header of
        NoHeader ->
            Nothing

        QualifiedImportsHeader one ->
            Just one

        UnusedCodeHeader _ ->
            Nothing

        UnusedExportsHeader _ ->
            Nothing

        ModuleHeadersHeader _ ->
            Nothing


unusedCodeHeader : FromHeader -> Maybe Rules.UnusedCode.Header
unusedCodeHeader header =
    case header of
        NoHeader ->
            Nothing

        QualifiedImportsHeader _ ->
            Nothing

        UnusedCodeHeader one ->
            Just one

        UnusedExportsHeader _ ->
            Nothing

        ModuleHeadersHeader _ ->
            Nothing


unusedExportsHeader : FromHeader -> Maybe Rules.UnusedExports.Header
unusedExportsHeader header =
    case header of
        NoHeader ->
            Nothing

        QualifiedImportsHeader _ ->
            Nothing

        UnusedCodeHeader _ ->
            Nothing

        UnusedExportsHeader one ->
            Just one

        ModuleHeadersHeader _ ->
            Nothing


moduleHeadersHeader : FromHeader -> Maybe Rules.ModuleHeaders.Header
moduleHeadersHeader header =
    case header of
        NoHeader ->
            Nothing

        QualifiedImportsHeader _ ->
            Nothing

        UnusedCodeHeader _ ->
            Nothing

        UnusedExportsHeader _ ->
            Nothing

        ModuleHeadersHeader one ->
            Just one


halts : FromDeclaration -> Maybe Rules.Halts.Collected
halts declaration =
    case declaration of
        Halts one ->
            Just one

        OnlyOwnUiIds _ ->
            Nothing

        QualifiedImports _ ->
            Nothing

        Local _ ->
            Nothing

        UnusedCode _ ->
            Nothing

        UnusedExports _ ->
            Nothing

        ModuleHeaders _ ->
            Nothing

        AllConstructors _ ->
            Nothing


onlyOwnUiIds : FromDeclaration -> Maybe Rules.OnlyOwnUiIds.Collected
onlyOwnUiIds declaration =
    case declaration of
        Halts _ ->
            Nothing

        OnlyOwnUiIds one ->
            Just one

        QualifiedImports _ ->
            Nothing

        Local _ ->
            Nothing

        UnusedCode _ ->
            Nothing

        UnusedExports _ ->
            Nothing

        ModuleHeaders _ ->
            Nothing

        AllConstructors _ ->
            Nothing


qualifiedImports : FromDeclaration -> Maybe Rules.QualifiedImports.FromDeclaration
qualifiedImports declaration =
    case declaration of
        Halts _ ->
            Nothing

        OnlyOwnUiIds _ ->
            Nothing

        QualifiedImports one ->
            Just one

        Local _ ->
            Nothing

        UnusedCode _ ->
            Nothing

        UnusedExports _ ->
            Nothing

        ModuleHeaders _ ->
            Nothing

        AllConstructors _ ->
            Nothing


local : FromDeclaration -> Maybe (List Rules.Local.Problem)
local declaration =
    case declaration of
        Halts _ ->
            Nothing

        OnlyOwnUiIds _ ->
            Nothing

        QualifiedImports _ ->
            Nothing

        Local one ->
            Just one

        UnusedCode _ ->
            Nothing

        UnusedExports _ ->
            Nothing

        ModuleHeaders _ ->
            Nothing

        AllConstructors _ ->
            Nothing


unusedCode : FromDeclaration -> Maybe Rules.UnusedCode.FromDeclaration
unusedCode declaration =
    case declaration of
        Halts _ ->
            Nothing

        OnlyOwnUiIds _ ->
            Nothing

        QualifiedImports _ ->
            Nothing

        Local _ ->
            Nothing

        UnusedCode one ->
            Just one

        UnusedExports _ ->
            Nothing

        ModuleHeaders _ ->
            Nothing

        AllConstructors _ ->
            Nothing


unusedExports : FromDeclaration -> Maybe Rules.UnusedExports.FromDeclaration
unusedExports declaration =
    case declaration of
        Halts _ ->
            Nothing

        OnlyOwnUiIds _ ->
            Nothing

        QualifiedImports _ ->
            Nothing

        Local _ ->
            Nothing

        UnusedCode _ ->
            Nothing

        UnusedExports one ->
            Just one

        ModuleHeaders _ ->
            Nothing

        AllConstructors _ ->
            Nothing


moduleHeaders : FromDeclaration -> Maybe Rules.ModuleHeaders.FromDeclaration
moduleHeaders declaration =
    case declaration of
        Halts _ ->
            Nothing

        OnlyOwnUiIds _ ->
            Nothing

        QualifiedImports _ ->
            Nothing

        Local _ ->
            Nothing

        UnusedCode _ ->
            Nothing

        UnusedExports _ ->
            Nothing

        ModuleHeaders one ->
            Just one

        AllConstructors _ ->
            Nothing


allConstructors : FromDeclaration -> Maybe Rules.AllConstructors.FromDeclaration
allConstructors declaration =
    case declaration of
        Halts _ ->
            Nothing

        OnlyOwnUiIds _ ->
            Nothing

        QualifiedImports _ ->
            Nothing

        Local _ ->
            Nothing

        UnusedCode _ ->
            Nothing

        UnusedExports _ ->
            Nothing

        ModuleHeaders _ ->
            Nothing

        AllConstructors one ->
            Just one
