module Replay exposing
    ( Model
    , OutMsg(..)
    , frame
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , searchInputStyle
    , snapshotSaved
    , view
    , windowSizes
    )

{-| The Replay app: the msgs the program got in the last minute or so (MsgHistory.elm), and what
each one changed in the Model.

Picking a msg stops the recording, so that the list holds still and the msg isn't forgotten while
it is looked at. The rest of the OS goes on as usual.

"Step into it" runs `update` again for the msg, in an interpreter (Replay.Stepper), and shows the
code with the values it worked with. A function it called can be stepped into in the same way.

-}

import App
import Color exposing (Color)
import Coord exposing (Coord)
import Dict exposing (Dict)
import Inspect
import Interpreter.Machine
import Interpreter.Native
import Interpreter.Types
import Layout
import MsgHistory exposing (MsgHistory)
import Nonempty exposing (Nonempty(..))
import Replay.Stepper
import Replay.Types
import Set exposing (Set)
import Sprite
import TextInput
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

    -- What is stepped into, if the code is shown, and the calls opened in it.
    , stepping : Maybe Replay.Types.Root
    , places : List Replay.Types.Place

    -- The lines whose values are shown.
    , openLines : Set Int

    -- The function whose calls are looked for, as typed.
    , wanted : String
    , stepper : Replay.Stepper.Stepper
    }


{-| What the app asks of the OS. Main does what each one says (`replayApp`).
-}
type OutMsg
    = NoOutMsg
    | SetRecording Bool


init : Model
init =
    { selected = Nothing, showRoutine = False, expanded = Set.empty, stepping = Nothing, places = [], openLines = Set.empty, wanted = "", stepper = Replay.Stepper.empty }



-- EVENTS (see App.Handlers)


onAppOpen : App.Event Replay.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| The window closed: recording goes on, so there is something to see when it opens again.
-}
onAppClose : App.Event Replay.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { init | showRoutine = model.showRoutine }, SetRecording True )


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
            ( { init | showRoutine = model.showRoutine }, SetRecording True )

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

        Replay.Types.StepButton root ->
            ( { model | stepping = Just root } |> goTo [], NoOutMsg )

        Replay.Types.SearchInput ->
            ( model, NoOutMsg )

        Replay.Types.StopSteppingButton ->
            ( { model | stepping = Nothing } |> goTo [], NoOutMsg )

        Replay.Types.LevelButton around ->
            ( goTo (List.take around model.places) model, NoOutMsg )

        Replay.Types.PlaceButton place ->
            ( goTo (model.places ++ [ place ]) model, NoOutMsg )

        Replay.Types.LineButton row ->
            ( { model
                | openLines =
                    if Set.member row model.openLines then
                        Set.remove row model.openLines

                    else
                        Set.insert row model.openLines
              }
            , NoOutMsg
            )


{-| Shows the call at the last of these places, or that of `update`.
-}
goTo : List Replay.Types.Place -> Model -> Model
goTo places model =
    { model | places = places, expanded = Set.empty, openLines = Set.empty }


{-| Runs the interpreter a little further, for what is shown.
-}
frame : MsgHistory -> Model -> Model
frame history model =
    case model.stepping of
        Just root ->
            case Maybe.andThen (\number -> MsgHistory.find number history) model.selected of
                Just entry ->
                    { model
                        | stepper =
                            Replay.Stepper.step { entry = entry, root = root, wanted = String.trim model.wanted, places = model.places } model.stepper
                    }

                Nothing ->
                    model

        Nothing ->
            model


{-| Steps into the msg again if its LargeData can't be read any more (MsgHistory.snapshotSaved): what was read
of it so far may have some.
-}
snapshotSaved : { before : MsgHistory, after : MsgHistory } -> Model -> Model
snapshotSaved history model =
    case model.selected of
        Just number ->
            if MsgHistory.keepsLargeData number history.before && not (MsgHistory.keepsLargeData number history.after) then
                { model | stepper = Replay.Stepper.startOver model.stepper }

            else
                model

        Nothing ->
            model


