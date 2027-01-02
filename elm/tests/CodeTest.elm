module CodeTest exposing (annotating, autocomplete, checkingOut, committingPictures, frozenModules, history, localNavigation, moduleSearch, navigation, recentCalls, reopening, running, savedImports, sourceLinks, stashing, suite, writeMigration)

import Code
import Code.Module
import Code.StashId
import Code.Types
import CodeEditor
import CodeEditor.Declarations
import Coord exposing (Coord)
import Drawing
import Effect exposing (Effect)
import Expect
import Git.CommitHash
import GithubApiKey
import Keyboard
import Quantity
import Replay
import SeqDict exposing (SeqDict)
import SourceCode
import Test exposing (Test)
import TestEvent
import TypeCheck
import TypeCheckWorker
import Ui
import UiId exposing (UiId)
import Units


{-| The Code app fills its window whatever it shows: the code, the list of modules or a
build's errors (Main shows "Wrong size" otherwise).
-}
suite : Test
suite =
    let
        window =
            Coord.xy 1920 1035

        half =
            Coord.xy 956 1080

        model =
            Code.init

        sizeOf m =
            sizeIn window m

        sizeIn size m =
            Ui.size
                (Code.view
                    Ui.noLazyCache
                    (Replay.tabs Replay.init)
                    size
                    (CodeEditor.withText "module A exposing (a)\n")
                    ""
                    ""
                    ""
                    ""
                    Nothing
                    False
                    TypeCheck.emptyCache
                    m
                )

        failed =
            Just
                (Code.Types.BuildFailed
                    "Compiling"
                    (String.repeat 30 "a long line of compiler output that is wider than the window, much wider\n")
                )
    in
    Test.describe "Code app size"
        [ Test.test "editing" (\_ -> sizeOf { model | module_ = Just "Code" } |> Expect.equal window)
        , Test.test
            "editing with a failed build"
            (\_ -> sizeOf { model | module_ = Just "Code", build = failed } |> Expect.equal window)
        , Test.test "editing with a long build message in a narrow window"
            (\_ ->
                sizeIn
                    (Coord.xy 500 1035)
                    { model
                        | module_ = Just "Code"
                        , build = Just (Code.Types.BuildFailed "Going to a commit, with a step name that is long" "")
                    }
                    |> Expect.equal (Coord.xy 500 1035)
            )
        , Test.test
            "editing with the module search"
            (\_ -> sizeOf { model | module_ = Just "Code", moduleSearch = Just 0 } |> Expect.equal window)
        , Test.test
            "editing with the find bar"
            (\_ -> sizeOf { model | module_ = Just "Code", finding = True } |> Expect.equal window)
        , Test.test "list of modules" (\_ -> sizeOf model |> Expect.equal window)
        , Test.test "half a screen, with the list of modules over the code"
            (\_ -> sizeIn half { model | module_ = Just "Code", showModules = True } |> Expect.equal half)
        , Test.test "half a screen, with the module search over the code"
            (\_ -> sizeIn half { model | module_ = Just "Code", moduleSearch = Just 0 } |> Expect.equal half)
        , Test.test "half a screen has a wider code box than one beside the list would be"
            (\_ ->
                Quantity.unwrap (Code.style half model).width
                    |> Expect.equal (Coord.xRaw half - 16)
            )
        , Test.test "a click on the code closes the list of modules"
            (\_ ->
                Code.onClick
                    []
                    TypeCheck.emptyCache
                    (TestEvent.sized half)
                    Code.Types.Input
                    { model | module_ = Just "Code", showModules = True }
                    |> Tuple.first
                    |> .showModules
                    |> Expect.equal False
            )
        , Test.test "the button opens and closes the list of modules"
            (\_ ->
                let
                    press m =
                        Code.onClick [] TypeCheck.emptyCache (TestEvent.sized half) Code.Types.ModulesButton m
                            |> Tuple.first
                in
                ( (press model).showModules, (press (press model)).showModules )
                    |> Expect.equal ( True, False )
            )
        , Test.test "errors" (\_ -> sizeOf { model | showErrors = True, build = failed } |> Expect.equal window)
        , Test.test
            "commit"
            (\_ ->
                sizeOf { model | committing = True, saved = modulesOf [ ( "Code", "module Code" ) ] }
                    |> Expect.equal window
            )
        , Test.test
            "new app"
            (\_ -> sizeOf { model | newApp = Just { problem = Just "That name is taken." } } |> Expect.equal window)
        , Test.test "editing with the usages of a definition"
            (\_ ->
                sizeOf
                    { model
                        | module_ = Just "Code"
                        , usages =
                            Just
                                { module_ = "Code"
                                , name = "view"
                                , found =
                                    List.repeat
                                        12
                                        { module_ = "Main"
                                        , position = 5
                                        , line = 3
                                        , text = String.repeat 40 "a long line of code, "
                                        }
                                }
                    }
                    |> Expect.equal window
            )
        ]


running : Test
running =
    let
        builtColor =
            SeqDict.get "Color" SourceCode.sourceCode |> Maybe.withDefault ""

        model =
            Code.init
    in
    Test.describe "Changes to the commit"
        [ Test.test "saving the commit's text is no change"
            (\_ -> (Code.save builtColor { model | module_ = Just "Color" }).saved |> SeqDict.keys |> Expect.equal [])
        , Test.test "saving other text is a change"
            (\_ ->
                (Code.save "module Color exposing (a)\n" { model | module_ = Just "Color" }).saved
                    |> SeqDict.keys
                    |> Expect.equal [ "Color" ]
            )
        , Test.test "Back to the commit's undoes the change"
            (\_ ->
                Code.onClick
                    []
                    TypeCheck.emptyCache
                    TestEvent.event
                    Code.Types.RevertButton
                    { model | module_ = Just "Color", saved = modulesOf [ ( "Color", "changed" ) ] }
                    |> Tuple.first
                    |> Code.modulesToCommit
                    |> SeqDict.toList
                    |> Expect.equal []
            )
        , Test.test
            "a change stays one to commit after Build and run (2026-12-22: the commit preview left built changes out)"
            (\_ ->
                let
                    edited =
                        { model
                            | module_ = Just "Color"
                            , saved = modulesOf [ ( "Color", "module Color exposing (a)\n" ) ]
                        }

                    ( built, _, _ ) =
                        clickCode
                            Code.Types.BuildButton
                            (Ui.insertElement
                                (UiId.Code Code.Types.Input)
                                (Ui.CodeEditorState (CodeEditor.withText "module Color exposing (a)\n"))
                                Ui.init
                            )
                            edited
                in
                Code.modulesToCommit built |> SeqDict.keys |> Expect.equal [ "Color" ]
            )
        , Test.test "a commit leaves out the migration from this computer's Model types"
            (\_ ->
                Code.modulesToCommit { model | saved = withMigration }
                    |> SeqDict.keys
                    |> Expect.equal [ "Color" ]
            )
        , Test.test "a pushed commit is the head, and what it holds is no longer a change"
            (\_ ->
                let
                    pushed token =
                        let
                            work =
                                { request = 1
                                , step = Code.Types.MakingCommit
                                , token = token
                                , message = "m"
                                , base = model.head.commit
                                , branch = "dev"
                                , modules = SeqDict.fromList [ ( "Color", "changed" ) ]
                                , removed = [ "Ui" ]
                                , files = []
                                , blobs = []
                                }

                            after =
                                Code.committed work
                                    (Git.CommitHash.fromString "ccc")
                                    "dev"
                                    { model
                                        | saved = modulesOf [ ( "Color", "changed" ), ( "Main", "changed since" ) ]
                                        , removed = [ "Ui" ]
                                    }
                        in
                        ( ( after.head.commit
                          , SeqDict.get "Color" after.head.files |> Maybe.map Code.Module.text
                          , SeqDict.member "Ui" after.head.files
                          )
                        , ( SeqDict.keys after.saved, after.removed )
                        )
                in
                Maybe.map pushed (GithubApiKey.fromString ("ghp_" ++ String.repeat 36 "t"))
                    |> Expect.equal
                        (Just ( ( Git.CommitHash.fromString "ccc", Just "changed", False ), ( [ "Main" ], [] ) ))
            )
        , Test.test "the host's copies of the types a migration is between replace the ones there were"
            (\_ ->
                Code.localTypes
                    [ ( "Evergreen/Local/Main.elm", "new Local" )
                    , ( "Evergreen/LocalNew/MidiViewer.elm", "new LocalNew" )
                    ]
                    { model
                        | saved =
                            modulesOf
                                [ ( "Color", "changed" )
                                , ( "Evergreen.Migrate.Local", "being filled in" )
                                , ( "Evergreen.Local.Main", "old Local" )
                                , ( "Evergreen.LocalNew.Main", "old LocalNew" )
                                ]
                    }
                    |> .saved
                    |> textsOf
                    |> List.sortBy Tuple.first
                    |> Expect.equal
                        [ ( "Color", "changed" )
                        , ( "Evergreen.Local.Main", "new Local" )
                        , ( "Evergreen.LocalNew.MidiViewer", "new LocalNew" )
                        , ( "Evergreen.Migrate.Local", "being filled in" )
                        ]
            )
        ]


