module Calculator exposing
    ( Entry(..)
    , Model
    , OutMsg(..)
    , audio
    , display
    , expression
    , format
    , fromKeyboard
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , press
    , view
    , windowSizes
    )

{-| A basic calculator: digits, a decimal point, + − × ÷, ±, delete, clear and equals.

It works like a pocket calculator, one operation at a time: 2 + 3 × 4 = is (2 + 3) × 4 = 20.
Pressing = again repeats the last operation (2 + 3 = = gives 8).

Numbers are Floats, shown with at most 12 significant digits, so 0.1 + 0.2 shows 0.3.
Very big or very small results are shown like 1.5e15.

The Model is plain data (no functions), like the rest of Elm OS's model.

-}

import App
import Calculator.Types
import Color
import Coord exposing (Coord)
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity
import Sprite
import Ui
import UiId exposing (UiId)
import Units



-- MODEL


type alias Model =
    { entry : Entry

    -- The number and operator waiting for the second number, as in "12 +".
    , pending : Maybe ( Float, Calculator.Types.Operator )

    -- The last operation and its second number, for pressing = again.
    , repeat : Maybe ( Calculator.Types.Operator, Float )
    }


type Entry
    = -- What is being typed, as typed: "0", "12.", "-0.5"
      Typed String
      -- A number the calculator worked out (or the first number, just after an
      -- operator). The next digit starts a new number instead of adding to it.
    | Shown Float
      -- Divided by zero, or a number too big for a Float: only digits and C do anything.
    | Error


init : Model
init =
    { entry = Typed "0", pending = Nothing, repeat = Nothing }


{-| How many digits can be typed into one number.
-}
maxDigits : Int
maxDigits =
    12



-- UPDATE


press : Calculator.Types.Key -> Model -> Model
press key model =
    case key of
        Calculator.Types.Digit d ->
            { model
                | entry = Typed (typeDigit d model.entry)
                , pending = whenNotError model
                , repeat = Nothing
            }

        Calculator.Types.Point ->
            { model
                | entry =
                    case model.entry of
                        Typed text ->
                            if String.contains "." text || digitCount text >= maxDigits then
                                Typed text

                            else
                                Typed (text ++ ".")

                        Shown _ ->
                            Typed "0."

                        Error ->
                            Typed "0."
                , pending = whenNotError model
                , repeat = Nothing
            }

        Calculator.Types.Operator operator ->
            case model.entry of
                Error ->
                    model

                Shown first ->
                    case model.pending of
                        Just _ ->
                            -- Pressed one operator after another: the last one counts.
                            { model | pending = Just ( first, operator ), repeat = Nothing }

                        Nothing ->
                            startOperation operator model

                Typed _ ->
                    case model.pending of
                        Just ( first, previous ) ->
                            case apply previous first (value model.entry) of
                                Just result ->
                                    { model
                                        | entry = Shown result
                                        , pending = Just ( result, operator )
                                        , repeat = Nothing
                                    }

                                Nothing ->
                                    { model | entry = Error, pending = Nothing, repeat = Nothing }

                        Nothing ->
                            startOperation operator model

        Calculator.Types.Equals ->
            case model.entry of
                Error ->
                    model

                Shown _ ->
                    equals model

                Typed _ ->
                    equals model

        Calculator.Types.Negate ->
            case model.entry of
                Typed text ->
                    { model
                        | entry =
                            Typed
                                (if String.startsWith "-" text then
                                    String.dropLeft 1 text

                                 else
                                    "-" ++ text
                                )
                    }

                Shown number ->
                    { model | entry = Shown -number }

                Error ->
                    model

        Calculator.Types.Backspace ->
            case model.entry of
                Typed text ->
                    let
                        shorter =
                            String.dropRight 1 text
                    in
                    { model
                        | entry =
                            if shorter == "" || shorter == "-" then
                                Typed "0"

                            else
                                Typed shorter
                    }

                Shown _ ->
                    model

                Error ->
                    init

        Calculator.Types.Clear ->
            init


