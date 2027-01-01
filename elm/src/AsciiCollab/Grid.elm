module AsciiCollab.Grid exposing
    ( addChange
    , asciiToCellAndLocalCoord
    , authorAt
    , boundsContains
    , boundsContainsBounds
    , cellSize
    , cellsIn
    , flatten
    , fromChar
    , hasChangesBy
    , moveUndoPoint
    , space
    , textIn
    , textToChanges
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
import Quantity exposing (Quantity(..))
import SeqSet exposing (SeqSet)
import Sprite


{-| A cell is this many characters across and down.
-}
cellSize : Int
cellSize =
    16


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
asciiToCellAndLocalCoord ( Quantity x, Quantity y ) =
    ( ( Quantity (floorDiv x), Quantity (floorDiv y) )
    , modBy cellSize x + modBy cellSize y * cellSize
    )


floorDiv : Int -> Int
floorDiv n =
    (n - modBy cellSize n) // cellSize


boundsContains : Coord unit -> AsciiCollab.Types.Bounds unit -> Bool
boundsContains ( Quantity x, Quantity y ) (AsciiCollab.Types.Bounds bounds) =
    let
        ( Quantity minX, Quantity minY ) =
            bounds.min

        ( Quantity maxX, Quantity maxY ) =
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
addLine :
    AsciiCollab.Types.UserId
    -> Int
    -> AsciiCollab.Types.Nonempty AsciiCollab.Types.Ascii
    -> AsciiCollab.Types.Cell
    -> AsciiCollab.Types.Cell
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
                        AsciiCollab.Types.Cell
                            { cell | undoPoint = Dict.update rawUserId (Maybe.map ((+) moveAmount)) cell.undoPoint }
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
flatten :
    SeqSet AsciiCollab.Types.UserId
    -> AsciiCollab.Types.Cell
    -> Array ( Maybe AsciiCollab.Types.UserId, AsciiCollab.Types.Ascii )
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


hasChangesBy : AsciiCollab.Types.UserId -> AsciiCollab.Types.Cell -> Bool
hasChangesBy (AsciiCollab.Types.UserId rawUserId) (AsciiCollab.Types.Cell cell) =
    Dict.member rawUserId cell.undoPoint


{-| The cells inside the bounds that have been written in.
-}
cellsIn :
    AsciiCollab.Types.Bounds AsciiCollab.Types.CellUnit
    -> AsciiCollab.Types.Grid
    -> List ( ( Int, Int ), AsciiCollab.Types.Cell )
cellsIn bounds (AsciiCollab.Types.Grid grid) =
    Dict.toList grid
        |> List.filter (\( ( x, y ), _ ) -> boundsContains (Coord.xy x y) bounds)


{-| Who wrote the character there, if anyone did.
-}
authorAt :
    Coord AsciiCollab.Types.AsciiUnit
    -> SeqSet AsciiCollab.Types.UserId
    -> AsciiCollab.Types.Grid
    -> Maybe AsciiCollab.Types.UserId
authorAt position hidden (AsciiCollab.Types.Grid grid) =
    let
        ( cellPosition, localPosition ) =
            asciiToCellAndLocalCoord position
    in
    Dict.get (Coord.toTuple cellPosition) grid
        |> Maybe.andThen (\cell -> Array.get localPosition (flatten hidden cell))
        |> Maybe.andThen Tuple.first


{-| The characters inside the bounds, a line for each row.
-}
textIn :
    AsciiCollab.Types.Bounds AsciiCollab.Types.AsciiUnit
    -> SeqSet AsciiCollab.Types.UserId
    -> AsciiCollab.Types.Grid
    -> String
textIn (AsciiCollab.Types.Bounds bounds) hidden grid =
    let
        cells : Dict ( Int, Int ) (Array ( Maybe AsciiCollab.Types.UserId, AsciiCollab.Types.Ascii ))
        cells =
            cellsIn
                (AsciiCollab.Types.Bounds
                    { min = asciiToCellAndLocalCoord bounds.min |> Tuple.first
                    , max = asciiToCellAndLocalCoord bounds.max |> Tuple.first
                    }
                )
                grid
                |> List.map (Tuple.mapSecond (flatten hidden))
                |> Dict.fromList

        charAt : Int -> Int -> Char
        charAt y x =
            let
                ( cellPosition, localPosition ) =
                    asciiToCellAndLocalCoord (Coord.xy x y)
            in
            Dict.get (Coord.toTuple cellPosition) cells
                |> Maybe.andThen (Array.get localPosition)
                |> Maybe.map (\( _, ascii ) -> toChar ascii)
                |> Maybe.withDefault ' '
    in
    List.range (Coord.yRaw bounds.min) (Coord.yRaw bounds.max)
        |> List.map
            (\y -> List.range (Coord.xRaw bounds.min) (Coord.xRaw bounds.max) |> List.map (charAt y) |> String.fromList)
        |> String.join "\n"


{-| The changes that write these lines of text, the first starting at `position` and the
others under it: one for each cell a line goes through. A character the font doesn't have
is written as a space.
-}
textToChanges : Coord AsciiCollab.Types.AsciiUnit -> List String -> List AsciiCollab.Types.LocalGridChangeData
textToChanges position lines =
    List.indexedMap
        (\row line ->
            String.toList line
                |> List.map (\char -> fromChar char |> Maybe.withDefault space)
                |> lineToChanges (Coord.plus (Coord.xy 0 row) position)
        )
        lines
        |> List.concat


lineToChanges :
    Coord AsciiCollab.Types.AsciiUnit
    -> List AsciiCollab.Types.Ascii
    -> List AsciiCollab.Types.LocalGridChangeData
lineToChanges position line =
    let
        ( cellPosition, localPosition ) =
            asciiToCellAndLocalCoord position

        -- How much of the line fits in this cell.
        room : Int
        room =
            max 1 (cellSize - modBy cellSize localPosition)
    in
    case List.take room line of
        first :: rest ->
            { cellPosition = cellPosition
            , localPosition = localPosition
            , change = AsciiCollab.Types.Nonempty first rest
            }
                :: lineToChanges (Coord.plus (Coord.xy room 0) position) (List.drop room line)

        [] ->
            []
