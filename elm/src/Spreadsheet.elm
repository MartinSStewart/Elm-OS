module Spreadsheet exposing
    ( Model
    , OutMsg(..)
    , audio
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , rowSpan
    , textInputStyle
    , view
    , windowSizes
    )

{-| A small spreadsheet, 8 columns by 40 rows. Click a cell or move with the arrows, and type
to replace what it holds (Enter or F2 to change it instead). The bar at the top shows what
the selected cell holds. See Spreadsheet.Formula for formulas.

While a formula waits for a cell (after "=", "+", "(" and so on), clicking a cell adds its
name. Brackets still open when you leave a cell are closed.

Delete empties a cell, Ctrl+C, Ctrl+X and Ctrl+V copy, cut and paste one (a pasted formula
names cells as far from it as the original's were), and Ctrl+Z and Ctrl+Y undo and redo.

-}

import App
import Calculator
import Color exposing (Color)
import Coord exposing (Coord)
import Dict exposing (Dict)
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Spreadsheet.Formula
import Spreadsheet.Types
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- What was typed in each cell that isn't empty, by its index.
      cells : Dict Int String
    , selected : Int
    , -- Whether the selected cell is being typed in: what Escape goes back to.
      editing : Maybe (Dict Int String)
    , -- The cells as they were before each change, newest first.
      undo : List (Dict Int String)
    , redo : List (Dict Int String)
    , -- The cell last copied or cut and its text, so pasting it elsewhere moves the cells its
      -- formula names.
      copied : Maybe { cell : Int, text : String }
    }


{-| What the app asks of the OS. Main does what each one says (`spreadsheetApp`).
-}
type OutMsg
    = NoOutMsg
      -- The key was the app's, so it doesn't go to the formula bar.
    | KeyUsed
      -- Show this cell's text in the formula bar, give the cell the focus and scroll to it.
    | Select { cell : Int, text : String }
      -- Put this text in the formula bar and type on there.
    | TypeInBar String
      -- Select, and copy this to the clipboard.
    | Copy { cell : Int, text : String }


init : Model
init =
    { cells = Dict.empty, selected = 0, editing = Nothing, undo = [], redo = [], copied = Nothing }


maxUndo : Int
maxUndo =
    100


source : Int -> Model -> String
source cell model =
    Dict.get cell model.cells |> Maybe.withDefault ""


select : Int -> Model -> ( Model, OutMsg )
select cell model =
    ( { model | selected = cell, editing = Nothing }, Select { cell = cell, text = source cell model } )


{-| Done typing in the selected cell: close the brackets a formula left open.
-}
finishTyping : Model -> Model
finishTyping model =
    case model.editing of
        Just _ ->
            setCell model.selected (Spreadsheet.Formula.closeBrackets (source model.selected model)) model

        Nothing ->
            model


{-| Select the cell this far from the selected one, stopping at the sheet's edges.
-}
move : Int -> Int -> Model -> ( Model, OutMsg )
move right down model =
    let
        column : Int
        column =
            modBy Spreadsheet.Formula.columns model.selected + right

        row : Int
        row =
            model.selected // Spreadsheet.Formula.columns + down
    in
    select
        (Spreadsheet.Formula.indexOf
            (clamp 0 (Spreadsheet.Formula.columns - 1) column)
            (clamp 0 (Spreadsheet.Formula.rows - 1) row)
        )
        (finishTyping model)


{-| Remember the cells as they are, before changing them.
-}
remember : Model -> Model
remember model =
    { model | undo = List.take maxUndo (model.cells :: model.undo), redo = [] }


setCell : Int -> String -> Model -> Model
setCell cell text model =
    { model
        | cells =
            if text == "" then
                Dict.remove cell model.cells

            else
                Dict.insert cell text model.cells
    }


{-| Replace what the selected cell holds, as one change that can be undone.
-}
replace : String -> Model -> Model
replace text model =
    if text == source model.selected model then
        model

    else
        setCell model.selected text (remember model)


{-| What is typed into the selected cell. The first key of an edit is what gets undone to.
-}
typeInCell : String -> Model -> Model
typeInCell text model =
    case model.editing of
        Just _ ->
            setCell model.selected text model

        Nothing ->
            if text == source model.selected model then
                model

            else
                let
                    changed : Model
                    changed =
                        setCell model.selected text (remember model)
                in
                { changed | editing = Just model.cells }


