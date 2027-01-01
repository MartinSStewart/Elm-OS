module AtChat.Discord exposing
    ( AvatarHash(..)
    , ChannelId(..)
    , ErrorCode(..)
    , GuildId(..)
    , HttpError(..)
    , Id(..)
    , ImageHash(..)
    , IntegrationId(..)
    , MessageId(..)
    , OptionalData(..)
    , Overwrite
    , PartialUser
    , Permissions
    , PrivateChannelId(..)
    , RateLimit
    , Role
    , RoleColors
    , RoleIconHash(..)
    , RoleId(..)
    , RoleOrUserId(..)
    , RoleTags
    , StickerFormatType(..)
    , StickerId(..)
    , SubscriptionListingId(..)
    , User
    , UserAuth
    , UserDiscriminator(..)
    , UserId(..)
    , idToString
    , idToUInt64
    )

import AtChat.SafeJson as SafeJson exposing (SafeJson)
import AtChat.UInt64 as UInt64 exposing (UInt64)
import Duration exposing (Duration)


{-| OpaqueVariants
-}
type Id idType
    = Id UInt64


type MessageId
    = MessageId Never


type UserId
    = UserId Never


type RoleId
    = RoleId Never


type IntegrationId
    = IntegrationId Never


type SubscriptionListingId
    = SubscriptionListingId Never


type ChannelId
    = ChannelId Never


{-| Only for user tokens. Bots can't access private channels
-}
type PrivateChannelId
    = PrivateChannelId Never


type GuildId
    = GuildId Never


type StickerId
    = StickerId Never


idToString : Id idType -> String
idToString id =
    idToUInt64 id |> UInt64.toString


idToUInt64 : Id idType -> UInt64
idToUInt64 (Id id) =
    id


type alias UserAuth =
    { token : String, userAgent : String, xSuperProperties : SafeJson }


type OptionalData a
    = Included a
    | Missing


