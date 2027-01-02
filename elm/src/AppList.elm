module AppList exposing (KeyResult(..), key, matching, opens)

{-| Finding an app in the app list (the Windows key) by typing: which apps the text
typed so far finds, and what a key does to it.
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


{-| Whether a key (a Linux key code) opens or closes the list: the left Windows key.
-}
opens : Int -> Bool
opens code =
    code == 125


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