frozenModules : Test
frozenModules =
    Test.test "the frozen copies of old versions aren't read into trees, the local migration is"
        (\_ ->
            let
                model =
                    Code.init
            in
            Code.readModules
                { model
                    | saved =
                        modulesOf
                            [ ( "Color", "module Color exposing (a)\n" )
                            , ( "Evergreen.Migrate.Local", "module Evergreen.Migrate.Local exposing (a)\n" )
                            , ( "Evergreen.Migrate.V3", "module Evergreen.Migrate.V3 exposing (a)\n" )
                            , ( "Evergreen.V3.Color", "module Evergreen.V3.Color exposing (a)\n" )
                            ]
                }
                |> .saved
                |> SeqDict.filter (\_ module_ -> Code.Module.isRead module_)
                |> SeqDict.keys
                |> List.sort
                |> Expect.equal [ "Color", "Evergreen.Migrate.Local" ]
        )


withMigration : SeqDict String Code.Module.Module
withMigration =
    modulesOf
        [ ( "Color", "changed" )
        , ( "Evergreen.Migrate.Local", "module Evergreen.Migrate.Local" )
        , ( "Evergreen.Local.Main", "module Evergreen.Local.Main" )
        ]


{-| Other code starting (a USB install, an update) puts the changes in a stash on their
commit and leaves the modules exactly as the program has them; a stash applies with git's
rule for lines both changed.
-}
stashing : Test
stashing =
    let
        builtMain =
            SeqDict.get "Main" SourceCode.sourceCode |> Maybe.withDefault ""

        builtColor =
            SeqDict.get "Color" SourceCode.sourceCode |> Maybe.withDefault ""

        oldMain =
            "module Main exposing (main)\n\n-- an old Main, from before the install\n"

        model =
            Code.init

        -- 2026-12-22: a USB install on top of old local changes to Main left a mixed Main.
        changed =
            { model | program = "old", module_ = Just "Main", saved = modulesOf [ ( "Main", oldMain ) ] }

        box text =
            Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState (CodeEditor.withText text)) Ui.init

        boxText uiState =
            CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)

        ( installed, installedUi ) =
            Code.programStarted "new" (box oldMain) changed

        added =
            builtColor ++ "\n\nadded : Int\nadded =\n    1\n"

        onColor text =
            { model
                | stashes =
                    [ { id = Code.StashId.fromInt 7
                      , commit = model.head.commit
                      , branch = ""
                      , saved = modulesOf [ ( "Color", text ) ]
                      , removed = []
                      , base = modulesOf [ ( "Color", builtColor ) ]
                      , baseKnown = True
                      , reason = "test"
                      }
                    ]
            }

        firstLine =
            String.lines builtColor |> List.head |> Maybe.withDefault ""

        -- The stash as a migration makes it from changes from before stashes: on commit ccc, base not known.
        fromBefore m =
            { m
                | stashes =
                    List.map
                        (\stash ->
                            { stash
                                | commit = Git.CommitHash.fromString "ccc"
                                , base = SeqDict.empty
                                , baseKnown = False
                            }
                        )
                        m.stashes
            }

        -- Color at commit ccc: without its sixth line, which came since.
        olderColor =
            String.lines builtColor |> (\lines -> List.take 5 lines ++ List.drop 6 lines) |> String.join "\n"

        stashedOnColor =
            onColor (String.replace firstLine (firstLine ++ " -- stashed") builtColor)

        clashing =
            Code.applyStash
                (Code.StashId.fromInt 7)
                Ui.init
                (Code.save
                    (String.replace firstLine (firstLine ++ " -- here") builtColor)
                    { stashedOnColor | module_ = Just "Color" }
                )
                |> Tuple.first
    in
    Test.describe "Stashes"
        [ Test.test "other code starting stashes the changes"
            (\_ ->
                List.map (\stash -> textsOf stash.saved) installed.stashes |> Expect.equal [ [ ( "Main", oldMain ) ] ]
            )
        , Test.test "and the modules are exactly the program's"
            (\_ ->
                ( installed.saved, installed.removed, Code.moduleText "Main" installed )
                    |> Expect.equal ( SeqDict.empty, [], Just builtMain )
            )
        , Test.test "the open module shows the program's text"
            (\_ -> boxText installedUi |> Expect.equal builtMain)
        , Test.test "a restart of the same program changes nothing"
            (\_ -> Code.programStarted "old" (box oldMain) changed |> Tuple.first |> Expect.equal changed)
        , Test.test "an installed program (no build name) is other code, and then itself"
            (\_ ->
                let
                    started =
                        Code.programStarted "" (box oldMain) { changed | program = "" } |> Tuple.first
                in
                ( List.length started.stashes
                , Code.programStarted "" (box oldMain) started |> Tuple.first |> Expect.equal started
                )
                    |> (\( stashes, restarted ) -> Expect.all [ \_ -> Expect.equal 1 stashes, \_ -> restarted ] ())
            )
        , Test.test "other code starting forgets what was said about the last commit"
            (\_ ->
                Code.programStarted
                    "new"
                    Ui.init
                    { model
                        | git = { status = Code.Types.GitPushed (Git.CommitHash.fromString "abc") "side", requests = 3 }
                    }
                    |> Tuple.first
                    |> .git
                    |> Expect.equal { status = Code.Types.GitIdle, requests = 3 }
            )
        , Test.test "a picture no commit has isn't stashed, and has its function on the new code too"
            (\_ ->
                let
                    picture function key =
                        { kind = Drawing.Vector, function = function, key = key }

                    started =
                        Code.changeDrawings (Drawing.withSaved (picture "sprite_new" "a-u-0")) model
                            |> Code.programStarted "new" Ui.init
                            |> Tuple.first

                    withPictures =
                        Code.withPictures [ picture "sprite_new" "a-u-0", picture "sprite_Chess_pawn" "b-u-0" ] started

                    entries code =
                        Code.moduleText "Assets.Drawings" code |> Maybe.withDefault "" |> Drawing.entriesOf
                in
                Expect.equal
                    ( [], entries withPictures |> List.sortBy .function )
                    ( started.stashes, picture "sprite_new" "a-u-0" :: entries started |> List.sortBy .function )
            )
        , Test.test "a committed picture that was changed is stashed"
            (\_ ->
                Code.changeDrawings
                    (Drawing.withSaved { kind = Drawing.Vector, function = "sprite_Chess_pawn", key = "a-u-0" })
                    model
                    |> Code.programStarted "new" Ui.init
                    |> Tuple.first
                    |> .stashes
                    |> List.map (\stash -> SeqDict.keys stash.saved)
                    |> Expect.equal [ [ "Assets.Drawings" ] ]
            )
        , Test.test "without changes no stash is made"
            (\_ -> Code.programStarted "new" Ui.init model |> Tuple.first |> .stashes |> Expect.equal [])
        , Test.test "a stash that doesn't clash applies and goes"
            (\_ ->
                Code.applyStash (Code.StashId.fromInt 7) Ui.init (onColor added)
                    |> Tuple.first
                    |> (\after -> ( Code.moduleText "Color" after, after.stashes ))
                    |> Expect.equal ( Just added, [] )
            )
        , Test.test "lines both changed get conflict markers, and the stash stays"
            (\_ ->
                ( Maybe.map (String.contains "<<<<<<< Updated upstream") (Code.moduleText "Color" clashing)
                , List.length clashing.stashes
                )
                    |> Expect.equal ( Just True, 1 )
            )
        , Test.test "Build and run is refused while markers are left"
            (\_ ->
                let
                    ( _, _, effects ) =
                        clickCode
                            Code.Types.BuildButton
                            (box (Code.moduleText "Color" clashing |> Maybe.withDefault ""))
                            clashing
                in
                List.length effects |> Expect.equal 0
            )
        , Test.test "and so is a commit"
            (\_ ->
                let
                    ( after, _, _ ) =
                        clickCode Code.Types.PushButton Ui.init { clashing | module_ = Nothing }
                in
                case after.git.status of
                    Code.Types.GitFailed _ why ->
                        String.contains "conflicts" why |> Expect.equal True

                    _ ->
                        Expect.fail "not refused"
            )
        , Test.test "a stash from before stashes asks for its commit's text first"
            (\_ ->
                Code.stashBaseCommit (Code.StashId.fromInt 7) (fromBefore (onColor added))
                    |> Expect.equal (Just (Git.CommitHash.fromString "ccc"))
            )
        , Test.test "and then merges only what it changed"
            (\_ ->
                -- What changed since its commit (the sixth line) stays, and so does the stash's change.
                Code.applyStashOn
                    (Code.StashId.fromInt 7)
                    (SeqDict.fromList [ ( "Color.elm", olderColor ) ])
                    Ui.init
                    (fromBefore
                        { model | stashes = (onColor (olderColor ++ "\n\nadded : Int\nadded =\n    1\n")).stashes }
                    )
                    |> Tuple.first
                    |> (\after -> ( Code.moduleText "Color" after, after.stashes ))
                    |> Expect.equal ( Just added, [] )
            )
        , Test.test "Delete stash"
            (\_ -> (Code.dropStash (Code.StashId.fromInt 7) (onColor added)).stashes |> Expect.equal [])
        ]


