module Doom.Machine exposing
    ( Machine
    , News(..)
    , empty
    , frame
    , hasMouse
    , isInPlay
    , isRunning
    , key
    , leave
    , mouseButton
    , mouseMoved
    , picture
    , pictureColumns
    , setBindings
    , start
    , takeMouse
    , wait
    , wantsMouse
    )

{-| The game while it is played (ElmDoom.Engine), and its picture. The app keeps its sounds (Doom.Sounds), as they
have LargeData.

All of it is saved but for what is made from the WAD, which is most of it and never changes (tools/wire's
`unsavedInDoom`). `frame` makes that again when it is missing: after a restart, and after `leave`.

-}

import Array
import Bitwise
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Doom.Screen
import Doom.Sounds
import Duration exposing (Duration)
import ElmDoom.Audio
import ElmDoom.Config
import ElmDoom.Engine
import ElmDoom.Event
import ElmDoom.Video
import Image exposing (Image)
import LargeData exposing (LargeData)
import Time


type Machine
    = Machine (Maybe Running)


type alias Running =
    { doom : ElmDoom.Engine.Model
    , -- What `picture` was made of: the number of the frame, and its colours.
      shown : Int
    , colors : Doom.Screen.Colors
    , picture : Image
    , -- How wide the screen it was made of is.
      columns : Int
    , -- The mouse is the game's, and which of its buttons are held (as ElmDoom.Event.Mouse has them).
      hasMouse : Bool
    , buttons : Int
    , -- It stands still, until the next frame.
      isWaiting : Bool
    , -- How many times the player had saved.
      saveCount : Int
    }


{-| What a frame did that the app keeps.
-}
type News
    = -- All of the player's saved games.
      Saved (Dict Int Bytes)
      -- With Quit in the game's menu.
    | Quit


empty : Machine
empty =
    Machine Nothing


start :
    { wad : Bytes
    , settings : ElmDoom.Config.Settings
    , bindings : ElmDoom.Config.Bindings
    , saves : Dict Int Bytes
    , now : Time.Posix
    }
    -> Result String { machine : Machine, sounds : Doom.Sounds.Sounds }
start { wad, settings, bindings, saves, now } =
    let
        options : ElmDoom.Engine.Options
        options =
            ElmDoom.Engine.defaultOptions
    in
    ElmDoom.Engine.start
        { options | settings = settings, bindings = bindings, savedGames = saves, quitToTitle = False }
        wad
        |> Result.map
            (\( doom, commands ) ->
                let
                    colors : Doom.Screen.Colors
                    colors =
                        Doom.Screen.colors (ElmDoom.Engine.wad doom) (ElmDoom.Engine.view doom)
                in
                { machine =
                    Machine
                        (Just
                            { doom = doom
                            , shown = 0
                            , colors = colors
                            , picture = Doom.Screen.toImage colors (ElmDoom.Engine.view doom).pixels
                            , columns = Doom.Screen.width
                            , hasMouse = False
                            , buttons = 0
                            , isWaiting = False
                            , saveCount = 0
                            }
                        )
                , sounds = play now doom commands Doom.Sounds.none
                }
            )


play : Time.Posix -> ElmDoom.Engine.Model -> List ElmDoom.Audio.Command -> Doom.Sounds.Sounds -> Doom.Sounds.Sounds
play now doom commands sounds =
    List.foldl (Doom.Sounds.perform (ElmDoom.Engine.wad doom) now) sounds commands


isRunning : Machine -> Bool
isRunning (Machine machine) =
    case machine of
        Just _ ->
            True

        Nothing ->
            False


picture : Machine -> Maybe Image
picture (Machine machine) =
    Maybe.map .picture machine


{-| How many of Doom's pixels across the picture is.
-}
pictureColumns : Machine -> Int
pictureColumns (Machine machine) =
    Maybe.map .columns machine |> Maybe.withDefault Doom.Screen.width


update : (Running -> Running) -> Machine -> Machine
update change (Machine machine) =
    Machine (Maybe.map change machine)


{-| `wad` is the one it was started with. `columns` is how wide the screen is to be: `Doom.Screen.width`, or more to
show more at the sides.
-}
frame :
    { elapsed : Duration, now : Time.Posix, wad : LargeData Bytes, columns : Int }
    -> Machine
    -> Doom.Sounds.Sounds
    -> { machine : Machine, sounds : Doom.Sounds.Sounds, settings : Maybe ElmDoom.Config.Settings, news : List News }
