module Replay exposing
    ( Model
    , OutMsg(..)
    , audio
    , findCalls
    , frame
    , init
    , isShown
    , leave
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , snapshotSaved
    , tabs
    , view
    )

{-| The Msgs tab of the Code app: the msgs the program got in the last minute or so (MsgHistory.elm),
and the code that ran for each, with the values it worked with.

Picking a msg stops the recording, so that the list holds still and the msg isn't forgotten while
it is looked at. The rest of the OS goes on as usual. Then `update` runs again for the msg, in an
interpreter (Replay.Stepper), and a function it called can be stepped into in the same way.

The code is always the running program's, and can't be changed here: that is what ran for the msg.

It has its own Model, next to the Code app's, and Main shows this instead of the Code app's own view
while `isShown`.

-}

import App
import Code
import CodeEditor
import Color exposing (Color)
import Coord exposing (Coord)
import Dict exposing (Dict)
import ElmSyntax
import Inspect
import Interpreter.Machine
import Interpreter.Native
import Interpreter.Types
import MsgHistory exposing (MsgHistory)
import Replay.Stepper
import Replay.Types
import Set exposing (Set)
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units


{-| What it remembers, also after a restart (when the msgs are gone).
-}
type alias Model =
    { isShown : Bool

    -- The msg looked at, by its number, while nothing is recorded, and the call of it that is shown
    -- first, with the calls opened in that.
    , selected : Maybe Int
    , start : Replay.Types.Start
    , places : List Replay.Types.Place

    -- The function whose calls are looked for in the msgs, such as "Paint.onClick".
    , wanted : Maybe String

    -- Whether the list has the frames, mouse moves and the like.
    , showRoutine : Bool

    -- Whether the list is there in a window that has no room for it beside the code.
    , showList : Bool

    -- The values shown open, by their paths, and the lines whose values are shown.
    , expanded : Set (List Int)
    , openLines : Set Int
    , stepper : Replay.Stepper.Stepper
    }


{-| What is asked of the OS. Main does what each one says (`replayApp`).
-}
type OutMsg
    = NoOutMsg
    | SetRecording Bool
      -- The Code app shows its own code again.
    | BackToEditing
      -- It does so with its version of the function that is at this line in the running program.
    | EditFunction { module_ : String, line : Int }


init : Model
init =
    { isShown = False
    , selected = Nothing
    , start = Replay.Types.AtRoot Replay.Types.UpdateRoot
    , places = []
    , wanted = Nothing
    , showRoutine = False
    , showList = True
    , expanded = Set.empty
    , openLines = Set.empty
    , stepper = Replay.Stepper.empty
    }


isShown : Model -> Bool
isShown model =
    model.isShown


{-| The Code app shows its own code again. What was looked at is still there on return, for as long as
its msg is kept.
-}
leave : Model -> Model
leave model =
    { model | isShown = False }


{-| Looks for the calls of a function, such as "Paint.onClick", in the msgs. The recording has to stop.
-}
findCalls : String -> Model -> Model
findCalls function model =
    { init | isShown = True, wanted = Just function, showRoutine = model.showRoutine, showList = False }



-- EVENTS (see App.Handlers)


onAppOpen : App.Event Replay.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| The window closed: recording goes on, so there is something to see when it opens again.
-}
onAppClose : App.Event Replay.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( recordAgain False model, SetRecording True )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


recordAgain : Bool -> Model -> Model
recordAgain shown model =
    { init | isShown = shown, showRoutine = model.showRoutine }


