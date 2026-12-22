module TextInputMultilineTest exposing (suite)

import Coord
import Duration
import Expect
import Keyboard
import Quantity
import Scroll
import Sprite
import Test exposing (Test)
import TextInput
import TextInputMultiline
import Time
import Units


style : TextInputMultiline.Style
style =
    { font = Sprite.Mono, fontSize = Sprite.Small, width = Units.ui 400, lines = 10 }


{-| Types `text` (one key per character, '\\n' as Enter), then presses `keys`.
-}
after : String -> List Keyboard.Key -> TextInputMultiline.Model
after text keys =
    let
        press key model =
            TextInputMultiline.keyMsg style False False key model |> Tuple.first

        typed =
            String.toList text
                |> List.map
                    (\char ->
                        if char == '\n' then
                            Keyboard.Enter

                        else
                            Keyboard.Character (String.fromChar char)
                    )
    in
    List.foldl press TextInputMultiline.init (typed ++ keys)


{-| 101 lines (the last empty), the cursor at the start.
-}
long : TextInputMultiline.Model
long =
    TextInputMultiline.withText (String.repeat 100 "a\n")


textLineHeight : Int
textLineHeight =
    Sprite.lineHeight style.fontSize |> Quantity.unwrap


lineHeight : Float
lineHeight =
    toFloat textLineHeight


{-| `seconds` of frames at 60 a second.
-}
frames : Float -> TextInputMultiline.Model -> TextInputMultiline.Model
frames seconds model =
    List.foldl (\_ m -> Scroll.animate (Duration.seconds (1 / 60)) m) model (List.range 1 (round (seconds * 60)))


scroll : Scroll.By -> TextInputMultiline.Model -> TextInputMultiline.Model
scroll =
    TextInputMultiline.scroll style


{-| How many lines down the text shows, now and where the wheel is taking it.
-}
shown : TextInputMultiline.Model -> ( Float, Float )
shown model =
    ( negate (Quantity.unwrap model.offset) / lineHeight, negate (Quantity.unwrap model.target) / lineHeight )


cursor : TextInputMultiline.Model -> ( Int, Int )
cursor model =
    TextInputMultiline.lineAndColumn model.input.current.text model.input.current.cursorPosition


