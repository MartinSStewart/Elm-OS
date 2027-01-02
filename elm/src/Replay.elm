module Replay exposing
    ( Model
    , OutMsg(..)
    , audio
    , findCalls
    , frame
    , hover
    , init
    , isShown
    , leave
    , logSearchStyle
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

Its other side is the log of months (AuditLog.elm): only a line of text for each msg and effect.

It has its own Model, next to the Code app's, and Main shows this instead of the Code app's own view
while `isShown`.

-}

import App
import AuditLog exposing (AuditLog)
import Clock
import Code
import CodeEditor
import Color exposing (Color)
import Coord exposing (Coord)
import Date exposing (Date)
import Dict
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
import TextInput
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

    -- The part of the code that was clicked, whose value is shown, and the one under the mouse.
    , picked : Maybe Replay.Types.Spot
    , hovered : Maybe Replay.Types.Spot

    -- The values shown open, by their paths.
    , expanded : Set (List Int)
    , stepper : Replay.Stepper.Stepper

    -- The page of the log that is shown, instead of the msgs of the last minutes.
    , log : Maybe LogPage
    }


type alias LogPage =
    { reader : AuditLog.Reader

    -- Where the newer pages start, the one after this first.
    , newer : List (Maybe AuditLog.EntryId)
    , start : Maybe AuditLog.EntryId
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
      -- Puts text on the clipboard.
    | Copy String


init : Model
init =
    { isShown = False
    , selected = Nothing
    , start = Replay.Types.AtRoot Replay.Types.UpdateRoot
    , places = []
    , wanted = Nothing
    , showRoutine = False
    , showList = True
    , picked = Nothing
    , hovered = Nothing
    , expanded = Set.empty
    , stepper = Replay.Stepper.empty
    , log = Nothing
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


onClick : Maybe Int -> MsgHistory -> App.Event Replay.Types.UiId -> Replay.Types.UiId -> Model -> ( Model, OutMsg )
onClick utcOffsetMinutes history event id model =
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
            ( { model
                | selected = Just number
                , start = Replay.Types.AtRoot Replay.Types.UpdateRoot
                , showList = not (Code.narrow event.size)
              }
                |> goTo []
            , SetRecording False
            )

        Replay.Types.ShowRoutineCheckbox ->
            ( { model | showRoutine = not model.showRoutine }, NoOutMsg )

        Replay.Types.RecentTab ->
            ( { model | log = Nothing }, NoOutMsg )

        Replay.Types.LogTab ->
            if model.log == Nothing then
                -- The msg that was looked at is let go, as the list of them isn't there any more.
                ( showLog utcOffsetMinutes event [] AuditLog.newest (recordAgain True model), SetRecording True )

            else
                ( model, NoOutMsg )

        Replay.Types.LogSearchInput ->
            ( model, NoOutMsg )

        Replay.Types.LogNewestButton ->
            ( showLog utcOffsetMinutes event [] AuditLog.newest model, NoOutMsg )

        Replay.Types.LogNewerButton ->
            case Maybe.map .newer model.log of
                Just (start :: newer) ->
                    ( showLog utcOffsetMinutes event newer start model, NoOutMsg )

                Just [] ->
                    ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Replay.Types.LogOlderButton ->
            case model.log of
                Just page ->
                    case AuditLog.older page.reader of
                        Just start ->
                            ( showLog utcOffsetMinutes event (page.start :: page.newer) (Just start) model, NoOutMsg )

                        Nothing ->
                            ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Replay.Types.LogCopyButton ->
            case model.log of
                Just page ->
                    ( model, Copy (AuditLog.copyText (Maybe.withDefault 0 utcOffsetMinutes) page.reader) )

                Nothing ->
                    ( model, NoOutMsg )

        Replay.Types.LogViewport ->
            ( model, NoOutMsg )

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

        Replay.Types.StackViewport ->
            ( model, NoOutMsg )

        Replay.Types.SpotButton spot ->
            let
                calls : List ( Replay.Types.Place, Interpreter.Machine.Call )
                calls =
                    Replay.Stepper.current model.stepper
                        |> Maybe.map (Replay.Stepper.callsAt spot)
                        |> Maybe.withDefault []
            in
            case ( event.ctrl, calls ) of
                ( True, [ ( place, _ ) ] ) ->
                    ( goTo (model.places ++ [ place ]) model, NoOutMsg )

                _ ->
                    -- What was open of the last one's value says nothing about this one's.
                    ( { model
                        | picked = Just spot
                        , expanded = Set.filter (\path -> List.head path /= Just pickedPath) model.expanded
                      }
                    , NoOutMsg
                    )

        Replay.Types.ValuesViewport ->
            ( model, NoOutMsg )

        Replay.Types.ValueButton path ->
            ( { model | expanded = toggled path model.expanded }, NoOutMsg )


{-| Shows the page of the log that starts at `start`, with what is searched for.
-}
showLog :
    Maybe Int
    -> App.Event Replay.Types.UiId
    -> List (Maybe AuditLog.EntryId)
    -> Maybe AuditLog.EntryId
    -> Model
    -> Model
showLog utcOffsetMinutes event newer start model =
    { model
        | log =
            Just
                { reader =
                    AuditLog.reader
                        (Maybe.withDefault 0 utcOffsetMinutes)
                        (Ui.getTextInput (UiId.Replay Replay.Types.LogSearchInput) event).current.text
                        start
                , newer = newer
                , start = start
                }
    }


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
    { model | places = places, picked = Nothing, hovered = Nothing, expanded = Set.empty }


onKey : App.Event Replay.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Replay.Types.UiId -> Replay.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| The log is searched as it is typed. That is the only text box.
-}
onTextInput : Maybe Int -> App.Event Replay.Types.UiId -> Replay.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput utcOffsetMinutes event _ _ model =
    if model.log == Nothing then
        ( model, NoOutMsg )

    else
        ( showLog utcOffsetMinutes event [] AuditLog.newest model, NoOutMsg )



-- RUNNING IT AGAIN


{-| What is under the mouse, as a frame is drawn.
-}
hover : Maybe Replay.Types.UiId -> Model -> Model
hover id model =
    let
        hovered : Maybe Replay.Types.Spot
        hovered =
            case id of
                Just (Replay.Types.SpotButton spot) ->
                    Just spot

                _ ->
                    Nothing
    in
    if hovered == model.hovered then
        model

    else
        { model | hovered = hovered }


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


{-| Runs the interpreter a little further, for what is shown, or reads the log a little further.
-}
frame : AuditLog -> MsgHistory -> Model -> Model
frame auditLog history model =
    case model.log of
        Just page ->
            if model.isShown then
                { model | log = Just { page | reader = AuditLog.read auditLog page.reader } }

            else
                model

        Nothing ->
            interpret history model


interpret : MsgHistory -> Model -> Model
interpret history model =
    if model.isShown then
        let
            search : Maybe { for : Replay.Stepper.SearchFor, jobs : () -> List Replay.Stepper.Job }
            search =
                Maybe.map
                    (\function ->
                        { for =
                            { function = function
                            , withRoutine = model.showRoutine
                            , newest = MsgHistory.newestNumber history
                            }
                        , jobs =
                            \() ->
                                jobs
                                    function
                                    (MsgHistory.entries history
                                        |> List.filter (\entry -> model.showRoutine || not entry.isRoutine)
                                    )
                        }
                    )
                    model.wanted

            stepped :
                Maybe { entry : MsgHistory.Entry, start : Replay.Types.Start, places : List Replay.Types.Place }
                -> Model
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
            List.partition
                (\entry -> List.any (\change -> List.head change.path == Just field) (entry.changes ()))
                newestFirst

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
modules need no way to them, `msgs`. `both` goes on top of what it shows (Ui.tabSection).
-}
tabs : Model -> { both : Ui.Element UiId, msgs : Ui.Element UiId }
tabs model =
    { both =
        Ui.tabRow Code.tabPadding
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
view :
    { size : Coord Units.UiPixels, versionHere : String -> Code.VersionHere, utcOffsetMinutes : Maybe Int }
    -> MsgHistory
    -> Model
    -> Ui.Element UiId
view { size, versionHere, utcOffsetMinutes } history model =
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
                (Ui.rowBottom 6 [ (tabs model).both, App.heading title ])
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
                    Ui.fixed2
                        (dimText
                            "The code that ran for a msg shows here. Clicking one stops the recording, and nothing else."
                        )

                ForgottenMsg ->
                    Ui.fixed2 (dimText "This msg was forgotten, as memory ran low.")

                PickedMsg _ ->
                    msgPane level (version == Code.ChangedVersion) model

                FoundCalls _ ->
                    scrolling
                        Replay.Types.FoundCallsViewport
                        (\width ->
                            foundCalls (Replay.Stepper.foundCalls model.stepper) width (newestTime history) model
                        )

        recent : Ui.TargetSize -> Ui.Element UiId
        recent =
            if not (Code.narrow size) then
                Ui.rowFromLeftTop gap [ list, pane ]

            else if model.showList then
                list

            else
                pane
    in
    Ui.el2
        { pad = { top = 8, bottom = 8, left = 8, right = 8 }, style = Ui.NoBorderOrFill }
        (Ui.columnFromTop 0
            [ Ui.fixed2 header
            , Ui.tabSection (Ui.padXY Code.tabSectionPad Code.tabSectionPad)
                (case model.log of
                    Just page ->
                        logPane (Maybe.withDefault 0 utcOffsetMinutes) page

                    Nothing ->
                        recent
                )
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


{-| What switches between the msgs of the last minutes and the log.
-}
sides : Bool -> Ui.Element UiId
sides isLog =
    Ui.radioRow small
        [ { id = UiId.Replay Replay.Types.RecentTab, isSelected = not isLog, label = Ui.text "Last minutes" }
        , { id = UiId.Replay Replay.Types.LogTab, isSelected = isLog, label = Ui.text "Months" }
        ]


logSearchStyle : TextInput.Style
logSearchStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 240, masked = False }


{-| A page of the log, the newest first.
-}
logPane : Int -> LogPage -> Ui.TargetSize -> Ui.Element UiId
logPane utcOffsetMinutes page =
    let
        found : List AuditLog.Entry
        found =
            page.reader.found

        older : List (Ui.Element UiId)
        older =
            if AuditLog.older page.reader == Nothing then
                []

            else
                [ button Replay.Types.LogOlderButton "Older" ]

        newer : List (Ui.Element UiId)
        newer =
            if List.isEmpty page.newer then
                []

            else
                [ button Replay.Types.LogNewerButton "Newer" ]
    in
    Ui.columnFromTop 6
        [ Ui.fixed2
            (Ui.row 6
                [ sides True
                , Ui.textInput { id = UiId.Replay Replay.Types.LogSearchInput, style = logSearchStyle, isValid = True }
                , dimText "Search for words, or a day such as 2026-12-28"
                ]
            )
        , Ui.fixed2
            (Ui.row 6
                (button Replay.Types.LogNewestButton "Newest"
                    :: newer
                    ++ older
                    ++ (if List.isEmpty found then
                            []

                        else
                            [ button Replay.Types.LogCopyButton "Copy these" ]
                       )
                    ++ [ dimText
                            (case page.reader.state of
                                AuditLog.Reading ->
                                    "Searching..."

                                AuditLog.PageFull ->
                                    ""

                                AuditLog.AtEnd ->
                                    if List.isEmpty found then
                                        "Nothing found"

                                    else
                                        "That is all"
                            )
                       ]
                )
            )
        , scrolling Replay.Types.LogViewport (\width -> Ui.column 2 (logRows width utcOffsetMinutes Nothing found))
        ]


{-| The entries, with the day above the first one of each. `day` is that of the entry above these.
-}
logRows : Int -> Int -> Maybe Date -> List AuditLog.Entry -> List (Ui.Element UiId)
logRows width utcOffsetMinutes day entries =
    case entries of
        entry :: rest ->
            let
                entryDay : Maybe Date
                entryDay =
                    AuditLog.entryDate utcOffsetMinutes entry
            in
            (case ( entryDay, entryDay == day ) of
                ( Just date, False ) ->
                    [ App.heading (Clock.date date) ]

                _ ->
                    []
            )
                ++ logRow width utcOffsetMinutes entry
                :: logRows width utcOffsetMinutes entryDay rest

        [] ->
            []


logRow : Int -> Int -> AuditLog.Entry -> Ui.Element UiId
logRow width utcOffsetMinutes entry =
    let
        time : Maybe Time.Posix -> String
        time at =
            Maybe.map (Clock.timeWithSeconds utcOffsetMinutes) at |> Maybe.withDefault "-"
    in
    Ui.customTextWrapped App.bodySize
        (Units.ui width)
        [ segment Color.dimTextColor (time entry.from ++ "  ")
        , case entry.source of
            AuditLog.User ->
                segment Color.linkColor entry.text

            AuditLog.Host ->
                segment Color.dimTextColor entry.text

            AuditLog.Asked ->
                segment Color.textColor entry.text
        , segment Color.dimTextColor
            ((if entry.count > 1 then
                "  " ++ String.fromInt entry.count ++ " times, until " ++ time entry.to

              else
                ""
             )
                ++ (if entry.bytes > 0 then
                        "  " ++ sizeText entry.bytes

                    else
                        ""
                   )
            )
        ]


sizeText : Int -> String
sizeText bytes =
    if bytes < 1000 then
        String.fromInt bytes ++ " bytes"

    else if bytes < 1000000 then
        String.fromInt (bytes // 1000) ++ " KB"

    else
        String.fromInt (bytes // 1000000) ++ " MB"


controls : Bool -> Model -> Ui.Element UiId
controls isRecording model =
    Ui.column 4
        [ sides False
        , if isRecording then
            dimText "Recording. Click a msg."

          else
            button Replay.Types.RecordButton "Record again"
        , Ui.checkbox
            { id = UiId.Replay Replay.Types.ShowRoutineCheckbox, pad = small, isChecked = model.showRoutine }
            (Ui.text "Frames, mouse, polling")
        ]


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
    case MsgHistory.newest { count = listLength, withRoutine = model.showRoutine } history of
        [] ->
            Ui.colorText Color.dimTextColor "No msgs yet."

        shown ->
            Ui.column 1 (List.map (\entry -> msgButton newest (isPicked entry) entry) shown)


newestTime : MsgHistory -> Maybe Time.Posix
newestTime history =
    MsgHistory.newest { count = 1, withRoutine = True } history |> List.head |> Maybe.andThen .time


msgButton : Maybe Time.Posix -> Bool -> MsgHistory.Entry -> Ui.Element UiId
msgButton newest isPicked entry =
    Ui.selectableButton
        { id = UiId.Replay (Replay.Types.MsgButton entry.number), pad = small }
        isPicked
        (Ui.customText App.bodySize
            [ segment Color.dimTextColor (ago newest entry.time ++ "  ")
            , segment
                Color.textColor
                (shortened (listWidth - 90 - 9 * String.length entry.note) (Inspect.preview entry.msg))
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
msgPane : Maybe Replay.Stepper.Level -> Bool -> Model -> Ui.TargetSize -> Ui.Element UiId
msgPane level hasChanged model =
    let
        code_ : Ui.TargetSize -> Ui.Element UiId
        code_ =
            case level of
                Just found ->
                    Ui.columnFromBottom 6
                        [ scrolling Replay.Types.CodeViewport (\width -> Ui.column 0 (code width model found))
                        , \under ->
                            scrolling
                                Replay.Types.ValuesViewport
                                (\width -> callValues width model found)
                                { under | height = Just valuesHeight }
                        ]

                Nothing ->
                    Ui.fixed2 (dimText "Reading the source code...")
    in
    Ui.rowFromLeftTop gap
        [ \target ->
            Ui.viewport2
                (UiId.Replay Replay.Types.StackViewport)
                (Ui.fixed2 (callStack model))
                { target | width = Just stackWidth }
        , Ui.columnFromTop 6
            ((if hasChanged then
                [ Ui.fixed2
                    (Ui.colorText
                        Color.errorColor
                        "You have changed this module since. This is the code that ran, without your changes."
                    )
                ]

              else
                []
             )
                ++ [ code_ ]
            )
        ]


stackWidth : Int
stackWidth =
    220


{-| The calls from the first to the one shown, each in the one above it, and what else of the msg can be
looked at.
-}
callStack : Model -> Ui.Element UiId
callStack model =
    let
        levels : List Replay.Stepper.Level
        levels =
            Replay.Stepper.levels model.stepper

        starts : List Replay.Types.Root
        starts =
            Replay.Types.UpdateRoot
                :: List.map Replay.Types.DrawRoot (List.range 0 ((Replay.Stepper.about model.stepper).displayCount - 1))
    in
    Ui.column 1
        ((if model.wanted == Nothing then
            []

          else
            [ button Replay.Types.FoundCallsButton "Found calls" ]
         )
            ++ List.indexedMap
                (\i level ->
                    Ui.selectableButton { id = UiId.Replay (Replay.Types.LevelButton i), pad = small }
                        (i == List.length levels - 1)
                        (Ui.text (shortened (stackWidth - 30) (Replay.Stepper.functionName level.call)))
                )
                levels
            ++ dimText "Of the same msg:"
            :: (List.filter (\root -> model.start /= Replay.Types.AtRoot root) starts
                    |> List.map
                        (\root ->
                            button
                                (Replay.Types.StartButton (Replay.Types.AtRoot root))
                                (rootName (List.length starts) root)
                        )
               )
        )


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
foundCalls :
    Maybe { calls : List Replay.Stepper.FoundCall, done : Int, total : Int, isDone : Bool, problem : Maybe String }
    -> Int
    -> Maybe Time.Posix
    -> Model
    -> Ui.Element UiId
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
                        String.fromInt count
                            ++ " so far. Looking in what each msg ran: "
                            ++ String.fromInt done
                            ++ " of "
                            ++ String.fromInt total
                            ++ " done."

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
                            "  "
                                ++ ago newest job.entry.time
                                ++ ", for "
                                ++ shortened 300 (Inspect.preview job.entry.msg)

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


{-| The panel under the code: the value of the part of it that was clicked, then what the call was given
and what it gave, and for `update` what that changed.
-}
callValues : Int -> Model -> Replay.Stepper.Level -> Ui.Element UiId
callValues width model level =
    Ui.column 0
        ((case model.picked of
            Just spot ->
                pickedRows width model level spot

            Nothing ->
                [ dimText "Click a part of the code to see what it gave. Ctrl+click a function to step into it." ]
         )
            ++ dimText (Replay.Stepper.functionName level.call ++ " was called with:")
            :: (List.indexedMap
                    (\i ( name, value ) -> rows width model 0 [ 2, i ] name (Interpreter.Native.toInspect value))
                    (arguments level.call)
                    |> List.concat
               )
            ++ resultRows width model level
            :: (if model.start == Replay.Types.AtRoot Replay.Types.UpdateRoot && List.isEmpty model.places then
                    changedRows width model

                else
                    []
               )
        )


{-| The first of the path of what is open in the value of the part of the code that was clicked.
-}
pickedPath : Int
pickedPath =
    5


pickedRows : Int -> Model -> Replay.Stepper.Level -> Replay.Types.Spot -> List (Ui.Element UiId)
pickedRows width model level spot =
    let
        isRunning : Bool
        isRunning =
            case level.machine.status of
                Interpreter.Machine.Running _ ->
                    True

                Interpreter.Machine.Finished _ ->
                    False

                Interpreter.Machine.Stuck _ ->
                    False

        calls : List ( Replay.Types.Place, Interpreter.Machine.Call )
        calls =
            Replay.Stepper.callsAt spot level

        stepButton : ( Replay.Types.Place, String ) -> Ui.Element UiId
        stepButton ( place, text ) =
            Ui.el { pad = { left = 0, right = 0, top = 1, bottom = 1 }, style = Ui.NoBorderOrFill }
                (button (Replay.Types.PlaceButton place) (shortened (width - 20) text))
    in
    case spot of
        Replay.Types.ValueAt key ->
            (case Dict.get key level.machine.opened.values of
                Just value ->
                    rows
                        width
                        model
                        0
                        [ pickedPath ]
                        (cut 60 (textAt key level.lines))
                        (Interpreter.Native.toInspect value)

                Nothing ->
                    [ dimText
                        (if isRunning then
                            "The interpreter hasn't got to that yet."

                         else
                            "That didn't run."
                        )
                    ]
            )
                ++ (case Replay.Stepper.callsAround key level of
                        [] ->
                            []

                        [ _ ] ->
                            []

                        around ->
                            [ dimText
                                ("In the first of the "
                                    ++ countText (List.length around)
                                    ++ " calls of the function it is in."
                                )
                            ]
                   )
                ++ (if List.isEmpty calls then
                        []

                    else
                        [ dimText "Ctrl+click it to step into it." ]
                   )

        Replay.Types.FunctionAt _ _ ->
            case calls of
                [] ->
                    [ dimText "This function wasn't called here." ]

                _ ->
                    dimText
                        (if List.length calls == 1 then
                            "This function was called once:"

                         else
                            "This function was called " ++ countText (List.length calls) ++ " times:"
                        )
                        :: List.map
                            (\( place, call ) ->
                                stepButton
                                    ( place
                                    , "Step into the call with "
                                        ++ String.join
                                            ", "
                                            (List.map
                                                (\( name, value ) ->
                                                    name
                                                        ++ " = "
                                                        ++ Inspect.preview (Interpreter.Native.toInspect value)
                                                )
                                                (arguments call)
                                            )
                                    )
                            )
                            calls


countText : Int -> String
countText count =
    if count >= Interpreter.Machine.mostInner then
        String.fromInt count ++ " or more"

    else
        String.fromInt count


changedRows : Int -> Model -> List (Ui.Element UiId)
changedRows width model =
    let
        changes : List Inspect.Change
        changes =
            (Replay.Stepper.about model.stepper).changes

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
        :: (List.take shownChanges changes
                |> List.indexedMap (\i change -> changeRows width model [ 1, i ] change)
                |> List.concat
           )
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
                , segment
                    Color.textColor
                    (shortened (width - 16 * depth - 8 * String.length label - 36) (Inspect.preview value))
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
                    List.indexedMap
                        (\i ( name, child ) -> rows width model (depth + 1) (path ++ [ i ]) name child)
                        inside
                        |> List.concat

                else
                    []
               )


arguments : Interpreter.Machine.Call -> List ( String, Interpreter.Types.Value )
arguments call =
    case call.function of
        Interpreter.Types.Function (Interpreter.Types.Closure closure) had ->
            List.map2
                (\pattern value -> ( parameterName pattern, value ))
                closure.code.parameters
                (List.reverse had ++ call.arguments)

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
                                    [ wrappedText
                                        Color.dimTextColor
                                        width
                                        "Some of the result depends on LargeData that wasn't kept. The interpreter got the same as the program did for the rest."
                                    ]

                                else
                                    [ Ui.colorText
                                        Color.successColor
                                        "The interpreter got the same Model as the program did."
                                    ]

                            Just differences ->
                                wrappedText
                                    Color.errorColor
                                    width
                                    "The interpreter got something else than the program did, so don't trust the values below:"
                                    :: (List.indexedMap
                                            (\i change -> changeRows width model [ 4, i ] change)
                                            (List.take 10 differences)
                                            |> List.concat
                                       )
                       )

            Interpreter.Machine.Stuck problem ->
                [ wrappedText Color.errorColor width problem ]

            Interpreter.Machine.Running _ ->
                (case level.known of
                    Just value ->
                        rows width model 0 [ 3 ] "result" (Interpreter.Native.toInspect value)

                    Nothing ->
                        []
                )
                    ++ [ Ui.colorText
                            Color.dimTextColor
                            ("Running: " ++ String.fromInt (level.machine.steps // 1000) ++ " thousand steps so far")
                       ]
        )


wrappedText : Color -> Int -> String -> Ui.Element UiId
wrappedText color width text =
    Ui.customTextWrapped App.bodySize (Units.ui (max 100 width)) [ segment color text ]


code : Int -> Model -> Replay.Stepper.Level -> List (Ui.Element UiId)
code width model level =
    let
        isRunning : Bool
        isRunning =
            case level.machine.status of
                Interpreter.Machine.Running _ ->
                    True

                Interpreter.Machine.Finished _ ->
                    False

                Interpreter.Machine.Stuck _ ->
                    False

        skippedRows : Set Int
        skippedRows =
            Replay.Stepper.skippedRows level
                |> List.concatMap (\{ from, to } -> List.range from to)
                |> Set.fromList

        numberWidth : Int
        numberWidth =
            List.foldl (\{ row } _ -> row) 0 level.lines |> String.fromInt |> String.length

        gutter : String -> Ui.Element UiId
        gutter text =
            Ui.monoColorText Color.lineNumberColor (String.padLeft numberWidth ' ' text ++ "  ")

        wrapMarker : Ui.Element UiId
        wrapMarker =
            Ui.monoColorText Color.wrapMarkerColor (String.padLeft (numberWidth + 2) ' ' Sprite.wrapMarker)

        lineView : Replay.Stepper.Line -> List (Ui.Element UiId)
        lineView { row, pieces } =
            wrappedPieces (max 20 (width // characterWidth - numberWidth - 2)) pieces
                |> List.indexedMap
                    (\i part ->
                        Ui.row 0
                            ((if i == 0 then
                                gutter (String.fromInt row)

                              else
                                wrapMarker
                             )
                                :: List.map (pieceView model row) part
                            )
                    )

        go : List Replay.Stepper.Line -> { found : List (Ui.Element UiId), skipping : Int } -> List (Ui.Element UiId)
        go left state =
            case left of
                [] ->
                    List.reverse (skippedNote isRunning state.skipping state.found)

                line :: rest ->
                    if
                        Set.member line.row skippedRows
                            || (state.skipping > 0 && String.trim (runsText (List.concatMap .runs line.pieces)) == "")
                    then
                        go rest { state | skipping = state.skipping + 1 }

                    else
                        go rest
                            { found = List.reverse (lineView line) ++ skippedNote isRunning state.skipping state.found
                            , skipping = 0
                            }
    in
    go level.lines { found = [], skipping = 0 }


skippedNote : Bool -> Int -> List (Ui.Element UiId) -> List (Ui.Element UiId)
skippedNote isRunning count found =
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
                ++ (if isRunning then
                        " not run so far"

                    else
                        " that didn't run"
                   )
            )
            :: found


{-| Of the small monospace font.
-}
characterWidth : Int
characterWidth =
    10


cut : Int -> String -> String
cut length text =
    if String.length text > length then
        String.left (length - 3) text ++ "..."

    else
        text


{-| The rows a line takes when `room` characters fit in one.
-}
wrappedPieces : Int -> List Replay.Stepper.Piece -> List (List Replay.Stepper.Piece)
wrappedPieces room pieces =
    let
        go :
            Int
            -> Int
            -> List Replay.Stepper.Piece
            -> List (List Replay.Stepper.Piece)
            -> List Replay.Stepper.Piece
            -> List (List Replay.Stepper.Piece)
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
                            go
                                (stepsLeft - 1)
                                room
                                []
                                (List.reverse ({ piece | runs = fits } :: row) :: before)
                                ({ piece | runs = over, column = piece.column + left } :: more)

                    [] ->
                        List.reverse (List.reverse row :: before)
    in
    go (List.length pieces + 2 * String.length (runsText (List.concatMap .runs pieces))) room [] [] pieces


{-| Underlined if it is in what is under the mouse, and filled if it is in what was clicked.
-}
pieceView : Model -> Int -> Replay.Stepper.Piece -> Ui.Element UiId
pieceView model row { column, runs, spot } =
    let
        isPartOf : Maybe Replay.Types.Spot -> Bool
        isPartOf other =
            case other of
                Just found ->
                    spot == other || isIn (placeOf found) ( row, column )

                Nothing ->
                    False
    in
    case spot of
        Just found ->
            Ui.elWithId (UiId.Replay (Replay.Types.SpotButton found))
                { pad = Ui.noPadding
                , style =
                    if isPartOf model.picked then
                        Ui.FillOnly Color.selectionColor

                    else
                        Ui.NoBorderOrFill
                }
                (coloredCode (isPartOf model.hovered) runs)

        Nothing ->
            coloredCode False runs


placeOf : Replay.Types.Spot -> Interpreter.Machine.Key
placeOf spot =
    case spot of
        Replay.Types.ValueAt key ->
            key

        Replay.Types.FunctionAt key _ ->
            key


isIn : Interpreter.Machine.Key -> ( Int, Int ) -> Bool
isIn ( from, to ) position =
    from <= position && position < to


runsText : List ( ElmSyntax.Kind, String ) -> String
runsText runs =
    String.concat (List.map Tuple.second runs)


coloredCode : Bool -> List ( ElmSyntax.Kind, String ) -> Ui.Element UiId
coloredCode isUnderlined runs =
    let
        decorations : List Sprite.Decoration
        decorations =
            if isUnderlined then
                [ Sprite.Underline ]

            else
                []
    in
    Ui.customText Sprite.Small
        (List.map
            (\( kind, text ) ->
                { text = text
                , color = CodeEditor.kindColor kind
                , font = Sprite.Mono
                , decorations = decorations
                , link = Nothing
                }
            )
            runs
        )


{-| The first `length` characters, and the rest.
-}
splitRuns :
    Int
    -> List ( ElmSyntax.Kind, String )
    -> ( List ( ElmSyntax.Kind, String ), List ( ElmSyntax.Kind, String ) )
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
textAt : Interpreter.Machine.Key -> List Replay.Stepper.Line -> String
textAt ( ( row, column ), ( endRow, endColumn ) ) lines =
    let
        first : String
        first =
            List.filter (\line -> line.row == row) lines
                |> List.concatMap .pieces
                |> List.concatMap .runs
                |> runsText
    in
    if row == endRow then
        String.slice (column - 1) (endColumn - 1) first

    else
        String.dropLeft (column - 1) first ++ " ..."


shortened : Int -> String -> String
shortened width text =
    Sprite.ellipsis App.bodySize App.sans (Units.ui (max 50 width)) text


segment : Color -> String -> Sprite.Segment
segment color text =
    { text = text, color = color, font = App.sans, decorations = [], link = Nothing }
