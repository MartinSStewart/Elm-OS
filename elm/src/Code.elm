module Code exposing
    ( Model
    , OutMsg(..)
    , Suggestions
    , VersionHere(..)
    , actionsKey
    , afterEvent
    , applyStash
    , applyStashOn
    , audio
    , awaitedCommit
    , buildUpdate
    , changeDrawings
    , checkedText
    , checkoutCommit
    , committed
    , ctrlClick
    , currentDrawings
    , cursorBack
    , cursorForward
    , doAction
    , drawingAt
    , drawingUsages
    , drawingUsed
    , dropStash
    , editRunning
    , filesOf
    , firstDifferentLine
    , goToLine
    , goToUsage
    , headDrawings
    , httpResponse
    , init
    , keyTyped
    , localTypes
    , migrationNeeded
    , migrationTypeKey
    , moduleSearchResults
    , moduleSearchText
    , moduleText
    , modulesListAsked
    , modulesToCommit
    , moveTargetText
    , narrow
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , openActions
    , programStarted
    , readModules
    , reloadShown
    , restored
    , rulesAnswer
    , runningChangedModules
    , runningCommit
    , save
    , shiftPressed
    , startCheckedBuild
    , stashBaseCommit
    , style
    , syncChanges
    , syncDeclarations
    , syncSearch
    , tabPadding
    , tabSectionPad
    , testFact
    , tokenText
    , typeCheckAnswer
    , typeCheckFrame
    , uncommittedChanges
    , uncommittedModules
    , versionHere
    , view
    , windowSizes
    , withPictures
    , wrongSourceLinks
    )

{-| The Code app: Elm OS's own Elm modules, coloured as code (ElmSyntax.elm), to read
and change.

It works like a git working copy: `head` is the commit the modules are at, with the text of
each, and `saved` and `removed` are the changes to them, which last across restarts as part of
the Model. Nothing but the person's own steps changes them: a build running here, or any
other program starting, never mixes its code in. A program of other code (a USB install, an
update, going back to the deployed build) puts the changes in a stash on their commit
(`stashes`, like `git stash`), and the modules are that program's exactly. Going to a commit
does the same. A stash is applied with a three-way merge (Code.Merge), conflicts between
git's markers.

Build sends every module (saved or as built) to the host, which compiles Elm OS on this
computer and switches to the new build, carrying the Model over (host/init/src/build.rs).
It refuses a build whose Model has other types: that would need a migration.

Commit and push sends the saved modules to GitHub as a commit (Code/GitHub.elm).

Modules are kept as syntax trees, not text (Code.Module): `moduleText` gives the text.

-}

import App
import Array exposing (Array)
import BuildInfo
import Bytes exposing (Bytes)
import CheckedCode
import Code.Annotate
import Code.Fields
import Code.GitHub
import Code.Imports
import Code.Index
import Code.Locals
import Code.Merge
import Code.Module
import Code.Move
import Code.NewApp
import Code.StashId
import Code.Suggest
import Code.Tree
import Code.Types
import Code.Undo
import CodeEditor
import CodeEditor.Declarations
import CodeEditor.Document
import CodeEditor.Header
import Color exposing (Color)
import Compiler.Checker
import Compiler.Core.Annotation
import Compiler.IR.Canonical
import Compiler.IR.Canonical.Interface
import Compiler.IR.Source
import Compiler.Parse.Module
import Coord exposing (Coord)
import Dict
import DiffView
import Drawing
import Effect exposing (Effect)
import Formatter
import Generated.PackageInterfaces
import Git.CommitHash
import Git.Diff
import GithubApiKey exposing (GithubApiKey)
import Json.Encode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Set exposing (Set)
import SourceCode
import Sprite
import TextInput
import TypeCheck
import TypeCheck.Packages
import TypeCheck.Run
import TypeCheck.Saved
import Ui
import UiId exposing (UiId)
import Units
import WireGen.Generate
import Workers


type alias Model =
    { -- The commit the modules are at, and its text of each (see the top).
      head : Code.Types.Head

    -- The module being edited, by name.
    , module_ : Maybe String

    -- Modules whose text was changed and saved, by name, and the head's modules removed.
    , saved : SeqDict String Code.Module.Module
    , removed : List String

    -- Changes put aside, newest first, and the id the next stash or Build and run gets.
    , stashes : List Code.Types.Stash
    , nextId : Int

    -- The program that last started (the host's name for its build), and which of the
    -- Build and runs asked for here (`treeId`) are still to start, newest first: a program
    -- that is neither is other code, and the changes go in a stash.
    , program : String
    , asked : List String

    -- The last build asked for, as the host last said it was going.
    , build : Maybe Code.Types.BuildStatus

    -- The last build's errors show instead of the text.
    , showErrors : Bool

    -- What a commit would hold, the message and Push show instead of the text.
    , committing : Bool
    , git : Code.Types.Git

    -- What commits are pushed with and the Git app reads commits with, as saved in the
    -- options, and whether the options show instead of the text.
    , githubApiKey : Maybe GithubApiKey
    , showOptions : Bool

    -- The box for a new app's name shows instead of the text, and why the last name typed
    -- couldn't be used, if it couldn't.
    , newApp : Maybe { problem : Maybe String }

    -- The find and replace bar shows over the code (what is typed in it is in the UI's
    -- state, under FindInput and ReplaceInput).
    , finding : Bool
    , findOptions : CodeEditor.Document.SearchOptions

    -- Where the cursor jumped from, newest first, and where it was before going back
    -- through them (Alt+Shift+Left and Right). `lastPlace` is where it was after the last
    -- event, to tell when it moves far.
    , back : List Code.Types.Place
    , forward : List Code.Types.Place
    , lastPlace : Maybe Code.Types.Place

    -- The search over the modules (double Shift): the place of the one Enter opens in the
    -- results, while it shows (what is typed is in the UI's state, under ModuleSearchInput).
    , moduleSearch : Maybe Int

    -- The list of modules shows over the code, in a window too narrow to have it beside
    -- the code (`narrow`).
    , showModules : Bool

    -- When Shift was last pressed (milliseconds), to tell a double press.
    , lastShift : Maybe Int

    -- When a key other than Shift was last pressed: a double Shift just after typing is
    -- capital letters, not the search.
    , lastKey : Maybe Int

    -- Where a definition is used, shown under the code after Ctrl+click on it.
    , usages : Maybe Code.Types.UsageList

    -- The Alt+Enter menu, by the cursor.
    , actions : Maybe Code.Types.Actions

    -- The autocomplete.
    , suggesting : Suggestions

    -- What there is to undo in the modules that aren't open, by name, and the changes to
    -- several modules that are steps of those histories, by id. Going to other code forgets both.
    , histories : SeqDict String CodeEditor.History
    , shared : SeqDict Int Code.Undo.Shared

    -- Undoing this change would lose others, as the message by the cursor says: Ctrl+Z again does it.
    , confirmUndo : Maybe Int
    }


{-| The autocomplete only shows once a character is typed: a click or moving the cursor
hides it.
-}
type Suggestions
    = NoSuggestions
    | -- A character is being typed: once it is in the text, what could follow it is worked
      -- out.
      TypingCharacter
    | Listed SuggestionList


{-| What could be typed at the cursor, for the module with this name, its text at this
`revision` and the cursor at this place, and which of `items` Tab takes (from 0), moved by
Ctrl+Up and Down.
-}
type alias SuggestionList =
    { module_ : String
    , revision : Int
    , cursor : Int
    , items : List Code.Suggest.Item
    , picked : Int
    }


init : Model
init =
    { head = runningHead SeqDict.empty
    , module_ = Nothing
    , saved = SeqDict.empty
    , removed = []
    , stashes = []
    , nextId = 1
    , program = ""
    , asked = []
    , build = Nothing
    , showErrors = False
    , committing = False
    , git = Code.GitHub.init
    , githubApiKey = Nothing
    , showOptions = False
    , newApp = Nothing
    , finding = False
    , findOptions = { matchCase = False, wholeWord = False }
    , back = []
    , forward = []
    , lastPlace = Nothing
    , moduleSearch = Nothing
    , showModules = False
    , lastShift = Nothing
    , lastKey = Nothing
    , usages = Nothing
    , actions = Nothing
    , suggesting = NoSuggestions
    , histories = SeqDict.empty
    , shared = SeqDict.empty
    , confirmUndo = Nothing
    }


{-| Whether the module being edited (if any) shows, and not something else in its place.
-}
codeShown : Model -> Bool
codeShown model =
    not model.showErrors && not model.committing && not model.showOptions && model.newApp == Nothing


{-| A module's text: as saved here, or as the head commit has it.
-}
moduleText : String -> Model -> Maybe String
moduleText name model =
    case SeqDict.get name model.saved of
        Just module_ ->
            Just (Code.Module.text module_)

        Nothing ->
            if List.member name model.removed then
                Nothing

            else
                headText name model


{-| A module's text as the head commit has it.
-}
headText : String -> Model -> Maybe String
headText name model =
    SeqDict.get name model.head.files |> Maybe.map Code.Module.text


{-| The modules the running program was made from (SourceCode.elm), but the migration from
other Model types it was made with, if any, and the copies of the types it is between
(`isLocalMigrationModule`): those were for that build, and the next migration is from its
types, with copies the host writes for it (`localTypes`). Keeping them would check and
build the next migration against the wrong types. Nor BuildInfo and SourceCode, which a
build gets written for it.
-}
runningSource : SeqDict String String
runningSource =
    SeqDict.filter (\name _ -> not (isLocalMigrationModule name || isWrittenForBuild name)) SourceCode.sourceCode


isWrittenForBuild : String -> Bool
isWrittenForBuild name =
    name == "BuildInfo" || name == "SourceCode"


{-| The commit the running program was made from, and its modules: those `before` has already
are taken from there.
-}
runningHead : SeqDict String Code.Module.Module -> Code.Types.Head
runningHead before =
    { commit = Git.CommitHash.fromString BuildInfo.commit
    , branch = BuildInfo.branch
    , files = Code.Module.fromTexts before runningCommitTexts
    }


{-| Each module's text at the commit the running program was made from: a build made here says
which modules it changed and their text at that commit (BuildInfo.base).
-}
runningCommitTexts : SeqDict String String
runningCommitTexts =
    List.foldl
        (\( name, text ) files ->
            case text of
                Just commitText ->
                    SeqDict.insert name commitText files

                Nothing ->
                    SeqDict.remove name files
        )
        runningSource
        BuildInfo.base


{-| `runningSource` as the modules' texts are made from after a start (`Code.Module.restored`).
-}
shippedTexts : Code.Module.Shipped
shippedTexts =
    Code.Module.shipped runningSource


{-| Every module: the head commit's and those made here (by moving code to a new module),
but those removed, in order.
-}
moduleNames : Model -> List String
moduleNames model =
    moduleNamesIn model.head.files model.saved model.removed


filesOf : Model -> Code.Types.Files
filesOf model =
    { head = model.head.files, saved = model.saved, removed = model.removed }


textIn : Code.Types.Files -> String -> Maybe String
textIn files name =
    case SeqDict.get name files.saved of
        Just module_ ->
            Just (Code.Module.text module_)

        Nothing ->
            if List.member name files.removed then
                Nothing

            else
                SeqDict.get name files.head |> Maybe.map Code.Module.text


moduleNamesOf : Code.Types.Files -> List String
moduleNamesOf files =
    moduleNamesIn files.head files.saved files.removed


moduleNamesIn : SeqDict String module_ -> SeqDict String module_ -> List String -> List String
moduleNamesIn headFiles saved removed =
    SeqDict.keys headFiles
        ++ List.filter (\name -> not (SeqDict.member name headFiles)) (SeqDict.keys saved)
        |> List.filter (\name -> not (List.member name removed))
        |> List.sort


type ModuleTree
    = ModuleTree (SeqDict String { isModule : Bool, children : ModuleTree })


insertModuleTree : List String -> ModuleTree -> ModuleTree
insertModuleTree parts (ModuleTree dict) =
    case parts of
        head :: rest ->
            SeqDict.update
                head
                (\maybe ->
                    case maybe of
                        Just record ->
                            { isModule = record.isModule || List.isEmpty rest
                            , children = insertModuleTree rest record.children
                            }
                                |> Just

                        Nothing ->
                            { isModule = List.isEmpty rest
                            , children = insertModuleTree rest (ModuleTree SeqDict.empty)
                            }
                                |> Just
                )
                dict
                |> ModuleTree

        [] ->
            ModuleTree dict


moduleNameTree : List String -> ModuleTree
moduleNameTree names =
    names
        |> List.foldl
            (\name dict -> insertModuleTree (String.split "." name) dict)
            (ModuleTree SeqDict.empty)


buildModuleNames : Model -> List String
buildModuleNames =
    moduleNames


{-| Whether the module was changed and saved here.
-}
isEdited : String -> SeqDict String module_ -> Bool
isEdited name saved =
    SeqDict.member name saved


{-| Whether the module was saved here with another text than the head commit has.
-}
differsFromBuilt : String -> Model -> Bool
differsFromBuilt name model =
    moduleText name model /= headText name model


{-| Whether the modules differ from what the running program was made from (SourceCode.elm):
if none does, building would only make the running program again.
-}
differsFromRunning : Model -> Bool
differsFromRunning model =
    let
        names : List String
        names =
            moduleNames model
    in
    List.length names
        /= SeqDict.size runningSource
        || List.any (\name -> moduleText name model /= SeqDict.get name runningSource) names


{-| The saved modules whose text isn't what the last push committed: changes no commit has.
(Even when the running build was made from them.)
-}
uncommittedModules : Model -> List String
uncommittedModules model =
    List.map Tuple.first (uncommittedChanges model)


{-| `uncommittedModules` with their texts.
-}
uncommittedChanges : Model -> List ( String, String )
uncommittedChanges model =
    let
        changes : List ( String, String )
        changes =
            SeqDict.foldr
                (\name module_ acc ->
                    let
                        text : String
                        text =
                            Code.Module.text module_
                    in
                    if headText name model /= Just text then
                        ( name, text ) :: acc

                    else
                        acc
                )
                []
                model.saved
    in
    -- A generated module (`generatedModules`) goes with the changes it was made from, and
    -- is never one by itself: a build that wrote it as it was keeps it in `saved` too.
    -- A build's own migration from other Model types is never committed.
    if List.all (\( name, _ ) -> List.member name generatedModules) changes then
        []

    else
        List.filter (\( name, _ ) -> not (isLocalMigrationModule name)) changes


{-| Saves the text box's text, with its imports and exposing list written again
(Code.Imports) and formatted (Formatter) when it parses, and shows that text in the box
(one change to undo). An import that would make modules import each other in a circle is
left out, and said by the cursor.
-}
saveShown : CodeEditor.Style -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
saveShown boxStyle uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        organized : Code.Imports.Organized
        organized =
            organizeImports (CodeEditor.text editor) model

        formatted : String
        formatted =
            Formatter.format organized.text |> Maybe.withDefault (Formatter.flat organized.text)

        withMessage : Model
        withMessage =
            case ( model.module_, organized.circles ) of
                ( Just name, circle :: _ ) ->
                    { model
                        | actions =
                            Just
                                { module_ = name
                                , declaration = ""
                                , unannotated = False
                                , step =
                                    Code.Types.ActionMessage
                                        False
                                        ("Not imported, as modules would import each other in a circle: "
                                            ++ String.join " → " circle
                                            ++ "."
                                        )
                                }
                    }

                _ ->
                    model
    in
    ( saveText formatted withMessage
    , Ui.insertElement
        (UiId.Code Code.Types.Input)
        (Ui.CodeEditorState (CodeEditor.replaceAll boxStyle formatted editor |> CodeEditor.markSaved))
        uiState
    )


{-| Keeps `text`, formatted (Formatter) when it parses, as the module's new text, or
forgets the change if it is the text Elm OS was built from. Not while running a build made
here: its modules are the edits, and the saved ones are still changes to commit (the commit
goes on top of the commit it was made from).
-}
save : String -> Model -> Model
save text model =
    let
        organized : String
        organized =
            (organizeImports text model).text
    in
    saveText (Formatter.format organized |> Maybe.withDefault (Formatter.flat organized)) model


{-| The modules of the packages Elm OS uses (Generated/PackageInterfaces.elm).
-}
packageModules : Set String
packageModules =
    Set.fromList (List.map Tuple.first Generated.PackageInterfaces.interfaces)


{-| What a package's module exposes: its values, types, aliases and the constructors of the
types exposed with them (from the interfaces the type check uses). Nothing for a module that
isn't a package's.
-}
packageNames : String -> Maybe (List String)
packageNames module_ =
    TypeCheck.Packages.interfaces
        |> Dict.get module_
        |> Maybe.map
            (\(Compiler.IR.Canonical.Interface.Interface data) ->
                Dict.keys data.values
                    ++ List.concatMap
                        (\( name, union ) ->
                            case union of
                                Compiler.IR.Canonical.Interface.OpenUnion (Compiler.IR.Canonical.Union union_) ->
                                    name :: List.map (\(Compiler.IR.Canonical.Ctor ctor) -> ctor.name) union_.alts

                                Compiler.IR.Canonical.Interface.ClosedUnion _ ->
                                    [ name ]

                                Compiler.IR.Canonical.Interface.PrivateUnion _ ->
                                    []
                        )
                        (Dict.toList data.unions)
                    ++ List.filterMap
                        (\( name, alias_ ) ->
                            case alias_ of
                                Compiler.IR.Canonical.Interface.PublicAlias _ ->
                                    Just name

                                Compiler.IR.Canonical.Interface.PrivateAlias _ ->
                                    Nothing
                        )
                        (Dict.toList data.aliases)
            )


{-| The open module's text with its imports and exposing list written again (Code.Imports).
-}
organizeImports : String -> Model -> Code.Imports.Organized
organizeImports text model =
    case model.module_ of
        Just name ->
            Code.Imports.organize
                { importsOf =
                    \other ->
                        if other == name then
                            Code.Index.imports text |> List.map .module_

                        else
                            moduleText other model
                                |> Maybe.map (\otherText -> Code.Index.imports otherText |> List.map .module_)
                                |> Maybe.withDefault []
                , isModule =
                    \module_ ->
                        Set.member module_ packageModules
                            || isWrittenForBuild module_
                            || moduleText module_ model
                            /= Nothing
                }
                name
                text

        Nothing ->
            { text = text, circles = [] }


saveText : String -> Model -> Model
saveText text model =
    case model.module_ of
        Just name ->
            saveModule name text model

        Nothing ->
            model


{-| Keeps `text` as the module's, or forgets the change if it is the head commit's text.
-}
saveModule : String -> String -> Model -> Model
saveModule name text model =
    if headText name model == Just text then
        { model
            | saved = SeqDict.remove name model.saved
            , removed = List.filter (\other -> other /= name) model.removed
        }

    else
        { model
            | saved = SeqDict.insert name (Code.Module.fromText text) model.saved
            , removed = List.filter (\other -> other /= name) model.removed
        }


{-| What the Code app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- The key was the app's own: it doesn't go to the text box.
      KeyUsed
    | -- The elements' state (the text boxes' text, the focus...) is now this, and the
      -- host effects to do.
      Changed (Ui.Model UiId) (List Effect)
    | -- The recent calls of the running program's function with this name, such as "Paint.onClick".
      FindCalls String


{-| The elements' state as the Ui module has it, for the functions that change it. Main keeps its own
`mouseStill`, and its focus if that is elsewhere (Main.changeUiState).
-}
uiModel : App.Event Code.Types.UiId -> Ui.Model UiId
uiModel event =
    { focus = Maybe.map UiId.Code event.focus, uiState = event.uiState, mouseStill = Ui.init.mouseStill }


{-| The window opened: keys go to the text box, if a module is shown.
-}
onAppOpen : App.Event Code.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen event model =
    if model.showOptions then
        ( model, Changed (Ui.setFocus (Just (UiId.Code Code.Types.TokenInput)) (uiModel event)) [] )

    else
        case model.module_ of
            Just _ ->
                ( model, Changed (Ui.setFocus (Just (UiId.Code Code.Types.Input)) (uiModel event)) [] )

            Nothing ->
                ( model, NoOutMsg )


onAppClose : App.Event Code.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| A click on one of the app's elements. Takes the pictures Paint and the Vector editor
saved, and the type check.
-}
onClick :
    List Drawing.Saved
    -> TypeCheck.TypeCheckCache
    -> App.Event Code.Types.UiId
    -> Code.Types.UiId
    -> Model
    -> ( Model, OutMsg )
onClick pictures typeCheck event id model =
    let
        askedFor : Maybe String
        askedFor =
            case id of
                Code.Types.ActionButton index ->
                    callsAskedFor (Just index) event model

                _ ->
                    Nothing

        ( code, uiState, effects ) =
            click pictures id (style event.size model) typeCheck (uiModel event) model
    in
    case askedFor of
        Just function ->
            ( closeActions model, FindCalls function )

        Nothing ->
            ( code, Changed uiState effects )


{-| A key for one of the app's boxes, before the box itself gets it (with `NoOutMsg`).
Takes the type check.
-}
onKey : TypeCheck.TypeCheckCache -> App.Event Code.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey typeCheck event press model =
    let
        boxStyle : CodeEditor.Style
        boxStyle =
            style event.size model

        focused : Code.Types.UiId -> Bool
        focused id =
            event.focus == Just id

        -- A key the box's own handling (the menu's, the search's...) used, or else nothing.
        handled : Maybe ( Model, Ui.Model UiId ) -> ( Model, OutMsg )
        handled maybe =
            case maybe of
                Just ( code, uiState ) ->
                    ( code, Changed uiState [] )

                Nothing ->
                    ( model, NoOutMsg )
    in
    if focused Code.Types.Input then
        case ( press.key == Keyboard.Enter, callsAskedFor Nothing event model ) of
            ( True, Just function ) ->
                ( closeActions model, FindCalls function )

            _ ->
                case
                    oneOf
                        (undoKey boxStyle event press.key model)
                        (\() -> actionsKey boxStyle typeCheck press.key (uiModel event) model)
                of
                    Just ( code, uiState ) ->
                        ( { code | suggesting = NoSuggestions }, Changed uiState [] )

                    Nothing ->
                        textBoxKey typeCheck boxStyle event press.key (closeActions model)

    else if focused Code.Types.MoveTargetInput then
        handled (moveTargetKey boxStyle press.key (uiModel event) model)

    else if focused Code.Types.ModuleSearchInput then
        handled (moduleSearchKey boxStyle press.key (uiModel event) model)

    else if focused Code.Types.RenameInput then
        handled (renameKey boxStyle press.key (uiModel event) model)

    else if focused Code.Types.MigrationTypeInput then
        handled (migrationTypeKey boxStyle press.key (uiModel event) model)

    else if focused Code.Types.NewAppInput && press.key == Keyboard.Enter then
        handled (Just (createApp boxStyle (uiModel event) model))

    else if model.showOptions && press.key == Keyboard.Escape then
        handled (Just ( { model | showOptions = False }, Ui.setFocus Nothing (uiModel event) ))

    else if focused Code.Types.TokenInput && press.key == Keyboard.Enter then
        handled (Just ( saveToken (uiModel event) model, uiModel event ))

    else if findShown model && (focused Code.Types.FindInput || focused Code.Types.ReplaceInput) then
        handled (findKeyDown boxStyle (focused Code.Types.FindInput) event.shift press.key model (uiModel event))

    else
        ( model, NoOutMsg )


{-| The function whose recent calls were asked for, if that is what the Alt+Enter menu's button `index`
does, or the one picked with the arrow keys for `Nothing`.
-}
callsAskedFor : Maybe Int -> App.Event Code.Types.UiId -> Model -> Maybe String
callsAskedFor index event model =
    case shownActions model of
        Just actions ->
            case actions.step of
                Code.Types.ChoosingAction selected ->
                    case
                        actionsFor (Ui.getCodeEditor (UiId.Code Code.Types.Input) (uiModel event)) actions
                            |> List.drop (Maybe.withDefault selected index)
                            |> List.head
                    of
                        Just FindRecentCalls ->
                            Just (actions.module_ ++ "." ++ actions.declaration)

                        _ ->
                            Nothing

                _ ->
                    Nothing

        Nothing ->
            Nothing


oneOf : Maybe a -> (() -> Maybe a) -> Maybe a
oneOf first second =
    case first of
        Just _ ->
            first

        Nothing ->
            second ()


{-| Ctrl+Z, and Ctrl+Y or Ctrl+Shift+Z, where the next step of the open module is a part of a change
to several modules (a rename or a move): undoes or redoes it in all of them.
-}
undoKey : CodeEditor.Style -> App.Event Code.Types.UiId -> Keyboard.Key -> Model -> Maybe ( Model, Ui.Model UiId )
undoKey boxStyle event key model =
    let
        uiState : Ui.Model UiId
        uiState =
            uiModel event

        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        shared : Bool -> Maybe Int -> Maybe ( Int, Code.Undo.Shared )
        shared undone maybeId =
            Maybe.andThen (\id -> SeqDict.get id model.shared |> Maybe.map (Tuple.pair id)) maybeId
                |> Maybe.andThen
                    (\( id, change ) ->
                        if change.undone == undone then
                            Just ( id, change )

                        else
                            Nothing
                    )
    in
    case ( event.ctrl, model.module_ ) of
        ( True, Just open ) ->
            if key == Keyboard.Character "z" then
                shared False (CodeEditor.sharedToUndo editor)
                    |> Maybe.map (\( id, change ) -> undoShared boxStyle open id change uiState model)

            else if key == Keyboard.Character "y" || key == Keyboard.Character "Z" then
                shared True (CodeEditor.sharedToRedo editor)
                    |> Maybe.map (\( id, change ) -> redoShared boxStyle open id change uiState model)

            else
                Nothing

        _ ->
            Nothing


{-| Undoes a change to several modules (Code.Undo). `open` is the module it is undone in.
-}
undoShared : CodeEditor.Style -> String -> Int -> Code.Undo.Shared -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
undoShared boxStyle open id shared uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        confirmed : Bool
        confirmed =
            model.confirmUndo == Just id && shownActions model /= Nothing

        change : String
        change =
            Code.Undo.describe shared.change
    in
    case
        Code.Undo.undo
            { losing = confirmed }
            id
            shared
            (allTexts open editor model)
            (\name -> editorIn open editor name model)
    of
        Code.Undo.Undone editors ->
            { model | shared = SeqDict.insert id { shared | undone = True } model.shared, confirmUndo = Nothing }
                |> withEditors boxStyle open editors uiState
                |> Tuple.mapFirst (say open True ("Undid " ++ change ++ hereAndIn open (SeqDict.keys editors)))

        Code.Undo.WouldLose names ->
            ( { model | confirmUndo = Just id }
                |> say open
                    False
                    ("Undoing "
                        ++ change
                        ++ " would lose what changed in the same place since, in "
                        ++ namesList names
                        ++ ". Ctrl+Z again undoes it anyway."
                    )
            , uiState
            )

        Code.Undo.Impossible problem ->
            ( say open False ("Undoing " ++ change ++ " didn't work. " ++ problem) model, uiState )


{-| Does an undone change to several modules again, on the code as it is now.
-}
redoShared : CodeEditor.Style -> String -> Int -> Code.Undo.Shared -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
redoShared boxStyle open id shared uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        change : String
        change =
            Code.Undo.describe shared.change
    in
    case changeTexts shared.change (allTexts open editor model) of
        Ok changed ->
            { model
                | shared =
                    SeqDict.insert
                        id
                        { shared | modules = List.map Tuple.first changed, undone = False }
                        model.shared
                , confirmUndo = Nothing
            }
                |> withEditors boxStyle open (changedEditors open editor id changed model) uiState
                |> Tuple.mapFirst (say open True ("Redid " ++ change ++ hereAndIn open (List.map Tuple.first changed)))

        Err problem ->
            ( say open False ("Redoing " ++ change ++ " didn't work. " ++ problem) model, uiState )


{-| Does a change to several modules: the texts that change.
-}
changeTexts : Code.Undo.Change -> List ( String, String ) -> Result String (List ( String, String ))
changeTexts change modules =
    case change of
        Code.Undo.Renamed { module_, from, to } ->
            Code.Tree.renameTexts { module_ = module_, name = from, newName = to } modules

        Code.Undo.Moved { name, from, to } ->
            Code.Move.move { from = from, name = name, to = to } modules


{-| Every module's text, the open one's as its text box has it.
-}
allTexts : String -> CodeEditor.Model -> Model -> List ( String, String )
allTexts open editor model =
    List.filterMap
        (\name ->
            if name == open then
                Just ( name, CodeEditor.text editor )

            else
                moduleText name model |> Maybe.map (Tuple.pair name)
        )
        (moduleNames model)


editorIn : String -> CodeEditor.Model -> String -> Model -> Maybe CodeEditor.Model
editorIn open editor name model =
    if name == open then
        Just editor

    else
        closedEditor name model


{-| The changed modules with their new texts, each a step of the change `id` to undo.
-}
changedEditors :
    String
    -> CodeEditor.Model
    -> Int
    -> List ( String, String )
    -> Model
    -> SeqDict String CodeEditor.Model
changedEditors open editor id changed model =
    List.map
        (\( name, text ) ->
            let
                before : CodeEditor.Model
                before =
                    -- A module the change makes has no text yet.
                    editorIn open editor name model |> Maybe.withDefault (CodeEditor.withText "")
            in
            ( name
            , if CodeEditor.sharedToRedo before == Just id && CodeEditor.text (CodeEditor.redo before) == text then
                CodeEditor.redo before

              else
                CodeEditor.replaceShared id text before
            )
        )
        changed
        |> SeqDict.fromList


{-| Saves the modules as these editors have them, and shows the open one's. One without text is a
module made by a change that is undone: it goes, and if it is the open one, so does its box.
-}
withEditors :
    CodeEditor.Style
    -> String
    -> SeqDict String CodeEditor.Model
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
withEditors boxStyle open editors uiState model =
    SeqDict.foldl
        (\name editor ( code, ui ) ->
            let
                text : String
                text =
                    CodeEditor.text editor
            in
            if text == "" then
                ( { code
                    | saved = SeqDict.remove name code.saved
                    , histories = SeqDict.remove name code.histories
                    , module_ =
                        if name == open then
                            Nothing

                        else
                            code.module_
                  }
                , ui
                )

            else if name == open then
                ( saveModule name text code
                , Ui.insertElement
                    (UiId.Code Code.Types.Input)
                    (Ui.CodeEditorState (CodeEditor.scrollToCursor boxStyle editor |> CodeEditor.markSaved))
                    ui
                )

            else
                ( saveModule
                    name
                    text
                    { code | histories = SeqDict.insert name (CodeEditor.history editor) code.histories }
                , ui
                )
        )
        ( model, uiState )
        editors


{-| A message by the cursor, until the next key or click.
-}
say : String -> Bool -> String -> Model -> Model
say open succeeded message model =
    { model
        | actions =
            Just
                { module_ = open
                , declaration = ""
                , unannotated = False
                , step = Code.Types.ActionMessage succeeded message
                }
    }


{-| ", here and in A and B." after what was done to these modules.
-}
hereAndIn : String -> List String -> String
hereAndIn open names =
    case List.filter (\name -> name /= open) names of
        [] ->
            "."

        others ->
            ", here and in " ++ namesList others ++ "."


{-| A key for the code (with the Alt+Enter menu closed): Ctrl+Up and Down pick a
suggestion while any show, Tab takes it, Escape hides them and Ctrl+Space asks for them,
Ctrl+S saves, Ctrl+F finds, Alt+Enter shows the menu, F2 goes to the next problem the type
check found (Shift+F2 to the one before), Alt+Shift+Left and Right go through the cursor's
history, and Alt+Shift+Up and Down move the line. The rest go to the text box.
-}
textBoxKey :
    TypeCheck.TypeCheckCache
    -> CodeEditor.Style
    -> App.Event Code.Types.UiId
    -> Keyboard.Key
    -> Model
    -> ( Model, OutMsg )
textBoxKey typeCheck boxStyle event key model =
    let
        moved : Maybe Model
        moved =
            if event.ctrl && key == Keyboard.ArrowUp then
                moveSuggestion -1 (uiModel event) model

            else if event.ctrl && key == Keyboard.ArrowDown then
                moveSuggestion 1 (uiModel event) model

            else
                Nothing

        changed : ( Model, Ui.Model UiId ) -> ( Model, OutMsg )
        changed ( code, uiState ) =
            ( code, Changed uiState [] )

        -- Any other key the app uses hides the suggestions.
        reset : Model
        reset =
            { model | suggesting = NoSuggestions }

        suggested : Maybe SuggestionList
        suggested =
            shownSuggestions True (Ui.getCodeEditor (UiId.Code Code.Types.Input) (uiModel event)) model
    in
    case moved of
        Just code ->
            ( code, KeyUsed )

        Nothing ->
            if key == Keyboard.Escape && suggested /= Nothing then
                ( reset, KeyUsed )

            else if event.ctrl && key == Keyboard.Spacebar then
                ( suggestionsTyped typeCheck (uiModel event) { model | suggesting = TypingCharacter }, KeyUsed )

            else if event.alt && key == Keyboard.Enter then
                ( openActions (uiModel event) reset, KeyUsed )

            else if key == Keyboard.Tab && not event.ctrl && not event.alt && not event.shift then
                case
                    Maybe.andThen
                        (\shown -> acceptSuggestion boxStyle shown.picked (uiModel event) model)
                        suggested
                of
                    Just uiState ->
                        ( reset, Changed uiState [] )

                    Nothing ->
                        ( reset, NoOutMsg )

            else if event.ctrl && key == Keyboard.Character "s" then
                changed (saveShown boxStyle (uiModel event) reset)

            else if event.ctrl && key == Keyboard.Character "f" then
                changed (openFind event.size (uiModel event) reset)

            else if event.alt && event.shift && key == Keyboard.ArrowLeft then
                -- Back to where the cursor was before it last jumped (and Right goes on again).
                changed (cursorBack boxStyle (uiModel event) reset)

            else if event.alt && event.shift && key == Keyboard.ArrowRight then
                changed (cursorForward boxStyle (uiModel event) reset)

            else if key == Keyboard.F2 then
                changed ( reset, goToProblem (not event.shift) boxStyle typeCheck reset (uiModel event) )

            else if event.alt && event.shift && (key == Keyboard.ArrowUp || key == Keyboard.ArrowDown) then
                changed
                    ( reset
                    , Ui.insertElement
                        (UiId.Code Code.Types.Input)
                        (Ui.CodeEditorState
                            (CodeEditor.moveLines
                                boxStyle
                                { up = key == Keyboard.ArrowUp }
                                (Ui.getCodeEditor (UiId.Code Code.Types.Input) (uiModel event))
                            )
                        )
                        (uiModel event)
                    )

            else
                ( { model | suggesting = suggestionsAfterKey event key model.suggesting }, NoOutMsg )


{-| What becomes of the autocomplete after a key that goes to the code: typing a character
asks for suggestions, deleting keeps them, and anything else (moving the cursor, say) hides
them.
-}
suggestionsAfterKey : App.Event Code.Types.UiId -> Keyboard.Key -> Suggestions -> Suggestions
suggestionsAfterKey event key suggesting =
    case key of
        Keyboard.Character _ ->
            if event.ctrl || event.alt then
                NoSuggestions

            else
                TypingCharacter

        Keyboard.Backspace ->
            suggesting

        Keyboard.Delete ->
            suggesting

        Keyboard.Spacebar ->
            NoSuggestions

        Keyboard.Enter ->
            NoSuggestions

        Keyboard.Escape ->
            NoSuggestions

        Keyboard.Tab ->
            NoSuggestions

        Keyboard.ArrowLeft ->
            NoSuggestions

        Keyboard.ArrowRight ->
            NoSuggestions

        Keyboard.ArrowUp ->
            NoSuggestions

        Keyboard.ArrowDown ->
            NoSuggestions

        Keyboard.Home ->
            NoSuggestions

        Keyboard.End ->
            NoSuggestions

        Keyboard.PageUp ->
            NoSuggestions

        Keyboard.PageDown ->
            NoSuggestions

        Keyboard.F2 ->
            NoSuggestions

        Keyboard.ScrollLock ->
            suggesting

        Keyboard.PrintScreen ->
            suggesting

        Keyboard.BrightnessDown ->
            suggesting

        Keyboard.BrightnessUp ->
            suggesting

        Keyboard.VolumeMute ->
            suggesting

        Keyboard.VolumeDown ->
            suggesting

        Keyboard.VolumeUp ->
            suggesting

        Keyboard.Windows ->
            suggesting

        Keyboard.Other ->
            suggesting


{-| There are no sliders to move.
-}
onSlide : App.Event Code.Types.UiId -> Code.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| The text in one of the app's boxes changed: the autocomplete's, the move's and the
module search's lists follow it, and the find bar goes to the first match. Takes the type
check.
-}
onTextInput :
    TypeCheck.TypeCheckCache
    -> App.Event Code.Types.UiId
    -> Code.Types.UiId
    -> String
    -> Model
    -> ( Model, OutMsg )
