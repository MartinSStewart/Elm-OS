module Evergreen.V56.Code exposing (..)

{-| The Code app: Elm OS's own Elm modules, coloured as code (ElmSyntax.elm), to read
and change.

The modules as Elm OS was built from them are in SourceCode.elm. Saving a module keeps
its new text in `saved`, which is part of the Model, so it lasts across restarts.

Build sends every module (saved or as built) to the host, which compiles Elm OS on this
computer and switches to the new build, carrying the Model over (host/init/src/build.rs).
It refuses a build whose Model has other types: that would need a migration.

Commit and push sends the saved modules to GitHub as a commit (Code/GitHub.elm).

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict
import Evergreen.V29.Code.Index
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V29.Coord exposing (Coord)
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
import Evergreen.V56.Code.Types
import Evergreen.V56.CodeEditor
import Evergreen.V56.CodeEditor.Declarations
import Evergreen.V56.Color
import Evergreen.V56.Coord
import Evergreen.V56.Effect
import Evergreen.V56.Sprite
import Evergreen.V56.TextInput
import Evergreen.V56.Ui
import Evergreen.V56.UiId exposing (UiId)
import Evergreen.V56.Workers
import Json.Encode
import LargeData exposing (LargeData)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Set exposing (Set)


type alias Model =
    { -- Elm OS runs a build made here (from the Code app's edits), as the host last said.
      local : Bool

    -- The module being edited, by name.
    , module_ : Maybe String

    -- Modules whose text was changed and saved, by name.
    , saved : SeqDict String String

    -- The last build asked for, as the host last said it was going.
    , build : Maybe Evergreen.V56.Code.Types.BuildStatus

    -- The last build's errors show instead of the text.
    , showErrors : Bool

    -- What a commit would hold, the token, the message and Push show instead of the text.
    , committing : Bool
    , git : Evergreen.V56.Code.Types.Git

    -- The box for a new app's name shows instead of the text, and why the last name typed
    -- couldn't be used, if it couldn't.
    , newApp : Maybe { problem : Maybe String }

    -- The find and replace bar shows over the code (what is typed in it is in the UI's
    -- state, under FindInput and ReplaceInput).
    , finding : Bool

    -- Where the cursor jumped from, newest first, and where it was before going back
    -- through them (Alt+Shift+Left and Right). `lastPlace` is where it was after the last
    -- event, to tell when it moves far.
    , back : List Evergreen.V56.Code.Types.Place
    , forward : List Evergreen.V56.Code.Types.Place
    , lastPlace : Maybe Evergreen.V56.Code.Types.Place

    -- The search over the modules (double Shift): the place of the one Enter opens in the
    -- results, while it shows (what is typed is in the UI's state, under ModuleSearchInput).
    , moduleSearch : Maybe Int

    -- When Shift was last pressed (milliseconds), to tell a double press.
    , lastShift : Maybe Int

    -- When a key other than Shift was last pressed: a double Shift just after typing is
    -- capital letters, not the search.
    , lastKey : Maybe Int

    -- Where a definition is used, shown under the code after Ctrl+click on it.
    , usages : Maybe Evergreen.V56.Code.Types.UsageList

    -- The Alt+Enter menu, by the cursor.
    , actions : Maybe Evergreen.V56.Code.Types.Actions

    -- Which of the autocomplete's suggestions Tab takes (from 0), moved by Ctrl+Up and Down.
    , suggestion : Int

    -- The commit whose modules `saved` holds, when the History app's "Go to this commit"
    -- put them there: the next build says it was made from that commit (BuildInfo), and
    -- `removed` are the running build's modules that commit hasn't, which it leaves out.
    , checkedOut : Maybe String
    , removed : List String
    }


init : Model
init =
    { local = False
    , module_ = Nothing
    , saved = SeqDict.empty
    , build = Nothing
    , showErrors = False
    , committing = False
    , git = Evergreen.V56.Code.GitHub.init
    , newApp = Nothing
    , finding = False
    , back = []
    , forward = []
    , lastPlace = Nothing
    , moduleSearch = Nothing
    , lastShift = Nothing
    , lastKey = Nothing
    , usages = Nothing
    , actions = Nothing
    , suggestion = 0
    , checkedOut = Nothing
    , removed = []
    }



-- NEW APPS
-- FIND AND REPLACE
-- CURSOR HISTORY
-- GO TO DEFINITION AND USAGES
-- VIEW
-- THE ALT+ENTER MENU
