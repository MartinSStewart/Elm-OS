module Calendar exposing
    ( Link
    , Model
    , OutMsg(..)
    , audio
    , eventInputStyle
    , httpResponse
    , init
    , linkInputStyle
    , nextReminder
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , tick
    , view
    , windowSizes
    )

{-| The Calendar app: the time and time zone, a month with the events added here, and events
from online calendars (their iCal links, read only). A reminder says so shortly before each
event that has a time of day.
-}

import App
import Calendar.ICal
import Calendar.LinkId
import Calendar.Types
import Calendar.Zone
import Clock
import Color
import Coord exposing (Coord)
import Date exposing (Date)
import Dict exposing (Dict)
import Effect
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Set exposing (Set)
import Sprite
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units
import Weather


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The day looked at (Date.toRataDie). Nothing: today, whichever that is.
      selected : Maybe Int
    , -- The events added here, by day. One with a time starts with it: "15:00 Dentist".
      events : Dict Int (List String)
    , typedEvent : String
    , links : List Link
    , nextLinkId : Int
    , typedLink : String
    , -- What is wrong with the link last typed.
      linkProblem : Maybe String
    , -- The reminders given, by start (UTC minutes) and title, so that each is given once,
      -- also after a restart or a new copy of an online calendar.
      reminded : Set ( Int, String )
    , -- The minute reminders were last looked for.
      remindersChecked : Int
    , -- When the online calendars were last asked for.
      fetched : Maybe Time.Posix
    }


{-| An online calendar.
-}
type alias Link =
    { id : Calendar.LinkId.LinkId
    , url : String
    , -- The last copy that came, kept for when there is no network.
      calendar : Maybe Calendar.ICal.Calendar
    , problem : Maybe String
    }


{-| What the app asks of the OS. Main does what each one says (`calendarApp`).
-}
type OutMsg
    = NoOutMsg
    | ClearTextBox Calendar.Types.UiId
      -- Addresses to fetch, each with its link's id.
    | Fetch (List ( Calendar.LinkId.LinkId, String ))
      -- The address of the link just added: clear its box and fetch it.
    | LinkAdded Calendar.LinkId.LinkId String


init : Model
init =
    { selected = Nothing
    , events = Dict.empty
    , typedEvent = ""
    , links = []
    , nextLinkId = 0
    , typedLink = ""
    , linkProblem = Nothing
    , reminded = Set.empty
    , remindersChecked = 0
    , fetched = Nothing
    }


{-| How long before an event starts its reminder comes, in minutes.
-}
reminderMinutes : Int
reminderMinutes =
    10



-- EVENTS (see App.Handlers)


{-| The window opened.
-}
onAppOpen : App.Event Calendar.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen event model =
    fetchAll event.time model


{-| The window closed.
-}
onAppClose : App.Event Calendar.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| One of the app's elements was clicked. The offset from UTC (in minutes) says which day
today is.
-}
onClick : Maybe Int -> App.Event Calendar.Types.UiId -> Calendar.Types.UiId -> Model -> ( Model, OutMsg )
onClick utcOffsetMinutes event id model =
    case id of
        Calendar.Types.PreviousMonthButton ->
            ( addMonths -1 (today utcOffsetMinutes event.time) model, NoOutMsg )

        Calendar.Types.NextMonthButton ->
            ( addMonths 1 (today utcOffsetMinutes event.time) model, NoOutMsg )

        Calendar.Types.TodayButton ->
            ( { model | selected = Nothing }, NoOutMsg )

        Calendar.Types.DayButton day ->
            ( { model | selected = Just day }, NoOutMsg )

        Calendar.Types.AddEventButton ->
            addEvent (today utcOffsetMinutes event.time) model

        Calendar.Types.DeleteEventButton index ->
            ( deleteEvent (selectedDay (today utcOffsetMinutes event.time) model) index model, NoOutMsg )

        Calendar.Types.AddLinkButton ->
            addLink event.time model

        Calendar.Types.RemoveLinkButton linkId ->
            ( { model | links = List.filter (\link -> link.id /= linkId) model.links }, NoOutMsg )

        Calendar.Types.EventInput ->
            ( model, NoOutMsg )

        Calendar.Types.LinkInput ->
            ( model, NoOutMsg )

        Calendar.Types.EventsViewport ->
            ( model, NoOutMsg )

        Calendar.Types.LinksViewport ->
            ( model, NoOutMsg )


