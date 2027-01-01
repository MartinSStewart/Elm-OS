module Chess.Rules exposing
    ( Castling
    , Ending(..)
    , Move
    , Piece
    , PieceKind(..)
    , Position
    , Side(..)
    , applyUci
    , canMate
    , candidates
    , checks
    , ending
    , fromFen
    , inCheck
    , isLegal
    , isPromotion
    , legalFrom
    , materialLead
    , moveName
    , other
    , pieceAt
    , pieceCount
    , play
    , premovesFrom
    , samePosition
    , squareFromName
    , squareName
    , start
    , toUci
    )

{-| The rules of standard chess, as much of them as playing on Lichess needs: where the
pieces are after a list of moves, where a piece may go, and when a game is over (Lichess
judges its own games; `ending` is for those against the computer).

A square is 0 to 63: a1 is 0, h1 is 7, a2 is 8 and h8 is 63. Moves are written as UCI:
the squares left and arrived at, and the new piece's letter on a promotion ("e7e8q").

-}

import Dict exposing (Dict)
import Set


type Side
    = White
    | Black


type PieceKind
    = Pawn
    | Knight
    | Bishop
    | Rook
    | Queen
    | King


type alias Piece =
    { side : Side, kind : PieceKind }


{-| Which castlings are still allowed, as far as the king and rooks not having moved goes.
-}
type alias Castling =
    { whiteShort : Bool, whiteLong : Bool, blackShort : Bool, blackLong : Bool }


type alias Position =
    { pieces : Dict Int Piece
    , turn : Side
    , castling : Castling
    , -- The square a pawn has just passed over going two squares, which an enemy pawn
      -- may capture on.
      enPassant : Maybe Int
    , -- Whether the a and h files are next to each other, as on a cylinder: for games
      -- against the computer that ask for it, never Lichess's.
      wraps : Bool
    }


type alias Move =
    { from : Int, to : Int, promotion : Maybe PieceKind }


other : Side -> Side
other side =
    case side of
        White ->
            Black

        Black ->
            White


pieceAt : Int -> Position -> Maybe Piece
pieceAt square position =
    Dict.get square position.pieces


pieceCount : Position -> Int
pieceCount position =
    Dict.size position.pieces


{-| The position a game starts from.
-}
start : Position
start =
    let
        backRank =
            [ Rook, Knight, Bishop, Queen, King, Bishop, Knight, Rook ]

        row first side kinds =
            List.indexedMap (\file kind -> ( first + file, { side = side, kind = kind } )) kinds
    in
    { pieces =
        Dict.fromList
            (row 0 White backRank
                ++ row 8 White (List.repeat 8 Pawn)
                ++ row 48 Black (List.repeat 8 Pawn)
                ++ row 56 Black backRank
            )
    , turn = White
    , castling = { whiteShort = True, whiteLong = True, blackShort = True, blackLong = True }
    , enPassant = Nothing
    , wraps = False
    }


{-| A position in Forsyth-Edwards notation, which Lichess gives for a game that didn't
start the usual way.
-}
fromFen : String -> Maybe Position
fromFen fen =
    case String.words fen of
        placement :: turn :: castling :: enPassant :: _ ->
            let
                ranks =
                    String.split "/" placement
            in
            if List.length ranks /= 8 then
                Nothing

            else
                Just
                    { pieces =
                        List.indexedMap (\i rank -> fenRank ((7 - i) * 8) (String.toList rank)) ranks
                            |> List.concat
                            |> Dict.fromList
                    , turn =
                        if turn == "b" then
                            Black

                        else
                            White
                    , castling =
                        { whiteShort = String.contains "K" castling
                        , whiteLong = String.contains "Q" castling
                        , blackShort = String.contains "k" castling
                        , blackLong = String.contains "q" castling
                        }
                    , enPassant = squareFromName enPassant
                    , wraps = False
                    }

        _ ->
            Nothing


fenRank : Int -> List Char -> List ( Int, Piece )
fenRank square chars =
    case chars of
        [] ->
            []

        char :: rest ->
            case String.toInt (String.fromChar char) of
                Just empty ->
                    fenRank (square + empty) rest

                Nothing ->
                    case kindFromLetter (Char.toLower char) of
                        Just kind ->
                            ( square
                            , { side =
                                    if Char.isUpper char then
                                        White

                                    else
                                        Black
                              , kind = kind
                              }
                            )
                                :: fenRank (square + 1) rest

                        Nothing ->
                            fenRank (square + 1) rest