{-| Alt+Shift+Left and Right: the cursor goes back through the places it jumped from
(clicks, searches, changes of module, not single steps), in whichever module.
-}
history : Test
history =
    let
        window =
            Coord.xy 832 1035

        saved =
            modulesOf
                [ ( "A", String.join "\n" (List.repeat 30 "line of A") )
                , ( "B", "module B\n" )
                ]

        start =
            Code.init |> (\init -> { init | saved = saved })

        boxStyle model =
            Code.style window model

        click name ( model, uiState ) =
            let
                ( model2, uiState2, _ ) =
                    clickCode (Code.Types.ModuleButton name) uiState model
            in
            ( Code.afterEvent uiState2 model2, uiState2 )

        moveTo position ( model, uiState ) =
            let
                uiState2 =
                    Ui.insertElement
                        (UiId.Code Code.Types.Input)
                        (Ui.CodeEditorState
                            (CodeEditor.select
                                (boxStyle model)
                                position
                                position
                                (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
                            )
                        )
                        uiState
            in
            ( Code.afterEvent uiState2 model, uiState2 )

        step move ( model, uiState ) =
            let
                ( model2, uiState2 ) =
                    move (boxStyle model) uiState model
            in
            ( Code.afterEvent uiState2 model2, uiState2 )

        place ( model, uiState ) =
            ( model.module_, (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState).cursorPosition )

        walked =
            ( start, Ui.init )
                |> click "A"
                |> moveTo 100
                |> moveTo 102
                |> click "B"
    in
    Test.describe "Code cursor history"
        [ Test.test "going back goes through the jumps, across modules"
            (\_ ->
                [ walked
                , walked |> step Code.cursorBack
                , walked |> step Code.cursorBack |> step Code.cursorBack
                , walked |> step Code.cursorBack |> step Code.cursorBack |> step Code.cursorBack
                ]
                    |> List.map place
                    |> Expect.equal
                        [ ( Just "B", 9 )
                        , ( Just "A", 102 )
                        , ( Just "A", 0 )
                        , ( Just "A", 0 )
                        ]
            )
        , Test.test "going forward again returns"
            (\_ ->
                walked
                    |> step Code.cursorBack
                    |> step Code.cursorBack
                    |> step Code.cursorForward
                    |> step Code.cursorForward
                    |> place
                    |> Expect.equal ( Just "B", 9 )
            )
        , Test.test "a small step is not a jump"
            (\_ ->
                ( start, Ui.init )
                    |> click "A"
                    |> moveTo 5
                    |> moveTo 12
                    |> (\( model, _ ) -> List.length model.back)
                    |> Expect.equal 0
            )
        , Test.test "a new jump forgets what was ahead"
            (\_ ->
                walked
                    |> step Code.cursorBack
                    |> click "B"
                    |> (\( model, _ ) -> model.forward)
                    |> Expect.equal []
            )
        ]


{-| Saving a module writes its imports again, also of the modules a build writes, which the Code app
doesn't show.
-}
savedImports : Test
savedImports =
    Test.test "saving a module keeps its imports of BuildInfo and SourceCode"
        (\_ ->
            let
                text : String
                text =
                    "module A exposing (a)\n\nimport BuildInfo\nimport SourceCode\n\n\na =\n    ( BuildInfo.commit, SourceCode.sourceCode )\n"

                start : Code.Model
                start =
                    Code.init
            in
            (Code.save text { start | module_ = Just "A" }).saved
                |> SeqDict.get "A"
                |> Maybe.map Code.Module.text
                |> Expect.equal (Just text)
        )


{-| Ctrl+click: on a use goes to the definition, on a definition lists the uses.
-}
navigation : Test
navigation =
    let
        window =
            Coord.xy 832 1035

        scrollbar =
            "module Scrollbar exposing (marks)\n\nmarks =\n    1\n"

        editor =
            "module TextInputMultiline exposing (x)\n\nimport Scrollbar\n\nx =\n    Scrollbar.marks\n"

        start =
            Code.init
                |> (\init ->
                        { init
                            | saved =
                                modulesOf
                                    [ ( "Scrollbar", scrollbar )
                                    , ( "TextInputMultiline", editor )
                                    , ( "CodeEditor", "module CodeEditor exposing (y)\n\ny =\n    1\n" )
                                    ]
                        }
                   )

        boxStyle model =
            Code.style window model

        open name ( model, uiState ) =
            let
                ( model2, uiState2, _ ) =
                    clickCode (Code.Types.ModuleButton name) uiState model
            in
            ( Code.afterEvent uiState2 model2, uiState2 )

        typed uiState =
            CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)

        -- The cursor in the middle of the first `needle` in the open module, then Ctrl+click.
        clickOn needle ( model, uiState ) =
            let
                position =
                    (String.indexes needle (typed uiState) |> List.head |> Maybe.withDefault 0) + 2

                uiState2 =
                    Ui.insertElement
                        (UiId.Code Code.Types.Input)
                        (Ui.CodeEditorState
                            (CodeEditor.select
                                (boxStyle model)
                                position
                                position
                                (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
                            )
                        )
                        uiState
            in
            case Code.ctrlClick window TypeCheck.emptyCache uiState2 model of
                Just ( model3, uiState3 ) ->
                    ( Code.afterEvent uiState3 model3, uiState3 )

                Nothing ->
                    ( model, uiState2 )

        place ( model, uiState ) =
            ( model.module_, (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState).cursorPosition )

        usedFrom =
            ( start, Ui.init ) |> open "Scrollbar" |> clickOn "marks ="
    in
    Test.describe "Code Ctrl+click"
        [ Test.test "on a definition: the places it is used"
            (\_ ->
                usedFrom
                    |> (\( model, _ ) ->
                            Maybe.map
                                (\list -> List.map (\usage -> ( usage.module_, usage.line, usage.text )) list.found)
                                model.usages
                       )
                    |> Expect.equal (Just [ ( "TextInputMultiline", 5, "Scrollbar.marks" ) ])
            )
        , Test.test "on a use: the definition, in its module, and back again"
            (\_ ->
                let
                    onUse =
                        ( start, Ui.init ) |> open "TextInputMultiline" |> clickOn "marks"
                in
                [ place onUse
                , onUse
                    |> (\( model, uiState ) -> Code.cursorBack (boxStyle model) uiState model)
                    |> (\( model, uiState ) -> place ( model, uiState ))
                ]
                    |> Expect.equal [ ( Just "Scrollbar", 35 ), ( Just "TextInputMultiline", 78 ) ]
            )
        , Test.test "on a module's name: the module"
            (\_ ->
                ( start, Ui.init )
                    |> open "TextInputMultiline"
                    |> clickOn "Scrollbar.marks"
                    |> place
                    |> Expect.equal ( Just "Scrollbar", 35 )
            )
        , Test.test "on a saved picture's function: its definition in Assets.Drawings"
            (\_ ->
                ( Code.changeDrawings
                    (\_ -> [ { kind = Drawing.Painted, function = "sprite_My_cat", key = "abc-u-0" } ])
                    { start
                        | saved =
                            SeqDict.insert
                                "TextInputMultiline"
                                (Code.Module.fromText
                                    "module TextInputMultiline exposing (x)\n\nimport Assets.Drawings\n\nx =\n    Assets.Drawings.sprite_My_cat\n"
                                )
                                start.saved
                    }
                , Ui.init
                )
                    |> open "TextInputMultiline"
                    |> clickOn "sprite_My_cat"
                    |> place
                    |> Expect.equal ( Just "Assets.Drawings", 395 )
            )
        , Test.test "on a name from a package: nothing"
            (\_ ->
                ( { start
                    | saved =
                        SeqDict.insert
                            "TextInputMultiline"
                            (Code.Module.fromText
                                "module TextInputMultiline exposing (x)\n\n\nx =\n    String.length \"\"\n"
                            )
                            start.saved
                  }
                , Ui.init
                )
                    |> open "TextInputMultiline"
                    |> clickOn "length"
                    |> (\( model, _ ) -> ( model.module_, model.usages ))
                    |> Expect.equal ( Just "TextInputMultiline", Nothing )
            )
        ]


{-| Ctrl+click on local names (a `let`'s function, an argument) and on record fields, which
the type check tells apart.
-}
localNavigation : Test
localNavigation =
    let
        window =
            Coord.xy 832 1035

        counter =
            "module Counter exposing (Model, bump, total)\n\n\ntype alias Model =\n    { count : Int, name : String }\n\n\nbump : Model -> Model\nbump model =\n    let\n        step n =\n            n + 1\n    in\n    { model | count = step model.count }\n\n\ntotal : List Model -> Int\ntotal models =\n    List.sum (List.map .count models)\n"

        start =
            Code.init |> (\init -> { init | saved = modulesOf [ ( "Counter", counter ) ] })

        boxStyle model =
            Code.style window model

        opened =
            clickCode (Code.Types.ModuleButton "Counter") Ui.init start
                |> (\( model, uiState, _ ) -> ( Code.afterEvent uiState model, uiState ))

        at needle =
            String.indexes needle counter |> List.head |> Maybe.withDefault -1

        clickOn needle ( model, uiState ) =
            let
                position =
                    at needle + 1

                uiState2 =
                    Ui.insertElement
                        (UiId.Code Code.Types.Input)
                        (Ui.CodeEditorState
                            (CodeEditor.select
                                (boxStyle model)
                                position
                                position
                                (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
                            )
                        )
                        uiState
            in
            case Code.ctrlClick window TypeCheck.emptyCache uiState2 model of
                Just ( model3, uiState3 ) ->
                    ( Code.afterEvent uiState3 model3, uiState3 )

                Nothing ->
                    ( model, uiState2 )

        cursor ( _, uiState ) =
            (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState).cursorPosition

        usages ( model, _ ) =
            Maybe.map (\list -> ( list.name, List.map .position list.found )) model.usages

        -- The look for a field's uses, a module a frame, until it is done.
        searched ( model, _ ) =
            case model.usages of
                Just list ->
                    case String.split "." list.name of
                        [ alias, field ] ->
                            List.foldl
                                (\_ cache ->
                                    TypeCheckWorker.searchFrame
                                        (\name -> Code.moduleText name model)
                                        [ "Counter" ]
                                        { module_ = list.module_, alias = alias, field = field }
                                        cache
                                )
                                TypeCheck.emptyCache
                                (List.range 1 5)
                                |> TypeCheck.search
                                |> Maybe.map (\found -> List.map (\usage -> ( usage.line, usage.position )) found.found)

                        _ ->
                            Nothing

                Nothing ->
                    Nothing
    in
    Test.describe "Code Ctrl+click on locals and fields"
        [ Test.test "a let function's use goes to its definition"
            (\_ -> opened |> clickOn "step model" |> cursor |> Expect.equal (at "step n"))
        , Test.test "a let function's definition lists its uses"
            (\_ -> opened |> clickOn "step n" |> usages |> Expect.equal (Just ( "step", [ at "step model" ] )))
        , Test.test "an argument's use goes to the argument"
            (\_ -> opened |> clickOn "n + 1" |> cursor |> Expect.equal (at "n =\n"))
        , Test.test "a field read with an accessor goes to the type alias's field"
            (\_ -> opened |> clickOn ".count" |> cursor |> Expect.equal (at "count : Int"))
        , Test.test "a field in a record update goes to the type alias's field"
            (\_ -> opened |> clickOn "count = step" |> cursor |> Expect.equal (at "count : Int"))
        , Test.test "a type alias's field lists its uses"
            (\_ ->
                opened
                    |> clickOn "count : Int"
                    |> searched
                    |> Expect.equal
                        (Just [ ( 13, at "count = step" ), ( 13, at "count }" ), ( 18, at "count models" ) ])
            )
        ]


{-| Changing module saves the one that was open only when its text box has changes of
its own: a box that doesn't hold the module (a migration that couldn't carry it over
leaves it empty) mustn't empty the module, and is filled with it again as a program
starts.
-}
reopening : Test
reopening =
    let
        window =
            Coord.xy 832 1035

        start =
            Code.init
                |> (\init ->
                        { init
                            | saved =
                                modulesOf
                                    [ ( "A", "module A exposing (a)\n" ), ( "B", "module B exposing (b)\n" ) ]
                            , module_ = Just "A"
                        }
                   )

        emptied =
            Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState CodeEditor.init) Ui.init

        boxText uiState =
            CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
    in
    Test.describe "reopening"
        [ Test.test "an emptied box isn't saved over the module"
            (\_ ->
                let
                    ( model, _, _ ) =
                        clickCode (Code.Types.ModuleButton "B") emptied start
                in
                Code.moduleText "A" model |> Expect.equal (Just "module A exposing (a)\n")
            )
        , Test.test "changes in the box are saved"
            (\_ ->
                let
                    edited =
                        Ui.insertElement (UiId.Code Code.Types.Input)
                            (Ui.CodeEditorState
                                (CodeEditor.withText "module A exposing (a)\n"
                                    |> CodeEditor.replaceAll (Code.style window start) "module A exposing (a, b)\n"
                                )
                            )
                            Ui.init

                    ( model, _, _ ) =
                        clickCode (Code.Types.ModuleButton "B") edited start
                in
                Code.moduleText "A" model |> Maybe.map (String.contains "exposing (a, b)") |> Expect.equal (Just True)
            )
        , Test.test "an emptied box shows the module again as a program starts"
            (\_ -> boxText (Code.reloadShown emptied start) |> Expect.equal "module A exposing (a)\n")
        , Test.test "after a restart the box works out its syntax tree once"
            (\_ ->
                let
                    editor =
                        CodeEditor.withText "module A exposing (a)\n\n\na =\n    1\n"

                    document =
                        editor.document

                    -- As the Model is saved: without the declarations.
                    restarted =
                        Ui.insertElement (UiId.Code Code.Types.Input)
                            (Ui.CodeEditorState
                                { editor | document = { document | declarations = CodeEditor.Declarations.empty } }
                            )
                            Ui.init

                    synced =
                        Code.syncDeclarations start restarted |> Ui.getCodeEditor (UiId.Code Code.Types.Input)
                in
                Expect.equal ( editor, Nothing ) ( synced, CodeEditor.withDeclarations synced )
            )
        ]


{-| Alt+Enter on a function without a type annotation offers one first, and Enter writes
the type the type check worked out above it, as a change to the text in the box.
-}
annotating : Test
annotating =
    let
        window =
            Coord.xy 832 1035

        textB =
            "module B exposing (double, half)\n\nimport A\n\n\nhalf : Float -> Float\nhalf x =\n    x / 2\n\n\ndouble x =\n    A.scale 2 x\n"

        start =
            Code.init
                |> (\init ->
                        { init
                            | saved =
                                modulesOf
                                    [ ( "A"
                                      , "module A exposing (scale)\n\n\nscale : number -> number -> number\nscale a b =\n    a * b\n"
                                      )
                                    , ( "B", textB )
                                    ]
                            , module_ = Just "B"
                        }
                   )

        -- The cursor on `double`'s body.
        uiState =
            Ui.insertElement
                (UiId.Code Code.Types.Input)
                (Ui.CodeEditorState (CodeEditor.withText textB |> CodeEditor.select (Code.style window start) 105 105))
                Ui.init

        checked =
            List.foldl
                (\_ cache ->
                    Code.typeCheckFrame True 1000 Nothing uiState start cache
                        |> TypeCheckWorker.answerAll (\name -> Code.moduleText name start)
                )
                TypeCheck.emptyCache
                (List.range 1 10)

        opened =
            Code.openActions uiState start

        boxText ui =
            CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) ui)
    in
    Test.describe "Add type annotation"
        [ Test.test "offered first for a function without one"
            (\_ ->
                Maybe.map (\actions -> ( actions.declaration, actions.unannotated )) opened.actions
                    |> Expect.equal (Just ( "double", True ))
            )
        , Test.test "Enter writes the annotation above the function"
            (\_ ->
                Code.actionsKey (Code.style window opened) checked Keyboard.Enter uiState opened
                    |> Maybe.map (\( model, ui ) -> ( boxText ui, model.actions ))
                    |> Expect.equal
                        (Just ( String.replace "double x =" "double : number -> number\ndouble x =" textB, Nothing ))
            )
        , Test.test "not before the check is done"
            (\_ ->
                Code.actionsKey (Code.style window opened) TypeCheck.emptyCache Keyboard.Enter uiState opened
                    |> Maybe.map (\( _, ui ) -> boxText ui)
                    |> Expect.equal (Just textB)
            )
        ]