{-| These are possible error responses you can get when making an HTTP request.

  - `NotModified304`: The entity was not modified (no action was taken).
  - `BadRequest400`: The request was improperly formatted, or the server couldn't understand it.
    A 400 response without an error code, such as changing your avatar too fast, is an `UnexpectedError` instead.
  - `Unauthorized401`: The `Authorization` header was missing or invalid.
  - `Forbidden403`: The `Authorization` token you passed did not have permission to the resource.
  - `NotFound404`: The resource at the location specified doesn't exist.
  - `TooManyRequests429`: You are being rate limited, see [Rate Limits](https://discord.com/developers/docs/topics/rate-limits#rate-limits).
  - `GatewayUnavailable502`: There was not a gateway available to process your request. Wait a bit and retry.
  - `ServerError5xx`: The server had an error processing your request (these are rare).
  - `NetworkError`: You don't have an internet connection, you're getting blocked by CORS, etc.
  - `Timeout`: The request took too long to complete.
  - `UnexpectedError`: Something that shouldn't have happened, happened.
    Maybe file a github issue about this including the contents of the unknown error and the context when you got it?

-}
type HttpError
    = NotModified304 ErrorCode
    | BadRequest400 ErrorCode
    | Unauthorized401 ErrorCode
    | Forbidden403 ErrorCode
    | NotFound404 ErrorCode
      -- This is disabled because, provided there are no bugs in this package, this should never happen.
      --| MethodNotAllowed405 { headers : Dict String String, body : String }
    | TooManyRequests429 RateLimit
    | GatewayUnavailable502 ErrorCode
    | ServerError5xx { statusCode : Int, errorCode : ErrorCode }
    | NetworkError
    | Timeout
    | UnexpectedError String


type ErrorCode
    = GeneralError0
    | UnknownAccount10001
    | UnknownApp10002
    | UnknownChannel10003
    | UnknownGuild10004
    | UnknownIntegration1005
    | UnknownInvite10006
    | UnknownMember10007
    | UnknownMessage10008
    | UnknownPermissionOverwrite10009
    | UnknownProvider10010
    | UnknownRole10011
    | UnknownToken10012
    | UnknownUser10013
    | UnknownEmoji10014
    | UnknownWebhook10015
    | UnknownBan10026
    | UnknownSku10027
    | UnknownStoreListing10028
    | UnknownEntitlement10029
    | UnknownBuild10030
    | UnknownLobby10031
    | UnknownBranch10032
    | UnknownRedistributable10036
    | BotsCannotUseThisEndpoint20001
    | OnlyBotsCanUseThisEndpoint20002
    | MaxNumberOfGuilds30001
    | MaxNumberOfFriends30002
    | MaxNumberOfPinsForChannel30003
    | MaxNumberOfGuildsRoles30005
    | MaxNumberOfWebhooks30007
    | MaxNumberOfReactions30010
    | MaxNumberOfGuildChannels30013
    | MaxNumberOfAttachmentsInAMessage30015
    | MaxNumberOfInvitesReached30016
    | UnauthorizedProvideAValidTokenAndTryAgain40001
    | VerifyYourAccount40002
    | RequestEntityTooLarge40005
    | FeatureTemporarilyDisabledServerSide40006
    | UserIsBannedFromThisGuild40007
    | MissingAccess50001
    | InvalidAccountType50002
    | CannotExecuteActionOnADmChannel50003
    | GuildWidgetDisabled50004
    | CannotEditAMessageAuthoredByAnotherUser50005
    | CannotSendAnEmptyMessage50006
    | CannotSendMessagesToThisUser50007
    | CannotSendMessagesInAVoiceChannel50008
    | ChannelVerificationLevelTooHigh50009
    | OAuth2AppDoesNotHaveABot50010
    | OAuth2AppLimitReached50011
    | InvalidOAuth2State50012
    | YouLackPermissionsToPerformThatAction50013
    | InvalidAuthenticationTokenProvided50014
    | NoteWasTooLong50015
    | ProvidedTooFewOrTooManyMessagesToDelete50016
    | MessageCanOnlyBePinnedToChannelItIsIn50019
    | InviteCodeWasEitherInvalidOrTaken50020
    | CannotExecuteActionOnASystemMessage50021
    | InvalidOAuth2AccessTokenProvided50025
    | MessageProvidedWasTooOldToBulkDelete50034
    | InvalidFormBody50035
    | InviteWasAcceptedToAGuildTheAppsBotIsNotIn50036
    | InvalidApiVersionProvided50041
    | ReactionWasBlocked90001
    | ApiIsCurrentlyOverloaded130000


{-| Additional info about a rate limit error.

  - `retryAfter`: How long until you can make a new request
  - `isGlobal`: Does this rate limit affect this specific request type or does it affect all requests?

-}
type alias RateLimit =
    { retryAfter : Duration
    , isGlobal : Bool

    -- This isn't needed as it just says the same thing everytime.
    --, message : String
    }


{-| <https://docs.discord.food/resources/guild#role-object>
-}
type alias Role =
    { id : Id RoleId
    , name : String
    , description : Maybe String
    , colors : OptionalData RoleColors
    , hoist : Bool
    , icon : Maybe (ImageHash RoleIconHash)
    , unicodeEmoji : Maybe String
    , position : Int
    , permissions : Permissions
    , managed : Bool
    , mentionable : Bool
    , flags : OptionalData Int
    , tags : OptionalData RoleTags

    -- version field excluded (only included in gateway guild role events)
    }


type alias RoleColors =
    { primaryColor : Int
    , secondaryColor : Maybe Int
    , tertiaryColor : Maybe Int
    }


{-| The tags this role has. Boolean tags are represented by Discord as fields
that are present and set to null when true, and absent when false.
-}
type alias RoleTags =
    { botId : OptionalData (Id UserId)
    , integrationId : OptionalData (Id IntegrationId)
    , premiumSubscriber : Bool
    , subscriptionListingId : OptionalData (Id SubscriptionListingId)
    , availableForPurchase : Bool
    , guildConnections : Bool
    }


type RoleOrUserId
    = RoleOrUserId_RoleId (Id RoleId)
    | RoleOrUserId_UserId (Id UserId)


type alias Overwrite =
    { id : RoleOrUserId
    , allow : Permissions
    , deny : Permissions
    }


type alias Permissions =
    { createInstantInvite : Bool --0
    , kickMembers : Bool -- 1
    , banMembers : Bool -- 2
    , administrator : Bool -- 3
    , manageChannels : Bool -- 4
    , manageGuild : Bool -- 5
    , addReaction : Bool -- 6
    , viewAuditLog : Bool -- 7
    , prioritySpeaker : Bool -- 8
    , stream : Bool -- 9
    , viewChannel : Bool -- 10
    , sendMessages : Bool -- 11
    , sentTextToSpeechMessages : Bool -- 12
    , manageMessages : Bool -- 13
    , embedLinks : Bool -- 14
    , attachFiles : Bool -- 15
    , readMessageHistory : Bool -- 16
    , mentionEveryone : Bool -- 17
    , useExternalEmojis : Bool -- 18
    , viewGuildInsights : Bool -- 19
    , connect : Bool -- 20
    , speak : Bool -- 21
    , muteMembers : Bool -- 22
    , deafenMembers : Bool -- 23
    , moveMembers : Bool -- 24
    , useVoiceActivityDetection : Bool -- 25
    , changeNickname : Bool -- 26
    , manageNicknames : Bool -- 27
    , manageRoles : Bool -- 28
    , manageWebhooks : Bool -- 29
    , manageGuildExpressions : Bool -- 30
    , useApplicationCommands : Bool -- 31
    , requestToSpeak : Bool -- 32
    , manageEvents : Bool -- 33
    , manageThreads : Bool -- 34
    , createPublicThreads : Bool -- 35
    , createPrivateThreads : Bool -- 36
    , useExternalStickers : Bool -- 37
    , sendMessagesInThreads : Bool -- 38
    , useEmbeddedActivities : Bool -- 39
    , moderateMembers : Bool -- 40
    , viewCreatorMontetizationAnalytics : Bool -- 41
    , useSoundboard : Bool -- 42
    , createGuildExpressions : Bool -- 43
    , createEvents : Bool -- 44
    , useExternalSounds : Bool -- 45
    , sendVoiceMessages : Bool -- 46
    , sendPolls : Bool -- 49
    , useExternalApps : Bool -- 50
    }


type alias User =
    { id : Id UserId
    , username : String
    , discriminator : UserDiscriminator
    , avatar : Maybe (ImageHash AvatarHash)
    , bot : OptionalData Bool
    , system : OptionalData Bool
    , mfaEnabled : OptionalData Bool
    , locale : OptionalData String
    , verified : OptionalData Bool
    , email : OptionalData (Maybe String)
    , flags : OptionalData Int
    , premiumType : OptionalData Int
    , publicFlags : OptionalData Int
    }


type alias PartialUser =
    { id : Id UserId
    , username : String
    , avatar : Maybe (ImageHash AvatarHash)
    , discriminator : UserDiscriminator
    }


type ImageHash hashType
    = ImageHash String


type AvatarHash
    = AvatarHash Never


type RoleIconHash
    = RoleIconHash Never


type UserDiscriminator
    = UserDiscriminator Int


type StickerFormatType
    = PngFormat
    | ApngFormat
    | LottieFormat
    | GifFormat