onTextInput typeCheck event id _ model =
    case id of
        Code.Types.Input ->
            ( suggestionsTyped typeCheck (uiModel event) model, NoOutMsg )

        Code.Types.MoveTargetInput ->
            ( moveTargetTyped model, NoOutMsg )

        Code.Types.ModuleSearchInput ->
            ( moduleSearchTyped model, NoOutMsg )

        Code.Types.FindInput ->
            ( model, Changed (findChanged (style event.size model) model.findOptions (uiModel event)) [] )

        Code.Types.NewAppInput ->
            ( { model | newApp = Maybe.map (\_ -> { problem = Nothing }) model.newApp }, NoOutMsg )

        _ ->
            ( model, NoOutMsg )


click :
    List Drawing.Saved
    -> Code.Types.UiId
    -> CodeEditor.Style
    -> TypeCheck.TypeCheckCache
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId, List Effect )
click pictures id boxStyle typeCheck uiState model =
    let
        -- A click anywhere but in the Alt+Enter menu closes it.
        inMenu : Bool
        inMenu =
            case id of
                Code.Types.ActionButton _ ->
                    True

                Code.Types.MoveTargetInput ->
                    True

                Code.Types.MoveTargetButton _ ->
                    True

                Code.Types.RenameInput ->
                    True

                Code.Types.MigrationTypeInput ->
                    True

                _ ->
                    False

        -- A click anywhere but in the list of modules (or its button) closes it, where it
        -- is over the code.
        inModules : Bool
        inModules =
            case id of
                Code.Types.ModulesButton ->
                    True

                Code.Types.ModulesPanel ->
                    True

                Code.Types.ModulesViewport ->
                    True

                Code.Types.ModuleSearchInput ->
                    True

                _ ->
                    False

        -- A click anywhere but on a suggestion hides them.
        suggestionsHidden : Model
        suggestionsHidden =
            case id of
                Code.Types.SuggestionButton _ ->
                    model

                _ ->
                    { model | suggesting = NoSuggestions }

        menuClosed : Model
        menuClosed =
            if inMenu then
                suggestionsHidden

            else
                { suggestionsHidden | actions = Nothing }
    in
    onClickHelp pictures
        id
        boxStyle
        typeCheck
        uiState
        (if inModules then
            menuClosed

         else
            { menuClosed | showModules = False, moduleSearch = Nothing }
        )


onClickHelp :
    List Drawing.Saved
    -> Code.Types.UiId
    -> CodeEditor.Style
    -> TypeCheck.TypeCheckCache
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId, List Effect )
onClickHelp pictures id boxStyle typeCheck uiState model =
    case id of
        Code.Types.AroundText ->
            -- A click around the text still types into it.
            if model.module_ == Nothing || not (codeShown model) then
                ( model, uiState, [] )

            else
                ( model, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState, [] )

        Code.Types.Input ->
            ( model, uiState, [] )

        Code.Types.SuggestionButton index ->
            ( { model | suggesting = NoSuggestions }
            , Ui.setFocus
                (Just (UiId.Code Code.Types.Input))
                (acceptSuggestion boxStyle index uiState model |> Maybe.withDefault uiState)
            , []
            )

        Code.Types.ModulesViewport ->
            ( model, uiState, [] )

        Code.Types.ModulesPanel ->
            ( model, uiState, [] )

        Code.Types.ModulesButton ->
            if modulesShown model then
                ( { model | showModules = False, moduleSearch = Nothing }, uiState, [] )

            else
                ( { model | showModules = True }
                , case model.module_ of
                    Just name ->
                        showInModulesList boxStyle name model uiState

                    Nothing ->
                        uiState
                , []
                )

        Code.Types.ModuleSearchInput ->
            ( model, Ui.setFocus (Just (UiId.Code Code.Types.ModuleSearchInput)) uiState, [] )

        Code.Types.ModuleButton name ->
            openModule
                boxStyle
                name
                (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
                uiState
                { model | moduleSearch = Nothing }

        Code.Types.SaveButton ->
            let
                ( saved, newUiState ) =
                    saveShown boxStyle uiState model
            in
            ( saved, newUiState, [] )

        Code.Types.FixButton ->
            case model.module_ |> Maybe.andThen (\name -> TypeCheck.latest name typeCheck) of
                Just checked ->
                    let
                        editor : CodeEditor.Model
                        editor =
                            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
                    in
                    ( model
                    , case fixedText editor checked of
                        Just text ->
                            uiState
                                |> Ui.insertElement
                                    (UiId.Code Code.Types.Input)
                                    (Ui.CodeEditorState (CodeEditor.replaceAll boxStyle text editor))
                                |> Ui.setFocus (Just (UiId.Code Code.Types.Input))

                        Nothing ->
                            uiState
                    , []
                    )

                Nothing ->
                    ( model, uiState, [] )

        Code.Types.RevertButton ->
            case model.module_ of
                Just name ->
                    case headText name model of
                        Just text ->
                            -- As one change to the text box, so Ctrl+Z brings the edits back.
                            ( saveModule name text model
                            , uiState
                                |> Ui.insertElement
                                    (UiId.Code Code.Types.Input)
                                    (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
                                        |> CodeEditor.replaceAll boxStyle text
                                        |> CodeEditor.markSaved
                                        |> Ui.CodeEditorState
                                    )
                                |> Ui.setFocus (Just (UiId.Code Code.Types.Input))
                            , []
                            )

                        Nothing ->
                            -- A module made here: there is nothing to go back to.
                            ( { model
                                | saved = SeqDict.remove name model.saved
                                , module_ = Nothing
                                , usages = Nothing
                                , back = List.filter (\place -> place.module_ /= name) model.back
                                , forward = List.filter (\place -> place.module_ /= name) model.forward
                              }
                            , Ui.setFocus Nothing uiState
                            , []
                            )

                Nothing ->
                    ( model, uiState, [] )

        Code.Types.BuildButton ->
            -- What's in the text box is built, saved first if it was edited (a box with
            -- no edits of its own may hold older text than the module, and saving it would
            -- put that back). While a build is going the host refuses another.
            let
                ( saved, savedUiState ) =
                    if
                        model.module_
                            == Nothing
                            || CodeEditor.isSaved (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
                    then
                        ( model, uiState )

                    else
                        saveShown boxStyle uiState model
            in
            if List.any Code.Merge.hasConflictMarkers (SeqDict.values (modulesToCommit saved)) then
                ( { saved | build = Just (Code.Types.BuildFailed "Starting" conflictsLeft), showErrors = True }
                , savedUiState
                , []
                )

            else if differsFromRunning saved then
                let
                    tree : String
                    tree =
                        treeId saved
                in
                ( { saved
                    | build = Just (Code.Types.BuildRunning checkingRules)
                    , showErrors = False
                    , asked = tree :: List.take 4 saved.asked
                    , nextId = saved.nextId + 1
                  }
                , savedUiState
                , -- `startCheckedBuild` starts it once every module is checked.
                  []
                )

            else
                -- Every module is as the running build was made from: building would
                -- make the same program again and switch to it, for nothing.
                ( { saved | build = Nothing, showErrors = False }, savedUiState, [] )

        Code.Types.DeployedButton ->
            ( { model | build = Just (Code.Types.BuildRunning goingBack), showErrors = False }
            , uiState
            , [ Effect.FollowDeployed ]
            )

        Code.Types.ErrorsCloseButton ->
            ( { model | showErrors = False, showOptions = False }, uiState, [] )

        Code.Types.ErrorsViewport ->
            ( model, uiState, [] )

        Code.Types.CommitButton ->
            let
                ( saved, savedUiState ) =
                    if
                        model.module_
                            == Nothing
                            || CodeEditor.isSaved (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
                    then
                        ( model, uiState )

                    else
                        saveShown boxStyle uiState model
            in
            ( { saved | committing = True, showErrors = False, showOptions = False, newApp = Nothing }
            , Ui.setFocus (Just (UiId.Code Code.Types.MessageInput)) savedUiState
            , []
            )

        Code.Types.CommitCloseButton ->
            ( { model | committing = False }, Ui.setFocus Nothing uiState, [] )

        Code.Types.CommitViewport ->
            ( model, uiState, [] )

        Code.Types.SetTokenButton ->
            openOptions uiState model

        Code.Types.OptionsButton ->
            openOptions uiState model

        Code.Types.OptionsCloseButton ->
            ( { model | showOptions = False }, Ui.setFocus Nothing uiState, [] )

        Code.Types.OptionsViewport ->
            ( model, uiState, [] )

        Code.Types.TokenInput ->
            ( model, Ui.setFocus (Just (UiId.Code Code.Types.TokenInput)) uiState, [] )

        Code.Types.SaveTokenButton ->
            ( saveToken uiState model, Ui.setFocus (Just (UiId.Code Code.Types.TokenInput)) uiState, [] )

        Code.Types.MessageInput ->
            ( model, Ui.setFocus (Just (UiId.Code Code.Types.MessageInput)) uiState, [] )

        Code.Types.PushButton ->
            push pictures uiState model

        Code.Types.FindInput ->
            ( model, Ui.setFocus (Just (UiId.Code Code.Types.FindInput)) uiState, [] )

        Code.Types.ReplaceInput ->
            ( model, Ui.setFocus (Just (UiId.Code Code.Types.ReplaceInput)) uiState, [] )

        Code.Types.MatchCaseCheckbox ->
            let
                options : CodeEditor.Document.SearchOptions
                options =
                    model.findOptions
            in
            setFindOptions boxStyle { options | matchCase = not options.matchCase } uiState model

        Code.Types.WholeWordCheckbox ->
            let
                options : CodeEditor.Document.SearchOptions
                options =
                    model.findOptions
            in
            setFindOptions boxStyle { options | wholeWord = not options.wholeWord } uiState model

        Code.Types.FindPreviousButton ->
            ( model, find boxStyle model.findOptions False uiState, [] )

        Code.Types.FindNextButton ->
            ( model, find boxStyle model.findOptions True uiState, [] )

        Code.Types.ReplaceButton ->
            ( model, replace boxStyle model.findOptions uiState, [] )

        Code.Types.ReplaceAllButton ->
            ( model, replaceAll boxStyle model.findOptions uiState, [] )

        Code.Types.FindCloseButton ->
            ( closeFind model, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState, [] )

        Code.Types.UsagesViewport ->
            ( model, uiState, [] )

        Code.Types.UsageButton index ->
            case
                model.usages
                    |> Maybe.andThen
                        (\list -> List.drop index (Tuple.first (shownUsages typeCheck list)).found |> List.head)
            of
                Just usage ->
                    let
                        ( model2, uiState2 ) =
                            jump
                                boxStyle
                                { module_ = usage.module_, position = usage.position, line = usage.line }
                                uiState
                                model
                    in
                    ( model2, uiState2, [] )

                Nothing ->
                    ( model, uiState, [] )

        Code.Types.UsagesCloseButton ->
            ( { model | usages = Nothing }, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState, [] )

        Code.Types.ProblemsViewport ->
            ( model, uiState, [] )

        Code.Types.NextProblem ->
            ( model, goToProblem True boxStyle typeCheck model uiState, [] )

        Code.Types.ActionButton index ->
            let
                ( next, nextUi ) =
                    doAction boxStyle typeCheck index uiState model
            in
            ( next, nextUi, [] )

        Code.Types.MoveTargetInput ->
            ( model, uiState, [] )

        Code.Types.RenameInput ->
            ( model, uiState, [] )

        Code.Types.MigrationTypeInput ->
            ( model, uiState, [] )

        Code.Types.MoveTargetButton target ->
            let
                ( next, nextUi ) =
                    runMove boxStyle target uiState model
            in
            ( next, nextUi, [] )

        Code.Types.NewAppButton ->
            ( { model
                | newApp = Just { problem = Nothing }
                , committing = False
                , showOptions = False
                , showErrors = False
              }
            , Ui.setFocus (Just (UiId.Code Code.Types.NewAppInput)) uiState
            , []
            )

        Code.Types.NewAppViewport ->
            ( model, uiState, [] )

        Code.Types.NewAppInput ->
            ( model, uiState, [] )

        Code.Types.NewAppCreateButton ->
            let
                ( next, nextUi ) =
                    createApp boxStyle uiState model
            in
            ( next, nextUi, [] )

        Code.Types.NewAppCloseButton ->
            ( { model | newApp = Nothing }, Ui.setFocus Nothing uiState, [] )



-- NEW APPS


{-| Makes a new app (Code.NewApp) with the name typed in NewAppInput: its modules, Main and
UiId go among the saved ones, and its own module shows in the text box. What was being
edited is saved first, as it may be one of those.
-}
createApp : CodeEditor.Style -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
createApp boxStyle uiState model =
    let
        ( saved, savedUiState ) =
            if
                model.module_
                    == Nothing
                    || CodeEditor.isSaved (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
            then
                ( model, uiState )

            else
                saveShown boxStyle uiState model

        textOf : String -> String
        textOf name =
            Maybe.withDefault "" (moduleText name saved)
    in
    case
        Code.NewApp.create
            { main = textOf "Main"
            , uiId = textOf "UiId"
            , moduleNames = moduleNames saved ++ Set.toList packageModules
            , changedHere = SeqDict.keys saved.saved
            }
            (inputText Code.Types.NewAppInput uiState)
    of
        Ok app ->
            let
                ( opened, openedUiState, _ ) =
                    openModule
                        boxStyle
                        app.module_
                        (Ui.getCodeEditor (UiId.Code Code.Types.Input) savedUiState)
                        (Ui.insertElement
                            (UiId.Code Code.Types.NewAppInput)
                            (Ui.TextInputState TextInput.init)
                            savedUiState
                        )
                        (List.foldl (\( name, text ) acc -> saveModule name text acc) saved app.modules)
            in
            ( { opened
                | actions =
                    Just
                        { module_ = app.module_
                        , declaration = ""
                        , unannotated = False
                        , step =
                            Code.Types.ActionMessage
                                True
                                ("Made the modules "
                                    ++ namesList
                                        (List.map Tuple.first app.modules
                                            |> List.filter (String.startsWith app.module_)
                                        )
                                    ++ ", and wired the app up in Main and UiId. Build and run to try it."
                                )
                        }
              }
            , openedUiState
            )

        Err problem ->
            ( { saved | newApp = Just { problem = Just problem } }, savedUiState )


{-| What shows instead of the code while making a new app.
-}
newAppView : Quantity Int Units.UiPixels -> Maybe String -> Ui.Element UiId
newAppView width problem =
    let
        line : Color -> String -> Ui.Element UiId
        line color text =
            Ui.customTextWrapped
                Sprite.Small
                (width |> Quantity.minus (Units.ui 16))
                [ { text = text, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing } ]
    in
    Ui.left width
        (Ui.el
            { pad = Ui.padXY 8 8, style = Ui.NoBorderOrFill }
            (Ui.column 8
                ([ line Color.dimTextColor "The app's name, such as Stop watch"
                 , Ui.textInput
                    { id = UiId.Code Code.Types.NewAppInput
                    , style =
                        { font = Sprite.Sans Sprite.Regular
                        , fontSize = Sprite.Small
                        , width = Units.ui 300
                        , masked = False
                        }
                    , isValid = problem == Nothing
                    }
                 , line
                    Color.dimTextColor
                    "It starts with a text box and a button, in a module of its own, wired up in Main and UiId."
                 , Ui.button { id = UiId.Code Code.Types.NewAppCreateButton, pad = Ui.padXY 6 3 } (Ui.text "Create")
                 ]
                    ++ (case problem of
                            Just text ->
                                [ line Color.errorColor text ]

                            Nothing ->
                                []
                       )
                )
            )
        )



-- FIND AND REPLACE


{-| Whether the find and replace bar shows: only over the code of a module.
-}
findShown : Model -> Bool
findShown model =
    model.finding && codeShown model && model.module_ /= Nothing


{-| Ctrl+F: shows the bar (or goes back to it), with what is selected in the code, if it is
one line, as what to find, all selected so that typing replaces it.
-}
openFind : Coord Units.UiPixels -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
openFind windowSize uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        selected : String
        selected =
            CodeEditor.selectedText editor

        needle : String
        needle =
            if selected /= "" && not (String.contains "\n" selected) then
                selected

            else
                inputText Code.Types.FindInput uiState

        -- The bar takes some of the code's lines, so the cursor may be hidden now.
        shown : CodeEditor.Style
        shown =
            style windowSize { model | finding = True }
    in
    ( { model | finding = True }
    , uiState
        |> Ui.insertElement
            (UiId.Code Code.Types.FindInput)
            (Ui.TextInputState
                { current =
                    { text = needle
                    , cursorPosition = String.length needle
                    , cursorSize = -(String.length needle)
                    }
                , undoHistory = []
                , redoHistory = []
                , lastClick = Nothing
                }
            )
        |> Ui.insertElement
            (UiId.Code Code.Types.Input)
            (Ui.CodeEditorState
                (CodeEditor.select
                    shown
                    (min editor.cursorPosition (editor.cursorPosition + editor.cursorSize))
                    (max editor.cursorPosition (editor.cursorPosition + editor.cursorSize))
                    (CodeEditor.search model.findOptions needle editor)
                )
            )
        |> Ui.setFocus (Just (UiId.Code Code.Types.FindInput))
    )


closeFind : Model -> Model
closeFind model =
    { model | finding = False }


{-| A key pressed in the find or replace box (`focus`), before the box gets it: Escape
closes the bar, Enter in the find box goes to the next match (Shift+Enter the previous) and
in the replace box replaces the current one. Nothing for the other keys.
-}
findKeyDown :
    CodeEditor.Style
    -> Bool
    -> Bool
    -> Keyboard.Key
    -> Model
    -> Ui.Model UiId
    -> Maybe ( Model, Ui.Model UiId )
findKeyDown boxStyle inFindBox shift key model uiState =
    case key of
        Keyboard.Escape ->
            Just ( closeFind model, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState )

        Keyboard.Enter ->
            if inFindBox then
                Just ( model, find boxStyle model.findOptions (not shift) uiState )

            else
                Just ( model, replace boxStyle model.findOptions uiState )

        _ ->
            Nothing


{-| The text box, searching for the find box's text.
-}
searched : CodeEditor.Document.SearchOptions -> Ui.Model UiId -> CodeEditor.Model
searched options uiState =
    CodeEditor.search options
        (inputText Code.Types.FindInput uiState)
        (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)


{-| After every event: the text box marks the find box's text while the bar shows, and
nothing while it doesn't.
-}
syncSearch : Model -> Ui.Model UiId -> Ui.Model UiId
syncSearch model uiState =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        needle : String
        needle =
            if findShown model then
                inputText Code.Types.FindInput uiState

            else
                ""

        synced : CodeEditor.Model
        synced =
            CodeEditor.search model.findOptions needle editor
    in
    if CodeEditor.sameSearch synced editor then
        uiState

    else
        Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState synced) uiState


{-| Finds the lines of the module in the box that differ from its last commit (the text
the head commit's text), for the scroll bar to mark.
Does nothing while the text and that text are the ones it last compared.
-}
syncChanges : Model -> Ui.Model UiId -> Ui.Model UiId
syncChanges model uiState =
    case model.module_ of
        Just name ->
            let
                -- The key names the text by the head commit: comparing the texts themselves
                -- for every event would cost more. (A head of no commit is told apart by its
                -- text's length.)
                baseline : String
                baseline =
                    Maybe.withDefault "" (headText name model)

                key : String
                key =
                    name
                        ++ ":"
                        ++ Git.CommitHash.toString model.head.commit
                        ++ ":"
                        ++ String.fromInt (String.length baseline)

                editor : CodeEditor.Model
                editor =
                    Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

                synced : CodeEditor.Model
                synced =
                    CodeEditor.syncChanges key baseline editor
            in
            if synced.changes == editor.changes then
                uiState

            else
                Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState synced) uiState

        Nothing ->
            uiState


{-| After every event while the app is open: the text box keeps the module's syntax tree,
which isn't saved with the Model, so that after a restart it is worked out once and not for
every frame (the suggestions ask for it).
-}
syncDeclarations : Model -> Ui.Model UiId -> Ui.Model UiId
syncDeclarations model uiState =
    case model.module_ of
        Just _ ->
            case CodeEditor.withDeclarations (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState) of
                Just editor ->
                    Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState editor) uiState

                Nothing ->
                    uiState

        Nothing ->
            uiState


{-| Selects the next (or previous) match after the selection, wrapping around.
-}
find : CodeEditor.Style -> CodeEditor.Document.SearchOptions -> Bool -> Ui.Model UiId -> Ui.Model UiId
find boxStyle options forward uiState =
    let
        editor : CodeEditor.Model
        editor =
            searched options uiState

        found : Maybe ( Int, Int )
        found =
            if forward then
                CodeEditor.nextMatch (max editor.cursorPosition (editor.cursorPosition + editor.cursorSize)) editor

            else
                CodeEditor.previousMatch (min editor.cursorPosition (editor.cursorPosition + editor.cursorSize)) editor
    in
    case found of
        Just ( start, end ) ->
            Ui.insertElement
                (UiId.Code Code.Types.Input)
                (Ui.CodeEditorState (CodeEditor.select boxStyle start end editor))
                uiState

        Nothing ->
            Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState editor) uiState


{-| After the find box's text changed: selects the first match from the start of the
selection, so the one already selected stays while it still matches.
-}
findChanged : CodeEditor.Style -> CodeEditor.Document.SearchOptions -> Ui.Model UiId -> Ui.Model UiId
findChanged boxStyle options uiState =
    let
        editor : CodeEditor.Model
        editor =
            searched options uiState
    in
    case CodeEditor.nextMatch (min editor.cursorPosition (editor.cursorPosition + editor.cursorSize)) editor of
        Just ( start, end ) ->
            Ui.insertElement
                (UiId.Code Code.Types.Input)
                (Ui.CodeEditorState (CodeEditor.select boxStyle start end editor))
                uiState

        Nothing ->
            Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState editor) uiState