frame { elapsed, now, wad, columns } (Machine machine) before =
    case machine of
        Just running ->
            let
                whole : ElmDoom.Engine.Model
                whole =
                    if ElmDoom.Engine.needsWad running.doom then
                        ElmDoom.Engine.restore (LargeData.get wad) running.doom

                    else
                        running.doom

                ( doom, commands ) =
                    ElmDoom.Engine.update
                        (ElmDoom.Engine.Tick (Duration.inMilliseconds elapsed))
                        (ElmDoom.Engine.setScreenWidth columns whole)

                sounds : Doom.Sounds.Sounds
                sounds =
                    (if running.isWaiting then
                        Doom.Sounds.resume now before

                     else
                        before
                    )
                        |> play now doom commands
                        |> Doom.Sounds.frame now

                next : Running
                next =
                    { running
                        | doom = doom
                        , isWaiting = False
                        , hasMouse = running.hasMouse && takesMouse doom
                        , saveCount = ElmDoom.Engine.saveCount doom
                    }
            in
            { machine = Machine (Just (draw (letGoOfButtons running next)))
            , sounds = sounds
            , settings = Just (ElmDoom.Engine.settings doom)
            , news =
                List.concat
                    [ if ElmDoom.Engine.saveCount doom /= running.saveCount then
                        [ Saved (ElmDoom.Engine.savedGames doom) ]

                      else
                        []
                    , if ElmDoom.Engine.finished doom then
                        [ Quit ]

                      else
                        []
                    ]
            }

        Nothing ->
            { machine = Machine Nothing, sounds = before, settings = Nothing, news = [] }


{-| Makes the picture again if Doom has drawn a new one.
-}
draw : Running -> Running
draw running =
    if ElmDoom.Engine.frames running.doom == running.shown then
        running

    else
        let
            screen =
                ElmDoom.Engine.view running.doom

            colors : Doom.Screen.Colors
            colors =
                if screen.palette == running.colors.palette && screen.gamma == running.colors.gamma then
                    running.colors

                else
                    Doom.Screen.colors (ElmDoom.Engine.wad running.doom) screen
        in
        { running
            | shown = ElmDoom.Engine.frames running.doom
            , colors = colors
            , picture = Doom.Screen.toImage colors screen.pixels
            , columns = Array.length (ElmDoom.Video.columns screen.pixels)
        }


{-| For a game that isn't played now: without what is made from the WAD.
-}
leave : Machine -> Machine
leave machine =
    update (\running -> { running | doom = ElmDoom.Engine.withoutWad running.doom }) (wait machine)


{-| The game stands still, and lets go of the mouse, until the next `frame`.
-}
wait : Machine -> Machine
wait =
    update
        (\running ->
            if running.isWaiting then
                running

            else
                letGoOfButtons running { running | isWaiting = True, hasMouse = False }
        )


send : ElmDoom.Event.Event -> Running -> Running
send event running =
    { running | doom = ElmDoom.Engine.update (ElmDoom.Engine.Event event) running.doom |> Tuple.first }


{-| By Doom's number for it (Doom.Controls.keyCode).
-}
key : { code : Int, isDown : Bool } -> Machine -> Machine
key { code, isDown } =
    update
        (send
            (if isDown then
                ElmDoom.Event.KeyDown code

             else
                ElmDoom.Event.KeyUp code
            )
        )


{-| Whether the player is in the middle of a game, without a menu or a message in front of it.
-}
takesMouse : ElmDoom.Engine.Model -> Bool
takesMouse doom =
    ElmDoom.Engine.inGame doom && not (ElmDoom.Engine.menuActive doom) && not (ElmDoom.Engine.paused doom)


{-| Whether the player is in the middle of a game, without a menu or a message in front of it.
-}
isInPlay : Machine -> Bool
isInPlay (Machine machine) =
    case machine of
        Just running ->
            takesMouse running.doom

        Nothing ->
            False


{-| Whether it has a use for the mouse, which it doesn't have.
-}
wantsMouse : Machine -> Bool
wantsMouse (Machine machine) =
    case machine of
        Just running ->
            takesMouse running.doom && not running.hasMouse

        Nothing ->
            False


hasMouse : Machine -> Bool
hasMouse (Machine machine) =
    case machine of
        Just running ->
            running.hasMouse

        Nothing ->
            False


takeMouse : Machine -> Machine
takeMouse =
    update (\running -> { running | hasMouse = takesMouse running.doom })


{-| When the mouse isn't the game's any more, its buttons go up for the game.
-}
letGoOfButtons : Running -> Running -> Running
letGoOfButtons before after =
    if before.hasMouse && not after.hasMouse && after.buttons /= 0 then
        send (ElmDoom.Event.Mouse 0 0 0) { after | buttons = 0 }

    else
        after


{-| By how much, as the mouse counts, right and down.
-}
mouseMoved : { right : Int, down : Int } -> Machine -> Machine
mouseMoved { right, down } =
    update
        (\running ->
            if running.hasMouse then
                -- Four times as in i_video.c.
                send (ElmDoom.Event.Mouse running.buttons (4 * right) (-4 * down)) running

            else
                running
        )


{-| 0 is the left one, 1 the right one, 2 the middle one.
-}
mouseButton : { button : Int, isDown : Bool } -> Machine -> Machine
mouseButton { button, isDown } =
    update
        (\running ->
            if running.hasMouse && button >= 0 && button <= 2 then
                let
                    bit : Int
                    bit =
                        Bitwise.shiftLeftBy button 1

                    buttons : Int
                    buttons =
                        if isDown then
                            Bitwise.or bit running.buttons

                        else
                            Bitwise.and (7 - bit) running.buttons
                in
                send (ElmDoom.Event.Mouse buttons 0 0) { running | buttons = buttons }

            else
                running
        )


setBindings : ElmDoom.Config.Bindings -> Machine -> Machine
setBindings bindings =
    update (\running -> { running | doom = ElmDoom.Engine.setBindings bindings running.doom })
