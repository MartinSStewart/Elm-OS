module VectorEditorTest exposing (suite)

import Coord exposing (Coord)
import Expect
import Keyboard
import OneOrGreater
import Test exposing (Test)
import TestEvent
import Time
import Ui
import UiId
import Units
import VectorEditor
import VectorEditor.Shape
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
                            ++ List.map (\i -> Coord.xy (1626 + i) (970 + i)) (List.range 0 40)

                    picking =
                        click VectorEditor.Types.LoadButton VectorEditor.init
                in
                Expect.equal
                    (List.map (hovered VectorEditor.init) places ++ List.map (hovered picking) places)
                    (List.map (VectorEditor.onCanvas window VectorEditor.init) places
                        ++ List.map (VectorEditor.onCanvas window picking) places
                    )
            )
        , Test.test "a mirror is added down the middle, can be moved, turned off and removed, and undone"
            (\_ ->
                let
                    mirrored =
                        click VectorEditor.Types.AddMirrorButton VectorEditor.init

                    -- The mirror's point is in the middle of the canvas, as the drawing is.
                    dragged =
                        drag middle (Coord.plus (Coord.xy 20 0) middle) mirrored

                    off =
                        click (VectorEditor.Types.ModifierCheckbox first) dragged

                    removed =
                        click (VectorEditor.Types.RemoveModifierButton first) off
                in
                Expect.equal
                    [ [ "mirror 128 128 90" ]
                    , [ "mirror 178 128 90" ]
                    , [ "off" ]
                    , []
                    , [ "off" ]
                    ]
                    (List.map modifiers
                        [ mirrored, dragged, off, removed, click VectorEditor.Types.UndoButton removed ]
                    )
            )
        , Test.test "modifiers are applied in the order of the stack, which Up and Down change"
            (\_ ->
                let
                    both =
                        VectorEditor.init
                            |> click VectorEditor.Types.AddMirrorButton
                            |> click VectorEditor.Types.AddCopiesButton
                            |> click (VectorEditor.Types.MoreCopiesButton (VectorEditor.Types.ModifierIndex 1))

                    swapped =
                        click (VectorEditor.Types.MoveModifierUpButton (VectorEditor.Types.ModifierIndex 1)) both
                in
                Expect.equal
                    ( [ "mirror 128 128 90", "copy 2" ], [ "copy 2", "mirror 128 128 90" ] )
                    ( modifiers both, modifiers swapped )
            )
        , Test.test "one drag of a slider is one change to undo"
            (\_ ->
                let
                    slid =
                        VectorEditor.init
                            |> slide (VectorEditor.Types.ColorSlider 0) 0.5
                            |> slide (VectorEditor.Types.ColorSlider 0) 0.25
                            |> VectorEditor.mouseUp window { ctrl = False, shift = False }
                in
                Expect.equal
                    ( 1, 0 )
                    ( List.length slid.undoable
                    , List.length (click VectorEditor.Types.UndoButton slid).undoable
                    )
            )
        , Test.test "the angle of a mirror sticks at every 45 degrees"
            (\_ ->
                let
                    mirrored =
                        click VectorEditor.Types.AddMirrorButton VectorEditor.init
                in
                Expect.equal
                    [ [ "mirror 128 128 45" ], [ "mirror 128 128 36" ] ]
                    [ modifiers (slide (VectorEditor.Types.MirrorAngleSlider first) 0.13 mirrored)
                    , modifiers (slide (VectorEditor.Types.MirrorAngleSlider first) 0.1 mirrored)
                    ]
            )
        , Test.test "a point put near a mirror line goes onto it"
            (\_ ->
                let
                    added =
                        VectorEditor.init
                            |> click VectorEditor.Types.AddMirrorButton
                            -- Below the drawing and 2 pixels off the line.
                            |> drag (Coord.plus (Coord.xy 2 100) middle) (Coord.plus (Coord.xy 2 100) middle)

                    onLine =
                        List.concatMap (\( _, layer ) -> List.concat layer.paths) added.state.layers
                            |> List.filter (\node -> node.position.y > 200)
                            |> List.map (\node -> round node.position.x)
                in
                Expect.equal [ 128 ] onLine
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


first : VectorEditor.Types.ModifierIndex
first =
    VectorEditor.Types.ModifierIndex 0


{-| The middle of the canvas, which has the drawing's (128, 128).
-}
middle : Coord Units.UiPixels
middle =
    let
        -- The canvas is what's left under the title, whose height the font decides.
        height =
            List.range 0 999
                |> List.filterMap
                    (\y -> VectorEditor.onCanvas window VectorEditor.init (Coord.xy 819 y))
                |> List.length
    in
    Coord.xy 819 (height // 2)


{-| Presses the left button at a place of the canvas, moves to another and lets go.
-}
drag : Coord Units.UiPixels -> Coord Units.UiPixels -> VectorEditor.Model -> VectorEditor.Model
drag from to model =
    let
        keys =
            { ctrl = False, shift = False }
    in
    VectorEditor.mouseDown window keys from model
        |> VectorEditor.mouseMoved window keys { over = Just to, by = Coord.minus from to }
        |> VectorEditor.mouseUp window keys


slide : VectorEditor.Types.UiId -> Float -> VectorEditor.Model -> VectorEditor.Model
slide id level model =
    VectorEditor.onSlide (TestEvent.sized window) id level model |> Tuple.first


{-| The current layer's modifiers, in words.
-}
modifiers : VectorEditor.Model -> List String
modifiers model =
    model.state.layers
        |> List.filter (\( id, _ ) -> id == model.state.currentLayer)
        |> List.concatMap (\( _, layer ) -> layer.modifiers)
        |> List.map
            (\modifier ->
                if modifier.enabled then
                    case modifier.kind of
                        VectorEditor.Shape.Mirror line ->
                            String.join " "
                                [ "mirror"
                                , String.fromInt (round line.point.x)
                                , String.fromInt (round line.point.y)
                                , String.fromInt line.degrees
                                ]

                        VectorEditor.Shape.Copy copy ->
                            "copy " ++ String.fromInt (OneOrGreater.toInt copy.copies)

                else
                    "off"
            )


key : Keyboard.Key -> VectorEditor.Model -> VectorEditor.Model
key pressed model =
    VectorEditor.onKey (TestEvent.sized window) { key = pressed, repeat = False } model |> Tuple.first
