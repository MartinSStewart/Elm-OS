module Evergreen.V58.Code exposing (..)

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

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict
import Evergreen.V29.Code.Index
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V34.Code.Annotate
import Evergreen.V37.Code.Fields
import Evergreen.V37.Compiler.Checker
import Evergreen.V39.TypeCheck.Run
import Evergreen.V53.Drawing
import Evergreen.V54.Compiler.IR.Canonical
import Evergreen.V54.Compiler.IR.Canonical.Interface
import Evergreen.V54.Compiler.IR.Source
import Evergreen.V54.TypeCheck
import Evergreen.V54.Units
import Evergreen.V56.Code.GitHub
import Evergreen.V56.Code.Locals
import Evergreen.V56.CodeEditor.Declarations
import Evergreen.V56.Effect
import Evergreen.V56.Workers
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Coord exposing (Coord)
import Evergreen.V57.Layout
import Evergreen.V58.BuildInfo
import Evergreen.V58.Code.GitHub
import Evergreen.V58.Code.Types
import Evergreen.V58.CodeEditor
import Evergreen.V58.Coord
import Evergreen.V58.SourceCode
import Evergreen.V58.Sprite
import Evergreen.V58.TextInput
import Evergreen.V58.Ui
import Evergreen.V58.UiId exposing (UiId)
import Json.Encode
import LargeData exposing (LargeData)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Set exposing (Set)


type alias Model =
    { -- The commit the modules are at, and its text of each (see the top).
      head : Evergreen.V58.Code.Types.Head

    -- The module being edited, by name.
    , module_ : Maybe String

    -- Modules whose text was changed and saved, by name, and the head's modules removed.
    , saved : SeqDict String String
    , removed : List String

    -- Changes put aside, newest first, and the id the next stash or Build and run gets.
    , stashes : List Evergreen.V58.Code.Types.Stash
    , nextId : Int

    -- The program that last started (the host's name for its build), and which of the
    -- Build and runs asked for here (`treeId`) are still to start, newest first: a program
    -- that is neither is other code, and the changes go in a stash.
    , program : String
    , asked : List String

    -- The last build asked for, as the host last said it was going.
    , build : Maybe Evergreen.V58.Code.Types.BuildStatus

    -- The last build's errors show instead of the text.
    , showErrors : Bool

    -- What a commit would hold, the token, the message and Push show instead of the text.
    , committing : Bool
    , git : Evergreen.V58.Code.Types.Git

    -- The box for a new app's name shows instead of the text, and why the last name typed
    -- couldn't be used, if it couldn't.
    , newApp : Maybe { problem : Maybe String }

    -- The find and replace bar shows over the code (what is typed in it is in the UI's
    -- state, under FindInput and ReplaceInput).
    , finding : Bool

    -- Where the cursor jumped from, newest first, and where it was before going back
    -- through them (Alt+Shift+Left and Right). `lastPlace` is where it was after the last
    -- event, to tell when it moves far.
    , back : List Evergreen.V58.Code.Types.Place
    , forward : List Evergreen.V58.Code.Types.Place
    , lastPlace : Maybe Evergreen.V58.Code.Types.Place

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
    , usages : Maybe Evergreen.V58.Code.Types.UsageList

    -- The Alt+Enter menu, by the cursor.
    , actions : Maybe Evergreen.V58.Code.Types.Actions

    -- Which of the autocomplete's suggestions Tab takes (from 0), moved by Ctrl+Up and Down.
    , suggestion : Int
    }


init : Model
init =
    { head = runningHead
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
    , git = Evergreen.V58.Code.GitHub.init
    , newApp = Nothing
    , finding = False
    , back = []
    , forward = []
    , lastPlace = Nothing
    , moduleSearch = Nothing
    , showModules = False
    , lastShift = Nothing
    , lastKey = Nothing
    , usages = Nothing
    , actions = Nothing
    , suggestion = 0
    }


{-| The modules the running program was made from (SourceCode.elm), but the migration from
other Model types it was made with, if any, and the copies of the types it is between
(`isLocalMigrationModule`): those were for that build, and the next migration is from its
types, with copies the host writes for it (`localTypes`). Keeping them would check and
build the next migration against the wrong types. Nor BuildInfo and SourceCode, which a
build gets written for it.
-}
runningSource : SeqDict String String
runningSource =
    SeqDict.filter
        (\name _ -> not (isLocalMigrationModule name || isWrittenForBuild name))
        Evergreen.V58.SourceCode.sourceCode


isWrittenForBuild : String -> Bool
isWrittenForBuild name =
    name == "BuildInfo" || name == "SourceCode"


{-| The commit the running program was made from, and its text of each module: a build
made here says which modules it changed and their text at that commit (BuildInfo.base).
-}
runningHead : Evergreen.V58.Code.Types.Head
runningHead =
    { commit = Evergreen.V58.BuildInfo.commit
    , branch = Evergreen.V58.BuildInfo.branch
    , files =
        List.foldl
            (\( name, text ) files ->
                case text of
                    Just commitText ->
                        SeqDict.insert name commitText files

                    Nothing ->
                        SeqDict.remove name files
            )
            runningSource
            Evergreen.V58.BuildInfo.base
    }



-- NEW APPS
-- FIND AND REPLACE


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


isLocalCopy : String -> Bool
isLocalCopy name =
    String.startsWith "Evergreen.Local." name || String.startsWith "Evergreen.LocalNew." name



-- CURSOR HISTORY
-- GO TO DEFINITION AND USAGES
-- VIEW
-- THE ALT+ENTER MENU
