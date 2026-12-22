module Lichess.Board exposing
    ( Press(..)
    , button
    , clockText
    , panelWidth
    , paragraph
    , press
    , promotionView
    , size
    , view
    )

{-| The chess board, and the parts that the panel beside it is made of, for games on
Lichess (Lichess.elm) and against the computer (Lichess.Computer).
-}

import App
import Color exposing (Color)
import Coord
import Lichess.Chess
import Lichess.Types
import Sprite
import Sprites
import Ui
import UiId exposing (UiId)
import Units


squareSize : Int
squareSize =
    48


size : Int
size =
    8 * squareSize


panelWidth : Int
panelWidth =
    260


{-| What clicking a square does, when it is the player's turn.
-}
type Press
    = -- The piece on this square is picked up, or with Nothing the one held is put back.
      Hold (Maybe Int)
      -- A pawn reaches the last rank: ask for the new piece.
    | AskPromotion { from : Int, to : Int }
    | Play Lichess.Chess.Move


press : { selected : Maybe Int, position : Lichess.Chess.Position } -> Int -> Press
press { selected, position } square =
    let
        holdOrPutBack =
            if
                (Maybe.map .side (Lichess.Chess.pieceAt square position) == Just position.turn)
                    && (selected /= Just square)
            then
                Hold (Just square)

            else
                Hold Nothing
    in
    case selected of
        Just from ->
            if not (List.member square (Lichess.Chess.legalFrom from position)) then
                holdOrPutBack

            else if Lichess.Chess.isPromotion from square position then
                AskPromotion { from = from, to = square }

            else
                Play { from = from, to = square, promotion = Nothing }

        Nothing ->
            holdOrPutBack



-- THE PANEL


paragraph : Color -> String -> Ui.Element id
paragraph color string =
    Ui.customTextWrapped App.bodySize
        (Units.ui panelWidth)
        [ { text = string, color = color, font = App.sans, decorations = [], link = Nothing } ]


button : Lichess.Types.UiId -> String -> Ui.Element UiId
button id label =
    Ui.button { id = UiId.Lichess id, pad = Ui.padXY 8 3 } (Ui.text label)


promotionView : Ui.Element UiId
promotionView =
    Ui.column 4
        [ Ui.text "Promote to:"
        , Ui.row 4
            [ button (Lichess.Types.Promote Lichess.Chess.Queen) "Queen"
            , button (Lichess.Types.Promote Lichess.Chess.Knight) "Knight"
            ]
        , Ui.row 4
            [ button (Lichess.Types.Promote Lichess.Chess.Rook) "Rook"
            , button (Lichess.Types.Promote Lichess.Chess.Bishop) "Bishop"
            ]
        , button Lichess.Types.CancelPromotion "Cancel"
        ]


clockText : Int -> String
clockText ms =
    let
        seconds =
            max 0 ms // 1000

        two n =
            String.padLeft 2 '0' (String.fromInt n)
    in
    if seconds >= 24 * 60 * 60 then
        "-:--"

    else if seconds >= 3600 then
        String.fromInt (seconds // 3600) ++ ":" ++ two (modBy 60 (seconds // 60)) ++ ":" ++ two (modBy 60 seconds)

    else
        String.fromInt (seconds // 60) ++ ":" ++ two (modBy 60 seconds)



-- THE BOARD


{-| The board with `side` at the bottom, the last move (UCI) and the piece picked up marked,
and a dot on the squares that piece may go to.
-}
view : { position : Lichess.Chess.Position, side : Lichess.Chess.Side, selected : Maybe Int, lastMove : Maybe String } -> Ui.Element UiId
view { position, side, selected, lastMove } =
    let
        targets =
            case selected of
                Just from ->
                    Lichess.Chess.legalFrom from position

                Nothing ->
                    []

        marked =
            Maybe.withDefault [] (Maybe.map uciSquares lastMove)

        upwards =
            List.range 0 7

        downwards =
            List.reverse upwards

        ( ranks, files ) =
            case side of
                Lichess.Chess.White ->
                    ( downwards, upwards )

                Lichess.Chess.Black ->
                    ( upwards, downwards )

        squareAt rank file =
            let
                square =
                    rank * 8 + file
            in
            squareView
                { square = square
                , piece = Lichess.Chess.pieceAt square position
                , marked = selected == Just square || List.member square marked
                , target = List.member square targets
                }
    in
    Ui.column 0 (List.map (\rank -> Ui.row 0 (List.map (squareAt rank) files)) ranks)


{-| The two squares of a move in UCI.
-}
uciSquares : String -> List Int
uciSquares uci =
    List.filterMap Lichess.Chess.squareFromName [ String.slice 0 2 uci, String.slice 2 4 uci ]


squareView : { square : Int, piece : Maybe Lichess.Chess.Piece, marked : Bool, target : Bool } -> Ui.Element UiId
squareView { square, piece, marked, target } =
    let
        dark =
            modBy 2 (square // 8 + modBy 8 square) == 0

        color =
            case ( marked, dark ) of
                ( True, True ) ->
                    Color.chessDarkMarkedColor

                ( True, False ) ->
                    Color.chessLightMarkedColor

                ( False, True ) ->
                    Color.chessDarkColor

                ( False, False ) ->
                    Color.chessLightColor

        area =
            Coord.xy squareSize squareSize

        background =
            Sprite.rectangle color { topLeft = Coord.origin, bottomRight = area } Coord.origin area

        pieceTriangles =
            case piece of
                Just { side, kind } ->
                    let
                        ( fill, line ) =
                            pieceSprites kind

                        fillColor =
                            case side of
                                Lichess.Chess.White ->
                                    Color.chessWhitePieceColor

                                Lichess.Chess.Black ->
                                    Color.chessBlackPieceColor
                    in
                    Sprite.wholeSprite fillColor fill Coord.origin
                        ++ Sprite.wholeSprite Color.black line Coord.origin

                Nothing ->
                    []

        dot =
            if target then
                Sprite.circle Color.chessTargetColor 1 ( toFloat squareSize / 2, toFloat squareSize / 2 ) 7

            else
                []
    in
    Ui.elWithId (UiId.Lichess (Lichess.Types.Square square))
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles { size = area, triangles = background ++ pieceTriangles ++ dot })


pieceSprites : Lichess.Chess.PieceKind -> ( Sprites.Name, Sprites.Name )
pieceSprites kind =
    case kind of
        Lichess.Chess.Pawn ->
            ( Sprites.ChessPawnFill, Sprites.ChessPawnLine )

        Lichess.Chess.Knight ->
            ( Sprites.ChessKnightFill, Sprites.ChessKnightLine )

        Lichess.Chess.Bishop ->
            ( Sprites.ChessBishopFill, Sprites.ChessBishopLine )

        Lichess.Chess.Rook ->
            ( Sprites.ChessRookFill, Sprites.ChessRookLine )

        Lichess.Chess.Queen ->
            ( Sprites.ChessQueenFill, Sprites.ChessQueenLine )

        Lichess.Chess.King ->
            ( Sprites.ChessKingFill, Sprites.ChessKingLine )