undo : Model -> ( Model, OutMsg )
undo model =
    case model.undo of
        cells :: rest ->
            select model.selected { model | cells = cells, undo = rest, redo = model.cells :: model.redo }

        [] ->
            ( model, KeyUsed )


redo : Model -> ( Model, OutMsg )
redo model =
    case model.redo of
        cells :: rest ->
            select model.selected { model | cells = cells, redo = rest, undo = model.cells :: model.undo }

        [] ->
            ( model, KeyUsed )



-- EVENTS (see App.Handlers)


{-| The window opened.
-}
onAppOpen : App.Event Spreadsheet.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    select model.selected model


{-| The window closed.
-}
onAppClose : App.Event Spreadsheet.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | editing = Nothing }, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| One of the app's elements was clicked.
-}
onClick : App.Event Spreadsheet.Types.UiId -> Spreadsheet.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id model =
    case id of
        Spreadsheet.Types.FormulaBar ->
            ( model, NoOutMsg )

        Spreadsheet.Types.Cell cell ->
            let
                typed : String
                typed =
                    source model.selected model
            in
            -- Clicking a cell while a formula waits for one adds its name to the formula.
            if cell /= model.selected && model.editing /= Nothing && Spreadsheet.Formula.wantsCell typed then
                let
                    text : String
                    text =
                        typed ++ Spreadsheet.Formula.name cell
                in
                ( typeInCell text model, TypeInBar text )

            else
                select cell (finishTyping model)

        Spreadsheet.Types.Rows ->
            ( model, NoOutMsg )

        Spreadsheet.Types.AppFrame ->
            ( model, NoOutMsg )


{-| A key was pressed. With `NoOutMsg` it then goes to the formula bar, if that has the focus.
-}
onKey : String -> App.Event Spreadsheet.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey clipboard event press model =
    if event.alt then
        ( model, NoOutMsg )

    else if event.focus == Just Spreadsheet.Types.FormulaBar then
        barKey event press.key model

    else if event.ctrl then
        gridShortcut clipboard press.key model

    else
        gridKey event press.key model


{-| A key while typing in the formula bar. The box itself takes the rest.
-}
barKey : App.Event Spreadsheet.Types.UiId -> Keyboard.Key -> Model -> ( Model, OutMsg )
barKey event key model =
    case key of
        Keyboard.Enter ->
            move 0
                (if event.shift then
                    -1

                 else
                    1
                )
                model

        Keyboard.Tab ->
            move
                (if event.shift then
                    -1

                 else
                    1
                )
                0
                model

        Keyboard.ArrowUp ->
            move 0 -1 model

        Keyboard.ArrowDown ->
            move 0 1 model

        Keyboard.Escape ->
            case model.editing of
                Just before ->
                    select model.selected { model | cells = before, undo = List.drop 1 model.undo }

                Nothing ->
                    select model.selected model

        _ ->
            ( model, NoOutMsg )


gridShortcut : String -> Keyboard.Key -> Model -> ( Model, OutMsg )
gridShortcut clipboard key model =
    case key of
        Keyboard.Character "z" ->
            undo model

        Keyboard.Character "Z" ->
            redo model

        Keyboard.Character "y" ->
            redo model

        Keyboard.Character "c" ->
            copy model

        Keyboard.Character "x" ->
            let
                ( copiedModel, outMsg ) =
                    copy model
            in
            ( replace "" { copiedModel | editing = Nothing }, outMsg )

        Keyboard.Character "v" ->
            select model.selected (paste clipboard { model | editing = Nothing })

        _ ->
            ( model, NoOutMsg )


copy : Model -> ( Model, OutMsg )
copy model =
    let
        selection : { cell : Int, text : String }
        selection =
            { cell = model.selected, text = source model.selected model }
    in
    ( { model | copied = Just selection }, Copy selection )


