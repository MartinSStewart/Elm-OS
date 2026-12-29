module Doom.Controls exposing
    ( Input(..)
    , actions
    , bind
    , classic
    , inputOf
    , inputText
    , keyCode
    , modern
    , name
    , unbind
    )

{-| Doom's controls: which key or mouse button does what, and how the app's Controls page changes them. In
DOS they were changed in a program outside the game, so Doom's own menus don't have them.

Two actions never share a key. Binding a key that another action has swaps the two.

-}

import Doom.Types
import ElmDoom.Config
import ElmDoom.Event
import Keyboard


{-| What an action is bound to: a key as Doom numbers them (ElmDoom.Event), a mouse button (0 left, 1 right, 2
middle), or nothing.
-}
type Input
    = Key Int
    | MouseButton Int
    | NoInput


actions : { keyboard : List Doom.Types.Action, mouse : List Doom.Types.Action }
actions =
    { keyboard =
        [ Doom.Types.Forward
        , Doom.Types.Back
        , Doom.Types.TurnLeft
        , Doom.Types.TurnRight
        , Doom.Types.StrafeLeft
        , Doom.Types.StrafeRight
        , Doom.Types.Fire
        , Doom.Types.Use
        , Doom.Types.Run
        , Doom.Types.StrafeOn
        ]
    , mouse = [ Doom.Types.MouseFire, Doom.Types.MouseStrafe, Doom.Types.MouseForward ]
    }


isMouse : Doom.Types.Action -> Bool
isMouse action =
    List.member action actions.mouse


{-| What Doom has for no key or button.
-}
nothing : Int
nothing =
    -1


{-| DOS Doom's: the arrows move and turn, Ctrl fires and Space opens doors. Holding Alt, or the right button,
makes turning move sideways instead.
-}
classic : ElmDoom.Config.Bindings
classic =
    ElmDoom.Config.defaultBindings


{-| As games are played now, with WASD and the mouse. No mouse button makes the mouse move sideways or forward.
-}
modern : ElmDoom.Config.Bindings
modern =
    { classic
        | up = Char.toCode 'w'
        , down = Char.toCode 's'
        , strafeLeft = Char.toCode 'a'
        , strafeRight = Char.toCode 'd'
        , use = Char.toCode 'e'
        , mouseStrafe = nothing
        , mouseForward = nothing
    }


get : Doom.Types.Action -> ElmDoom.Config.Bindings -> Int
get action bindings =
    case action of
        Doom.Types.Forward ->
            bindings.up

        Doom.Types.Back ->
            bindings.down

        Doom.Types.TurnLeft ->
            bindings.left

        Doom.Types.TurnRight ->
            bindings.right

        Doom.Types.StrafeLeft ->
            bindings.strafeLeft

        Doom.Types.StrafeRight ->
            bindings.strafeRight

        Doom.Types.Fire ->
            bindings.fire

        Doom.Types.Use ->
            bindings.use

        Doom.Types.Run ->
            bindings.speed

        Doom.Types.StrafeOn ->
            bindings.strafe

        Doom.Types.MouseFire ->
            bindings.mouseFire

        Doom.Types.MouseStrafe ->
            bindings.mouseStrafe

        Doom.Types.MouseForward ->
            bindings.mouseForward


set : Doom.Types.Action -> Int -> ElmDoom.Config.Bindings -> ElmDoom.Config.Bindings
set action code bindings =
    case action of
        Doom.Types.Forward ->
            { bindings | up = code }

        Doom.Types.Back ->
            { bindings | down = code }

        Doom.Types.TurnLeft ->
            { bindings | left = code }

        Doom.Types.TurnRight ->
            { bindings | right = code }

        Doom.Types.StrafeLeft ->
            { bindings | strafeLeft = code }

        Doom.Types.StrafeRight ->
            { bindings | strafeRight = code }

        Doom.Types.Fire ->
            { bindings | fire = code }

        Doom.Types.Use ->
            { bindings | use = code }

        Doom.Types.Run ->
            { bindings | speed = code }

        Doom.Types.StrafeOn ->
            { bindings | strafe = code }

        Doom.Types.MouseFire ->
            { bindings | mouseFire = code }

        Doom.Types.MouseStrafe ->
            { bindings | mouseStrafe = code }

        Doom.Types.MouseForward ->
            { bindings | mouseForward = code }


inputOf : Doom.Types.Action -> ElmDoom.Config.Bindings -> Input
inputOf action bindings =
    let
        code : Int
        code =
            get action bindings
    in
    if code == nothing then
        NoInput

    else if isMouse action then
        MouseButton code

    else
        Key code


{-| Binds a key to a keyboard action, or a button to a mouse one. Anything else changes nothing.
-}
bind : Doom.Types.Action -> Input -> ElmDoom.Config.Bindings -> ElmDoom.Config.Bindings
bind action input bindings =
    case input of
        Key code ->
            if isMouse action then
                bindings

            else
                swap actions.keyboard action code bindings

        MouseButton button ->
            if isMouse action then
                swap actions.mouse action button bindings

            else
                bindings

        NoInput ->
            unbind action bindings


{-| The action (one of `others`) that has the code gets what this one had.
-}
swap : List Doom.Types.Action -> Doom.Types.Action -> Int -> ElmDoom.Config.Bindings -> ElmDoom.Config.Bindings
swap others action code bindings =
    List.foldl
        (\other done ->
            if other /= action && get other bindings == code then
                set other (get action bindings) done

            else
                done
        )
        (set action code bindings)
        others


