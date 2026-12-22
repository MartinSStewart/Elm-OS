module AsciiCollabTest exposing (suite)

{-| ascii-collab's messages in Lamdera's bytes (WireCodecs, as tools/wire writes it),
and its grid's rules.
-}

import Array
import AsciiCollab
import AsciiCollab.Grid
import AsciiCollab.LocalGrid
import AsciiCollab.Types
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Coord
import Dict
import Expect
import SeqSet
import Test exposing (Test)
import TestEvent
import Wire
import WireCodecs


bytesToList : Bytes -> List Int
bytesToList bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, acc ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse acc))

                else
                    Bytes.Decode.map (\b -> Bytes.Decode.Loop ( left - 1, b :: acc )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []


listToBytes : List Int -> Bytes
listToBytes list =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 list))


toBackend : AsciiCollab.Types.ToBackend -> List Int
toBackend message =
    Wire.toBytes (WireCodecs.encodeToBackend message) |> bytesToList


bounds : ( Int, Int ) -> ( Int, Int ) -> AsciiCollab.Types.Bounds unit
bounds ( minX, minY ) ( maxX, maxY ) =
    AsciiCollab.Types.Bounds { min = Coord.xy minX minY, max = Coord.xy maxX maxY }


loadingData : AsciiCollab.Types.LoadingData_
loadingData =
    { user = AsciiCollab.Types.UserId 7
    , grid = AsciiCollab.Types.Grid Dict.empty
    , hiddenUsers = SeqSet.empty
    , adminHiddenUsers = SeqSet.empty
    , undoHistory = []
    , redoHistory = []
    , undoCurrent = Dict.empty
    , viewBounds = bounds ( -1, -1 ) ( 1, 1 )
    }


{-| What a cell shows, as text.
-}
cellText : AsciiCollab.LocalGrid.LocalModel -> ( Int, Int ) -> String
cellText local key =
    let
        (AsciiCollab.Types.Grid cells) =
            (AsciiCollab.LocalGrid.localGrid local).grid
    in
    case Dict.get key cells of
        Just cell ->
            AsciiCollab.Grid.flatten SeqSet.empty cell |> Array.toList |> List.map (\( _, ascii ) -> AsciiCollab.Grid.toChar ascii) |> String.fromList |> String.trimRight

        Nothing ->
            ""


typed : Char -> Int -> AsciiCollab.Types.LocalChange
typed char localPosition =
    AsciiCollab.Types.LocalGridChange
        { cellPosition = Coord.xy 0 0
        , localPosition = localPosition
        , change = AsciiCollab.Grid.singleton (AsciiCollab.Grid.fromChar char |> Maybe.withDefault AsciiCollab.Grid.space)
        }