{-| A find bar checkbox was pressed: the find box's text is compared as `options` say from
now on, and the focus goes back to the box.
-}
setFindOptions :
    CodeEditor.Style
    -> CodeEditor.Document.SearchOptions
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId, List Effect )
setFindOptions boxStyle options uiState model =
    ( { model | findOptions = options }
    , findChanged boxStyle options uiState |> Ui.setFocus (Just (UiId.Code Code.Types.FindInput))
    , []
    )


{-| Replaces the selected match with the replace box's text and selects the next one.
When what is selected isn't a match, it just goes to the next.
-}
replace : CodeEditor.Style -> CodeEditor.Document.SearchOptions -> Ui.Model UiId -> Ui.Model UiId
replace boxStyle options uiState =
    let
        editor : CodeEditor.Model
        editor =
            searched options uiState

        selection : ( Int, Int )
        selection =
            ( min editor.cursorPosition (editor.cursorPosition + editor.cursorSize)
            , max editor.cursorPosition (editor.cursorPosition + editor.cursorSize)
            )
    in
    if CodeEditor.matchNumber editor /= Nothing then
        Ui.insertElement
            (UiId.Code Code.Types.Input)
            (Ui.CodeEditorState
                (CodeEditor.replaceRanges boxStyle (inputText Code.Types.ReplaceInput uiState) [ selection ] editor)
            )
            uiState
            |> find boxStyle options True

    else
        find boxStyle options True uiState


replaceAll : CodeEditor.Style -> CodeEditor.Document.SearchOptions -> Ui.Model UiId -> Ui.Model UiId
replaceAll boxStyle options uiState =
    Ui.insertElement
        (UiId.Code Code.Types.Input)
        (Ui.CodeEditorState
            (CodeEditor.replaceMatches boxStyle (inputText Code.Types.ReplaceInput uiState) (searched options uiState))
        )
        uiState


{-| Starts committing and pushing the saved modules (`modulesToCommit`), with the saved
token, the message typed, and the files of the pictures in Assets.Drawings (`pictureFiles`).
-}
push : List Drawing.Saved -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId, List Effect )
push pictures uiState model =
    let
        git =
            model.git

        modules =
            modulesToCommit model

        message =
            String.trim (inputText Code.Types.MessageInput uiState)

        refuse why =
            ( { model | git = { git | status = Code.Types.GitFailed "Starting" why } }, uiState, [] )
    in
    if gitWorking model.git then
        ( model, uiState, [] )

    else if SeqDict.isEmpty modules && List.isEmpty model.removed then
        refuse
            (if List.isEmpty (unusedPictures model) then
                "No module has saved changes."

             else
                "Nothing to commit: a new picture goes in once code uses it."
            )

    else if List.any Code.Merge.hasConflictMarkers (SeqDict.values modules) then
        refuse conflictsLeft

    else
        case model.githubApiKey of
            Nothing ->
                refuse "Save a GitHub token in the options first."

            Just token ->
                if message == "" then
                    refuse "Type a commit message first."

                else
                    case
                        Code.GitHub.start
                            { token = token
                            , message = message
                            , base = model.head.commit
                            , branch = model.head.branch
                            , modules = modules
                            , removed = model.removed ++ removedPictures model
                            , files = pictureFiles pictures modules
                            }
                            model.git
                    of
                        Just ( git2, request ) ->
                            ( { model | git = git2 }, uiState, [ Effect.Http request ] )

                        Nothing ->
                            refuse noCommitToStartFrom


{-| The files for elm/assets/Drawings of the pictures in the Assets.Drawings a commit has (if it
has it): those saved in Paint and the Vector editor, found by their keys. A picture saved
elsewhere is in elm/assets already. Sending one that is there already changes nothing.
-}
pictureFiles : List Drawing.Saved -> SeqDict String String -> List ( String, LargeData Bytes )
pictureFiles pictures modules =
    case SeqDict.get drawingsModuleName modules of
        Just text ->
            Drawing.entriesOf text
                |> List.filterMap
                    (\entry ->
                        List.filter (\picture -> picture.key == entry.key) pictures
                            |> List.head
                            |> Maybe.map (\picture -> ( Drawing.assetPath entry, picture.file ))
                    )

        Nothing ->
            []


{-| The files of the pictures a commit would add to elm/assets, for the commit view.
-}
newPictures : Model -> List String
newPictures model =
    case SeqDict.get drawingsModuleName model.saved of
        Just _ ->
            let
                there : List Drawing.Entry
                there =
                    headDrawings model
            in
            committedDrawings model
                |> List.filter (\entry -> not (List.member entry there))
                |> List.map Drawing.assetPath

        Nothing ->
            []


{-| The pictures Assets.Drawings has in the Code app, and in its head commit.
-}
currentDrawings : Model -> List Drawing.Entry
currentDrawings model =
    Drawing.entriesOf (moduleText drawingsModuleName model |> Maybe.withDefault "")


headDrawings : Model -> List Drawing.Entry
headDrawings model =
    Drawing.entriesOf (headText drawingsModuleName model |> Maybe.withDefault "")


{-| The pictures a commit has in Assets.Drawings: those the head has already, and of the new
ones only those code uses. The rest stay saved here.
-}
committedDrawings : Model -> List Drawing.Entry
committedDrawings model =
    let
        there : List Drawing.Entry
        there =
            headDrawings model
    in
    List.filter
        (\entry -> List.any (\other -> other.function == entry.function) there || drawingUsed entry.function model)
        (currentDrawings model)


{-| The names of the pictures a commit leaves out, as code doesn't use them.
-}
unusedPictures : Model -> List String
unusedPictures model =
    let
        committedOnes : List Drawing.Entry
        committedOnes =
            committedDrawings model
    in
    currentDrawings model
        |> List.filter (\entry -> not (List.member entry committedOnes))
        |> List.map .function


{-| The files a commit takes out of elm/assets: those of pictures deleted since the head, or
saved again by the other editor.
-}
removedPictures : Model -> List String
removedPictures model =
    case SeqDict.get drawingsModuleName model.saved of
        Just _ ->
            let
                stay : List String
                stay =
                    List.map Drawing.assetPath (committedDrawings model)
            in
            headDrawings model
                |> List.map Drawing.assetPath
                |> List.filter (\path -> not (List.member path stay))

        Nothing ->
            []


{-| Whether some module has `Assets.Drawings.name`. A plain search, as the views ask: imports
have no aliases or exposed values (Rules.QualifiedImports), so every use is written so.
-}
drawingUsed : String -> Model -> Bool
drawingUsed name model =
    let
        written : String
        written =
            drawingsModuleName ++ "." ++ name

        uses : String -> Bool
        uses text =
            String.indexes written text
                |> List.any
                    (\index ->
                        String.slice (index + String.length written) (index + String.length written + 1) text
                            |> String.all (\char -> not (Char.isAlphaNum char || char == '_'))
                    )
    in
    List.any
        (\other ->
            shownModule other
                && (other /= drawingsModuleName)
                && (moduleText other model |> Maybe.map uses |> Maybe.withDefault False)
        )
        (moduleNames model)


drawingsModuleName : String
drawingsModuleName =
    "Assets.Drawings"


{-| Changes the module Assets.Drawings, as saved here or as built, to have the pictures `change`
says (Drawing.withSaved, Drawing.without): Paint and the Vector editor call this as they
save or delete one.
-}
changeDrawings : (List Drawing.Entry -> List Drawing.Entry) -> Model -> Model
changeDrawings change model =
    saveModule drawingsModuleName
        (Drawing.drawingsModule
            (change (Drawing.entriesOf (moduleText drawingsModuleName model |> Maybe.withDefault "")))
        )
        model


{-| Assets.Drawings with a function for each of the pictures saved in Paint and the Vector editor
that has none there, as after other code started here (a program start, `checkoutCommit`): a
picture that no commit has can be used in code all the same. One whose name the commit has keeps
the commit's. An old commit without the module is left as it is.
-}
withPictures : List Drawing.Entry -> Model -> Model
withPictures pictures model =
    case moduleText drawingsModuleName model of
        Just text ->
            let
                there : List Drawing.Entry
                there =
                    Drawing.entriesOf text
            in
            case
                List.filter
                    (\picture -> not (List.any (\entry -> entry.function == picture.function) there))
                    pictures
            of
                [] ->
                    model

                missing ->
                    changeDrawings (\entries -> List.foldl Drawing.withSaved entries missing) model

        Nothing ->
            model


{-| Whether Assets.Drawings only has more pictures than the head commit's: `withPictures` gives
that again on any commit.
-}
onlyAddsPictures : Model -> Bool
onlyAddsPictures model =
    let
        entriesIn : SeqDict String Code.Module.Module -> List Drawing.Entry
        entriesIn modules =
            SeqDict.get drawingsModuleName modules
                |> Maybe.map Code.Module.text
                |> Maybe.withDefault ""
                |> Drawing.entriesOf

        saved : List Drawing.Entry
        saved =
            entriesIn model.saved
    in
    List.all (\entry -> List.member entry saved) (entriesIn model.head.files)


{-| The saved modules a commit has: all but a build's own migration from other Model types
(`isLocalMigrationModule`), which is only for this computer's Model. Assets.Drawings has only
the pictures that go in (`committedDrawings`).
-}
modulesToCommit : Model -> SeqDict String String
modulesToCommit model =
    let
        modules : SeqDict String String
        modules =
            SeqDict.filter (\name _ -> not (isLocalMigrationModule name)) model.saved
                |> SeqDict.map (\_ module_ -> Code.Module.text module_)
    in
    case SeqDict.get drawingsModuleName modules of
        Just text ->
            let
                committedOnes : List Drawing.Entry
                committedOnes =
                    committedDrawings model
            in
            if List.length committedOnes == List.length (Drawing.entriesOf text) then
                modules

            else if List.sortBy .function committedOnes == List.sortBy .function (headDrawings model) then
                SeqDict.remove drawingsModuleName modules

            else
                SeqDict.insert drawingsModuleName (Drawing.drawingsModule committedOnes) modules

        Nothing ->
            modules


noCommitToStartFrom : String
noCommitToStartFrom =
    "This build of Elm OS was made from code with changes that weren't committed, so there's no commit on GitHub to put these on top of."


conflictsLeft : String
conflictsLeft =
    "Some modules still have conflicts from applying a stash (lines between <<<<<<< and >>>>>>>). Choose what to keep in each, and remove the markers, first."


{-| The modules a build made here changed from the commit it was made on (BuildInfo.base),
but the generated ones, which a build writes anyway. For the System info app.
-}
runningChangedModules : List String
runningChangedModules =
    List.map Tuple.first BuildInfo.base
        |> List.filter (\name -> not (List.member name generatedModules))


{-| The commit the running program is, for the Git app: Nothing when it was made here
from changes no commit has. Once those are committed here, it is that commit (the code is
the same).
-}
runningCommit : Model -> Maybe Git.CommitHash.CommitHash
runningCommit model =
    if List.isEmpty BuildInfo.base then
        Just (Git.CommitHash.fromString BuildInfo.commit)

    else if not (differsFromRunning model) && SeqDict.isEmpty (modulesToCommit model) && List.isEmpty model.removed then
        Just model.head.commit

    else
        Nothing


{-| The commit to wait for in the deployed builds: the head, once a commit made here holds
everything the running program (a build made here) was made from. Once the deployed branch
has it, CI has built what runs, and the host can follow the deployed builds again without
dropping any change.
-}
awaitedCommit : Model -> Maybe Git.CommitHash.CommitHash
awaitedCommit model =
    case model.git.status of
        Code.Types.GitPushed commit _ ->
            if
                not (List.isEmpty BuildInfo.base)
                    && commit
                    == model.head.commit
                    && runningCommit model
                    == Just commit
            then
                Just commit

            else
                Nothing

        Code.Types.GitIdle ->
            Nothing

        Code.Types.GitWorking _ ->
            Nothing

        Code.Types.GitFailed _ _ ->
            Nothing


{-| GitHub's answer to the request with this number (Code.GitHub.requestId). Once the commit
is pushed, its message is cleared from the message box (not one typed there meanwhile).
-}
httpResponse :
    Int
    -> Result String { status : Int, body : String }
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId, List Effect )
httpResponse n result uiState model =
    case Code.GitHub.respond n result model.git of
        Code.GitHub.Next git request ->
            ( { model | git = git }, uiState, [ Effect.Http request ] )

        Code.GitHub.Finished git ->
            case model.git.status of
                Code.Types.GitWorking work ->
                    case git.status of
                        Code.Types.GitPushed commit branch ->
                            ( committed work commit branch { model | git = git }
                            , if String.trim (inputText Code.Types.MessageInput uiState) == work.message then
                                Ui.updateElement (UiId.Code Code.Types.MessageInput) (\_ -> Nothing) uiState

                              else
                                uiState
                            , []
                            )

                        Code.Types.GitWorking _ ->
                            ( { model | git = git }, uiState, [] )

                        Code.Types.GitIdle ->
                            ( { model | git = git }, uiState, [] )

                        Code.Types.GitFailed _ _ ->
                            ( { model | git = git }, uiState, [] )

                Code.Types.GitIdle ->
                    ( { model | git = git }, uiState, [] )

                Code.Types.GitPushed _ _ ->
                    ( { model | git = git }, uiState, [] )

                Code.Types.GitFailed _ _ ->
                    ( { model | git = git }, uiState, [] )


{-| A commit made here was pushed: it is the head now, like after `git commit`, and the
changes it holds are no longer changes (those saved since it was started are).
-}
committed : Code.Types.GitWork -> Git.CommitHash.CommitHash -> String -> Model -> Model
committed work commit branch model =
    let
        files : SeqDict String Code.Module.Module
        files =
            SeqDict.union (Code.Module.fromTexts model.saved work.modules) model.head.files
                |> SeqDict.filter (\name _ -> not (List.member name work.removed))
    in
    { model
        | head = { commit = commit, branch = branch, files = files }
        , saved =
            SeqDict.filter
                (\name module_ ->
                    Maybe.map Code.Module.text (SeqDict.get name files) /= Just (Code.Module.text module_)
                )
                model.saved
        , removed = List.filter (\name -> SeqDict.member name files) model.removed
    }


gitWorking : Code.Types.Git -> Bool
gitWorking git =
    case git.status of
        Code.Types.GitWorking _ ->
            True

        Code.Types.GitIdle ->
            False

        Code.Types.GitPushed _ _ ->
            False

        Code.Types.GitFailed _ _ ->
            False


{-| What is typed in the options' box for the GitHub token.
-}
tokenText : Ui.Model UiId -> String
tokenText uiState =
    inputText Code.Types.TokenInput uiState


{-| What is in the token's box, against the token saved.
-}
type TokenBox
    = AsSaved
    | NewToken GithubApiKey
      -- Emptied, with a token saved.
    | Emptied
    | NotAToken


tokenBox : String -> Maybe GithubApiKey -> TokenBox
tokenBox typed saved =
    if String.trim typed == "" then
        if saved == Nothing then
            AsSaved

        else
            Emptied

    else
        case GithubApiKey.fromString typed of
            Just key ->
                if Just key == saved then
                    AsSaved

                else
                    NewToken key

            Nothing ->
                NotAToken


{-| "Save change" in the options, or Enter in the token's box.
-}
saveToken : Ui.Model UiId -> Model -> Model
saveToken uiState model =
    let
        withKey : Maybe GithubApiKey -> Model
        withKey key =
            let
                git : Code.Types.Git
                git =
                    model.git
            in
            { model
                | githubApiKey = key

                -- A push that failed may have been for the old token.
                , git =
                    case git.status of
                        Code.Types.GitFailed _ _ ->
                            { git | status = Code.Types.GitIdle }

                        Code.Types.GitIdle ->
                            git

                        Code.Types.GitWorking _ ->
                            git

                        Code.Types.GitPushed _ _ ->
                            git
            }
    in
    case tokenBox (tokenText uiState) model.githubApiKey of
        NewToken key ->
            withKey (Just key)

        Emptied ->
            withKey Nothing

        AsSaved ->
            model

        NotAToken ->
            model


{-| Shows the options, with the saved token in its box, selected so that pasting another
replaces it. With none saved, the box keeps what was typed in it.
-}
openOptions : Ui.Model UiId -> Model -> ( Model, Ui.Model UiId, List Effect )
openOptions uiState model =
    ( { model | showOptions = True, committing = False, newApp = Nothing, showErrors = False }
    , (case model.githubApiKey of
        Just key ->
            let
                text : String
                text =
                    GithubApiKey.toString key
            in
            Ui.insertElement
                (UiId.Code Code.Types.TokenInput)
                (Ui.TextInputState
                    (TextInput.withText text
                        |> TextInput.replaceState
                            (\state ->
                                { state | cursorPosition = String.length text, cursorSize = -(String.length text) }
                            )
                    )
                )
                uiState

        Nothing ->
            uiState
      )
        |> Ui.setFocus (Just (UiId.Code Code.Types.TokenInput))
    , []
    )


inputText : Code.Types.UiId -> Ui.Model UiId -> String
inputText id uiState =
    (Ui.getTextInput (UiId.Code id) uiState).current.text


{-| The running build's modules, as `buildModules` gives them: when the new build's Model
isn't of the same types, the host freezes these for the migration (Effect.Build).
-}
runningModules : List ( String, String )
runningModules =
    SourceCode.sourceCode
        |> SeqDict.toList
        |> List.map (\( name, text ) -> ( String.replace "." "/" name ++ ".elm", text ))


{-| Whether a module is one a build made on this computer with other Model types has, and
never committed: the migration (Evergreen.Migrate.Local) or the frozen copies of the types
it migrates between (Evergreen.Local, Evergreen.LocalNew), which the host writes again
for each build (host/init/src/build.rs).
-}
isLocalMigrationModule : String -> Bool
isLocalMigrationModule name =
    name == localMigration || isLocalCopy name


localMigration : String
localMigration =
    "Evergreen.Migrate.Local"


{-| The copies of the types the migration is between (Evergreen.Local and LocalNew, by path
under elm/src), as the host wrote them for the build asked for: they take the place of any
there were, so the migration is type checked against them.
-}
localTypes : List ( String, String ) -> Model -> Model
localTypes modules model =
    { model
        | saved =
            List.foldl
                (\( path, text ) ->
                    SeqDict.insert (String.replace "/" "." (String.dropRight 4 path)) (Code.Module.fromText text)
                )
                (SeqDict.filter (\name _ -> not (isLocalCopy name)) model.saved)
                modules
    }


{-| Whether a module is a frozen copy of an old version, or a migration between two (under
Evergreen), which are only there to be compiled: the Code app doesn't read or check them, or
offer them. Not those of a migration made on this computer (`isLocalMigrationModule`).
-}
isFrozen : String -> Bool
isFrozen name =
    String.startsWith "Evergreen." name && not (isLocalMigrationModule name)


isLocalCopy : String -> Bool
isLocalCopy name =
    String.startsWith "Evergreen.Local." name || String.startsWith "Evergreen.LocalNew." name


{-| The build stopped as its Model's types aren't the running build's, and it needs the
migration `text` (`path` under elm/src), filled in: it goes among the saved modules,
unless one is there already (being filled in), to open and build again.
-}
migrationNeeded : { path : String, text : String, changes : String } -> Model -> Model
migrationNeeded need model =
    let
        name =
            String.replace "/" "." (String.dropRight 4 need.path)
    in
    { model
        | saved =
            if SeqDict.member name model.saved then
                model.saved

            else
                SeqDict.insert name (Code.Module.fromText need.text) model.saved
        , build =
            Just
                (Code.Types.BuildFailed "Checking the Model's types"
                    ("The Model's types aren't the running build's ("
                        ++ need.changes
                        ++ "), so this build needs a migration from them: "
                        ++ name
                        ++ ", which is among the modules now. "
                        ++ (if String.contains "Unimplemented {-" need.text then
                                "Fill in each Unimplemented in it (or, where there's a guess after it, check that and delete the Unimplemented and its comment), then Build and run again."

                            else
                                "It has nothing left to fill in, so Build and run again to use it."
                           )
                        ++ "\n\nIt is never committed: going back to a commit later makes a migration again, the same way."
                    )
                )
        , showErrors = True
    }


{-| Every module, saved or the head's, as its path under elm/src and its text, and BuildInfo
for the build: the head commit and branch, which Build and run it is (`tree`), and the head's
text of each module it changes, so the new program knows its commit's code.
-}
buildModules : String -> Model -> List ( String, String )
buildModules tree model =
    ( "BuildInfo.elm", buildInfoModule tree model )
        :: List.filterMap
            (\name -> moduleText name model |> Maybe.map (\text -> ( String.replace "." "/" name ++ ".elm", text )))
            (buildModuleNames model)


{-| The id of the next Build and run, for BuildInfo.tree: how the program tells, once it
starts, that it is the one asked for here.
-}
treeId : Model -> String
treeId model =
    "tree-" ++ String.fromInt model.nextId ++ "-" ++ String.left 12 (Git.CommitHash.toString model.head.commit)


buildInfoModule : String -> Model -> String
buildInfoModule tree model =
    let
        changed : List String
        changed =
            (SeqDict.keys (modulesToCommit model) ++ model.removed)
                |> List.filter (\name -> moduleText name model /= headText name model)

        -- The generated modules too, as the build writes them again.
        base : List ( String, Maybe String )
        base =
            (if List.isEmpty changed then
                []

             else
                changed ++ List.filter (\name -> not (List.member name changed)) generatedModules
            )
                |> List.map (\name -> ( name, headText name model ))
    in
    String.join "\n"
        ([ "module BuildInfo exposing (base, branch, commit, tree)"
         , ""
         , "{-| Written by the Code app (Code.elm) for a Build and run. -}"
         , ""
         , ""
         , "commit : String"
         , "commit ="
         , "    " ++ elmString (Git.CommitHash.toString model.head.commit)
         , ""
         , ""
         , "branch : String"
         , "branch ="
         , "    " ++ elmString model.head.branch
         , ""
         , ""
         , "tree : String"
         , "tree ="
         , "    " ++ elmString tree
         , ""
         , ""
         , "base : List ( String, Maybe String )"
         , "base ="
         ]
            ++ (case base of
                    [] ->
                        [ "    []" ]

                    _ ->
                        List.indexedMap
                            (\i ( name, text ) ->
                                (if i == 0 then
                                    "    [ ( "

                                 else
                                    "    , ( "
                                )
                                    ++ elmString name
                                    ++ ", "
                                    ++ (case text of
                                            Just commitText ->
                                                "Just " ++ elmString commitText

                                            Nothing ->
                                                "Nothing"
                                       )
                                    ++ " )"
                            )
                            base
                            ++ [ "    ]" ]
               )
            ++ [ "" ]
        )


