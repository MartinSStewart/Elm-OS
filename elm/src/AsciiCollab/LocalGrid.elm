module AsciiCollab.LocalGrid exposing
    ( LocalGrid
    , LocalModel
    , fromBackend
    , init
    , localGrid
    , update
    )

{-| ascii-collab's LocalModel and LocalGrid: the grid as the server last said it was,
and the changes made here that the server hasn't sent back yet, applied on top. When
the server sends a change back it is dropped from the local ones, so each counts once.
-}

import AsciiCollab.Grid
import AsciiCollab.Types
import Coord exposing (Coord)
import Dict exposing (Dict)
import SeqSet exposing (SeqSet)


type alias LocalGrid =
    { grid : AsciiCollab.Types.Grid
    , undoHistory : List (Dict ( Int, Int ) Int)
    , redoHistory : List (Dict ( Int, Int ) Int)
    , user : AsciiCollab.Types.UserId
    , hiddenUsers : SeqSet AsciiCollab.Types.UserId
    , adminHiddenUsers : SeqSet AsciiCollab.Types.UserId
    , viewBounds : AsciiCollab.Types.Bounds AsciiCollab.Types.CellUnit
    , undoCurrent : Dict ( Int, Int ) Int
    }


{-| `model` is the server's grid; `localModel` is that with `localMsgs` applied.
-}
type alias LocalModel =
    { localMsgs : List AsciiCollab.Types.Change
    , localModel : LocalGrid
    , model : LocalGrid
    }


init : AsciiCollab.Types.LoadingData_ -> LocalModel
init data =
    let
        grid =
            { grid = data.grid
            , undoHistory = data.undoHistory
            , redoHistory = data.redoHistory
            , user = data.user
            , hiddenUsers = data.hiddenUsers
            , adminHiddenUsers = data.adminHiddenUsers
            , viewBounds = data.viewBounds
            , undoCurrent = data.undoCurrent
            }
    in
    { localMsgs = [], localModel = grid, model = grid }


localGrid : LocalModel -> LocalGrid
localGrid model =
    model.localModel


{-| A change made here.
-}
update : AsciiCollab.Types.Change -> LocalModel -> LocalModel
update change model =
    { model
        | localMsgs = model.localMsgs ++ [ change ]
        , localModel = updateGrid change model.localModel
    }


{-| Changes from the server, which may include ones made here coming back.
-}
fromBackend : AsciiCollab.Types.Nonempty AsciiCollab.Types.Change -> LocalModel -> LocalModel
fromBackend (AsciiCollab.Types.Nonempty first rest) model =
    let
        changes =
            first :: rest

        newModel =
            List.foldl updateGrid model.model changes

        newLocalMsgs =
            List.foldl
                (\serverMsg localMsgs ->
                    List.foldl
                        (\localMsg ( newList, isDone ) ->
                            if isDone then
                                ( localMsg :: newList, True )

                            else if msgEqual localMsg serverMsg then
                                ( newList, True )

                            else
                                ( localMsg :: newList, False )
                        )
                        ( [], False )
                        localMsgs
                        |> Tuple.first
                        |> List.reverse
                )
                model.localMsgs
                changes
    in
    { localMsgs = newLocalMsgs
    , localModel = List.foldl updateGrid newModel newLocalMsgs
    , model = newModel
    }


msgEqual : AsciiCollab.Types.Change -> AsciiCollab.Types.Change -> Bool
msgEqual localMsg serverMsg =
    case localMsg of
        AsciiCollab.Types.ClientChange (AsciiCollab.Types.ViewBoundsChange localBounds _) ->
            case serverMsg of
                AsciiCollab.Types.ClientChange (AsciiCollab.Types.ViewBoundsChange serverBounds _) ->
                    localBounds == serverBounds

                AsciiCollab.Types.LocalChange _ ->
                    False

                AsciiCollab.Types.ServerChange _ ->
                    False

        AsciiCollab.Types.LocalChange _ ->
            localMsg == serverMsg

        AsciiCollab.Types.ServerChange _ ->
            localMsg == serverMsg


