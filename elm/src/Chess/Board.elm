module Chess.Board exposing
    ( Drag
    , Layout
    , Press(..)
    , Screen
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
    , squareUnder
    , stillThere
    , view
    )

{-| The chess board, and the parts that the panel beside it is made of, for games on
Lichess (Chess.elm) and against the computer (Chess.Computer).
-}

import App
import Assets.Drawings
import Chess.Rules
import Chess.Types
import Color exposing (Color)
import Coord exposing (Coord)
import Dict
import Drawing
import Sprite
import Ui
import UiId exposing (UiId)
import Units


{-| What drawing the pieces takes: last frame's `Ui.lazy` elements, and the display's scale.
-}
type alias Screen =
    { lazyCache : Ui.LazyCache UiId, uiScale : Units.UiScale }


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
    200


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
    | Play Chess.Rules.Move


press : { selected : Maybe Int, position : Chess.Rules.Position, side : Chess.Rules.Side } -> Int -> Press
press { selected, position, side } square =
    let
        holdOrPutBack =
            if Maybe.map .side (Chess.Rules.pieceAt square position) == Just side then
                Hold (Just square)

            else
                Hold Nothing
    in
    case selected of
        Just from ->
            if not (List.member square (targetsFrom side from position)) then
                holdOrPutBack

            else if Chess.Rules.isPromotion from square position then
                AskPromotion { from = from, to = square }

            else
                Play { from = from, to = square, promotion = Nothing }

        Nothing ->
            holdOrPutBack


{-| What letting go of the piece picked up does, over a square or beside the board: moves it
there, or puts it back if it can't go there.
-}
drop : { selected : Maybe Int, position : Chess.Rules.Position, side : Chess.Rules.Side } -> Maybe Int -> Press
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
targetsFrom : Chess.Rules.Side -> Int -> Chess.Rules.Position -> List Int
targetsFrom side from position =
    if position.turn == side then
        Chess.Rules.legalFrom from position

    else
        Chess.Rules.premovesFrom side from position


{-| Whether the piece on a square is the same after a move, so it can stay picked up.
-}
stillThere : Chess.Rules.Position -> Chess.Rules.Position -> Int -> Bool
stillThere before after square =
    Chess.Rules.pieceAt square before == Chess.Rules.pieceAt square after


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
    { side : Chess.Rules.Side, square : Int, copy : Int, again : Bool, within : Coord Units.UiPixels, layout : Layout }
    -> Drag
