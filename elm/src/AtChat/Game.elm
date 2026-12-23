module AtChat.Game exposing
    ( BackendGameData(..)
    , FrontendGameData(..)
    , LoadedMatch
    , LocalChange(..)
    , MatchData(..)
    , initMatchData
    , matchNotLoaded
    )

import Array exposing (Array)
import AtChat.Go as Go
import AtChat.Id as Id exposing (ChannelMessageId, GamePublicId, Id)
import AtChat.Message as Message exposing (GameType(..))
import AtChat.SecretId as SecretId exposing (SecretId)
import AtChat.SheepGame as SheepGame
import AtChat.UserSession as UserSession exposing (ToBeFilledInByBackend(..))
import AtChat.WordSpellingGame as WordSpellingGame


type BackendGameData
    = GameData_Go Go.ValidatedSetup (Array Go.ActionWithTime)
    | GameData_WordSpellingGame WordSpellingGame.ValidatedSetup (Array WordSpellingGame.ActionWithTime) WordSpellingGame.Shared
    | GameData_SheepGame SheepGame.ValidatedSetup (Array SheepGame.ActionWithTime) SheepGame.Shared


{-| OpaqueVariants
-}
type FrontendGameData
    = FrontendGameData_Go Go.ValidatedSetup (Array Go.ActionWithTime) Go.Shared
    | FrontendGameData_WordSpellingGame WordSpellingGame.ValidatedSetup (Array WordSpellingGame.ActionWithTime) WordSpellingGame.Shared
    | FrontendGameData_SheepGame SheepGame.ValidatedSetup (Array SheepGame.ActionWithTime) SheepGame.Shared


{-| OpaqueVariants
-}
type MatchData
    = MatchData
        { data : FrontendGameData
        , publicLink : Maybe (SecretId GamePublicId)
        }
    | MatchNotLoaded GameType


initMatchData : BackendGameData -> Maybe (SecretId GamePublicId) -> MatchData
initMatchData gameData publicLink =
    { data =
        case gameData of
            GameData_Go setup actions ->
                FrontendGameData_Go setup actions (Go.foldActions setup actions)

            GameData_WordSpellingGame setup actions shared ->
                FrontendGameData_WordSpellingGame setup actions shared

            GameData_SheepGame setup actions shared ->
                FrontendGameData_SheepGame setup actions shared
    , publicLink = publicLink
    }
        |> MatchData


{-| Everything the frontend needs to show a match it has just asked for.
-}
type alias LoadedMatch =
    { gameData : BackendGameData, publicLink : Maybe (SecretId GamePublicId) }


matchNotLoaded : BackendGameData -> MatchData
matchNotLoaded gameData =
    MatchNotLoaded
        (case gameData of
            GameData_Go _ _ ->
                GameType_Go

            GameData_WordSpellingGame _ _ _ ->
                GameType_WordSpellingGame

            GameData_SheepGame _ _ _ ->
                GameType_SheepGame
        )


type LocalChange
    = CreatePublicLink (Id ChannelMessageId) (ToBeFilledInByBackend (SecretId GamePublicId))
      -- Ask the backend for a match it only told us the existence of. Matches are sent as
      -- `MatchNotLoaded` until someone opens one, so that a channel with a lot of finished
      -- games costs nothing to load.
    | LoadMatch (Id ChannelMessageId) (ToBeFilledInByBackend LoadedMatch)
    | LocalChange_Go (Id ChannelMessageId) Go.LocalChange
    | LocalChange_WordSpellingGame (Id ChannelMessageId) WordSpellingGame.LocalChange
    | LocalChange_SheepGame (Id ChannelMessageId) SheepGame.LocalChange
