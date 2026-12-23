module AppList exposing (Choice(..), Chooser(..), KeyResult(..), Shortcut, choose, key, keyName, matching, opens, shortcutInit)

{-| Finding an app in the app list (the Windows key) by typing: which apps the text
typed so far finds, and what a key does to it. And the key that opens the list: the
left Windows key, plus one the user can choose.
-}

import Keyboard


type KeyResult
    = -- The text is now this.
      Typed String
    | -- Open the first app found.
      OpenFirst
    | Close
    | Ignored


key : Keyboard.Key -> String -> KeyResult
key pressed text =
    case pressed of
        Keyboard.Character character ->
            Typed (text ++ character)

        Keyboard.Spacebar ->
            Typed (text ++ " ")

        Keyboard.Backspace ->
            Typed (String.dropRight 1 text)

        Keyboard.Enter ->
            if String.trim text == "" then
                Ignored

            else
                OpenFirst

        Keyboard.Escape ->
            if text == "" then
                Close

            else
                Typed ""

        _ ->
            Ignored


{-| The key chosen to open the list (a Linux key code), and whether another is being
chosen.
-}
type alias Shortcut =
    { code : Int, chooser : Chooser }


type Chooser
    = NotChoosing
    | -- The next key pressed is the new one.
      Choosing
    | -- Still choosing: the last key pressed can't be used, for this reason.
      Refused String


shortcutInit : Shortcut
shortcutInit =
    { code = leftWindows, chooser = NotChoosing }


leftWindows : Int
leftWindows =
    125


{-| Whether a key opens (or closes) the list. The left Windows key always does, so a
chosen key that is missing (on a keyboard that was unplugged) doesn't lock the list away:
it has the only buttons for the apps and power.
-}
opens : Int -> Shortcut -> Bool
opens code shortcut =
    code == leftWindows || code == shortcut.code


type Choice
    = Chosen Int
    | Cancelled
    | NotUsable String


{-| What pressing a key does while the list's key is being chosen.
-}
choose : Int -> Choice
choose code =
    let
        typing : Choice
        typing =
            NotUsable "is used for typing"

        taken : Choice
        taken =
            NotUsable "already does something else"
    in
    case Keyboard.fromCode { shift = False, capsLock = False } code of
        Keyboard.Escape ->
            Cancelled

        Keyboard.Character _ ->
            typing

        Keyboard.Spacebar ->
            typing

        Keyboard.Backspace ->
            typing

        Keyboard.Delete ->
            typing

        Keyboard.Enter ->
            typing

        Keyboard.Tab ->
            typing

        Keyboard.ArrowLeft ->
            typing

        Keyboard.ArrowRight ->
            typing

        Keyboard.ArrowUp ->
            typing

        Keyboard.ArrowDown ->
            typing

        Keyboard.Home ->
            typing

        Keyboard.End ->
            typing

        Keyboard.PageUp ->
            typing

        Keyboard.PageDown ->
            typing

        Keyboard.F2 ->
            taken

        Keyboard.PrintScreen ->
            taken

        Keyboard.BrightnessDown ->
            taken

        Keyboard.BrightnessUp ->
            taken

        Keyboard.VolumeMute ->
            taken

        Keyboard.VolumeDown ->
            taken

        Keyboard.VolumeUp ->
            taken

        Keyboard.ScrollLock ->
            Chosen code

        Keyboard.Windows ->
            Chosen code

        Keyboard.Other ->
            Chosen code


keyName : Int -> String
keyName code =
    if code >= 59 && code <= 68 then
        "F" ++ String.fromInt (code - 58)

    else
        case code of
            69 ->
                "Num Lock"

            70 ->
                "Scroll Lock"

            87 ->
                "F11"

            88 ->
                "F12"

            110 ->
                "Insert"

            119 ->
                "Pause"

            125 ->
                "Left Windows"

            126 ->
                "Right Windows"

            127 ->
                "Menu"

            464 ->
                "Fn"

            _ ->
                "Key " ++ String.fromInt code


{-| The apps whose names have the text in them, whatever its case and spaces, in the
order given, but those with a word starting with it first: "e" finds Email before News.
All of them while nothing is typed.
-}
matching : String -> List ( app, String ) -> List ( app, String )
matching text apps =
    let
        wanted : String
        wanted =
            simplified text

        startsWord : ( app, String ) -> Bool
        startsWord ( _, name ) =
            startsOfWords (String.words name)
                |> List.any (String.startsWith wanted)

        ( first, others ) =
            List.filter (\( _, name ) -> String.contains wanted (simplified name)) apps
                |> List.partition startsWord
    in
    first ++ others


{-| The name from each of its words on: "hackernews" and "news".
-}
startsOfWords : List String -> List String
startsOfWords words =
    case words of
        [] ->
            []

        _ :: rest ->
            simplified (String.concat words) :: startsOfWords rest


simplified : String -> String
simplified text =
    String.words text |> String.concat |> String.toLower
