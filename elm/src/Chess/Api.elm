module Chess.Api exposing
    ( Account
    , Challenge
    , Event(..)
    , GameEvent(..)
    , GameFull
    , GameState
    , GameSummary
    , Player
    , WaitingEvent(..)
    , account
    , errorText
    , event
    , gameEvent
    , waitingEvent
    )

{-| What Lichess's API answers with (https://lichess.org/api): the parts of its JSON this
app reads.
-}

import Chess.GameId
import Chess.UserId
import Json.Decode


type alias Account =
    { id : Chess.UserId.UserId, username : String }


{-| A game being played, as the event stream lists it.
-}
type alias GameSummary =
    { id : Chess.GameId.GameId
    , opponent : String
    , isMyTurn : Bool
    , -- "bullet", "blitz", "rapid", "classical" or "correspondence".
      speed : String
    }


type alias Challenge =
    { id : Chess.GameId.GameId
    , challengerId : Chess.UserId.UserId
    , challenger : String
    , rating : Maybe Int
    , -- "10+0", "3 days" or "unlimited"
      time : String
    , rated : Bool
    , variant : String
    , -- Whether the API allows playing it.
      board : Bool
    }


type Event
    = GameStart GameSummary
    | GameFinish Chess.GameId.GameId
    | ChallengeCame Challenge
    | ChallengeCanceled Chess.GameId.GameId
    | ChallengeDeclined { id : Chess.GameId.GameId, by : String }
    | OtherEvent


type alias Player =
    { id : Chess.UserId.UserId, name : String, rating : Maybe Int }


type alias GameFull =
    { id : Chess.GameId.GameId
    , white : Player
    , black : Player
    , variant : String
    , initialFen : String
    , state : GameState
    }


type alias GameState =
    { -- UCI moves from the start, a space between each.
      moves : String
    , -- Milliseconds left on each clock, when this was sent.
      wtime : Int
    , btime : Int
    , status : String
    , winner : Maybe String
    , wdraw : Bool
    , bdraw : Bool
    , wtakeback : Bool
    , btakeback : Bool
    }


type GameEvent
    = Full GameFull
    | State GameState
    | OpponentGone { gone : Bool, claimWinInSeconds : Maybe Int }
    | OtherGameEvent


{-| What the stream that keeps a seek or a challenge open says.
-}
type WaitingEvent
    = WaitingDone String
    | WaitingError String
    | OtherWaitingEvent


gameId : Json.Decode.Decoder Chess.GameId.GameId
gameId =
    Json.Decode.map Chess.GameId.fromString Json.Decode.string


userId : Json.Decode.Decoder Chess.UserId.UserId
userId =
    Json.Decode.map Chess.UserId.fromString Json.Decode.string


account : String -> Maybe Account
account text =
    Json.Decode.decodeString
        (Json.Decode.map2 Account
            (Json.Decode.field "id" userId)
            (Json.Decode.field "username" Json.Decode.string)
        )
        text
        |> Result.toMaybe


{-| `{"error": "..."}`, which is how Lichess says why it refused. Some errors are an
object with a list for each field instead; those give Nothing.
-}
errorText : String -> Maybe String
errorText text =
    Json.Decode.decodeString (Json.Decode.field "error" Json.Decode.string) text
        |> Result.toMaybe


optional : String -> Json.Decode.Decoder a -> a -> Json.Decode.Decoder a
optional name decoder default =
    Json.Decode.map (Maybe.withDefault default) (Json.Decode.maybe (Json.Decode.field name decoder))


and : Json.Decode.Decoder a -> Json.Decode.Decoder (a -> b) -> Json.Decode.Decoder b
and =
    Json.Decode.map2 (|>)


byType : (String -> Json.Decode.Decoder a) -> Json.Decode.Decoder a
byType decoder =
    Json.Decode.field "type" Json.Decode.string |> Json.Decode.andThen decoder


event : String -> Maybe Event
event line =
    Json.Decode.decodeString
        (byType
            (\kind ->
                case kind of
                    "gameStart" ->
                        Json.Decode.map GameStart (Json.Decode.field "game" gameSummary)

                    "gameFinish" ->
                        Json.Decode.map GameFinish (Json.Decode.at [ "game", "gameId" ] gameId)

                    "challenge" ->
                        Json.Decode.map ChallengeCame challenge

                    "challengeCanceled" ->
                        Json.Decode.map ChallengeCanceled (Json.Decode.at [ "challenge", "id" ] gameId)

                    "challengeDeclined" ->
                        Json.Decode.map2 (\id by -> ChallengeDeclined { id = id, by = by })
                            (Json.Decode.at [ "challenge", "id" ] gameId)
                            (Json.Decode.field "challenge"
                                (optional "destUser" (Json.Decode.field "name" Json.Decode.string) "They")
                            )

                    _ ->
                        Json.Decode.succeed OtherEvent
            )
        )
        line
        |> Result.toMaybe