{-| The pending operation stays, unless the calculator is showing an error.
-}
whenNotError : Model -> Maybe ( Float, Calculator.Types.Operator )
whenNotError model =
    if model.entry == Error then
        Nothing

    else
        model.pending


typeDigit : Int -> Entry -> String
typeDigit d entry =
    let
        digit =
            String.fromInt (clamp 0 9 d)
    in
    case entry of
        Typed "0" ->
            digit

        Typed "-0" ->
            "-" ++ digit

        Typed text ->
            if digitCount text >= maxDigits then
                text

            else
                text ++ digit

        Shown _ ->
            digit

        Error ->
            digit


digitCount : String -> Int
digitCount text =
    String.filter Char.isDigit text |> String.length


{-| An operator pressed with no operation pending: the number shown is its first number.
-}
startOperation : Calculator.Types.Operator -> Model -> Model
startOperation operator model =
    { model
        | entry = Shown (value model.entry)
        , pending = Just ( value model.entry, operator )
        , repeat = Nothing
    }


{-| Equals when the entry isn't an error: finish the pending operation, or else repeat the last one.
-}
equals : Model -> Model
equals model =
    case model.pending of
        Just ( first, operator ) ->
            let
                second =
                    value model.entry
            in
            { entry = apply operator first second |> Maybe.map Shown |> Maybe.withDefault Error
            , pending = Nothing
            , repeat = Just ( operator, second )
            }

        Nothing ->
            case model.repeat of
                Just ( operator, second ) ->
                    { model
                        | entry =
                            apply operator (value model.entry) second
                                |> Maybe.map Shown
                                |> Maybe.withDefault Error
                    }

                Nothing ->
                    { model | entry = Shown (value model.entry) }


value : Entry -> Float
value entry =
    case entry of
        Typed text ->
            -- "12." is 12, and String.toFloat doesn't have to know that.
            (if String.endsWith "." text then
                String.dropRight 1 text

             else
                text
            )
                |> String.toFloat
                |> Maybe.withDefault 0

        Shown number ->
            number

        Error ->
            0


{-| Nothing for dividing by zero, or a result too big for a Float.
-}
apply : Calculator.Types.Operator -> Float -> Float -> Maybe Float
apply operator a b =
    let
        result =
            case operator of
                Calculator.Types.Add ->
                    a + b

                Calculator.Types.Subtract ->
                    a - b

                Calculator.Types.Multiply ->
                    a * b

                Calculator.Types.Divide ->
                    a / b
    in
    if (operator == Calculator.Types.Divide && b == 0) || isNaN result || isInfinite result then
        Nothing

    else
        Just result



-- SHOWING NUMBERS


{-| What the big line of the display says.
-}
display : Model -> String
display model =
    case model.entry of
        Typed text ->
            text

        Shown number ->
            format number

        Error ->
            "Error"


{-| The small line above it: the number and operator waiting for a second number.
-}
expression : Model -> String
expression model =
    case model.pending of
        Just ( first, operator ) ->
            format first ++ " " ++ operatorSymbol operator

        Nothing ->
            ""


operatorSymbol : Calculator.Types.Operator -> String
operatorSymbol operator =
    case operator of
        Calculator.Types.Add ->
            "+"

        Calculator.Types.Subtract ->
            "-"

        Calculator.Types.Multiply ->
            "×"

        Calculator.Types.Divide ->
            "÷"


