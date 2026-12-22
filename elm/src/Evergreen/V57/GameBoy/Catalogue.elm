module Evergreen.V57.GameBoy.Catalogue exposing (..)

{-| The games on Homebrew Hub (<https://hh.gbdev.io>), as the Game Boy app lists them.
-}

import Dict
import Json.Decode


type alias Game =
    { title : String
    , authors : List String
    , -- Most don't say.
      license : Maybe String
    , -- Where the game itself is.
      address : String
    , -- Where its first screenshot is.
      picture : Maybe String
    }