unbind : Doom.Types.Action -> ElmDoom.Config.Bindings -> ElmDoom.Config.Bindings
unbind action =
    set action nothing


name : Doom.Types.Action -> String
name action =
    case action of
        Doom.Types.Forward ->
            "Forward"

        Doom.Types.Back ->
            "Back"

        Doom.Types.TurnLeft ->
            "Turn left"

        Doom.Types.TurnRight ->
            "Turn right"

        Doom.Types.StrafeLeft ->
            "Step left"

        Doom.Types.StrafeRight ->
            "Step right"

        Doom.Types.Fire ->
            "Fire"

        Doom.Types.Use ->
            "Open doors"

        Doom.Types.Run ->
            "Run (hold)"

        Doom.Types.StrafeOn ->
            "Turning steps sideways (hold)"

        Doom.Types.MouseFire ->
            "Fire"

        Doom.Types.MouseStrafe ->
            "Turning steps sideways (hold)"

        Doom.Types.MouseForward ->
            "Forward"


inputText : Input -> String
inputText input =
    case input of
        Key code ->
            List.filter (\( _, special ) -> special == code) specialKeys
                |> List.head
                |> Maybe.map Tuple.first
                |> Maybe.withDefault (String.fromChar (Char.fromCode code) |> String.toUpper)

        MouseButton 0 ->
            "Left button"

        MouseButton 1 ->
            "Right button"

        MouseButton _ ->
            "Middle button"

        NoInput ->
            "None"


{-| Doom's numbers for the keys that don't type a letter, and what they are called.
-}
specialKeys : List ( String, Int )
specialKeys =
    [ ( "Up arrow", ElmDoom.Event.keyUpArrow )
    , ( "Down arrow", ElmDoom.Event.keyDownArrow )
    , ( "Left arrow", ElmDoom.Event.keyLeftArrow )
    , ( "Right arrow", ElmDoom.Event.keyRightArrow )
    , ( "Ctrl", ElmDoom.Event.keyRCtrl )
    , ( "Alt", ElmDoom.Event.keyRAlt )
    , ( "Shift", ElmDoom.Event.keyRShift )
    , ( "Escape", ElmDoom.Event.keyEscape )
    , ( "Enter", ElmDoom.Event.keyEnter )
    , ( "Tab", ElmDoom.Event.keyTab )
    , ( "Backspace", ElmDoom.Event.keyBackspace )
    , ( "Pause", ElmDoom.Event.keyPause )
    , ( "Space", 32 )
    , ( "F1", ElmDoom.Event.keyF1 )
    , ( "F2", ElmDoom.Event.keyF2 )
    , ( "F3", ElmDoom.Event.keyF3 )
    , ( "F4", ElmDoom.Event.keyF4 )
    , ( "F5", ElmDoom.Event.keyF5 )
    , ( "F6", ElmDoom.Event.keyF6 )
    , ( "F7", ElmDoom.Event.keyF7 )
    , ( "F8", ElmDoom.Event.keyF8 )
    , ( "F9", ElmDoom.Event.keyF9 )
    , ( "F10", ElmDoom.Event.keyF10 )
    , ( "F11", ElmDoom.Event.keyF11 )
    , ( "F12", ElmDoom.Event.keyF12 )
    ]


{-| Doom's number for a key, from Linux's (KEY\_\*), as DOS Doom's i\_video.c has them: the left and right Ctrl,
Shift and Alt are the same key, and a letter is the same with and without Shift.
-}
keyCode : Int -> Maybe Int
keyCode linuxCode =
    case linuxCode of
        42 ->
            Just ElmDoom.Event.keyRShift

        54 ->
            Just ElmDoom.Event.keyRShift

        29 ->
            Just ElmDoom.Event.keyRCtrl

        97 ->
            Just ElmDoom.Event.keyRCtrl

        56 ->
            Just ElmDoom.Event.keyRAlt

        100 ->
            Just ElmDoom.Event.keyRAlt

        87 ->
            Just ElmDoom.Event.keyF11

        88 ->
            Just ElmDoom.Event.keyF12

        119 ->
            Just ElmDoom.Event.keyPause

        _ ->
            if linuxCode >= 59 && linuxCode <= 68 then
                Just (ElmDoom.Event.keyF1 + linuxCode - 59)

            else
                case Keyboard.fromCode { shift = False, capsLock = False } linuxCode of
                    Keyboard.Character character ->
                        String.toList character |> List.head |> Maybe.map Char.toCode

                    Keyboard.Spacebar ->
                        Just 32

                    Keyboard.ArrowUp ->
                        Just ElmDoom.Event.keyUpArrow

                    Keyboard.ArrowDown ->
                        Just ElmDoom.Event.keyDownArrow

                    Keyboard.ArrowLeft ->
                        Just ElmDoom.Event.keyLeftArrow

                    Keyboard.ArrowRight ->
                        Just ElmDoom.Event.keyRightArrow

                    Keyboard.Escape ->
                        Just ElmDoom.Event.keyEscape

                    Keyboard.Enter ->
                        Just ElmDoom.Event.keyEnter

                    Keyboard.Tab ->
                        Just ElmDoom.Event.keyTab

                    Keyboard.Backspace ->
                        Just ElmDoom.Event.keyBackspace

                    Keyboard.Delete ->
                        Just ElmDoom.Event.keyBackspace

                    _ ->
                        Nothing
