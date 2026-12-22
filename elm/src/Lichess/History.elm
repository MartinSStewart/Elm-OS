module Lichess.History exposing (Browsing, History, Play, at, plays, show, shownMoves, step, view)

{-| The moves of a game, listed beside the board, and going back through them to see how the
board was. The game itself goes on meanwhile.
-}

import Array
import Color
import Coord
import Lichess.Chess
import Lichess.Types
import Ui
import UiId exposing (UiId)


{-| A move that was played, in the usual notation (Nf3) and in UCI (g1f3), and the position
after it.
-}
type alias Play =
    { name : String, uci : String, after : Lichess.Chess.Position }


{-| `plays` has the first move first.
-}
type alias History =
    { id : String, start : Lichess.Chess.Position, plays : List Play }


{-| The board is shown as it was after this many moves of the game with this id.
-}
type alias Browsing =
    { id : String, moves : Int }


{-| The moves (UCI) of a game from a position.
-}
plays : Lichess.Chess.Position -> List String -> List Play
plays position moves =
    case moves of
        [] ->
            []

        uci :: rest ->
            let
                after =
                    Lichess.Chess.applyUci uci position
            in
            { name = Lichess.Chess.moveName uci position, uci = uci, after = after } :: plays after rest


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
at : Int -> History -> { position : Lichess.Chess.Position, lastMove : Maybe String }
at moves history =
    case List.head (List.drop (moves - 1) (List.take moves history.plays)) of
        Just play ->
            { position = play.after, lastMove = Just play.uci }

        Nothing ->
            { position = history.start, lastMove = Nothing }


{-| The moves, two to a row, each a button that shows the board after it. Of a long game, the
rows around the move shown that fit in `height`.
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

        -- A game set up with black to move starts in the second column.
        skipped =
            case history.start.turn of
                Lichess.Chess.White ->
                    0

                Lichess.Chess.Black ->
                    1

        names =
            Array.fromList (List.map .name history.plays)

        rowCount =
            (count + skipped + 1) // 2

        currentRow =
            max 0 (current + skipped - 1) // 2

        -- One is left for the button below the list.
        fitting =
            max 1 (height // rowHeight - 1)

        first =
            clamp 0 (max 0 (rowCount - fitting)) (currentRow - fitting // 2)

        moveButton index x =
            case Array.get index names of
                Just name ->
                    [ ( Coord.xy x 0
                      , Ui.selectableButton
                            { id = UiId.Lichess (Lichess.Types.ShowMove (index + 1)), pad = Ui.padXY 6 1 }
                            (index + 1 == current)
                            (Ui.text name)
                      )
                    ]

                Nothing ->
                    []

        rowView row =
            Ui.inFront
                (( Coord.xy 0 2, Ui.colorText Color.dimTextColor (String.fromInt (row + 1) ++ ".") )
                    :: moveButton (2 * row - skipped) 38
                    ++ moveButton (2 * row + 1 - skipped) 140
                )
    in
    if count == 0 then
        Ui.empty

    else
        Ui.column 2
            (List.map rowView (List.range first (min rowCount (first + fitting) - 1))
                ++ [ case shown of
                        Just _ ->
                            Ui.button
                                { id = UiId.Lichess (Lichess.Types.ShowMove count), pad = Ui.padXY 6 1 }
                                (Ui.text "Back to now")

                        Nothing ->
                            Ui.empty
                   ]
            )


{-| A button with a line of text, and the gap to the next.
-}
rowHeight : Int
rowHeight =
    30