{-| Alt+Enter's "Find its recent calls", which Main has to do, and "Edit this function" for a call that was found.
-}
recentCalls : Test
recentCalls =
    let
        window : Coord Units.UiPixels
        window =
            Coord.xy 832 1035

        textThatRan : String
        textThatRan =
            Code.moduleText "Calculator" Code.init |> Maybe.withDefault ""

        lineOf : String -> String -> Int
        lineOf start text =
            String.lines text
                |> List.indexedMap Tuple.pair
                |> List.filter (\( _, line ) -> String.startsWith start line)
                |> List.head
                |> Maybe.map (\( index, _ ) -> index + 1)
                |> Maybe.withDefault 0

        -- With a function added above the others.
        changed : String
        changed =
            String.replace "onClick : " "added : Int -> Int\nadded a =\n    a\n\n\nonClick : " textThatRan

        ( edited, editedUi ) =
            let
                code : Code.Model
                code =
                    Code.init
            in
            Code.editRunning
                window
                { module_ = "Calculator", line = lineOf "onClick _" textThatRan }
                Ui.init
                { code | saved = modulesOf [ ( "Calculator", changed ) ] }
    in
    Test.describe "Recent calls"
        [ Test.test "opens your version of the function"
            (\_ ->
                ( edited.module_
                , CodeEditor.cursorLineAndColumn (Ui.getCodeEditor (UiId.Code Code.Types.Input) editedUi) |> Tuple.first
                )
                    |> Expect.equal ( Just "Calculator", lineOf "onClick : " changed - 1 )
            )
        , Test.test "knows that it was changed"
            (\_ ->
                List.map (Code.versionHere editedUi edited) [ "Calculator", "Color", "List" ]
                    |> Expect.equal [ Code.ChangedVersion, Code.SameVersion, Code.NoVersion ]
            )
        , Test.test "are asked for from the Alt+Enter menu"
            (\_ ->
                let
                    event =
                        TestEvent.sized window
                in
                Code.onClick
                    []
                    TypeCheck.emptyCache
                    { event | uiState = editedUi.uiState, focus = Just Code.Types.Input }
                    (Code.Types.ActionButton 2)
                    (Code.openActions editedUi edited)
                    |> Tuple.second
                    |> Expect.equal (Code.FindCalls "Calculator.onClick")
            )
        ]


