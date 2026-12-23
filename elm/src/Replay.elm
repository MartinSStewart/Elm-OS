module Replay exposing
    ( Model
    , OutMsg(..)
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , view
    , windowSizes
    )

{-| The Replay app: the msgs the program got in the last minute or so (MsgHistory.elm), and what
each one changed in the Model.

Picking a msg stops the recording, so that the list holds still and the msg isn't forgotten while
it is looked at. The rest of the OS goes on as usual.

-}

import App
import Color exposing (Color)
import Coord exposing (Coord)
import Inspect
import Layout
import MsgHistory exposing (MsgHistory)
import Nonempty exposing (Nonempty(..))
import Replay.Types
import Set exposing (Set)
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units


{-| What the app remembers, also after a restart (when the msgs are gone).
-}
type alias Model =
    { -- The msg shown, by its number, while nothing is recorded.
      selected : Maybe Int

    -- Whether the list has the frames, mouse moves and the like.
    , showRoutine : Bool

    -- The values shown open, by their paths.
    , expanded : Set (List Int)
    }


{-| What the app asks of the OS. Main does what each one says (`replayApp`).
-}
type OutMsg
    = NoOutMsg
    | SetRecording Bool


init : Model
init =
    { selected = Nothing, showRoutine = False, expanded = Set.empty }



-- EVENTS (see App.Handlers)


onAppOpen : App.Event Replay.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| The window closed: recording goes on, so there is something to see when it opens again.
-}
onAppClose : App.Event Replay.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | selected = Nothing, expanded = Set.empty }, SetRecording True )


onClick : App.Event Replay.Types.UiId -> Replay.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id model =
    case id of
        Replay.Types.MsgsViewport ->
            ( model, NoOutMsg )

        Replay.Types.MsgButton number ->
            ( { model | selected = Just number, expanded = Set.empty }, SetRecording False )

        Replay.Types.ShowRoutineCheckbox ->
            ( { model | showRoutine = not model.showRoutine }, NoOutMsg )

        Replay.Types.RecordButton ->
            ( { model | selected = Nothing, expanded = Set.empty }, SetRecording True )

        Replay.Types.DetailsViewport ->
            ( model, NoOutMsg )

        Replay.Types.ValueButton path ->
            ( { model
                | expanded =
                    if Set.member path model.expanded then
                        Set.remove path model.expanded

                    else
                        Set.insert path model.expanded
              }
            , NoOutMsg
            )


onKey : App.Event Replay.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Replay.Types.UiId -> Replay.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Replay.Types.UiId -> Replay.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen ]


{-| How many msgs the list has.
-}
listLength : Int
listLength =
    200


listWidth : Int
listWidth =
    320


small : Ui.Padding
small =
    Ui.padXY 6 3


view : MsgHistory -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view history size model =
    let
        isRecording : Bool
        isRecording =
            MsgHistory.isRecording history
    in
    App.smallWindow2
        { title = "Replay" }
        (\target ->
            Ui.rowFromLeft 12
                [ \listTarget ->
                    Ui.columnFromTop 6
                        [ Ui.fixed2 (controls isRecording model)
                        , Ui.viewport2 (UiId.Replay Replay.Types.MsgsViewport) (Ui.fixed2 (msgList history isRecording model))
                        ]
                        { listTarget | width = Just listWidth }
                , Ui.viewport2 (UiId.Replay Replay.Types.DetailsViewport) (Ui.fixed2 (details history isRecording (Coord.xRaw size - listWidth - 60) model))
                ]
                target
        )
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


controls : Bool -> Model -> Ui.Element UiId
controls isRecording model =
    Ui.column 4
        [ if isRecording then
            Ui.el { pad = Ui.padXY 0 3, style = Ui.NoBorderOrFill } (Ui.colorText Color.dimTextColor "Recording. Click a msg to look at it.")

          else
            Ui.button { id = UiId.Replay Replay.Types.RecordButton, pad = small } (Ui.text "Record again")
        , Ui.checkbox
            { id = UiId.Replay Replay.Types.ShowRoutineCheckbox, pad = small, isChecked = model.showRoutine }
            (Ui.text "Frames, mouse moves and polling")
        ]


msgList : MsgHistory -> Bool -> Model -> Ui.Element UiId
msgList history isRecording model =
    let
        entries : List MsgHistory.Entry
        entries =
            MsgHistory.entries history

        newest : Maybe Time.Posix
        newest =
            List.head entries |> Maybe.andThen .time

        shown : List MsgHistory.Entry
        shown =
            (if model.showRoutine then
                entries

             else
                List.filter (\entry -> not entry.isRoutine) entries
            )
                |> List.take listLength
    in
    if List.isEmpty shown then
        Ui.colorText Color.dimTextColor "No msgs yet."

    else
        Ui.column 1 (List.map (msgButton newest isRecording model) shown)


