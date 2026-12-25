module TicTacToe exposing
    ( Mark(..)
    , Model
    , OutMsg(..)
    , Status(..)
    , audio
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , press
    , status
    , view
    , windowSizes
    )

{-| Noughts and crosses for two people on one computer. X starts. Click a square to
place your mark there, and click New game to clear the board.

The board is a list of nine squares, top row first, each empty or holding a mark.

-}

import App
import Color
import Coord exposing (Coord)
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Sprite
import TicTacToe.Types
import Ui
import UiId exposing (UiId)
import Units


type Mark
    = X
    | O


type alias Model =
    { squares : List (Maybe Mark)
    , next : Mark
    }


type Status
    = Playing
    | Won Mark (List Int)
    | Draw


init : Model
init =
    { squares = List.repeat 9 Nothing
    , next = X
    }


{-| The squares of each line of three: rows, columns, then diagonals.
-}
lines : List (List Int)
lines =
    [ [ 0, 1, 2 ]
    , [ 3, 4, 5 ]
    , [ 6, 7, 8 ]
    , [ 0, 3, 6 ]
    , [ 1, 4, 7 ]
    , [ 2, 5, 8 ]
    , [ 0, 4, 8 ]
    , [ 2, 4, 6 ]
    ]


{-| Who has won, or whether the board is full, or whether the game goes on.
-}
status : Model -> Status
status model =
    case List.filterMap (winOf model) lines of
        ( mark, squares ) :: _ ->
            Won mark squares

        [] ->
            if List.all (\square -> square /= Nothing) model.squares then
                Draw

            else
                Playing


{-| The mark and the squares of a line that is all one mark, if it is.
-}
winOf : Model -> List Int -> Maybe ( Mark, List Int )
winOf model line =
    case List.filterMap (\i -> squareAt i model) line of
        [ a, b, c ] ->
            if a == b && b == c then
                Just ( a, line )

            else
                Nothing

        _ ->
            Nothing


squareAt : Int -> Model -> Maybe Mark
squareAt i model =
    List.drop i model.squares
        |> List.head
        |> Maybe.andThen identity


{-| Place the next mark on square `i`, if the game goes on and the square is empty.
-}
press : Int -> Model -> Model
press i model =
    case status model of
        Playing ->
            case List.drop i model.squares |> List.head of
                Just Nothing ->
                    { squares =
                        List.indexedMap
                            (\j square ->
                                if j == i then
                                    Just model.next

                                else
                                    square
                            )
                            model.squares
                    , next = other model.next
                    }

                Just (Just _) ->
                    model

                Nothing ->
                    model

        Won _ _ ->
            model

        Draw ->
            model


other : Mark -> Mark
other mark =
    case mark of
        X ->
            O

        O ->
            X



-- VIEW


gap : Int
gap =
    4


sans : Sprite.Font
sans =
    Sprite.Sans Sprite.Regular


{-| What the game asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- The game's window has the focus.
      TakeFocus


{-| The window opened.
-}
onAppOpen : App.Event TicTacToe.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, TakeFocus )


{-| The window closed.
-}
onAppClose : App.Event TicTacToe.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event TicTacToe.Types.UiId -> TicTacToe.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id model =
    case id of
        TicTacToe.Types.NewGameButton ->
            ( init, NoOutMsg )

        TicTacToe.Types.Square i ->
            ( press i model, NoOutMsg )

        TicTacToe.Types.Panel ->
            ( model, NoOutMsg )


{-| The digits are the squares, laid out as on the number pad (7 is the top left one), and
Enter starts a new game.
-}
onKey : App.Event TicTacToe.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event { key, repeat } model =
    if event.ctrl || repeat then
        ( model, NoOutMsg )

    else
        case key of
            Keyboard.Character character ->
                case String.toInt character |> Maybe.andThen squareOfDigit of
                    Just i ->
                        ( press i model, NoOutMsg )

                    Nothing ->
                        ( model, NoOutMsg )

            Keyboard.Enter ->
                ( init, NoOutMsg )

            _ ->
                ( model, NoOutMsg )


squareOfDigit : Int -> Maybe Int
squareOfDigit digit =
    if digit >= 1 && digit <= 9 then
        -- 789 are the top row, 0 to 2.
        Just (3 * (2 - (digit - 1) // 3) + modBy 3 (digit - 1))

    else
        Nothing


{-| There are no sliders to move.
-}
onSlide : App.Event TicTacToe.Types.UiId -> TicTacToe.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event TicTacToe.Types.UiId -> TicTacToe.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


{-| The game's window: its title, what to do next, the board and a button to start again.
-}
view : Coord Units.UiPixels -> Model -> Ui.Element UiId
view windowSize model =
    Ui.elWithId
        (UiId.TicTacToe TicTacToe.Types.Panel)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (App.smallWindow
            { title = "Tic Tac Toe", size = windowSize }
            (\size ->
                let
                    newGame : Ui.Element UiId
                    newGame =
                        Ui.button
                            { id = UiId.TicTacToe TicTacToe.Types.NewGameButton, pad = Ui.padXY 8 3 }
                            (Ui.text "New game")

                    text : Ui.Element UiId
                    text =
                        Ui.text (message model)

                    -- The board is square, and as big as there is room for.
                    squareSize : Int
                    squareSize =
                        (min
                            (Coord.xRaw size)
                            (Coord.yRaw size - Coord.yRaw (Ui.size text) - Coord.yRaw (Ui.size newGame) - 2 * gap)
                            - (2 * gap)
                        )
                            // 3
                in
                Ui.column gap
                    [ text
                    , Ui.column gap (List.map (boardRow squareSize model) [ [ 0, 1, 2 ], [ 3, 4, 5 ], [ 6, 7, 8 ] ])
                    , newGame
                    ]
            )
        )


message : Model -> String
message model =
    case status model of
        Playing ->
            markName model.next ++ " to play"

        Won mark _ ->
            markName mark ++ " wins!"

        Draw ->
            "A draw"


markName : Mark -> String
markName mark =
    case mark of
        X ->
            "X"

        O ->
            "O"


boardRow : Int -> Model -> List Int -> Ui.Element UiId
boardRow squareSize model row =
    Ui.row gap (List.map (squareView squareSize model) row)


squareView : Int -> Model -> Int -> Ui.Element UiId
squareView squareSize model i =
    let
        ( label, color ) =
            case squareAt i model of
                Just X ->
                    ( markName X, Color.linkColor )

                Just O ->
                    ( markName O, Color.codeExposedVariantsColor )

                Nothing ->
                    ( "", Color.textColor )

        -- The squares of the winning line stay lit.
        isWinning =
            case status model of
                Won _ squares ->
                    List.member i squares

                Playing ->
                    False

                Draw ->
                    False
    in
    Ui.selectableButton { id = UiId.TicTacToe (TicTacToe.Types.Square i), pad = Ui.noPadding }
        isWinning
        (Ui.center
            { size = Coord.xy squareSize squareSize }
            (Ui.customText
                Sprite.Big
                [ { text = label, color = color, font = sans, decorations = [], link = Nothing } ]
            )
        )


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.EighthScreen []
