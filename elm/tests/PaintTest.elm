module PaintTest exposing (suite)

import Array
import Bitwise
import Bytes
import Color exposing (Color)
import Coord exposing (Coord)
import Dict
import Expect
import Keyboard
import OneOrGreater
import Paint
import Paint.Types
import Sprites
import Test exposing (Test)
import TestEvent
import TextInput
import Ui
import UiId
import Units
import Wire


suite : Test
suite =
    Test.describe "Paint fill"
        [ Test.test "shift click draws a line from where the pen last was, as one thing to undo"
            (\_ ->
                let
                    black model x =
                        Paint.pixelAt ( x, 100 ) model == Just (Color.toInt Color.black)

                    start =
                        Paint.init

                    atOrigin =
                        { start | zoom = 1, offset = ( 0, 0 ) }

                    drawn =
                        atOrigin
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> Paint.strokeBy (Coord.xy 20 0)
                            |> Paint.endStroke
                            |> Paint.lineTo (Coord.xy 300 100)
                            |> Paint.endStroke

                    first =
                        atOrigin
                            |> Paint.lineTo (Coord.xy 300 100)
                            |> Paint.endStroke
                in
                Expect.equal
                    { line = ( True, True, True ), undone = ( True, False, False ), nothingBefore = ( False, True ) }
                    { line = ( black drawn 100, black drawn 200, black drawn 300 )
                    , undone = Paint.undo drawn |> (\m -> ( black m 120, black m 200, black m 300 ))
                    , nothingBefore = ( black first 200, black first 300 )
                    }
            )
        , Test.test "the biggest canvas (9 MB), drawn on ten times, is under 1 MB in a snapshot, and undoes"
            (\_ ->
                let
                    zoomedToFit =
                        Paint.resize window 1920 1152 Paint.init

                    biggest =
                        { zoomedToFit | zoom = 1, offset = ( 0, 0 ) }

                    stroke i model =
                        model
                            |> Paint.startStroke (Coord.xy (60 * i) (30 * i))
                            |> Paint.strokeBy (Coord.xy 40 10)
                            |> Paint.endStroke

                    drawn =
                        List.foldl stroke biggest (List.range 1 10)

                    black model x y =
                        Paint.pixelAt ( x, y ) model == Just (Color.toInt Color.black)
                in
                Expect.equal
                    { small = True
                    , chunks = True
                    , drawn = ( True, True )
                    , undone = ( True, False )
                    , redone = ( True, True )
                    }
                    { small = Bytes.width (Wire.toBytes (Paint.w3_encode_Model drawn)) < 1000000
                    , chunks = Dict.size drawn.pixels < 60
                    , drawn = ( black drawn 60 30, black drawn 600 300 )
                    , undone = Paint.undo drawn |> (\m -> ( black m 60 30, black m 600 300 ))
                    , redone = Paint.undo drawn |> Paint.redo |> (\m -> ( black m 60 30, black m 600 300 ))
                    }
            )
        , Test.test "Save keeps the canvas, Load opens it again, and Delete forgets it"
            (\_ ->
                let
                    black model x y =
                        Paint.pixelAt ( x, y ) model == Just (Color.toInt Color.black)

                    drawn =
                        Paint.init
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> Paint.endStroke

                    saved =
                        Paint.save "" drawn

                    cleared =
                        Tuple.first (Paint.onClick (TestEvent.sized window) Paint.Types.ClearButton saved)

                    opened =
                        Tuple.first
                            (Paint.onClick (TestEvent.sized window) (Paint.Types.SavedButton "Picture 1") cleared)

                    delete model =
                        Tuple.first
                            (Paint.onClick (TestEvent.sized window) (Paint.Types.DeleteButton "Picture 1") model)

                    asked =
                        delete cleared

                    -- Something else clicked in between: it asks again.
                    askedAgain =
                        Tuple.first (Paint.onClick (TestEvent.sized window) Paint.Types.UndoButton asked) |> delete

                    deleted =
                        delete askedAgain
                in
                Expect.equal
                    { names = [ "Picture 1" ]
                    , cleared = False
                    , opened = True
                    , undone = False
                    , asked = 1
                    , askedAgain = 1
                    , forgotten = []
                    , chunksKept = True
                    }
                    { names = List.map .name saved.saved
                    , cleared = black cleared 100 100
                    , opened = black opened 100 100
                    , undone = black (Paint.undo opened) 100 100
                    , asked = List.length asked.saved
                    , askedAgain = List.length askedAgain.saved
                    , forgotten = List.map .name deleted.saved
                    , chunksKept =
                        Dict.size saved.pixels
                            == Dict.size
                                (Tuple.first
                                    (Paint.onClick (TestEvent.sized window) Paint.Types.ClearButton saved)
                                ).pixels
                    }
            )
        , Test.test "a sprite opens as the canvas, keeping its transparent pixels, and the canvas grows to fit it"
            (\_ ->
                let
                    big =
                        Paint.resize window 1920 1152 Paint.init

                    sprite =
                        Tuple.first
                            (Paint.onClick
                                (TestEvent.sized window)
                                (Paint.Types.SpriteButton Sprites.CursorArrow 2)
                                big
                            )

                    alpha x y model =
                        Paint.pixelAt ( x, y ) model |> Maybe.map (\pixel -> Bitwise.and pixel 0xFF)
                in
                Expect.equal
                    { corner = Just 255
                    , transparent = Just 0
                    , outside = Just (Color.toInt Color.white)
                    , size = 1920
                    , undone = Just (Color.toInt Color.white)
                    }
                    { corner = alpha 0 0 sprite
                    , transparent = alpha 20 0 sprite
                    , outside = Paint.pixelAt ( 100, 100 ) sprite
                    , size = sprite.canvas.width
                    , undone = Paint.pixelAt ( 0, 0 ) (Paint.undo sprite)
                    }
            )
        , Test.test "zoomed in, mouse steps smaller than a canvas pixel still move the stroke"
            (\_ ->
                let
                    zoomed =
                        { init | zoom = 4, offset = ( 0, 0 ), brush = 1 }

                    drawn =
                        zoomed
                            |> Paint.startStroke (Coord.xy 2 2)
                            |> repeat 40 (Paint.strokeBy (Coord.xy 1 0))
                            |> Paint.endStroke
                in
                Expect.equal (Just (Color.toInt Color.black)) (Paint.pixelAt ( 10, 0 ) drawn)
            )
        , Test.test "a bigger canvas keeps what was drawn, and a smaller one crops it"
            (\_ ->
                let
                    drawn =
                        Paint.init
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> Paint.endStroke

                    size width height =
                        Paint.resize window width height drawn

                    black model x y =
                        Paint.pixelAt ( x, y ) model == Just (Color.toInt Color.black)
                in
                Expect.equal [ True, True, False ]
                    [ black (size 1280 768) 100 100
                    , black (size 110 105) 100 100
                    , black (size 90 90) 100 100
                    ]
            )
        , Test.test "a canvas can be any size, and what a smaller one cuts off doesn't come back"
            (\_ ->
                let
                    drawn =
                        Paint.init
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> Paint.endStroke

                    -- 101 wide: the dab (radius 3) is cut through.
                    cut =
                        Paint.resize window 101 105 drawn

                    wide =
                        Paint.resize window 640 384 cut

                    -- A dab at the edge of a narrow canvas stops at the edge.
                    narrow =
                        Paint.resize window 50 50 Paint.init

                    edge =
                        { narrow | zoom = 1, offset = ( 0, 0 ) }
                            |> Paint.startStroke (Coord.xy 49 10)
                            |> Paint.endStroke

                    black model x =
                        Paint.pixelAt ( x, 100 ) model == Just (Color.toInt Color.black)
                in
                Expect.equal
                    { size = ( 101, 105 )
                    , outside = Nothing
                    , cut = ( True, False )
                    , undone = True
                    , edge = ( Just (Color.toInt Color.black), white )
                    }
                    { size = ( cut.canvas.width, cut.canvas.height )
                    , outside = Paint.pixelAt ( 101, 100 ) cut
                    , cut = ( black wide 100, black wide 102 )
                    , undone = black (Paint.undo cut) 102
                    , edge =
                        ( Paint.pixelAt ( 49, 10 ) edge
                        , Paint.pixelAt ( 51, 10 ) (Paint.resize window 640 384 edge)
                        )
                    }
            )
        , Test.test "undoing a resize shows the whole canvas again"
            (\_ ->
                let
                    small =
                        Paint.resize window 50 40 Paint.init

                    undone =
                        Tuple.first (Paint.onClick (TestEvent.sized window) Paint.Types.UndoButton small)
                in
                Expect.equal
                    { width = 640, zoomedOut = True }
                    { width = undone.canvas.width, zoomedOut = undone.zoom <= 2 }
            )
        , Test.test "the size box takes width x height, and Enter resizes the canvas to it"
            (\_ ->
                let
                    typed text =
                        let
                            event =
                                TestEvent.sized window
                        in
                        Paint.onKey
                            { event
                                | focus = Just Paint.Types.SizeInput
                                , uiState =
                                    (Ui.insertElement
                                        (UiId.Paint Paint.Types.SizeInput)
                                        (Ui.TextInputState (TextInput.withText text))
                                        Ui.init
                                    ).uiState
                            }
                            { key = Keyboard.Enter, repeat = False }
                            Paint.init
                            |> Tuple.mapFirst (\model -> ( model.canvas.width, model.canvas.height ))
                in
                Expect.equal
                    { parsed =
                        [ Just ( 100, 50 )
                        , Just ( 100, 50 )
                        , Just ( 1920, 1152 )
                        , Nothing
                        , Nothing
                        , Nothing
                        , Nothing
                        ]
                    , applied = ( ( 300, 200 ), Paint.LeaveBox )
                    , refused = ( ( 640, 384 ), Paint.NoOutMsg )
                    , text = "640 × 384"
                    }
                    { parsed =
                        List.map
                            Paint.parseSize
                            [ "100x50", "100 × 50", "1920, 1152", "1921 x 10", "10 x 0", "100", "ten x 10" ]
                    , applied = typed "300x200"
                    , refused = typed "300x"
                    , text = Paint.sizeText Paint.init
                    }
            )
        , Test.test "Ctrl+click picks up the colour under the mouse, and doesn't paint"
            (\_ ->
                let
                    pen =
                        { init | zoom = 1, offset = ( 0, 0 ) }

                    drawn =
                        { pen | color = red }
                            |> Paint.press { ctrl = False, shift = False } (Coord.xy 100 100)
                            |> Paint.endStroke

                    picked =
                        { drawn | color = Color.black }
                            |> Paint.press { ctrl = True, shift = False } (Coord.xy 100 100)

                    outside =
                        Paint.press { ctrl = True, shift = False } (Coord.xy 700 100) drawn
                in
                Expect.equal
                    { picked = red, stroke = Nothing, undo = 1, outside = red }
                    { picked = picked.color
                    , stroke = picked.stroke
                    , undo = List.length picked.undoable
                    , outside = outside.color
                    }
            )
        , Test.test "a small canvas is saved and opened at its own size, zoomed by a whole number to show all of it"
            (\_ ->
                let
                    click id model =
                        Tuple.first (Paint.onClick (TestEvent.sized window) id model)

                    small =
                        Paint.resize window 50 40 Paint.init

                    reopened =
                        Paint.save "Cat" small |> Paint.resize window 640 384 |> click (Paint.Types.SavedButton "Cat")
                in
                Expect.equal
                    { small = ( 50, 40, 4 )
                    , whole = True
                    , big = True
                    , reopened = ( 50, 40, 4 )
                    , saved = [ ( 50, 40 ) ]
                    }
                    { small = ( small.canvas.width, small.canvas.height, Array.length small.canvas.chunks )
                    , whole = small.zoom == toFloat (round small.zoom)
                    , big = small.zoom > 8
                    , reopened = ( reopened.canvas.width, reopened.canvas.height, Array.length reopened.canvas.chunks )
                    , saved = List.map (\saved -> ( saved.width, saved.height )) reopened.saved
                    }
            )
        , Test.test "keys pick the tool and brush and zoom, but type in the name box"
            (\_ ->
                let
                    event =
                        TestEvent.sized window

                    press focus key model =
                        Paint.onKey { event | focus = focus } { key = Keyboard.Character key, repeat = False } model
                            |> Tuple.first

                    typed focus =
                        Paint.init |> press focus "f" |> press focus "]" |> press focus "="
                in
                Expect.equal
                    { canvas = ( Paint.Types.Fill, 6, True ), nameBox = Paint.init }
                    { canvas = typed Nothing |> (\model -> ( model.tool, model.brush, model.zoom > 1 ))
                    , nameBox = typed (Just Paint.Types.NameInput)
                    }
            )
        , Test.test "the transparent colour rubs out with the pen, fills, clears, and survives Save and Load"
            (\_ ->
                let
                    click id model =
                        Tuple.first (Paint.onClick (TestEvent.sized window) id model)

                    transparent =
                        click Paint.Types.TransparentButton Paint.init

                    dab x y model =
                        model |> Paint.startStroke (Coord.xy x y) |> Paint.endStroke

                    rubbed =
                        dab 100 100 transparent

                    filled =
                        dab 100 100 { transparent | tool = Paint.Types.Fill }

                    cleared =
                        click Paint.Types.ClearButton transparent

                    reopened =
                        Paint.save "Cat" rubbed
                            |> click Paint.Types.ClearButton
                            |> click (Paint.Types.SavedButton "Cat")

                    at x model =
                        Paint.pixelAt ( x, 100 ) model
                in
                Expect.equal
                    { rubbed = ( Just 0, white )
                    , filled = ( Just 0, white )
                    , cleared = ( Just 0, Just 0 )
                    , reopened = ( Just 0, white )
                    }
                    { rubbed = ( at 100 rubbed, at 200 rubbed )
                    , filled = ( at 100 filled, at 200 filled )
                    , cleared = ( at 100 cleared, at 200 cleared )
                    , reopened = ( at 100 reopened, at 200 reopened )
                    }
            )
        , Test.test "fills only up to five times the brush radius"
            (\_ ->
                let
                    model =
                        fillModel 2 |> Paint.startStroke (Coord.xy 100 100)
                in
                Expect.equal
                    [ Just True, Just True, Just False, Just False ]
                    [ isRed (100 + 10) 100 model
                    , isRed 100 (100 - 10) model
                    , isRed (100 + 11) 100 model
                    , isRed (100 + 30) 100 model
                    ]
            )
        , Test.test "reaches by walking distance: diagonals cost the square root of 2"
            (\_ ->
                let
                    model =
                        fillModel 2 |> Paint.startStroke (Coord.xy 100 100)
                in
                -- 7 diagonal steps are 9.9 away, 6 diagonal and 2 straight are 10.5.
                Expect.equal [ Just True, Just False ]
                    [ isRed 107 107 model, isRed 108 106 model ]
            )
        , Test.test "walks around walls, so a wall costs the way around it"
            (\_ ->
                let
                    pen =
                        fillModel 2

                    wall =
                        { pen | tool = Paint.Types.Pen, color = Color.black, brush = 1 }
                            |> Paint.startStroke (Coord.xy 103 96)
                            |> Paint.strokeBy (Coord.xy 0 8)
                            |> Paint.endStroke

                    model =
                        { wall | tool = Paint.Types.Fill, color = red, brush = 2 }
                            |> Paint.startStroke (Coord.xy 100 100)
                in
                -- Without the wall (x = 102 to 104, y = 95 to 105) (106, 100) is 6 away. Round it is
                -- more than 10.
                Expect.equal [ Just True, Just False, Just False ]
                    [ isRed 101 100 model, isRed 106 100 model, isRed 105 100 model ]
            )
        , Test.test "dragging fills around the mouse again"
            (\_ ->
                let
                    model =
                        fillModel 2
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> Paint.strokeBy (Coord.xy 20 0)
                in
                Expect.equal [ Just True, Just True, Just True ]
                    [ isRed 110 100 model, isRed 120 100 model, isRed 130 100 model ]
            )
        , Test.test "dragging off the canvas paints nothing away from the mouse"
            (\_ ->
                let
                    -- Out over the left edge, then down past it.
                    offLeft =
                        fillModel 2
                            |> Paint.startStroke (Coord.xy 5 50)
                            |> Paint.strokeBy (Coord.xy -13 0)
                            |> Paint.strokeBy (Coord.xy 0 100)

                    -- Out over the top edge, then along past it.
                    offTop =
                        fillModel 2
                            |> Paint.startStroke (Coord.xy 50 5)
                            |> Paint.strokeBy (Coord.xy 0 -13)
                            |> Paint.strokeBy (Coord.xy 100 0)
                in
                -- The mouse is 8 pixels outside. A point off the canvas once painted the pixel
                -- 8 short of a chunk's width (24) in from that edge.
                Expect.equal
                    [ Just True, Just False, Just False, Just True, Just False, Just False ]
                    [ isRed 5 50 offLeft
                    , isRed 24 100 offLeft
                    , isRed 24 150 offLeft
                    , isRed 50 5 offTop
                    , isRed 100 24 offTop
                    , isRed 150 24 offTop
                    ]
            )
        , Test.test "pressing on the fill's own colour does nothing, and ends"
            (\_ ->
                let
                    model =
                        fillModel 2
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> Paint.endStroke
                            |> Paint.startStroke (Coord.xy 102 100)
                in
                Expect.equal [ Just True, Just False ] [ isRed 100 100 model, isRed 111 100 model ]
            )
        , Test.test "undo and redo go back and forth, and a new change forgets the redo"
            (\_ ->
                let
                    painted =
                        fillModel 2
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> Paint.endStroke

                    undone =
                        Paint.undo painted

                    redone =
                        Paint.redo undone

                    changed =
                        Paint.startStroke (Coord.xy 300 300) undone |> Paint.endStroke |> Paint.redo
                in
                Expect.equal [ Just True, Just False, Just True, Just False ]
                    [ isRed 100 100 painted, isRed 100 100 undone, isRed 100 100 redone, isRed 100 100 changed ]
            )
        , Test.test "only so many changes can be undone"
            (\_ ->
                let
                    pen =
                        fillModel 0

                    onePixelPen =
                        { pen | tool = Paint.Types.Pen }

                    many =
                        List.foldl
                            (\i model -> Paint.startStroke (Coord.xy i 10) model |> Paint.endStroke)
                            onePixelPen
                            (List.range 1 130)
                            |> repeat 140 Paint.undo
                in
                Expect.equal
                    [ Just True, Just True, Just False ]
                    [ isRed 1 10 many, isRed 30 10 many, isRed 31 10 many ]
            )
        , Test.test "dragging only fills the colour the mouse went down on"
            (\_ ->
                let
                    pen =
                        fillModel 1

                    -- A black bar from x = 105 to 107 down the canvas.
                    wall =
                        { pen | tool = Paint.Types.Pen, color = Color.black, brush = 1 }
                            |> Paint.startStroke (Coord.xy 106 80)
                            |> Paint.strokeBy (Coord.xy 0 40)
                            |> Paint.endStroke

                    model =
                        { wall | tool = Paint.Types.Fill, color = red, brush = 1 }
                            |> Paint.startStroke (Coord.xy 102 100)
                            |> Paint.strokeBy (Coord.xy 4 0)
                in
                -- The mouse ends on the bar: no black is filled, and the white beyond it
                -- is a separate region, out of reach of every point the mouse passed.
                Expect.equal [ Just True, Just False, Just False ]
                    [ isRed 103 100 model, isRed 106 100 model, isRed 109 100 model ]
            )
        , Test.test "each dither level paints one more pixel of each 4 x 4 square, keeping the ones below"
            (\_ ->
                let
                    -- The pixels the pen paints of the square at (96, 96), which the brush covers.
                    square level =
                        let
                            pen =
                                dithered level (fillModel 6)
                        in
                        { pen | tool = Paint.Types.Pen }
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> redPixels { left = 96, top = 96, size = 4 }

                    squares =
                        List.map square (List.range 1 16)

                    keeps lower higher =
                        List.all (\pixel -> List.member pixel higher) lower
                in
                Expect.equal
                    { counts = List.range 1 16, nested = True }
                    { counts = List.map List.length squares
                    , nested = List.map2 keeps squares (List.drop 1 squares) |> List.all identity
                    }
            )
        , Test.test "a dithered fill reaches as far as a solid one, also dragged, but paints half at level 8"
            (\_ ->
                let
                    drag model =
                        model
                            |> Paint.startStroke (Coord.xy 100 100)
                            |> Paint.strokeBy (Coord.xy 20 0)
                            |> redPixels { left = 80, top = 80, size = 60 }
                in
                Expect.equal
                    (drag (fillModel 2) |> List.filter (\( x, y ) -> modBy 2 (x + y) == 0))
                    (drag (dithered 8 (fillModel 2)))
            )
        , Test.test "D turns dithering on and off, and the slider snaps to its 16 levels"
            (\_ ->
                let
                    event =
                        TestEvent.sized window

                    press model =
                        Paint.onKey event { key = Keyboard.Character "d", repeat = False } model |> Tuple.first

                    slid level =
                        Paint.onSlide event Paint.Types.DitherSlider level Paint.init
                            |> Tuple.first
                            |> .ditherLevel
                            |> OneOrGreater.toInt
                in
                Expect.equal
                    { pressed = ( True, False ), levels = [ 1, 1, 2, 9, 16 ] }
                    { pressed = ( (press Paint.init).dithering, (press (press Paint.init)).dithering )
                    , levels = List.map slid [ 0, 0.03, 0.04, 0.5, 1 ]
                    }
            )
        ]


dithered : Int -> Paint.Model -> Paint.Model
dithered level model =
    { model | dithering = True, ditherLevel = OneOrGreater.atLeastOne level }


redPixels : { left : Int, top : Int, size : Int } -> Paint.Model -> List ( Int, Int )
redPixels { left, top, size } model =
    List.concatMap
        (\y ->
            List.range left (left + size - 1)
                |> List.filter (\x -> isRed x y model == Just True)
                |> List.map (\x -> ( x, y ))
        )
        (List.range top (top + size - 1))


fillModel : Int -> Paint.Model
fillModel radius =
    { init | tool = Paint.Types.Fill, color = red, brush = radius }


white : Maybe Int
white =
    Just (Color.toInt Color.white)


window : Coord Units.UiPixels
window =
    Coord.xy 1100 800


init : Paint.Model
init =
    Paint.init


isRed : Int -> Int -> Paint.Model -> Maybe Bool
isRed x y model =
    Paint.pixelAt ( x, y ) model |> Maybe.map (\pixel -> pixel == Color.toInt red)


red : Color
red =
    Color.rgb255 200 30 40


repeat : Int -> (a -> a) -> a -> a
repeat n f value =
    if n <= 0 then
        value

    else
        repeat (n - 1) f (f value)
