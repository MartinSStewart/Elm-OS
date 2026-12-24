module Evergreen.V60.Code.Undo exposing (..)

{-| Undoing a change to several modules (a rename or a move) in all of them at once, from
whichever it is undone in. Each module's own history (CodeEditor.Step) has its part of the change
as one step, with the change's id.

What changed in the modules since stays. A rename is undone by renaming back, so code written
since that uses the new name follows too. A move is undone by taking each module's part of it out of
its history.

-}

import Evergreen.V60.CodeEditor
import SeqDict exposing (SeqDict)
import Set exposing (Set)


{-| A change to several modules, the modules it changed, and whether it is undone at the moment.
-}
type alias Shared =
    { change : Change, modules : List String, undone : Bool }


type Change
    = Renamed { module_ : String, from : String, to : String }
    | Moved { name : String, from : String, to : String }