onClick : MsgHistory -> App.Event Replay.Types.UiId -> Replay.Types.UiId -> Model -> ( Model, OutMsg )
onClick history event id model =
    case id of
        Replay.Types.ModulesTab ->
            backToEditing model

        Replay.Types.BackToEditingButton ->
            backToEditing model

        Replay.Types.MsgsTab ->
            if model.isShown then
                ( { model | showList = not model.showList }, NoOutMsg )

            else
                case Maybe.andThen (\number -> MsgHistory.find number history) model.selected of
                    Just entry ->
                        -- After a restart there are other msgs with the same numbers.
                        if Replay.Stepper.shownMsg model.stepper == Just entry.number then
                            ( { model | isShown = True }, SetRecording False )

                        else
                            ( recordAgain True model, SetRecording True )

                    Nothing ->
                        ( recordAgain True model, SetRecording True )

        Replay.Types.MsgsViewport ->
            ( model, NoOutMsg )

        Replay.Types.MsgButton number ->
            ( { model | selected = Just number, start = Replay.Types.AtRoot Replay.Types.UpdateRoot, showList = not (Code.narrow event.size) } |> goTo []
            , SetRecording False
            )

        Replay.Types.ShowRoutineCheckbox ->
            ( { model | showRoutine = not model.showRoutine }, NoOutMsg )

        Replay.Types.RecordButton ->
            ( recordAgain True model, SetRecording True )

        Replay.Types.EditFunctionButton ->
            case Replay.Stepper.current model.stepper |> Maybe.andThen (\level -> Replay.Stepper.place level.call) of
                Just place ->
                    ( model, EditFunction place )

                Nothing ->
                    ( model, NoOutMsg )

        Replay.Types.StartButton start ->
            ( { model | start = start } |> goTo [], NoOutMsg )

        Replay.Types.FoundCallsButton ->
            ( { model | selected = Nothing } |> goTo [], NoOutMsg )

        Replay.Types.FoundCallsViewport ->
            ( model, NoOutMsg )

        Replay.Types.FoundCallButton number index ->
            ( { model | selected = Just number, start = Replay.Types.AtFoundCall index } |> goTo [], NoOutMsg )

        Replay.Types.LevelButton around ->
            ( goTo (List.take around model.places) model, NoOutMsg )

        Replay.Types.CodeViewport ->
            ( model, NoOutMsg )

        Replay.Types.PlaceButton place ->
            ( goTo (model.places ++ [ place ]) model, NoOutMsg )

        Replay.Types.LineButton row ->
            ( { model | openLines = toggled row model.openLines }, NoOutMsg )

        Replay.Types.ValuesViewport ->
            ( model, NoOutMsg )

        Replay.Types.ValueButton path ->
            ( { model | expanded = toggled path model.expanded }, NoOutMsg )

        Replay.Types.AppFrame ->
            ( model, NoOutMsg )


backToEditing : Model -> ( Model, OutMsg )
backToEditing model =
    if model.isShown then
        ( model, BackToEditing )

    else
        ( model, NoOutMsg )


toggled : comparable -> Set comparable -> Set comparable
toggled item set =
    if Set.member item set then
        Set.remove item set

    else
        Set.insert item set


{-| Shows the call at the last of these places, or the first call.
-}
goTo : List Replay.Types.Place -> Model -> Model
goTo places model =
    { model | places = places, expanded = Set.empty, openLines = Set.empty }


onKey : App.Event Replay.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Replay.Types.UiId -> Replay.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| There is nothing to type in.
-}
onTextInput : App.Event Replay.Types.UiId -> Replay.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )



-- RUNNING IT AGAIN


{-| What there is to look at beside the list.
-}
type Shown
    = NothingPicked
    | PickedMsg MsgHistory.Entry
      -- It was, to free memory (MsgHistory.shorten).
    | ForgottenMsg
    | FoundCalls String


shownIn : MsgHistory -> Model -> Shown
shownIn history model =
    if MsgHistory.isRecording history then
        NothingPicked

    else
        case ( model.selected, model.wanted ) of
            ( Just number, _ ) ->
                case MsgHistory.find number history of
                    Just entry ->
                        PickedMsg entry

                    Nothing ->
                        ForgottenMsg

            ( Nothing, Just function ) ->
                FoundCalls function

            ( Nothing, Nothing ) ->
                NothingPicked


