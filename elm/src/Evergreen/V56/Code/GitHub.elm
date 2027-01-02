module Evergreen.V56.Code.GitHub exposing (..)

{-| Commits the Code app's saved modules to Elm OS's repository on GitHub and pushes
them, with GitHub's REST API (its "Git database" part), so no git is needed here:

1.  GET the commit to build on, for its tree;
2.  POST each file that isn't text (the pictures for elm/assets/Drawings) as a blob, base64;
3.  POST a tree: that tree with the modules' new text and the blobs in it;
4.  POST a commit of the new tree, on top of that commit;
5.  PATCH the branch to the new commit, as a fast-forward only. If the branch has moved
    on meanwhile, GitHub refuses, and
6.  POST a new branch, elmos-edits-<commit>, for the commit instead.

Each step is one request with the token in it; its answer gives the next.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Duration
import Evergreen.V56.Code.Types
import Evergreen.V56.Effect
import Json.Decode
import Json.Encode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)


init : Evergreen.V56.Code.Types.Git
init =
    { base = ""
    , branch = ""
    , from = ""
    , pushed = SeqDict.empty
    , status = Evergreen.V56.Code.Types.GitIdle
    , requests = 0
    }
