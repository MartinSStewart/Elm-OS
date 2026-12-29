module Replay.Types exposing (Key, Place(..), Root(..), Spot(..), Start(..), UiId(..))

{-| The ids of the elements that show the msgs in the Code app: here rather than in Replay.elm, as
UiId.elm imports them and can't import a module that imports it.
-}


type UiId
    = -- Beside each other: the Code app's list of modules, or that of the msgs.
      ModulesTab
    | MsgsTab
    | MsgsViewport
      -- A msg in the list, by its number (MsgHistory.Entry).
    | MsgButton Int
    | ShowRoutineCheckbox
      -- Beside each other: the msgs of the last minutes, with what they did, or the log of months (AuditLog.elm).
    | RecentTab
    | LogTab
    | LogSearchInput
    | LogNewestButton
    | LogNewerButton
    | LogOlderButton
    | LogCopyButton
    | LogViewport
    | RecordButton
    | BackToEditingButton
      -- Opens the Code app's own version of the function shown.
    | EditFunctionButton
    | StartButton Start
      -- The list of the calls that were found.
    | FoundCallsButton
    | FoundCallsViewport
      -- One of them: in which msg, and its number.
    | FoundCallButton Int Int
      -- A call around the one shown, by how many are around that.
    | LevelButton Int
    | CodeViewport
    | StackViewport
      -- Part of the code: shows what it gave.
    | SpotButton Spot
      -- Steps into a call that is made there.
    | PlaceButton Place
    | ValuesViewport
      -- The row of the value the path leads to: opens or closes it.
    | ValueButton (List Int)


{-| Where a call is made, in the function that is looked at.
-}
type Place
    = -- The call of the function at this place in the source.
      CallAt Key
      -- One of the calls of a function written inside, by the place of its body and how many calls came before it.
    | InnerCall Key Int


{-| What a part of the code is about.
-}
type Spot
    = ValueAt Key
      -- A function written inside the one looked at: where it is, and its body.
    | FunctionAt Key Key


{-| What the program ran: the `update` of a msg, or the drawing of a display after it, counted from 0.
-}
type Root
    = UpdateRoot
    | DrawRoot Int


{-| The first call that is shown of a msg.
-}
type Start
    = AtRoot Root
      -- One of the calls that the search found, counted from 0 (Replay.Stepper.foundCalls).
    | AtFoundCall Int


{-| An expression by where it is in its module's text: the row and column it starts at, and where it ends.
-}
type alias Key =
    ( ( Int, Int ), ( Int, Int ) )
