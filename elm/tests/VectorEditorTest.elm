module VectorEditorTest exposing (suite)

import Coord exposing (Coord)
import Expect
import Keyboard
import Test exposing (Test)
import TestEvent
import Time
import Ui
import UiId
import Units
import VectorEditor
import VectorEditor.Types


suite : Test
suite =
    Test.describe "VectorEditor"
        [ Test.test "Load shows the saved drawings, and opening one goes back to the canvas"
            (\_ ->
                let
                    changed =
                        VectorEditor.init
                            |> click VectorEditor.Types.SaveButton
                            |> click VectorEditor.Types.AddLayerButton

                    picking =
                        click VectorEditor.Types.LoadButton changed

                    opened =
                        click (VectorEditor.Types.SavedButton "Drawing 1") picking
                in
                Expect.equal
                    { layers = [ 2, 1 ], picking = [ False, True, False ], escaped = False }
                    { layers = List.map (\model -> List.length model.state.layers) [ picking, opened ]
                    , picking = List.map .picking [ changed, picking, opened ]
                    , escaped = (key Keyboard.Escape picking).picking
                    }
            )
        , Test.test "Delete leaves the drawing alone while the saved drawings are shown over it"
            (\_ ->
                let
                    model0 =
                        VectorEditor.init

                    state =
                        model0.state

                    selected =
                        { model0 | state = { state | selectedNodes = [ { pathIndex = 0, nodeIndex = 0 } ] } }

                    points model =
                        List.concatMap (\( _, layer ) -> List.concat layer.paths) model.state.layers |> List.length
                in
                Expect.equal
                    { onCanvas = 1, picking = 2 }
                    { onCanvas = points (key Keyboard.Delete selected)
                    , picking = selected |> click VectorEditor.Types.LoadButton |> key Keyboard.Delete |> points
                    }
            )
        , Test.test "onCanvas agrees with what the view has under the mouse"
            (\_ ->
                let
                    ui model =
                        VectorEditor.view
                            { lazyCache = Ui.noLazyCache, uiScale = scale }
                            window
                            Nothing
                            { listed = [], deletingUsed = False }
                            model

                    hovered model at =
                        List.filterMap
                            (\( id, { relativePositionToUi } ) ->
                                if id == UiId.VectorEditor VectorEditor.Types.Canvas then
                                    Just (Coord.minus relativePositionToUi at)

                                else
                                    Nothing
                            )
                            (Ui.hoverIdOnly Ui.init at (ui model))
                            |> List.head

                    -- Along a line through the canvas' top left corner, and one through its bottom right.
                    places =
                        List.map (\i -> Coord.xy (240 + i) (20 + i)) (List.range 0 40)
                            ++ List.map (\i -> Coord.xy (1870 + i) (970 + i)) (List.range 0 40)

                    picking =
                        click VectorEditor.Types.LoadButton VectorEditor.init
                in
                Expect.equal
                    (List.map (hovered VectorEditor.init) places ++ List.map (hovered picking) places)
                    (List.map (VectorEditor.onCanvas window VectorEditor.init) places
                        ++ List.map (VectorEditor.onCanvas window picking) places
                    )
            )
        , Test.test "the previews take few triangles, whatever the size of the tiles"
            (\_ ->
                List.map
                    (\size ->
                        VectorEditor.init
                            |> click (VectorEditor.Types.IconSizeButton size)
                            |> VectorEditor.view
                                { lazyCache = Ui.noLazyCache, uiScale = scale }
                                window
                                Nothing
                                { listed = [], deletingUsed = False }
                            |> Ui.view Ui.init (Time.millisToPosix 0) scale False Nothing (Coord.xy 1920 1080)
                            |> List.length
                            |> (\count -> count < 2500)
                    )
                    [ 16, 32, 64 ]
                    |> Expect.equal [ True, True, True ]
            )
        ]


window : Coord Units.UiPixels
window =
    Coord.xy 1900 1000


scale : Units.UiScale
scale =
    Units.scaleFor (Coord.x (Coord.xy 1920 1080))


click : VectorEditor.Types.UiId -> VectorEditor.Model -> VectorEditor.Model
click id model =
    VectorEditor.onClick (TestEvent.sized window) id model |> Tuple.first


key : Keyboard.Key -> VectorEditor.Model -> VectorEditor.Model
key pressed model =
    VectorEditor.onKey (TestEvent.sized window) { key = pressed, repeat = False } model |> Tuple.first