{-| Text copied from a cell here has its formula's cells moved as far as it is pasted from
there. Anything else is pasted as it is.
-}
paste : String -> Model -> Model
paste clipboard model =
    let
        text : String
        text =
            String.replace "\n" " " clipboard

        columns : Int
        columns =
            Spreadsheet.Formula.columns
    in
    case model.copied of
        Just from ->
            replace
                (if from.text == clipboard then
                    Spreadsheet.Formula.moved
                        (modBy columns model.selected - modBy columns from.cell)
                        (model.selected // columns - from.cell // columns)
                        text

                 else
                    text
                )
                model

        Nothing ->
            replace text model


gridKey : App.Event Spreadsheet.Types.UiId -> Keyboard.Key -> Model -> ( Model, OutMsg )
gridKey event key model =
    let
        -- Typing on a cell replaces what it holds.
        startTyping : String -> ( Model, OutMsg )
        startTyping text =
            ( typeInCell text { model | editing = Nothing }, TypeInBar text )
    in
    case key of
        Keyboard.ArrowLeft ->
            move -1 0 model

        Keyboard.ArrowRight ->
            move 1 0 model

        Keyboard.ArrowUp ->
            move 0 -1 model

        Keyboard.ArrowDown ->
            move 0 1 model

        Keyboard.Tab ->
            move
                (if event.shift then
                    -1

                 else
                    1
                )
                0
                model

        Keyboard.Home ->
            move (negate Spreadsheet.Formula.columns) 0 model

        Keyboard.End ->
            move Spreadsheet.Formula.columns 0 model

        Keyboard.PageUp ->
            move 0 -10 model

        Keyboard.PageDown ->
            move 0 10 model

        Keyboard.Enter ->
            ( model, TypeInBar (source model.selected model) )

        Keyboard.F2 ->
            ( model, TypeInBar (source model.selected model) )

        Keyboard.Delete ->
            select model.selected (replace "" { model | editing = Nothing })

        Keyboard.Backspace ->
            select model.selected (replace "" { model | editing = Nothing })

        Keyboard.Character text ->
            startTyping text

        Keyboard.Spacebar ->
            startTyping " "

        _ ->
            ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Spreadsheet.Types.UiId -> Spreadsheet.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| The text in the formula bar changed.
-}
onTextInput : App.Event Spreadsheet.Types.UiId -> Spreadsheet.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    case id of
        Spreadsheet.Types.FormulaBar ->
            ( typeInCell text model, NoOutMsg )

        Spreadsheet.Types.Cell _ ->
            ( model, NoOutMsg )

        Spreadsheet.Types.Rows ->
            ( model, NoOutMsg )

        Spreadsheet.Types.AppFrame ->
            ( model, NoOutMsg )



-- VIEW


cellWidth : Int
cellWidth =
    80


rowHeaderWidth : Int
rowHeaderWidth =
    32


{-| How tall a cell is: a line of text and the padding around it.
-}
cellHeight : Int
cellHeight =
    Coord.yRaw (Sprite.textSize App.bodySize App.sans " ") + 4


{-| The window's inside: the row numbers, the cells and the scroll bar.
-}
gridWidth : Int
gridWidth =
    rowHeaderWidth + Spreadsheet.Formula.columns * cellWidth + 12


{-| What the window takes up above the rows.
-}
aboveRows : Int
aboveRows =
    124


{-| Where a cell's row is in the scrolled rows, for Ui.scrollToShow.
-}
rowSpan : Coord Units.UiPixels -> Int -> { top : Int, bottom : Int, height : Int }
rowSpan windowSize cell =
    let
        top : Int
        top =
            cell // Spreadsheet.Formula.columns * cellHeight
    in
    { top = top, bottom = top + cellHeight, height = rowsHeight windowSize }


rowsHeight : Coord Units.UiPixels -> Int
rowsHeight windowSize =
    max cellHeight (Coord.yRaw windowSize - aboveRows)


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen ]


{-| How the formula bar looks (Main reads it to select text with the mouse).
-}
textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui (gridWidth - 56), masked = False }


