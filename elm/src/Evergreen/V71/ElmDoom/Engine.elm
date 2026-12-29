module Evergreen.V71.ElmDoom.Engine exposing (..)

{-| Doom (linuxdoom-1.10) as an Elm program, frame for frame the original: give it a
WAD's bytes, feed it time and the player's keys and mouse, and show the screen it
gives back and play the sounds it asks for.

    import Doom
    import ElmDoom.Event as Event

    type alias Model =
        Result String ElmDoom.Model

    init : Bytes -> ( Model, List ElmDoom.Audio.Command )
    init wadBytes =
        case Doom.init wadBytes of
            Ok ( doom, sounds ) ->
                ( Ok doom, sounds )

            Err problem ->
                ( Err problem, [] )

    -- with Browser.Events.onAnimationFrameDelta Frame, onKeyDown, onKeyUp:
    --     Frame ms ->    Doom.update (ElmDoom.Tick ms) doom
    --     KeyDown code -> Doom.update (ElmDoom.Event (Event.KeyDown code)) doom
    --     KeyUp code ->   Doom.update (ElmDoom.Event (Event.KeyUp code)) doom
    --     MouseMoved buttons dx dy -> Doom.update (ElmDoom.Event (Event.Mouse buttons dx dy)) doom
    -- then draw `Doom.view doom` (palette indices, the palette and the gamma level),
    -- play the `ElmDoom.Audio.Command`s update gave back, and keep `Doom.savedGames doom`
    -- and `Doom.settings doom` for next time (hand them back in `start`'s options).

The game loop runs at 35 passes a second, whatever the frame rate: `Tick` adds up
the time that has passed and runs a pass of the original's D\_DoomLoop for every
1/35 of a second (at most `maxCatchUp` at once: after a long pause the game doesn't
race ahead; and the time a pass that starts a melt takes, loading a level, isn't
made up for). Each pass shows one frame. While the screen melts from one game state
to the next, each 1/35 of a second shows the melt's next frame instead (the original
spends its D\_Display wipe loop's frames the same way), and events wait for the
next pass. The same events at the same passes give the same frames.

The menu's Quit goes back to the title (a page can't exit); `Options.quitToTitle`
False makes it end the game (`finished`) as I\_Quit does.


# Starting

@docs Model, init, Options, defaultOptions, start


# Running

@docs Msg, update, msPerTic, maxCatchUp


# Showing it

@docs view, setScreenWidth, frames, settings, savedGames, saveCount, finished


# Reading the game

@docs inGame, paused, wad, error


# Controls

@docs menuActive, bindings, setBindings


# Saving all of it (added for Elm OS)

@docs withoutWad, needsWad, restore

-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Evergreen.V70.ElmDoom.Config exposing (Bindings, Settings)
import Evergreen.V70.ElmDoom.Defs as Defs
import Evergreen.V70.ElmDoom.Event exposing (Event)
import Evergreen.V70.ElmDoom.Game as Game exposing (Game)
import Evergreen.V70.ElmDoom.Wad as Wad exposing (Wad)
import Evergreen.V71.ElmDoom.Shell as Shell exposing (Shell)


{-| The running program, the events waiting for the next pass, the time that
hasn't made a whole tic yet, how many frames have been shown, and whether the last
pass started a melt (`meltStarted`: the time until the next `Tick` was spent
drawing the new screen, which the melt's clock doesn't count).
-}
type Model
    = Model
        { shell : Shell
        , events : List Event
        , pendingMs : Float
        , frames : Int
        , meltStarted : Bool
        }


{-| What happens.

  - `Tick ms`: this many milliseconds have passed.
  - `Event`: a key went down or up, or the mouse moved or clicked (Doom key codes,
    see `ElmDoom.Event`).
  - `SavedGames`: the host's saved game slots (0 to 5), if it has them later than
    `start`.

-}
type Msg
    = Tick Float
    | Event Event
    | SavedGames (Dict Int Bytes)