incrementUndoCurrent : { a | cellPosition : Coord units } -> Dict ( Int, Int ) Int -> Dict ( Int, Int ) Int
incrementUndoCurrent gridChange undoCurrent =
    Dict.update
        (Coord.toTuple gridChange.cellPosition)
        (\count -> Just (Maybe.withDefault 0 count + 1))
        undoCurrent


toggleSet : a -> SeqSet a -> SeqSet a
toggleSet value set =
    if SeqSet.member value set then
        SeqSet.remove value set

    else
        SeqSet.insert value set


updateGrid : AsciiCollab.Types.Change -> LocalGrid -> LocalGrid
updateGrid msg model =
    case msg of
        AsciiCollab.Types.LocalChange (AsciiCollab.Types.LocalGridChange gridChange) ->
            { model
                | redoHistory = []
                , grid =
                    if AsciiCollab.Grid.boundsContains gridChange.cellPosition model.viewBounds then
                        AsciiCollab.Grid.addChange
                            { cellPosition = gridChange.cellPosition
                            , localPosition = gridChange.localPosition
                            , change = gridChange.change
                            , userId = model.user
                            }
                            model.grid

                    else
                        model.grid
                , undoCurrent = incrementUndoCurrent gridChange model.undoCurrent
            }

        AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalRedo ->
            case model.redoHistory of
                head :: rest ->
                    { model
                        | undoHistory = model.undoCurrent :: model.undoHistory
                        , redoHistory = rest
                        , undoCurrent = head
                        , grid = AsciiCollab.Grid.moveUndoPoint model.user head model.grid
                    }

                [] ->
                    model

        AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalUndo ->
            case model.undoHistory of
                head :: rest ->
                    { model
                        | undoHistory = rest
                        , redoHistory = model.undoCurrent :: model.redoHistory
                        , undoCurrent = head
                        , grid =
                            AsciiCollab.Grid.moveUndoPoint
                                model.user
                                (Dict.map (\_ a -> -a) model.undoCurrent)
                                model.grid
                    }

                [] ->
                    model

        AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalAddUndo ->
            { model
                | redoHistory = []
                , undoHistory = model.undoCurrent :: model.undoHistory
                , undoCurrent = Dict.empty
            }

        AsciiCollab.Types.LocalChange (AsciiCollab.Types.LocalHideUser userId _) ->
            { model
                | hiddenUsers =
                    if userId == model.user then
                        model.hiddenUsers

                    else
                        SeqSet.insert userId model.hiddenUsers
            }

        AsciiCollab.Types.LocalChange (AsciiCollab.Types.LocalUnhideUser userId) ->
            { model
                | hiddenUsers =
                    if userId == model.user then
                        model.hiddenUsers

                    else
                        SeqSet.remove userId model.hiddenUsers
            }

        AsciiCollab.Types.LocalChange (AsciiCollab.Types.LocalToggleUserVisibilityForAll userId) ->
            { model | adminHiddenUsers = toggleSet userId model.adminHiddenUsers }

        AsciiCollab.Types.ServerChange (AsciiCollab.Types.ServerGridChange gridChange) ->
            if AsciiCollab.Grid.boundsContains gridChange.cellPosition model.viewBounds then
                { model | grid = AsciiCollab.Grid.addChange gridChange model.grid }

            else
                model

        AsciiCollab.Types.ServerChange (AsciiCollab.Types.ServerUndoPoint undoPoint) ->
            { model | grid = AsciiCollab.Grid.moveUndoPoint undoPoint.userId undoPoint.undoPoints model.grid }

        AsciiCollab.Types.ServerChange (AsciiCollab.Types.ServerToggleUserVisibilityForAll userId) ->
            { model | adminHiddenUsers = toggleSet userId model.adminHiddenUsers }

        AsciiCollab.Types.ClientChange (AsciiCollab.Types.ViewBoundsChange bounds newCells) ->
            let
                (AsciiCollab.Types.Grid cells) =
                    model.grid
            in
            { model
                | grid =
                    cells
                        |> Dict.filter
                            (\coord _ ->
                                AsciiCollab.Grid.boundsContains
                                    (Coord.xy (Tuple.first coord) (Tuple.second coord))
                                    bounds
                            )
                        |> Dict.union (List.map (Tuple.mapFirst Coord.toTuple) newCells |> Dict.fromList)
                        |> AsciiCollab.Types.Grid
                , viewBounds = bounds
            }
