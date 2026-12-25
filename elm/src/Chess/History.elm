module Chess.History exposing (Browsing, History, Play, at, currentSpan, plays, show, shownMoves, step, view)

{-| The moves of a game, listed beside the board, and going back through them to see how the
board was. The game itself goes on meanwhile.
-}

import Array
import Chess.Board
import Chess.GameId
import Chess.Rules
import Chess.Types
import Color
import Coord
import Ui
import UiId exposing (UiId)
import Units


{-| A move that was played, in the usual notation (Nf3) and in UCI (g1f3), and the position
after it.
-}
type alias Play =
    { name : String, uci : String, after : Chess.Rules.Position }


{-| `plays` has the first move first.
-}
type alias History =
    { id : Chess.GameId.GameId, start : Chess.Rules.Position, plays : List Play }


{-| The board is shown as it was after this many moves of the game with this id.
-}
type alias Browsing =
    { id : Chess.GameId.GameId, moves : Int }


{-| The moves (UCI) of a game from a position.
-}
plays : Chess.Rules.Position -> List String -> List Play
plays position moves =
    case moves of
        [] ->
            []

        uci :: rest ->
            let
                after =
                    Chess.Rules.applyUci uci position
            in
            { name = Chess.Rules.moveName uci position, uci = uci, after = after } :: plays after rest


{-| After how many moves the board is shown, Nothing for how the game stands now.
-}
shownMoves : Maybe Browsing -> History -> Maybe Int
shownMoves browsing history =
    case browsing of
        Just { id, moves } ->
            if id == history.id && moves < List.length history.plays then
                Just moves

            else
                Nothing

        Nothing ->
            Nothing


show : Int -> History -> Maybe Browsing
show moves history =
    if moves >= List.length history.plays then
        Nothing

    else
        Just { id = history.id, moves = max 0 moves }


{-| This many moves further, or back if it is negative.
-}
step : Int -> Maybe Browsing -> History -> Maybe Browsing
step by browsing history =
    show (Maybe.withDefault (List.length history.plays) (shownMoves browsing history) + by) history


{-| The position after this many moves, and the last of them.
-}
at : Int -> History -> { position : Chess.Rules.Position, lastMove : Maybe String }
at moves history =
    case List.head (List.drop (moves - 1) (List.take moves history.plays)) of
        Just play ->
            { position = play.after, lastMove = Just play.uci }

        Nothing ->
            { position = history.start, lastMove = Nothing }


{-| The moves, two to a row, each a button that shows the board after it, in a viewport no
higher than `height` with the button below it.
-}
view : { height : Int, browsing : Maybe Browsing } -> History -> Ui.Element UiId
view { height, browsing } history =
    let
        count =
            List.length history.plays

        shown =
            shownMoves browsing history

        current =
            Maybe.withDefault count shown

        names =
            Array.fromList (List.map .name history.plays)

        moveButton index x =
            case Array.get index names of
                Just name ->
                    [ ( Coord.xy x 0
                      , Ui.selectableButton
                            { id = UiId.Chess (Chess.Types.ShowMove (index + 1)), pad = Ui.padXY 4 1 }
                            (index + 1 == current)
                            (Ui.text name)
                      )
                    ]

                Nothing ->
                    []

        rowView row =
            ( Coord.xy 6 (margin + row * rowHeight)
            , Ui.inFront
                (( Coord.xy 0 2, Ui.colorText Color.dimTextColor (String.fromInt (row + 1) ++ ".") )
                    :: moveButton (2 * row - skipped history) 30
                    ++ moveButton (2 * row + 1 - skipped history) 112
                )
            )
    in
    if count == 0 then
        Ui.empty

    else
        Ui.column 6
            [ Ui.inFront
                (( Coord.xy Chess.Board.panelWidth (contentHeight history), Ui.empty )
                    :: List.map rowView (List.range 0 (rowCount history - 1))
                )
                |> Ui.viewport
                    { id = UiId.Chess Chess.Types.MovesViewport
                    , viewportHeight = Units.ui (viewportHeight height history)
                    }
            , case shown of
                Just _ ->
                    Ui.button
                        { id = UiId.Chess (Chess.Types.ShowMove count), pad = Ui.padXY 6 1 }
                        (Ui.text "Back to now")

                Nothing ->
                    Ui.empty
            ]


{-| Where the move shown is in the viewport's moves, and the viewport's height, for
Ui.scrollToShow. `height` is as in `view`.
-}
currentSpan : { height : Int, browsing : Maybe Browsing } -> History -> { top : Int, bottom : Int, height : Int }
currentSpan { height, browsing } history =
    let
        current =
            Maybe.withDefault (List.length history.plays) (shownMoves browsing history)

        row =
            max 0 (current + skipped history - 1) // 2
    in
    { top = row * rowHeight, bottom = (row + 1) * rowHeight + 2 * margin, height = viewportHeight height history }


{-| There is always room left for the button below, so the moves stay where they are when it
appears.
-}
viewportHeight : Int -> History -> Int
viewportHeight height history =
    clamp rowHeight (max rowHeight (height - rowHeight - 6)) (contentHeight history)


contentHeight : History -> Int
contentHeight history =
    rowCount history * rowHeight + 2 * margin


rowCount : History -> Int
rowCount history =
    (List.length history.plays + skipped history + 1) // 2


{-| A game set up with black to move starts in the second column.
-}
skipped : History -> Int
skipped history =
    case history.start.turn of
        Chess.Rules.White ->
            0

        Chess.Rules.Black ->
            1


{-| Above the first row and below the last.
-}
margin : Int
margin =
    4


{-| A button with a line of text, and the gap to the next.
-}
rowHeight : Int
rowHeight =
    30