{-| `text` as an Elm string literal (a module's text has no other control characters).
-}
elmString : String -> String
elmString text =
    "\""
        ++ (text
                |> String.replace "\\" "\\\\"
                |> String.replace "\"" "\\\""
                |> String.replace "\n" "\\n"
                |> String.replace "\r" "\\r"
                |> String.replace "\t" "\\t"
           )
        ++ "\""


{-| For Main.testFacts (the QEMU tests): the module open, the modules saved with
changes, and how the last build went.
-}
testFact : Model -> Json.Encode.Value
testFact model =
    Json.Encode.object
        [ ( "module", Json.Encode.string (Maybe.withDefault "" model.module_) )
        , ( "edited", Json.Encode.list Json.Encode.string (SeqDict.keys model.saved) )
        , ( "build"
          , Json.Encode.string
                (case model.build of
                    Just (Code.Types.BuildRunning step) ->
                        "running " ++ step

                    Just (Code.Types.BuildFailed step _) ->
                        "failed " ++ step

                    Just (Code.Types.Built name) ->
                        "built " ++ name

                    Nothing ->
                        ""
                )
          )
        , ( "git"
          , Json.Encode.string
                (case model.git.status of
                    Code.Types.GitIdle ->
                        ""

                    Code.Types.GitWorking _ ->
                        "working"

                    Code.Types.GitPushed commit branch ->
                        "pushed " ++ Git.CommitHash.toString commit ++ " " ++ branch

                    Code.Types.GitFailed step why ->
                        "failed " ++ step ++ ": " ++ why
                )
          )
        ]


{-| The step the host names while going back to the deployed build, and if that fails
(host/init/src/update.rs).
-}
goingBack : String
goingBack =
    "Going back to the deployed build"


{-| `checkoutCommit` and `applyStashOn` say what they did where a build's errors show, as a
`BuildFailed` with one of these steps. No build failed, so only that text is shown (`isNote`).
-}
goingToCommit : String
goingToCommit =
    "Going to a commit"


applyingStash : String
applyingStash =
    "Applying a stash"


isNote : String -> Bool
isNote step =
    step == goingToCommit || step == applyingStash


{-| Makes the texts of the modules again, which aren't saved with the Model (Code.Module.restored).
-}
restored : Model -> Model
restored model =
    { model
        | head =
            { commit = model.head.commit
            , branch = model.head.branch
            , files = Code.Module.restored shippedTexts model.head.files
            }
        , saved = Code.Module.restored shippedTexts model.saved
        , stashes =
            List.map
                (\stash ->
                    { stash
                        | saved = Code.Module.restored shippedTexts stash.saved
                        , base = Code.Module.restored shippedTexts stash.base
                    }
                )
                model.stashes
    }


{-| What tells one program from another (Model.program): the host's name for a build on the
disk. The one installed (and the desktop runner's) has no name, so it goes by the commit it
was made from, and by how long its source is, for one made from changes no commit has.
(Going by the empty name alone, a new USB install looked like a restart, and commits went on
top of whatever the Code app was at before it.)
-}
programId : String -> String
programId build =
    if build == "" then
        "installed "
            ++ BuildInfo.commit
            ++ " "
            ++ String.fromInt (SeqDict.foldl (\_ text total -> total + String.length text) 0 SourceCode.sourceCode)

    else
        build


{-| A program has started, running `build` (About.Types.SystemInfo): what was said about
another build, or about going back to the deployed one, is over. (The Model outlives
builds, so without this the line under the code kept naming a build long gone.)

The modules don't change when it is the program that ran before (a restart) or a Build and
run asked for here. Any other program is other code (a USB install, an update, the deployed
build, an older build after a crash): the changes go in a stash on their commit, and the
modules are that program's exactly, like a checkout. What was said about the last commit is
over too.

-}
programStarted : String -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
programStarted build uiState model =
    let
        program : String
        program =
            programId build
    in
    if program == model.program then
        ( programStartedHelp build model, uiState )

    else if BuildInfo.tree /= "" && List.member BuildInfo.tree model.asked then
        ( programStartedHelp build (askedBuildStarted program build model), uiState )

    else
        let
            ( stashed, stashedUiState ) =
                stashChanges
                    ("Elm OS started other code ("
                        ++ (if build == "" then
                                "the one installed, " ++ shortCommit (Git.CommitHash.fromString BuildInfo.commit)

                            else
                                build
                           )
                        ++ ")"
                    )
                    uiState
                    model

            git : Code.Types.Git
            git =
                stashed.git
        in
        ( programStartedHelp build
            { stashed
                | head = runningHead (SeqDict.union model.saved model.head.files)
                , saved = Code.Module.fromTexts model.saved runningChanges
                , removed = List.filterMap (\( name, _ ) -> unlessRunning name) BuildInfo.base
                , program = program
                , asked = []
                , git =
                    if gitWorking git then
                        git

                    else
                        { git | status = Code.Types.GitIdle }
            }
        , stashedUiState
        )
            |> reloadOpen


{-| Reads some of the modules that are still text into trees (Code.Module.read), as many as fit in a
frame: after going to other code there can be hundreds. The frozen ones (`isFrozen`) stay text.
-}
readModules : Model -> Model
readModules model =
    if SeqDict.size (toRead model.saved) > 0 then
        { model | saved = readSome model.saved }

    else if SeqDict.size (toRead model.head.files) > 0 then
        { model | head = { commit = model.head.commit, branch = model.head.branch, files = readSome model.head.files } }

    else
        model


toRead : SeqDict String Code.Module.Module -> SeqDict String Code.Module.Module
toRead modules =
    SeqDict.filter (\name module_ -> not (Code.Module.isRead module_ || isFrozen name)) modules


readSome : SeqDict String Code.Module.Module -> SeqDict String Code.Module.Module
readSome modules =
    SeqDict.toList (toRead modules)
        |> List.foldl
            (\( name, module_ ) ( characters, acc ) ->
                if characters > charactersPerFrame then
                    ( characters, acc )

                else
                    ( characters + String.length (Code.Module.text module_)
                    , SeqDict.insert name (Code.Module.read module_) acc
                    )
            )
            ( 0, modules )
        |> Tuple.second


{-| Reading this much takes a few milliseconds.
-}
charactersPerFrame : Int
charactersPerFrame =
    20000


unlessRunning : String -> Maybe String
unlessRunning name =
    if SeqDict.member name runningSource then
        Nothing

    else
        Just name


{-| The changes a build made here has (BuildInfo.base) to its commit, as saved modules.
-}
runningChanges : SeqDict String String
runningChanges =
    List.foldl
        (\( name, _ ) saved ->
            case SeqDict.get name runningSource of
                Just text ->
                    if SeqDict.get name runningCommitTexts == Just text then
                        saved

                    else
                        SeqDict.insert name text saved

                Nothing ->
                    saved
        )
        SeqDict.empty
        BuildInfo.base


{-| A Build and run asked for here is running: the modules stay as they are (they may have
changed since it was asked for), but the generated ones are as it wrote them. Asks from
before it won't start any more. The migration it was made with, if any, has carried the
Model over and is done with.
-}
askedBuildStarted : String -> String -> Model -> Model
askedBuildStarted program build model =
    let
        withGenerated : Model
        withGenerated =
            List.foldl
                (\name acc ->
                    case SeqDict.get name runningSource of
                        Just text ->
                            saveModule name text acc

                        Nothing ->
                            acc
                )
                model
                generatedModules
    in
    { withGenerated
        | program = program
        , asked = takeUntil BuildInfo.tree model.asked
        , saved =
            if model.build == Just (Code.Types.Built build) then
                SeqDict.filter (\name _ -> not (isLocalMigrationModule name)) withGenerated.saved

            else
                withGenerated.saved
    }


{-| The list up to and with `item`.
-}
takeUntil : a -> List a -> List a
takeUntil item list =
    case list of
        first :: rest ->
            if first == item then
                [ first ]

            else
                first :: takeUntil item rest

        [] ->
            []


{-| Puts the changes (and those in the text box, if it has any) in a stash on the head
commit, like `git stash`, and leaves the modules as the head has them. The migration from
other Model types, which is only for one build, is dropped, and so are pictures no commit
has, which `withPictures` adds to any commit. With no changes, no stash is made.
-}
stashChanges : String -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
stashChanges reason uiState model =
    let
        withBox : Model
        withBox =
            if
                model.module_
                    == Nothing
                    || CodeEditor.isSaved (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
            then
                model

            else
                save (CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)) model

        saved : SeqDict String Code.Module.Module
        saved =
            SeqDict.filter
                (\name _ ->
                    not (isLocalMigrationModule name || (name == drawingsModuleName && onlyAddsPictures withBox))
                )
                withBox.saved

        onlyGenerated : Bool
        onlyGenerated =
            List.isEmpty withBox.removed && List.all (\name -> List.member name generatedModules) (SeqDict.keys saved)

        stash : Code.Types.Stash
        stash =
            { id = Code.StashId.fromInt withBox.nextId
            , commit = withBox.head.commit
            , branch = withBox.head.branch
            , saved = saved
            , removed = withBox.removed
            , baseKnown = True
            , base =
                SeqDict.keys saved
                    ++ withBox.removed
                    |> List.filterMap (\name -> SeqDict.get name withBox.head.files |> Maybe.map (Tuple.pair name))
                    |> SeqDict.fromList
            , reason = reason
            }
    in
    ( if onlyGenerated then
        { withBox | saved = SeqDict.empty, removed = [], histories = SeqDict.empty, shared = SeqDict.empty }

      else
        { withBox
            | saved = SeqDict.empty
            , removed = []
            , histories = SeqDict.empty
            , shared = SeqDict.empty
            , stashes = stash :: withBox.stashes
            , nextId = withBox.nextId + 1
        }
    , uiState
    )


{-| The text box shows the open module as it is now, losing anything it had that wasn't
saved (callers stash that first), or closes if the module is gone.
-}
reloadOpen : ( Model, Ui.Model UiId ) -> ( Model, Ui.Model UiId )
reloadOpen ( model, uiState ) =
    case model.module_ of
        Just name ->
            case moduleText name model of
                Just text ->
                    ( model
                    , Ui.insertElement
                        (UiId.Code Code.Types.Input)
                        (Ui.CodeEditorState (CodeEditor.withText text))
                        uiState
                    )

                Nothing ->
                    ( { model | module_ = Nothing }, uiState )

        Nothing ->
            ( model, uiState )


{-| The Git app's "Go to this commit" fetched commit `sha`'s modules (`files`, by path
under elm/src): like `git checkout`, the changes go in a stash on the commit they were
made on, and the modules are that commit's exactly, the open one too. Build and run makes
it; with other Model types than the running build's, the build first asks for a migration
from them, as for any edit (Effect.Build).
-}
checkoutCommit :
    Git.CommitHash.CommitHash
    -> SeqDict String String
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
checkoutCommit sha files uiState model =
    let
        byName : SeqDict String String
        byName =
            files
                |> SeqDict.toList
                |> List.map (\( path, text ) -> ( String.replace "/" "." (String.dropRight 4 path), text ))
                |> List.filter (\( name, _ ) -> not (isWrittenForBuild name || isLocalMigrationModule name))
                |> SeqDict.fromList

        ( stashed, stashedUiState ) =
            stashChanges ("Before going to " ++ String.left 7 (Git.CommitHash.toString sha)) uiState model
    in
    reloadOpen
        ( { stashed
            | head = { commit = sha, branch = model.head.branch, files = Code.Module.fromTexts model.head.files byName }
            , showErrors = True
            , build =
                Just
                    (Code.Types.BuildFailed goingToCommit
                        ("The Code app is at commit "
                            ++ String.left 7 (Git.CommitHash.toString sha)
                            ++ " now, exactly as it was committed."
                            ++ (if List.length stashed.stashes > List.length model.stashes then
                                    " Your changes are in a stash on "
                                        ++ shortCommit model.head.commit
                                        ++ ": the Git app shows it, to apply or delete."

                                else
                                    ""
                               )
                            ++ " Build and run makes it. If its Model's types aren't the running build's, the build first asks for a migration from them."
                        )
                    )
          }
        , stashedUiState
        )


shortCommit : Git.CommitHash.CommitHash -> String
shortCommit commit =
    if commit == Git.CommitHash.none then
        "code that wasn't committed"

    else
        String.left 7 (Git.CommitHash.toString commit)


{-| Applies the stash with this id to the modules, like `git stash pop`: what it changed is
merged with what changed since (Code.Merge). Where both changed the same lines, both are
written between conflict markers, to choose from; then the stash is kept, else it goes.
-}
applyStash : Code.StashId.StashId -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
applyStash id uiState model =
    case List.filter (\stash -> stash.id == id) model.stashes of
        stash :: _ ->
            let
                withBox : Model
                withBox =
                    if
                        model.module_
                            == Nothing
                            || CodeEditor.isSaved (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
                    then
                        model

                    else
                        save (CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)) model

                ( merged, conflicts ) =
                    List.foldl
                        (\name ( acc, count ) ->
                            let
                                result : { text : Maybe String, conflicts : Int }
                                result =
                                    mergeModule
                                        { base = SeqDict.get name stash.base |> Maybe.map Code.Module.text
                                        , ours = moduleText name acc
                                        , theirs = SeqDict.get name stash.saved |> Maybe.map Code.Module.text
                                        }
                            in
                            ( setModule name result.text acc, count + result.conflicts )
                        )
                        ( withBox, 0 )
                        (SeqDict.keys stash.saved ++ stash.removed)

                conflicted : List String
                conflicted =
                    SeqDict.keys stash.saved
                        |> List.filter
                            (\name -> Maybe.map Code.Merge.hasConflictMarkers (moduleText name merged) == Just True)
            in
            reloadOpen
                ( { merged
                    | stashes =
                        if conflicts == 0 then
                            List.filter (\other -> other.id /= id) model.stashes

                        else
                            model.stashes
                    , showErrors = conflicts > 0
                    , build =
                        if conflicts == 0 then
                            merged.build

                        else
                            Just
                                (Code.Types.BuildFailed applyingStash
                                    ("The stash clashed with changes made since in "
                                        ++ String.fromInt conflicts
                                        ++ (if conflicts == 1 then
                                                " place"

                                            else
                                                " places"
                                           )
                                        ++ ", in "
                                        ++ String.join ", " conflicted
                                        ++ ". Each has both versions, the code as it is now between <<<<<<< Updated upstream and =======, the stash's from there to >>>>>>> Stashed changes. Keep what you want and remove the markers. The stash stays in the Git app until you delete it."
                                    )
                                )
                  }
                , uiState
                )

        [] ->
            ( model, uiState )


{-| The commit whose text a stash from before stashes needs before it applies (its
`base`), if the stash with this id is one.
-}
stashBaseCommit : Code.StashId.StashId -> Model -> Maybe Git.CommitHash.CommitHash
stashBaseCommit id model =
    case List.filter (\stash -> stash.id == id) model.stashes of
        stash :: _ ->
            if stash.baseKnown || stash.commit == Git.CommitHash.none then
                Nothing

            else
                Just stash.commit

        [] ->
            Nothing


{-| Applies the stash with this id, with the text of its commit's modules (`files`, by
path under elm/src, as the Git app fetched them) as its base.
-}
applyStashOn : Code.StashId.StashId -> SeqDict String String -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
applyStashOn id files uiState model =
    let
        withBase : Code.Types.Stash -> Code.Types.Stash
        withBase stash =
            if stash.id == id then
                { stash
                    | base =
                        SeqDict.keys stash.saved
                            ++ stash.removed
                            |> List.filterMap
                                (\name ->
                                    SeqDict.get (String.replace "." "/" name ++ ".elm") files
                                        |> Maybe.map (\text -> ( name, Code.Module.fromText text ))
                                )
                            |> SeqDict.fromList
                    , baseKnown = True
                }

            else
                stash
    in
    applyStash id uiState { model | stashes = List.map withBase model.stashes }


{-| Deletes the stash with this id.
-}
dropStash : Code.StashId.StashId -> Model -> Model
dropStash id model =
    { model | stashes = List.filter (\stash -> stash.id /= id) model.stashes }


{-| A module's text after merging a stash's change into it: `Nothing` for no module.
-}
mergeModule :
    { base : Maybe String, ours : Maybe String, theirs : Maybe String }
    -> { text : Maybe String, conflicts : Int }
mergeModule texts =
    if texts.theirs == texts.ours || texts.theirs == texts.base then
        { text = texts.ours, conflicts = 0 }

    else if texts.ours == texts.base then
        { text = texts.theirs, conflicts = 0 }

    else
        case ( texts.ours, texts.theirs ) of
            ( Just ours, Just theirs ) ->
                let
                    base : String
                    base =
                        case texts.base of
                            Just text ->
                                text

                            Nothing ->
                                -- Made on both sides: only their lines in common are a base.
                                Git.Diff.lineOps (String.lines ours) (String.lines theirs)
                                    |> List.filterMap
                                        (\op ->
                                            case op of
                                                Git.Diff.Same line ->
                                                    Just line

                                                Git.Diff.Removed _ ->
                                                    Nothing

                                                Git.Diff.Added _ ->
                                                    Nothing

                                                Git.Diff.Skipped ->
                                                    Nothing
                                        )
                                    |> String.join "\n"

                    merged : Code.Merge.Merged
                    merged =
                        Code.Merge.merge joinImports { base = base, ours = ours, theirs = theirs }
                in
                { text = Just merged.text, conflicts = merged.conflicts }

            ( Nothing, Just theirs ) ->
                -- Removed since, changed in the stash.
                { text = Just (String.join "\n" [ Code.Merge.ours, "=======", theirs, Code.Merge.theirs ])
                , conflicts = 1
                }

            ( Just ours, Nothing ) ->
                -- Changed since, removed in the stash.
                { text = Just (String.join "\n" [ Code.Merge.ours, ours, "=======", Code.Merge.theirs ])
                , conflicts = 1
                }

            ( Nothing, Nothing ) ->
                { text = Nothing, conflicts = 0 }


{-| Where both sides changed the imports (which the Code app hides and writes itself), it
needs both sides' imports: there is no clash to show.
-}
joinImports : List String -> List String -> Maybe (List String)
joinImports ours theirs =
    let
        isImport : String -> Bool
        isImport line =
            String.startsWith "import " line || String.trim line == ""
    in
    if List.all isImport ours && List.all isImport theirs then
        Just (ours ++ List.filter (\line -> String.trim line /= "" && not (List.member line ours)) theirs)

    else
        Nothing


{-| Sets a module's text (`Nothing` removes it), as a change to the head's.
-}
setModule : String -> Maybe String -> Model -> Model
setModule name text model =
    case text of
        Just newText ->
            saveModule name newText model

        Nothing ->
            if SeqDict.member name model.head.files then
                { model
                    | saved = SeqDict.remove name model.saved
                    , removed = name :: List.filter (\other -> other /= name) model.removed
                }

            else
                { model | saved = SeqDict.remove name model.saved }


{-| The modules tools/wire writes on every build, from the others (`make` copies them
back into elm/src): editing one changes nothing, the build writes it again. A build made
here has them in its SourceCode as it wrote them, and they follow it.
-}
generatedModules : List String
generatedModules =
    [ "Generated.ModelTree" ]


{-| A module's text for the type check and the code rules. Generated.ModelTree is from before
the changes, and doesn't fit the Model's types once they change, so this stands in for it until
the build writes it again.
-}
checkedText : Model -> String -> Maybe String
checkedText model name =
    if name == "Generated.ModelTree" then
        Just
            "module Generated.ModelTree exposing (model)\n\nimport ModelTree\n\n\nmodel put value =\n    ModelTree.record [] ModelTree.noChild\n"

    else
        moduleText name model


programStartedHelp : String -> Model -> Model
programStartedHelp build model =
    case model.build of
        Just (Code.Types.Built name) ->
            if name == build then
                model

            else
                { model | build = Nothing }

        Just (Code.Types.BuildRunning step) ->
            if step == goingBack || (step == checkingRules && List.isEmpty model.asked) then
                { model | build = Nothing }

            else
                model

        Just (Code.Types.BuildFailed _ _) ->
            model

        Nothing ->
            model


buildRunning : Model -> Bool
buildRunning model =
    case model.build of
        Just (Code.Types.BuildRunning _) ->
            True

        Just (Code.Types.BuildFailed _ _) ->
            False

        Just (Code.Types.Built _) ->
            False

        Nothing ->
            False


{-| The step a build is at here, before the host gets it: every module is checked, with the code
rules (TypeCheck.buildFrame).
-}
checkingRules : String
checkingRules =
    "Checking the code rules"


{-| The build waiting for its modules to be checked: its `treeId`, and the modules. Not the
frozen ones, which are as they were, and nothing else imports.
-}
buildToCheck : Model -> Maybe { tree : String, modules : List String }
buildToCheck model =
    case ( model.build, model.asked ) of
        ( Just (Code.Types.BuildRunning step), tree :: _ ) ->
            if step == checkingRules then
                Just
                    { tree = tree
                    , modules =
                        List.filter
                            (\name -> not (String.startsWith "Evergreen." name || isWrittenForBuild name))
                            (buildModuleNames model)
                    }

            else
                Nothing

        _ ->
            Nothing


{-| The build waiting for its modules to be checked goes to the host once they are and have no
problems; with problems it fails, and they show. In `update`, on a frame (`Nothing`: there is
nothing to do): replaying the log it does nothing, as the checks aren't saved in it, so a
build whose start was lost in a restart is checked, and started, again.
-}
startCheckedBuild : TypeCheck.TypeCheckCache -> Model -> Maybe ( Model, List Effect )
startCheckedBuild typeCheck model =
    buildToCheck model
        |> Maybe.andThen
            (\{ tree, modules } ->
                TypeCheck.buildVerdict (checkedText model) tree modules typeCheck
                    |> Maybe.map
                        (\problems ->
                            case problems of
                                [] ->
                                    ( { model | build = Just (Code.Types.BuildRunning "Starting") }
                                    , [ Effect.Build { modules = buildModules tree model, running = runningModules } ]
                                    )

                                _ ->
                                    ( buildUpdate
                                        (Code.Types.BuildFailed
                                            checkingRules
                                            (String.join "\n\n\n" (List.map problemText problems))
                                        )
                                        model
                                    , []
                                    )
                        )
            )


problemText : ( String, TypeCheck.Problem ) -> String
problemText ( name, problem ) =
    "-- "
        ++ problem.title
        ++ " -- "
        ++ name
        ++ ", line "
        ++ String.fromInt problem.startLine
        ++ "\n\n"
        ++ problem.message


{-| The module's text with the code rules' errors fixed, if the last check is of the text as it
is, and found any it can fix.
-}
fixedText : CodeEditor.Model -> TypeCheck.Check -> Maybe String
fixedText editor checked =
    if checked.revision == editor.revision then
        case checked.rules of
            TypeCheck.Saved.RulesDone fixed ->
                fixed

            TypeCheck.Saved.RulesWaiting _ ->
                Nothing

    else
        Nothing


{-| What the host said about the build. Errors show at once.
-}
buildUpdate : Code.Types.BuildStatus -> Model -> Model
buildUpdate status model =
    case status of
        Code.Types.BuildFailed _ _ ->
            { model | build = Just status, showErrors = True }

        Code.Types.BuildRunning _ ->
            { model | build = Just status }

        Code.Types.Built _ ->
            { model | build = Just status }


{-| Shows the module in the text box (when it isn't already there). The module that was
open is saved first when `editor` has changes that aren't saved, so changing module never
loses a change. (Only then: a box with no changes of its own may not hold the module, such
as one emptied by a migration, and saving it would empty the module.)
-}
openModule :
    CodeEditor.Style
    -> String
    -> CodeEditor.Model
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId, List Effect )
openModule boxStyle name editor uiState model =
    if model.module_ == Just name then
        ( { model | showErrors = False, committing = False, showOptions = False, newApp = Nothing, showModules = False }
        , Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState
        , []
        )

    else
        let
            saved : Model
            saved =
                (if model.module_ == Nothing || CodeEditor.isSaved editor then
                    model

                 else
                    save (CodeEditor.text editor) model
                )
                    |> keepHistory editor

            ( opened, openedUiState, effects ) =
                load
                    name
                    uiState
                    { saved
                        | module_ = Just name
                        , committing = False
                        , showOptions = False
                        , newApp = Nothing
                        , showModules = False
                    }
        in
        ( opened
        , openedUiState
            |> toLastPlace boxStyle name model
            |> showInModulesList boxStyle name opened
        , effects
        )


{-| Keeps what there is to undo in the open module, for when it is opened again.
-}
keepHistory : CodeEditor.Model -> Model -> Model
keepHistory editor model =
    case model.module_ of
        Just name ->
            case moduleText name model of
                Just text ->
                    if List.isEmpty editor.undoHistory && List.isEmpty editor.redoHistory then
                        { model | histories = SeqDict.remove name model.histories }

                    else
                        { model
                            | histories =
                                SeqDict.insert
                                    name
                                    (CodeEditor.history (CodeEditor.replaceDifferences text editor))
                                    model.histories
                        }

                Nothing ->
                    model

        Nothing ->
            model


{-| A module's text as saved, with what there is to undo in it, if it hasn't been changed
otherwise since (by applying a stash, say).
-}
closedEditor : String -> Model -> Maybe CodeEditor.Model
closedEditor name model =
    moduleText name model
        |> Maybe.map
            (\text ->
                case SeqDict.get name model.histories of
                    Just history ->
                        if history.text == text then
                            CodeEditor.withHistory history

                        else
                            CodeEditor.withText text

                    Nothing ->
                        CodeEditor.withText text
            )


{-| Puts the cursor where it was when the module was last left, as far as the cursor's
history goes back.
-}
toLastPlace : CodeEditor.Style -> String -> Model -> Ui.Model UiId -> Ui.Model UiId
toLastPlace boxStyle name model uiState =
    case List.filter (\place -> place.module_ == name) (model.back ++ model.forward) of
        place :: _ ->
            let
                editor : CodeEditor.Model
                editor =
                    Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
            in
            Ui.insertElement
                (UiId.Code Code.Types.Input)
                (Ui.CodeEditorState (CodeEditor.selectCentered boxStyle place.position place.position editor))
                uiState

        [] ->
            uiState


{-| Scrolls the list of modules to have the module in view, if it isn't.
-}
showInModulesList : CodeEditor.Style -> String -> Model -> Ui.Model UiId -> Ui.Model UiId
showInModulesList boxStyle name model uiState =
    let
        top : Int
        top =
            modulesListRow name model * modulesListRowHeight

        height : Int
        -- The list is as tall as the window allows, whatever shows over and under the code.
        height =
            Coord.yRaw (CodeEditor.size boxStyle) + barsHeight boxStyle.width model

        above : Int
        above =
            round (negate (Quantity.unwrap (Ui.getViewport (UiId.Code Code.Types.ModulesViewport) uiState).target))
    in
    -- Two rows' room at the bottom, for the button under the list, which is taken off its
    -- height.
    if top >= above && top + 3 * modulesListRowHeight <= above + height then
        uiState

    else
        Ui.scrollViewportTo (UiId.Code Code.Types.ModulesViewport) (top - height // 2) uiState


{-| The segments of a line of text that fit in `width`, the last one cut short with an
ellipsis.
-}
fitSegments : Int -> List Sprite.Segment -> List Sprite.Segment
fitSegments width segments =
    case segments of
        first :: rest ->
            let
                firstWidth : Int
                firstWidth =
                    Coord.xRaw (Ui.size (Ui.customText Sprite.Small [ first ]))
            in
            if firstWidth <= width then
                first :: fitSegments (width - firstWidth) rest

            else
                [ { first | text = Sprite.ellipsis Sprite.Small first.font (Units.ui width) first.text } ]

        [] ->
            []


{-| Which row (from 0) of the list of modules (`modulesList`) a module is on.
-}
modulesListRow : String -> Model -> Int
modulesListRow name model =
    let
        count : ModuleTree -> Int
        count (ModuleTree tree) =
            SeqDict.foldl (\_ value rows -> rows + 1 + count value.children) 0 tree

        rowIn : ModuleTree -> List String -> Int
        rowIn (ModuleTree tree) parts =
            case parts of
                first :: rest ->
                    (SeqDict.toList tree
                        |> List.filter (\( key, _ ) -> key < first)
                        |> List.map (\( _, value ) -> 1 + count value.children)
                        |> List.sum
                    )
                        + (case ( rest, SeqDict.get first tree ) of
                            ( _ :: _, Just value ) ->
                                1 + rowIn value.children rest

                            _ ->
                                0
                          )

                [] ->
                    0
    in
    rowIn (moduleNameTree (List.filter shownModule (moduleNames model))) (String.split "." name)


{-| Whether the list of modules, or the search over them, shows over the code in a narrow
window: what the Modules checkbox says.
-}
modulesShown : Model -> Bool
modulesShown model =
    model.showModules || model.moduleSearch /= Nothing


{-| Whether the list of modules was asked to show over the code (in a narrow window).
-}
modulesListAsked : Model -> Bool
modulesListAsked model =
    model.showModules


{-| Shift was pressed (`time` in milliseconds): twice within a moment shows the search over
the modules, with the focus in its box.
-}
shiftPressed : Int -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
shiftPressed time uiState model =
    case model.lastShift of
        Just before ->
            if time - before <= doubleShiftMilliseconds && time >= before && not (typedRecently time model) then
                ( { model | lastShift = Nothing, moduleSearch = Just 0 }
                , uiState
                    |> Ui.insertElement
                        (UiId.Code Code.Types.ModuleSearchInput)
                        (Ui.TextInputState
                            { current = { text = "", cursorPosition = 0, cursorSize = 0 }
                            , undoHistory = []
                            , redoHistory = []
                            , lastClick = Nothing
                            }
                        )
                    |> Ui.scrollViewportTo (UiId.Code Code.Types.ModulesViewport) 0
                    |> Ui.setFocus (Just (UiId.Code Code.Types.ModuleSearchInput))
                )

            else
                ( { model | lastShift = Just time }, uiState )

        Nothing ->
            ( { model | lastShift = Just time }, uiState )


{-| A key other than Shift was pressed (`time` in milliseconds).
-}
keyTyped : Int -> Model -> Model
keyTyped time model =
    { model | lastKey = Just time }


{-| Whether a key other than Shift was pressed within the last half second, as when
typing capital letters: a double Shift then doesn't open the search.
-}
typedRecently : Int -> Model -> Bool
typedRecently time model =
    case model.lastKey of
        Just typed ->
            time - typed <= 500

        Nothing ->
            False


doubleShiftMilliseconds : Int
doubleShiftMilliseconds =
    400


{-| A key in the module search's box, before the box gets it: Up and Down pick a module
from the results, Enter opens it and Escape closes the search. Nothing for the others, which
type in the box.
-}
moduleSearchKey : CodeEditor.Style -> Keyboard.Key -> Ui.Model UiId -> Model -> Maybe ( Model, Ui.Model UiId )
moduleSearchKey boxStyle key uiState model =
    case model.moduleSearch of
        Just selected ->
            let
                results : List String
                results =
                    moduleSearchResults (inputText Code.Types.ModuleSearchInput uiState) (filesOf model)
            in
            case key of
                Keyboard.ArrowUp ->
                    Just ( { model | moduleSearch = Just (max 0 (selected - 1)) }, uiState )

                Keyboard.ArrowDown ->
                    Just
                        ( { model | moduleSearch = Just (min (List.length results - 1) (selected + 1) |> max 0) }
                        , uiState
                        )

                Keyboard.Enter ->
                    case List.drop selected results |> List.head of
                        Just name ->
                            let
                                ( opened, openedUiState, _ ) =
                                    openModule
                                        boxStyle
                                        name
                                        (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)
                                        uiState
                                        { model | moduleSearch = Nothing }
                            in
                            Just ( opened, openedUiState )

                        Nothing ->
                            Just ( model, uiState )

                Keyboard.Escape ->
                    Just ( { model | moduleSearch = Nothing }, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState )

                _ ->
                    Nothing

        Nothing ->
            Just ( model, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState )


{-| After a key typed in the search's box: the first result is the one Enter opens.
-}
moduleSearchTyped : Model -> Model
moduleSearchTyped model =
    case model.moduleSearch of
        Just _ ->
            { model | moduleSearch = Just 0 }

        Nothing ->
            model


{-| The modules the search lists for what is typed, the best match first (the list of
all of them, in order, while nothing is typed), up to `searchResultsShown`.
-}
moduleSearchResults : String -> Code.Types.Files -> List String
moduleSearchResults typed files =
    let
        query : List Char
        query =
            String.toList (String.toLower (String.filter (\c -> c /= ' ') typed))

        names : List String
        names =
            List.filter shownModule (moduleNamesOf files)
    in
    (if List.isEmpty query then
        names

     else
        names
            |> List.filterMap (\name -> Maybe.map (\score -> ( score, name )) (fuzzyScore query name))
            |> List.sortBy (\( score, name ) -> ( negate score, String.length name, name ))
            |> List.map Tuple.second
    )
        |> List.take searchResultsShown


searchResultsShown : Int
searchResultsShown =
    40


{-| How well the (lowercase) characters of `query` match `name`, like IntelliJ's search:
they must all be in it, in order, but they score more at the start of a name's word (after
a dot or at a capital letter, so "emi" finds Evergreen.Migrate), next to the one before
and in the last word. Nothing when they aren't all in it.
-}
fuzzyScore : List Char -> String -> Maybe Int
fuzzyScore query name =
    let
        chars : List Char
        chars =
            String.toList name

        lastWordStart : Int
        lastWordStart =
            case List.reverse (String.indexes "." name) of
                dot :: _ ->
                    dot + 1

                [] ->
                    0

        -- Whether each position starts a word.
        starts : List Bool
        starts =
            List.map2
                (\before c ->
                    before
                        == Nothing
                        || before
                        == Just '.'
                        || (Char.isUpper c && not (Maybe.map Char.isUpper before |> Maybe.withDefault False))
                )
                (Nothing :: List.map Just chars)
                chars

        positions : List ( Int, Char, Bool )
        positions =
            List.map3
                (\i c isStart -> ( i, Char.toLower c, isStart ))
                (List.range 0 (List.length chars - 1))
                chars
                starts

        -- For one query character: the best score of a match of the query so far ending at
        -- each position, given the previous character's.
        step : Char -> List (Maybe Int) -> List (Maybe Int)
        step wanted previous =
            let
                go : List ( Int, Char, Bool ) -> List (Maybe Int) -> Maybe Int -> Maybe Int -> List (Maybe Int)
                go remaining prev bestBefore justBefore =
                    -- bestBefore: the best score ending at a position before the one before this;
                    -- justBefore: the one ending just before this position.
                    case ( remaining, prev ) of
                        ( ( i, c, isStart ) :: restPositions, here :: restPrev ) ->
                            let
                                best : Maybe Int
                                best =
                                    case ( bestBefore, justBefore ) of
                                        ( Nothing, Nothing ) ->
                                            Nothing

                                        ( Just a, Nothing ) ->
                                            Just a

                                        ( Nothing, Just b ) ->
                                            Just (b + 6)

                                        ( Just a, Just b ) ->
                                            Just (max a (b + 6))

                                score : Maybe Int
                                score =
                                    if c == wanted then
                                        Maybe.map
                                            (\base ->
                                                base
                                                    + (if isStart then
                                                        10

                                                       else
                                                        0
                                                      )
                                                    + (if i >= lastWordStart then
                                                        3

                                                       else
                                                        0
                                                      )
                                            )
                                            best

                                    else
                                        Nothing

                                newBest : Maybe Int
                                newBest =
                                    case ( bestBefore, justBefore ) of
                                        ( Just a, Just b ) ->
                                            Just (max a b)

                                        ( Just a, Nothing ) ->
                                            Just a

                                        ( Nothing, other ) ->
                                            other
                            in
                            score :: go restPositions restPrev newBest here

                        _ ->
                            []
            in
            go positions previous Nothing Nothing

        -- The first query character can start anywhere: its "previous" is a score of 0 at a
        -- virtual position before the name, which `go` sees as the best score before.
        first : Char -> List (Maybe Int)
        first wanted =
            List.map
                (\( i, c, isStart ) ->
                    if c == wanted then
                        Just
                            ((if isStart then
                                10

                              else
                                0
                             )
                                + (if i >= lastWordStart then
                                    3

                                   else
                                    0
                                  )
                                - min i 5
                            )

                    else
                        Nothing
                )
                positions
    in
    case query of
        [] ->
            Just 0

        head :: rest ->
            List.foldl step (first head) rest
                |> List.filterMap identity
                |> List.maximum
                |> Maybe.map
                    (\score ->
                        if String.toLower name == String.fromList query then
                            score + 100

                        else
                            score
                    )


{-| As a program starts: shows the open module's text again if the text box has no
changes of its own but doesn't hold it, as after a migration that couldn't carry the box
over (it comes back empty). The lines marked as changed are found again, as this program
may be built from another text.
-}
reloadShown : Ui.Model UiId -> Model -> Ui.Model UiId
reloadShown uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
    in
    case Maybe.andThen (\name -> moduleText name model) model.module_ of
        Just text ->
            if CodeEditor.isSaved editor && CodeEditor.text editor /= text then
                Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState (CodeEditor.withText text)) uiState

            else
                Ui.insertElement
                    (UiId.Code Code.Types.Input)
                    (Ui.CodeEditorState (CodeEditor.forgetChanges editor))
                    uiState

        Nothing ->
            uiState



