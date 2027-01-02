module Chess.Bot exposing (Job, Level(..), choose)

{-| The computer opponent: looks a few moves ahead for the move that leaves it best off
if the other side plays well (negamax with alpha-beta pruning). How far ahead depends on the
level, not on how fast the computer is, so it plays the same everywhere.

It takes up to a second or so, so it runs in a worker (Workers.WorkOutChessMove).

-}

import Chess.Rules
import Dict


type Level
    = Beginner
    | Easy
    | Medium
    | Hard


type alias Job =
    { level : Level
    , -- Makes it play differently from one game to the next.
      seed : Int
    , -- The game so far, in UCI.
      moves : List String
    , -- Whether the sides of the board wrap round (Chess.Rules.Position).
      wraps : Bool
    }


{-| How a level plays: how many moves ahead it looks, whether it then follows captures to
their end (without that, it doesn't see that a piece it takes is defended), and how many
hundredths of a pawn it may misjudge a move by.
-}
settings : Level -> { depth : Int, followCaptures : Bool, noise : Int }
settings level =
    case level of
        Beginner ->
            { depth = 1, followCaptures = False, noise = 120 }

        Easy ->
            { depth = 2, followCaptures = False, noise = 60 }

        Medium ->
            { depth = 3, followCaptures = True, noise = 25 }

        Hard ->
            { depth = 4, followCaptures = True, noise = 8 }


{-| The move to play, or Nothing if there is none (the game is over).
-}
choose : Job -> Maybe Chess.Rules.Move
choose { level, seed, moves, wraps } =
    let
        start =
            Chess.Rules.start

        positions =
            List.foldl
                (\uci ( position, earlier ) -> ( Chess.Rules.applyUci uci position, position :: earlier ))
                ( { start | wraps = wraps }, [] )
                moves

        ( current, before ) =
            positions

        { depth, followCaptures, noise } =
            settings level

        misjudged move =
            -- A different number for every game, turn and move, from -noise to noise.
            let
                mixed =
                    modBy 10007 (modBy 10007 seed * 31 + List.length moves * 7919 + move.from * 977 + move.to * 131)
            in
            modBy (2 * noise + 1) (modBy 10007 (mixed * mixed + 4513)) - noise

        consider move best =
            case Chess.Rules.play move current of
                Nothing ->
                    best

                Just next ->
                    let
                        score =
                            misjudged move
                                + (if List.any (Chess.Rules.samePosition next) before then
                                    -- On the way to a draw by repetition.
                                    0

                                   else
                                    -(search followCaptures (depth - 1) -infinity (noise - best.score) next)
                                  )
                    in
                    if best.move == Nothing || score > best.score then
                        { move = Just move, score = score }

                    else
                        best
    in
    List.foldl consider { move = Nothing, score = -infinity } (ordered current (Chess.Rules.candidates current))
        |> .move


infinity : Int
infinity =
    1000000


mateScore : Int
mateScore =
    100000


{-| How good the position is for the side to move, looking `depth` moves ahead. Only exact
between `alpha` and `beta`: outside them it is enough to know it is outside.
-}
search : Bool -> Int -> Int -> Int -> Chess.Rules.Position -> Int
search followCaptures depth alpha beta position =
    if depth <= 0 then
        if followCaptures then
            settle maxCaptures alpha beta position

        else
            evaluate position

    else
        case
            tryMoves
                followCaptures
                (depth - 1)
                alpha
                beta
                position
                (ordered position (Chess.Rules.candidates position))
                Nothing
        of
            Just score ->
                score

            Nothing ->
                if Chess.Rules.inCheck position.turn position then
                    -- Checkmate, better for the other side the sooner it is.
                    -(mateScore + depth)

                else
                    0


{-| The best score of these moves, looking `depth` moves ahead after them, or Nothing if none is legal.
-}
tryMoves : Bool -> Int -> Int -> Int -> Chess.Rules.Position -> List Chess.Rules.Move -> Maybe Int -> Maybe Int
tryMoves followCaptures depth alpha beta position moves best =
    case moves of
        [] ->
            best

        move :: rest ->
            case Chess.Rules.play move position of
                Nothing ->
                    tryMoves followCaptures depth alpha beta position rest best

                Just next ->
                    let
                        score =
                            -(search followCaptures depth -beta -alpha next)

                        better =
                            max score (Maybe.withDefault score best)
                    in
                    if better >= beta then
                        Just better

                    else
                        tryMoves followCaptures depth (max alpha better) beta position rest (Just better)


{-| There are 32 pieces.
-}
maxCaptures : Int
maxCaptures =
    32


{-| How good the position is once the captures are over: the side to move takes, or stops.
-}
settle : Int -> Int -> Int -> Chess.Rules.Position -> Int
settle capturesLeft alpha beta position =
    let
        still =
            evaluate position
    in
    if still >= beta || capturesLeft <= 0 then
        still

    else
        settleMoves (capturesLeft - 1)
            (max alpha still)
            beta
            position
            (ordered position (List.filter (\move -> gain position move > 0) (Chess.Rules.candidates position)))
            still


settleMoves : Int -> Int -> Int -> Chess.Rules.Position -> List Chess.Rules.Move -> Int -> Int
settleMoves capturesLeft alpha beta position moves best =
    case moves of
        [] ->
            best

        move :: rest ->
            case Chess.Rules.play move position of
                Nothing ->
                    settleMoves capturesLeft alpha beta position rest best

                Just next ->
                    let
                        better =
                            max best -(settle capturesLeft -beta -alpha next)
                    in
                    if better >= beta then
                        better

                    else
                        settleMoves capturesLeft (max alpha better) beta position rest better


{-| The likely best moves first, which is what lets the search skip most of the others:
taking a big piece with a small one, and promoting.
-}
ordered : Chess.Rules.Position -> List Chess.Rules.Move -> List Chess.Rules.Move
ordered position moves =
    List.map (\move -> ( -(gain position move), move )) moves
        |> List.sortBy Tuple.first
        |> List.map Tuple.second


{-| 0 for a move that takes nothing.
-}
gain : Chess.Rules.Position -> Chess.Rules.Move -> Int
gain position move =
    let
        taken =
            case Chess.Rules.pieceAt move.to position of
                Just victim ->
                    case Chess.Rules.pieceAt move.from position of
                        Just attacker ->
                            10 * value victim.kind - value attacker.kind // 10

                        Nothing ->
                            0

                Nothing ->
                    0
    in
    case move.promotion of
        Just kind ->
            taken + value kind

        Nothing ->
            taken



-- JUDGING A POSITION


value : Chess.Rules.PieceKind -> Int
value kind =
    case kind of
        Chess.Rules.Pawn ->
            100

        Chess.Rules.Knight ->
            320

        Chess.Rules.Bishop ->
            330

        Chess.Rules.Rook ->
            500

        Chess.Rules.Queen ->
            900

        Chess.Rules.King ->
            0


{-| How much better off the side to move is, in hundredths of a pawn: the pieces, and how
well they stand.
-}
evaluate : Chess.Rules.Position -> Int
evaluate position =
    let
        -- Few pieces left: the kings come out to help.
        endgame =
            Dict.size position.pieces <= 12
    in
    Dict.foldl
        (\square { side, kind } total ->
            let
                worth =
                    value kind + placement { endgame = endgame, wraps = position.wraps } side kind square
            in
            if side == position.turn then
                total + worth

            else
                total - worth
        )
        0
        position.pieces


placement : { endgame : Bool, wraps : Bool } -> Chess.Rules.Side -> Chess.Rules.PieceKind -> Int -> Int
placement { endgame, wraps } side kind square =
    let
        file =
            modBy 8 square

        -- 0 is the side's own first rank.
        rank =
            case side of
                Chess.Rules.White ->
                    square // 8

                Chess.Rules.Black ->
                    7 - square // 8

        -- 0 for the four squares in the middle, up to 6 for the corners. No file is further
        -- out than another when the sides wrap round.
        fromMiddle =
            (if wraps then
                0

             else
                max (3 - file) (file - 4)
            )
                + max (3 - rank) (rank - 4)

        middleFile =
            file == 3 || file == 4
    in
    case kind of
        Chess.Rules.Pawn ->
            (if endgame then
                rank * rank * 3

             else
                rank * rank
            )
                + (if middleFile && rank >= 3 then
                    25

                   else if middleFile && rank == 1 then
                    -15

                   else
                    0
                  )

        Chess.Rules.Knight ->
            20 - fromMiddle * 10

        Chess.Rules.Bishop ->
            (10 - fromMiddle * 4)
                - (if rank == 0 then
                    10

                   else
                    0
                  )

        Chess.Rules.Rook ->
            if rank == 6 then
                20

            else if middleFile then
                8

            else
                0

        Chess.Rules.Queen ->
            5 - fromMiddle * 2

        Chess.Rules.King ->
            if endgame then
                30 - fromMiddle * 10

            else if rank == 0 && (file <= 2 || file == 6) then
                35

            else
                -rank * 25