gameSummary : Json.Decode.Decoder GameSummary
gameSummary =
    Json.Decode.map4 GameSummary
        (Json.Decode.field "gameId" gameId)
        (optional "opponent" (Json.Decode.field "username" Json.Decode.string) "?")
        (optional "isMyTurn" Json.Decode.bool False)
        (optional "speed" Json.Decode.string "")


challenge : Json.Decode.Decoder Challenge
challenge =
    Json.Decode.map2 (\decoded board -> { decoded | board = board })
        (Json.Decode.field "challenge"
            (Json.Decode.succeed
                (\id challengerId challenger rating time rated variant ->
                    { id = id
                    , challengerId = challengerId
                    , challenger = challenger
                    , rating = rating
                    , time = time
                    , rated = rated
                    , variant = variant
                    , board = True
                    }
                )
                |> and (Json.Decode.field "id" gameId)
                |> and (Json.Decode.at [ "challenger", "id" ] userId)
                |> and (Json.Decode.at [ "challenger", "name" ] Json.Decode.string)
                |> and (Json.Decode.field "challenger" (Json.Decode.maybe (Json.Decode.field "rating" Json.Decode.int)))
                |> and (Json.Decode.field "timeControl" timeControl)
                |> and (optional "rated" Json.Decode.bool False)
                |> and (Json.Decode.at [ "variant", "key" ] Json.Decode.string)
            )
        )
        (optional "compat" (Json.Decode.field "board" Json.Decode.bool) True)


timeControl : Json.Decode.Decoder String
timeControl =
    byType
        (\kind ->
            case kind of
                "clock" ->
                    Json.Decode.field "show" Json.Decode.string

                "correspondence" ->
                    Json.Decode.map
                        (\days -> String.fromInt days ++ " days")
                        (Json.Decode.field "daysPerTurn" Json.Decode.int)

                _ ->
                    Json.Decode.succeed kind
        )


player : Json.Decode.Decoder Player
player =
    Json.Decode.map3 Player
        (optional "id" userId (Chess.UserId.fromString ""))
        -- The computer (in a game started on the website) has a level and no name.
        (Json.Decode.oneOf
            [ Json.Decode.field "name" Json.Decode.string
            , Json.Decode.map
                (\level -> "Stockfish level " ++ String.fromInt level)
                (Json.Decode.field "aiLevel" Json.Decode.int)
            , Json.Decode.succeed "Anonymous"
            ]
        )
        (Json.Decode.maybe (Json.Decode.field "rating" Json.Decode.int))


gameState : Json.Decode.Decoder GameState
gameState =
    Json.Decode.succeed
        (\moves wtime btime status winner wdraw bdraw wtakeback btakeback ->
            { moves = moves
            , wtime = wtime
            , btime = btime
            , status = status
            , winner = winner
            , wdraw = wdraw
            , bdraw = bdraw
            , wtakeback = wtakeback
            , btakeback = btakeback
            }
        )
        |> and (Json.Decode.field "moves" Json.Decode.string)
        |> and (Json.Decode.field "wtime" Json.Decode.int)
        |> and (Json.Decode.field "btime" Json.Decode.int)
        |> and (Json.Decode.field "status" Json.Decode.string)
        |> and (Json.Decode.maybe (Json.Decode.field "winner" Json.Decode.string))
        |> and (optional "wdraw" Json.Decode.bool False)
        |> and (optional "bdraw" Json.Decode.bool False)
        |> and (optional "wtakeback" Json.Decode.bool False)
        |> and (optional "btakeback" Json.Decode.bool False)


gameEvent : String -> Maybe GameEvent
gameEvent line =
    Json.Decode.decodeString
        (byType
            (\kind ->
                case kind of
                    "gameFull" ->
                        Json.Decode.map6 GameFull
                            (Json.Decode.field "id" gameId)
                            (Json.Decode.field "white" player)
                            (Json.Decode.field "black" player)
                            (Json.Decode.at [ "variant", "key" ] Json.Decode.string)
                            (optional "initialFen" Json.Decode.string "startpos")
                            (Json.Decode.field "state" gameState)
                            |> Json.Decode.map Full

                    "gameState" ->
                        Json.Decode.map State gameState

                    "opponentGone" ->
                        Json.Decode.map2 (\gone seconds -> OpponentGone { gone = gone, claimWinInSeconds = seconds })
                            (Json.Decode.field "gone" Json.Decode.bool)
                            (Json.Decode.maybe (Json.Decode.field "claimWinInSeconds" Json.Decode.int))

                    _ ->
                        Json.Decode.succeed OtherGameEvent
            )
        )
        line
        |> Result.toMaybe


waitingEvent : String -> WaitingEvent
waitingEvent line =
    case Json.Decode.decodeString (Json.Decode.field "done" Json.Decode.string) line of
        Ok done ->
            WaitingDone done

        Err _ ->
            case errorText line of
                Just error ->
                    WaitingError error

                Nothing ->
                    OtherWaitingEvent