{-| Alt+Enter in the migration made here: writing the function for a type (WireGen.Generate.migrationOf).
-}
writeMigration : Test
writeMigration =
    let
        window =
            Coord.xy 1920 1035

        text =
            "module Evergreen.Migrate.Local exposing (model)\n\nimport Evergreen.Local.Main\nimport Evergreen.LocalNew.Main\n\n\nmodel : Evergreen.Local.Main.Model -> Evergreen.LocalNew.Main.Model\nmodel old =\n    { states = Evergreen.LocalNew.Main.States (List.map migrate_Things_State old.states), kind = Unimplemented }\n"

        start =
            Code.init
                |> (\init ->
                        { init
                            | saved =
                                modulesOf
                                    [ ( "Evergreen.Migrate.Local", text )
                                    , ( "Evergreen.Local.Main"
                                      , "module Evergreen.Local.Main exposing (..)\n\nimport Evergreen.Local.History.Types\nimport Evergreen.Local.Things\n\n\ntype alias Model =\n    { states : List Evergreen.Local.Things.State, kind : Evergreen.Local.History.Types.Kind, row : Evergreen.Local.History.Types.Row, modes : ( Evergreen.Local.History.Types.Mode, Evergreen.Local.Things.Mode ) }\n"
                                      )
                                    , ( "Evergreen.LocalNew.Main"
                                      , "module Evergreen.LocalNew.Main exposing (..)\n\nimport Evergreen.LocalNew.Git.Types\nimport Evergreen.LocalNew.Things\n\n\ntype alias Model =\n    { states : States, kind : Evergreen.LocalNew.Git.Types.Kind, row : Evergreen.LocalNew.Git.Types.Line, mode : Evergreen.LocalNew.Git.Types.Mode }\n\n\ntype States\n    = States (List Evergreen.LocalNew.Things.State)\n"
                                      )
                                    , ( "Evergreen.Local.Things"
                                      , "module Evergreen.Local.Things exposing (..)\n\n\ntype State\n    = On Int\n    | Off\n\n\ntype Mode\n    = Fast\n    | Slow\n"
                                      )
                                    , ( "Evergreen.LocalNew.Things"
                                      , "module Evergreen.LocalNew.Things exposing (..)\n\n\ntype State\n    = On Int\n    | Off\n    | Broken\n"
                                      )
                                    , ( "Evergreen.Local.History.Types"
                                      , "module Evergreen.Local.History.Types exposing (..)\n\n\ntype Kind\n    = Old\n    | New\n\n\ntype Row\n    = Row Int\n\n\ntype Mode\n    = Fast\n    | Slow\n"
                                      )
                                    , ( "Evergreen.LocalNew.Git.Types"
                                      , "module Evergreen.LocalNew.Git.Types exposing (..)\n\n\ntype Kind\n    = Old\n    | New\n\n\ntype Line\n    = Row Int\n\n\ntype Mode\n    = Fast\n    | Slow\n"
                                      )
                                    ]
                            , module_ = Just "Evergreen.Migrate.Local"
                        }
                   )

        -- The cursor on migrate_Things_State.
        cursor =
            (String.indexes "migrate_Things" text |> List.head |> Maybe.withDefault 0) + 3

        uiState =
            Ui.insertElement
                (UiId.Code Code.Types.Input)
                (Ui.CodeEditorState
                    (CodeEditor.withText text |> CodeEditor.select (Code.style window start) cursor cursor)
                )
                Ui.init

        style =
            Code.style window start

        -- The last action in the menu (after Move, Rename and Stop exposing), which shows the box.
        ( asked, askedUi ) =
            Code.doAction style TypeCheck.emptyCache 3 uiState (Code.openActions uiState start)

        typed name =
            Ui.insertElement (UiId.Code Code.Types.MigrationTypeInput)
                (Ui.TextInputState
                    { current = { text = name, cursorPosition = 0, cursorSize = 0 }
                    , undoHistory = []
                    , redoHistory = []
                    , lastClick = Nothing
                    }
                )
                askedUi

        enter ui =
            Code.migrationTypeKey style Keyboard.Enter ui asked |> Maybe.withDefault ( asked, ui )

        boxText ui =
            CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) ui)
    in
    Test.describe "Write a type's migration function"
        [ Test.test "for the migration function the cursor is on, at the end"
            (\_ ->
                boxText (Tuple.second (enter askedUi))
                    |> String.endsWith
                        "\n\n\nmigrate_Things_State : Evergreen.Local.Things.State -> Evergreen.LocalNew.Things.State\nmigrate_Things_State old =\n    case old of\n        Evergreen.Local.Things.On w3_x0 ->\n            Evergreen.LocalNew.Things.On w3_x0\n\n        Evergreen.Local.Things.Off ->\n            Evergreen.LocalNew.Things.Off\n"
                    |> Expect.equal True
            )
        , Test.test "with the imports it needs"
            (\_ ->
                String.contains
                    "\nimport Evergreen.Local.Main\nimport Evergreen.Local.Things\nimport Evergreen.LocalNew.Main\nimport Evergreen.LocalNew.Things\n\n\nmodel :"
                    (boxText (Tuple.second (enter askedUi)))
                    |> Expect.equal True
            )
        , Test.test "a type that only went to another module is found there, by its new name"
            (\_ ->
                boxText (Tuple.second (enter (typed "Git.Kind")))
                    |> String.contains
                        "\nmigrate_Git_Types_Kind : Evergreen.Local.History.Types.Kind -> Evergreen.LocalNew.Git.Types.Kind\n"
                    |> Expect.equal True
            )
        , Test.test "or by its old one, and the menu says which it was"
            (\_ ->
                (Tuple.first (enter (typed "History.Types.Kind"))).actions
                    |> Maybe.map .step
                    |> Expect.equal
                        (Just
                            (Code.Types.ActionMessage
                                True
                                "Added migrate_Git_Types_Kind at the end. Git.Types.Kind was History.Types.Kind."
                            )
                        )
            )
        , Test.test "one that also has another name is found by where it is"
            (\_ ->
                boxText (Tuple.second (enter (typed "Git.Line")))
                    |> String.contains
                        "\nmigrate_Git_Types_Line : Evergreen.Local.History.Types.Row -> Evergreen.LocalNew.Git.Types.Line\n"
                    |> Expect.equal True
            )
        , Test.test "one that could be either of two of its name isn't: both are offered"
            (\_ ->
                case Maybe.map .step (Tuple.first (enter (typed "Git.Mode"))).actions of
                    Just (Code.Types.WritingMigration _ renames) ->
                        Expect.equal
                            [ ( "History.Types.Mode", "Git.Types.Mode" ), ( "Things.Mode", "Git.Types.Mode" ) ]
                            renames

                    _ ->
                        Expect.fail "nothing was offered"
            )
        , Test.test "and picking one writes it"
            (\_ ->
                let
                    ( offered, offeredUi ) =
                        enter (typed "Git.Mode")
                in
                boxText (Tuple.second (Code.doAction style TypeCheck.emptyCache 1 offeredUi offered))
                    |> String.contains
                        "\nmigrate_Git_Types_Mode : Evergreen.Local.Things.Mode -> Evergreen.LocalNew.Git.Types.Mode\n"
                    |> Expect.equal True
            )
        ]