suite : Test
suite =
    Test.describe "TextInputMultiline"
        [ Test.test "fingers moving down move the text up, following them smoothly"
            (\_ ->
                let
                    atBottom =
                        after (String.repeat 30 "a\n") []
                in
                Expect.equal
                    [ ( 2.5, 2.5 ), ( 21, 21 ), ( 18.5, 18.5 ), ( 91, 91 ), ( 0, 0 ) ]
                    [ shown (scroll (Scroll.ScrollPixels (Units.ui (2.5 * lineHeight))) long)
                    , shown atBottom
                    , shown (scroll (Scroll.ScrollPixels (Units.ui (-2.5 * lineHeight))) atBottom)
                    , shown (scroll (Scroll.ScrollPixels (Units.ui (100 * lineHeight))) long)
                    , shown (scroll (Scroll.ScrollPixels (Units.ui (-1 * lineHeight))) long)
                    ]
            )
        , Test.test "resting fingers leave the text where it is, not snapped to a line"
            (\_ ->
                scroll (Scroll.ScrollPixels (Units.ui (2.4 * lineHeight))) long
                    |> frames 1
                    |> shown
                    |> Expect.equal ( 2.4, 2.4 )
            )
        , Test.test "a flick glides on, slowing down as viewports do, and stops where it gets to"
            (\_ ->
                let
                    -- 20 lines a second: about 6.6 lines in all
                    glided =
                        scroll (Scroll.Momentum (20 * lineHeight)) long |> frames 4

                    ( now, target ) =
                        shown glided
                in
                Expect.all
                    [ \_ -> Expect.equal True (glided.momentum == 0)
                    , \_ -> Expect.within (Expect.Absolute 0.15) 6.6 now
                    , \_ -> Expect.equal True (now == target)
                    ]
                    ()
            )
        , Test.test "a touch stops a glide where it is"
            (\_ ->
                let
                    touched =
                        scroll (Scroll.Momentum (20 * lineHeight)) long
                            |> frames 0.2
                            |> Scroll.stop
                in
                shown (frames 1 touched) |> Expect.equal (shown touched)
            )
        , Test.test "the wheel eases 150 UI pixels a click"
            (\_ ->
                let
                    turned =
                        scroll (Scroll.WheelClicks -1) long
                in
                Expect.equal
                    ( ( 0, 150 ), ( 150, 150 ) )
                    ( ( negate (Quantity.unwrap turned.offset), negate (Quantity.unwrap turned.target) )
                    , frames 1 turned |> (\m -> ( negate (Quantity.unwrap m.offset), negate (Quantity.unwrap m.target) ))
                    )
            )
        , Test.test "Up and Down keep the column through a shorter line"
            (\_ ->
                after "abcdefgh\nab\nabcdefgh" [ Keyboard.ArrowUp, Keyboard.ArrowUp ]
                    |> cursor
                    |> Expect.equal ( 0, 8 )
            )
        , Test.test "the column is kept going down again"
            (\_ ->
                after "abcdefgh\nab\nabcdefgh" [ Keyboard.ArrowUp, Keyboard.ArrowUp, Keyboard.ArrowDown, Keyboard.ArrowDown ]
                    |> cursor
                    |> Expect.equal ( 2, 8 )
            )
        , Test.test "on the short line the cursor is at its end"
            (\_ ->
                after "abcdefgh\nab\nabcdefgh" [ Keyboard.ArrowUp ]
                    |> cursor
                    |> Expect.equal ( 1, 2 )
            )
        , Test.test "Up from the first line goes to the start, and Down comes back to the column"
            (\_ ->
                after "abcdef\nabcdef" [ Keyboard.ArrowUp, Keyboard.ArrowUp, Keyboard.ArrowDown ]
                    |> cursor
                    |> Expect.equal ( 1, 6 )
            )
        , Test.test "a sideways move forgets the column"
            (\_ ->
                after "abcdefgh\nab\nabcdefgh" [ Keyboard.ArrowUp, Keyboard.ArrowLeft, Keyboard.ArrowUp ]
                    |> cursor
                    |> Expect.equal ( 0, 1 )
            )
        , Test.test "typing forgets the column"
            (\_ ->
                after "abcdefgh\nab\nabcdefgh" [ Keyboard.ArrowUp, Keyboard.Character "x", Keyboard.ArrowUp ]
                    |> cursor
                    |> Expect.equal ( 0, 3 )
            )
        , Test.test "Ctrl+Right stops at the end of each word and at symbols"
            (\_ ->
                let
                    press model =
                        TextInputMultiline.keyMsg style True False Keyboard.ArrowRight model |> Tuple.first

                    at model =
                        model.input.current.cursorPosition

                    start =
                        TextInputMultiline.keyMsg style True False Keyboard.Home (after "foo.bar  baz" []) |> Tuple.first

                    one =
                        press start

                    two =
                        press one

                    three =
                        press two

                    four =
                        press three
                in
                List.map at [ start, one, two, three, four ]
                    |> Expect.equal [ 0, 3, 4, 7, 12 ]
            )
        , Test.test "Ctrl+Left and Ctrl+Right stop at line breaks and symbols"
            (\_ ->
                let
                    text =
                        "a = f(x)\n\n    b.c"

                    walk key from =
                        let
                            next =
                                case key of
                                    Keyboard.ArrowLeft ->
                                        TextInput.wordStart text from

                                    _ ->
                                        TextInput.wordEnd text from
                        in
                        if next == from then
                            [ from ]

                        else
                            from :: walk key next
                in
                ( walk Keyboard.ArrowRight 0, walk Keyboard.ArrowLeft (String.length text) )
                    |> Expect.equal
                        ( [ 0, 1, 3, 5, 6, 7, 8, 9, 10, 15, 16, 17 ]
                        , [ 17, 16, 15, 14, 10, 9, 8, 7, 6, 5, 4, 2, 0 ]
                        )
            )
        , Test.test "Ctrl+Left and Ctrl+Right in a one-line box go a word at a time"
            (\_ ->
                let
                    press shift key model =
                        TextInput.keyMsg True shift key model |> Tuple.first

                    input =
                        TextInput.withText "hello, world"
                in
                [ (input |> press False Keyboard.ArrowLeft).current
                , (TextInput.keyMsg False False Keyboard.Home input |> Tuple.first |> press False Keyboard.ArrowRight).current
                , (input |> press True Keyboard.ArrowLeft |> press True Keyboard.ArrowLeft).current
                , (input |> press False Keyboard.Backspace).current
                ]
                    |> List.map (\state -> ( state.cursorPosition, state.cursorSize, state.text ))
                    |> Expect.equal
                        [ ( 7, 0, "hello, world" )
                        , ( 5, 0, "hello, world" )
                        , ( 5, 7, "hello, world" )
                        , ( 7, 0, "hello, " )
                        ]
            )
        , Test.test "a triple click in a multiline box selects the line"
            (\_ ->
                let
                    click =
                        TextInputMultiline.mouseDown (Time.millisToPosix 0) False style (Coord.xy 4 (4 + textLineHeight + 1)) Coord.origin
                in
                (after "ab\ncd ef\ngh" [] |> click |> click |> click).input.current
                    |> (\state -> ( TextInput.selectionMin state, TextInput.selectionMax state ))
                    |> Expect.equal ( 3, 8 )
            )
        , Test.test "Enter starts a new line"
            (\_ ->
                (after "ab\ncd" []).input.current.text
                    |> Expect.equal "ab\ncd"
            )
        , Test.test "pressing the scroll bar's track below the thumb scrolls to the bottom, and leaves the cursor"
            (\_ ->
                let
                    pressed =
                        TextInputMultiline.mouseDown (Time.millisToPosix 0) False style (Coord.xy 390 (4 + 10 * textLineHeight - 1)) Coord.origin long
                in
                ( shown pressed, cursor pressed, pressed.grab /= Nothing )
                    |> Expect.equal ( ( 91, 91 ), ( 0, 0 ), True )
            )
        , Test.test "dragging the scroll bar to the top scrolls to the top, and letting go stops it"
            (\_ ->
                let
                    dragged =
                        TextInputMultiline.mouseDown (Time.millisToPosix 0) False style (Coord.xy 390 (4 + 10 * textLineHeight - 1)) Coord.origin long
                            |> TextInputMultiline.mouseDownMove style (Coord.xy 390 -500) Coord.origin

                    released =
                        TextInputMultiline.mouseUp dragged
                in
                ( shown dragged, cursor dragged, released.grab )
                    |> Expect.equal ( ( 0, 0 ), ( 0, 0 ), Nothing )
            )
        , Test.test "the scroll bar is only there when the text is taller than the box"
            (\_ ->
                ( TextInputMultiline.overScrollbar style (Coord.xy 390 10) long
                , TextInputMultiline.overScrollbar style (Coord.xy 390 10) (TextInputMultiline.withText "a\nb")
                , TextInputMultiline.overScrollbar style (Coord.xy 300 10) long
                )
                    |> Expect.equal ( True, False, False )
            )
        , Test.test "a long line wraps: Down goes to the next row, at the same column past the wrap marker"
            (\_ ->
                let
                    -- 39 characters fit on a row, 38 on the rows after, past the marker.
                    wrapped =
                        TextInputMultiline.withText (String.repeat 100 "a")

                    press keys =
                        List.foldl (\key m -> TextInputMultiline.keyMsg style False False key m |> Tuple.first) wrapped keys
                            |> .input
                            |> .current
                            |> .cursorPosition
                in
                [ press [ Keyboard.ArrowDown ]
                , press [ Keyboard.ArrowDown, Keyboard.ArrowDown ]
                , press [ Keyboard.ArrowRight, Keyboard.ArrowRight, Keyboard.ArrowDown ]
                , press [ Keyboard.ArrowDown, Keyboard.ArrowLeft ]
                , press [ Keyboard.ArrowDown, Keyboard.ArrowDown, Keyboard.ArrowDown ]
                , press [ Keyboard.ArrowDown, Keyboard.End ]
                , press [ Keyboard.ArrowDown, Keyboard.ArrowDown, Keyboard.ArrowUp, Keyboard.ArrowUp ]
                ]
                    |> Expect.equal [ 39, 77, 40, 38, 100, 100, 0 ]
            )
        , Test.test "a long line wraps where the row is full, not between words"
            (\_ ->
                TextInputMultiline.keyMsg style False False Keyboard.ArrowDown (TextInputMultiline.withText (String.repeat 20 "word "))
                    |> Tuple.first
                    |> .input
                    |> .current
                    |> .cursorPosition
                    |> Expect.equal 39
            )
        , Test.test "in Noto Sans a long line wraps between words, and a word too long for a row within it"
            (\_ ->
                let
                    sans : TextInputMultiline.Style
                    sans =
                        { style | font = Sprite.Sans Sprite.Regular }

                    downs : String -> List Int
                    downs text =
                        List.range 1 3
                            |> List.map
                                (\count ->
                                    List.foldl
                                        (\key m -> TextInputMultiline.keyMsg sans False False key m |> Tuple.first)
                                        (TextInputMultiline.withText text)
                                        (List.repeat count Keyboard.ArrowDown)
                                        |> .input
                                        |> .current
                                        |> .cursorPosition
                                )

                    words : List Int
                    words =
                        downs (String.repeat 100 "word ")

                    letters : List Int
                    letters =
                        downs (String.repeat 300 "a")
                in
                Expect.all
                    [ \_ -> List.map (modBy 5) words |> Expect.equal [ 0, 0, 0 ]
                    , \_ -> words |> Expect.equal (List.sort words)
                    , \_ -> List.head words |> Expect.notEqual (Just 500)
                    , \_ -> List.head letters |> Expect.notEqual (Just 300)
                    , \_ -> letters |> Expect.equal (List.sort letters)
                    ]
                    ()
            )
        , Test.test "a line that fits, or ends in many spaces, stays on one row"
            (\_ ->
                TextInputMultiline.keyMsg
                    { style | font = Sprite.Sans Sprite.Regular }
                    False
                    False
                    Keyboard.ArrowDown
                    (TextInputMultiline.withText ("word" ++ String.repeat 300 " "))
                    |> Tuple.first
                    |> .input
                    |> .current
                    |> .cursorPosition
                    |> Expect.equal 304
            )
        , Test.test "wrapped rows count for scrolling"
            (\_ ->
                -- 12 rows of 39 or 38: two more than the box shows
                TextInputMultiline.withText (String.repeat 450 "a")
                    |> scroll (Scroll.WheelClicks -5)
                    |> frames 1
                    |> shown
                    |> Expect.equal ( 2, 2 )
            )
        , Test.test "undo takes back the last key"
            (\_ ->
                (after "abc" [ Keyboard.Character "d" ]
                    |> (\model -> { model | input = TextInput.keyMsg True False (Keyboard.Character "z") model.input |> Tuple.first })
                ).input.current.text
                    |> Expect.equal "abc"
            )
        , Test.test "Shift+click selects from the old cursor, and again from the same anchor"
            (\_ ->
                let
                    shiftClick y =
                        TextInputMultiline.mouseDown (Time.millisToPosix 0) True style (Coord.xy 4 y) Coord.origin

                    selection model =
                        ( TextInput.selectionMin model.input.current, TextInput.selectionMax model.input.current )

                    start =
                        after "ab\ncd ef\ngh" [ Keyboard.ArrowUp, Keyboard.Home ]
                in
                [ shiftClick (4 + 2 * textLineHeight + 1) start |> selection
                , shiftClick (4 + 2 * textLineHeight + 1) start |> shiftClick 5 |> selection
                ]
                    |> Expect.equal [ ( 3, 9 ), ( 0, 3 ) ]
            )
        , Test.test "Ctrl+Shift+J joins the next line, dropping its indentation"
            (\_ ->
                let
                    model =
                        TextInputMultiline.withText "one\n    two\nthree"
                            |> (\m -> TextInputMultiline.keyMsg style True True (Keyboard.Character "J") m)
                            |> Tuple.first
                in
                ( model.input.current.text, model.input.current.cursorPosition )
                    |> Expect.equal ( "one two\nthree", 3 )
            )
        , Test.test "Ctrl+Shift+J joins every selected line and can be undone"
            (\_ ->
                let
                    selected =
                        TextInputMultiline.withText "a\nb\nc\nd"
                            |> (\m -> { m | input = TextInput.replaceState (\s -> { s | cursorPosition = 0, cursorSize = 5 }) m.input })

                    joined =
                        TextInputMultiline.keyMsg style True True (Keyboard.Character "J") selected |> Tuple.first
                in
                ( joined.input.current.text
                , (TextInput.keyMsg True False (Keyboard.Character "z") joined.input |> Tuple.first).current.text
                )
                    |> Expect.equal ( "a b c\nd", "a\nb\nc\nd" )
            )
        ]