kindFromLetter : Char -> Maybe PieceKind
kindFromLetter letter =
    case letter of
        'p' ->
            Just Pawn

        'n' ->
            Just Knight

        'b' ->
            Just Bishop

        'r' ->
            Just Rook

        'q' ->
            Just Queen

        'k' ->
            Just King

        _ ->
            Nothing


letterOf : PieceKind -> String
letterOf kind =
    case kind of
        Pawn ->
            "p"

        Knight ->
            "n"

        Bishop ->
            "b"

        Rook ->
            "r"

        Queen ->
            "q"

        King ->
            "k"


fileOf : Int -> Int
fileOf square =
    modBy 8 square


rankOf : Int -> Int
rankOf square =
    square // 8


squareName : Int -> String
squareName square =
    String.fromChar (Char.fromCode (Char.toCode 'a' + fileOf square)) ++ String.fromInt (rankOf square + 1)


squareFromName : String -> Maybe Int
squareFromName name =
    case String.toList name of
        [ file, rank ] ->
            let
                x =
                    Char.toCode file - Char.toCode 'a'

                y =
                    Char.toCode rank - Char.toCode '1'
            in
            if x >= 0 && x < 8 && y >= 0 && y < 8 then
                Just (y * 8 + x)

            else
                Nothing

        _ ->
            Nothing


toUci : Move -> String
toUci move =
    squareName move.from ++ squareName move.to ++ Maybe.withDefault "" (Maybe.map letterOf move.promotion)


