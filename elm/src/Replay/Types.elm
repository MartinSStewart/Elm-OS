module Replay.Types exposing (UiId(..))

{-| The ids of the Replay app's elements: here rather than in Replay.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = MsgsViewport
      -- A msg in the list, by its number (MsgHistory.Entry).
    | MsgButton Int
    | ShowRoutineCheckbox
    | RecordButton
    | DetailsViewport
      -- The row of the value the path leads to in the msg shown: opens or closes it.
    | ValueButton (List Int)
