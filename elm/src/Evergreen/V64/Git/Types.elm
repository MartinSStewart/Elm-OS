module Evergreen.V64.Git.Types exposing (..)

{-| The Git app's ids and commits: here rather than in Git.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import Evergreen.V63.Code.StashId
import Evergreen.V63.Git.CommitHash
import Evergreen.V64.Code.Types
import SeqDict exposing (SeqDict)
import Time


{-| A commit of Elm OS's repository, as GitHub lists it.
-}
type alias Commit =
    { sha : Evergreen.V63.Git.CommitHash.CommitHash
    , parents : List Evergreen.V63.Git.CommitHash.CommitHash
    , -- The first line of the message.
      subject : String
    , -- The rest of the message.
      description : String
    , author : String
    , -- When it was committed, in seconds since 1970.
      time : Int
    }


{-| A file a commit changed, as GitHub lists it.
-}
type alias FileChange =
    { filename : String
    , status : String
    , -- The changes as a unified diff, or "" when GitHub leaves it out (a huge or binary file).
      patch : String
    }


type UiId
    = AppFrame
    | RefreshButton
      -- Checks for a newer deployed build now, and switches to it.
    | PullButton
    | ListViewport
      -- A row of the graph, by its commit's hash (or "uncommitted"): click it to see what it changed.
    | RowButton Evergreen.V63.Git.CommitHash.CommitHash
      -- Fetches the selected commit's Elm sources for the Code app to build: going back
      -- (or on) to that commit, with a migration made here if its Model's types differ.
    | CheckoutButton Evergreen.V63.Git.CommitHash.CommitHash
      -- Applies a stash of the Code app's to its modules (Code.applyStash), or deletes it, by its id.
    | ApplyStashButton Evergreen.V63.Code.StashId.StashId
    | DropStashButton Evergreen.V63.Code.StashId.StashId
    | DetailViewport
      -- Asks for the commits before the oldest ones shown.
    | OlderButton


type alias Model =
    { -- Which refresh the answers being waited for belong to.
      generation : Int

    -- The branches of the refresh that haven't answered yet, by their place in the list, and
    -- the older commits asked for since (Git.olderCommits, not a branch).
    , waiting : List ( Int, String )

    -- Where each branch was at its last answer.
    , heads : List Head

    -- Every commit seen so far, by hash. A commit never changes, so these are kept
    -- when a refresh fails or finds fewer.
    , commits : SeqDict Evergreen.V63.Git.CommitHash.CommitHash Commit

    -- What went wrong with the last refresh, if something did.
    , error : Maybe String

    -- The commit clicked (or "uncommitted"), whose changes show under the graph.
    , selected : Maybe Evergreen.V63.Git.CommitHash.CommitHash

    -- What each commit changed, as far as asked for.
    , details : SeqDict Evergreen.V63.Git.CommitHash.CommitHash Detail

    -- The uncommitted changes are the saved modules against these texts of them in the
    -- commit `baseCommit` (Nothing: the commit has no such module), fetched from GitHub.
    , baseCommit : Evergreen.V63.Git.CommitHash.CommitHash
    , bases : SeqDict String (Maybe String)
    , baseGeneration : Int
    , baseWaiting : List ( Int, String )

    -- The host was asked to check for a newer deployed build (the Pull button) since the
    -- last refresh: if it finds one, Elm OS says it is switching to it.
    , asked : Bool

    -- A commit's Elm sources being fetched for the Code app (CheckoutButton).
    , checkout : Maybe Checkout
    }


{-| Fetching commit `sha`'s modules (elm/src/\*\*.elm) from GitHub: the list of its files
first, then each file. `todo` are still to be asked for, `waiting` asked for (by their
place in the list), and `files` have come, by path under elm/src.
-}
type alias Checkout =
    { sha : Evergreen.V63.Git.CommitHash.CommitHash
    , generation : Int
    , todo : List ( Int, String )
    , waiting : List ( Int, String )
    , files : SeqDict String String
    , error : Maybe String

    -- The stash (by id) whose commit's text this is for, or Nothing to go to the commit.
    , forStash : Maybe Evergreen.V63.Code.StashId.StashId
    }


type Detail
    = DetailLoading
    | DetailFailed String
    | DetailFiles (List FileChange)


type alias Head =
    { name : String, sha : Evergreen.V63.Git.CommitHash.CommitHash }


init : Model
init =
    { generation = 0
    , waiting = []
    , heads = []
    , commits = SeqDict.empty
    , error = Nothing
    , selected = Nothing
    , details = SeqDict.empty
    , baseCommit = Evergreen.V63.Git.CommitHash.none
    , bases = SeqDict.empty
    , baseGeneration = 0
    , baseWaiting = []
    , asked = False
    , checkout = Nothing
    }