-- CURSOR HISTORY


{-| How many places the cursor can go back through.
-}
historyLimit : Int
historyLimit =
    200


{-| How many lines the cursor moves in one go for it to count as a jump (a click, Page
Up, a search match, a change of module) and not a step (an arrow key, Enter).
-}
jumpLines : Int
jumpLines =
    3


{-| The module's name and the cursor's position in the text box, with its line.
-}
currentPlace : Ui.Model UiId -> Model -> Maybe Code.Types.Place
currentPlace uiState model =
    case model.module_ of
        Just name ->
            let
                editor : CodeEditor.Model
                editor =
                    Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
            in
            Just
                { module_ = name
                , position = editor.cursorPosition
                , line = Tuple.first (CodeEditor.cursorLineAndColumn editor)
                }

        Nothing ->
            Nothing


{-| After every event Main handles: notes where the cursor is, and if it jumped (to another
module, or `jumpLines` lines or more) from where it was after the last event, keeps that
place to go back to. A jump forgets the places to go forward to.
-}
afterEvent : Ui.Model UiId -> Model -> Model
afterEvent uiState model =
    case ( model.module_, model.lastPlace ) of
        ( Just name, Just last ) ->
            if
                last.module_
                    == name
                    && last.position
                    == (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState).cursorPosition
            then
                -- Not moved (most events): nothing to work out.
                model

            else
                case currentPlace uiState model of
                    Just now ->
                        if last.module_ /= now.module_ || abs (last.line - now.line) >= jumpLines then
                            { model | back = remember last model.back, forward = [], lastPlace = Just now }

                        else
                            { model | lastPlace = Just now }

                    Nothing ->
                        model

        _ ->
            { model | lastPlace = currentPlace uiState model }


remember : Code.Types.Place -> List Code.Types.Place -> List Code.Types.Place
remember place places =
    place :: List.take (historyLimit - 1) places


{-| Alt+Shift+Left: puts the cursor where it was before it last jumped, in that module.
-}
cursorBack : CodeEditor.Style -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
cursorBack boxStyle uiState model =
    case ( model.back, currentPlace uiState model ) of
        ( target :: older, Just now ) ->
            goTo boxStyle target uiState { model | back = older, forward = now :: model.forward }

        _ ->
            ( model, uiState )


{-| Alt+Shift+Right: goes on again to where the cursor was when it went back.
-}
cursorForward : CodeEditor.Style -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
cursorForward boxStyle uiState model =
    case ( model.forward, currentPlace uiState model ) of
        ( target :: later, Just now ) ->
            goTo boxStyle target uiState { model | forward = later, back = remember now model.back }

        _ ->
            ( model, uiState )


{-| Moves the cursor to a place as a jump: where it was can be gone back to.
-}
jump : CodeEditor.Style -> Code.Types.Place -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
jump boxStyle target uiState model =
    case currentPlace uiState model of
        Just now ->
            goTo boxStyle target uiState { model | back = remember now model.back, forward = [] }

        Nothing ->
            goTo boxStyle target uiState model



-- GO TO DEFINITION AND USAGES


{-| Ctrl+click in the code, with the cursor where the mouse went down (so it is on the
name that was clicked):

  - on a name that is used: goes to where it is defined, in whichever module: a top level
    definition, a `let`'s, or a function's or `case` branch's argument;
  - on a name where it is defined: shows where it is used (under the code);
  - on a record field (`model.count`, `{ model | count = 1 }`...): goes to where its type
    alias has it, from its record's type as the type check worked it out (see Code.Fields);
  - on a field in a type alias: shows where it is used, in every module (looked for a
    module a frame, by `typeCheckFrame`);
  - on a module in a name (the `Ui` of `Ui.text`) or in an import: goes to the module.

Nothing if there is nothing to go to (a name from a package, or not a name), and then the
click is an ordinary one.

-}
ctrlClick : Coord Units.UiPixels -> TypeCheck.TypeCheckCache -> Ui.Model UiId -> Model -> Maybe ( Model, Ui.Model UiId )
ctrlClick windowSize typeCheck uiState model =
    case model.module_ of
        Just thisModule ->
            let
                editor : CodeEditor.Model
                editor =
                    Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

                state : TextInput.State
                state =
                    { cursorPosition = editor.cursorPosition
                    , cursorSize = editor.cursorSize
                    , text = CodeEditor.text editor
                    }
            in
            case Code.Index.wordAt state.cursorPosition state.text of
                Just word ->
                    ctrlClickWord windowSize typeCheck editor.revision thisModule state word uiState model

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


{-| The function of Assets.Drawings the cursor is on (`sprite_My_cat`, written alone in Assets.Drawings
or as `Assets.Drawings.sprite_My_cat` elsewhere): Ctrl+click opens that picture in Paint or the
Vector editor, which lists where code uses it.
-}
drawingAt : Ui.Model UiId -> Model -> Maybe String
drawingAt uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
    in
    case Code.Index.wordAt editor.cursorPosition (CodeEditor.text editor) of
        Just word ->
            if
                String.startsWith "sprite_" word.name
                    && (String.join "." word.qualifier
                            == drawingsModuleName
                            || (List.isEmpty word.qualifier && model.module_ == Just drawingsModuleName)
                       )
            then
                Just word.name

            else
                Nothing

        Nothing ->
            Nothing


{-| Where code uses a function of Assets.Drawings (not Assets.Drawings itself, which Elm OS writes).
-}
drawingUsages : String -> Code.Types.Files -> List Code.Index.Usage
drawingUsages name files =
    let
        textOf : String -> Maybe String
        textOf module_ =
            textIn files module_
    in
    case textOf drawingsModuleName of
        Just drawings ->
            case List.filter (\declaration -> declaration.name == name) (Code.Index.declarations drawings) of
                declaration :: _ ->
                    moduleNamesOf files
                        |> List.filter (\other -> shownModule other && other /= drawingsModuleName)
                        |> List.filterMap
                            (\other -> textOf other |> Maybe.map (\text -> { name = other, text = text }))
                        |> Code.Index.usages { module_ = drawingsModuleName, name = name, position = declaration.start }

                [] ->
                    []

        Nothing ->
            []


{-| Shows a place in code (one of `drawingUsages`).
-}
goToUsage : Coord Units.UiPixels -> Code.Index.Usage -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
goToUsage windowSize usage uiState model =
    jump
        (style windowSize model)
        { module_ = usage.module_, position = usage.position, line = usage.line }
        uiState
        model


ctrlClickWord :
    Coord Units.UiPixels
    -> TypeCheck.TypeCheckCache
    -> Int
    -> String
    -> TextInput.State
    -> Code.Index.Word
    -> Ui.Model UiId
    -> Model
    -> Maybe ( Model, Ui.Model UiId )
ctrlClickWord windowSize typeCheck revision thisModule state word uiState model =
    let
        text : String
        text =
            state.text

        boxStyle : CodeEditor.Style
        boxStyle =
            style windowSize model

        imports : List Code.Index.Import
        imports =
            Code.Index.imports text

        goToModule : String -> Maybe ( Model, Ui.Model UiId )
        goToModule name =
            if moduleText name model /= Nothing then
                Just (jump boxStyle { module_ = name, position = 0, line = 0 } uiState model)

            else
                Nothing

        lineStart : Int
        lineStart =
            word.start - word.column
    in
    if word.column == 7 && String.slice lineStart (lineStart + 7) text == "import " then
        goToModule (String.join "." (word.qualifier ++ [ word.name ]))

    else
        case Code.Index.qualifierAt state.cursorPosition word of
            Just qualifier ->
                Code.Index.moduleOf imports qualifier |> Maybe.andThen goToModule

            Nothing ->
                if List.isEmpty word.qualifier then
                    ctrlClickLocal windowSize typeCheck revision thisModule state word uiState model

                else
                    ctrlClickTopLevel windowSize thisModule state word uiState model


{-| A Ctrl+click on a top level name (or a module's): see `ctrlClick`.
-}
ctrlClickTopLevel :
    Coord Units.UiPixels
    -> String
    -> TextInput.State
    -> Code.Index.Word
    -> Ui.Model UiId
    -> Model
    -> Maybe ( Model, Ui.Model UiId )
ctrlClickTopLevel windowSize thisModule state word uiState model =
    let
        text : String
        text =
            state.text

        boxStyle : CodeEditor.Style
        boxStyle =
            style windowSize model

        imports : List Code.Index.Import
        imports =
            Code.Index.imports text

        -- What a module has: the open one as it is in the text box, the others as saved.
        textOf : String -> Maybe String
        textOf name =
            if name == thisModule then
                Just text

            else
                moduleText name model

        syntax : List CodeEditor.Declarations.Declaration
        syntax =
            CodeEditor.declarations (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)

        starts : Array Int
        starts =
            lineStarts text

        startOf : Compiler.Core.Annotation.Region -> Int
        startOf (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) _) =
            offsetOf starts ( row, column )

        -- The open module's from its syntax tree, the others' from their text.
        declarationsOf : String -> List Code.Index.Declaration
        declarationsOf name =
            if name == thisModule then
                Code.Locals.definitions syntax
                    |> List.map (\definition -> { name = definition.name, start = startOf definition.region })

            else
                textOf name |> Maybe.map Code.Index.declarations |> Maybe.withDefault []
    in
    if
        List.isEmpty word.qualifier
            && List.any (\declaration -> declaration.start == word.nameStart) (declarationsOf thisModule)
    then
        -- A definition: where it is used. In the open module, the names that no local
        -- defines (from its syntax tree); in the others, its name where they import it.
        let
            target : Code.Index.Target
            target =
                { module_ = thisModule, name = word.name, position = word.nameStart }

            own : List Code.Index.Usage
            own =
                (Code.Locals.find syntax).free
                    |> List.filter (\use -> use.name == word.name)
                    |> List.map
                        (\use ->
                            let
                                (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row _) _) =
                                    use.region
                            in
                            { module_ = thisModule
                            , position = startOf use.region
                            , line = row - 1
                            , text = lineText text starts row
                            }
                        )
                    |> List.sortBy .position

            found : List Code.Index.Usage
            found =
                moduleNames model
                    |> List.filter shownModule
                    |> List.concatMap
                        (\name ->
                            if name == thisModule then
                                own

                            else
                                moduleText name model
                                    |> Maybe.map
                                        (\moduleText_ ->
                                            Code.Index.usages target [ { name = name, text = moduleText_ } ]
                                        )
                                    |> Maybe.withDefault []
                        )
        in
        Just
            (showUsages
                windowSize
                state
                { module_ = thisModule, name = word.name, found = found }
                uiState
                model
            )

    else
        Code.Index.resolve { thisModule = thisModule, imports = imports, declarationsOf = declarationsOf } word
            |> Maybe.map
                (\target ->
                    jump
                        boxStyle
                        { module_ = target.module_
                        , position = target.position
                        , line = lineOf (textOf target.module_ |> Maybe.withDefault "") target.position
                        }
                        uiState
                        model
                )


{-| Shows a list of usages under the code.
-}
showUsages :
    Coord Units.UiPixels
    -> TextInput.State
    -> Code.Types.UsageList
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
showUsages windowSize state usages uiState model =
    let
        withUsages : Model
        withUsages =
            { model | usages = Just usages }

        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
    in
    -- The list takes some of the code's lines, so the cursor may be hidden now.
    ( withUsages
    , Ui.insertElement
        (UiId.Code Code.Types.Input)
        (Ui.CodeEditorState
            (CodeEditor.select (style windowSize withUsages) state.cursorPosition state.cursorPosition editor)
        )
        uiState
    )


{-| A Ctrl+click on a name without a qualifier: a local name (`Code.Locals`) or a record
field (`Code.Fields`), from the module as eco's parser reads it, or else a top level one
(`ctrlClickTopLevel`): see `ctrlClick`.

A field's record type takes a check of the module when the last one isn't of this text,
so a name that doesn't look like a field (after a dot, before a `=` or after a `{`, `,` or
`|`) is looked up as a top level name first.

-}
ctrlClickLocal :
    Coord Units.UiPixels
    -> TypeCheck.TypeCheckCache
    -> Int
    -> String
    -> TextInput.State
    -> Code.Index.Word
    -> Ui.Model UiId
    -> Model
    -> Maybe ( Model, Ui.Model UiId )
ctrlClickLocal windowSize typeCheck revision thisModule state word uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        text : String
        text =
            state.text

        topLevel : () -> Maybe ( Model, Ui.Model UiId )
        topLevel () =
            ctrlClickTopLevel windowSize thisModule state word uiState model

        looksLikeField : Bool
        looksLikeField =
            let
                after : String
                after =
                    String.slice word.end (word.end + 80) text |> String.trimLeft

                before : String
                before =
                    String.slice (max 0 (word.start - 80)) word.start text |> String.trimRight
            in
            word.accessor
                || (word.column > 0 && String.startsWith "=" after && not (String.startsWith "==" after))
                || String.endsWith "{" before
                || String.endsWith "," before
                || String.endsWith "|" before

        -- Flat: eco's parser is very slow on a String made of many pieces (see TypeCheck).
        flat : String
        flat =
            Formatter.flat text

        starts : Array Int
        starts =
            lineStarts flat

        place : ( Int, Int )
        place =
            rowColumn starts state.cursorPosition

        boxStyle : CodeEditor.Style
        boxStyle =
            style windowSize model

        goTo_ : String -> Array Int -> Compiler.Core.Annotation.Region -> ( Model, Ui.Model UiId )
        goTo_ module_ moduleStarts (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) _) =
            jump
                boxStyle
                { module_ = module_, position = offsetOf moduleStarts ( row, column ), line = row - 1 }
                uiState
                model
    in
    case Code.Locals.at place (Code.Locals.find (CodeEditor.declarations editor)).locals of
        Just ( local, True ) ->
            Just
                (showUsages windowSize
                    state
                    { module_ = thisModule
                    , name = local.name
                    , found =
                        List.map
                            (\(Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row column) _) ->
                                { module_ = thisModule
                                , position = offsetOf starts ( row, column )
                                , line = row - 1
                                , text = lineText flat starts row
                                }
                            )
                            local.uses
                    }
                    uiState
                    model
                )

        Just ( local, False ) ->
            Just (goTo_ thisModule starts local.definition)

        Nothing ->
            case Compiler.Parse.Module.fromByteString Compiler.Parse.Module.Application flat of
                Ok parsed ->
                    case Code.Fields.definitionAt place thisModule parsed of
                        Just target ->
                            -- Looked for a module a frame (typeCheckFrame).
                            Just
                                (showUsages
                                    windowSize
                                    state
                                    { module_ = target.module_, name = target.alias ++ "." ++ target.field, found = [] }
                                    uiState
                                    model
                                )

                        Nothing ->
                            let
                                fieldUse : () -> Maybe ( Model, Ui.Model UiId )
                                fieldUse () =
                                    ctrlClickField typeCheck revision thisModule flat parsed place goTo_ model
                            in
                            if looksLikeField then
                                orElse topLevel (fieldUse ())

                            else
                                orElse fieldUse (topLevel ())

                Err _ ->
                    topLevel ()


{-| `first`, or if that is nothing, `other`'s.
-}
orElse : (() -> Maybe a) -> Maybe a -> Maybe a
orElse other first =
    case first of
        Just _ ->
            first

        Nothing ->
            other ()


{-| A Ctrl+click on a record field's use: goes to its type alias's field, when the record's
type (as the type check worked it out) says which alias that is.
-}
ctrlClickField :
    TypeCheck.TypeCheckCache
    -> Int
    -> String
    -> String
    -> Compiler.IR.Source.Module
    -> ( Int, Int )
    -> (String -> Array Int -> Compiler.Core.Annotation.Region -> ( Model, Ui.Model UiId ))
    -> Model
    -> Maybe ( Model, Ui.Model UiId )
ctrlClickField typeCheck revision thisModule flat parsed place goTo_ model =
    let
        sites : List Compiler.Checker.FieldSite
        sites =
            case
                TypeCheck.latest thisModule typeCheck
                    |> Maybe.andThen
                        (\check ->
                            if check.revision == revision then
                                check.fields

                            else
                                Nothing
                        )
            of
                Just found ->
                    found

                Nothing ->
                    -- The last check isn't of this text, or was restored without them.
                    TypeCheck.fieldSitesNow flat typeCheck

        known : List Code.Fields.KnownAlias
        known =
            -- This module's as it is now, not as last checked.
            Code.Fields.aliasesOf thisModule parsed
                ++ List.filter (\k -> k.module_ /= thisModule) (TypeCheck.knownAliases typeCheck)
    in
    case List.filter (\site -> Code.Locals.within place site.region) sites of
        site :: _ ->
            case Code.Fields.owners known site.record site.field of
                [ owner ] ->
                    let
                        ownerText : Maybe String
                        ownerText =
                            if owner.module_ == thisModule then
                                Just flat

                            else
                                moduleText owner.module_ model |> Maybe.map Formatter.flat
                    in
                    ownerText
                        |> Maybe.andThen
                            (\ownerFlat ->
                                (if owner.module_ == thisModule then
                                    Just parsed

                                 else
                                    Compiler.Parse.Module.fromByteString Compiler.Parse.Module.Application ownerFlat
                                        |> Result.toMaybe
                                )
                                    |> Maybe.andThen
                                        (\ownerParsed -> Code.Fields.definitionIn ownerParsed owner.alias site.field)
                                    |> Maybe.map (goTo_ owner.module_ (lineStarts ownerFlat))
                            )

                _ ->
                    Nothing

        [] ->
            Nothing


{-| Where each line of a text starts.
-}
lineStarts : String -> Array Int
lineStarts text =
    Array.fromList (0 :: List.map ((+) 1) (String.indexes "\n" text))


{-| Row `row` (from 1) of a text whose lines start at `starts`, trimmed, for a list of
usages.
-}
lineText : String -> Array Int -> Int -> String
lineText text starts row =
    String.slice
        (Array.get (row - 1) starts |> Maybe.withDefault 0)
        (Array.get row starts |> Maybe.map (\next -> next - 1) |> Maybe.withDefault (String.length text))
        text
        |> String.trim
        |> String.left 200


{-| A position in a text as a row and a column, both from 1 (as eco's regions count them).
-}
rowColumn : Array Int -> Int -> ( Int, Int )
rowColumn starts position =
    Array.foldl
        (\start ( row, column, index ) ->
            if start <= position then
                ( index + 1, position - start + 1, index + 1 )

            else
                ( row, column, index + 1 )
        )
        ( 1, position + 1, 0 )
        starts
        |> (\( row, column, _ ) -> ( row, column ))


offsetOf : Array Int -> ( Int, Int ) -> Int
offsetOf starts ( row, column ) =
    (Array.get (row - 1) starts |> Maybe.withDefault 0) + column - 1


{-| The line (from 0) a position in the text is on.
-}
lineOf : String -> Int -> Int
lineOf text position =
    List.length (String.indexes "\n" (String.left position text))


{-| Opens a module with the cursor at the start of a line (from 1), in a window of
`windowSize`, as a jump that can be
gone back from: for the UI Source Map (Ctrl+Shift+Q), where an element was made. Nothing
happens if there is no such module.
-}
goToLine : Coord Units.UiPixels -> String -> Int -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
goToLine windowSize name line uiState model =
    case moduleText name model of
        Just text ->
            jump
                -- The text box as it will be with the module open: when none was, it has
                -- no problems panel yet, and is taller.
                (style
                    windowSize
                    { model
                        | module_ = Just name
                        , showErrors = False
                        , committing = False
                        , showOptions = False
                        , newApp = Nothing
                    }
                )
                { module_ = name
                , position = Array.get (line - 1) (lineStarts text) |> Maybe.withDefault (String.length text)
                , line = line - 1
                }
                uiState
                model

        Nothing ->
            ( model, uiState )


{-| A module's text as the Code app would show it: the open module's as its text box has it.
-}
textShown : String -> Ui.Model UiId -> Model -> Maybe String
textShown name uiState model =
    if model.module_ == Just name then
        Just (CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState))

    else
        moduleText name model


{-| What there is here of a module of the running program.
-}
type VersionHere
    = SameVersion
    | ChangedVersion
      -- It was removed since, or is a package's.
    | NoVersion


versionHere : Ui.Model UiId -> Model -> String -> VersionHere
versionHere uiState model name =
    case ( SeqDict.get name runningSource, textShown name uiState model ) of
        ( Just running, Just here ) ->
            if running == here then
                SameVersion

            else
                ChangedVersion

        ( Just _, Nothing ) ->
            NoVersion

        ( Nothing, _ ) ->
            NoVersion


{-| Opens what the running program has at this line, in the version there is here: the declaration of the
same name, which may be on another line now.
-}
editRunning :
    Coord Units.UiPixels
    -> { module_ : String, line : Int }
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
editRunning windowSize place uiState model =
    let
        -- The declarations of a text, each with the line it starts on.
        declarationLines : String -> List ( String, Int )
        declarationLines text =
            Code.Index.declarations text
                |> List.map (\{ name, start } -> ( name, List.length (String.lines (String.left start text)) ))

        running : Maybe ( String, Int )
        running =
            SeqDict.get place.module_ runningSource
                |> Maybe.andThen
                    (\text ->
                        declarationLines text
                            |> List.filter (\( _, line ) -> line <= place.line)
                            |> List.reverse
                            |> List.head
                    )

        lineHere : Maybe Int
        lineHere =
            Maybe.map2
                (\( name, start ) text ->
                    declarationLines text
                        |> List.filter (\( other, _ ) -> other == name)
                        |> List.head
                        |> Maybe.map (\( _, line ) -> line + place.line - start)
                )
                running
                (textShown place.module_ uiState model)
                |> Maybe.andThen identity
    in
    goToLine windowSize place.module_ (Maybe.withDefault place.line lineHere) uiState model


{-| For each of the UI Source Map's links (Ctrl+Shift+Q), whether it would open the wrong
place: its line numbers are the running program's, and here the module isn't the same up to
that line (another commit, or changes not built yet), or isn't there at all.
-}
wrongSourceLinks : Ui.Model UiId -> Model -> List { a | module_ : String, line : Int } -> List Bool
wrongSourceLinks uiState model links =
    let
        -- From which line on each linked module's links are wrong, if from any: found once
        -- for each module, as this is done again for every frame.
        wrongFrom : SeqDict String (Maybe Int)
        wrongFrom =
            List.foldl
                (\link found ->
                    if SeqDict.member link.module_ found then
                        found

                    else
                        SeqDict.insert link.module_
                            (case ( SeqDict.get link.module_ runningSource, textShown link.module_ uiState model ) of
                                ( Just running, Just here ) ->
                                    firstDifferentLine running here

                                ( Just _, Nothing ) ->
                                    Just 1

                                ( Nothing, _ ) ->
                                    Nothing
                            )
                            found
                )
                SeqDict.empty
                links
    in
    List.map
        (\link ->
            case SeqDict.get link.module_ wrongFrom of
                Just (Just first) ->
                    link.line >= first

                Just Nothing ->
                    False

                Nothing ->
                    False
        )
        links


{-| The number (from 1) of the first line at which two texts differ, if they do.
-}
firstDifferentLine : String -> String -> Maybe Int
firstDifferentLine a b =
    if a == b then
        Nothing

    else
        Just (firstDifferentLineHelp 1 (String.lines a) (String.lines b))


