module AtChat.DiscordUserData exposing (DiscordUserLoadingData(..))

import AtChat.Effect.Time as Time


type DiscordUserLoadingData
    = DiscordUserLoadedSuccessfully
    | DiscordUserLoadingData Time.Posix
    | DiscordUserLoadingFailed Time.Posix