grab { side, square, copy, again, within, layout } =
    let
        place =
            turned side square

        start =
            Coord.plus
                (Coord.xy ((modBy 8 place + 8 * copy) * layout.squareSize) (place // 8 * layout.squareSize))
                within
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
squareUnder : Chess.Rules.Side -> Drag -> Maybe Int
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
turned : Chess.Rules.Side -> Int -> Int
turned side n =
    case side of
        Chess.Rules.White ->
            (7 - n // 8) * 8 + modBy 8 n

        Chess.Rules.Black ->
            n // 8 * 8 + 7 - modBy 8 n



-- THE PANEL


paragraph : Color -> String -> Ui.Element id
paragraph color string =
    Ui.customTextWrapped App.bodySize
        (Units.ui panelWidth)
        [ { text = string, color = color, font = App.sans, decorations = [], link = Nothing } ]


button : Chess.Types.UiId -> String -> Ui.Element UiId
button id label =
    Ui.button { id = UiId.Chess id, pad = Ui.padXY 8 3 } (Ui.text label)


{-| Instead of whose turn it is, when a premove is chosen. Clicking the board drops it.
-}
premoveText : String
premoveText =
    "Premove chosen (click to cancel)"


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
piece picked up marked, and a dot on the squares that piece may go to. A pawn that is
`promoting` is on its new square already, with what it can become in a row under it. A king in check is
marked too, with the pieces attacking it and the way they do. Where the sides wrap round,
faded copies of the board are on its left and right.
-}
view :
    Screen
    ->
        { position : Chess.Rules.Position
        , side : Chess.Rules.Side
        , selected : Maybe Int
        , lastMove : Maybe String
        , premove : Maybe Chess.Rules.Move
        , promoting : Maybe { from : Int, to : Int }
        , drag : Maybe Drag
        , layout : Layout
        }
    -> Ui.Element UiId
view screen { position, side, selected, lastMove, premove, promoting, drag, layout } =
    let
        { squareSize, copies } =
            layout

        -- One drawing for each kind and colour on the board, as the first time they are slow to make.
        drawings =
            Dict.foldl
                (\_ piece soFar ->
                    if List.any (\( other, _ ) -> other == piece) soFar then
                        soFar

                    else
                        ( piece, pieceView screen squareSize piece ) :: soFar
                )
                []
                position.pieces

        -- Whose piece is drawn on a square.
        standsOn square =
            case promoting of
                Just { from, to } ->
                    if square == from then
                        Nothing

                    else if square == to then
                        Chess.Rules.pieceAt from position

                    else
                        Chess.Rules.pieceAt square position

                Nothing ->
                    Chess.Rules.pieceAt square position

        drawingAt square =
            List.filter (\( piece, _ ) -> Just piece == standsOn square) drawings
                |> List.head
                |> Maybe.map Tuple.second
                |> Maybe.withDefault Ui.empty

        -- The piece that is drawn under the mouse instead of on its square.
        dragged =
            keepIf (\{ from, moved } -> moved && selected == Just from) drag

        over =
            Maybe.andThen (squareUnder side) dragged

        targets =
            case ( selected, promoting ) of
                ( Just from, Nothing ) ->
                    targetsFrom side from position

                _ ->
                    []

        lastSquares =
            Maybe.withDefault [] (Maybe.map uciSquares lastMove)

        premoveSquares =
            Maybe.withDefault [] (Maybe.map (\{ from, to } -> [ from, to ]) premove)

        ( inCheck, checkedThrough ) =
            case Chess.Rules.checks position of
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
                Chess.Rules.White ->
                    ( downwards, upwards )

                Chess.Rules.Black ->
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
                        Ui.empty

                    else
                        drawingAt square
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
            , Ui.colorText Color.dimTextColor (String.left 1 (Chess.Rules.squareName file))
            )

        squares =
            Ui.column 0 (List.map (\rank -> Ui.row 0 (List.map (squareAt rank) columns)) ranks)
    in
    Ui.inFront
        (( Coord.xy labelRoom 0
         , Ui.inFront
            [ ( Coord.origin, squares )
            , ( Coord.origin
              , case dragged of
                    Just { from, at } ->
                        draggedView layout (drawingAt from) at

                    Nothing ->
                        Ui.empty
              )
            , case promoting of
                Just { to } ->
                    promotionView screen layout side to

                Nothing ->
                    ( Coord.origin, Ui.empty )
            ]
         )
            :: List.indexedMap rankLabel ranks
            ++ List.indexedMap fileLabel files
        )


{-| The pieces a pawn can become, in a row under the square it reaches, and where on the board
that is. Clicking the board instead puts the pawn back.
-}
promotionView : Screen -> Layout -> Chess.Rules.Side -> Int -> ( Coord Units.UiPixels, Ui.Element UiId )
promotionView screen { squareSize, copies } side square =
    let
        place =
            turned side square

        area =
            Coord.xy squareSize squareSize

        -- A button's own colour is too dark for the black pieces, and the board's would look like part of it.
        background =
            Sprite.rectangle
                Color.chessLightMarkedColor
                { topLeft = Coord.origin, bottomRight = area }
                Coord.origin
                area

        choice kind =
            Ui.button { id = UiId.Chess (Chess.Types.Promote kind), pad = Ui.padXY 2 2 }
                (Ui.inFront
                    [ ( Coord.origin, Ui.triangles { size = area, triangles = background } )
                    , ( Coord.origin, pieceView screen squareSize { side = side, kind = kind } )
                    ]
                )

        choices =
            Ui.row 0 (List.map choice [ Chess.Rules.Queen, Chess.Rules.Knight, Chess.Rules.Rook, Chess.Rules.Bishop ])

        width =
            Coord.xRaw (Ui.size choices)
    in
    ( Coord.xy
        (clamp 0
            ((8 + 2 * copies) * squareSize - width)
            ((copies + modBy 8 place) * squareSize + (squareSize - width) // 2)
        )
        ((place // 8 + 1) * squareSize)
    , choices
    )


{-| A piece with its middle under the mouse, or at the board's edge once the mouse is beyond it.
The element covers the board, as only what is inside an element is drawn.
-}
draggedView : Layout -> Ui.Element UiId -> Coord Units.UiPixels -> Ui.Element UiId
draggedView { squareSize, copies } piece at =
    let
        board =
            Coord.xy ((8 + 2 * copies) * squareSize) (8 * squareSize)

        middle =
            Coord.componentMax
                Coord.origin
                (Coord.componentMin board (Coord.plus (Coord.xy (copies * squareSize) 0) at))
    in
    Ui.inFront
        [ ( board, Ui.empty )
        , ( Coord.minus (Coord.xy (squareSize // 2) (squareSize // 2)) middle, piece )
        ]


{-| The two squares of a move in UCI.
-}
uciSquares : String -> List Int
uciSquares uci =
    List.filterMap Chess.Rules.squareFromName [ String.slice 0 2 uci, String.slice 2 4 uci ]


type Mark
    = Unmarked
    | -- Part of the last move, or the piece picked up.
      Marked
    | Premoved
    | -- The king in check, or a piece attacking it.
      InCheck


squareView :
    { square : Int, copy : Int, squareSize : Int, piece : Ui.Element UiId, mark : Mark, dot : Maybe Color }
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
                ( Chess.Types.Square square, [] )

            else
                ( Chess.Types.SquareCopy square copy
                , Sprite.rectangle Color.chessFadeColor { topLeft = Coord.origin, bottomRight = area } Coord.origin area
                )
    in
    Ui.elWithId (UiId.Chess id)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.inFront
            [ ( Coord.origin, Ui.triangles { size = area, triangles = background } )
            , ( Coord.origin, piece )
            , ( Coord.origin, Ui.triangles { size = area, triangles = dotTriangles ++ fade } )
            ]
        )


{-| The pieces a side has more of, small, and how much it is ahead in pawns, as Lichess shows it
beside each player. Always as high, so what is below it stays where it is.
-}
materialView : Screen -> Chess.Rules.Side -> Chess.Rules.Position -> Ui.Element UiId
materialView screen side position =
    let
        { more, worth } =
            Chess.Rules.materialLead side position

        smallPiece index kind =
            ( Coord.xy (index * 15) 0, Ui.lazy4 screen.lazyCache drawingView screen.uiScale 24 Color.dimTextColor kind )
    in
    Ui.row 6
        [ -- The space keeps the height without pieces.
          Ui.inFront (( Coord.xy 0 24, Ui.empty ) :: List.indexedMap smallPiece more)
        , if worth > 0 then
            Ui.colorText Color.dimTextColor ("+" ++ String.fromInt worth)

          else
            Ui.empty
        ]


pieceView : Screen -> Int -> Chess.Rules.Piece -> Ui.Element UiId
pieceView screen squareSize { side, kind } =
    Ui.lazy4 screen.lazyCache
        drawingView
        screen.uiScale
        squareSize
        (case side of
            Chess.Rules.White ->
                Color.chessWhitePieceColor

            Chess.Rules.Black ->
                Color.chessBlackPieceColor
        )
        kind


{-| A piece this wide and high, filled with a colour.
-}
drawingView : Units.UiScale -> Int -> Color -> Chess.Rules.PieceKind -> Ui.Element UiId
drawingView uiScale width color kind =
    Drawing.smooth { width = width, tint = color, uiScale = uiScale }
        (case kind of
            Chess.Rules.Pawn ->
                Assets.Drawings.sprite_Chess_pawn

            Chess.Rules.Knight ->
                Assets.Drawings.sprite_Chess_knight

            Chess.Rules.Bishop ->
                Assets.Drawings.sprite_Chess_bishop

            Chess.Rules.Rook ->
                Assets.Drawings.sprite_Chess_rook

            Chess.Rules.Queen ->
                Assets.Drawings.sprite_Chess_queen

            Chess.Rules.King ->
                Assets.Drawings.sprite_Chess_king
        )
