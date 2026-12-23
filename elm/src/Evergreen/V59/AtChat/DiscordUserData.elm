module Evergreen.V59.AtChat.DiscordUserData exposing (..)

import Evergreen.V59.AtChat.Effect.Time as Time


type DiscordUserLoadingData
    = DiscordUserLoadedSuccessfully
    | DiscordUserLoadingData Time.Posix
    | DiscordUserLoadingFailed Time.Posix
