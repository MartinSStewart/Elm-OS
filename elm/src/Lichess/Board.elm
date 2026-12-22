module Lichess.Board exposing
    ( Drag
    , Layout
    , Press(..)
    , button
    , clockText
    , drop
    , grab
    , keepIf
    , layoutIn
    , materialView
    , moveBy
    , panelGap
    , panelWidth
    , paragraph
    , premoveText
    , press
    , promotionView
    , squareUnder
    , stillThere
    , view
    )

{-| The chess board, and the parts that the panel beside it is made of, for games on
Lichess (Lichess.elm) and against the computer (Lichess.Computer).
-}

import App
import Color exposing (Color)
import Coord exposing (Coord)
import Lichess.Chess
import Lichess.Types
import Sprite
import Sprites
import Ui
import UiId exposing (UiId)
import Units


{-| How the board is laid out in the app's window.
-}
type alias Layout =
    { squareSize : Int
    , -- On a board whose sides wrap round, how many files of the copies on its left and
      -- right are shown. 0 without copies.
      copies : Int
    }


{-| The squares are as big as leaves room for the window's title, the numbers and letters
beside the board, and the panel. The copies are as wide as fits without making the squares
much smaller than with two files of each.
-}
layoutIn : { wraps : Bool } -> Coord Units.UiPixels -> Layout
layoutIn { wraps } window =
    let
        ( width, height ) =
            Coord.toTuple window

        squareSizeWith copies =
            max 24
                (min
                    ((width - panelWidth - panelGap - labelRoom - 12) // (8 + 2 * copies))
                    ((height - labelRoom - 50) // 8)
                )

        copies_ =
            if wraps then
                List.range 3 8
                    |> List.filter (\copies -> 10 * squareSizeWith copies >= 9 * squareSizeWith 2)
                    |> List.maximum
                    |> Maybe.withDefault 2

            else
                0
    in
    { squareSize = squareSizeWith copies_, copies = copies_ }


{-| Beside the board, for the ranks' numbers and the files' letters.
-}
labelRoom : Int
labelRoom =
    22


panelWidth : Int
panelWidth =
    260


{-| Between the board and the panel.
-}
panelGap : Int
panelGap =
    16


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
            if Maybe.map .side (Lichess.Chess.pieceAt square position) == Just side then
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


{-| What letting go of the piece picked up does, over a square or beside the board: moves it
there, or puts it back if it can't go there.
-}
drop : { selected : Maybe Int, position : Lichess.Chess.Position, side : Lichess.Chess.Side } -> Maybe Int -> Press
drop held target =
    case ( held.selected, target ) of
        ( Just _, Just square ) ->
            case press held square of
                Hold _ ->
                    Hold Nothing

                AskPromotion promoting ->
                    AskPromotion promoting

                Play move ->
                    Play move

        _ ->
            Hold Nothing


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



-- DRAGGING


{-| The mouse button is held down since pressing a piece. Until the mouse has moved a little it
may be a click instead, after which the piece stays picked up.
-}
type alias Drag =
    { from : Int
    , -- The piece was picked up already: a click puts it back.
      again : Bool
    , -- Where on the board the mouse pressed, and where it is.
      start : Coord Units.UiPixels
    , at : Coord Units.UiPixels
    , moved : Bool
    , -- Of the board that is dragged on.
      layout : Layout
    }


{-| A press on a square, `within` it, with this side at the bottom. `copy` is 0, or -1 or 1 on
the copy of the board on the left or right.
-}
grab :
    { side : Lichess.Chess.Side, square : Int, copy : Int, again : Bool, within : Coord Units.UiPixels, layout : Layout }
    -> Drag
grab { side, square, copy, again, within, layout } =
    let
        place =
            turned side square

        start =
            Coord.plus (Coord.xy ((modBy 8 place + 8 * copy) * layout.squareSize) (place // 8 * layout.squareSize)) within
    in
    { from = square, again = again, start = start, at = start, moved = False, layout = layout }


moveBy : Coord Units.UiPixels -> Drag -> Drag
moveBy by drag =
    let
        at =
            Coord.plus by drag.at

        ( x, y ) =
            Coord.toTuple (Coord.minus drag.start at)
    in
    { drag | at = at, moved = drag.moved || abs x > 3 || abs y > 3 }


{-| The square the mouse is over, Nothing beside the board.
-}
squareUnder : Lichess.Chess.Side -> Drag -> Maybe Int
squareUnder side drag =
    let
        layout =
            drag.layout

        ( x, y ) =
            Coord.toTuple drag.at

        column =
            floor (toFloat x / toFloat layout.squareSize)
    in
    if column >= -layout.copies && column < 8 + layout.copies && y >= 0 && y < 8 * layout.squareSize then
        Just (turned side (y // layout.squareSize * 8 + modBy 8 column))

    else
        Nothing


{-| From a square to its place on the board as shown, counted in rows from the top left, and
back.
-}
turned : Lichess.Chess.Side -> Int -> Int
turned side n =
    case side of
        Lichess.Chess.White ->
            (7 - n // 8) * 8 + modBy 8 n

        Lichess.Chess.Black ->
            n // 8 * 8 + 7 - modBy 8 n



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
piece picked up marked, and a dot on the squares that piece may go to. A king in check is
marked too, with the pieces attacking it and the way they do. Where the sides wrap round,
faded copies of the board are on its left and right.
-}
view :
    { position : Lichess.Chess.Position
    , side : Lichess.Chess.Side
    , selected : Maybe Int
    , lastMove : Maybe String
    , premove : Maybe Lichess.Chess.Move
    , drag : Maybe Drag
    , layout : Layout
    }
    -> Ui.Element UiId
view { position, side, selected, lastMove, premove, drag, layout } =
    let
        { squareSize, copies } =
            layout

        -- The piece that is drawn under the mouse instead of on its square.
        dragged =
            keepIf (\{ from, moved } -> moved && selected == Just from) drag

        over =
            Maybe.andThen (squareUnder side) dragged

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

        ( inCheck, checkedThrough ) =
            case Lichess.Chess.checks position of
                Just { king, attackers } ->
                    ( king :: List.map .from attackers, List.concatMap .through attackers )

                Nothing ->
                    ( [], [] )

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

        columns =
            List.map
                (\column ->
                    { copy = floor (toFloat column / 8)
                    , file = List.head (List.drop (modBy 8 column) files) |> Maybe.withDefault 0
                    }
                )
                (List.range -copies (7 + copies))

        squareAt rank { copy, file } =
            let
                square =
                    rank * 8 + file
            in
            squareView
                { square = square
                , copy = copy
                , squareSize = squareSize
                , piece =
                    if Maybe.map .from dragged == Just square then
                        Nothing

                    else
                        Lichess.Chess.pieceAt square position
                , mark =
                    if List.member square premoveSquares then
                        Premoved

                    else if selected == Just square || (over == Just square && List.member square targets) then
                        Marked

                    else if List.member square inCheck then
                        InCheck

                    else if List.member square lastSquares then
                        Marked

                    else
                        Unmarked
                , dot =
                    if List.member square targets then
                        Just Color.chessTargetColor

                    else if List.member square checkedThrough then
                        Just Color.chessCheckColor

                    else
                        Nothing
                }

        -- In the middle of a row or column's side: a letter is about 10 wide and 22 high.
        rankLabel row rank =
            ( Coord.xy 4 (row * squareSize + (squareSize - 22) // 2)
            , Ui.colorText Color.dimTextColor (String.fromInt (rank + 1))
            )

        fileLabel column file =
            ( Coord.xy (labelRoom + (copies + column) * squareSize + (squareSize - 10) // 2) (8 * squareSize)
            , Ui.colorText Color.dimTextColor (String.left 1 (Lichess.Chess.squareName file))
            )

        squares =
            Ui.column 0 (List.map (\rank -> Ui.row 0 (List.map (squareAt rank) columns)) ranks)
    in
    Ui.inFront
        (( Coord.xy labelRoom 0, withDragged layout position dragged squares )
            :: List.indexedMap rankLabel ranks
            ++ List.indexedMap fileLabel files
        )


withDragged : Layout -> Lichess.Chess.Position -> Maybe Drag -> Ui.Element id -> Ui.Element id
withDragged layout position dragged squares =
    Ui.inFront
        [ ( Coord.origin, squares )
        , ( Coord.origin
          , case dragged of
                Just { from, at } ->
                    draggedView layout (Lichess.Chess.pieceAt from position) at

                Nothing ->
                    Ui.empty
          )
        ]


{-| A piece with its middle under the mouse, or at the board's edge once the mouse is beyond it.
The element covers the board, as only what is inside an element is drawn.
-}
draggedView : Layout -> Maybe Lichess.Chess.Piece -> Coord Units.UiPixels -> Ui.Element id
draggedView { squareSize, copies } piece at =
    let
        board =
            Coord.xy ((8 + 2 * copies) * squareSize) (8 * squareSize)

        middle =
            Coord.componentMax Coord.origin (Coord.componentMin board (Coord.plus (Coord.xy (copies * squareSize) 0) at))
    in
    Ui.triangles
        { size = board
        , triangles =
            Sprite.move
                (Coord.minus (Coord.xy (squareSize // 2) (squareSize // 2)) middle)
                (pieceTriangles squareSize piece)
        }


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
    | -- The king in check, or a piece attacking it.
      InCheck


squareView :
    { square : Int, copy : Int, squareSize : Int, piece : Maybe Lichess.Chess.Piece, mark : Mark, dot : Maybe Color }
    -> Ui.Element UiId
squareView { square, copy, squareSize, piece, mark, dot } =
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

                InCheck ->
                    ( Color.chessDarkCheckColor, Color.chessLightCheckColor )

        color =
            if dark then
                darkColor

            else
                lightColor

        area =
            Coord.xy squareSize squareSize

        background =
            Sprite.rectangle color { topLeft = Coord.origin, bottomRight = area } Coord.origin area

        dotTriangles =
            case dot of
                Just dotColor ->
                    Sprite.circle dotColor 1 ( toFloat squareSize / 2, toFloat squareSize / 2 ) (toFloat squareSize / 7)

                Nothing ->
                    []

        ( id, fade ) =
            if copy == 0 then
                ( Lichess.Types.Square square, [] )

            else
                ( Lichess.Types.SquareCopy square copy
                , Sprite.rectangle Color.chessFadeColor { topLeft = Coord.origin, bottomRight = area } Coord.origin area
                )
    in
    Ui.elWithId (UiId.Lichess id)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles { size = area, triangles = background ++ pieceTriangles squareSize piece ++ dotTriangles ++ fade })


{-| The pieces a side has more of, small, and how much it is ahead in pawns, as Lichess shows it
beside each player. Always as high, so what is below it stays where it is.
-}
materialView : Lichess.Chess.Side -> Lichess.Chess.Position -> Ui.Element id
materialView side position =
    let
        { more, worth } =
            Lichess.Chess.materialLead side position

        pieceView index kind =
            Sprite.move (Coord.xy (index * 15) 0) (pieceSpriteTriangles 24 Color.dimTextColor kind)
    in
    Ui.row 6
        [ Ui.triangles
            { size =
                Coord.xy
                    (if List.isEmpty more then
                        0

                     else
                        List.length more * 15 + 9
                    )
                    24
            , triangles = List.concat (List.indexedMap pieceView more)
            }
        , if worth > 0 then
            Ui.colorText Color.dimTextColor ("+" ++ String.fromInt worth)

          else
            Ui.empty
        ]


pieceTriangles : Int -> Maybe Lichess.Chess.Piece -> List (Sprite.Triangle Units.UiPixels)
pieceTriangles squareSize piece =
    case piece of
        Just { side, kind } ->
            let
                fillColor =
                    case side of
                        Lichess.Chess.White ->
                            Color.chessWhitePieceColor

                        Lichess.Chess.Black ->
                            Color.chessBlackPieceColor
            in
            pieceSpriteTriangles (toFloat squareSize) fillColor kind

        Nothing ->
            []


{-| A piece on a square of this size. Its sprites leave out most of the empty edge of the square
(tools/make-chess-sprites.py draws them so): they are 41/48 of it, from 3.5/48 across and
3.2/48 down.
-}
pieceSpriteTriangles : Float -> Color -> Lichess.Chess.PieceKind -> List (Sprite.Triangle Units.UiPixels)
pieceSpriteTriangles squareSize fillColor kind =
    let
        ( fill, line ) =
            pieceSprites kind

        unit =
            squareSize / 48
    in
    (Sprite.wholeSprite fillColor fill Coord.origin ++ Sprite.wholeSprite Color.black line Coord.origin)
        |> Sprite.sampled Sprite.Linear
        |> Sprite.scaleAndMove (unit * 41 / 96) ( unit * 3.5, unit * 3.2 )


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
