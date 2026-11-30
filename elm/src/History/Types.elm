module History.Types exposing (Commit, Context, Detail(..), FileChange, Head, Model, UiId(..), init)

{-| The History app's ids and commits: here rather than in History.elm, as UiId.elm
imports them and can't import a module that imports it.
-}

import SeqDict exposing (SeqDict)
import Time


{-| A commit of Elm OS's repository, as GitHub lists it.
-}
type alias Commit =
    { sha : String
    , parents : List String
    , -- The first line of the message.
      subject : String
    , -- The rest of the message, on one line (new lines as " | ").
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
    = OpenButton
    | CloseButton
    | RefreshButton
      -- Checks for a newer deployed build now, and switches to it.
    | PullButton
    | ListViewport
      -- A row of the graph, by its commit's hash (or "uncommitted"): click it to see what it changed.
    | RowButton String
    | DetailViewport


type alias Model =
    { isOpen : Bool

    -- Which refresh the answers being waited for belong to.
    , generation : Int

    -- The branches of the refresh that haven't answered yet, by their place in the list.
    , waiting : List ( Int, String )

    -- Where each branch was at its last answer.
    , heads : List Head

    -- Every commit seen so far, by hash. A commit never changes, so these are kept
    -- when a refresh fails or finds fewer.
    , commits : SeqDict String Commit

    -- What went wrong with the last refresh, if something did.
    , error : Maybe String

    -- The commit clicked (or "uncommitted"), whose changes show under the graph.
    , selected : Maybe String

    -- What each commit changed, as far as asked for.
    , details : SeqDict String Detail

    -- The uncommitted changes are the saved modules against these texts of them in the
    -- commit `baseCommit` (Nothing: the commit has no such module), fetched from GitHub.
    , baseCommit : String
    , bases : SeqDict String (Maybe String)
    , baseGeneration : Int
    , baseWaiting : List ( Int, String )

    -- The host was asked to check for a newer deployed build (the Pull button) since the
    -- last refresh: if it finds one, Elm OS says it is switching to it.
    , asked : Bool
    }


type Detail
    = DetailLoading
    | DetailFailed String
    | DetailFiles (List FileChange)


type alias Head =
    { name : String, sha : String }


init : Model
init =
    { isOpen = False
    , generation = 0
    , waiting = []
    , heads = []
    , commits = SeqDict.empty
    , error = Nothing
    , selected = Nothing
    , details = SeqDict.empty
    , baseCommit = ""
    , bases = SeqDict.empty
    , baseGeneration = 0
    , baseWaiting = []
    , asked = False
    }


{-| What the app shows besides its own Model: the commit the running build was made from
("" if it wasn't from a commit), the commit the Code app's next commit goes on top of
("" if none), the modules it has saved but not committed (their names and texts), and the time.
-}
type alias Context =
    { running : String
    , base : String
    , uncommitted : List ( String, String )
    , now : Maybe Time.Posix
    }
