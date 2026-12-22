module Lichess.Chess exposing
    ( Castling
    , Move
    , Piece
    , PieceKind(..)
    , Position
    , Side(..)
    , applyUci
    , fromFen
    , isPromotion
    , legalFrom
    , other
    , pieceAt
    , squareFromName
    , squareName
    , start
    , toUci
    )

{-| The rules of standard chess, as much of them as playing on Lichess needs: where the
pieces are after a list of moves, and where a piece may go. Lichess is the judge of the
game (checkmate, draws, the clock), so none of that is here.

A square is 0 to 63: a1 is 0, h1 is 7, a2 is 8 and h8 is 63. Moves are written as UCI:
the squares left and arrived at, and the new piece's letter on a promotion ("e7e8q").

-}

import Dict exposing (Dict)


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
    case ( squareFromName (String.slice 0 2 uci), squareFromName (String.slice 2 4 uci) ) of
        ( Just from, Just to ) ->
            apply
                { from = from
                , to = to
                , promotion =
                    case String.toList (String.slice 4 5 uci) of
                        [ letter ] ->
                            kindFromLetter letter

                        _ ->
                            Nothing
                }
                position

        _ ->
            position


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

                ownRook =
                    pieceAt move.to position == Just { side = piece.side, kind = Rook }

                isCastling =
                    isKing && (ownRook || abs (fileOf move.to - fileOf move.from) == 2)

                moved =
                    if isCastling then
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


{-| The squares the piece on `from` may move to, if it is its side's turn: those that
don't leave its own king attacked.
-}
legalFrom : Int -> Position -> List Int
legalFrom from position =
    case pieceAt from position of
        Just piece ->
            if piece.side == position.turn then
                (reached from piece position ++ castlingTargets from piece position)
                    |> List.filter
                        (\to ->
                            not (inCheck piece.side (apply { from = from, to = to, promotion = Nothing } position))
                        )

            else
                []

        Nothing ->
            []


inCheck : Side -> Position -> Bool
inCheck side position =
    Dict.toList position.pieces
        |> List.any
            (\( square, piece ) ->
                piece.side == side && piece.kind == King && attacked (other side) square position
            )


{-| Whether a piece of this side attacks the square.
-}
attacked : Side -> Int -> Position -> Bool
attacked by square position =
    Dict.toList position.pieces
        |> List.any
            (\( from, piece ) ->
                piece.side == by && List.member square (attacks from piece position)
            )


{-| The squares a piece attacks: where it moves, but a pawn takes diagonally.
-}
attacks : Int -> Piece -> Position -> List Int
attacks from piece position =
    case piece.kind of
        Pawn ->
            offsets from [ ( -1, forward piece.side ), ( 1, forward piece.side ) ]

        Knight ->
            offsets from knightSteps

        King ->
            offsets from (straight ++ diagonal)

        Bishop ->
            List.concatMap (slide from position) diagonal

        Rook ->
            List.concatMap (slide from position) straight

        Queen ->
            List.concatMap (slide from position) (straight ++ diagonal)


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
            case piece.side of
                White ->
                    ( position.castling.whiteShort, position.castling.whiteLong )

                Black ->
                    ( position.castling.blackShort, position.castling.blackLong )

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


offset : Int -> ( Int, Int ) -> Maybe Int
offset square ( x, y ) =
    let
        file =
            fileOf square + x

        rank =
            rankOf square + y
    in
    if file >= 0 && file < 8 && rank >= 0 && rank < 8 then
        Just (rank * 8 + file)

    else
        Nothing


offsets : Int -> List ( Int, Int ) -> List Int
offsets square steps =
    List.filterMap (offset square) steps


{-| The squares in one direction, up to and with the first that holds a piece.
-}
slide : Int -> Position -> ( Int, Int ) -> List Int
slide from position direction =
    case offset from direction of
        Just next ->
            if pieceAt next position == Nothing then
                next :: slide next position direction

            else
                [ next ]

        Nothing ->
            []