{-| A key was pressed. Return adds what is typed; with no text box focused the arrows move
between days. With `NoOutMsg` the key then goes to the text box, if that has the focus.
-}
onKey : Maybe Int -> App.Event Calendar.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey utcOffsetMinutes event press model =
    let
        move : Int -> ( Model, OutMsg )
        move days =
            ( { model | selected = Just (selectedDay (today utcOffsetMinutes event.time) model + days) }, NoOutMsg )
    in
    if event.focus == Just Calendar.Types.EventInput then
        if press.key == Keyboard.Enter && not press.repeat then
            addEvent (today utcOffsetMinutes event.time) model

        else
            ( model, NoOutMsg )

    else if event.focus == Just Calendar.Types.LinkInput then
        if press.key == Keyboard.Enter && not press.repeat then
            addLink event.time model

        else
            ( model, NoOutMsg )

    else if event.ctrl || event.alt then
        ( model, NoOutMsg )

    else
        case press.key of
            Keyboard.ArrowLeft ->
                move -1

            Keyboard.ArrowRight ->
                move 1

            Keyboard.ArrowUp ->
                move -7

            Keyboard.ArrowDown ->
                move 7

            _ ->
                ( model, NoOutMsg )


{-| A slider was moved: there are none.
-}
onSlide : App.Event Calendar.Types.UiId -> Calendar.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| The text in a text box changed.
-}
onTextInput : App.Event Calendar.Types.UiId -> Calendar.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    case id of
        Calendar.Types.EventInput ->
            ( { model | typedEvent = text }, NoOutMsg )

        Calendar.Types.LinkInput ->
            ( { model | typedLink = text, linkProblem = Nothing }, NoOutMsg )

        Calendar.Types.PreviousMonthButton ->
            ( model, NoOutMsg )

        Calendar.Types.NextMonthButton ->
            ( model, NoOutMsg )

        Calendar.Types.TodayButton ->
            ( model, NoOutMsg )

        Calendar.Types.DayButton _ ->
            ( model, NoOutMsg )

        Calendar.Types.AddEventButton ->
            ( model, NoOutMsg )

        Calendar.Types.DeleteEventButton _ ->
            ( model, NoOutMsg )

        Calendar.Types.EventsViewport ->
            ( model, NoOutMsg )

        Calendar.Types.AddLinkButton ->
            ( model, NoOutMsg )

        Calendar.Types.RemoveLinkButton _ ->
            ( model, NoOutMsg )

        Calendar.Types.LinksViewport ->
            ( model, NoOutMsg )



-- CHANGES


today : Maybe Int -> Maybe Time.Posix -> Int
today utcOffsetMinutes time =
    case time of
        Just time2 ->
            Date.toRataDie (Date.fromPosix (Time.customZone (Maybe.withDefault 0 utcOffsetMinutes) []) time2)

        Nothing ->
            Date.toRataDie (Date.fromPosix Time.utc (Time.millisToPosix 0))


selectedDay : Int -> Model -> Int
selectedDay today2 model =
    Maybe.withDefault today2 model.selected


addMonths : Int -> Int -> Model -> Model
addMonths months today2 model =
    { model
        | selected =
            Just (Date.toRataDie (Date.add Date.Months months (Date.fromRataDie (selectedDay today2 model))))
    }


addEvent : Int -> Model -> ( Model, OutMsg )
addEvent today2 model =
    let
        text : String
        text =
            String.trim model.typedEvent
    in
    if text == "" then
        ( model, NoOutMsg )

    else
        ( { model
            | typedEvent = ""
            , events =
                Dict.update (selectedDay today2 model)
                    (\events ->
                        -- Those without a time first, then by time.
                        Just
                            (List.sortBy (\event -> Maybe.withDefault -1 (Maybe.map Tuple.first (timeOfText event)))
                                (Maybe.withDefault [] events ++ [ text ])
                            )
                    )
                    model.events
          }
        , ClearTextBox Calendar.Types.EventInput
        )


deleteEvent : Int -> Int -> Model -> Model
deleteEvent day index model =
    { model
        | events =
            Dict.update day
                (\events ->
                    case
                        List.indexedMap Tuple.pair (Maybe.withDefault [] events)
                            |> List.filter (\( i, _ ) -> i /= index)
                    of
                        [] ->
                            Nothing

                        left ->
                            Just (List.map Tuple.second left)
                )
                model.events
    }