onKey : App.Event Replay.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Replay.Types.UiId -> Replay.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Replay.Types.UiId -> Replay.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    case id of
        Replay.Types.SearchInput ->
            ( { model | wanted = text } |> goTo [], NoOutMsg )

        _ ->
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
        (if model.stepping /= Nothing && not isRecording then
            Ui.columnFromTop 6
                [ Ui.fixed2 searchRow
                , Ui.fixed2 (breadcrumbs (Coord.xRaw size) model)
                , Ui.viewport2 (UiId.Replay Replay.Types.DetailsViewport) (Ui.fixed2 (stepping (Coord.xRaw size - 40) model))
                ]

         else
            \target ->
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
                        :: stepButtons entry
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


stepButtons : MsgHistory.Entry -> Ui.Element UiId
stepButtons entry =
    let
        displayCount : Int
        displayCount =
            List.length (Replay.Stepper.displays entry)

        button : Replay.Types.Root -> String -> Ui.Element UiId
        button root text =
            Ui.button { id = UiId.Replay (Replay.Types.StepButton root), pad = small } (Ui.text text)
    in
    Ui.row 4
        (button Replay.Types.UpdateRoot "Step into it"
            :: List.map
                (\index ->
                    button (Replay.Types.DrawRoot index)
                        (if displayCount == 1 then
                            "Step into the drawing after it"

                         else
                            "Drawing of display " ++ String.fromInt (index + 1)
                        )
                )
                (List.range 0 (displayCount - 1))
        )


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



-- STEPPING


{-| The calls from `update` to the one shown.
-}
breadcrumbs : Int -> Model -> Ui.Element UiId
breadcrumbs width model =
    let
        levels : List Replay.Stepper.Level
        levels =
            Replay.Stepper.levels model.stepper

        -- The last ones, as many as fit.
        first : Int
        first =
            max 0 (List.length levels - (width - 150) // 180)
    in
    Ui.row 4
        (Ui.button { id = UiId.Replay Replay.Types.StopSteppingButton, pad = small } (Ui.text "Back to the msgs")
            :: (List.indexedMap
                    (\i level ->
                        Ui.selectableButton { id = UiId.Replay (Replay.Types.LevelButton i), pad = small }
                            (i == List.length levels - 1)
                            (Ui.text (shortened 170 (callName level.call)))
                    )
                    levels
                    |> List.drop first
               )
        )


callName : Interpreter.Machine.Call -> String
callName call =
    case Replay.Stepper.functionName call of
        "Main.updateModel" ->
            "update"

        name ->
            name


{-| The function that is looked at, with the values it worked with.
-}
searchInputStyle : TextInput.Style
searchInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 260, masked = False }


searchRow : Ui.Element UiId
searchRow =
    Ui.row 6
        [ Ui.el { pad = Ui.padXY 0 3, style = Ui.NoBorderOrFill } (Ui.colorText Color.dimTextColor "Find the calls of")
        , Ui.textInput { id = UiId.Replay Replay.Types.SearchInput, style = searchInputStyle, isValid = True }
        , Ui.el { pad = Ui.padXY 0 3, style = Ui.NoBorderOrFill } (Ui.colorText Color.dimTextColor "such as Paint.onClick")
        ]


{-| The calls found of the function that is looked for.
-}
foundCalls : Int -> Model -> Ui.Element UiId
foundCalls width model =
    case Replay.Stepper.foundCalls model.stepper of
        Just { calls, status } ->
            let
                count : Int
                count =
                    List.length calls
            in
            Ui.column 2
                ((case status of
                    Interpreter.Machine.Running _ ->
                        Ui.colorText Color.dimTextColor (String.fromInt count ++ " calls so far")

                    Interpreter.Machine.Finished _ ->
                        Ui.colorText Color.dimTextColor
                            (if count == 0 then
                                "It wasn't called."

                             else if count == 1 then
                                "Called once:"

                             else
                                "Called " ++ String.fromInt count ++ " times:"
                            )

                    Interpreter.Machine.Stuck problem ->
                        wrappedText Color.errorColor width problem
                 )
                    :: List.indexedMap (foundCall width) (List.take shownCalls calls)
                    ++ (if count > shownCalls then
                            [ Ui.colorText Color.dimTextColor ("and " ++ String.fromInt (count - shownCalls) ++ " more") ]

                        else
                            []
                       )
                )

        Nothing ->
            Ui.colorText Color.dimTextColor "Reading the source code..."


shownCalls : Int
shownCalls =
    100


foundCall : Int -> Int -> Interpreter.Machine.Found -> Ui.Element UiId
foundCall width number { call, result } =
    let
        line : String -> Inspect.Value -> Ui.Element UiId
        line name value =
            Ui.customText App.bodySize
                [ segment Color.dimTextColor (name ++ ": ")
                , segment Color.textColor (shortened (width - 60 - 8 * String.length name) (Inspect.preview value))
                ]
    in
    Ui.button { id = UiId.Replay (Replay.Types.PlaceButton (Replay.Types.FoundCall number)), pad = small }
        (Ui.column 2
            (Ui.colorText Color.linkColor (Replay.Stepper.functionName call)
                :: List.map (\( name, value ) -> line name (Interpreter.Native.toInspect value)) (arguments call)
                ++ (case result of
                        Just value ->
                            [ line "result" (Interpreter.Native.toInspect value) ]

                        Nothing ->
                            []
                   )
            )
        )


stepping : Int -> Model -> Ui.Element UiId
stepping width model =
    if String.trim model.wanted /= "" && List.isEmpty model.places then
        foundCalls width model

    else
        callShown width model


callShown : Int -> Model -> Ui.Element UiId
callShown width model =
    case Replay.Stepper.current model.stepper of
        Just level ->
            Ui.column 0
                (List.indexedMap (\i ( name, value ) -> rows width model 0 [ 2, i ] name (Interpreter.Native.toInspect value)) (arguments level.call)
                    |> List.concat
                    |> (\given -> given ++ (resultRows width model level :: code width model level))
                )

        Nothing ->
            Ui.colorText Color.dimTextColor "Reading the source code..."


arguments : Interpreter.Machine.Call -> List ( String, Interpreter.Types.Value )
arguments call =
    case call.function of
        Interpreter.Types.Function (Interpreter.Types.Closure closure) had ->
            List.map2 (\pattern value -> ( parameterName pattern, value )) closure.code.parameters (List.reverse had ++ call.arguments)

        _ ->
            []


parameterName : Interpreter.Types.Pattern -> String
parameterName pattern =
    case pattern of
        Interpreter.Types.Named name ->
            name

        Interpreter.Types.Alias _ name ->
            name

        Interpreter.Types.Fields fields ->
            "{ " ++ String.join ", " fields ++ " }"

        Interpreter.Types.Anything ->
            "_"

        _ ->
            "argument"


resultRows : Int -> Model -> Replay.Stepper.Level -> Ui.Element UiId
resultRows width model level =
    Ui.column 0
        (case level.machine.status of
            Interpreter.Machine.Finished value ->
                rows width model 0 [ 3 ] "result" (Interpreter.Native.toInspect value)
                    ++ (case level.differences of
                            Nothing ->
                                []

                            Just [] ->
                                if Interpreter.Native.hasUnavailable value then
                                    [ wrappedText Color.dimTextColor width "Some of the result depends on LargeData that wasn't kept. The interpreter got the same as the program did for the rest." ]

                                else
                                    [ Ui.colorText Color.successColor "The interpreter got the same Model as the program did." ]

                            Just differences ->
                                wrappedText Color.errorColor width "The interpreter got something else than the program did, so don't trust the values below:"
                                    :: (List.indexedMap (\i change -> changeRows width model [ 4, i ] change) (List.take 10 differences) |> List.concat)
                       )

            Interpreter.Machine.Stuck problem ->
                [ wrappedText Color.errorColor width problem ]

            Interpreter.Machine.Running _ ->
                [ Ui.colorText Color.dimTextColor ("Running: " ++ String.fromInt (level.machine.steps // 1000) ++ " thousand steps so far") ]
        )


wrappedText : Color -> Int -> String -> Ui.Element UiId
wrappedText color width text =
    Ui.customTextWrapped App.bodySize (Units.ui (max 100 width)) [ segment color text ]


{-| What is seen of an expression, and its text.
-}
type alias Seen =
    { key : Interpreter.Machine.Key, text : String, value : Inspect.Value }


code : Int -> Model -> Replay.Stepper.Level -> List (Ui.Element UiId)
code width model level =
    let
        functionLines : List ( Int, String )
        functionLines =
            Replay.Stepper.lines level.call

        texts : Dict Int String
        texts =
            Dict.fromList functionLines

        opened : Interpreter.Machine.Opened
        opened =
            Replay.Stepper.opened level

        seen : Dict Int (List Seen)
        seen =
            Dict.foldr
                (\key value -> byRow key { key = key, text = textAt texts key, value = Interpreter.Native.toInspect value })
                Dict.empty
                opened.values

        links : Dict Int (List Link)
        links =
            Dict.filter (\_ call -> Interpreter.Machine.canOpen call) opened.calls
                |> Dict.foldr (\key _ -> byRow key { key = key, id = Replay.Types.PlaceButton (Replay.Types.CallAt key) }) Dict.empty

        inner : Dict Int (List ( Interpreter.Machine.Key, List Interpreter.Machine.Call ))
        inner =
            Dict.foldr (\key calls -> byRow key ( key, calls )) Dict.empty opened.inner

        skippedRows : Set Int
        skippedRows =
            case level.machine.status of
                Interpreter.Machine.Running _ ->
                    Set.empty

                _ ->
                    Replay.Stepper.skippedRows level
                        |> List.concatMap (\{ from, to } -> List.range from to)
                        |> List.filter (\row -> not (Dict.member row seen))
                        |> Set.fromList

        numberWidth : Int
        numberWidth =
            List.length (String.toList (String.fromInt (List.foldl (\( row, _ ) _ -> row) 0 functionLines)))

        go : List ( Int, String ) -> { found : List (Ui.Element UiId), skipping : Int, named : Set String } -> List (Ui.Element UiId)
        go left state =
            case left of
                [] ->
                    List.reverse (skippedNote state.skipping state.found)

                ( row, text ) :: rest ->
                    if Set.member row skippedRows || (state.skipping > 0 && String.trim text == "") then
                        go rest { state | skipping = state.skipping + 1 }

                    else
                        let
                            here : List Seen
                            here =
                                Dict.get row seen |> Maybe.withDefault []

                            names : List Seen
                            names =
                                List.filter (\item -> isName item.text && not (Set.member item.text state.named) && not (isFunction item.value)) here
                                    |> firstOfEach

                            calls : List ( Interpreter.Machine.Key, List Interpreter.Machine.Call )
                            calls =
                                Dict.get row inner |> Maybe.withDefault []

                            callsAfter : String
                            callsAfter =
                                callsText (List.head calls)

                            note : Note
                            note =
                                noteOf width (numberWidth + 2 + String.length text + String.length callsAfter + 4) text names

                            line : Ui.Element UiId
                            line =
                                Ui.row 0
                                    (plainButton (Replay.Types.LineButton row)
                                        (Ui.monoColorText Color.lineNumberColor (String.padLeft numberWidth ' ' (String.fromInt row) ++ "  "))
                                        :: linePieces text (Dict.get row links |> Maybe.withDefault [])
                                        ++ [ callsLink row callsAfter
                                           , case note of
                                                After values ->
                                                    Ui.monoColorText Color.codeCommentColor ("    " ++ values)

                                                Under _ ->
                                                    Ui.empty
                                           ]
                                    )

                            under : List (Ui.Element UiId)
                            under =
                                case note of
                                    After _ ->
                                        []

                                    Under values ->
                                        List.map (Ui.monoColorText Color.codeCommentColor) values

                            shownOpen : List (Ui.Element UiId)
                            shownOpen =
                                if Set.member row model.openLines then
                                    lineValues width model row here calls

                                else
                                    []
                        in
                        go rest
                            { found = List.reverse (under ++ shownOpen) ++ (line :: skippedNote state.skipping state.found)
                            , skipping = 0
                            , named = List.foldl (\item set -> Set.insert item.text set) state.named names
                            }
    in
    go functionLines { found = [], skipping = 0, named = Set.empty }


byRow : Interpreter.Machine.Key -> a -> Dict Int (List a) -> Dict Int (List a)
byRow ( ( row, _ ), _ ) item rows_ =
    Dict.update row (\items -> Just (item :: Maybe.withDefault [] items)) rows_


skippedNote : Int -> List (Ui.Element UiId) -> List (Ui.Element UiId)
skippedNote count found =
    if count == 0 then
        found

    else
        Ui.monoColorText Color.dimTextColor
            ("      ... "
                ++ (if count == 1 then
                        "1 line"

                    else
                        String.fromInt count ++ " lines"
                   )
                ++ " that didn't run"
            )
            :: found


{-| `model` or `model.mouse`, but not a call or a literal.
-}
isName : String -> Bool
isName text =
    case String.uncons text of
        Just ( first, rest ) ->
            Char.isLower first && String.all (\char -> Char.isAlphaNum char || char == '.' || char == '_') rest

        Nothing ->
            False


isFunction : Inspect.Value -> Bool
isFunction value =
    case Inspect.force value of
        Inspect.OpaqueValue _ ->
            True

        _ ->
            False


firstOfEach : List Seen -> List Seen
firstOfEach items =
    List.foldl
        (\item found ->
            if List.any (\other -> other.text == item.text) found then
                found

            else
                item :: found
        )
        []
        items
        |> List.reverse


{-| The values of the names in a line of code: after it if they all fit there, or else under it, one to a
line.
-}
type Note
    = After String
    | Under (List String)


{-| `used` is how many characters the line takes, with its number and the calls after it.
-}
noteOf : Int -> Int -> String -> List Seen -> Note
noteOf width used text names =
    let
        room : Int
        room =
            width // characterWidth

        values : List String
        values =
            List.filterMap (\item -> Maybe.map (\value -> item.text ++ " = " ++ value) (brief item.value)) names

        together : String
        together =
            String.join ", " values

        indent : Int
        indent =
            used - String.length (String.trimLeft text) + 4 |> min (room // 2)
    in
    if used + String.length together <= room then
        After together

    else
        Under (List.map (\value -> String.repeat indent " " ++ cut (room - indent) value) values)


callsLink : Int -> String -> Ui.Element UiId
callsLink row text =
    if text == "" then
        Ui.empty

    else
        plainButton (Replay.Types.LineButton row) (linkText text)


callsText : Maybe ( Interpreter.Machine.Key, List Interpreter.Machine.Call ) -> String
callsText calls =
    case calls of
        Just ( _, _ :: more ) ->
            if List.isEmpty more then
                ""

            else
                "    first of " ++ String.fromInt (List.length more + 1) ++ " calls"

        _ ->
            ""


{-| Of the small monospace font.
-}
characterWidth : Int
characterWidth =
    10


{-| Nothing for a big record, such as the whole Model: the little room there is can't show any of it.
-}
brief : Inspect.Value -> Maybe String
brief value =
    case Inspect.force value of
        Inspect.RecordValue fields ->
            if List.length fields > 6 then
                Nothing

            else
                Just (Inspect.preview value)

        _ ->
            Just (Inspect.preview value)


plainButton : Replay.Types.UiId -> Ui.Element UiId -> Ui.Element UiId
plainButton id =
    Ui.customButton { id = UiId.Replay id, pad = Ui.noPadding, inFront = [], style = Ui.NoBorderOrFill, borderAndFillFocus = Ui.NoBorderOrFill }


linkText : String -> Ui.Element UiId
linkText text =
    Ui.customText Sprite.Small
        [ { text = text, color = Color.linkColor, font = Sprite.Mono, decorations = [ Sprite.Underline ], link = Nothing } ]


cut : Int -> String -> String
cut length text =
    if String.length text > length then
        String.left (length - 3) text ++ "..."

    else
        text


type alias Link =
    { key : Interpreter.Machine.Key, id : Replay.Types.UiId }


{-| The line's text, with the functions it calls as links.
-}
linePieces : String -> List Link -> List (Ui.Element UiId)
linePieces text links =
    let
        go : Int -> List Link -> List (Ui.Element UiId)
        go from left =
            case left of
                { key, id } :: rest ->
                    let
                        ( ( row, column ), ( endRow, endColumn ) ) =
                            key
                    in
                    if row == endRow && column - 1 >= from then
                        Ui.monoText (String.slice from (column - 1) text)
                            :: plainButton id (linkText (String.slice (column - 1) (endColumn - 1) text))
                            :: go (endColumn - 1) rest

                    else
                        go from rest

                [] ->
                    [ Ui.monoText (String.dropLeft from text) ]
    in
    go 0 links


{-| The expression's text, its first line if it has more.
-}
textAt : Dict Int String -> Interpreter.Machine.Key -> String
textAt texts ( ( row, column ), ( endRow, endColumn ) ) =
    let
        first : String
        first =
            Dict.get row texts |> Maybe.withDefault ""
    in
    if row == endRow then
        String.slice (column - 1) (endColumn - 1) first

    else
        String.dropLeft (column - 1) first ++ " ..."


{-| Each value the line has, and the calls of a function that is written in it.
-}
lineValues : Int -> Model -> Int -> List Seen -> List ( Interpreter.Machine.Key, List Interpreter.Machine.Call ) -> List (Ui.Element UiId)
lineValues width model row seen calls =
    (List.indexedMap
        (\i item -> rows width model 3 [ 5, row, i ] (cut 60 item.text) item.value)
        (firstOfEach seen)
        |> List.concat
    )
        ++ List.concatMap
            (\( key, made ) ->
                List.indexedMap
                    (\index call ->
                        Ui.el { pad = { left = 48, right = 0, top = 1, bottom = 1 }, style = Ui.NoBorderOrFill }
                            (Ui.button { id = UiId.Replay (Replay.Types.PlaceButton (Replay.Types.InnerCall key index)), pad = small }
                                (Ui.text
                                    (shortened (width - 100)
                                        ("Step into the call with "
                                            ++ String.join ", " (List.map (\( name, value ) -> name ++ " = " ++ Inspect.preview (Interpreter.Native.toInspect value)) (arguments call))
                                        )
                                    )
                                )
                            )
                    )
                    (List.take 50 made)
                    -- The first call first
                    |> List.reverse
            )
            calls


shortened : Int -> String -> String
shortened width text =
    Sprite.ellipsis App.bodySize App.sans (Units.ui (max 50 width)) text


segment : Color -> String -> Sprite.Segment
segment color text =
    { text = text, color = color, font = App.sans, decorations = [], link = Nothing }
