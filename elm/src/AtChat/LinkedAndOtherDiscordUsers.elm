module AtChat.LinkedAndOtherDiscordUsers exposing
    ( DiscordFrontendCurrentUser
    , LinkedAndOtherDiscordUsers(..)
    , addOtherUser
    )

import AtChat.Discord as Discord
import AtChat.DiscordUserData as DiscordUserData exposing (DiscordUserLoadingData)
import AtChat.Effect.Time as Time
import AtChat.EmailAddress as EmailAddress exposing (EmailAddress)
import AtChat.FileStatus as FileStatus exposing (FileHash)
import AtChat.PersonName as PersonName exposing (PersonName)
import AtChat.UserColor as UserColor exposing (UserColor)
import AtChat.UserSession as UserSession exposing (DiscordFrontendUser)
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


{-| Only adds other user if they aren't already a linked user
-}
addOtherUser :
    Discord.Id Discord.UserId
    -> DiscordFrontendUser
    -> LinkedAndOtherDiscordUsers
    -> LinkedAndOtherDiscordUsers
addOtherUser userId otherUser ((LinkedAndOtherDiscordUsers otherUsers2 linkedUsers2) as linkedAndOther) =
    if SeqDict.member userId linkedUsers2 then
        linkedAndOther

    else
        LinkedAndOtherDiscordUsers (SeqDict.insert userId otherUser otherUsers2) linkedUsers2
