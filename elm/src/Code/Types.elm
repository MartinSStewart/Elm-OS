module Code.Types exposing (Actions, ActionsStep(..), BuildStatus(..), Files, Git, GitStatus(..), GitStep(..), GitWork, Head, Place, Stash, UiId(..), UsageList)

import Bytes exposing (Bytes)
import Code.Index
import Code.Module
import Code.StashId
import Git.CommitHash
import GithubApiKey exposing (GithubApiKey)
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)


{-| The ids of the Code app's elements. They are here and not in Code.elm because
UiId.elm holds them (see its note).
-}
type UiId
    = -- What is around the text, up to the window's edge: a click there types into the text.
      AroundText
    | Input
    | ModulesViewport
    | ModulesButton
    | ModulesPanel
      -- The box under the list of modules that searches them (double Shift).
    | ModuleSearchInput
      -- A module in the list beside the code, by its name.
    | ModuleButton String
    | SaveButton
    | RevertButton
    | BuildButton
      -- Leaves the build made here for the deployed one (Effect.FollowDeployed).
    | DeployedButton
      -- Shows the code again instead of the build's errors.
    | ErrorsCloseButton
    | ErrorsViewport
      -- Shows what a commit would hold, the message and Push.
    | CommitButton
    | CommitCloseButton
    | CommitViewport
    | SetTokenButton
    | MessageInput
    | PushButton
      -- Under the list of modules: shows the app's options instead of the text. The
      -- GitHub token's box, and "Save change" for it.
    | OptionsButton
    | OptionsCloseButton
    | OptionsViewport
    | TokenInput
    | SaveTokenButton
      -- The find and replace bar over the code: the two text boxes, how the find box's
      -- text is compared, and the buttons.
    | FindInput
    | MatchCaseCheckbox
    | WholeWordCheckbox
    | ReplaceInput
    | FindPreviousButton
    | FindNextButton
    | ReplaceButton
    | ReplaceAllButton
    | FindCloseButton
      -- The usages of a definition shown under the code (after Ctrl+click on it), their
      -- list, one of them (by its place in the list) and the button that hides them.
    | UsagesViewport
    | UsageButton Int
    | UsagesCloseButton
      -- The type check's problems, under the code.
    | ProblemsViewport
      -- What the panel says of a problem: a click goes to the next one.
    | NextProblem
      -- Puts in the text with the code rules' errors fixed (TypeCheck.Saved.RulesDone).
    | FixButton
      -- The Alt+Enter menu by the cursor: an action in it (by its place in the list), the
      -- box the module to move to is typed in, and one of the modules it lists.
    | ActionButton Int
    | MoveTargetInput
    | MoveTargetButton String
      -- One of the autocomplete's suggestions, by its place in the list.
    | SuggestionButton Int
      -- The box the new name is typed in, to rename it.
    | RenameInput
      -- The box for the type to write a migration function for (WritingMigration).
    | MigrationTypeInput
      -- Under the list of modules: shows the pane that makes a new app (Code.NewApp), with
      -- the box for its name.
    | NewAppButton
    | NewAppViewport
    | NewAppInput
    | NewAppCreateButton
    | NewAppCloseButton


{-| The menu Alt+Enter shows by the cursor, for the top level declaration it is on
(`declaration`, in `module_`, and whether it's a function or value without a type
annotation), and what it shows.
-}
type alias Actions =
    { module_ : String
    , declaration : String
    , unannotated : Bool
    , step : ActionsStep
    }


type ActionsStep
    = -- The actions, and the one Enter does (by its place in the list).
      ChoosingAction Int
      -- Moving it: which module, as typed in MoveTargetInput, with the one Enter picks
      -- (by its place in the list shown) and the other declarations that go with it.
    | ChoosingModule Int (List String)
      -- Renaming it: the new name is typed in RenameInput.
    | Renaming
      -- In the migration made here: writing the function for a type, whose name (or old and
      -- new name) is typed in MigrationTypeInput. What was wrong with the last one, and the old
      -- and new names that could have been meant, which ActionButtons pick.
    | WritingMigration String (List ( String, String ))
      -- How it went, until the next key or click.
    | ActionMessage Bool String


{-| Where a definition (the module it is in and its name) is used.
-}
type alias UsageList =
    { module_ : String
    , name : String
    , found : List Code.Index.Usage
    }


{-| Where the cursor was: in a module, at a position in its text (and on which line, from
0, so a jump can be told from a step).
-}
type alias Place =
    { module_ : String
    , position : Int
    , line : Int
    }


{-| How a build of Elm OS made on this computer is going (host/init/src/build.rs,
HostMessage.Build): the step it is on, the step it failed at and what the tools said,
or the name of the build the host is now switching to.
-}
type BuildStatus
    = BuildRunning String
    | BuildFailed String String
    | Built String


{-| Commits of the saved modules to GitHub (Code/GitHub.elm): how the last one went.
-}
type alias Git =
    { status : GitStatus

    -- How many requests have been sent, which gives each its own id.
    , requests : Int
    }


{-| The commit the Code app's modules are at, like git's HEAD: `files` has its modules,
by name, the saved modules are changes to them, and the next commit goes on
top of it, on `branch`. `commit` is "" when the code isn't a commit's (a build made on the
computer from code with changes that weren't committed).
-}
type alias Head =
    { commit : Git.CommitHash.CommitHash
    , branch : String
    , files : SeqDict String Code.Module.Module
    }


{-| Changes put aside, like a git stash: on the commit `commit` (on `branch`), the saved
modules `saved` and the removed `removed`, with the commit's text of each in `base`
(no entry: the commit hasn't the module). `reason` says why it was made.

`baseKnown` is False for changes from before stashes, which didn't keep the commit's text:
applying the stash first fetches `base` from GitHub.
-}
type alias Stash =
    { id : Code.StashId.StashId
    , commit : Git.CommitHash.CommitHash
    , branch : String
    , saved : SeqDict String Code.Module.Module
    , removed : List String
    , base : SeqDict String Code.Module.Module
    , baseKnown : Bool
    , reason : String
    }


type GitStatus
    = GitIdle
    | GitWorking GitWork
      -- The commit made and the branch it was pushed to.
    | GitPushed Git.CommitHash.CommitHash String
      -- The step that failed and what went wrong.
    | GitFailed String String


{-| A commit being made: the request waited for (its number) and the step it is for,
with everything later steps need.
-}
type alias GitWork =
    { request : Int
    , step : GitStep
    , token : GithubApiKey
    , message : String
    , base : Git.CommitHash.CommitHash
    , branch : String

    -- The modules, by name, with their text, and those the commit removes.
    , modules : SeqDict String String
    , removed : List String

    -- Files to send before the tree (pictures for elm/assets/Drawings), by path, and the
    -- blobs GitHub made of those sent.
    , files : List ( String, LargeData Bytes )
    , blobs : List ( String, String )
    }


type GitStep
    = GettingBase
      -- Sending a file (its path) as a blob, to go in the tree that goes on top of the base commit's tree.
    | SendingFile { baseTree : String, path : String }
    | MakingTree
    | MakingCommit
      -- Moving the branch on to the new commit.
    | Pushing Git.CommitHash.CommitHash
      -- Making a new branch for the commit, since the branch had moved on.
    | MakingBranch Git.CommitHash.CommitHash String


{-| The modules' text: the head's, and the changes to it, for views that are drawn lazily
(`moduleNamesIn`).
-}
type alias Files =
    { head : SeqDict String Code.Module.Module
    , saved : SeqDict String Code.Module.Module
    , removed : List String
    }