{-| The position after a move in UCI notation (unchanged if it can't be read). The move
isn't checked: it is one Lichess or `legalFrom` gave.

Castling may be written as the king going two squares (e1g1) or onto its rook (e1h1).

-}
applyUci : String -> Position -> Position
applyUci uci position =
    case fromUci uci of
        Just move ->
            apply move position

        Nothing ->
            position


fromUci : String -> Maybe Move
fromUci uci =
    case ( squareFromName (String.slice 0 2 uci), squareFromName (String.slice 2 4 uci) ) of
        ( Just from, Just to ) ->
            Just
                { from = from
                , to = to
                , promotion =
                    case String.toList (String.slice 4 5 uci) of
                        [ letter ] ->
                            kindFromLetter letter

                        _ ->
                            Nothing
                }

        _ ->
            Nothing


{-| A move in UCI, from this position, the way games are written down (standard algebraic
notation): Nf3, exd5, Rad1, O-O, e8=Q+, Qxf7#.
-}
moveName : String -> Position -> String
moveName uci position =
    case fromUci uci of
        Just move ->
            case pieceAt move.from position of
                Just piece ->
                    let
                        next =
                            apply move position

                        check =
                            if not (inCheck next.turn next) then
                                ""

                            else if List.all (\reply -> play reply next == Nothing) (candidates next) then
                                "#"

                            else
                                "+"
                    in
                    nameWithoutCheck move piece position ++ check

                Nothing ->
                    uci

        Nothing ->
            uci


nameWithoutCheck : Move -> Piece -> Position -> String
nameWithoutCheck move piece position =
    let
        target =
            squareName move.to

        file =
            String.left 1 (squareName move.from)

        rank =
            String.dropLeft 1 (squareName move.from)

        capture =
            if pieceAt move.to position /= Nothing then
                "x"

            else
                ""

        -- The other pieces of the kind that could go there too: the move says which it was.
        rivals =
            Dict.keys (Dict.filter (\_ other_ -> other_ == piece) position.pieces)
                |> List.filter (\square -> square /= move.from && List.member move.to (legalFrom square position))

        which =
            if List.isEmpty rivals then
                ""

            else if List.all (\square -> fileOf square /= fileOf move.from) rivals then
                file

            else if List.all (\square -> rankOf square /= rankOf move.from) rivals then
                rank

            else
                file ++ rank
    in
    case piece.kind of
        Pawn ->
            (if fileOf move.from == fileOf move.to then
                target

             else
                file ++ "x" ++ target
            )
                ++ (case move.promotion of
                        Just kind ->
                            "=" ++ String.toUpper (letterOf kind)

                        Nothing ->
                            ""
                   )

        King ->
            if isCastling move position then
                if fileOf move.to > fileOf move.from then
                    "O-O"

                else
                    "O-O-O"

            else
                "K" ++ capture ++ target

        _ ->
            String.toUpper (letterOf piece.kind) ++ which ++ capture ++ target


{-| Whether a king's move is castling: two squares, or onto its own rook.
-}
isCastling : Move -> Position -> Bool
isCastling move position =
    let
        ownRook =
            Maybe.map (\king -> { side = king.side, kind = Rook }) (pieceAt move.from position)
    in
    (pieceAt move.to position /= Nothing && pieceAt move.to position == ownRook)
        || (abs (fileOf move.to - fileOf move.from) == 2)


apply : Move -> Position -> Position
apply move position =
    case pieceAt move.from position of
        Nothing ->
            position

        Just piece ->
            let
                isKing =
                    case piece.kind of
                        King ->
                            True

                        _ ->
                            False

                isPawn =
                    case piece.kind of
                        Pawn ->
                            True

                        _ ->
                            False

                moved =
                    if isKing && isCastling move position then
                        let
                            first =
                                rankOf move.from * 8

                            ( kingTo, rookFrom, rookTo ) =
                                if fileOf move.to > fileOf move.from then
                                    ( first + 6, first + 7, first + 5 )

                                else
                                    ( first + 2, first, first + 3 )
                        in
                        position.pieces
                            |> Dict.remove move.from
                            |> Dict.remove rookFrom
                            |> Dict.insert kingTo piece
                            |> Dict.insert rookTo { side = piece.side, kind = Rook }

                    else
                        let
                            arrived =
                                case move.promotion of
                                    Just kind ->
                                        { piece | kind = kind }

                                    Nothing ->
                                        piece

                            captured =
                                if isPawn && Just move.to == position.enPassant then
                                    -- The captured pawn is beside where the capture starts.
                                    Dict.remove (rankOf move.from * 8 + fileOf move.to) position.pieces

                                else
                                    position.pieces
                        in
                        captured
                            |> Dict.remove move.from
                            |> Dict.insert move.to arrived

                castling =
                    position.castling

                -- A castling is lost when its king or rook leaves, or its rook is taken.
                touched square =
                    move.from == square || move.to == square
            in
            { pieces = moved
            , turn = other position.turn
            , castling =
                { whiteShort = castling.whiteShort && not (touched 4 || touched 7)
                , whiteLong = castling.whiteLong && not (touched 4 || touched 0)
                , blackShort = castling.blackShort && not (touched 60 || touched 63)
                , blackLong = castling.blackLong && not (touched 60 || touched 56)
                }
            , enPassant =
                if isPawn && abs (move.to - move.from) == 16 then
                    Just ((move.from + move.to) // 2)

                else
                    Nothing
            , wraps = position.wraps
            }


{-| Whether moving from one square to the other takes a pawn to the last rank.
-}
isPromotion : Int -> Int -> Position -> Bool
isPromotion from to position =
    case pieceAt from position of
        Just { kind } ->
            case kind of
                Pawn ->
                    rankOf to == 0 || rankOf to == 7

                _ ->
                    False

        Nothing ->
            False


{-| The position after a move, unless it leaves the mover's own king attacked.
-}
play : Move -> Position -> Maybe Position
play move position =
    let
        next =
            apply move position
    in
    if inCheck position.turn next then
        Nothing

    else
        Just next


{-| Every move of the side to move, including those `play` finds leave its king attacked.
-}
candidates : Position -> List Move
candidates position =
    Dict.foldr
        (\from piece moves ->
            if piece.side == position.turn then
                List.foldl (\to soFar -> withPromotions from to piece ++ soFar) moves (targetsOf from piece position)

            else
                moves
        )
        []
        position.pieces


withPromotions : Int -> Int -> Piece -> List Move
withPromotions from to piece =
    if piece.kind == Pawn && (rankOf to == 0 || rankOf to == 7) then
        List.map (\kind -> { from = from, to = to, promotion = Just kind }) [ Queen, Knight, Rook, Bishop ]

    else
        [ { from = from, to = to, promotion = Nothing } ]


targetsOf : Int -> Piece -> Position -> List Int
targetsOf from piece position =
    let
        squares =
            reached from piece position ++ castlingTargets from piece position
    in
    if position.wraps then
        -- Going round either way can end on the same square.
        Set.toList (Set.fromList squares)

    else
        squares


{-| The squares the piece on `from` may move to, if it is its side's turn: those that
don't leave its own king attacked.
-}
legalFrom : Int -> Position -> List Int
legalFrom from position =
    case pieceAt from position of
        Just piece ->
            if piece.side == position.turn then
                List.filter
                    (\to -> play { from = from, to = to, promotion = Nothing } position /= Nothing)
                    (targetsOf from piece position)

            else
                []

        Nothing ->
            []


isLegal : Move -> Position -> Bool
isLegal move position =
    List.member move.to (legalFrom move.from position)


{-| The squares this side's piece on `from` might be able to move to after the other side's
move, whatever that is: as if no other piece were in the way, and a pawn could always take.
-}
premovesFrom : Side -> Int -> Position -> List Int
premovesFrom side from position =
    case pieceAt from position of
        Just piece ->
            if piece.side == side then
                let
                    alone =
                        { position | pieces = Dict.singleton from piece }
                in
                Set.toList
                    (Set.fromList
                        (attacks from piece alone ++ reached from piece alone ++ castlingPremoves from piece position)
                    )

            else
                []

        Nothing ->
            []


castlingPremoves : Int -> Piece -> Position -> List Int
castlingPremoves from piece position =
    let
        ( short, long ) =
            castlingsLeft piece.side position
    in
    if piece.kind /= King then
        []

    else
        List.filterMap identity
            [ if short then
                Just (from + 2)

              else
                Nothing
            , if long then
                Just (from - 2)

              else
                Nothing
            ]


type Ending
    = Checkmate
    | Stalemate
    | Repetition
    | FiftyMoves
    | InsufficientMaterial


{-| Whether the game is over, given its positions, the last one first. Lichess says so
itself in its games; this is for those against the computer.
-}
ending : List Position -> Maybe Ending
ending positions =
    case positions of
        [] ->
            Nothing

        position :: earlier ->
            if List.all (\move -> play move position == Nothing) (candidates position) then
                if inCheck position.turn position then
                    Just Checkmate

                else
                    Just Stalemate

            else if not (canMate White position) && not (canMate Black position) then
                Just InsufficientMaterial

            else if List.length (List.filter (samePosition position) earlier) >= 2 then
                Just Repetition

            else if quietMoves positions >= 100 then
                Just FiftyMoves

            else
                Nothing


samePosition : Position -> Position -> Bool
samePosition a b =
    a.turn
        == b.turn
        && a.castling
        == b.castling
        && a.enPassant
        == b.enPassant
        && Dict.toList a.pieces
        == Dict.toList b.pieces


{-| How many moves (of either side) ago a pawn last moved or a piece was taken.
-}
quietMoves : List Position -> Int
quietMoves positions =
    case positions of
        after :: before :: rest ->
            if Dict.size after.pieces /= Dict.size before.pieces || pawns after /= pawns before then
                0

            else
                1 + quietMoves (before :: rest)

        _ ->
            0


pawns : Position -> List Int
pawns position =
    Dict.foldr
        (\square piece soFar ->
            if piece.kind == Pawn then
                square :: soFar

            else
                soFar
        )
        []
        position.pieces


{-| Whether a side has the pieces to ever give checkmate: more than a king with one
knight or bishop.
-}
canMate : Side -> Position -> Bool
canMate side position =
    let
        kinds =
            Dict.foldl
                (\_ piece soFar ->
                    if piece.side == side && piece.kind /= King then
                        piece.kind :: soFar

                    else
                        soFar
                )
                []
                position.pieces
    in
    case kinds of
        [] ->
            False

        [ kind ] ->
            kind /= Knight && kind /= Bishop

        _ ->
            True


{-| The pieces a side has more of than the other, the most valuable first, and how much
more all its pieces are worth in pawns (below 0 if they are worth less).
-}
materialLead : Side -> Position -> { more : List PieceKind, worth : Int }
materialLead side position =
    let
        -- How many more of a kind this side has.
        difference kind =
            Dict.foldl
                (\_ piece sum ->
                    if piece.kind /= kind then
                        sum

                    else if piece.side == side then
                        sum + 1

                    else
                        sum - 1
                )
                0
                position.pieces
    in
    [ ( Queen, 9 ), ( Rook, 5 ), ( Bishop, 3 ), ( Knight, 3 ), ( Pawn, 1 ) ]
        |> List.foldl
            (\( kind, value ) { more, worth } ->
                { more = more ++ List.repeat (difference kind) kind, worth = worth + value * difference kind }
            )
            { more = [], worth = 0 }


inCheck : Side -> Position -> Bool
inCheck side position =
    Dict.foldl
        (\square piece found ->
            found || (piece.kind == King && piece.side == side && attacked (other side) square position)
        )
        False
        position.pieces


{-| What gives check to the side to move: the king's square, and the pieces attacking it, each
with the squares it does that `through`, which are none next to the king and for a knight.
-}
checks : Position -> Maybe { king : Int, attackers : List { from : Int, through : List Int } }
checks position =
    let
        attacker king ( from, piece ) =
            if piece.side == position.turn || not (List.member king (attacks from piece position)) then
                Nothing

            else
                Just
                    { from = from
                    , through =
                        -- Where the sides wrap round, there can be two ways to the king.
                        List.map (slide from position) (directions piece.kind)
                            |> List.filter (List.member king)
                            |> List.concat
                            |> List.filter (\square -> square /= king)
                    }

        kings =
            Dict.keys (Dict.filter (\_ piece -> piece == { side = position.turn, kind = King }) position.pieces)
    in
    case kings of
        king :: _ ->
            case List.filterMap (attacker king) (Dict.toList position.pieces) of
                [] ->
                    Nothing

                attackers ->
                    Just { king = king, attackers = attackers }

        [] ->
            Nothing


{-| Whether a piece of this side attacks the square: looks outwards from the square for one
that could move onto it.
-}
attacked : Side -> Int -> Position -> Bool
attacked by square position =
    let
        holds kind from =
            case pieceAt from position of
                Just piece ->
                    piece.side == by && piece.kind == kind

                Nothing ->
                    False

        slider kind direction =
            case firstPiece square position direction of
                Just piece ->
                    piece.side == by && (piece.kind == kind || piece.kind == Queen)

                Nothing ->
                    False
    in
    List.any (holds Knight) (offsets position square knightSteps)
        || List.any (slider Rook) straight
        || List.any (slider Bishop) diagonal
        || List.any (holds Pawn) (offsets position square [ ( -1, -(forward by) ), ( 1, -(forward by) ) ])
        || List.any (holds King) (offsets position square (straight ++ diagonal))


firstPiece : Int -> Position -> ( Int, Int ) -> Maybe Piece
firstPiece from position direction =
    List.head (List.reverse (slide from position direction))
        |> Maybe.andThen (\last -> pieceAt last position)


{-| The squares a piece attacks: where it moves, but a pawn takes diagonally.
-}
attacks : Int -> Piece -> Position -> List Int
attacks from piece position =
    case piece.kind of
        Pawn ->
            offsets position from [ ( -1, forward piece.side ), ( 1, forward piece.side ) ]

        Knight ->
            offsets position from knightSteps

        King ->
            offsets position from (straight ++ diagonal)

        Bishop ->
            List.concatMap (slide from position) (directions piece.kind)

        Rook ->
            List.concatMap (slide from position) (directions piece.kind)

        Queen ->
            List.concatMap (slide from position) (directions piece.kind)


{-| Which ways a piece goes any number of squares.
-}
directions : PieceKind -> List ( Int, Int )
directions kind =
    case kind of
        Pawn ->
            []

        Knight ->
            []

        Bishop ->
            diagonal

        Rook ->
            straight

        Queen ->
            straight ++ diagonal

        King ->
            []


{-| Where a piece could move, not minding its king (and not counting castling).
-}
reached : Int -> Piece -> Position -> List Int
reached from piece position =
    let
        free square =
            pieceAt square position == Nothing

        notOwn square =
            case pieceAt square position of
                Just target ->
                    target.side /= piece.side

                Nothing ->
                    True
    in
    case piece.kind of
        Pawn ->
            let
                step =
                    8 * forward piece.side

                startRank =
                    case piece.side of
                        White ->
                            1

                        Black ->
                            6

                ahead =
                    if free (from + step) then
                        (from + step)
                            :: (if rankOf from == startRank && free (from + 2 * step) then
                                    [ from + 2 * step ]

                                else
                                    []
                               )

                    else
                        []

                captures =
                    attacks from piece position
                        |> List.filter
                            (\to ->
                                (not (free to) && notOwn to) || Just to == position.enPassant
                            )
            in
            ahead ++ captures

        _ ->
            List.filter notOwn (attacks from piece position)


{-| Whether a side may still castle short and long, as far as its king and rooks not having
moved goes.
-}
castlingsLeft : Side -> Position -> ( Bool, Bool )
castlingsLeft side position =
    case side of
        White ->
            ( position.castling.whiteShort, position.castling.whiteLong )

        Black ->
            ( position.castling.blackShort, position.castling.blackLong )


castlingTargets : Int -> Piece -> Position -> List Int
castlingTargets from piece position =
    let
        first =
            case piece.side of
                White ->
                    0

                Black ->
                    56

        ( short, long ) =
            castlingsLeft piece.side position

        rook =
            Just { side = piece.side, kind = Rook }

        free files =
            List.all (\file -> pieceAt (first + file) position == Nothing) files

        -- The king may not be in check, nor pass through a square that is attacked.
        safe files =
            List.all (\file -> not (attacked (other piece.side) (first + file) position)) files
    in
    if piece.kind /= King || from /= first + 4 then
        []

    else
        (if short && pieceAt (first + 7) position == rook && free [ 5, 6 ] && safe [ 4, 5, 6 ] then
            [ first + 6 ]

         else
            []
        )
            ++ (if long && pieceAt first position == rook && free [ 1, 2, 3 ] && safe [ 4, 3, 2 ] then
                    [ first + 2 ]

                else
                    []
               )


forward : Side -> Int
forward side =
    case side of
        White ->
            1

        Black ->
            -1


knightSteps : List ( Int, Int )
knightSteps =
    [ ( 1, 2 ), ( 2, 1 ), ( 2, -1 ), ( 1, -2 ), ( -1, -2 ), ( -2, -1 ), ( -2, 1 ), ( -1, 2 ) ]


straight : List ( Int, Int )
straight =
    [ ( 1, 0 ), ( -1, 0 ), ( 0, 1 ), ( 0, -1 ) ]


diagonal : List ( Int, Int )
diagonal =
    [ ( 1, 1 ), ( 1, -1 ), ( -1, 1 ), ( -1, -1 ) ]


offset : Position -> Int -> ( Int, Int ) -> Maybe Int
offset position square ( x, y ) =
    let
        file =
            if position.wraps then
                modBy 8 (fileOf square + x)

            else
                fileOf square + x

        rank =
            rankOf square + y
    in
    if file >= 0 && file < 8 && rank >= 0 && rank < 8 then
        Just (rank * 8 + file)

    else
        Nothing


offsets : Position -> Int -> List ( Int, Int ) -> List Int
offsets position square steps =
    List.filterMap (offset position square) steps


{-| The squares in one direction, up to and with the first that holds a piece.
-}
slide : Int -> Position -> ( Int, Int ) -> List Int
slide from position direction =
    slideOn 8 from from position direction


{-| `slide` from `square` on, for a piece that started at `origin`: on a board that wraps, it
stops before it is back there. It goes at most `stepsLeft` squares.
-}
slideOn : Int -> Int -> Int -> Position -> ( Int, Int ) -> List Int
slideOn stepsLeft origin square position direction =
    case offset position square direction of
        Just next ->
            if next == origin || stepsLeft <= 0 then
                []

            else if pieceAt next position == Nothing then
                next :: slideOn (stepsLeft - 1) origin next position direction

            else
                [ next ]

        Nothing ->
            []