{-| A number with at most 12 significant digits and no trailing zeros: 0.1 + 0.2 is "0.3".
Numbers from a trillion up, and below a millionth, are in scientific notation ("1.5e15").

This builds the digits from a rounded Int with String.fromInt, rather than using
String.fromFloat, whose output differs between Elm's JavaScript backend and eco.

-}
format : Float -> String
format number =
    let
        magnitude =
            abs number

        sign =
            if number < 0 then
                "-"

            else
                ""
    in
    if isNaN number || isInfinite number then
        "Error"

    else if magnitude < 1.0e-290 then
        "0"

    else if magnitude >= 999999999999.5 || magnitude < 1.0e-6 then
        sign ++ scientific magnitude

    else
        let
            decimals =
                max 0 (11 - exponentOf magnitude)

            digits =
                round (magnitude * 10 ^ toFloat decimals)
                    |> String.fromInt
                    |> String.padLeft (decimals + 1) '0'

            whole =
                String.dropRight decimals digits

            fraction =
                String.right decimals digits |> trimZeros
        in
        if whole == "0" && fraction == "" then
            "0"

        else if fraction == "" then
            sign ++ whole

        else
            sign ++ whole ++ "." ++ fraction


scientific : Float -> String
scientific magnitude =
    let
        exponent =
            exponentOf magnitude

        -- 12 digits: the magnitude times 10^(11 - exponent), rounded.
        shift =
            11 - exponent

        scaled =
            if shift >= 0 then
                magnitude * 10 ^ toFloat shift

            else
                magnitude / 10 ^ toFloat -shift

        ( mantissa, exponent2 ) =
            if round scaled >= 10 ^ 12 then
                ( round (scaled / 10), exponent + 1 )

            else
                ( round scaled, exponent )

        digits =
            String.fromInt mantissa

        fraction =
            String.dropLeft 1 digits |> trimZeros
    in
    String.left 1 digits
        ++ (if fraction == "" then
                ""

            else
                "." ++ fraction
           )
        ++ "e"
        ++ String.fromInt exponent2


{-| The power of ten of a positive number's first digit: 2 for 123.4, -1 for 0.05.
-}
exponentOf : Float -> Int
exponentOf magnitude =
    let
        guess =
            floor (logBase 10 magnitude)
    in
    -- logBase can be a little off near powers of ten.
    if 10 ^ toFloat guess > magnitude then
        guess - 1

    else if 10 ^ toFloat (guess + 1) <= magnitude then
        guess + 1

    else
        guess


trimZeros : String -> String
trimZeros text =
    if String.endsWith "0" text then
        trimZeros (String.dropRight 1 text)

    else
        text



-- KEYBOARD


{-| The calculator key a keyboard key presses, if any. Enter and = are equals, Escape
and c clear, x is ×, and the number pad works too.
-}
fromKeyboard : Keyboard.Key -> Maybe Calculator.Types.Key
fromKeyboard key =
    case key of
        Keyboard.Character character ->
            case character of
                "+" ->
                    Just (Calculator.Types.Operator Calculator.Types.Add)

                "-" ->
                    Just (Calculator.Types.Operator Calculator.Types.Subtract)

                "*" ->
                    Just (Calculator.Types.Operator Calculator.Types.Multiply)

                "x" ->
                    Just (Calculator.Types.Operator Calculator.Types.Multiply)

                "X" ->
                    Just (Calculator.Types.Operator Calculator.Types.Multiply)

                "/" ->
                    Just (Calculator.Types.Operator Calculator.Types.Divide)

                "." ->
                    Just Calculator.Types.Point

                "," ->
                    Just Calculator.Types.Point

                "=" ->
                    Just Calculator.Types.Equals

                "c" ->
                    Just Calculator.Types.Clear

                "C" ->
                    Just Calculator.Types.Clear

                _ ->
                    String.toInt character |> Maybe.map Calculator.Types.Digit

        Keyboard.Enter ->
            Just Calculator.Types.Equals

        Keyboard.Escape ->
            Just Calculator.Types.Clear

        Keyboard.Delete ->
            Just Calculator.Types.Clear

        Keyboard.Backspace ->
            Just Calculator.Types.Backspace

        _ ->
            Nothing



-- VIEW


gap : Int
gap =
    4


sans : Sprite.Font
sans =
    Sprite.Sans Sprite.Regular


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.EighthScreen []


{-| What the calculator asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- Keys go to the calculator.
      TakeFocus
    | -- Put this on the clipboard.
      Copy String


{-| The window opened: keys go to it.
-}
onAppOpen : App.Event Calculator.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, TakeFocus )