{-| The time an event's text starts with, such as "15:00 Dentist" or "9.30 Breakfast", in
minutes after midnight, and the rest of the text.
-}
timeOfText : String -> Maybe ( Int, String )
timeOfText text =
    case String.words text of
        first :: rest ->
            case String.split ":" (String.replace "." ":" first) of
                [ hourText, minuteText ] ->
                    case ( String.toInt hourText, String.toInt minuteText ) of
                        ( Just hour, Just minute ) ->
                            if
                                hour
                                    >= 0
                                    && hour
                                    < 24
                                    && minute
                                    >= 0
                                    && minute
                                    < 60
                                    && String.length minuteText
                                    == 2
                            then
                                Just ( hour * 60 + minute, String.join " " rest )

                            else
                                Nothing

                        _ ->
                            Nothing

                _ ->
                    Nothing

        [] ->
            Nothing


addLink : Maybe Time.Posix -> Model -> ( Model, OutMsg )
addLink time model =
    let
        typed : String
        typed =
            String.trim model.typedLink

        url : String
        url =
            if String.startsWith "webcal://" typed then
                "https://" ++ String.dropLeft 9 typed

            else
                typed
    in
    if url == "" then
        ( model, NoOutMsg )

    else if not (String.startsWith "https://" url || String.startsWith "http://" url) then
        ( { model | linkProblem = Just "A link starts with https:// or webcal://" }, NoOutMsg )

    else if List.any (\link -> link.url == url) model.links then
        ( { model | linkProblem = Just "That calendar is here already" }, NoOutMsg )

    else
        ( { model
            | typedLink = ""
            , linkProblem = Nothing
            , links =
                model.links
                    ++ [ { id = Calendar.LinkId.fromInt model.nextLinkId
                         , url = url
                         , calendar = Nothing
                         , problem = Nothing
                         }
                       ]
            , nextLinkId = model.nextLinkId + 1
            , fetched =
                case model.fetched of
                    Just _ ->
                        model.fetched

                    Nothing ->
                        time
          }
        , LinkAdded (Calendar.LinkId.fromInt model.nextLinkId) url
        )


fetchAll : Maybe Time.Posix -> Model -> ( Model, OutMsg )
fetchAll time model =
    if List.isEmpty model.links then
        ( model, NoOutMsg )

    else
        ( { model | fetched = time }, Fetch (List.map (\link -> ( link.id, link.url )) model.links) )


{-| The answer for the link with this id. Without a calendar in it, the last copy stays.
-}
httpResponse : Calendar.LinkId.LinkId -> Result Effect.HttpError Effect.HttpResponse -> Model -> Model
httpResponse linkId result model =
    let
        parsed : Result String Calendar.ICal.Calendar
        parsed =
            case result of
                Ok response ->
                    if response.status >= 200 && response.status < 300 then
                        case Effect.bodyToString response.body of
                            Just text ->
                                Calendar.ICal.parse text

                            Nothing ->
                                Err "That link doesn't give a calendar (iCal) file."

                    else
                        Err (Effect.httpErrorToString (Effect.badBody response))

                Err error ->
                    Err (Effect.httpErrorToString error)
    in
    { model
        | links =
            List.map
                (\link ->
                    if link.id == linkId then
                        case parsed of
                            Ok calendar ->
                                { link | calendar = Just calendar, problem = Nothing }

                            Err problem ->
                                { link | problem = Just problem }

                    else
                        link
                )
                model.links
    }


{-| Once a second: fetches the online calendars every half hour, and gives the reminders
that are due, as texts to show. `online` is whether there is a network.
-}
tick :
    { time : Time.Posix, utcOffsetMinutes : Maybe Int, timeZone : Maybe String, online : Bool }
    -> Model
    -> ( Model, List String, OutMsg )
tick now model =
    let
        ( fetching, outMsg ) =
            if now.online && (model.fetched == Nothing || Weather.refreshDue model.fetched now.time) then
                fetchAll (Just now.time) model

            else
                ( model, NoOutMsg )

        minute : Int
        minute =
            Time.posixToMillis now.time // 60000
    in
    case now.utcOffsetMinutes of
        -- Without the offset, a time typed here can't be told from a UTC one.
        Just offset ->
            if minute == model.remindersChecked then
                ( fetching, [], outMsg )

            else
                let
                    ( reminding, texts ) =
                        remind offset now.timeZone now.time fetching
                in
                ( { reminding | remindersChecked = minute }, texts, outMsg )

        Nothing ->
            ( fetching, [], outMsg )


