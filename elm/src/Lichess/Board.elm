module Lichess.Board exposing
    ( Press(..)
    , button
    , clockText
    , keepIf
    , panelWidth
    , paragraph
    , premoveText
    , press
    , promotionView
    , size
    , stillThere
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


{-| What clicking a square does.
-}
type Press
    = -- The piece on this square is picked up, or with Nothing the one held is put back.
      Hold (Maybe Int)
      -- A pawn reaches the last rank: ask for the new piece.
    | AskPromotion { from : Int, to : Int }
      -- Now if it is the player's turn, or else as a premove: once the other side has moved, if
      -- it is legal then.
    | Play Lichess.Chess.Move


press : { selected : Maybe Int, position : Lichess.Chess.Position, side : Lichess.Chess.Side } -> Int -> Press
press { selected, position, side } square =
    let
        holdOrPutBack =
            if
                (Maybe.map .side (Lichess.Chess.pieceAt square position) == Just side)
                    && (selected /= Just square)
            then
                Hold (Just square)

            else
                Hold Nothing
    in
    case selected of
        Just from ->
            if not (List.member square (targetsFrom side from position)) then
                holdOrPutBack

            else if Lichess.Chess.isPromotion from square position then
                AskPromotion { from = from, to = square }

            else
                Play { from = from, to = square, promotion = Nothing }

        Nothing ->
            holdOrPutBack


{-| Where the player (`side`) may put the piece on a square, now or as a premove.
-}
targetsFrom : Lichess.Chess.Side -> Int -> Lichess.Chess.Position -> List Int
targetsFrom side from position =
    if position.turn == side then
        Lichess.Chess.legalFrom from position

    else
        Lichess.Chess.premovesFrom side from position


{-| Whether the piece on a square is the same after a move, so it can stay picked up.
-}
stillThere : Lichess.Chess.Position -> Lichess.Chess.Position -> Int -> Bool
stillThere before after square =
    Lichess.Chess.pieceAt square before == Lichess.Chess.pieceAt square after


keepIf : (a -> Bool) -> Maybe a -> Maybe a
keepIf keep maybe =
    case maybe of
        Just a ->
            if keep a then
                maybe

            else
                Nothing

        Nothing ->
            Nothing



-- THE PANEL


paragraph : Color -> String -> Ui.Element id
paragraph color string =
    Ui.customTextWrapped App.bodySize
        (Units.ui panelWidth)
        [ { text = string, color = color, font = App.sans, decorations = [], link = Nothing } ]


button : Lichess.Types.UiId -> String -> Ui.Element UiId
button id label =
    Ui.button { id = UiId.Lichess id, pad = Ui.padXY 8 3 } (Ui.text label)


{-| Instead of whose turn it is, when a premove is chosen. Clicking the board drops it.
-}
premoveText : String
premoveText =
    "Premove chosen (click to cancel)"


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


{-| The board with the player's `side` at the bottom, the last move (UCI), the premove and the
piece picked up marked, and a dot on the squares that piece may go to.
-}
view :
    { position : Lichess.Chess.Position
    , side : Lichess.Chess.Side
    , selected : Maybe Int
    , lastMove : Maybe String
    , premove : Maybe Lichess.Chess.Move
    }
    -> Ui.Element UiId
view { position, side, selected, lastMove, premove } =
    let
        targets =
            case selected of
                Just from ->
                    targetsFrom side from position

                Nothing ->
                    []

        lastSquares =
            Maybe.withDefault [] (Maybe.map uciSquares lastMove)

        premoveSquares =
            Maybe.withDefault [] (Maybe.map (\{ from, to } -> [ from, to ]) premove)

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
                , mark =
                    if List.member square premoveSquares then
                        Premoved

                    else if selected == Just square || List.member square lastSquares then
                        Marked

                    else
                        Unmarked
                , target = List.member square targets
                }
    in
    Ui.column 0 (List.map (\rank -> Ui.row 0 (List.map (squareAt rank) files)) ranks)


{-| The two squares of a move in UCI.
-}
uciSquares : String -> List Int
uciSquares uci =
    List.filterMap Lichess.Chess.squareFromName [ String.slice 0 2 uci, String.slice 2 4 uci ]


type Mark
    = Unmarked
    | -- Part of the last move, or the piece picked up.
      Marked
    | Premoved


squareView : { square : Int, piece : Maybe Lichess.Chess.Piece, mark : Mark, target : Bool } -> Ui.Element UiId
squareView { square, piece, mark, target } =
    let
        dark =
            modBy 2 (square // 8 + modBy 8 square) == 0

        ( darkColor, lightColor ) =
            case mark of
                Unmarked ->
                    ( Color.chessDarkColor, Color.chessLightColor )

                Marked ->
                    ( Color.chessDarkMarkedColor, Color.chessLightMarkedColor )

                Premoved ->
                    ( Color.chessDarkPremoveColor, Color.chessLightPremoveColor )

        color =
            if dark then
                darkColor

            else
                lightColor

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