{-| Runs the interpreter a little further, for what is shown.
-}
frame : MsgHistory -> Model -> Model
frame history model =
    if model.isShown then
        let
            search : Maybe { for : Replay.Stepper.SearchFor, jobs : () -> List Replay.Stepper.Job }
            search =
                Maybe.map
                    (\function ->
                        { for = { function = function, withRoutine = model.showRoutine, newest = MsgHistory.newestNumber history }
                        , jobs = \() -> jobs function (shownMsgs history model)
                        }
                    )
                    model.wanted

            stepped : Maybe { entry : MsgHistory.Entry, start : Replay.Types.Start, places : List Replay.Types.Place } -> Model
            stepped call =
                { model | stepper = Replay.Stepper.step { search = search, call = call } model.stepper }
        in
        case shownIn history model of
            NothingPicked ->
                model

            ForgottenMsg ->
                model

            PickedMsg entry ->
                stepped (Just { entry = entry, start = model.start, places = model.places })

            FoundCalls _ ->
                stepped Nothing

    else
        model


{-| All to look for calls in. The msgs that changed the part of the Model that is of the function's app come
first, as they likely called it: going through all can take a minute. The displays are only drawn again after
the newest msg, as what they show changes little from one msg to the next.
-}
jobs : String -> List MsgHistory.Entry -> List Replay.Stepper.Job
jobs function newestFirst =
    let
        app : String
        app =
            String.split "." function |> List.head |> Maybe.withDefault ""

        -- As Main calls the field with the Model of the app.
        field : String
        field =
            String.toLower (String.left 1 app) ++ String.dropLeft 1 app

        ( likely, others ) =
            List.partition (\entry -> List.any (\change -> List.head change.path == Just field) (entry.changes ())) newestFirst

        update : MsgHistory.Entry -> Replay.Stepper.Job
        update entry =
            { entry = entry, root = Replay.Types.UpdateRoot }

        drawing : List Replay.Stepper.Job
        drawing =
            case newestFirst of
                newest :: _ ->
                    List.map (\root -> { entry = newest, root = root }) (drawRoots newest)

                [] ->
                    []
    in
    List.map update likely ++ drawing ++ List.map update others


drawRoots : MsgHistory.Entry -> List Replay.Types.Root
drawRoots entry =
    List.indexedMap (\index _ -> Replay.Types.DrawRoot index) (Replay.Stepper.displays entry)


{-| Runs everything again if LargeData that could be read in a msg can't be any more
(MsgHistory.snapshotSaved): what was read of it so far may have some.
-}
snapshotSaved : { before : MsgHistory, after : MsgHistory } -> Model -> Model
snapshotSaved history model =
    let
        lostSome : Int -> Bool
        lostSome number =
            MsgHistory.keepsLargeData number history.before && not (MsgHistory.keepsLargeData number history.after)

        -- The search goes through all of the msgs, so the newest one is the last to lose any.
        inSearch : Bool
        inSearch =
            model.wanted /= Nothing && MsgHistory.keepsLargeData (MsgHistory.newestNumber history.before) history.before
    in
    if inSearch || (Maybe.map lostSome model.selected |> Maybe.withDefault False) then
        { model | stepper = Replay.Stepper.startOver model.stepper }

    else
        model



-- VIEW


listWidth : Int
listWidth =
    300


{-| The height of the panel under the code, as far as there is room.
-}
valuesHeight : Int
valuesHeight =
    270


small : Ui.Padding
small =
    Ui.padXY 6 3


{-| The space between the list and what is beside it.
-}
gap : Int
gap =
    6


{-| What switches between the Code app's list of modules and the msgs: `both`, or where only the
modules need no way to them, `msgs`.
-}
tabs : Model -> { both : Ui.Element UiId, msgs : Ui.Element UiId }
tabs model =
    { both =
        Ui.radioRow small
            [ { id = UiId.Replay Replay.Types.ModulesTab, isSelected = not model.isShown, label = Ui.text "Modules" }
            , { id = UiId.Replay Replay.Types.MsgsTab, isSelected = model.isShown, label = Ui.text "Msgs" }
            ]
    , msgs = button Replay.Types.MsgsTab "Msgs"
    }