firstDifferentLineHelp : Int -> List String -> List String -> Int
firstDifferentLineHelp number a b =
    case a of
        lineA :: restA ->
            case b of
                lineB :: restB ->
                    if lineA == lineB then
                        firstDifferentLineHelp (number + 1) restA restB

                    else
                        number

                [] ->
                    number

        [] ->
            number


{-| Puts the cursor at a place, in whichever module, and shows it. That is not a jump to
remember (the caller keeps the history).
-}
goTo : CodeEditor.Style -> Code.Types.Place -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
goTo boxStyle target uiState model =
    let
        ( opened, uiState2, _ ) =
            openModule boxStyle target.module_ (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState) uiState model

        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState2

        position : Int
        position =
            min target.position (String.length (CodeEditor.text editor))

        uiState3 : Ui.Model UiId
        uiState3 =
            Ui.insertElement
                (UiId.Code Code.Types.Input)
                (Ui.CodeEditorState (CodeEditor.selectCentered boxStyle position position editor))
                uiState2
    in
    ( { opened | lastPlace = currentPlace uiState3 opened }, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState3 )


{-| Puts the module's text in the text box.
-}
load : String -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId, List Effect )
load name uiState model =
    case closedEditor name model of
        Just editor ->
            ( { model | showErrors = False }
            , Ui.insertElement (UiId.Code Code.Types.Input) (Ui.CodeEditorState editor) uiState
                |> Ui.setFocus (Just (UiId.Code Code.Types.Input))
            , []
            )

        Nothing ->
            ( model, uiState, [] )



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen ]


lineHeight : Int
lineHeight =
    Quantity.unwrap (Sprite.lineHeight Sprite.Small)


{-| The window's height besides its lines of code: the pad, the title, the status
line, the gap between them and the text box's own pad. Where the tabs show (not in a narrow
window), the title's row is as tall as they are, and instead of a gap under it there is the
tabs' section, with its pad and border.
-}
chrome : Coord Units.UiPixels -> Int
chrome windowSize =
    if narrow windowSize then
        2 * 8 + Quantity.unwrap (Sprite.lineHeight Sprite.Big) + lineHeight + 2 * 6 + 2 * 4 + 6

    else
        2
            * 8
            + max (Quantity.unwrap (Sprite.lineHeight Sprite.Big)) (lineHeight + tabPadding.top + tabPadding.bottom)
            + lineHeight
            + 6
            + 2
            * tabSectionInset
            + 2
            * 4
            + 6


{-| Around the names of the tabs that switch to the msgs (Replay.tabs).
-}
tabPadding : Ui.Padding
tabPadding =
    Ui.padXY 8 6


{-| Between the border of the section under the tabs and what is in it.
-}
tabSectionPad : Int
tabSectionPad =
    6


{-| `tabSectionPad` and the border.
-}
tabSectionInset : Int
tabSectionInset =
    tabSectionPad + 2


{-| The space between the list of modules and what is beside it, and between the parts
of the window above each other.
-}
gap : Int
gap =
    6


{-| Whether a window of this size (half the screen) is too narrow to have
the list of modules beside the code. The list then shows over the code, when asked for.
-}
narrow : Coord Units.UiPixels -> Bool
narrow windowSize =
    Coord.xRaw windowSize < 1100


{-| The space around the list of modules when it is over the code.
-}
modulesPanelPad : Int
modulesPanelPad =
    4


{-| The text box, as big as the window (of this size) lets it be: with the find bar over
it, it has fewer lines.
-}
style : Coord Units.UiPixels -> Model -> CodeEditor.Style
style windowSize model =
    let
        width : Quantity Int Units.UiPixels
        width =
            Units.ui
                (Coord.xRaw windowSize
                    - 16
                    - (if narrow windowSize then
                        0

                       else
                        sidebarWidth + gap + 2 * tabSectionInset
                      )
                )
    in
    { fontSize = Sprite.Small
    , width = Quantity.min width (Units.ui (Tuple.first Sprite.monoCharSize * 128))
    , lines = linesIn windowSize (barsHeight width model)
    }


{-| How much of the window's height the find bar and the panels under the code take from the
code's lines.
-}
barsHeight : Quantity Int Units.UiPixels -> Model -> Int
barsHeight width model =
    (if findShown model then
        Coord.yRaw (Ui.size (findBar model.findOptions width)) + gap

     else
        0
    )
        + (if usagesShown model then
            usagesPanelHeight

           else
            0
          )
        + (if problemsShown model then
            problemsPanelHeight

           else
            0
          )


{-| How many lines of code fit in the window, with `barHeight` of it taken by what shows
over and under the code.
-}
linesIn : Coord Units.UiPixels -> Int -> Int
linesIn windowSize barHeight =
    max 1 ((Coord.yRaw windowSize - chrome windowSize - barHeight) // lineHeight)


{-| The window: the module's name and buttons, the code (or the list of modules, or the
last build's errors), where the cursor is, whether the text is saved, and how the last
build went. `input` is the text box's model, and `moveTarget` what is typed in the Alt+Enter
menu's box for the module to move to. `tabs` is what switches between the list of modules
and the msgs (Replay.tabs), which Main shows instead of this.
-}
view :
    Ui.LazyCache UiId
    -> { both : Ui.Element UiId, msgs : Ui.Element UiId }
    -> Coord Units.UiPixels
    -> CodeEditor.Model
    -> String
    -> String
    -> String
    -> String
    -> Maybe String
    -> Bool
    -> TypeCheck.TypeCheckCache
    -> Model
    -> Ui.Element UiId
view lazyCache tabs windowSize input moveTarget searchTyped tokenTyped running switchingTo codeFocused typeCheck model =
    let
        boxStyle : CodeEditor.Style
        boxStyle =
            style windowSize model

        segment color text =
            { text = text, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing }

        button id label =
            Ui.button { id = UiId.Code id, pad = Ui.padXY 6 3 } (Ui.text label)

        ( line, column ) =
            CodeEditor.cursorLineAndColumn input

        editing =
            if codeShown model then
                model.module_

            else
                Nothing

        title =
            case ( model.showErrors, editing ) of
                ( True, _ ) ->
                    "Build errors"

                ( False, Nothing ) ->
                    if model.committing then
                        "Commit and push"

                    else if model.showOptions then
                        "Options"

                    else if model.newApp /= Nothing then
                        "New app"

                    else
                        "Code"

                ( False, Just name ) ->
                    name

        unsaved =
            case editing of
                Just _ ->
                    not (CodeEditor.isSaved input)

                Nothing ->
                    False

        fileStatus =
            case editing of
                Just name ->
                    [ segment
                        Color.dimTextColor
                        ("Line " ++ String.fromInt (line + 1) ++ ", column " ++ String.fromInt (column + 1) ++ "   ")
                    , if unsaved then
                        segment Color.textColor "Not saved"

                      else if Maybe.map Code.Merge.hasConflictMarkers (moduleText name model) == Just True then
                        segment Color.errorColor "Stash conflicts left"

                      else if differsFromBuilt name model then
                        segment Color.successColor "Saved, changed from the commit"

                      else
                        segment Color.dimTextColor "As committed"
                    , segment Color.dimTextColor
                        (if findShown model then
                            matchCount input

                         else
                            ""
                        )
                    ]

                Nothing ->
                    if codeShown model then
                        [ segment Color.dimTextColor "Pick a module to read or change" ]

                    else
                        []

        buildStatus =
            case model.build of
                Just (Code.Types.BuildRunning step) ->
                    if step == goingBack then
                        [ segment Color.textColor ("   " ++ goingBack ++ "...") ]

                    else if step == checkingRules then
                        [ segment Color.textColor
                            ("   Before the build: checking the code rules"
                                ++ (case TypeCheck.buildProgress typeCheck of
                                        Just { done, total } ->
                                            " (" ++ String.fromInt done ++ " of " ++ String.fromInt total ++ " modules)"

                                        Nothing ->
                                            "..."
                                   )
                            )
                        ]

                    else
                        [ segment Color.textColor ("   Building: " ++ step ++ "...") ]

                Just (Code.Types.BuildFailed step _) ->
                    if isNote step then
                        []

                    else if step == goingBack then
                        [ segment Color.errorColor "   Couldn't go back to the deployed build" ]

                    else
                        [ segment Color.errorColor ("   The build failed: " ++ step) ]

                Just (Code.Types.Built name) ->
                    if switchingTo == Just name then
                        [ segment Color.successColor ("   Built " ++ name ++ ", switching to it") ]

                    else
                        -- The switch is done: had it failed, the host would have said
                        -- BuildFailed instead.
                        [ segment Color.successColor ("   Running " ++ name ++ ", built here") ]

                Nothing ->
                    []

        -- There whenever something differs from the running build, even while a build
        -- is going: if the host never answers (an older host, or one with no tools
        -- partition), the button still works.
        buildButton =
            (if unsaved || differsFromRunning model then
                [ button Code.Types.BuildButton "Build and run" ]

             else
                []
            )
                -- A build made here stays until this: the host follows the deployed
                -- builds again only when asked, so as not to drop the edits.
                ++ (if String.startsWith "local-" running && not (buildRunning model) then
                        [ button Code.Types.DeployedButton "Back to deployed build" ]

                    else
                        []
                   )
                ++ (if SeqDict.isEmpty model.saved && not unsaved then
                        []

                    else
                        [ button Code.Types.CommitButton "Commit" ]
                   )

        buttons =
            case ( model.showErrors, editing ) of
                ( True, _ ) ->
                    [ button Code.Types.ErrorsCloseButton "Back to code" ]

                ( False, Nothing ) ->
                    if model.committing then
                        [ button Code.Types.CommitCloseButton "Back to code" ]

                    else if model.showOptions then
                        [ button Code.Types.OptionsCloseButton "Back to code" ]

                    else if model.newApp /= Nothing then
                        [ button Code.Types.NewAppCloseButton "Back to code" ]

                    else
                        buildButton

                ( False, Just name ) ->
                    (if unsaved then
                        [ Ui.button
                            { id = UiId.Code Code.Types.SaveButton, pad = Ui.padXY 6 3 }
                            (App.hotkeyLabel "" "S" "ave")
                        ]

                     else
                        []
                    )
                        ++ (if Maybe.andThen (fixedText input) checked /= Nothing then
                                [ button Code.Types.FixButton "Fix code rules" ]

                            else
                                []
                           )
                        ++ (if differsFromBuilt name model then
                                [ button Code.Types.RevertButton
                                    (if SeqDict.member name model.head.files then
                                        "Back to the commit's"

                                     else
                                        "Delete module"
                                    )
                                ]

                            else
                                []
                           )
                        ++ buildButton

        boxHeight =
            Units.ui (Coord.yRaw (CodeEditor.size boxStyle))

        -- The last check of the module shown, if any.
        checked : Maybe TypeCheck.Check
        checked =
            Maybe.andThen (\name -> TypeCheck.latest name typeCheck) editing

        underlines : CodeEditor.Underlines
        underlines =
            case checked of
                Just result ->
                    { revision = result.revision
                    , regions =
                        List.map
                            (\problem ->
                                { startLine = problem.startLine
                                , startColumn = problem.startColumn
                                , endLine = problem.endLine
                                , endColumn = problem.endColumn
                                }
                            )
                            result.problems
                    }

                Nothing ->
                    CodeEditor.noUnderlines

        checkStatus =
            case ( editing, TypeCheck.progress typeCheck, checked ) of
                ( Nothing, _, _ ) ->
                    []

                ( Just _, Just working, _ ) ->
                    [ segment
                        Color.dimTextColor
                        ("   Checking: "
                            ++ String.fromInt working.done
                            ++ " of "
                            ++ String.fromInt working.total
                            ++ " modules it imports"
                        )
                    ]

                ( Just _, Nothing, Just result ) ->
                    if result.revision /= input.revision then
                        [ segment Color.dimTextColor "   Checking..." ]

                    else
                        case List.length result.problems of
                            0 ->
                                case result.rules of
                                    TypeCheck.Saved.RulesDone _ ->
                                        [ segment Color.successColor "   No problems" ]

                                    TypeCheck.Saved.RulesWaiting _ ->
                                        [ segment Color.dimTextColor "   Checking the code rules..." ]

                            1 ->
                                [ segment Color.errorColor "   1 problem" ]

                            count ->
                                [ segment Color.errorColor ("   " ++ String.fromInt count ++ " problems") ]

                ( Just _, Nothing, Nothing ) ->
                    [ segment Color.dimTextColor "   Checking..." ]

        errors =
            case model.build of
                Just (Code.Types.BuildFailed step output) ->
                    if isNote step then
                        output

                    else
                        "The build stopped at: " ++ step ++ "\n\n" ++ output

                _ ->
                    ""

        pane =
            if model.committing then
                Ui.viewport
                    { id = UiId.Code Code.Types.CommitViewport, viewportHeight = boxHeight }
                    (Ui.column 8
                        [ commitView boxStyle.width model
                        , Ui.lazy5
                            lazyCache
                            commitChanges
                            (Quantity.unwrap boxStyle.width)
                            (SeqDict.get drawingsModuleName (modulesToCommit model))
                            model.saved
                            model.removed
                            model.head.files
                        ]
                    )

            else if model.showErrors then
                Ui.viewport
                    { id = UiId.Code Code.Types.ErrorsViewport, viewportHeight = boxHeight }
                    -- Wrapped: a compiler's lines can be wider than the App.
                    (Ui.customTextWrapped
                        Sprite.Small
                        boxStyle.width
                        [ { text = errors
                          , color = Color.textColor
                          , font = Sprite.Mono
                          , decorations = []
                          , link = Nothing
                          }
                        ]
                    )

            else if model.showOptions then
                Ui.viewport
                    { id = UiId.Code Code.Types.OptionsViewport, viewportHeight = boxHeight }
                    (optionsView boxStyle.width tokenTyped model.githubApiKey)

            else
                case ( model.newApp, editing ) of
                    ( Just { problem }, _ ) ->
                        Ui.viewport
                            { id = UiId.Code Code.Types.NewAppViewport, viewportHeight = boxHeight }
                            (newAppView boxStyle.width problem)

                    ( Nothing, Just _ ) ->
                        Ui.column
                            gap
                            ((if findShown model then
                                [ findBar model.findOptions boxStyle.width ]

                              else
                                []
                             )
                                ++ [ Ui.codeEditor
                                        { id = UiId.Code Code.Types.Input, style = boxStyle, underlines = underlines }
                                        |> withActionsMenu boxStyle input moveTarget model
                                        |> withSuggestions boxStyle input codeFocused model
                                   ]
                                ++ (case model.usages of
                                        Just usages ->
                                            [ usagesPanel boxStyle.width (shownUsages typeCheck usages) ]

                                        Nothing ->
                                            []
                                   )
                                ++ [ problemsPanel boxStyle.width line checked ]
                            )

                    ( Nothing, Nothing ) ->
                        Ui.center
                            { size = Coord.xy (Quantity.unwrap boxStyle.width) (Quantity.unwrap boxHeight) }
                            (Ui.customText
                                Sprite.Small
                                [ segment
                                    Color.dimTextColor
                                    (if narrow windowSize then
                                        "Press Modules to pick a module"

                                     else
                                        "Pick a module on the left"
                                    )
                                ]
                            )

        -- The list of modules (or the search's results), and the New app and Options
        -- buttons under it.
        modules : Quantity Int Units.UiPixels -> Ui.Element UiId
        modules height =
            Ui.column
                gap
                [ case model.moduleSearch of
                    Just selected ->
                        Ui.column
                            gap
                            [ Ui.viewport
                                { id = UiId.Code Code.Types.ModulesViewport
                                , viewportHeight =
                                    Quantity.max
                                        (Units.ui 0)
                                        (height |> Quantity.minus (Units.ui (moduleSearchInputHeight + gap)))
                                }
                                (Ui.lazy3 lazyCache moduleSearchList editing (filesOf model) ( selected, searchTyped ))
                            , moduleSearchInput
                            ]

                    Nothing ->
                        Ui.viewport
                            { id = UiId.Code Code.Types.ModulesViewport, viewportHeight = height }
                            (Ui.lazy2 lazyCache modulesList editing (filesOf model))
                , Ui.row 8 [ newAppButton, button Code.Types.OptionsButton "Options" ]
                ]

        body : Ui.Element UiId
        body =
            if not (narrow windowSize) then
                Ui.rowTop gap [ modules listHeight, pane ]

            else if modulesShown model then
                Ui.inFront
                    [ ( Coord.origin, pane )
                    , ( Coord.origin
                      , Ui.elWithId
                            (UiId.Code Code.Types.ModulesPanel)
                            { pad = Ui.padXY modulesPanelPad modulesPanelPad, style = Ui.windowBorderAndFill }
                            (modules
                                (Quantity.max
                                    (Units.ui 0)
                                    (listHeight |> Quantity.minus (Units.ui (2 * modulesPanelPad)))
                                )
                            )
                      )
                    ]

            else
                pane

        heading : Ui.Element UiId
        heading =
            Ui.customText Sprite.Big [ segment Color.textColor title ]

        content =
            Ui.column
                6
                [ if narrow windowSize then
                    Ui.column 6 [ header, body ]

                  else
                    Ui.column 0
                        [ header
                        , Ui.tabSection
                            (Ui.padXY tabSectionPad tabSectionPad)
                            (Ui.fixed2 body)
                            { width = Just (Coord.xRaw windowSize - 16), height = Nothing }
                        ]
                , Ui.customText
                    Sprite.Small
                    (fitSegments (Coord.xRaw windowSize - 16) (fileStatus ++ checkStatus ++ buildStatus))
                ]

        header : Ui.Element UiId
        header =
            Ui.leftAndRight (Units.ui (Coord.xRaw windowSize - 16))
                (if narrow windowSize then
                    Ui.row 6
                        [ Ui.checkbox
                            { id = UiId.Code Code.Types.ModulesButton
                            , pad = Ui.padXY 6 3
                            , isChecked = modulesShown model
                            }
                            (Ui.text "Modules")
                        , tabs.msgs
                        , heading
                        ]

                 else
                    Ui.rowBottom 6 [ tabs.both, heading ]
                )
                (Ui.row 6 buttons)

        newAppButton : Ui.Element UiId
        newAppButton =
            button Code.Types.NewAppButton "New app"

        -- What the list of modules (and its search) has, over the buttons.
        listHeight : Quantity Int Units.UiPixels
        listHeight =
            Quantity.max
                (Units.ui 0)
                (Units.ui (linesIn windowSize 0 * lineHeight - Coord.yRaw (Ui.size newAppButton) - gap))

        moduleSearchInput : Ui.Element UiId
        moduleSearchInput =
            Ui.el
                { pad = { left = 8, right = 0, top = 0, bottom = 0 }, style = Ui.NoBorderOrFill }
                (Ui.textInput
                    { id = UiId.Code Code.Types.ModuleSearchInput
                    , style =
                        { font = Sprite.Sans Sprite.Regular
                        , fontSize = Sprite.Small
                        , width = Units.ui (sidebarWidth - 8 - 4)
                        , masked = False
                        }
                    , isValid = True
                    }
                )
    in
    Ui.elWithId
        (UiId.Code Code.Types.AroundText)
        -- The code shows in whole lines, so what's left of the window's height under them
        -- goes below the status line.
        { pad =
            { top = 8
            , bottom = 8 + max 0 (Coord.yRaw windowSize - 16 - Coord.yRaw (Ui.size content))
            , left = 8
            , right = 8
            }
        , style = Ui.NoBorderOrFill
        }
        content


{-| A frame (from Main's `draw`, `elapsed` milliseconds after the last): the type check
of the module shown goes further, once its text has stayed the same for a moment
(TypeCheck.frame), starting from what was `saved` (TypeCheck.restore), and so does a look
for a field's uses. Only while the Code app is open on a module's code. So does the check of
every module before a build, open or not. Gives the jobs
for workers to start (Async.run), each with its id. `isOpen`: the Code app is open.
-}
typeCheckFrame :
    Bool
    -> Float
    -> Maybe TypeCheck.Saved.Saved
    -> Ui.Model UiId
    -> Model
    -> TypeCheck.TypeCheckCache
    -> ( TypeCheck.TypeCheckCache, List ( String, Workers.Job ) )
typeCheckFrame isOpen elapsed saved uiState model typeCheck =
    let
        toBuild : Maybe { tree : String, modules : List String }
        toBuild =
            buildToCheck model

        ( shownChecked, shownJobs ) =
            if toBuild == Nothing then
                shownFrame isOpen elapsed uiState model (checked ())

            else
                -- No look for a field's uses meanwhile: it checks the module shown as it is in
                -- the text box, the build as saved.
                shownFrame isOpen elapsed uiState { model | usages = Nothing } (checked ())

        checked : () -> TypeCheck.TypeCheckCache
        checked () =
            if toBuild /= Nothing || (isOpen && problemsShown model) then
                TypeCheck.restore
                    { moduleText = checkedText model, saved = saved, shipped = CheckedCode.modules }
                    typeCheck

            else
                typeCheck
    in
    TypeCheck.buildFrame (checkedText model) toBuild shownChecked
        |> Tuple.mapSecond (\buildJobs -> shownJobs ++ buildJobs)


shownFrame :
    Bool
    -> Float
    -> Ui.Model UiId
    -> Model
    -> TypeCheck.TypeCheckCache
    -> ( TypeCheck.TypeCheckCache, List ( String, Workers.Job ) )
shownFrame isOpen elapsed uiState model typeCheck =
    case ( isOpen && problemsShown model, model.module_ ) of
        ( True, Just name ) ->
            let
                editor : CodeEditor.Model
                editor =
                    Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

                ( checked, checkJobs ) =
                    TypeCheck.frame elapsed
                        (checkedText model)
                        (Just
                            { module_ = name
                            , revision = editor.revision
                            , text = \() -> CodeEditor.text editor
                            , source =
                                \() ->
                                    { header = CodeEditor.headerLines editor
                                    , declarations = CodeEditor.declarations editor
                                    }
                            }
                        )
                        typeCheck

                target : Maybe Code.Fields.Target
                target =
                    fieldSearch model
            in
            -- After the module shown is checked.
            if target == Nothing || TypeCheck.isChecked name editor.revision checked then
                TypeCheck.searchFrame (searchText uiState model)
                    (moduleNames model |> List.filter shownModule)
                    target
                    checked
                    |> Tuple.mapSecond (\searchJobs -> checkJobs ++ searchJobs)

            else
                ( checked, checkJobs )

        _ ->
            ( typeCheck, [] )


{-| Each module's text for a look for a field's uses: the module shown's as it is in the
text box.
-}
searchText : Ui.Model UiId -> Model -> String -> Maybe String
searchText uiState model module_ =
    if Just module_ == model.module_ then
        Just (Formatter.flat (CodeEditor.text (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState)))

    else
        checkedText model module_


{-| A worker's answer to a type check job (`typeCheckFrame`'s), with that id.
-}
typeCheckAnswer :
    String
    -> Result String TypeCheck.Run.Checked
    -> Ui.Model UiId
    -> Model
    -> TypeCheck.TypeCheckCache
    -> TypeCheck.TypeCheckCache
typeCheckAnswer id result uiState model typeCheck =
    TypeCheck.answer
        (\module_ text -> searchText uiState model module_ == Just text || checkedText model module_ == Just text)
        id
        result
        typeCheck


{-| A worker's answer to a job with the code rules (`typeCheckFrame`'s), with that id.
-}
rulesAnswer : String -> Result String TypeCheck.Run.RulesChecked -> TypeCheck.TypeCheckCache -> TypeCheck.TypeCheckCache
rulesAnswer =
    TypeCheck.rulesAnswer


{-| The field whose uses the usages panel shows, if it shows a field's: its `name` is the
type alias's and the field's, `Model.count` (no other name has a dot), and what was found
is kept by the type check (TypeCheck.search), not in `found`.
-}
fieldSearch : Model -> Maybe Code.Fields.Target
fieldSearch model =
    Maybe.andThen fieldTarget model.usages


fieldTarget : Code.Types.UsageList -> Maybe Code.Fields.Target
fieldTarget usages =
    case String.split "." usages.name of
        [ alias, field ] ->
            Just { module_ = usages.module_, alias = alias, field = field }

        _ ->
            Nothing


{-| The usages the panel shows: for a field's, what the type check found so far, and how
far it got.
-}
shownUsages : TypeCheck.TypeCheckCache -> Code.Types.UsageList -> ( Code.Types.UsageList, Maybe TypeCheck.Search )
shownUsages typeCheck usages =
    case TypeCheck.search typeCheck of
        Just searching ->
            if fieldTarget usages == Just searching.target then
                ( { usages | found = searching.found }, Just searching )

            else
                ( usages, Nothing )

        Nothing ->
            ( usages, Nothing )


{-| Whether the panel with the type check's problems shows under the code: whenever a
module's code shows, so the code's height doesn't change as problems come and go.
-}
problemsShown : Model -> Bool
problemsShown model =
    codeShown model && model.module_ /= Nothing


{-| How tall the problems panel is, with the gap above it.
-}
problemsPanelHeight : Int
problemsPanelHeight =
    Coord.yRaw (Ui.size (problemsPanel (Units.ui 600) 0 Nothing)) + gap


problemsPanelLines : Int
problemsPanelLines =
    6


{-| The problems the last check of the module found: the one on the cursor's `line` (from
0), or the first after it, or the first, in full, and how many there are. The message
scrolls when it is longer than the panel.
-}
problemsPanel : Quantity Int Units.UiPixels -> Int -> Maybe TypeCheck.Check -> Ui.Element UiId
problemsPanel width line checked =
    let
        mono color text =
            { text = text, color = color, font = Sprite.Mono, decorations = [], link = Nothing }

        problems : List TypeCheck.Problem
        problems =
            Maybe.map .problems checked |> Maybe.withDefault []

        count : Int
        count =
            List.length problems

        -- The first problem that ends on or after the cursor's line, else the first.
        shown : Maybe ( Int, TypeCheck.Problem )
        shown =
            case List.filter (\( _, problem ) -> problem.endLine >= line + 1) (List.indexedMap Tuple.pair problems) of
                first :: _ ->
                    Just first

                [] ->
                    List.head (List.indexedMap Tuple.pair problems)

        segments =
            case shown of
                Just ( index, problem ) ->
                    [ mono Color.errorColor problem.title
                    , mono Color.dimTextColor
                        ("  line "
                            ++ String.fromInt problem.startLine
                            ++ (if count > 1 then
                                    "  (" ++ String.fromInt (index + 1) ++ " of " ++ String.fromInt count ++ ")"

                                else
                                    ""
                               )
                            ++ "  F2 goes to the next"
                            ++ "\n\n"
                        )
                    , mono Color.textColor problem.message
                    ]

                Nothing ->
                    [ mono Color.dimTextColor
                        (case checked of
                            Just _ ->
                                "The last check found no problems."

                            Nothing ->
                                "Problems the type check finds show here."
                        )
                    ]
    in
    Ui.viewport
        { id = UiId.Code Code.Types.ProblemsViewport, viewportHeight = Units.ui (problemsPanelLines * lineHeight) }
        (Ui.elWithId
            (UiId.Code Code.Types.NextProblem)
            { pad = Ui.padXY 4 0, style = Ui.NoBorderOrFill }
            (Ui.left
                (width |> Quantity.minus (Units.ui 10))
                (Ui.customTextWrapped Sprite.Small (width |> Quantity.minus (Units.ui 24)) segments)
            )
        )


{-| Puts the cursor at the next problem after it that the last check of the module found, or
the one before it, wrapping around. The code keeps (or gets) the focus.
-}
goToProblem : Bool -> CodeEditor.Style -> TypeCheck.TypeCheckCache -> Model -> Ui.Model UiId -> Ui.Model UiId
goToProblem forward boxStyle typeCheck model uiState =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        ( line, column ) =
            CodeEditor.cursorLineAndColumn editor

        cursor : ( Int, Int )
        cursor =
            ( line + 1, column + 1 )

        places : List ( Int, Int )
        places =
            model.module_
                |> Maybe.andThen (\name -> TypeCheck.latest name typeCheck)
                |> Maybe.map .problems
                |> Maybe.withDefault []
                |> List.map (\problem -> ( problem.startLine, problem.startColumn ))
                |> List.sort

        found : Maybe ( Int, Int )
        found =
            if forward then
                List.filter (\place -> place > cursor) places ++ places |> List.head

            else
                List.filter (\place -> place < cursor) places
                    |> (\before -> List.reverse (places ++ before))
                    |> List.head
    in
    (case found of
        Just ( problemLine, problemColumn ) ->
            let
                starts : Array Int
                starts =
                    lineStarts (CodeEditor.text editor)

                position : Int
                position =
                    offsetOf starts ( problemLine, problemColumn )
            in
            Ui.insertElement
                (UiId.Code Code.Types.Input)
                (Ui.CodeEditorState (CodeEditor.select boxStyle position position editor))
                uiState

        Nothing ->
            uiState
    )
        |> Ui.setFocus (Just (UiId.Code Code.Types.Input))