msgButton : Maybe Time.Posix -> Bool -> Model -> MsgHistory.Entry -> Ui.Element UiId
msgButton newest isRecording model entry =
    Ui.selectableButton
        { id = UiId.Replay (Replay.Types.MsgButton entry.number), pad = small }
        (not isRecording && model.selected == Just entry.number)
        (Ui.customText App.bodySize
            [ segment Color.dimTextColor (ago newest entry.time ++ "  ")
            , segment Color.textColor (shortened (listWidth - 90) (Inspect.preview entry.msg))
            , segment Color.dimTextColor ("  " ++ entry.note)
            ]
        )


{-| How long before the newest msg one came, in seconds.
-}
ago : Maybe Time.Posix -> Maybe Time.Posix -> String
ago newest time =
    case ( newest, time ) of
        ( Just last, Just then_ ) ->
            let
                tenths : Int
                tenths =
                    (Time.posixToMillis last - Time.posixToMillis then_) // 100 |> max 0
            in
            "-" ++ String.fromInt (tenths // 10) ++ "." ++ String.fromInt (modBy 10 tenths) ++ " s"

        _ ->
            "-"


details : MsgHistory -> Bool -> Int -> Model -> Ui.Element UiId
details history isRecording width model =
    if isRecording then
        Ui.colorText Color.dimTextColor "What the msg changed in the Model shows here."

    else
        case Maybe.andThen (\number -> MsgHistory.find number history) model.selected of
            Just entry ->
                let
                    changes : List Inspect.Change
                    changes =
                        Inspect.refine (entry.changes ())
                in
                Ui.column 0
                    (App.heading "Msg"
                        :: rows width model 0 [ 0 ] "" entry.msg
                        ++ [ App.heading
                                (case List.length changes of
                                    0 ->
                                        "Changed nothing in the Model"

                                    1 ->
                                        "Changed in the Model"

                                    count ->
                                        "Changed in the Model (" ++ String.fromInt count ++ ")"
                                )
                           ]
                        ++ (List.take shownChanges changes |> List.indexedMap (\i change -> changeRows width model [ 1, i ] change) |> List.concat)
                        ++ (if List.length changes > shownChanges then
                                [ Ui.colorText Color.dimTextColor ("and " ++ String.fromInt (List.length changes - shownChanges) ++ " more") ]

                            else
                                []
                           )
                    )

            Nothing ->
                Ui.colorText Color.dimTextColor "Click a msg to look at it."


shownChanges : Int
shownChanges =
    100


changeRows : Int -> Model -> List Int -> Inspect.Change -> List (Ui.Element UiId)
changeRows width model path change =
    Ui.el { pad = { left = 0, right = 0, top = 6, bottom = 0 }, style = Ui.NoBorderOrFill }
        (Ui.colorText Color.linkColor (shortened width (String.join "." change.path)))
        :: rows width model 1 (path ++ [ 0 ]) "before" change.before
        ++ rows width model 1 (path ++ [ 1 ]) "after" change.after


{-| The row of a value, and those of what it holds if it is open.
-}
rows : Int -> Model -> Int -> List Int -> String -> Inspect.Value -> List (Ui.Element UiId)
rows width model depth path label value =
    let
        inside : List ( String, Inspect.Value )
        inside =
            Inspect.children value

        isOpen : Bool
        isOpen =
            Set.member path model.expanded

        line : String -> Ui.Element UiId
        line marker =
            Ui.customText App.bodySize
                [ segment Color.dimTextColor marker
                , segment Color.dimTextColor
                    (if label == "" then
                        ""

                     else
                        label ++ ": "
                    )
                , segment Color.textColor (shortened (width - 16 * depth - 8 * String.length label - 30) (Inspect.preview value))
                ]

        indented : Ui.Element UiId -> Ui.Element UiId
        indented element =
            Ui.el { pad = { left = 16 * depth, right = 0, top = 1, bottom = 1 }, style = Ui.NoBorderOrFill } element
    in
    if List.isEmpty inside then
        [ indented (Ui.el { pad = small, style = Ui.NoBorderOrFill } (line "  ")) ]

    else
        indented
            (Ui.button { id = UiId.Replay (Replay.Types.ValueButton path), pad = small }
                (line
                    (if isOpen then
                        "- "

                     else
                        "+ "
                    )
                )
            )
            :: (if isOpen then
                    List.indexedMap (\i ( name, child ) -> rows width model (depth + 1) (path ++ [ i ]) name child) inside |> List.concat

                else
                    []
               )


shortened : Int -> String -> String
shortened width text =
    Sprite.ellipsis App.bodySize App.sans (Units.ui (max 50 width)) text


segment : Color -> String -> Sprite.Segment
segment color text =
    { text = text, color = color, font = App.sans, decorations = [], link = Nothing }