remind : Int -> Maybe String -> Time.Posix -> Model -> ( Model, List String )
remind offset timeZone time model =
    let
        nowUtc : Int
        nowUtc =
            utcMinutes time

        -- Back to the last look, so that what started while the computer slept is still
        -- told, though not from more than a day ago.
        since : Int
        since =
            if model.remindersChecked == 0 then
                nowUtc

            else
                max (nowUtc - Calendar.Zone.minutesOfDay) (min nowUtc (model.remindersChecked + unixEpochMinutes))

        due : List Start
        due =
            starts offset timeZone { from = since, to = nowUtc + reminderMinutes } model
                |> List.filter (\start -> not (Set.member ( start.utc, start.title ) model.reminded))
    in
    ( { model
        | reminded =
            List.foldl (\start set -> Set.insert ( start.utc, start.title ) set)
                (Set.filter (\( start, _ ) -> start > nowUtc - 2 * Calendar.Zone.minutesOfDay) model.reminded)
                due
      }
    , List.map
        (\start ->
            start.title
                ++ (if start.utc < nowUtc then
                        " was at "

                    else
                        " at "
                   )
                ++ clockText start.clock
        )
        due
    )


{-| When the next reminder is due after `after`, never at or before it: what to wake the
computer for. Nothing if there is none in the next 40 days, or the time zone isn't known.
-}
nextReminder : Time.Posix -> { utcOffsetMinutes : Maybe Int, timeZone : Maybe String } -> Model -> Maybe Time.Posix
nextReminder after zone model =
    case zone.utcOffsetMinutes of
        Just offset ->
            let
                afterUtc : Int
                afterUtc =
                    utcMinutes after
            in
            starts offset
                zone.timeZone
                { from = afterUtc + reminderMinutes + 1, to = afterUtc + 40 * Calendar.Zone.minutesOfDay }
                model
                |> List.filter (\start -> not (Set.member ( start.utc, start.title ) model.reminded))
                |> List.map (\start -> start.utc - reminderMinutes)
                |> List.minimum
                |> Maybe.map (\minute -> Time.millisToPosix ((minute - unixEpochMinutes) * 60000))

        Nothing ->
            Nothing