view : Coord Units.UiPixels -> Model -> Ui.Element UiId
view windowSize model =
    let
        values : Dict Int Spreadsheet.Formula.Value
        values =
            Spreadsheet.Formula.evaluate model.cells
    in
    App.smallWindow
        { id = UiId.Spreadsheet Spreadsheet.Types.AppFrame, title = "Spreadsheet", size = windowSize }
        (\_ ->
            Ui.column
                4
                [ Ui.row
                    8
                    [ Ui.left (Units.ui 40) (Ui.text (Spreadsheet.Formula.name model.selected))
                    , Ui.textInput
                        { id = UiId.Spreadsheet Spreadsheet.Types.FormulaBar, style = textInputStyle, isValid = True }
                    ]
                , statusLine values model
                , Ui.row 0
                    (Ui.left (Units.ui rowHeaderWidth) (Ui.text " ")
                        :: List.map
                            (\column -> centred cellWidth (Spreadsheet.Formula.columnName column))
                            (List.range 0 (Spreadsheet.Formula.columns - 1))
                    )
                , Ui.viewport
                    { id = UiId.Spreadsheet Spreadsheet.Types.Rows
                    , viewportHeight = Units.ui (rowsHeight windowSize)
                    }
                    (Ui.column 0
                        (List.map (rowView values model) (List.range 0 (Spreadsheet.Formula.rows - 1)))
                    )
                ]
        )


{-| What is wrong with the selected cell, or else its value if it is a formula.
-}
statusLine : Dict Int Spreadsheet.Formula.Value -> Model -> Ui.Element UiId
statusLine values model =
    let
        ( text, color ) =
            case Dict.get model.selected values of
                Just (Spreadsheet.Formula.Failed error) ->
                    ( Spreadsheet.Formula.message error, Color.errorColor )

                Just (Spreadsheet.Formula.Number number) ->
                    ( if String.startsWith "=" (source model.selected model) then
                        "= " ++ Calculator.format number

                      else
                        " "
                    , Color.dimTextColor
                    )

                Just (Spreadsheet.Formula.Words _) ->
                    ( " ", Color.dimTextColor )

                Just Spreadsheet.Formula.Blank ->
                    ( " ", Color.dimTextColor )

                Nothing ->
                    ( " ", Color.dimTextColor )
    in
    Ui.colorText color (Sprite.ellipsis App.bodySize App.sans (Units.ui gridWidth) text)


centred : Int -> String -> Ui.Element UiId
centred width text =
    Ui.center
        { size = Coord.xy width 18 }
        (Ui.colorText Color.dimTextColor text)


rowView : Dict Int Spreadsheet.Formula.Value -> Model -> Int -> Ui.Element UiId
rowView values model row =
    Ui.row 0
        (Ui.center
            { size = Coord.xy rowHeaderWidth cellHeight }
            (Ui.colorText Color.dimTextColor (String.fromInt (row + 1)))
            :: List.map
                (\column -> cellView values model (Spreadsheet.Formula.indexOf column row))
                (List.range 0 (Spreadsheet.Formula.columns - 1))
        )


cellView : Dict Int Spreadsheet.Formula.Value -> Model -> Int -> Ui.Element UiId
cellView values model cell =
    let
        selected : Bool
        selected =
            cell == model.selected

        inner : Int
        inner =
            cellWidth - 8

        fit : String -> String
        fit text =
            Sprite.ellipsis App.bodySize App.sans (Units.ui inner) text

        leftText : Color -> String -> Ui.Element UiId
        leftText color text =
            Ui.left (Units.ui inner) (Ui.colorText color (fit text))

        rightText : String -> Ui.Element UiId
        rightText text =
            Ui.right { width = Units.ui inner } (Ui.text (fit text))

        content : Ui.Element UiId
        content =
            if selected && model.editing /= Nothing then
                leftText Color.textColor (source cell model)

            else
                case Dict.get cell values of
                    Just (Spreadsheet.Formula.Number number) ->
                        rightText (Calculator.format number)

                    Just (Spreadsheet.Formula.Words words) ->
                        leftText Color.textColor words

                    Just (Spreadsheet.Formula.Failed error) ->
                        leftText Color.errorColor (Spreadsheet.Formula.shortCode error)

                    Just Spreadsheet.Formula.Blank ->
                        leftText Color.textColor " "

                    Nothing ->
                        leftText Color.textColor " "

        style : Ui.Style
        style =
            if selected then
                Ui.BorderAndFill { borderWidth = 2, borderColor = Color.focusedUiColor, fillColor = Color.fillColor2 }

            else
                Ui.BorderAndFill { borderWidth = 1, borderColor = Color.outlineColor, fillColor = Color.fillColor }
    in
    Ui.customButton
        { id = UiId.Spreadsheet (Spreadsheet.Types.Cell cell)
        , pad = { left = 4, right = 4, top = 2, bottom = 2 }
        , inFront = []
        , style = style
        , borderAndFillFocus = style
        }
        content
