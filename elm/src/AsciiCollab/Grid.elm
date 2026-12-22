module AsciiCollab.Grid exposing
    ( addChange
    , asciiToCellAndLocalCoord
    , boundsContains
    , boundsContainsBounds
    , cellSize
    , flatten
    , fromChar
    , moveUndoPoint
    , singleton
    , space
    , toChar
    )

{-| ascii-collab's grid (its Grid.elm, GridCell.elm and Bounds.elm), the parts the Elm OS
app uses: the same rules for who wrote what and for undo, so the grid looks like it
does on ascii-collab.app.
-}

import Array exposing (Array)
import AsciiCollab.Types
import Coord exposing (Coord)
import Dict exposing (Dict)
import Quantity
import SeqSet exposing (SeqSet)
import Sprite


{-| A cell is this many characters across and down.
-}
cellSize : Int
cellSize =
    16


singleton : a -> AsciiCollab.Types.Nonempty a
singleton a =
    AsciiCollab.Types.Nonempty a []


fromChar : Char -> Maybe AsciiCollab.Types.Ascii
fromChar char =
    Sprite.asciiIndex char |> Maybe.map AsciiCollab.Types.Ascii


toChar : AsciiCollab.Types.Ascii -> Char
toChar (AsciiCollab.Types.Ascii index) =
    Sprite.asciiChar index


space : AsciiCollab.Types.Ascii
space =
    fromChar ' ' |> Maybe.withDefault (AsciiCollab.Types.Ascii 0)


{-| The cell a character is in, and its place in the cell (left to right, then down).
-}
asciiToCellAndLocalCoord : Coord AsciiCollab.Types.AsciiUnit -> ( Coord AsciiCollab.Types.CellUnit, Int )
asciiToCellAndLocalCoord ( Quantity.Quantity x, Quantity.Quantity y ) =
    ( ( Quantity.Quantity (floorDiv x), Quantity.Quantity (floorDiv y) )
    , modBy cellSize x + modBy cellSize y * cellSize
    )


floorDiv : Int -> Int
floorDiv n =
    (n - modBy cellSize n) // cellSize


boundsContains : Coord unit -> AsciiCollab.Types.Bounds unit -> Bool
boundsContains ( Quantity.Quantity x, Quantity.Quantity y ) (AsciiCollab.Types.Bounds bounds) =
    let
        ( Quantity.Quantity minX, Quantity.Quantity minY ) =
            bounds.min

        ( Quantity.Quantity maxX, Quantity.Quantity maxY ) =
            bounds.max
    in
    minX <= x && x <= maxX && minY <= y && y <= maxY


{-| Whether the first bounds are all inside the second.
-}
boundsContainsBounds : AsciiCollab.Types.Bounds unit -> AsciiCollab.Types.Bounds unit -> Bool
boundsContainsBounds (AsciiCollab.Types.Bounds inner) outer =
    boundsContains inner.min outer && boundsContains inner.max outer


addChange : AsciiCollab.Types.GridChangeData -> AsciiCollab.Types.Grid -> AsciiCollab.Types.Grid
addChange change (AsciiCollab.Types.Grid grid) =
    let
        key =
            Coord.toTuple change.cellPosition

        cell =
            Dict.get key grid |> Maybe.withDefault (AsciiCollab.Types.Cell { history = [], undoPoint = Dict.empty })
    in
    AsciiCollab.Types.Grid (Dict.insert key (addLine change.userId change.localPosition change.change cell) grid)


{-| A user's change to a cell. Their changes that were undone go, since this one can't
be redone past them.
-}
addLine : AsciiCollab.Types.UserId -> Int -> AsciiCollab.Types.Nonempty AsciiCollab.Types.Ascii -> AsciiCollab.Types.Cell -> AsciiCollab.Types.Cell
addLine ((AsciiCollab.Types.UserId rawUserId) as userId) position line (AsciiCollab.Types.Cell cell) =
    let
        userUndoPoint =
            Dict.get rawUserId cell.undoPoint |> Maybe.withDefault 0
    in
    AsciiCollab.Types.Cell
        { history =
            List.foldr
                (\change ( newHistory, counter ) ->
                    if change.userId == userId then
                        if counter > 0 then
                            ( change :: newHistory, counter - 1 )

                        else
                            ( newHistory, counter )

                    else
                        ( change :: newHistory, counter )
                )
                ( [], userUndoPoint )
                cell.history
                |> Tuple.first
                |> (::) { userId = userId, position = position, line = line }
        , undoPoint = Dict.insert rawUserId (userUndoPoint + 1) cell.undoPoint
        }


moveUndoPoint : AsciiCollab.Types.UserId -> Dict ( Int, Int ) Int -> AsciiCollab.Types.Grid -> AsciiCollab.Types.Grid
moveUndoPoint (AsciiCollab.Types.UserId rawUserId) undoPoint (AsciiCollab.Types.Grid grid) =
    Dict.foldl
        (\coord moveAmount newGrid ->
            Dict.update
                coord
                (Maybe.map
                    (\(AsciiCollab.Types.Cell cell) ->
                        AsciiCollab.Types.Cell { cell | undoPoint = Dict.update rawUserId (Maybe.map ((+) moveAmount)) cell.undoPoint }
                    )
                )
                newGrid
        )
        grid
        undoPoint
        |> AsciiCollab.Types.Grid


{-| What a cell shows: each of its characters, and who wrote it (Nothing for a blank
never written). Changes by `hidden` users are left out.
-}
flatten : SeqSet AsciiCollab.Types.UserId -> AsciiCollab.Types.Cell -> Array ( Maybe AsciiCollab.Types.UserId, AsciiCollab.Types.Ascii )
flatten hidden (AsciiCollab.Types.Cell cell) =
    List.foldr
        (\{ userId, position, line } state ->
            if SeqSet.member userId hidden then
                state

            else
                let
                    (AsciiCollab.Types.UserId rawUserId) =
                        userId
                in
                case Dict.get rawUserId state.undoPoint of
                    Just stepsLeft ->
                        if stepsLeft > 0 then
                            { array =
                                nonemptyToList line
                                    |> List.foldl
                                        (\ascii ( position_, array ) ->
                                            ( position_ + 1, Array.set position_ ( Just userId, ascii ) array )
                                        )
                                        ( position, state.array )
                                    |> Tuple.second
                            , undoPoint = Dict.insert rawUserId (stepsLeft - 1) state.undoPoint
                            }

                        else
                            state

                    Nothing ->
                        state
        )
        { array = Array.repeat (cellSize * cellSize) ( Nothing, space ), undoPoint = cell.undoPoint }
        cell.history
        |> .array


nonemptyToList : AsciiCollab.Types.Nonempty a -> List a
nonemptyToList (AsciiCollab.Types.Nonempty head rest) =
    head :: rest
