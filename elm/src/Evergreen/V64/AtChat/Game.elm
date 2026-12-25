module Evergreen.V64.AtChat.Game exposing (..)

import Array exposing (Array)
import Evergreen.V59.AtChat.Go as Go
import Evergreen.V59.AtChat.Id as Id exposing (ChannelMessageId, GamePublicId, Id)
import Evergreen.V59.AtChat.SecretId as SecretId exposing (SecretId)
import Evergreen.V64.AtChat.Id as Id
import Evergreen.V64.AtChat.Message as Message exposing (GameType(..))
import Evergreen.V64.AtChat.SheepGame as SheepGame
import Evergreen.V64.AtChat.UserSession as UserSession exposing (ToBeFilledInByBackend(..))
import Evergreen.V64.AtChat.WordSpellingGame as WordSpellingGame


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


{-| Everything the frontend needs to show a match it has just asked for.
-}
type alias LoadedMatch =
    { gameData : BackendGameData, publicLink : Maybe (SecretId GamePublicId) }


type LocalChange
    = CreatePublicLink (Id ChannelMessageId) (ToBeFilledInByBackend (SecretId GamePublicId))
      -- Ask the backend for a match it only told us the existence of. Matches are sent as
      -- `MatchNotLoaded` until someone opens one, so that a channel with a lot of finished
      -- games costs nothing to load.
    | LoadMatch (Id ChannelMessageId) (ToBeFilledInByBackend LoadedMatch)
    | LocalChange_Go (Id ChannelMessageId) Go.LocalChange
    | LocalChange_WordSpellingGame (Id ChannelMessageId) WordSpellingGame.LocalChange
    | LocalChange_SheepGame (Id ChannelMessageId) SheepGame.LocalChange
