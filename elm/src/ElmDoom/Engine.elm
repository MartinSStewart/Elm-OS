module ElmDoom.Engine exposing
    ( Model, init, Options, defaultOptions, start
    , Msg(..), update, msPerTic, maxCatchUp
    , view, setScreenWidth, frames, settings, savedGames, saveCount, finished
    , inGame, paused, wad, error
    , menuActive, bindings, setBindings
    , withoutWad, needsWad, restore
    )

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
import ElmDoom.Audio exposing (Command)
import ElmDoom.Config exposing (Bindings, Settings, Skill(..))
import ElmDoom.Data.Load as DataLoad
import ElmDoom.Defs as Defs
import ElmDoom.Event exposing (Event)
import ElmDoom.Game as Game exposing (Game)
import ElmDoom.Screen exposing (Screen)
import ElmDoom.Shell as Shell exposing (Shell)
import ElmDoom.Wad as Wad exposing (Wad)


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


{-| How to start: D\_DoomMain's command line, the configuration, the saved games.

  - `warp`: `-warp`, start this level straight away: `( episode, map )` (episode 1
    for a Doom II WAD), at `skill` (`Medium` if it's `Nothing`).
  - `skill`: `-skill`; `episode`: `-episode`, start that episode's first level.
  - `playdemo`: `-playdemo`, play this demo (a demo lump's bytes) and finish.
  - `nomonsters`, `respawn`, `fast`: the command line switches of the same names.
  - `settings`, `bindings`: the configuration (`ElmDoom.Config`), as `settings` and
    `bindings` gave them last time.
  - `savedGames`: the saved game slots (0 to 5), as `savedGames` gave them.
  - `quitToTitle`: the menu's Quit goes back to the title (True), or ends the game
    (`finished`) as I\_Quit does.
  - `soundChannels`: how many sound effects can play at once (`snd_channels`, 3 in
    DOS v1.9's default configuration).

-}
type alias Options =
    { warp : Maybe ( Int, Int )
    , skill : Maybe Skill
    , episode : Maybe Int
    , playdemo : Maybe Bytes
    , nomonsters : Bool
    , respawn : Bool
    , fast : Bool
    , settings : Settings
    , bindings : Bindings
    , savedGames : Dict Int Bytes
    , quitToTitle : Bool
    , soundChannels : Int
    }


{-| The title and demo loop, with m\_misc.c's default settings and key bindings, and
no saved games.
-}
defaultOptions : Options
defaultOptions =
    let
        o =
            Shell.defaultOptions
    in
    { warp = o.warp
    , skill = Nothing
    , episode = o.episode
    , playdemo = o.playdemo
    , nomonsters = o.nomonsters
    , respawn = o.respawn
    , fast = o.fast
    , settings = o.settings
    , bindings = o.bindings
    , savedGames = o.savedGames
    , quitToTitle = o.quitToTitle
    , soundChannels = o.soundChannels
    }


shellOptions : Options -> Shell.Options
shellOptions o =
    { warp = o.warp
    , skill = Maybe.map defsSkill o.skill
    , episode = o.episode
    , playdemo = o.playdemo
    , nomonsters = o.nomonsters
    , respawn = o.respawn
    , fast = o.fast
    , settings = o.settings
    , bindings = o.bindings
    , savedGames = o.savedGames
    , quitToTitle = o.quitToTitle
    , soundChannels = o.soundChannels
    }


defsSkill : Skill -> Defs.Skill
defsSkill skill =
    case skill of
        Baby ->
            Defs.Baby

        Easy ->
            Defs.Easy

        Medium ->
            Defs.Medium

        Hard ->
            Defs.Hard

        Nightmare ->
            Defs.Nightmare


{-| Start the WAD's game at the title, as the original does with no options. Gives
the first sound commands (the volumes, the title music comes with the first pass).
-}
init : Bytes -> Result String ( Model, List Command )
init =
    start defaultOptions


{-| Start some other way:

    Doom.start { defaultOptions | warp = Just ( 1, 3 ), skill = Just ElmDoom.Config.Hard } wadBytes

-}
start : Options -> Bytes -> Result String ( Model, List Command )
start options bytes =
    Wad.fromBytes bytes
        |> Result.andThen
            (\w ->
                DataLoad.fromWad w
                    |> Result.map
                        (\data ->
                            let
                                ( shell, out ) =
                                    Shell.init (shellOptions options) w data
                            in
                            ( Model { shell = shell, events = [], pendingMs = 0, frames = 0, meltStarted = False }
                            , out.audio
                            )
                        )
            )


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


{-| How long a tic lasts: 1000 / 35 ms.
-}
msPerTic : Float
msPerTic =
    1000 / 35


{-| The most passes (or melt frames) one `Tick` runs.
-}
maxCatchUp : Int
maxCatchUp =
    4


{-| Advance the program. Gives back the sound and music commands, in order.
-}
update : Msg -> Model -> ( Model, List Command )
update msg (Model m) =
    case msg of
        Tick ms ->
            let
                -- the melt's first step comes a tic after it started, however
                -- long the pass that started it took (D_Display starts the wipe's
                -- clock once the new screen is drawn, after a level has loaded)
                pending =
                    if m.meltStarted then
                        msPerTic

                    else
                        m.pendingMs + max 0 ms

                due =
                    floor (pending / msPerTic)

                left =
                    if due > maxCatchUp then
                        0

                    else
                        pending - toFloat due * msPerTic
            in
            step (min maxCatchUp due) ( Model { m | pendingMs = left, meltStarted = False }, [] )

        Event ev ->
            ( Model { m | events = m.events ++ [ ev ] }, [] )

        SavedGames slots ->
            ( Model { m | shell = Shell.setSavedGames slots m.shell }, [] )


step : Int -> ( Model, List Command ) -> ( Model, List Command )
step n ( Model m, audio ) =
    if n <= 0 || Shell.finished m.shell then
        ( Model m, audio )

    else if Shell.wiping m.shell then
        let
            ( shell, out ) =
                Shell.wipeStep m.shell
        in
        step (n - 1) ( Model { m | shell = shell, frames = m.frames + List.length out.frames }, audio ++ out.audio )

    else
        let
            ( shell, out ) =
                Shell.iteration m.events m.shell

            next =
                { m | shell = shell, events = [], frames = m.frames + List.length out.frames }
        in
        if Shell.wiping shell then
            -- a melt started: its steps wait for the next Tick
            ( Model { next | meltStarted = True, pendingMs = 0 }, audio ++ out.audio )

        else
            step (n - 1) ( Model next, audio ++ out.audio )


{-| The screen to show now.
-}
view : Model -> Screen
view (Model m) =
    Shell.screen m.shell


{-| How many frames the program has shown so far (a pass of the loop or a step of
the melt each shows one): a host only has to draw `view` again when it changes.
-}
frames : Model -> Int
frames (Model m) =
    m.frames


{-| The settings (screen size, volumes, mouse sensitivity...) as the menu left them.
-}
settings : Model -> Settings
settings (Model m) =
    Shell.menuSettings m.shell


{-| The saved game slots, with any the player saved.
-}
savedGames : Model -> Dict Int Bytes
savedGames (Model m) =
    Shell.savedGames m.shell


{-| How many games the player has saved: store `savedGames` again when it changes
(Elm can't compare `Bytes` for equality).
-}
saveCount : Model -> Int
saveCount (Model m) =
    Shell.saveCount m.shell


{-| Whether the program has ended (a -playdemo demo is over, or Quit without
`quitToTitle`).
-}
finished : Model -> Bool
finished (Model m) =
    Shell.finished m.shell


game : Model -> Game
game (Model m) =
    Shell.game m.shell


{-| Whether the player is in a game they started: not the title pages and demos.
-}
inGame : Model -> Bool
inGame model =
    let
        g =
            game model
    in
    g.state /= Game.DemoScreen && not g.demoplayback


{-| Whether the game is paused with the pause key. (The menu stops a game too while
it is up, see `menuActive`.)
-}
paused : Model -> Bool
paused model =
    (game model).paused


{-| The WAD the game plays: for the host's sounds (`ElmDoom.Audio`'s lumps, GENMIDI for
the music) and the palette (PLAYPAL).
-}
wad : Model -> Wad
wad model =
    (game model).wad


{-| Why the game stopped, if a level couldn't be loaded.
-}
error : Model -> Maybe String
error model =
    (game model).error


{-| Whether the menu, or one of its messages ("are you sure?"), is on the screen: a
host that captured the mouse for the game can let it go meanwhile.
-}
menuActive : Model -> Bool
menuActive (Model m) =
    Shell.menuActive m.shell


{-| The key and mouse button bindings the game reads the player's controls with
(`ElmDoom.Input.Bindings`; `Options.bindings` at the start).
-}
bindings : Model -> Bindings
bindings (Model m) =
    Shell.bindings m.shell


{-| Show a screen this wide from the next frame on: 320 (the original's, which is 4:3 once stretched to the
original's pixels) or more, up to 640, to show more of the view at the sides. Menus, the status bar and the other
things drawn flat stay 320 wide, in the middle. A wider screen has the view at its full width, whatever the menu's
screen size. The width is rounded down to a multiple of 4. The same width changes nothing.
-}
setScreenWidth : Int -> Model -> Model
setScreenWidth width (Model m) =
    Model { m | shell = Shell.setScreenWidth width m.shell }


{-| Change the bindings, from the next tic on, as DOS's setup program did between
games. The same bindings give the same frames.
-}
setBindings : Bindings -> Model -> Model
setBindings b (Model m) =
    Model { m | shell = Shell.setBindings b m.shell }


{-| What Elm OS keeps of it while it isn't played: without what is made from the WAD, and the functions. That is
also what is left after it was saved.
-}
withoutWad : Model -> Model
withoutWad (Model m) =
    Model { m | shell = Shell.withoutWad m.shell }


{-| Whether it has no WAD, so it can't go on before `restore`.
-}
needsWad : Model -> Bool
needsWad model =
    Wad.numLumps (wad model) == 0


{-| Makes what is missing again, from the bytes of the same WAD. The same frames follow as if it was never gone.
-}
restore : Bytes -> Model -> Model
restore bytes (Model m) =
    case Wad.fromBytes bytes |> Result.andThen (\w -> DataLoad.fromWad w |> Result.map (Tuple.pair w)) of
        Ok ( w, data ) ->
            Model { m | shell = Shell.restore w data m.shell }

        Err _ ->
            Model m
