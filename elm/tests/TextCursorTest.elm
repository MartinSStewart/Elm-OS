module TextCursorTest exposing (suite)

{-| Ctrl+click's cursor in the text of the UI: where it goes, and what Ctrl+C copies.
-}

import Array exposing (Array)
import Color
import Coord exposing (Coord)
import Expect
import HostMessage
import Keyboard
import Main
import SeqDict
import Sprite
import Test exposing (Test)
import TextCursor
import Time
import Ui
import UiId
import Units


type Id
    = Window
    | List
    | Link


sans : String -> Sprite.Segment
sans string =
    { text = string, color = Color.textColor, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing }


mono : String -> Sprite.Segment
mono string =
    { text = string, color = Color.textColor, font = Sprite.Mono, decorations = [], link = Nothing }


paragraph : String
paragraph =
    "The quick brown fox jumps over the lazy dog\nand then it rests."


line : Int
line =
    Units.inUi (Sprite.lineHeight Sprite.Small)


{-| A title row, a wrapped paragraph and wrapped code in a window, and beside the row a list that scrolls.
-}
window : Ui.Element Id
window =
    Ui.elWithId
        Window
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.column 0
            [ Ui.row 10 [ Ui.text "Title", Ui.button { id = Link, pad = Ui.noPadding } (Ui.text "Open") ]
            , Ui.customTextWrapped Sprite.Small (Units.ui 100) [ sans paragraph ]
            , Ui.customTextWrapped Sprite.Small (Units.ui 60) [ mono "abcdefghij" ]
            , Ui.viewport
                { id = List, viewportHeight = Units.ui 50 }
                (Ui.column 0 (List.map (\n -> Ui.text ("Item " ++ String.fromInt n)) (List.range 1 20)))
            ]
        )


paragraphHeight : Int
paragraphHeight =
    Coord.yRaw (Ui.size (Ui.customTextWrapped Sprite.Small (Units.ui 100) [ sans paragraph ]))


codeHeight : Int
codeHeight =
    Coord.yRaw (Ui.size (Ui.customTextWrapped Sprite.Small (Units.ui 60) [ mono "abcdefghij" ]))


type alias Press =
    { ctrl : Bool, key : Keyboard.Key }


key : Keyboard.Key -> Press
key pressed =
    { ctrl = False, key = pressed }


ctrl : Keyboard.Key -> Press
ctrl pressed =
    { ctrl = True, key = pressed }


{-| The cursor after a Ctrl+click at a point and then these keys.
-}
after : Coord Units.UiPixels -> List Press -> Maybe (TextCursor.Cursor Id)
after point presses =
    Ui.textCursorAt Ui.init point window
        |> Maybe.map
            (\cursor ->
                List.foldl
                    (\press moved ->
                        TextCursor.move { ctrl = press.ctrl } press.key (Ui.placedTexts Ui.init cursor window) moved
                            |> Maybe.withDefault moved
                    )
                    cursor
                    presses
            )


{-| What Ctrl+C copies after a Ctrl+click at the first point and a Ctrl+Shift+click at the second.
-}
copiedBetween : Coord Units.UiPixels -> Coord Units.UiPixels -> Maybe String
copiedBetween from to =
    Ui.textCursorAt Ui.init from window
        |> Maybe.andThen (\cursor -> Ui.textCursorTo Ui.init to cursor window)
        |> Maybe.andThen (\cursor -> TextCursor.copied (Ui.placedTexts Ui.init cursor window) cursor)


{-| The start of the nth item of the list.
-}
item : Int -> Coord Units.UiPixels
item n =
    Coord.xy 1 (line * n + paragraphHeight + codeHeight + 5)


{-| What Ctrl+C copies then.
-}
copiedAfter : Coord Units.UiPixels -> List Press -> Maybe String
copiedAfter point presses =
    after point presses
        |> Maybe.andThen (\cursor -> TextCursor.copied (Ui.placedTexts Ui.init cursor window) cursor)


allCopied : Coord Units.UiPixels -> Maybe String
allCopied point =
    Ui.textCursorAt Ui.init point window
        |> Maybe.andThen
            (\cursor ->
                let
                    texts : Array (TextCursor.Placed Id)
                    texts =
                        Ui.placedTexts Ui.init cursor window
                in
                TextCursor.copied texts (TextCursor.selectAll texts cursor)
            )


items : String
items =
    List.range 1 20 |> List.map (\n -> "Item " ++ String.fromInt n) |> String.join "\n"


