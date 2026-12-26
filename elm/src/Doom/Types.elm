module Doom.Types exposing (Action(..), UiId(..))

{-| The ids of the Doom app's elements: here rather than in Doom.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = -- The whole window: it gets the focus when a click in it gives it to nothing else.
      AppFrame
    | GamesViewport
      -- By their place in the player's games.
    | PlayButton Int
    | RemoveButton Int
      -- By its place in Doom.offers.
    | DownloadButton Int
    | AddressInput
    | DownloadAddressButton
      -- What the game shows.
    | Screen
    | GamesButton
    | ControlsButton
    | ActionButton Action
    | ClassicButton
    | ModernButton
      -- A link in the credits.
    | Link


{-| What can be done with a key or a mouse button (Doom.Controls).
-}
type Action
    = Forward
    | Back
    | TurnLeft
    | TurnRight
    | StrafeLeft
    | StrafeRight
    | Fire
    | Use
    | Run
    | StrafeOn
    | MouseFire
    | MouseStrafe
    | MouseForward