moduleSearch : Test
moduleSearch =
    let
        model =
            Code.init

        results typed =
            Code.moduleSearchResults
                typed
                (Code.filesOf
                    { model | saved = SeqDict.insert "Evergreen.Migrate.Local" (Code.Module.fromText "") model.saved }
                )
    in
    Test.describe "Module search"
        [ Test.test "emi finds Evergreen.Migrate.Local"
            (\_ -> List.member "Evergreen.Migrate.Local" (results "emi") |> Expect.equal True)
        , Test.test "but not the frozen versions or their migrations"
            (\_ ->
                Code.moduleSearchResults "Evergreen"
                    (Code.filesOf
                        { model
                            | saved =
                                modulesOf
                                    [ ( "Evergreen.V58.Main", "" )
                                    , ( "Evergreen.Migrate.V58", "" )
                                    , ( "Evergreen.Local.Main", "" )
                                    ]
                        }
                    )
                    |> List.filter (String.startsWith "Evergreen.")
                    |> Expect.equal []
            )
        , Test.test "the best match comes first"
            (\_ -> List.head (results "ui") |> Expect.equal (Just "Ui"))
        , Test.test "nothing matches letters that aren't in order"
            (\_ -> results "zzzzqq" |> Expect.equal [])
        ]


{-| "Go to this commit" while a module it changed is open: the box shows the commit's
text, and Build and run builds that, not the text the box held before (2026-12-07: a
build of 3c0c660 had the old MidiViewer.Songs).
-}
checkingOut : Test
checkingOut =
    let
        builtColor =
            SeqDict.get "Color" SourceCode.sourceCode |> Maybe.withDefault ""

        changed =
            builtColor ++ "\n\nadded : Int\nadded =\n    1\n"

        start =
            Code.init
                |> (\init -> { init | module_ = Just "Color", saved = modulesOf [ ( "Ui", "module Ui, changed" ) ] })

        boxBefore =
            Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState (CodeEditor.withText builtColor)) Ui.init

        ( checkedOut, uiState ) =
            Code.checkoutCommit
                (Git.CommitHash.fromString (String.repeat 40 "a"))
                (SourceCode.sourceCode
                    |> SeqDict.toList
                    |> List.map (\( name, text ) -> ( String.replace "." "/" name ++ ".elm", text ))
                    |> SeqDict.fromList
                    |> SeqDict.insert "Color.elm" changed
                )
                boxBefore
                start

        builtColorText effects =
            List.filterMap
                (\effect ->
                    case effect of
                        Effect.Build { modules } ->
                            modules
                                |> List.filter (\( path, _ ) -> path == "Color.elm")
                                |> List.head
                                |> Maybe.map Tuple.second

                        _ ->
                            Nothing
                )
                effects
    in
    Test.describe "Going to a commit"
        [ Test.test "no build is said to have failed once its note is closed"
            (\_ ->
                let
                    view : Code.Model -> Ui.Element UiId
                    view model =
                        Code.view
                            Ui.noLazyCache
                            (Replay.tabs Replay.init)
                            (Coord.xy 1920 1035)
                            (CodeEditor.withText "")
                            ""
                            ""
                            ""
                            ""
                            Nothing
                            False
                            TypeCheck.emptyCache
                            model
                in
                view { checkedOut | showErrors = False }
                    |> Expect.equal (view { checkedOut | showErrors = False, build = Nothing })
            )
        , Test.test "the changes go in a stash, and the modules are the commit's"
            (\_ ->
                ( List.map (\stash -> SeqDict.keys stash.saved) checkedOut.stashes
                , SeqDict.keys checkedOut.saved
                , checkedOut.head.commit
                )
                    |> Expect.equal ( [ [ "Ui" ] ], [], Git.CommitHash.fromString (String.repeat 40 "a") )
            )
        , Test.test "the box shows the commit's text"
            (\_ -> CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState) |> Expect.equal changed)
        , Test.test "Build and run builds the commit's text"
            (\_ ->
                let
                    effects =
                        clickBuild uiState checkedOut
                in
                builtColorText effects |> List.map (String.contains "added : Int") |> Expect.equal [ True ]
            )
        , Test.test "even if the box wasn't reloaded, an unedited box isn't saved over the commit's text"
            (\_ ->
                let
                    effects =
                        clickBuild boxBefore checkedOut
                in
                builtColorText effects |> List.map (String.contains "added : Int") |> Expect.equal [ True ]
            )
        ]


