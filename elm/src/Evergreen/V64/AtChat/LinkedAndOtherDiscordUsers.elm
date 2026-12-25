module Evergreen.V64.AtChat.LinkedAndOtherDiscordUsers exposing (..)

import Evergreen.V59.AtChat.Discord as Discord
import Evergreen.V59.AtChat.DiscordUserData as DiscordUserData exposing (DiscordUserLoadingData)
import Evergreen.V59.AtChat.Effect.Time as Time
import Evergreen.V59.AtChat.EmailAddress as EmailAddress exposing (EmailAddress)
import Evergreen.V59.AtChat.PersonName as PersonName exposing (PersonName)
import Evergreen.V59.AtChat.UserColor as UserColor exposing (UserColor)
import Evergreen.V64.AtChat.FileStatus as FileStatus exposing (FileHash)
import Evergreen.V64.AtChat.UserSession as UserSession exposing (DiscordFrontendUser)
import SeqDict exposing (SeqDict)


type LinkedAndOtherDiscordUsers
    = LinkedAndOtherDiscordUsers (SeqDict (Discord.Id Discord.UserId) DiscordFrontendUser) (SeqDict (Discord.Id Discord.UserId) DiscordFrontendCurrentUser)


type alias DiscordFrontendCurrentUser =
    { name : PersonName
    , color : UserColor
    , icon : Maybe FileHash
    , email : Maybe EmailAddress
    , needsAuthAgain : Bool
    , linkedAt : Time.Posix
    , isLoadingData : DiscordUserLoadingData
    }
