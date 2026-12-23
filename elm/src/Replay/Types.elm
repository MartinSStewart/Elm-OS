module Replay.Types exposing (Key, Place(..), Root(..), UiId(..))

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
    | StepButton Root
    | StopSteppingButton
      -- A call around the one shown, by how many are around that.
    | LevelButton Int
      -- A function's name in the code, or one of the calls of a function written in it: steps into it.
    | PlaceButton Place
      -- A line of the code, by its number: shows the values in it.
    | LineButton Int
      -- The name of the function whose calls are looked for.
    | SearchInput


{-| Where a call is made, in the function that is looked at.
-}
type Place
    = -- The call of the function at this place in the source.
      CallAt Key
      -- One of the calls of a function written inside, by its place and how many calls came after it.
    | InnerCall Key Int
      -- One of the calls that the search found, counted from 0.
    | FoundCall Int


{-| What is stepped into: the `update` of the msg, or the drawing of a display after it, counted from 0.
-}
type Root
    = UpdateRoot
    | DrawRoot Int


{-| An expression by where it is in its module's text: the row and column it starts at, and where it ends.
-}
type alias Key =
    ( ( Int, Int ), ( Int, Int ) )