{-| The start of an event with a time of day: in UTC (Calendar.Zone's minutes), and as
minutes after midnight here.
-}
type alias Start =
    { utc : Int, title : String, clock : Int }


{-| Those from `from` to `to` (UTC), both included.
-}
starts : Int -> Maybe String -> { from : Int, to : Int } -> Model -> List Start
starts offset timeZone { from, to } model =
    let
        here : Calendar.Zone.Zone
        here =
            localZone offset timeZone

        -- A day more on each side than in UTC, which is further than any zone is from it.
        days : { first : Int, last : Int }
        days =
            { first = from // Calendar.Zone.minutesOfDay - 1, last = to // Calendar.Zone.minutesOfDay + 1 }
    in
    agenda here days model
        |> Dict.toList
        |> List.concatMap
            (\( day, items ) ->
                List.filterMap
                    (\item ->
                        case item.time of
                            Just clock ->
                                let
                                    local : Int
                                    local =
                                        day * Calendar.Zone.minutesOfDay + clock

                                    utc : Int
                                    utc =
                                        local - Calendar.Zone.offsetAtLocal here local
                                in
                                if utc >= from && utc <= to then
                                    Just { utc = utc, title = item.title, clock = clock }

                                else
                                    Nothing

                            Nothing ->
                                Nothing
                    )
                    items
            )


{-| 1 January 1970 00:00 in Calendar.Zone's minutes.
-}
unixEpochMinutes : Int
unixEpochMinutes =
    Date.toRataDie (Date.fromCalendarDate 1970 (Date.numberToMonth 1) 1) * Calendar.Zone.minutesOfDay


utcMinutes : Time.Posix -> Int
utcMinutes time =
    Date.toRataDie (Date.fromPosix Time.utc time)
        * Calendar.Zone.minutesOfDay
        + Time.toHour Time.utc time
        * 60
        + Time.toMinute Time.utc time


localZone : Int -> Maybe String -> Calendar.Zone.Zone
localZone offset timeZone =
    case Maybe.andThen Calendar.Zone.fromName timeZone of
        Just zone ->
            zone

        Nothing ->
            Calendar.Zone.Fixed offset


{-| One event on one day.
-}
type alias Item =
    { title : String
    , -- When it starts, in minutes after midnight; Nothing for all day, or since before.
      time : Maybe Int
    , -- Its place among the day's events that were added here.
      index : Maybe Int
    }


{-| The events added here and the online ones on each day of the range: those without a time
first, then by time.
-}
agenda : Calendar.Zone.Zone -> { first : Int, last : Int } -> Model -> Dict Int (List Item)
agenda zone range model =
    let
        local : Dict Int (List Item)
        local =
            List.range range.first range.last
                |> List.filterMap
                    (\day ->
                        Maybe.map
                            (\events ->
                                ( day
                                , List.indexedMap
                                    (\index text ->
                                        case timeOfText text of
                                            Just ( minutes, rest ) ->
                                                { title = rest, time = Just minutes, index = Just index }

                                            Nothing ->
                                                { title = text, time = Nothing, index = Just index }
                                    )
                                    events
                                )
                            )
                            (Dict.get day model.events)
                    )
                |> Dict.fromList
    in
    Dict.foldl
        (\day occurrences soFar ->
            Dict.update day
                (\items ->
                    Just
                        (List.sortBy (\item -> Maybe.withDefault -1 item.time)
                            (Maybe.withDefault [] items
                                ++ List.map
                                    (\occurrence ->
                                        { title = occurrence.summary
                                        , time =
                                            if occurrence.allDay || occurrence.continued then
                                                Nothing

                                            else
                                                Just occurrence.startMinutes
                                        , index = Nothing
                                        }
                                    )
                                    occurrences
                            )
                        )
                )
                soFar
        )
        local
        (Calendar.ICal.occurrences zone
            range
            (List.concatMap (\link -> Maybe.withDefault [] (Maybe.map .events link.calendar)) model.links)
        )


clockText : Int -> String
clockText minutes =
    String.padLeft 2 '0' (String.fromInt (minutes // 60))
        ++ ":"
        ++ String.padLeft 2 '0' (String.fromInt (modBy 60 minutes))



-- VIEW


{-| How big the window can be: one or more of Layout.Size's.
-}
windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.QuarterScreen []


{-| How the text boxes look (Main reads them to select text with the mouse).
-}
eventInputStyle : TextInput.Style
eventInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 460, masked = False }


linkInputStyle : TextInput.Style
linkInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 300, masked = False }


{-| The width of the side with the month: seven days.
-}
monthWidth : Int
monthWidth =
    7 * dayWidth + 6 * dayGap


dayWidth : Int
dayWidth =
    48


dayGap : Int
dayGap =
    2


view : Maybe Time.Posix -> Maybe Int -> Maybe String -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view time utcOffsetMinutes timeZone windowSize model =
    App.smallWindow
        { title = "Calendar", size = windowSize }
        (\size ->
            case time of
                Just time2 ->
                    let
                        offset : Int
                        offset =
                            Maybe.withDefault 0 utcOffsetMinutes

                        todayDay : Int
                        todayDay =
                            today utcOffsetMinutes (Just time2)

                        selected : Int
                        selected =
                            selectedDay todayDay model

                        first : Int
                        first =
                            firstShown selected

                        items : Dict Int (List Item)
                        items =
                            agenda (localZone offset timeZone) { first = first, last = first + 41 } model
                    in
                    Ui.rowTop
                        16
                        [ monthView
                            { time = time2
                            , utcOffsetMinutes = utcOffsetMinutes
                            , timeZone = timeZone
                            , today = todayDay
                            , selected = selected
                            , items = items
                            , height = Coord.yRaw size
                            }
                            model
                        , dayView
                            (Coord.xy (Coord.xRaw size - monthWidth - 16) (Coord.yRaw size))
                            selected
                            (Maybe.withDefault [] (Dict.get selected items))
                        ]

                Nothing ->
                    Ui.text "Waiting for the time"
        )


{-| The first day in the month's grid: the Monday on or before the 1st.
-}
firstShown : Int -> Int
firstShown selected =
    let
        date : Date
        date =
            Date.fromRataDie selected

        first : Date
        first =
            Date.fromCalendarDate (Date.year date) (Date.month date) 1
    in
    Date.toRataDie first - (Date.weekdayNumber first - 1)


monthView :
    { time : Time.Posix
    , utcOffsetMinutes : Maybe Int
    , timeZone : Maybe String
    , today : Int
    , selected : Int
    , items : Dict Int (List Item)
    , height : Int
    }
    -> Model
    -> Ui.Element UiId
monthView data model =
    let
        offset : Int
        offset =
            Maybe.withDefault 0 data.utcOffsetMinutes

        zoneText : String
        zoneText =
            case data.utcOffsetMinutes of
                Just _ ->
                    case data.timeZone of
                        Just name ->
                            String.replace "_" " " name ++ ", " ++ Clock.utcOffsetLabel offset

                        Nothing ->
                            Clock.utcOffsetLabel offset

                Nothing ->
                    "UTC (your time zone isn't known yet)"

        selectedDate : Date
        selectedDate =
            Date.fromRataDie data.selected

        monthTitle : String
        monthTitle =
            Date.format "MMMM y" selectedDate

        first : Int
        first =
            firstShown data.selected

        cell : Ui.Element UiId -> Ui.Element UiId
        cell content =
            Ui.center { size = Coord.xy dayWidth 20 } content

        dayButton : Int -> Ui.Element UiId
        dayButton day =
            let
                date : Date
                date =
                    Date.fromRataDie day

                label : String
                label =
                    String.fromInt (Date.day date)
                        ++ (if Dict.member day data.items then
                                " •"

                            else
                                ""
                           )
            in
            Ui.selectableButton
                { id = UiId.Calendar (Calendar.Types.DayButton day), pad = Ui.noPadding }
                (day == data.selected)
                (Ui.center { size = Coord.xy dayWidth 20 }
                    (Ui.customText App.bodySize
                        [ { text = label
                          , color =
                                if Date.month date == Date.month selectedDate then
                                    Color.textColor

                                else
                                    Color.dimTextColor
                          , font = App.sans
                          , decorations =
                                if day == data.today then
                                    [ Sprite.Underline ]

                                else
                                    []
                          , link = Nothing
                          }
                        ]
                    )
                )

        top : Ui.Element UiId
        top =
            Ui.column
                4
                [ App.heading (Clock.timeWithSeconds offset data.time)
                , Ui.text (Clock.date (Date.fromRataDie data.today))
                , Ui.text zoneText
                , Ui.row
                    4
                    [ Ui.button
                        { id = UiId.Calendar Calendar.Types.PreviousMonthButton, pad = Ui.padXY 10 3 }
                        (Ui.text "<")
                    , Ui.button { id = UiId.Calendar Calendar.Types.NextMonthButton, pad = Ui.padXY 10 3 } (Ui.text ">")
                    , Ui.button { id = UiId.Calendar Calendar.Types.TodayButton, pad = Ui.padXY 8 3 } (Ui.text "Today")
                    , Ui.el { pad = Ui.padXY 6 3, style = Ui.NoBorderOrFill } (Ui.text monthTitle)
                    ]
                , Ui.row dayGap
                    (List.map
                        (\name -> cell (Ui.colorText Color.dimTextColor name))
                        [ "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" ]
                    )
                , Ui.column dayGap
                    (List.map
                        (\week ->
                            Ui.row
                                dayGap
                                (List.map (\weekday -> dayButton (first + week * 7 + weekday)) (List.range 0 6))
                        )
                        (List.range 0 5)
                    )
                , Ui.text "Online calendars (paste an iCal link)"
                , Ui.row
                    6
                    [ Ui.textInput
                        { id = UiId.Calendar Calendar.Types.LinkInput
                        , style = linkInputStyle
                        , isValid = model.linkProblem == Nothing
                        }
                    , Ui.button { id = UiId.Calendar Calendar.Types.AddLinkButton, pad = Ui.padXY 8 3 } (Ui.text "Add")
                    ]
                , case model.linkProblem of
                    Just problem ->
                        Ui.colorText Color.errorColor problem

                    Nothing ->
                        Ui.empty
                ]

        links : Ui.Element UiId
        links =
            Ui.column 2 (List.map linkView model.links)
    in
    Ui.column
        4
        [ top
        , Ui.viewport
            { id = UiId.Calendar Calendar.Types.LinksViewport
            , viewportHeight = Units.ui (max 20 (data.height - Coord.yRaw (Ui.size top) - 4))
            }
            (Ui.elWithSize
                { size = Coord.xy monthWidth (Coord.yRaw (Ui.size links))
                , pad = Ui.noPadding
                , style = Ui.NoBorderOrFill
                }
                (\_ -> links)
            )
        ]


linkView : Link -> Ui.Element UiId
linkView link =
    let
        name : String
        name =
            case Maybe.andThen .name link.calendar of
                Just name2 ->
                    name2

                Nothing ->
                    -- Without the link itself, which is a secret.
                    link.url |> String.split "/" |> List.drop 2 |> List.head |> Maybe.withDefault "Calendar"

        ( status, color ) =
            case ( link.problem, link.calendar ) of
                ( Just problem, _ ) ->
                    ( problem, Color.errorColor )

                ( Nothing, Just calendar ) ->
                    ( String.fromInt (List.length calendar.events) ++ " events", Color.dimTextColor )

                ( Nothing, Nothing ) ->
                    ( "Fetching...", Color.dimTextColor )
    in
    Ui.row
        6
        [ Ui.button
            { id = UiId.Calendar (Calendar.Types.RemoveLinkButton link.id), pad = Ui.padXY 6 1 }
            (Ui.text "Remove")
        , Ui.column 0
            [ Ui.text (Sprite.ellipsis App.bodySize App.sans (Units.ui (monthWidth - 80)) name)
            , Ui.colorText color (Sprite.ellipsis App.bodySize App.sans (Units.ui (monthWidth - 80)) status)
            ]
        ]


{-| The selected day: its date, a box to add an event, and its events.
-}
dayView : Coord Units.UiPixels -> Int -> List Item -> Ui.Element UiId
dayView size selected items =
    let
        width : Int
        width =
            Coord.xRaw size

        top : Ui.Element UiId
        top =
            Ui.column
                6
                [ App.heading (Clock.date (Date.fromRataDie selected))
                , Ui.row
                    6
                    [ Ui.textInput
                        { id = UiId.Calendar Calendar.Types.EventInput, style = eventInputStyle, isValid = True }
                    , Ui.button { id = UiId.Calendar Calendar.Types.AddEventButton, pad = Ui.padXY 8 3 } (Ui.text "Add")
                    ]
                , Ui.colorText Color.dimTextColor "Start with a time, like 15:00, to be reminded 10 minutes before."
                ]

        itemView : Item -> Ui.Element UiId
        itemView item =
            Ui.row
                8
                [ Ui.elWithSize
                    { size = Coord.xy 48 20, pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                    (\_ -> Ui.colorText Color.dimTextColor (Maybe.withDefault "" (Maybe.map clockText item.time)))
                , Ui.elWithSize
                    { size = Coord.xy (width - 130) (Coord.yRaw (Ui.size (titleText item)))
                    , pad = Ui.noPadding
                    , style = Ui.NoBorderOrFill
                    }
                    (\_ -> titleText item)
                , case item.index of
                    Just index ->
                        Ui.button
                            { id = UiId.Calendar (Calendar.Types.DeleteEventButton index), pad = Ui.padXY 6 1 }
                            (Ui.text "Delete")

                    Nothing ->
                        Ui.empty
                ]

        titleText : Item -> Ui.Element UiId
        titleText item =
            Ui.customTextWrapped App.bodySize
                (Units.ui (width - 130))
                [ { text = item.title, color = Color.textColor, font = App.sans, decorations = [], link = Nothing } ]

        list : Ui.Element UiId
        list =
            if List.isEmpty items then
                Ui.colorText Color.dimTextColor "Nothing on this day"

            else
                Ui.column 4 (List.map itemView items)
    in
    Ui.column
        6
        [ top
        , Ui.viewport
            { id = UiId.Calendar Calendar.Types.EventsViewport
            , viewportHeight = Units.ui (max 20 (Coord.yRaw size - Coord.yRaw (Ui.size top) - 6))
            }
            (Ui.elWithSize
                { size = Coord.xy width (Coord.yRaw (Ui.size list)), pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                (\_ -> list)
            )
        ]