{-| A click on Build and run, and the effects of the build once its modules are checked. Only
Color is among them, as checking them all takes minutes here.
-}
clickBuild : Ui.Model UiId -> Code.Model -> List Effect
clickBuild uiState model =
    let
        head : Code.Types.Head
        head =
            model.head

        ( clicked, _, _ ) =
            clickCode
                Code.Types.BuildButton
                uiState
                { model | head = { head | files = SeqDict.filter (\name _ -> name == "Color") head.files } }
    in
    TypeCheckWorker.checkedBuild clicked |> Maybe.map Tuple.second |> Maybe.withDefault []


{-| A click in the Code app: its Model, the UI's state and the effects after it.
-}
clickCode : Code.Types.UiId -> Ui.Model UiId -> Code.Model -> ( Code.Model, Ui.Model UiId, List Effect )
clickCode id uiState model =
    let
        event =
            TestEvent.sized (Coord.xy 832 1035)

        ( clicked, outMsg ) =
            Code.onClick
                []
                TypeCheck.emptyCache
                { event | uiState = uiState.uiState, focus = Maybe.andThen codeId uiState.focus }
                id
                model
    in
    case outMsg of
        Code.Changed changedUiState effects ->
            ( clicked, changedUiState, effects )

        Code.KeyUsed ->
            ( clicked, uiState, [] )

        Code.FindCalls _ ->
            ( clicked, uiState, [] )

        Code.NoOutMsg ->
            ( clicked, uiState, [] )


codeId : UiId -> Maybe Code.Types.UiId
codeId id =
    case id of
        UiId.Code codeUiId ->
            Just codeUiId

        _ ->
            Nothing


sourceLinks : Test
sourceLinks =
    Test.describe "UI Source Map links"
        [ Test.test
            "the same text has no different line"
            (\_ -> Code.firstDifferentLine "a\nb\n" "a\nb\n" |> Expect.equal Nothing)
        , Test.test
            "the first changed line"
            (\_ -> Code.firstDifferentLine "a\nb\nc" "a\nx\nc" |> Expect.equal (Just 2))
        , Test.test
            "a shorter text differs after its last line"
            (\_ -> Code.firstDifferentLine "a\nb\nc" "a\nb" |> Expect.equal (Just 3))
        ]