{-| Whether the usages of a definition show under the code: only over the code of a
module.
-}
usagesShown : Model -> Bool
usagesShown model =
    model.usages /= Nothing && codeShown model && model.module_ /= Nothing


{-| How tall the usages' panel is, and what it takes from the code's height with the gap
above it.
-}
usagesPanelHeight : Int
usagesPanelHeight =
    Coord.yRaw (Ui.size (usagesPanel (Units.ui 600) ( { module_ = "", name = "", found = [] }, Nothing ))) + gap


{-| Where a definition is used, one use to a line (a button that goes there), and a button
to hide them. Lines are cut off where the panel ends.
-}
usagesPanel : Quantity Int Units.UiPixels -> ( Code.Types.UsageList, Maybe TypeCheck.Search ) -> Ui.Element UiId
usagesPanel width ( usages, searching ) =
    let
        found : Int
        found =
            List.length usages.found

        characterWidth : Int
        characterWidth =
            Coord.xRaw (Sprite.textSize Sprite.Small Sprite.Mono "x")

        -- What the viewport's outline, a button's border and padding and the scroll bar
        -- take of the width.
        fits : Int
        fits =
            (Quantity.unwrap width - 2 - 2 * 6 - 2 * 2 - 8) // characterWidth

        mono color text =
            { text = text, color = color, font = Sprite.Mono, decorations = [], link = Nothing }

        row index usage =
            let
                place : String
                place =
                    usage.module_ ++ ":" ++ String.fromInt (usage.line + 1) ++ "  "
            in
            Ui.button
                { id = UiId.Code (Code.Types.UsageButton index), pad = Ui.padXY 6 2 }
                (Ui.customText
                    Sprite.Small
                    [ mono Color.dimTextColor (String.left fits place)
                    , mono Color.textColor (String.left (fits - String.length place) usage.text)
                    ]
                )

        rowHeight : Int
        rowHeight =
            lineHeight + 8

        title : String
        title =
            "Used "
                ++ String.fromInt found
                ++ (if found == 1 then
                        " time: "

                    else
                        " times: "
                   )
                ++ usages.module_
                ++ "."
                ++ usages.name
                ++ (case searching of
                        Just { pending, done, total, skipped } ->
                            (if List.isEmpty pending then
                                ""

                             else
                                " (looked in " ++ String.fromInt done ++ " of " ++ String.fromInt total ++ " modules)"
                            )
                                ++ (if skipped > 0 then
                                        " (" ++ String.fromInt skipped ++ " modules with errors not looked in)"

                                    else
                                        ""
                                   )

                        Nothing ->
                            ""
                   )
    in
    Ui.column
        gap
        [ Ui.leftAndRight
            width
            (Ui.customText
                Sprite.Small
                [ { text = title
                  , color = Color.textColor
                  , font = Sprite.Sans Sprite.Regular
                  , decorations = []
                  , link = Nothing
                  }
                ]
            )
            (Ui.button { id = UiId.Code Code.Types.UsagesCloseButton, pad = Ui.padXY 6 3 } (Ui.text "Close"))
        , Ui.viewport
            { id = UiId.Code Code.Types.UsagesViewport, viewportHeight = Units.ui (5 * rowHeight) }
            (Ui.column 4 (List.indexedMap row usages.found))
        ]


moduleButtonPadding : Ui.Padding
moduleButtonPadding =
    Ui.padXY 6 3


moduleButton : Maybe String -> SeqDict String Code.Module.Module -> String -> String -> Ui.Element UiId
moduleButton open saved name last2 =
    Ui.button
        { id = UiId.Code (Code.Types.ModuleButton name), pad = moduleButtonPadding }
        (moduleLabel open saved name last2)


moduleLabel : Maybe String -> SeqDict String Code.Module.Module -> String -> String -> Ui.Element UiId
moduleLabel open saved name last2 =
    Ui.customText
        Sprite.Small
        [ { text = last2
          , color =
                if isEdited name saved then
                    Color.successColor

                else
                    Color.textColor
          , font = Sprite.Sans Sprite.Regular
          , decorations =
                if open == Just name then
                    [ Sprite.Underline ]

                else
                    []
          , link = Nothing
          }
        ]


{-| The height of the search's box under the list of modules.
-}
moduleSearchInputHeight : Int
moduleSearchInputHeight =
    Coord.yRaw
        (Ui.size
            (Ui.textInput
                { id = UiId.Code Code.Types.ModuleSearchInput
                , style =
                    { font = Sprite.Sans Sprite.Regular
                    , fontSize = Sprite.Small
                    , width = Units.ui 100
                    , masked = False
                    }
                , isValid = True
                }
            )
        )


{-| The search's results in place of the tree of modules, the one Enter opens (`selected`)
marked.
-}
moduleSearchList : Maybe String -> Code.Types.Files -> ( Int, String ) -> Ui.Element UiId
moduleSearchList open files ( selected, typed ) =
    let
        saved : SeqDict String Code.Module.Module
        saved =
            files.saved

        results : List String
        results =
            moduleSearchResults typed files
    in
    Ui.column
        -2
        (List.indexedMap
            (\n name ->
                if n == selected then
                    let
                        look : Ui.Style
                        look =
                            Ui.BorderAndFill
                                { borderWidth = 2
                                , borderColor = Color.focusedUiColor
                                , fillColor = Color.highlightColor
                                }
                    in
                    Ui.customButton
                        { id = UiId.Code (Code.Types.ModuleButton name)
                        , pad = moduleButtonPadding
                        , inFront = []
                        , style = look
                        , borderAndFillFocus = look
                        }
                        (moduleLabel open saved name (fitInSidebar name))

                else
                    moduleButton open saved name (fitInSidebar name)
            )
            results
        )
        |> Ui.el { pad = { left = 8, right = 0, top = 8, bottom = 8 }, style = Ui.NoBorderOrFill }


{-| A module's name as long as fits in the list's width: the first words go (as "...Migrate.Local")
when it is too long.
-}
fitInSidebar : String -> String
fitInSidebar name =
    let
        fits : String -> Bool
        fits label =
            Coord.xRaw (Ui.size (moduleButton Nothing SeqDict.empty "" label)) <= sidebarWidth - 8 - 6

        shorten : List String -> String
        shorten words =
            case words of
                _ :: rest ->
                    if List.isEmpty rest then
                        String.join "." words

                    else if fits ("..." ++ String.join "." rest) then
                        "..." ++ String.join "." rest

                    else
                        shorten rest

                [] ->
                    name
    in
    if fits name then
        name

    else
        shorten (String.split "." name)


{-| How far apart the rows of the list of modules are.
-}
modulesListRowHeight : Int
modulesListRowHeight =
    27


modulesList : Maybe String -> Code.Types.Files -> Ui.Element UiId
modulesList open files =
    modulesListHelper [] open files.saved (moduleNameTree (List.filter shownModule (moduleNamesOf files)))
        |> Ui.el { pad = { left = 8, right = 0, top = 8, bottom = 8 }, style = Ui.NoBorderOrFill }


{-| The modules beside the code, one under another, to pick the one to read or change
(`open` is the one shown, if any).
-}
modulesListHelper : List String -> Maybe String -> SeqDict String Code.Module.Module -> ModuleTree -> Ui.Element UiId
modulesListHelper moduleName open saved (ModuleTree tree) =
    Ui.column
        -2
        (List.map
            (\( key, value ) ->
                let
                    name =
                        String.join "." (moduleName ++ [ key ])

                    content =
                        modulesListHelper
                            (moduleName ++ [ key ])
                            open
                            saved
                            value.children

                    contentTopPadding =
                        2
                in
                Ui.inFront
                    [ if value.isModule then
                        ( Coord.origin, moduleButton open saved name key )

                      else
                        ( Coord.origin, Ui.el { pad = moduleButtonPadding, style = Ui.NoBorderOrFill } (Ui.text key) )
                    , if value.children |> (\(ModuleTree a) -> SeqDict.isEmpty a) then
                        ( Coord.xy 0 modulesListRowHeight, content )

                      else
                        ( Coord.xy 0 modulesListRowHeight
                        , Ui.row
                            0
                            [ Ui.el
                                { pad =
                                    { left = 2
                                    , top = 0
                                    , bottom = Coord.yRaw (Ui.size content) - 13 - contentTopPadding
                                    , right = 0
                                    }
                                , style = Ui.FillOnly Color.outlineColor
                                }
                                Ui.empty
                                |> Ui.el
                                    { pad = { left = 12, top = contentTopPadding, bottom = 13, right = 12 }
                                    , style = Ui.NoBorderOrFill
                                    }
                            , content
                            ]
                        )
                    ]
            )
            (SeqDict.toList tree)
        )


{-| How wide the list of modules is: the widest name's button, and the viewport's frame.
-}
sidebarWidth : Int
sidebarWidth =
    Coord.xRaw (Ui.size (modulesList Nothing (filesOf init)))


{-| Which match the selection is, and how many there are: "3 of 15 matches", or just the
count when the selection isn't one of them, or "No matches". Nothing when the text box
searches for nothing (the find box is empty).
-}
matchCount : CodeEditor.Model -> String
matchCount editor =
    let
        count : Int
        count =
            CodeEditor.matchCount editor
    in
    if not (CodeEditor.isSearching editor) then
        ""

    else if count == 0 then
        "   No matches"

    else
        case CodeEditor.matchNumber editor of
            Just index ->
                "   " ++ String.fromInt index ++ " of " ++ String.fromInt count ++ " matches"

            Nothing ->
                "   " ++ String.fromInt count ++ " matches"


{-| The find and replace bar: two rows, each a box (as wide as is left) and its buttons.
-}
findBar : CodeEditor.Document.SearchOptions -> Quantity Int Units.UiPixels -> Ui.Element UiId
findBar options width =
    let
        button id caption =
            Ui.button { id = UiId.Code id, pad = Ui.padXY 6 3 } (Ui.text caption)

        checkbox : Code.Types.UiId -> Bool -> String -> Ui.Element UiId
        checkbox id isChecked caption =
            Ui.checkbox { id = UiId.Code id, pad = Ui.padXY 6 3, isChecked = isChecked } (Ui.text caption)

        findButtons : Ui.Element UiId
        findButtons =
            Ui.row
                8
                [ checkbox Code.Types.MatchCaseCheckbox options.matchCase "Match case"
                , checkbox Code.Types.WholeWordCheckbox options.wholeWord "Whole word"
                , button Code.Types.FindPreviousButton "Previous"
                , button Code.Types.FindNextButton "Next"
                , button Code.Types.FindCloseButton "Close"
                ]

        replaceButtons : Ui.Element UiId
        replaceButtons =
            Ui.row 8 [ button Code.Types.ReplaceButton "Replace", button Code.Types.ReplaceAllButton "Replace all" ]

        label : String -> Ui.Element UiId
        label text =
            Ui.left
                (Coord.x (Ui.size (Ui.text "Replace")))
                (Ui.text text)

        inputWidth : Int
        inputWidth =
            (Quantity.unwrap width - Coord.xRaw (Ui.size (label "Replace")) - Coord.xRaw (Ui.size findButtons) - 2 * 8)
                |> max 80
                |> min 400

        input id =
            Ui.textInput
                { id = UiId.Code id
                , style =
                    { font = Sprite.Sans Sprite.Regular
                    , fontSize = Sprite.Small
                    , width = Units.ui inputWidth
                    , masked = False
                    }
                , isValid = True
                }
    in
    Ui.column
        4
        [ Ui.row 8 [ label "Find", input Code.Types.FindInput, findButtons ]
        , Ui.row 8 [ label "Replace", input Code.Types.ReplaceInput, replaceButtons ]
        ]


{-| Whether the list of modules shows it: not the frozen copies of old versions (they
are only there for migrations), nor BuildInfo (the build writes it), but the migration
made here (`migrationNeeded`), which is there to be filled in.
-}
shownModule : String -> Bool
shownModule name =
    name == localMigration || (not (String.startsWith "Evergreen." name) && name /= "BuildInfo")


{-| The commit view: what a commit would hold and where it would go, the message, and how
the last commit went.
-}
commitView : Quantity Int Units.UiPixels -> Model -> Ui.Element UiId
commitView width model =
    let
        line color text =
            Ui.customTextWrapped
                Sprite.Small
                width
                [ { text = text, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing } ]

        where_ =
            if model.head.commit == Git.CommitHash.none then
                line Color.errorColor noCommitToStartFrom

            else
                line Color.dimTextColor
                    ("On top of commit "
                        ++ String.left 12 (Git.CommitHash.toString model.head.commit)
                        ++ (if model.head.branch == "" then
                                ", on a new branch."

                            else
                                ", pushed to "
                                    ++ model.head.branch
                                    ++ " (or to a new branch, if "
                                    ++ model.head.branch
                                    ++ " has moved on since)."
                           )
                    )

        status =
            case model.git.status of
                Code.Types.GitIdle ->
                    []

                Code.Types.GitWorking _ ->
                    [ line Color.textColor "Committing and pushing..." ]

                Code.Types.GitPushed commit branch ->
                    [ line
                        Color.successColor
                        ("Pushed commit " ++ String.left 12 (Git.CommitHash.toString commit) ++ " to " ++ branch ++ ".")
                    ]

                Code.Types.GitFailed step why ->
                    [ line Color.errorColor (step ++ " failed. " ++ why) ]
    in
    Ui.column 8
        ([ line Color.textColor
            ("Changed modules: "
                ++ String.join
                    ", "
                    (SeqDict.keys (modulesToCommit model) ++ List.map (\name -> name ++ " (removed)") model.removed)
            )
         , case newPictures model of
            [] ->
                Ui.empty

            paths ->
                line Color.textColor ("Pictures added to assets: " ++ String.join ", " paths)
         , case removedPictures model of
            [] ->
                Ui.empty

            paths ->
                line Color.textColor ("Pictures removed from assets: " ++ String.join ", " paths)
         , case unusedPictures model of
            [] ->
                Ui.empty

            names ->
                line Color.dimTextColor ("Left out, as code doesn't use them: " ++ String.join ", " names)
         , where_
         , case model.githubApiKey of
            Nothing ->
                Ui.column 8
                    [ line Color.errorColor "There's no GitHub token to push with yet."
                    , Ui.button
                        { id = UiId.Code Code.Types.SetTokenButton, pad = Ui.padXY 6 3 }
                        (Ui.text "Set one in the options")
                    ]

            Just _ ->
                Ui.empty
         , line Color.dimTextColor "Commit message"
         , Ui.textInput
            { id = UiId.Code Code.Types.MessageInput
            , style = { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = width, masked = False }
            , isValid = True
            }
         , if gitWorking model.git then
            Ui.empty

           else
            Ui.button
                { id = UiId.Code Code.Types.PushButton, pad = Ui.padXY 6 3 }
                (Ui.text "Push")
         ]
            ++ status
        )


{-| What shows instead of the code for the app's options: the GitHub token's box, with
"Save change" while what is in it is a new token (or nothing, which removes the saved one).
-}
optionsView : Quantity Int Units.UiPixels -> String -> Maybe GithubApiKey -> Ui.Element UiId
optionsView width typed saved =
    let
        inner : Quantity Int Units.UiPixels
        inner =
            width |> Quantity.minus (Units.ui 16)

        line : Color -> String -> Ui.Element UiId
        line color text =
            Ui.customTextWrapped
                Sprite.Small
                inner
                [ { text = text, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing } ]

        change : TokenBox
        change =
            tokenBox typed saved

        saveButton : Ui.Element UiId
        saveButton =
            Ui.button { id = UiId.Code Code.Types.SaveTokenButton, pad = Ui.padXY 6 3 } (Ui.text "Save change")
    in
    Ui.left width
        (Ui.el
            { pad = Ui.padXY 8 8, style = Ui.NoBorderOrFill }
            (Ui.column 8
                [ line Color.dimTextColor "GitHub token (a fine-grained one that can only write the contents of Elm-OS)"
                , Ui.textInput
                    { id = UiId.Code Code.Types.TokenInput
                    , style =
                        { font = Sprite.Sans Sprite.Regular
                        , fontSize = Sprite.Small
                        , width = inner
                        , masked = False
                        }
                    , isValid = change /= NotAToken
                    }
                , case change of
                    AsSaved ->
                        if saved == Nothing then
                            line Color.dimTextColor "No token is saved."

                        else
                            line Color.successColor "Saved."

                    NewToken _ ->
                        saveButton

                    Emptied ->
                        Ui.column 8 [ line Color.textColor "Saving removes the saved token.", saveButton ]

                    NotAToken ->
                        line Color.errorColor "That isn't a GitHub token: they start with github_pat_ or ghp_."
                ]
            )
        )


{-| What a commit would change, module by module: the saved modules against the head commit's.
`drawings` is the module of pictures as it would be committed, without the ones left out.
-}
commitChanges :
    Int
    -> Maybe String
    -> SeqDict String Code.Module.Module
    -> List String
    -> SeqDict String Code.Module.Module
    -> Ui.Element UiId
commitChanges width drawings saved removed headFiles =
    Ui.column2 2
        ((SeqDict.toList saved
            |> List.filter (\( name, _ ) -> not (isLocalMigrationModule name))
            |> List.sortBy Tuple.first
            |> List.concatMap
                (\( name, module_ ) ->
                    let
                        before : Maybe String
                        before =
                            SeqDict.get name headFiles |> Maybe.map Code.Module.text

                        text : String
                        text =
                            if name == drawingsModuleName then
                                drawings |> Maybe.withDefault (Maybe.withDefault "" before)

                            else
                                Code.Module.text module_
                    in
                    if before == Just text then
                        []

                    else
                        DiffView.file name
                            (if before == Nothing then
                                "added"

                             else
                                "modified"
                            )
                            (String.join "\n" (Git.Diff.diff (Maybe.withDefault "" before) text))
                )
         )
            ++ (List.sort removed
                    |> List.concatMap
                        (\name ->
                            case SeqDict.get name headFiles of
                                Just before ->
                                    DiffView.file
                                        name
                                        "removed"
                                        (String.join "\n" (Git.Diff.diff (Code.Module.text before) ""))

                                Nothing ->
                                    []
                        )
               )
        )
        { width = Just width, height = Nothing }



-- THE ALT+ENTER MENU