suite : Test
suite =
    Test.describe "A cursor in the UI's text"
        [ Test.test "nothing is selected at first"
            (\_ -> copiedAfter (Coord.xy 1 5) [] |> Expect.equal Nothing)
        , Test.test "there is none where there is no text"
            (\_ -> after (Coord.xy 90 5) [] |> Expect.equal Nothing)
        , Test.test "the right arrow selects a character at a time"
            (\_ -> copiedAfter (Coord.xy 1 5) (List.repeat 3 (key Keyboard.ArrowRight)) |> Expect.equal (Just "Tit"))
        , Test.test "the left arrow goes back past the start"
            (\_ ->
                copiedAfter (Coord.xy 1 (line + 5)) (key Keyboard.ArrowRight :: List.repeat 3 (key Keyboard.ArrowLeft))
                    |> Expect.equal (Just "n")
            )
        , Test.test "Ctrl goes by words, and texts beside each other are copied with a space"
            (\_ ->
                copiedAfter
                    (Coord.xy 1 5)
                    [ ctrl Keyboard.ArrowRight, key Keyboard.ArrowRight, ctrl Keyboard.ArrowRight ]
                    |> Expect.equal (Just "Title Open")
            )
        , Test.test "a button's text can be selected too"
            (\_ ->
                let
                    title : Int
                    title =
                        Coord.xRaw (Ui.size (Ui.text "Title"))
                in
                copiedAfter (Coord.xy (title + 11) 5) [ key Keyboard.End ] |> Expect.equal (Just "Open")
            )
        , Test.test "a wrapped text is copied without the line breaks from wrapping"
            (\_ ->
                copiedAfter (Coord.xy 1 (line + 5)) (List.repeat (String.length paragraph) (key Keyboard.ArrowRight))
                    |> Expect.equal (Just paragraph)
            )
        , Test.test "a click on a later line of a wrapped text goes there"
            (\_ ->
                after (Coord.xy 0 (line + line + 5)) [ key Keyboard.Home, ctrl Keyboard.ArrowRight ]
                    |> Maybe.map
                        (\cursor ->
                            List.member
                                (String.slice cursor.start.offset cursor.current.offset paragraph)
                                (String.words paragraph)
                        )
                    |> Expect.equal (Just True)
            )
        , Test.test "down then up comes back"
            (\_ ->
                after
                    (Coord.xy 30 (line + 5))
                    (List.repeat 4 (key Keyboard.ArrowDown) ++ List.repeat 4 (key Keyboard.ArrowUp))
                    |> Maybe.map (\cursor -> cursor.current == cursor.start)
                    |> Expect.equal (Just True)
            )
        , Test.test "down goes one line further on each time, through every text"
            (\_ ->
                let
                    rows : Int
                    rows =
                        (paragraphHeight + codeHeight) // line
                in
                after (Coord.xy 0 5) (List.repeat (rows + 1) (key Keyboard.ArrowDown))
                    |> Maybe.map (\cursor -> cursor.current.string)
                    |> Expect.equal (Just "Item 1")
            )
        , Test.test "the marks code wraps with aren't copied, nor counted"
            (\_ ->
                copiedAfter (Coord.xy 0 (line + paragraphHeight + 5)) (List.repeat 9 (key Keyboard.ArrowRight))
                    |> Expect.equal (Just "abcdefghi")
            )
        , Test.test "everything in the viewport the cursor is in"
            (\_ -> allCopied (Coord.xy 1 (line + paragraphHeight + codeHeight + 5)) |> Expect.equal (Just items))
        , Test.test "everything in the app"
            (\_ ->
                allCopied (Coord.xy 1 5)
                    |> Expect.equal (Just ("Title Open\n" ++ paragraph ++ "\nabcdefghij\n" ++ items))
            )
        , Test.test "Ctrl+Shift+click selects from the cursor to there"
            (\_ ->
                copiedBetween (Coord.xy 0 5) (Coord.xy 0 (line + paragraphHeight + 5))
                    |> Expect.equal (Just ("Title Open\n" ++ paragraph))
            )
        , Test.test "Ctrl+Shift+click before the cursor selects back to there"
            (\_ ->
                copiedBetween (Coord.xy 0 (line + paragraphHeight + 5)) (Coord.xy 0 5)
                    |> Expect.equal (Just ("Title Open\n" ++ paragraph))
            )
        , Test.test "Ctrl+Shift+click within a viewport"
            (\_ -> copiedBetween (item 1) (item 2) |> Expect.equal (Just "Item 1"))
        , Test.test "Ctrl+Shift+click from outside a viewport into it"
            (\_ ->
                copiedBetween (Coord.xy 0 (line + paragraphHeight + 5)) (item 2)
                    |> Expect.equal (Just "abcdefghij\nItem 1")
            )
        , Test.test "Ctrl+Shift+click from inside a viewport out of it"
            (\_ ->
                copiedBetween (item 2) (Coord.xy 0 (line + paragraphHeight + 5))
                    |> Expect.equal (Just "abcdefghij\nItem 1")
            )
        , Test.test "Ctrl+Shift+click where there is no text"
            (\_ -> copiedBetween (Coord.xy 0 5) (Coord.xy 90 5) |> Expect.equal Nothing)
        , Test.test "the cursor and the selection are drawn"
            (\_ ->
                let
                    drawn : Ui.Element Id -> Int
                    drawn element =
                        Ui.view
                            Ui.init
                            (Time.millisToPosix 0)
                            (Units.scaleFor (Coord.x (Coord.xy 1920 0)))
                            False
                            Nothing
                            (Coord.xy 1920 1080)
                            element
                            |> List.length
                in
                after (Coord.xy 1 5) [ key Keyboard.End ]
                    |> Maybe.map (\cursor -> drawn (Ui.withTextCursor Ui.init cursor window) - drawn window)
                    |> Expect.equal (Just 4)
            )
        , Test.test "a line out of sight in a viewport is scrolled to"
            (\_ ->
                case
                    after
                        (Coord.xy 1 (line + paragraphHeight + codeHeight + 5))
                        (List.repeat 9 (key Keyboard.ArrowDown))
                of
                    Just cursor ->
                        TextCursor.shownLine (Ui.placedTexts Ui.init cursor window) cursor
                            |> Expect.equal
                                (Just { id = List, line = { top = 9 * line, bottom = 10 * line, height = 50 } })

                    Nothing ->
                        Expect.fail "no cursor"
            )
        , Test.test "with the mouse and the keyboard, in an app"
            (\_ ->
                let
                    opened : Main.Model
                    opened =
                        send
                            [ HostMessage.Displays
                                [ { id = 33
                                  , name = "eDP-1"
                                  , position = Coord.xy 0 0
                                  , size = Coord.xy 1920 1080
                                  , sizeMm = ( 0, 0 )
                                  , refreshHz = 60
                                  , chosenScale = Nothing
                                  }
                                ]
                            ]
                            Main.persistConfig.init

                    model : Main.Model
                    model =
                        { opened | appDisplays = SeqDict.fromList [ ( UiId.AboutApp, "eDP-1" ) ], showAppList = False }

                    -- Where there is text in the app's window.
                    places : List (Coord Units.DevicePixels)
                    places =
                        List.concatMap
                            (\y -> List.map (\x -> Coord.xy (x * 20) (y * 10)) (List.range 0 95))
                            (List.range 0 107)
                            |> List.filter (\point -> (ctrlClick point model).textCursor /= Nothing)

                    at : Coord Units.DevicePixels
                    at =
                        List.head places |> Maybe.withDefault (Coord.xy 0 0)

                    all : Main.Model
                    all =
                        ctrlClick at model |> send (down 30)

                    allCopied_ : Main.Model
                    allCopied_ =
                        send (down 46) all

                    -- Ctrl+click on the first text, then Ctrl+Shift+click on the last.
                    between : Main.Model
                    between =
                        ctrlClick at model
                            |> send [ HostMessage.Key 42 True False ]
                            |> ctrlClick (List.reverse places |> List.head |> Maybe.withDefault (Coord.xy 0 0))
                            |> send (HostMessage.Key 42 False False :: down 46)
                in
                Expect.all
                    [ \_ -> allCopied_.clipboard |> String.contains "A Linux kernel" |> Expect.equal True
                    , \_ -> allCopied_.textCursor |> Expect.equal Nothing
                    , \_ -> between.clipboard |> String.contains "A Linux kernel" |> Expect.equal True
                    , \_ -> between.textCursor |> Expect.equal Nothing

                    -- With nothing selected, Ctrl+C leaves both as they were.
                    , \_ ->
                        (ctrlClick at model |> send (down 46)).textCursor
                            |> Expect.equal (ctrlClick at model).textCursor
                    , \_ ->
                        (send [ HostMessage.Key 29 False False, HostMessage.Key 1 True False ] all).textCursor
                            |> Expect.equal Nothing
                    , \_ ->
                        (send
                            [ HostMessage.Key 29 False False, HostMessage.Button 0 True, HostMessage.Button 0 False ]
                            all
                        ).textCursor
                            |> Expect.equal Nothing
                    ]
                    ()
            )
        ]


down : Int -> List HostMessage.ToElm
down code =
    [ HostMessage.Key code True False, HostMessage.Key code False False ]


{-| Ctrl is still held afterwards.
-}
ctrlClick : Coord Units.DevicePixels -> Main.Model -> Main.Model
ctrlClick point =
    send
        [ HostMessage.Mouse (Coord.xRaw point) (Coord.yRaw point)
        , HostMessage.Key 29 True False
        , HostMessage.Button 0 True
        , HostMessage.Button 0 False
        ]


send : List HostMessage.ToElm -> Main.Model -> Main.Model
send messages model =
    List.foldl
        (\message acc -> Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) acc |> Tuple.first)
        model
        messages
