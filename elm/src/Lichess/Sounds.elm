module Lichess.Sounds exposing (Model, Seen, Sound(..), Watched, audio, init, tick)

{-| The Lichess app's sounds: a knock for a move, two for a capture, and notes for a check
and for a game's start and end.

`tick` compares the game shown with what it was a frame before, so whatever moves a piece
(a click, the computer, Lichess, a premove) needs to do nothing for its sound.

There are no recordings: each is worked out here (`source`) from sine waves that die away.

-}

import Audio exposing (Audio)
import Duration exposing (Duration)
import Lichess.Chess
import Quantity
import Time


type Sound
    = Started
    | Moved
    | Captured
    | Checked
    | Ended


type alias Model =
    { -- The game as it was at the last tick.
      game : Maybe Seen
    , -- Those that haven't ended, the newest first.
      playing : List { sound : Sound, at : Time.Posix }
    }


type alias Seen =
    { id : String, moves : Int, pieces : Int, isOver : Bool }


{-| The game shown, if there is one. `moves` is how many were played.
-}
type alias Watched =
    { id : String, moves : Int, position : Lichess.Chess.Position, isOver : Bool }


init : Model
init =
    { game = Nothing, playing = [] }


{-| Every frame. Nothing starts to play while the app isn't `shown`.
-}
tick : { shown : Bool, now : Time.Posix } -> Maybe Watched -> Model -> Model
tick { shown, now } watched model =
    let
        new : List Sound
        new =
            case watched of
                Just game ->
                    if shown then
                        changes model.game game

                    else
                        []

                Nothing ->
                    []
    in
    { game = Maybe.map seen watched
    , playing = List.foldl (add now) (List.filter (isPlaying now) model.playing) new
    }


seen : Watched -> Seen
seen { id, moves, position, isOver } =
    { id = id, moves = moves, pieces = Lichess.Chess.pieceCount position, isOver = isOver }


{-| What there is to hear since the last tick, in order.
-}
changes : Maybe Seen -> Watched -> List Sound
changes before game =
    if Maybe.map .id before == Just game.id then
        case before of
            Just { moves, pieces, isOver } ->
                if game.isOver then
                    if isOver then
                        []

                    else
                        [ Ended ]

                else if game.moves <= moves then
                    []

                else
                    let
                        last : Sound
                        last =
                            if Lichess.Chess.inCheck game.position.turn game.position then
                                Checked

                            else if Lichess.Chess.pieceCount game.position < pieces then
                                Captured

                            else
                                Moved
                    in
                    if game.moves == moves + 2 then
                        -- Their move, and the premove that followed it at once.
                        [ Moved, last ]

                    else
                        [ last ]

            Nothing ->
                []

    else if game.moves <= 1 && not game.isOver then
        [ Started ]

    else
        []


{-| Starts a sound: a little ahead, as the sound card plays what it is given some tens of
ms later, and not on top of the one before it.
-}
add : Time.Posix -> Sound -> List { sound : Sound, at : Time.Posix } -> List { sound : Sound, at : Time.Posix }
add now sound playing =
    let
        soonest : Int
        soonest =
            Time.posixToMillis now + 80

        at : Int
        at =
            case playing of
                last :: _ ->
                    max soonest (Time.posixToMillis last.at + 180)

                [] ->
                    soonest
    in
    { sound = sound, at = Time.millisToPosix at } :: playing


{-| Until it has ended. One that is far from starting was left by a clock that was set back.
-}
isPlaying : Time.Posix -> { sound : Sound, at : Time.Posix } -> Bool
isPlaying now { sound, at } =
    let
        elapsed : Duration
        elapsed =
            Duration.from at now
    in
    (elapsed |> Quantity.lessThan (Audio.length (source sound)))
        && (elapsed |> Quantity.greaterThan (Duration.seconds -2))


audio : Model -> Audio
audio model =
    Audio.group (List.map (\{ sound, at } -> Audio.audio (source sound) at) model.playing)



-- THE SOUNDS


source : Sound -> Audio.Source
source sound =
    case sound of
        Started ->
            startedSource

        Moved ->
            movedSource

        Captured ->
            capturedSource

        Checked ->
            checkedSource

        Ended ->
            endedSource


movedSource : Audio.Source
movedSource =
    fromWave 0.15 (knock 1)


capturedSource : Audio.Source
capturedSource =
    fromWave 0.22 (\seconds -> knock 1.25 seconds + knock 0.85 (seconds - 0.06))


checkedSource : Audio.Source
checkedSource =
    fromWave 0.5 (\seconds -> knock 1 seconds + note 880 (seconds - 0.03))


startedSource : Audio.Source
startedSource =
    fromWave 0.8 (\seconds -> note 392 seconds + note 587.33 (seconds - 0.12))


endedSource : Audio.Source
endedSource =
    fromWave 1.1 (\seconds -> note 587.33 seconds + note 493.88 (seconds - 0.16) + note 392 (seconds - 0.32))


sampleRate : Int
sampleRate =
    22050


{-| `length` seconds of a wave, faded out at the end so it doesn't click.
-}
fromWave : Float -> (Float -> Float) -> Audio.Source
fromWave length wave =
    Audio.fromSamples sampleRate
        (List.map
            (\i ->
                let
                    seconds : Float
                    seconds =
                        toFloat i / toFloat sampleRate
                in
                wave seconds * min 1 ((length - seconds) / 0.03)
            )
            (List.range 0 (round (length * toFloat sampleRate) - 1))
        )


{-| A piece put down on a wooden board: a few waves that aren't in tune with each other,
and die away within some hundredths of a second.
-}
knock : Float -> Float -> Float
knock pitch seconds =
    if seconds <= 0 then
        0

    else
        min 1 (seconds / 0.001)
            * (fading (pitch * 230) 0.22 0.018 seconds
                + fading (pitch * 640) 0.18 0.012 seconds
                + fading (pitch * 1370) 0.1 0.006 seconds
                + fading (pitch * 2900) 0.05 0.003 seconds
              )


{-| A soft bell at this many Hz.
-}
note : Float -> Float -> Float
note frequency seconds =
    if seconds <= 0 then
        0

    else
        min 1 (seconds / 0.008)
            * (fading frequency 0.14 0.13 seconds + fading (2 * frequency) 0.04 0.07 seconds)


{-| A sine wave that halves every `halfLife` seconds.
-}
fading : Float -> Float -> Float -> Float -> Float
fading frequency volume halfLife seconds =
    volume * 0.5 ^ (seconds / halfLife) * sin (2 * pi * frequency * seconds)