suite : Test
suite =
    Test.describe "ascii-collab"
        [ Test.test "ConnectToBackend is the bytes ascii-collab.app answered (tag 1, Bounds' fields max then min, Quantities tagged 0)"
            (\_ ->
                toBackend (AsciiCollab.Types.ConnectToBackend (bounds ( 0, 0 ) ( 3, 3 )) Nothing)
                    |> Expect.equal [ 1, 0, 0, 6, 0, 6, 0, 0, 0, 0, 0 ]
            )
        , Test.test "GridChange: tag 3, then a Nonempty of LocalGridChange (tag 1 of LocalChange), fields cellPosition, change, localPosition"
            (\_ ->
                toBackend
                    (AsciiCollab.Types.GridChange
                        (AsciiCollab.Types.Nonempty
                            (AsciiCollab.Types.LocalGridChange { cellPosition = Coord.xy -1 2, localPosition = 17, change = AsciiCollab.Types.Nonempty (AsciiCollab.Types.Ascii 36) [] })
                            [ AsciiCollab.Types.LocalAddUndo ]
                        )
                    )
                    |> Expect.equal [ 3, 0, 1, 0, 1, 0, 4, 0, 0, 72, 0, 34, 2, 0 ]
            )
        , Test.test "a ToFrontend reads"
            (\_ ->
                -- ChangeBroadcast (tag 2): one ServerChange (tag 2 of Change) ServerToggleUserVisibilityForAll (tag 1) (UserId 5)
                Wire.fromBytes WireCodecs.decodeToFrontend (listToBytes [ 2, 0, 2, 1, 0, 10, 0 ])
                    |> Expect.equal (Just (AsciiCollab.Types.ChangeBroadcast (AsciiCollab.Types.Nonempty (AsciiCollab.Types.ServerChange (AsciiCollab.Types.ServerToggleUserVisibilityForAll (AsciiCollab.Types.UserId 5))) [])))
            )
        , Test.test "characters left of and above 0 are in cell -1"
            (\_ ->
                [ Coord.xy -1 -1, Coord.xy -16 0, Coord.xy -17 15, Coord.xy 16 33 ]
                    |> List.map (\coord -> AsciiCollab.Grid.asciiToCellAndLocalCoord coord |> Tuple.mapFirst Coord.toTuple)
                    |> Expect.equal [ ( ( -1, -1 ), 255 ), ( ( -1, 0 ), 0 ), ( ( -2, 0 ), 255 ), ( ( 1, 2 ), 16 ) ]
            )
        , Test.test "the grid's characters are Elm OS's pixel font's"
            (\_ -> List.map (\char -> AsciiCollab.Grid.fromChar char |> Maybe.map AsciiCollab.Grid.toChar) [ 'a', '║', '█', ' ', '€' ] |> Expect.equal [ Just 'a', Just '║', Just '█', Just ' ', Nothing ])
        , Test.test "typing shows at once, and the server sending it back doesn't apply it twice"
            (\_ ->
                let
                    local =
                        AsciiCollab.LocalGrid.init loadingData |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange (typed 'h' 0)) |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange (typed 'i' 1))

                    confirmed =
                        AsciiCollab.LocalGrid.fromBackend (AsciiCollab.Types.Nonempty (AsciiCollab.Types.LocalChange (typed 'h' 0)) []) local
                in
                ( cellText local ( 0, 0 ), cellText confirmed ( 0, 0 ), List.length confirmed.localMsgs )
                    |> Expect.equal ( "hi", "hi", 1 )
            )
        , Test.test "undo takes back the changes since the last undo point, and redo puts them back"
            (\_ ->
                let
                    local =
                        AsciiCollab.LocalGrid.init loadingData
                            |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange (typed 'a' 0))
                            |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalAddUndo)
                            |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange (typed 'b' 1))

                    undone =
                        AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalUndo) local
                in
                ( cellText local ( 0, 0 ), cellText undone ( 0, 0 ), cellText (AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalRedo) undone) ( 0, 0 ) )
                    |> Expect.equal ( "ab", "a", "ab" )
            )
        , Test.test "Start goes back to where the app starts, after scrolling away"
            (\_ ->
                AsciiCollab.wheel (Coord.xy 1000 800) True -4 AsciiCollab.init
                    |> Tuple.first
                    |> AsciiCollab.onClick TestEvent.event AsciiCollab.Types.StartButton
                    |> Tuple.first
                    |> Expect.equal AsciiCollab.init
            )
        , Test.test "someone else's change shows"
            (\_ ->
                AsciiCollab.LocalGrid.init loadingData
                    |> AsciiCollab.LocalGrid.fromBackend
                        (AsciiCollab.Types.Nonempty
                            (AsciiCollab.Types.ServerChange
                                (AsciiCollab.Types.ServerGridChange
                                    { cellPosition = Coord.xy 0 0, localPosition = 2, change = AsciiCollab.Types.Nonempty (AsciiCollab.Types.Ascii (AsciiCollab.Grid.fromChar 'x' |> Maybe.map (\(AsciiCollab.Types.Ascii i) -> i) |> Maybe.withDefault 0)) [], userId = AsciiCollab.Types.UserId 3 }
                                )
                            )
                            []
                        )
                    |> (\local -> cellText local ( 0, 0 ))
                    |> Expect.equal "  x"
            )
        ]
