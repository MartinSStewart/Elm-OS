module Evergreen.V60.AppList exposing (..)

{-| Finding an app in the app list (the Windows key) by typing: which apps the text
typed so far finds, and what a key does to it. And the key that opens the list: the
left Windows key, plus one the user can choose.
-}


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