{-| What the menu can do with a declaration.
-}
type Action
    = Annotate
      -- Not one that changes the code: the running program's calls of the function (Replay.elm).
    | FindRecentCalls
    | Move
    | Rename
      -- Exposing it from its module, with its variants (a custom type's) or without.
    | Expose Bool
    | Unexpose
      -- Adding the function for a type to the migration made here.
    | WriteMigration


{-| What the menu offers to do with a declaration, in order (ActionButton's numbers): a type
annotation first for a function without one, as that's what it's most likely opened for.
-}
actionsFor : CodeEditor.Model -> Code.Types.Actions -> List Action
actionsFor editor actions =
    (if actions.unannotated then
        [ Annotate, Move, Rename ]

     else
        [ Move, Rename ]
    )
        ++ (if
                SeqDict.member actions.module_ runningSource
                    && String.toLower (String.left 1 actions.declaration)
                    == String.left 1 actions.declaration
            then
                [ FindRecentCalls ]

            else
                []
           )
        ++ exposeActions editor actions.declaration
        ++ (if actions.module_ == localMigration then
                [ WriteMigration ]

            else
                []
           )


{-| What can change about how the module exposes `name` (nothing while it exposes
everything with `exposing (..)`).
-}
exposeActions : CodeEditor.Model -> String -> List Action
exposeActions editor name =
    case CodeEditor.exposed editor of
        CodeEditor.Header.ExposingAll ->
            []

        CodeEditor.Header.ExposingNames names ->
            let
                customType : Bool
                customType =
                    CodeEditor.declaresCustomType name editor
            in
            if List.member ( name, True ) names then
                [ Expose False, Unexpose ]

            else if List.member ( name, False ) names then
                if customType then
                    [ Expose True, Unexpose ]

                else
                    [ Unexpose ]

            else if customType then
                [ Expose False, Expose True ]

            else
                [ Expose False ]


actionLabel : CodeEditor.Model -> String -> Action -> String
actionLabel editor declaration action =
    case action of
        Expose False ->
            if exposesVariants editor declaration then
                "Expose " ++ declaration ++ " without its variants"

            else
                "Expose " ++ declaration

        Expose True ->
            "Expose " ++ declaration ++ " with its variants"

        Unexpose ->
            "Stop exposing " ++ declaration

        Annotate ->
            "Add type annotation"

        FindRecentCalls ->
            "Find its recent calls"

        Move ->
            "Move " ++ declaration ++ " to another module…"

        Rename ->
            "Rename " ++ declaration ++ "…"

        WriteMigration ->
            "Write a type's migration function…"


{-| Whether the module exposes custom type `name` with its variants.
-}
exposesVariants : CodeEditor.Model -> String -> Bool
exposesVariants editor name =
    case CodeEditor.exposed editor of
        CodeEditor.Header.ExposingAll ->
            True

        CodeEditor.Header.ExposingNames names ->
            List.member ( name, True ) names


{-| The menu, if it shows: only over the code of the module it was opened in.
-}
shownActions : Model -> Maybe Code.Types.Actions
shownActions model =
    case model.actions of
        Just actions ->
            if model.module_ == Just actions.module_ && codeShown model then
                Just actions

            else
                Nothing

        Nothing ->
            Nothing


closeActions : Model -> Model
closeActions model =
    { model | actions = Nothing }


{-| Alt+Enter in the code: the menu of what can be done with the top level declaration
the cursor is on.
-}
openActions : Ui.Model UiId -> Model -> Model
openActions uiState model =
    case model.module_ of
        Just name ->
            let
                editor : CodeEditor.Model
                editor =
                    Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

                ( line, _ ) =
                    CodeEditor.cursorLineAndColumn editor
            in
            { model
                | actions =
                    Just
                        (case Code.Move.declarationAt line (CodeEditor.text editor) of
                            Just declaration ->
                                { module_ = name
                                , declaration = declaration.name
                                , unannotated = declaration.unannotated
                                , step = Code.Types.ChoosingAction 0
                                }

                            Nothing ->
                                { module_ = name
                                , declaration = ""
                                , unannotated = False
                                , step =
                                    Code.Types.ActionMessage
                                        False
                                        "Alt+Enter works on a top level function, type or type alias, in a module that parses."
                                }
                        )
            }

        Nothing ->
            model


{-| A key in the code while the menu shows, before the code gets it: Up and Down pick an
action, Enter does it and Escape closes the menu. Nothing for other keys: they close the
menu and go on to the code.
-}
actionsKey :
    CodeEditor.Style
    -> TypeCheck.TypeCheckCache
    -> Keyboard.Key
    -> Ui.Model UiId
    -> Model
    -> Maybe ( Model, Ui.Model UiId )
actionsKey boxStyle typeCheck key uiState model =
    case shownActions model of
        Just actions ->
            case actions.step of
                Code.Types.ChoosingAction selected ->
                    case key of
                        Keyboard.ArrowUp ->
                            Just
                                ( { model
                                    | actions =
                                        Just
                                            { actions | step = Code.Types.ChoosingAction (max 0 (selected - 1)) }
                                  }
                                , uiState
                                )

                        Keyboard.ArrowDown ->
                            Just
                                ( { model
                                    | actions =
                                        Just
                                            { actions
                                                | step =
                                                    Code.Types.ChoosingAction
                                                        (min
                                                            (List.length
                                                                (actionsFor
                                                                    (Ui.getCodeEditor
                                                                        (UiId.Code Code.Types.Input)
                                                                        uiState
                                                                    )
                                                                    actions
                                                                )
                                                                - 1
                                                            )
                                                            (selected + 1)
                                                        )
                                            }
                                  }
                                , uiState
                                )

                        Keyboard.Enter ->
                            Just (doAction boxStyle typeCheck selected uiState model)

                        Keyboard.Escape ->
                            Just ( { model | actions = Nothing }, uiState )

                        _ ->
                            Nothing

                Code.Types.ChoosingModule _ _ ->
                    Nothing

                Code.Types.Renaming ->
                    Nothing

                Code.Types.WritingMigration _ _ ->
                    Nothing

                Code.Types.ActionMessage _ _ ->
                    case key of
                        Keyboard.Enter ->
                            Just ( { model | actions = Nothing }, uiState )

                        Keyboard.Escape ->
                            Just ( { model | actions = Nothing }, uiState )

                        _ ->
                            Nothing

        Nothing ->
            Nothing


{-| The menu's button `index`: an action (actionsFor), or a type's old and new name to write its
migration function for.
-}
doAction : CodeEditor.Style -> TypeCheck.TypeCheckCache -> Int -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
doAction boxStyle typeCheck index uiState model =
    case shownActions model of
        Just actions ->
            case migrationRename index actions of
                Just types ->
                    runMigration boxStyle types actions uiState model

                Nothing ->
                    doDeclarationAction boxStyle typeCheck index uiState model

        Nothing ->
            ( model, uiState )


doDeclarationAction :
    CodeEditor.Style
    -> TypeCheck.TypeCheckCache
    -> Int
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
doDeclarationAction boxStyle typeCheck index uiState model =
    case shownActions model of
        Just actions ->
            case
                List.drop index (actionsFor (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState) actions)
                    |> List.head
            of
                Just Annotate ->
                    annotate boxStyle typeCheck actions uiState model

                Just (Expose withVariants) ->
                    expose boxStyle (Just withVariants) actions uiState model

                Just Unexpose ->
                    expose boxStyle Nothing actions uiState model

                Just FindRecentCalls ->
                    -- `callsAskedFor` comes before this.
                    ( model, uiState )

                Just Move ->
                    startMove actions uiState model

                Just Rename ->
                    startRename actions uiState model

                Just WriteMigration ->
                    startMigration actions uiState model

                Nothing ->
                    ( model, uiState )

        Nothing ->
            ( model, uiState )


{-| "Add type annotation": writes the type the type check worked out above the declaration
(Code.Annotate), with imports of any modules it names that aren't imported yet, as a change
to the text in the box (one to undo), not saved. It needs the check of the text as it is,
without type errors.
-}
annotate :
    CodeEditor.Style
    -> TypeCheck.TypeCheckCache
    -> Code.Types.Actions
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
annotate boxStyle typeCheck actions uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        problem : String -> ( Model, Ui.Model UiId )
        problem text =
            ( { model | actions = Just { actions | step = Code.Types.ActionMessage False text } }, uiState )
    in
    case TypeCheck.latest actions.module_ typeCheck of
        Just checked ->
            if checked.revision /= editor.revision then
                problem "The type check hasn't caught up with the latest changes yet. Try again in a moment."

            else
                case Dict.get actions.declaration checked.inferred of
                    Just inferred ->
                        ( { model | actions = Nothing }
                        , Ui.insertElement (UiId.Code Code.Types.Input)
                            (Ui.CodeEditorState
                                (CodeEditor.insertAtLines boxStyle (Code.Annotate.insertions inferred) editor)
                            )
                            (Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState)
                        )

                    Nothing ->
                        if List.isEmpty checked.problems then
                            problem ("The type check didn't work out the type of " ++ actions.declaration ++ ".")

                        else
                            problem
                                ("The type of "
                                    ++ actions.declaration
                                    ++ " can't be worked out while the module has problems. Fix them first."
                                )

        Nothing ->
            problem "The type check hasn't finished yet. Try again in a moment."


{-| "Expose" and "Stop exposing": changes the `module` line's exposing list, which the box
hides, as a change to the text in the box (one to undo), not saved. `Nothing` stops
exposing it; `Just withVariants` exposes it, a custom type with its variants or without.
-}
expose : CodeEditor.Style -> Maybe Bool -> Code.Types.Actions -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
expose boxStyle exposure actions uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
    in
    case CodeEditor.exposed editor of
        CodeEditor.Header.ExposingNames names ->
            let
                others : List ( String, Bool )
                others =
                    List.filter (\( n, _ ) -> n /= actions.declaration) names

                items : List ( String, Bool )
                items =
                    case exposure of
                        Just withVariants ->
                            if List.any (\( n, _ ) -> n == actions.declaration) names then
                                List.map
                                    (\( n, v ) ->
                                        if n == actions.declaration then
                                            ( n, withVariants )

                                        else
                                            ( n, v )
                                    )
                                    names

                            else
                                names ++ [ ( actions.declaration, withVariants ) ]

                        Nothing ->
                            others
            in
            if List.isEmpty items then
                ( { model
                    | actions =
                        Just
                            { actions
                                | step =
                                    Code.Types.ActionMessage
                                        False
                                        "A module has to expose something, so it can't stop exposing its last name."
                            }
                  }
                , uiState
                )

            else
                ( { model | actions = Nothing }
                , Ui.insertElement (UiId.Code Code.Types.Input)
                    (Ui.CodeEditorState
                        (CodeEditor.replaceAll
                            boxStyle
                            (CodeEditor.Header.withExposing items (CodeEditor.text editor))
                            editor
                        )
                    )
                    (Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState)
                )

        CodeEditor.Header.ExposingAll ->
            ( model, uiState )


{-| "Rename": a box with the name in it, all selected, so typing replaces it.
-}
startRename : Code.Types.Actions -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
startRename actions uiState model =
    let
        name : String
        name =
            actions.declaration
    in
    ( { model | actions = Just { actions | step = Code.Types.Renaming } }
    , uiState
        |> Ui.insertElement
            (UiId.Code Code.Types.RenameInput)
            (Ui.TextInputState
                { current = { text = name, cursorPosition = String.length name, cursorSize = -(String.length name) }
                , undoHistory = []
                , redoHistory = []
                , lastClick = Nothing
                }
            )
        |> Ui.setFocus (Just (UiId.Code Code.Types.RenameInput))
    )


{-| A key in the box for the new name, before the box gets it: Enter renames, Escape closes
the menu. Nothing for the others, which type in the box.
-}
renameKey : CodeEditor.Style -> Keyboard.Key -> Ui.Model UiId -> Model -> Maybe ( Model, Ui.Model UiId )
renameKey boxStyle key uiState model =
    case shownActions model of
        Just actions ->
            case key of
                Keyboard.Enter ->
                    Just (runRename boxStyle actions uiState model)

                Keyboard.Escape ->
                    Just ( { model | actions = Nothing }, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState )

                _ ->
                    Nothing

        Nothing ->
            Just ( model, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState )


{-| Renames the menu's declaration to what is typed (Code.Tree), in every module
that uses it, saving them all. As with a move, the open module's new text shows in the box.
-}
runRename : CodeEditor.Style -> Code.Types.Actions -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
runRename boxStyle actions uiState model =
    let
        newName : String
        newName =
            String.trim (inputText Code.Types.RenameInput uiState)
    in
    runShared
        boxStyle
        actions
        (Code.Undo.Renamed { module_ = actions.module_, from = actions.declaration, to = newName })
        (\changed -> "Renamed " ++ actions.declaration ++ " to " ++ newName ++ hereAndIn actions.module_ changed)
        uiState
        model


{-| "Write a type's migration function": a box for the type's name, with the name of the
migration function the cursor is on, if it is on one.
-}
startMigration : Code.Types.Actions -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
startMigration actions uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        name : String
        name =
            case Code.Index.wordAt editor.cursorPosition (CodeEditor.text editor) of
                Just word ->
                    if String.startsWith "migrate_" word.name then
                        word.name

                    else
                        ""

                Nothing ->
                    ""
    in
    ( { model | actions = Just { actions | step = Code.Types.WritingMigration "" [] } }
    , uiState
        |> Ui.insertElement
            (UiId.Code Code.Types.MigrationTypeInput)
            (Ui.TextInputState
                { current = { text = name, cursorPosition = String.length name, cursorSize = -(String.length name) }
                , undoHistory = []
                , redoHistory = []
                , lastClick = Nothing
                }
            )
        |> Ui.setFocus (Just (UiId.Code Code.Types.MigrationTypeInput))
    )


{-| A key in the box for the type to write a migration function for, before the box gets it:
Enter writes it, Escape closes the menu. Nothing for the others, which type in the box.
-}
migrationTypeKey : CodeEditor.Style -> Keyboard.Key -> Ui.Model UiId -> Model -> Maybe ( Model, Ui.Model UiId )
migrationTypeKey boxStyle key uiState model =
    case shownActions model of
        Just actions ->
            case key of
                Keyboard.Enter ->
                    Just
                        (runMigration
                            boxStyle
                            (String.words (inputText Code.Types.MigrationTypeInput uiState))
                            actions
                            uiState
                            model
                        )

                Keyboard.Escape ->
                    Just ( { model | actions = Nothing }, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState )

                _ ->
                    Nothing

        Nothing ->
            Just ( model, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState )


{-| The old and new name on the menu's button `index`, while it offers those.
-}
migrationRename : Int -> Code.Types.Actions -> Maybe (List String)
migrationRename index actions =
    case actions.step of
        Code.Types.WritingMigration _ renames ->
            List.drop index renames |> List.head |> Maybe.map (\( old, new ) -> [ old, new ])

        Code.Types.ChoosingAction _ ->
            Nothing

        Code.Types.ChoosingModule _ _ ->
            Nothing

        Code.Types.Renaming ->
            Nothing

        Code.Types.ActionMessage _ _ ->
            Nothing


{-| Adds the migration function for a type (its name, or its old and new one) to the migration
made here, as `make migration <type>` does (WireGen.Generate.migrationOf). When that can't be
done the box stays, with why, to type another name in or pick one it could have been.
-}
runMigration :
    CodeEditor.Style
    -> List String
    -> Code.Types.Actions
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
runMigration boxStyle types actions uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        file : String -> String -> WireGen.Generate.SourceFile
        file name text =
            { path = String.replace "." "/" name ++ ".elm", source = text }

        files : List WireGen.Generate.SourceFile
        files =
            file actions.module_ (CodeEditor.text editor)
                :: (moduleNames model
                        |> List.filter isLocalCopy
                        |> List.filterMap (\name -> moduleText name model |> Maybe.map (file name))
                   )
    in
    case WireGen.Generate.migrationOf { migration = actions.module_, model = "Main.Model", types = types } files of
        Ok { source, added, moved } ->
            applyChanges
                boxStyle
                actions
                (\_ -> Ok [ ( actions.module_, source ) ])
                (\_ ->
                    "Added "
                        ++ namesList (shortList added)
                        ++ " at the end."
                        ++ (case moved of
                                Just { old, new, guessed } ->
                                    " "
                                        ++ new
                                        ++ " was "
                                        ++ old
                                        ++ (if guessed then
                                                ", as a guess: check it, then delete the Unimplemented."

                                            else
                                                "."
                                           )

                                Nothing ->
                                    ""
                           )
                )
                uiState
                model

        Err { text, renames } ->
            ( { model | actions = Just { actions | step = Code.Types.WritingMigration text renames } }, uiState )


{-| "Move to another module": asks which module, offering the module's own name and a dot
to go on typing.
-}
startMove : Code.Types.Actions -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
startMove actions uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        start : String
        start =
            actions.module_ ++ "."
    in
    case Code.Move.movesWith actions.declaration (CodeEditor.text editor) of
        Ok others ->
            ( { model | actions = Just { actions | step = Code.Types.ChoosingModule 0 others } }
            , uiState
                |> Ui.insertElement
                    (UiId.Code Code.Types.MoveTargetInput)
                    (Ui.TextInputState
                        { current = { text = start, cursorPosition = String.length start, cursorSize = 0 }
                        , undoHistory = []
                        , redoHistory = []
                        , lastClick = Nothing
                        }
                    )
                |> Ui.setFocus (Just (UiId.Code Code.Types.MoveTargetInput))
            )

        Err problem ->
            ( { model | actions = Just { actions | step = Code.Types.ActionMessage False problem } }, uiState )


{-| What is typed in the module search's box.
-}
moduleSearchText : Ui.Model UiId -> String
moduleSearchText uiState =
    inputText Code.Types.ModuleSearchInput uiState


{-| What is typed in the box for the module to move to.
-}
moveTargetText : Ui.Model UiId -> String
moveTargetText uiState =
    inputText Code.Types.MoveTargetInput uiState


{-| The modules the menu offers to move to, for what is typed: a new module of that name
first, when it is a name and there's no such module, then the modules whose names have
it in them (those starting with it first), up to `targetsShown` in all.
-}
moveTargets : String -> Code.Types.Actions -> Model -> List String
moveTargets typed actions model =
    let
        wanted : String
        wanted =
            String.trim typed

        query : String
        query =
            String.toLower wanted

        names : List String
        names =
            List.filter
                (\name -> shownModule name && name /= localMigration && name /= actions.module_)
                (moduleNames model)

        ( starting, containing ) =
            names
                |> List.filter (\name -> String.contains query (String.toLower name))
                |> List.partition (\name -> String.startsWith query (String.toLower name))

        new : List String
        new =
            if
                isModuleName wanted
                    && wanted
                    /= actions.module_
                    && not (isFrozen wanted || List.member wanted names)
            then
                [ wanted ]

            else
                []
    in
    List.take targetsShown (new ++ starting ++ containing)


targetsShown : Int
targetsShown =
    8


isModuleName : String -> Bool
isModuleName name =
    String.split "." name
        |> List.all
            (\part ->
                case String.uncons part of
                    Just ( first, rest ) ->
                        Char.isUpper first && String.all (\c -> Char.isAlphaNum c || c == '_') rest

                    Nothing ->
                        False
            )


{-| A key in the box for the module to move to, before the box gets it: Up and Down pick
a module from the list, Enter moves there and Escape closes the menu. Nothing for the
others, which type in the box (the first module listed is picked again).
-}
moveTargetKey : CodeEditor.Style -> Keyboard.Key -> Ui.Model UiId -> Model -> Maybe ( Model, Ui.Model UiId )
moveTargetKey boxStyle key uiState model =
    case shownActions model of
        Just actions ->
            case actions.step of
                Code.Types.ChoosingModule selected others ->
                    let
                        targets : List String
                        targets =
                            moveTargets (moveTargetText uiState) actions model

                        pick : Int -> Maybe ( Model, Ui.Model UiId )
                        pick n =
                            Just
                                ( { model | actions = Just { actions | step = Code.Types.ChoosingModule n others } }
                                , uiState
                                )
                    in
                    case key of
                        Keyboard.ArrowUp ->
                            pick (max 0 (selected - 1))

                        Keyboard.ArrowDown ->
                            pick (min (List.length targets - 1) (selected + 1) |> max 0)

                        Keyboard.Enter ->
                            case List.drop selected targets |> List.head of
                                Just target ->
                                    Just (runMove boxStyle target uiState model)

                                Nothing ->
                                    Just ( model, uiState )

                        Keyboard.Escape ->
                            Just
                                ( { model | actions = Nothing }
                                , Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState
                                )

                        _ ->
                            Nothing

                Code.Types.ChoosingAction _ ->
                    Nothing

                Code.Types.Renaming ->
                    Nothing

                Code.Types.WritingMigration _ _ ->
                    Nothing

                Code.Types.ActionMessage _ _ ->
                    Nothing

        Nothing ->
            Just ( model, Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState )


{-| After a key typed in the box for the module to move to: the first module listed is
the one Enter picks again.
-}
moveTargetTyped : Model -> Model
moveTargetTyped model =
    case model.actions of
        Just actions ->
            case actions.step of
                Code.Types.ChoosingModule _ others ->
                    { model | actions = Just { actions | step = Code.Types.ChoosingModule 0 others } }

                Code.Types.ChoosingAction _ ->
                    model

                Code.Types.Renaming ->
                    model

                Code.Types.WritingMigration _ _ ->
                    model

                Code.Types.ActionMessage _ _ ->
                    model

        Nothing ->
            model


{-| Moves the menu's declaration (and what goes with it) to module `target` (Code/Move.elm),
saving every module that changes. The open one's new text shows in the box, as saving
it would (one change to undo). The menu then says how it went.
-}
runMove : CodeEditor.Style -> String -> Ui.Model UiId -> Model -> ( Model, Ui.Model UiId )
runMove boxStyle target uiState model =
    case shownActions model of
        Just actions ->
            let
                others : List String
                others =
                    case actions.step of
                        Code.Types.ChoosingModule _ list ->
                            list

                        Code.Types.ChoosingAction _ ->
                            []

                        Code.Types.Renaming ->
                            []

                        Code.Types.WritingMigration _ _ ->
                            []

                        Code.Types.ActionMessage _ _ ->
                            []
            in
            runShared
                boxStyle
                actions
                (Code.Undo.Moved { name = actions.declaration, from = actions.module_, to = target })
                (\changed ->
                    let
                        alsoChanged : List String
                        alsoChanged =
                            List.filter (\name -> name /= actions.module_ && name /= target) changed
                    in
                    "Moved "
                        ++ namesList (actions.declaration :: others)
                        ++ " to "
                        ++ target
                        ++ (if List.isEmpty alsoChanged then
                                "."

                            else
                                ", and changed " ++ namesList alsoChanged ++ " to match."
                           )
                )
                uiState
                model

        Nothing ->
            ( model, uiState )


{-| Makes a change to several modules (a rename or a move), which any of them can undo in all.
The menu then says how it went (`message`, given the names of the changed modules).
-}
runShared :
    CodeEditor.Style
    -> Code.Types.Actions
    -> Code.Undo.Change
    -> (List String -> String)
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
runShared boxStyle actions change message uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        focused : Ui.Model UiId
        focused =
            Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState
    in
    case changeTexts change (allTexts actions.module_ editor model) of
        Ok changed ->
            let
                names : List String
                names =
                    List.map Tuple.first changed
            in
            { model
                | nextId = model.nextId + 1
                , shared = SeqDict.insert model.nextId { change = change, modules = names, undone = False } model.shared
                , confirmUndo = Nothing
                , actions = Just { actions | step = Code.Types.ActionMessage True (message names) }
            }
                |> withEditors
                    boxStyle
                    actions.module_
                    (changedEditors actions.module_ editor model.nextId changed model)
                    focused

        Err problem ->
            ( { model | actions = Just { actions | step = Code.Types.ActionMessage False problem } }, focused )


{-| Runs a change of many modules (`change`, given every module with its text: the open one
as it is in the box) and saves the modules it changes. The open one's new text shows in the
box (one change to undo). The menu then says how it went (`message`, given the names of the
modules changed), or what stopped it.
-}
applyChanges :
    CodeEditor.Style
    -> Code.Types.Actions
    -> (List ( String, String ) -> Result String (List ( String, String )))
    -> (List String -> String)
    -> Ui.Model UiId
    -> Model
    -> ( Model, Ui.Model UiId )
applyChanges boxStyle actions change message uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState

        textOf : String -> Maybe String
        textOf name =
            if name == actions.module_ then
                Just (CodeEditor.text editor)

            else
                moduleText name model

        modules : List ( String, String )
        modules =
            List.filterMap (\name -> textOf name |> Maybe.map (Tuple.pair name)) (moduleNames model)

        focused : Ui.Model UiId
        focused =
            Ui.setFocus (Just (UiId.Code Code.Types.Input)) uiState
    in
    case change modules of
        Ok changed ->
            let
                withSaved : Model
                withSaved =
                    List.foldl (\( name, text ) acc -> saveModule name text acc) model changed
            in
            ( { withSaved
                | actions =
                    Just
                        { actions | step = Code.Types.ActionMessage True (message (List.map Tuple.first changed)) }
              }
            , case List.filter (\( name, _ ) -> name == actions.module_) changed of
                ( _, text ) :: _ ->
                    Ui.insertElement
                        (UiId.Code Code.Types.Input)
                        (Ui.CodeEditorState (CodeEditor.replaceAll boxStyle text editor |> CodeEditor.markSaved))
                        focused

                [] ->
                    focused
            )

        Err problem ->
            ( { model | actions = Just { actions | step = Code.Types.ActionMessage False problem } }, focused )


{-| "a", "a and b", "a, b and c".
-}
namesList : List String -> String
namesList names =
    case List.reverse names of
        [] ->
            ""

        [ one ] ->
            one

        last :: rest ->
            String.join ", " (List.reverse rest) ++ " and " ++ last


{-| The menu, as big as it is: the declaration, then the actions, or the box for the
module to move to with the modules for what's typed in it, or how it went.
-}
actionsMenu : CodeEditor.Model -> String -> Code.Types.Actions -> Model -> Ui.Element UiId
actionsMenu editor typed actions model =
    let
        width : Quantity Int Units.UiPixels
        width =
            Units.ui menuWidth

        wrapped : Color -> String -> Ui.Element UiId
        wrapped color text =
            Ui.customTextWrapped
                Sprite.Small
                width
                [ { text = text, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing } ]

        -- The one Enter picks has the focus colour's border, as the keys move it.
        option : Code.Types.UiId -> Bool -> String -> Ui.Element UiId
        option id isSelected label =
            let
                look : Ui.Style
                look =
                    Ui.BorderAndFill
                        { borderWidth = 2
                        , borderColor =
                            if isSelected then
                                Color.focusedUiColor

                            else
                                Color.outlineColor
                        , fillColor =
                            if isSelected then
                                Color.highlightColor

                            else
                                Color.fillColor2
                        }
            in
            Ui.left width
                (Ui.customButton
                    { id = UiId.Code id, pad = Ui.padXY 6 3, inFront = [], style = look, borderAndFillFocus = look }
                    (Ui.text label)
                )

        content : List (Ui.Element UiId)
        content =
            case actions.step of
                Code.Types.ChoosingAction selected ->
                    wrapped Color.dimTextColor actions.declaration
                        :: List.indexedMap
                            (\n action ->
                                option
                                    (Code.Types.ActionButton n)
                                    (n == selected)
                                    (actionLabel editor actions.declaration action)
                            )
                            (actionsFor editor actions)

                Code.Types.ChoosingModule selected others ->
                    [ wrapped Color.dimTextColor ("Move " ++ actions.declaration ++ " to the module")
                    , Ui.textInput
                        { id = UiId.Code Code.Types.MoveTargetInput
                        , style =
                            { font = Sprite.Sans Sprite.Regular
                            , fontSize = Sprite.Small
                            , width = width
                            , masked = False
                            }
                        , isValid = True
                        }
                    ]
                        ++ (if List.isEmpty others then
                                []

                            else
                                [ wrapped
                                    Color.dimTextColor
                                    ("It takes " ++ namesList (shortList others) ++ " with it, as it uses them.")
                                ]
                           )
                        ++ List.indexedMap
                            (\n target ->
                                option (Code.Types.MoveTargetButton target)
                                    (n == selected)
                                    (if moduleText target model == Nothing then
                                        "New module " ++ target

                                     else
                                        target
                                    )
                            )
                            (moveTargets typed actions model)

                Code.Types.Renaming ->
                    [ wrapped Color.dimTextColor ("Rename " ++ actions.declaration ++ " to")
                    , Ui.textInput
                        { id = UiId.Code Code.Types.RenameInput
                        , style = { font = Sprite.Mono, fontSize = Sprite.Small, width = width, masked = False }
                        , isValid = True
                        }
                    , wrapped Color.dimTextColor "Enter renames it here and in every module that uses it."
                    ]

                Code.Types.WritingMigration problem renames ->
                    [ wrapped Color.dimTextColor "Write the migration function for the type"
                    , Ui.textInput
                        { id = UiId.Code Code.Types.MigrationTypeInput
                        , style = { font = Sprite.Mono, fontSize = Sprite.Small, width = width, masked = False }
                        , isValid = problem == ""
                        }
                    ]
                        ++ (if problem == "" then
                                [ wrapped
                                    Color.dimTextColor
                                    "Such as Ui.ElementState. For a type that was renamed or moved, its old name and then its new one."
                                ]

                            else
                                [ wrapped Color.errorColor problem ]
                           )
                        ++ List.indexedMap
                            (\n ( old, new ) -> option (Code.Types.ActionButton n) False (old ++ " to " ++ new))
                            renames

                Code.Types.ActionMessage succeeded text ->
                    [ wrapped
                        (if succeeded then
                            Color.successColor

                         else
                            Color.errorColor
                        )
                        text
                    , wrapped Color.dimTextColor "Enter or Escape closes this."
                    ]
    in
    Ui.el
        { pad = Ui.padXY 6 6
        , style = Ui.BorderAndFill { borderWidth = 1, borderColor = Color.highlightColor, fillColor = Color.fillColor }
        }
        (Ui.column 4 content)


{-| The text in the code changed: where that was a character being typed (or a deletion
while suggestions showed), what could follow it is worked out. Takes the type check.
-}
suggestionsTyped : TypeCheck.TypeCheckCache -> Ui.Model UiId -> Model -> Model
suggestionsTyped typeCheck uiState model =
    let
        worked : Model
        worked =
            case model.module_ of
                Just open ->
                    let
                        editor : CodeEditor.Model
                        editor =
                            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
                    in
                    { model
                        | suggesting =
                            Listed
                                { module_ = open
                                , revision = editor.revision
                                , cursor = editor.cursorPosition
                                , items = completions typeCheck editor open model
                                , picked = 0
                                }
                    }

                Nothing ->
                    model
    in
    case model.suggesting of
        NoSuggestions ->
            model

        TypingCharacter ->
            worked

        Listed _ ->
            worked


{-| What could be typed where the cursor is (Code.Suggest) in the module `open`.
-}
completions : TypeCheck.TypeCheckCache -> CodeEditor.Model -> String -> Model -> List Code.Suggest.Item
completions typeCheck input open model =
    let
        -- The open module's as it is now, the others' as last checked. Not the one being typed:
        -- it would count as already typed, leaving only the names that start with it.
        fieldNames : () -> List String
        fieldNames () =
            (List.filterMap
                (\field ->
                    if Code.Locals.within ( line + 1, column + 1 ) field.region then
                        Nothing

                    else
                        Just field.name
                )
                (Code.Locals.find syntax).fields
                ++ List.concatMap
                    (\known ->
                        if known.module_ == open then
                            []

                        else
                            known.fields
                    )
                    (TypeCheck.knownAliases typeCheck)
            )
                |> Set.fromList
                |> Set.toList

        ( line, column ) =
            CodeEditor.cursorLineAndColumn input

        syntax : List CodeEditor.Declarations.Declaration
        syntax =
            CodeEditor.declarations input
    in
    Code.Suggest.suggest
        { before = CodeEditor.textBeforeCursor input
        , state = CodeEditor.cursorLineState input
        , fieldNames = fieldNames
        , localNames =
            List.map .name (Code.Locals.definitions syntax)
                ++ Code.Locals.scopeAt ( line + 1, column + 1 ) syntax
        , moduleNames = List.filter (\name -> not (isFrozen name)) (moduleNames model)
        , textOf = \name -> moduleText name model
        , packageModules = Set.toList packageModules
        , packageNames = packageNames
        }


{-| The suggestions to list: none without the code box's focus, while the Alt+Enter menu
shows, or once the text or the cursor changed without them being worked out again.
-}
shownSuggestions : Bool -> CodeEditor.Model -> Model -> Maybe SuggestionList
shownSuggestions codeFocused input model =
    case model.suggesting of
        Listed suggested ->
            if
                codeFocused
                    && codeShown model
                    && (shownActions model == Nothing)
                    && (model.module_ == Just suggested.module_)
                    && (input.revision == suggested.revision)
                    && (input.cursorPosition == suggested.cursor)
                    && not (List.isEmpty suggested.items)
            then
                Just suggested

            else
                Nothing

        NoSuggestions ->
            Nothing

        TypingCharacter ->
            Nothing


{-| Puts the suggestion at `index` in place of what is typed. Nothing when there is none
(Tab then goes on to indent).
-}
acceptSuggestion : CodeEditor.Style -> Int -> Ui.Model UiId -> Model -> Maybe (Ui.Model UiId)
acceptSuggestion boxStyle index uiState model =
    let
        editor : CodeEditor.Model
        editor =
            Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState
    in
    shownSuggestions True editor model
        |> Maybe.andThen (\suggested -> List.head (List.drop index suggested.items))
        |> Maybe.map
            (\item ->
                Ui.insertElement (UiId.Code Code.Types.Input)
                    (Ui.CodeEditorState (CodeEditor.completeBeforeCursor boxStyle item.replace item.text editor))
                    uiState
            )


{-| Ctrl+Up or Down: the previous or next suggestion is the one Tab takes. Nothing when
none show (the key goes on to the box).
-}
moveSuggestion : Int -> Ui.Model UiId -> Model -> Maybe Model
moveSuggestion by uiState model =
    shownSuggestions True (Ui.getCodeEditor (UiId.Code Code.Types.Input) uiState) model
        |> Maybe.map
            (\suggested ->
                { model
                    | suggesting =
                        Listed
                            { suggested | picked = clamp 0 (List.length suggested.items - 1) (suggested.picked + by) }
                }
            )


{-| The code box with the suggestions under the cursor (above it when there isn't room),
the one Tab picks first. A click on one takes it. The arrow keys don't touch them.
-}
withSuggestions :
    CodeEditor.Style
    -> CodeEditor.Model
    -> Bool
    -> Model
    -> Ui.Element UiId
    -> Ui.Element UiId
withSuggestions boxStyle input codeFocused model box =
    case shownSuggestions codeFocused input model of
        Nothing ->
            box

        Just suggested ->
            let
                menu : Ui.Element UiId
                menu =
                    suggestionsMenu suggested.picked suggested.items

                ( menuW, menuH ) =
                    Coord.toTuple (Ui.size menu)

                ( boxW, boxH ) =
                    Coord.toTuple (CodeEditor.size boxStyle)

                ( caretX, caretY ) =
                    Coord.toTuple (CodeEditor.caretPosition boxStyle input)

                below : Int
                below =
                    if caretY + menuH <= boxH then
                        caretY

                    else
                        caretY - Quantity.unwrap (Sprite.lineHeight boxStyle.fontSize) - menuH
            in
            Ui.inFront
                [ ( Coord.origin, box )
                , ( Coord.xy (clamp 0 (max 0 (boxW - menuW)) caretX) (clamp 0 (max 0 (boxH - menuH)) below), menu )
                ]


suggestionsMenu : Int -> List Code.Suggest.Item -> Ui.Element UiId
suggestionsMenu picked items =
    Ui.el
        { pad = Ui.padXY 4 4
        , style = Ui.BorderAndFill { borderWidth = 1, borderColor = Color.highlightColor, fillColor = Color.fillColor }
        }
        (Ui.column
            2
            (List.indexedMap
                (\n item ->
                    let
                        look : Ui.Style
                        look =
                            if n == picked then
                                Ui.BorderAndFill
                                    { borderWidth = 1
                                    , borderColor = Color.focusedUiColor
                                    , fillColor = Color.highlightColor
                                    }

                            else
                                Ui.NoBorderOrFill
                    in
                    Ui.customButton
                        { id = UiId.Code (Code.Types.SuggestionButton n)
                        , pad = Ui.padXY 4 1
                        , inFront = []
                        , style = look
                        , borderAndFillFocus = look
                        }
                        (Ui.customText
                            Sprite.Small
                            [ { text = item.text
                              , color = Color.textColor
                              , font = Sprite.Mono
                              , decorations = []
                              , link = Nothing
                              }
                            ]
                        )
                )
                items
            )
        )


{-| The first few names, and how many more.
-}
shortList : List String -> List String
shortList names =
    if List.length names > 6 then
        List.take 5 names ++ [ String.fromInt (List.length names - 5) ++ " more" ]

    else
        names


menuWidth : Int
menuWidth =
    300


{-| The code box with the menu over it, by the cursor: under its line, or over it when
there isn't room below, and always inside the box.
-}
withActionsMenu : CodeEditor.Style -> CodeEditor.Model -> String -> Model -> Ui.Element UiId -> Ui.Element UiId
withActionsMenu boxStyle input typed model box =
    case shownActions model of
        Just actions ->
            let
                menu : Ui.Element UiId
                menu =
                    actionsMenu input typed actions model

                ( menuW, menuH ) =
                    Coord.toTuple (Ui.size menu)

                ( boxW, boxH ) =
                    Coord.toTuple (CodeEditor.size boxStyle)

                ( caretX, caretY ) =
                    Coord.toTuple (CodeEditor.caretPosition boxStyle input)

                below : Int
                below =
                    if caretY + menuH <= boxH then
                        caretY

                    else
                        caretY - Quantity.unwrap (Sprite.lineHeight boxStyle.fontSize) - menuH
            in
            Ui.inFront
                [ ( Coord.origin, box )
                , ( Coord.xy (clamp 0 (max 0 (boxW - menuW)) caretX) (clamp 0 (max 0 (boxH - menuH)) below), menu )
                ]

        Nothing ->
            box