button : Replay.Types.UiId -> String -> Ui.Element UiId
button id text =
    Ui.button { id = UiId.Replay id, pad = small } (Ui.text text)


dimText : String -> Ui.Element UiId
dimText text =
    Ui.el { pad = Ui.padXY 0 3, style = Ui.NoBorderOrFill } (Ui.colorText Color.dimTextColor text)


{-| The Code app's window. `versionHere` is what the Code app has of a module of the running program.
-}
view : { size : Coord Units.UiPixels, versionHere : String -> Code.VersionHere } -> MsgHistory -> Model -> Ui.Element UiId
view { size, versionHere } history model =
    let
        shown : Shown
        shown =
            shownIn history model

        level : Maybe Replay.Stepper.Level
        level =
            case shown of
                PickedMsg _ ->
                    Replay.Stepper.current model.stepper

                NothingPicked ->
                    Nothing

                ForgottenMsg ->
                    Nothing

                FoundCalls _ ->
                    Nothing

        version : Code.VersionHere
        version =
            case Maybe.andThen (\found -> Replay.Stepper.place found.call) level of
                Just place ->
                    versionHere place.module_

                Nothing ->
                    Code.NoVersion

        title : String
        title =
            case ( shown, level ) of
                ( FoundCalls function, _ ) ->
                    "Calls of " ++ function

                ( _, Just found ) ->
                    Replay.Stepper.functionName found.call

                ( _, Nothing ) ->
                    "Msgs"

        header : Ui.Element UiId
        header =
            Ui.leftAndRight (Units.ui (Coord.xRaw size - 16))
                (Ui.row 6 [ (tabs model).both, App.heading title ])
                (Ui.row 6
                    ((if version == Code.NoVersion then
                        []

                      else
                        [ button Replay.Types.EditFunctionButton "Edit this function" ]
                     )
                        ++ [ button Replay.Types.BackToEditingButton "Back to editing" ]
                    )
                )

        list : Ui.TargetSize -> Ui.Element UiId
        list target =
            Ui.columnFromTop 6
                [ Ui.fixed2 (controls (MsgHistory.isRecording history) model)
                , Ui.viewport2 (UiId.Replay Replay.Types.MsgsViewport) (Ui.fixed2 (msgList history model))
                ]
                { target | width = Just listWidth }

        pane : Ui.TargetSize -> Ui.Element UiId
        pane =
            case shown of
                NothingPicked ->
                    Ui.fixed2 (dimText "The code that ran for a msg shows here. Clicking one stops the recording, and nothing else.")

                ForgottenMsg ->
                    Ui.fixed2 (dimText "This msg was forgotten, as memory ran low.")

                PickedMsg entry ->
                    msgPane entry level (version == Code.ChangedVersion) model

                FoundCalls _ ->
                    scrolling Replay.Types.FoundCallsViewport (\width -> foundCalls (Replay.Stepper.foundCalls model.stepper) width (newestTime history) model)
    in
    Ui.elWithId2
        (UiId.Replay Replay.Types.AppFrame)
        { pad = { top = 8, bottom = 8, left = 8, right = 8 }, style = Ui.windowBorderAndFill }
        (Ui.columnFromTop 6
            [ Ui.fixed2 header
            , if not (Code.narrow size) then
                Ui.rowFromLeftTop gap [ list, pane ]

              else if model.showList then
                list

              else
                pane
            ]
        )
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