{-| A commit takes new pictures only once code uses them, and takes deleted ones out.
-}
committingPictures : Test
committingPictures =
    let
        entry : String -> Drawing.Entry
        entry function =
            { kind = Drawing.Vector, function = function, key = "a-u-0" }

        start =
            Code.init

        drawn =
            Code.changeDrawings (Drawing.withSaved (entry "sprite_new")) start

        using name model =
            { model
                | saved =
                    SeqDict.insert
                        "TextInputMultiline"
                        (Code.Module.fromText
                            ("module TextInputMultiline exposing (x)\n\nimport Assets.Drawings\n\nx =\n    Assets.Drawings."
                                ++ name
                                ++ "\n"
                            )
                        )
                        model.saved
            }

        functions model =
            SeqDict.get "Assets.Drawings" (Code.modulesToCommit model)
                |> Maybe.map (\text -> List.map .function (Drawing.entriesOf text))

        inHead =
            List.map .function (Code.headDrawings start)
    in
    Test.describe "Committing pictures"
        [ Test.test "a new picture no code uses stays here"
            (\_ -> Code.modulesToCommit drawn |> SeqDict.member "Assets.Drawings" |> Expect.equal False)
        , Test.test "one that code uses goes in"
            (\_ -> functions (using "sprite_new" drawn) |> Expect.equal (Just (List.sort ("sprite_new" :: inHead))))
        , Test.test "a longer name isn't a use"
            (\_ -> Code.drawingUsed "sprite_new" (using "sprite_newer" drawn) |> Expect.equal False)
        , Test.test "deleting a committed picture is committed"
            (\_ ->
                Code.changeDrawings (List.filter (\other -> other.function /= "sprite_Chess_pawn")) start
                    |> functions
                    |> Expect.equal (Just (List.filter ((/=) "sprite_Chess_pawn") inHead |> List.sort))
            )
        ]


{-| The suggestions show once a character is typed, not for a click or an arrow key.
-}
autocomplete : Test
autocomplete =
    let
        counter =
            "module Counter exposing (marks)\n\ntype alias Tally =\n    { amount : Int }\n\n\nmarks : Int\nmarks =\n    1\n\n\nother : Int\nother =\n    \n"

        start =
            Code.init |> (\init -> { init | saved = modulesOf [ ( "Counter", counter ) ] })

        input =
            UiId.Code Code.Types.Input

        editor uiState =
            Ui.getCodeEditor input uiState

        -- The module open, the code box focused and the cursor on the last line of code.
        opened =
            let
                ( model, uiState, _ ) =
                    clickCode (Code.Types.ModuleButton "Counter") Ui.init start

                end =
                    String.length counter - 1
            in
            ( model
            , Ui.insertElement input
                (Ui.CodeEditorState (CodeEditor.select (Code.style (Coord.xy 832 1035) model) end end (editor uiState)))
                uiState
                |> Ui.setFocus (Just input)
            )

        event uiState =
            TestEvent.sized (Coord.xy 832 1035)
                |> (\base -> { base | uiState = uiState.uiState, focus = Just Code.Types.Input, hasFocus = True })

        -- A key as Main does it: the app first, then the text box.
        press key ( model, uiState ) =
            let
                ( pressed, outMsg ) =
                    Code.onKey TypeCheck.emptyCache (event uiState) { key = key, repeat = False } model
            in
            case outMsg of
                Code.Changed changed _ ->
                    ( pressed, changed )

                Code.KeyUsed ->
                    ( pressed, uiState )

                Code.FindCalls _ ->
                    ( pressed, uiState )

                Code.NoOutMsg ->
                    case key of
                        Keyboard.Character character ->
                            let
                                typed =
                                    Ui.insertElement
                                        input
                                        (Ui.CodeEditorState
                                            (CodeEditor.paste
                                                (Code.style (Coord.xy 832 1035) pressed)
                                                character
                                                (editor uiState)
                                            )
                                        )
                                        uiState
                            in
                            ( Code.onTextInput TypeCheck.emptyCache (event typed) Code.Types.Input "" pressed
                                |> Tuple.first
                            , typed
                            )

                        _ ->
                            ( pressed, uiState )

        typeText text state =
            List.foldl (\c soFar -> press (Keyboard.Character (String.fromChar c)) soFar) state (String.toList text)

        click ( model, uiState ) =
            let
                ( clicked, clickedUiState, _ ) =
                    clickCode Code.Types.Input uiState model
            in
            ( clicked, clickedUiState |> Ui.setFocus (Just input) )

        lastWord ( _, uiState ) =
            CodeEditor.text (editor uiState) |> String.words |> List.reverse |> List.head
    in
    Test.describe "Code autocomplete"
        [ Test.test "Tab takes a suggestion for what was typed"
            (\_ -> opened |> typeText "mar" |> press Keyboard.Tab |> lastWord |> Expect.equal (Just "marks"))
        , Test.test "a field typed with a letter left out"
            (\_ ->
                opened |> typeText "tally.amnt" |> press Keyboard.Tab |> lastWord |> Expect.equal (Just "tally.amount")
            )
        , Test.test "none after a click"
            (\_ -> opened |> typeText "mar" |> click |> press Keyboard.Tab |> lastWord |> Expect.equal (Just "mar"))
        , Test.test "Ctrl+Space asks for them again"
            (\_ ->
                let
                    ( model, uiState ) =
                        opened |> typeText "mar" |> click

                    event1 =
                        event uiState

                    asked =
                        Code.onKey
                            TypeCheck.emptyCache
                            { event1 | ctrl = True }
                            { key = Keyboard.Spacebar, repeat = False }
                            model
                            |> Tuple.first
                in
                ( asked, uiState ) |> press Keyboard.Tab |> lastWord |> Expect.equal (Just "marks")
            )
        , Test.test "none after an arrow key"
            (\_ ->
                opened
                    |> typeText "mar"
                    |> press Keyboard.ArrowRight
                    |> press Keyboard.Tab
                    |> lastWord
                    |> Expect.equal (Just "mar")
            )
        , Test.test "Escape hides them and keeps the focus"
            (\_ ->
                opened
                    |> typeText "mar"
                    |> press Keyboard.Escape
                    |> (\( model, uiState ) -> ( uiState.focus, ( model, uiState ) |> press Keyboard.Tab |> lastWord ))
                    |> Expect.equal ( Just input, Just "mar" )
            )
        , Test.test "a click on a suggestion takes it"
            (\_ ->
                let
                    ( model, uiState ) =
                        opened |> typeText "mar"

                    ( clicked, clickedUiState, _ ) =
                        clickCode (Code.Types.SuggestionButton 0) uiState model
                in
                lastWord ( clicked, clickedUiState ) |> Expect.equal (Just "marks")
            )
        ]


modulesOf : List ( String, String ) -> SeqDict String Code.Module.Module
modulesOf texts =
    Code.Module.fromTexts SeqDict.empty (SeqDict.fromList texts)


textsOf : SeqDict String Code.Module.Module -> List ( String, String )
textsOf saved =
    SeqDict.toList saved |> List.map (Tuple.mapSecond Code.Module.text)