onAppClose : App.Event Calculator.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event Calculator.Types.UiId -> Calculator.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id model =
    case id of
        Calculator.Types.KeyButton key ->
            ( press key model, NoOutMsg )

        Calculator.Types.Panel ->
            ( model, NoOutMsg )


{-| The keys of the calculator's buttons press them. Only Backspace repeats. Ctrl+C copies
the number shown and Ctrl+V types the one on the `clipboard`.
-}
onKey : String -> App.Event Calculator.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey clipboard event { key, repeat } model =
    if event.ctrl then
        case key of
            Keyboard.Character "c" ->
                if model.entry == Error then
                    ( model, NoOutMsg )

                else
                    ( model, Copy (display model) )

            Keyboard.Character "v" ->
                ( paste clipboard model, NoOutMsg )

            _ ->
                ( model, NoOutMsg )

    else
        pressKey key repeat model


pressKey : Keyboard.Key -> Bool -> Model -> ( Model, OutMsg )
pressKey key repeat model =
    case fromKeyboard key of
        Just key2 ->
            if repeat && key2 /= Calculator.Types.Backspace then
                ( model, NoOutMsg )

            else
                ( press key2 model, NoOutMsg )

        Nothing ->
            ( model, NoOutMsg )


{-| Types the number that `text` is, in place of the one being typed. Nothing happens if it
isn't one.
-}
paste : String -> Model -> Model
paste text model =
    case numberIn text of
        Just digits ->
            { model | entry = Typed digits, pending = whenNotError model, repeat = Nothing }

        Nothing ->
            model


{-| A number as people write them, the way Elm does: "1,234.5" and "1 234.5" are "1234.5",
and "3,75" is "3.75".
-}
numberIn : String -> Maybe String
numberIn text =
    let
        compact : String
        compact =
            String.words text |> String.concat

        digits : String
        digits =
            case String.split "," compact of
                [ whole, fraction ] ->
                    if String.contains "." fraction || String.length fraction == 3 then
                        whole ++ fraction

                    else
                        whole ++ "." ++ fraction

                parts ->
                    String.concat parts
    in
    if String.any Char.isDigit digits then
        String.toFloat digits
            |> Maybe.andThen
                (\float ->
                    if isInfinite float || isNaN float then
                        Nothing

                    else
                        Just digits
                )

    else
        Nothing


{-| There are no sliders to move.
-}
onSlide : App.Event Calculator.Types.UiId -> Calculator.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Calculator.Types.UiId -> Calculator.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


{-| The calculator's App. `focused` when keys go to it: then its display has the
focus colour around it.
-}
view : Bool -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view focused windowSize model =
    Ui.elWithId (UiId.Calculator Calculator.Types.Panel)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (App.smallWindow
            { title = "Calculator", size = windowSize }
            (\size ->
                let
                    number : Ui.Element UiId
                    number =
                        displayBox focused (Coord.xRaw size) model
                in
                Ui.column gap
                    (number :: keypad (size |> Coord.minus (Coord.xy 0 (Coord.yRaw (Ui.size number) + gap))) model)
            )
        )


{-| What is typed or worked out so far, this wide.
-}
displayBox : Bool -> Int -> Model -> Ui.Element UiId
displayBox focused width model =
    let
        displayPadding =
            6

        inner =
            width - 2 * displayPadding

        line fontSize color text =
            Ui.topRight { size = Coord.xy inner (Quantity.unwrap (Sprite.lineHeight fontSize)) }
                (Ui.customText
                    fontSize
                    [ { text = text, color = color, font = sans, decorations = [], link = Nothing } ]
                )

        big =
            display model

        bigLine =
            if Coord.xRaw (Sprite.textSize Sprite.Big sans big) <= inner then
                line Sprite.Big Color.textColor big

            else
                line Sprite.Small Color.textColor (Sprite.ellipsis Sprite.Small sans (Units.ui inner) big)
    in
    Ui.el
        { pad = Ui.padXY displayPadding 4
        , style =
            Ui.BorderAndFill
                { borderWidth = 2
                , borderColor =
                    if focused then
                        Color.focusedUiColor

                    else
                        Color.outlineColor
                , fillColor = Color.fillColor3
                }
        }
        (Ui.column 0 [ line Sprite.Small Color.dimTextColor (expression model), bigLine ])