{-| What `content` gives for a width, as tall as the target and scrolling.
-}
scrolling : Replay.Types.UiId -> (Int -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
scrolling id content =
    Ui.viewport2 (UiId.Replay id)
        (Ui.el2 { pad = { left = 8, right = 16, top = 6, bottom = 6 }, style = Ui.NoBorderOrFill }
            (\target -> Ui.fixed2 (content (Maybe.withDefault 0 target.width)) target)
        )


controls : Bool -> Model -> Ui.Element UiId
controls isRecording model =
    Ui.column 4
        [ if isRecording then
            dimText "Recording. Click a msg."

          else
            button Replay.Types.RecordButton "Record again"
        , Ui.checkbox
            { id = UiId.Replay Replay.Types.ShowRoutineCheckbox, pad = small, isChecked = model.showRoutine }
            (Ui.text "Frames, mouse, polling")
        ]


{-| Those the list has, of which it shows the first ones, newest first.
-}
shownMsgs : MsgHistory -> Model -> List MsgHistory.Entry
shownMsgs history model =
    if model.showRoutine then
        MsgHistory.entries history

    else
        List.filter (\entry -> not entry.isRoutine) (MsgHistory.entries history)


{-| How many msgs the list has.
-}
listLength : Int
listLength =
    200


msgList : MsgHistory -> Model -> Ui.Element UiId
msgList history model =
    let
        newest : Maybe Time.Posix
        newest =
            newestTime history

        isPicked : MsgHistory.Entry -> Bool
        isPicked entry =
            not (MsgHistory.isRecording history) && model.selected == Just entry.number
    in
    case List.take listLength (shownMsgs history model) of
        [] ->
            Ui.colorText Color.dimTextColor "No msgs yet."

        shown ->
            Ui.column 1 (List.map (\entry -> msgButton newest (isPicked entry) entry) shown)


newestTime : MsgHistory -> Maybe Time.Posix
newestTime history =
    MsgHistory.entries history |> List.head |> Maybe.andThen .time


msgButton : Maybe Time.Posix -> Bool -> MsgHistory.Entry -> Ui.Element UiId
msgButton newest isPicked entry =
    Ui.selectableButton
        { id = UiId.Replay (Replay.Types.MsgButton entry.number), pad = small }
        isPicked
        (Ui.customText App.bodySize
            [ segment Color.dimTextColor (ago newest entry.time ++ "  ")
            , segment Color.textColor (shortened (listWidth - 90 - 9 * String.length entry.note) (Inspect.preview entry.msg))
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


{-| The code that ran for a msg.
-}
msgPane : MsgHistory.Entry -> Maybe Replay.Stepper.Level -> Bool -> Model -> Ui.TargetSize -> Ui.Element UiId
msgPane entry level hasChanged model target =
    let
        code_ : Ui.TargetSize -> Ui.Element UiId
        code_ =
            case level of
                Just found ->
                    Ui.columnFromBottom 6
                        [ scrolling Replay.Types.CodeViewport (\width -> Ui.column 0 (code width model found))
                        , \under -> scrolling Replay.Types.ValuesViewport (\width -> callValues width entry model found) { under | height = Just valuesHeight }
                        ]

                Nothing ->
                    Ui.fixed2 (dimText "Reading the source code...")
    in
    Ui.columnFromTop 6
        (Ui.fixed2 (breadcrumbs (Maybe.withDefault 0 target.width) entry model)
            :: (if hasChanged then
                    [ Ui.fixed2 (Ui.colorText Color.errorColor "You have changed this module since. This is the code that ran, without your changes.") ]

                else
                    []
               )
            ++ [ code_ ]
        )
        target


{-| The calls from the first to the one shown, and what else of the msg can be looked at.
-}
breadcrumbs : Int -> MsgHistory.Entry -> Model -> Ui.Element UiId
breadcrumbs width entry model =
    let
        levels : List Replay.Stepper.Level
        levels =
            Replay.Stepper.levels model.stepper

        starts : List Replay.Types.Root
        starts =
            Replay.Types.UpdateRoot :: drawRoots entry

        others : Ui.Element UiId
        others =
            List.filter (\root -> model.start /= Replay.Types.AtRoot root) starts
                |> List.map (\root -> button (Replay.Types.StartButton (Replay.Types.AtRoot root)) (rootName (List.length starts) root))
                |> Ui.row 4

        found : List (Ui.Element UiId)
        found =
            if model.wanted == Nothing then
                []

            else
                [ button Replay.Types.FoundCallsButton "Found calls" ]

        -- The last ones, as many as fit.
        first : Int
        first =
            max 0 (List.length levels - max 1 ((width - Coord.xRaw (Ui.size others) - 110 * List.length found) // 190))
    in
    Ui.leftAndRight (Units.ui width)
        (Ui.row 4
            (found
                ++ (List.indexedMap
                        (\i level ->
                            Ui.selectableButton { id = UiId.Replay (Replay.Types.LevelButton i), pad = small }
                                (i == List.length levels - 1)
                                (Ui.text (shortened 170 (Replay.Stepper.functionName level.call)))
                        )
                        levels
                        |> List.drop first
                   )
            )
        )
        others


{-| `count` is how many there are to pick from.
-}
rootName : Int -> Replay.Types.Root -> String
rootName count root =
    case root of
        Replay.Types.UpdateRoot ->
            "The update"

        Replay.Types.DrawRoot index ->
            if count == 2 then
                "The drawing after it"

            else
                "Drawing of display " ++ String.fromInt (index + 1)


{-| The calls found of the function that is looked for.
-}
foundCalls : Maybe { calls : List Replay.Stepper.FoundCall, done : Int, total : Int, isDone : Bool, problem : Maybe String } -> Int -> Maybe Time.Posix -> Model -> Ui.Element UiId
foundCalls search width newest model =
    case search of
        Just { calls, done, total, isDone, problem } ->
            let
                count : Int
                count =
                    List.length calls
            in
            Ui.column 4
                (Ui.colorText Color.dimTextColor
                    ((if not isDone then
                        String.fromInt count ++ " so far. Looking in what each msg ran: " ++ String.fromInt done ++ " of " ++ String.fromInt total ++ " done."

                      else if count == 0 then
                        "The msgs that are kept didn't call it."

                      else if count == 1 then
                        "Called once, in all the msgs that are kept."

                      else if count >= shownCalls then
                        "Called " ++ String.fromInt shownCalls ++ " times, and maybe more."

                      else
                        "Called " ++ String.fromInt count ++ " times in the msgs that are kept."
                     )
                        ++ (if model.showRoutine then
                                ""

                            else
                                " Frames, mouse moves and polling are left out."
                           )
                    )
                    :: (case problem of
                            Just text ->
                                [ wrappedText Color.errorColor width text ]

                            Nothing ->
                                []
                       )
                    ++ (List.take shownCalls calls
                            |> List.indexedMap Tuple.pair
                            |> List.sortBy (\( _, { job } ) -> -job.entry.number)
                            |> List.map (\( index, call ) -> foundCall width newest index call)
                       )
                )

        Nothing ->
            Ui.colorText Color.dimTextColor "Reading the source code..."


shownCalls : Int
shownCalls =
    100


foundCall : Int -> Maybe Time.Posix -> Int -> Replay.Stepper.FoundCall -> Ui.Element UiId
foundCall width newest index { job, call, result } =
    let
        line : String -> Inspect.Value -> Ui.Element UiId
        line name value =
            Ui.customText App.bodySize
                [ segment Color.dimTextColor (name ++ ": ")
                , segment Color.textColor (shortened (width - 60 - 8 * String.length name) (Inspect.preview value))
                ]
    in
    Ui.button { id = UiId.Replay (Replay.Types.FoundCallButton job.entry.number index), pad = small }
        (Ui.column 2
            (Ui.customText App.bodySize
                [ segment Color.linkColor (Replay.Stepper.functionName call)
                , segment Color.dimTextColor
                    (case job.root of
                        Replay.Types.UpdateRoot ->
                            "  " ++ ago newest job.entry.time ++ ", for " ++ shortened 300 (Inspect.preview job.entry.msg)

                        Replay.Types.DrawRoot _ ->
                            "  while drawing"
                    )
                ]
                :: (arguments call
                        |> List.filter (\( name, _ ) -> name /= "_")
                        |> List.map (\( name, value ) -> line name (Interpreter.Native.toInspect value))
                   )
                ++ (case result of
                        Just value ->
                            [ line "result" (Interpreter.Native.toInspect value) ]

                        Nothing ->
                            []
                   )
            )
        )


{-| The panel under the code: what the call was given and what it gave, and for `update` what that
changed.
-}
callValues : Int -> MsgHistory.Entry -> Model -> Replay.Stepper.Level -> Ui.Element UiId
callValues width entry model level =
    Ui.column 0
        ((List.indexedMap (\i ( name, value ) -> rows width model 0 [ 2, i ] name (Interpreter.Native.toInspect value)) (arguments level.call)
            |> List.concat
         )
            ++ resultRows width model level
            :: (if model.start == Replay.Types.AtRoot Replay.Types.UpdateRoot && List.isEmpty model.places then
                    changedRows width model entry

                else
                    []
               )
        )


changedRows : Int -> Model -> MsgHistory.Entry -> List (Ui.Element UiId)
changedRows width model entry =
    let
        changes : List Inspect.Change
        changes =
            Inspect.refine (entry.changes ())

        count : Int
        count =
            List.length changes
    in
    dimText
        (if count == 0 then
            "It changed nothing in the Model."

         else if count == 1 then
            "It changed this in the Model:"

         else
            "It changed " ++ String.fromInt count ++ " things in the Model:"
        )
        :: (List.take shownChanges changes |> List.indexedMap (\i change -> changeRows width model [ 1, i ] change) |> List.concat)
        ++ (if count > shownChanges then
                [ Ui.colorText Color.dimTextColor ("and " ++ String.fromInt (count - shownChanges) ++ " more") ]

            else
                []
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


{-| SkipHaltCheck: it only goes into the values that are open, which are only so many.

The row of a value, and those of what it holds if it is open.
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
                , segment Color.textColor (shortened (width - 16 * depth - 8 * String.length label - 36) (Inspect.preview value))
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

        colors : Dict Int (List ( ElmSyntax.Kind, String ))
        colors =
            List.map2 (\( row, text ) state -> ( row, ElmSyntax.highlightLine state text |> Tuple.first ))
                functionLines
                (ElmSyntax.startStates (List.map Tuple.second functionLines))
                |> Dict.fromList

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

        lineNumber : Int -> Ui.Element UiId
        lineNumber row =
            plainButton (Replay.Types.LineButton row)
                (Ui.monoColorText Color.lineNumberColor (String.padLeft numberWidth ' ' (String.fromInt row) ++ "  "))

        wrapMarker : Ui.Element UiId
        wrapMarker =
            Ui.monoColorText Color.wrapMarkerColor (String.padLeft (numberWidth + 2) ' ' Sprite.wrapMarker)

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

                            after : List (Ui.Element UiId)
                            after =
                                [ callsLink row callsAfter
                                , case note of
                                    After texts_ ->
                                        Ui.monoColorText Color.codeCommentColor ("    " ++ texts_)

                                    Under _ ->
                                        Ui.empty
                                ]

                            line : Ui.Element UiId
                            line =
                                case
                                    linePieces (Dict.get row colors |> Maybe.withDefault []) (Dict.get row links |> Maybe.withDefault [])
                                        |> wrappedPieces (max 20 (width // characterWidth - numberWidth - 2))
                                        |> List.map (List.map pieceView)
                                of
                                    [ only ] ->
                                        Ui.row 0 (lineNumber row :: only ++ after)

                                    first :: others ->
                                        Ui.column 0
                                            (Ui.row 0 (lineNumber row :: first)
                                                :: List.map (\pieces -> Ui.row 0 (wrapMarker :: pieces)) others
                                                ++ [ Ui.row 0 after ]
                                            )

                                    [] ->
                                        lineNumber row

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

        texts : List String
        texts =
            List.filterMap (\item -> Maybe.map (\value -> item.text ++ " = " ++ value) (brief item.value)) names

        together : String
        together =
            String.join ", " texts

        indent : Int
        indent =
            used - String.length (String.trimLeft text) + 4 |> min (room // 2)
    in
    if used + String.length together <= room then
        After together

    else
        Under (List.map (\value -> String.repeat indent " " ++ cut (room - indent) value) texts)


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


{-| Part of a line of code: the name of a function that can be stepped into, or anything else.
-}
type alias Piece =
    { runs : List ( ElmSyntax.Kind, String ), link : Maybe Replay.Types.UiId }


{-| The line's text in its colours, with the functions it calls as links.
-}
linePieces : List ( ElmSyntax.Kind, String ) -> List Link -> List Piece
linePieces runs links =
    let
        go : Int -> List ( ElmSyntax.Kind, String ) -> List Link -> List Piece
        go from left linksLeft =
            case linksLeft of
                { key, id } :: rest ->
                    let
                        ( ( row, column ), ( endRow, endColumn ) ) =
                            key
                    in
                    if row == endRow && column - 1 >= from then
                        let
                            ( before, after ) =
                                splitRuns (column - 1 - from) left

                            ( name, afterName ) =
                                splitRuns (endColumn - column) after
                        in
                        { runs = before, link = Nothing } :: { runs = name, link = Just id } :: go (endColumn - 1) afterName rest

                    else
                        go from left rest

                [] ->
                    [ { runs = left, link = Nothing } ]
    in
    go 0 runs links


{-| The rows a line takes when `room` characters fit in one.
-}
wrappedPieces : Int -> List Piece -> List (List Piece)
wrappedPieces room pieces =
    let
        go : Int -> Int -> List Piece -> List (List Piece) -> List Piece -> List (List Piece)
        go stepsLeft left row before rest =
            if stepsLeft <= 0 then
                List.reverse (List.reverse row :: before)

            else
                case rest of
                    piece :: more ->
                        let
                            length : Int
                            length =
                                String.length (runsText piece.runs)
                        in
                        if length <= left then
                            go (stepsLeft - 1) (left - length) (piece :: row) before more

                        else
                            let
                                ( fits, over ) =
                                    splitRuns left piece.runs
                            in
                            go (stepsLeft - 1) room [] (List.reverse ({ piece | runs = fits } :: row) :: before) ({ piece | runs = over } :: more)

                    [] ->
                        List.reverse (List.reverse row :: before)
    in
    go (List.length pieces + 2 * String.length (runsText (List.concatMap .runs pieces))) room [] [] pieces


pieceView : Piece -> Ui.Element UiId
pieceView { runs, link } =
    case link of
        Just id ->
            plainButton id (linkText (runsText runs))

        Nothing ->
            coloredCode runs


runsText : List ( ElmSyntax.Kind, String ) -> String
runsText runs =
    String.concat (List.map Tuple.second runs)


coloredCode : List ( ElmSyntax.Kind, String ) -> Ui.Element UiId
coloredCode runs =
    Ui.customText Sprite.Small
        (List.map (\( kind, text ) -> { text = text, color = CodeEditor.kindColor kind, font = Sprite.Mono, decorations = [], link = Nothing }) runs)


{-| The first `length` characters, and the rest.
-}
splitRuns : Int -> List ( ElmSyntax.Kind, String ) -> ( List ( ElmSyntax.Kind, String ), List ( ElmSyntax.Kind, String ) )
splitRuns length runs =
    case runs of
        ( kind, text ) :: rest ->
            if length <= 0 then
                ( [], runs )

            else if String.length text <= length then
                splitRuns (length - String.length text) rest |> Tuple.mapFirst ((::) ( kind, text ))

            else
                ( [ ( kind, String.left length text ) ], ( kind, String.dropLeft length text ) :: rest )

        [] ->
            ( [], [] )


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
