module Evergreen.V73.Code exposing (..)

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

import Array exposing (Array)
import Bytes exposing (Bytes)
import Dict
import Evergreen.V29.Code.Index
import Evergreen.V29.Compiler.Core.Annotation
import Evergreen.V34.Code.Annotate
import Evergreen.V37.Compiler.Checker
import Evergreen.V53.Drawing
import Evergreen.V54.Units
import Evergreen.V56.Code.Locals
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V58.SourceCode
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V60.Code.Fields
import Evergreen.V60.Code.Module
import Evergreen.V60.Code.Undo
import Evergreen.V60.CodeEditor.Declarations
import Evergreen.V60.Compiler.IR.Source
import Evergreen.V60.Compiler.Parse.Module
import Evergreen.V63.Code.StashId
import Evergreen.V63.Effect
import Evergreen.V63.Git.CommitHash
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.CodeEditor
import Evergreen.V66.CodeEditor.Document
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V66.TypeCheck
import Evergreen.V66.TypeCheck.Run
import Evergreen.V66.TypeCheck.Saved
import Evergreen.V71.Ui
import Evergreen.V72.Workers
import Evergreen.V73.Code.Suggest
import Evergreen.V73.Code.Types
import Evergreen.V73.GithubApiKey exposing (GithubApiKey)
import Evergreen.V73.UiId exposing (UiId)
import Json.Encode
import LargeData exposing (LargeData)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Set exposing (Set)


type alias Model =
    { -- The commit the modules are at, and its text of each (see the top).
      head : Evergreen.V73.Code.Types.Head

    -- The module being edited, by name.
    , module_ : Maybe String

    -- Modules whose text was changed and saved, by name, and the head's modules removed.
    , saved : SeqDict String Evergreen.V60.Code.Module.Module
    , removed : List String

    -- Changes put aside, newest first, and the id the next stash or Build and run gets.
    , stashes : List Evergreen.V73.Code.Types.Stash
    , nextId : Int

    -- The program that last started (the host's name for its build), and which of the
    -- Build and runs asked for here (`treeId`) are still to start, newest first: a program
    -- that is neither is other code, and the changes go in a stash.
    , program : String
    , asked : List String

    -- The last build asked for, as the host last said it was going.
    , build : Maybe Evergreen.V73.Code.Types.BuildStatus

    -- The last build's errors show instead of the text.
    , showErrors : Bool

    -- What a commit would hold, the message and Push show instead of the text.
    , committing : Bool
    , git : Evergreen.V73.Code.Types.Git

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
    , findOptions : Evergreen.V66.CodeEditor.Document.SearchOptions

    -- Where the cursor jumped from, newest first, and where it was before going back
    -- through them (Alt+Shift+Left and Right). `lastPlace` is where it was after the last
    -- event, to tell when it moves far.
    , back : List Evergreen.V73.Code.Types.Place
    , forward : List Evergreen.V73.Code.Types.Place
    , lastPlace : Maybe Evergreen.V73.Code.Types.Place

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
    , usages : Maybe Evergreen.V73.Code.Types.UsageList

    -- The Alt+Enter menu, by the cursor.
    , actions : Maybe Evergreen.V73.Code.Types.Actions

    -- The autocomplete.
    , suggesting : Suggestions

    -- What there is to undo in the modules that aren't open, by name, and the changes to
    -- several modules that are steps of those histories, by id. Going to other code forgets both.
    , histories : SeqDict String Evergreen.V66.CodeEditor.History
    , shared : SeqDict Int Evergreen.V60.Code.Undo.Shared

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
    , items : List Evergreen.V73.Code.Suggest.Item
    , picked : Int
    }



-- NEW APPS
-- FIND AND REPLACE
-- CURSOR HISTORY
-- GO TO DEFINITION AND USAGES
-- VIEW
-- THE ALT+ENTER MENU