keys : List (List ( Calculator.Types.Key, String, Int ))
keys =
    [ [ ( Calculator.Types.Clear, "C", 1 ), ( Calculator.Types.Negate, "±", 1 ), ( Calculator.Types.Backspace, "Del", 1 ), ( Calculator.Types.Operator Calculator.Types.Divide, "÷", 1 ) ]
    , [ ( Calculator.Types.Digit 7, "7", 1 ), ( Calculator.Types.Digit 8, "8", 1 ), ( Calculator.Types.Digit 9, "9", 1 ), ( Calculator.Types.Operator Calculator.Types.Multiply, "×", 1 ) ]
    , [ ( Calculator.Types.Digit 4, "4", 1 ), ( Calculator.Types.Digit 5, "5", 1 ), ( Calculator.Types.Digit 6, "6", 1 ), ( Calculator.Types.Operator Calculator.Types.Subtract, "-", 1 ) ]
    , [ ( Calculator.Types.Digit 1, "1", 1 ), ( Calculator.Types.Digit 2, "2", 1 ), ( Calculator.Types.Digit 3, "3", 1 ), ( Calculator.Types.Operator Calculator.Types.Add, "+", 1 ) ]
    , [ ( Calculator.Types.Digit 0, "0", 2 ), ( Calculator.Types.Point, ".", 1 ), ( Calculator.Types.Equals, "=", 1 ) ]
    ]


{-| The rows of buttons, sharing this much room evenly.
-}
keypad : Coord Units.UiPixels -> Model -> List (Ui.Element UiId)
keypad size model =
    let
        rows : Int
        rows =
            List.length keys

        -- A row has four columns.
        buttonSize : Coord Units.UiPixels
        buttonSize =
            Coord.xy
                ((Coord.xRaw size - 3 * gap) // 4)
                ((Coord.yRaw size - (rows - 1) * gap) // rows)
    in
    List.map (keyRow buttonSize model) keys


{-| A row of buttons; the third number is how many columns a button spans.
-}
keyRow : Coord Units.UiPixels -> Model -> List ( Calculator.Types.Key, String, Int ) -> Ui.Element UiId
keyRow buttonSize model row =
    Ui.row
        gap
        (List.map
            (\( key, label, columns ) ->
                let
                    size =
                        Coord.xy
                            (columns * Coord.xRaw buttonSize + (columns - 1) * gap)
                            (Coord.yRaw buttonSize)

                    fontSize =
                        if String.length label > 1 then
                            Sprite.Small

                        else
                            Sprite.Big
                in
                Ui.selectableButton
                    { id = UiId.Calculator (Calculator.Types.KeyButton key), pad = Ui.noPadding }
                    (isPendingOperator model key)
                    (Ui.center
                        { size = size }
                        (Ui.customText
                            fontSize
                            [ { text = label, color = Color.textColor, font = sans, decorations = [], link = Nothing } ]
                        )
                    )
            )
            row
        )


{-| An operator button stays lit from when it's pressed until the second number is typed.
-}
isPendingOperator : Model -> Calculator.Types.Key -> Bool
isPendingOperator model key =
    case key of
        Calculator.Types.Operator operator ->
            case model.entry of
                Shown _ ->
                    case model.pending of
                        Just ( _, pending ) ->
                            operator == pending

                        Nothing ->
                            False

                Typed _ ->
                    False

                Error ->
                    False

        Calculator.Types.Digit _ ->
            False

        Calculator.Types.Point ->
            False

        Calculator.Types.Equals ->
            False

        Calculator.Types.Negate ->
            False

        Calculator.Types.Backspace ->
            False

        Calculator.Types.Clear ->
            False
