module Evergreen.V56.Lichess.Chess exposing (..)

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
