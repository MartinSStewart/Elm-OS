module SystemInfo exposing (Days, Displays, Info, Model, OutMsg(..), Running, audio, buildLines, days, dragBy, init, isUpdateRefusedNotice, memoryLowNotice, notices, onAppClose, onAppOpen, onClick, onKey, onMouseUp, onSlide, onTextInput, reflashNotice, updateRefusedNotice, upgradingNotice, view, windowSizes)

{-| The System info app: the build, the mouse, frame times and the boot's timings, and the sound's
volume. Its other tabs are the displays (where they are, their UI scale and the brightness), and how
long the user has been active in each app (ActiveTime.elm).
-}

import About.Types
import ActiveTime exposing (ActiveTime)
import App
import BootInfo
import Brightness
import BuildInfo
import Clock
import Code
import Color exposing (Color)
import Coord exposing (Coord)
import Date
import Display exposing (Display)
import Duration exposing (Duration)
import Git
import Git.CommitHash
import Git.Types
import HostMessage
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity exposing (Quantity(..))
import SeqDict exposing (SeqDict)
import SoundVolume
import Sprite
import SystemInfo.Types
import Time
import Ui
import UiId exposing (UiId)
import Units
import Weather


{-| What the app shows, from the Model.
-}
type alias Info a =
    { a
        | displays : List Display
        , displaySettings : Display.Settings
        , mouse : Coord Units.DevicePixels
        , renderer : Maybe SystemInfo.Types.RendererInfo
        , stats : Maybe SystemInfo.Types.SystemStats
        , frameIntervals : List Float
        , frameTimings : List SystemInfo.Types.FrameTiming
        , bootInfo : BootInfo.Model
        , brightness : Brightness.Model
        , volume : SoundVolume.Model
        , olderSoundDriver : Bool
        , lastSnapshot : Maybe { bytes : Int, time : Maybe Time.Posix }
        , time : Maybe Time.Posix
        , utcOffsetMinutes : Maybe Int
        , sleeps : SystemInfo.Types.Sleeps
        , upgradingTo : Maybe String
        , outOfMemory : List String
        , lastPressedKeys : List Int
        , reflashNeeded : Maybe String
        , memoryLow : Bool
        , storage : HostMessage.StorageState
        , system : Maybe About.Types.SystemInfo
        , code : Code.Model
        , git : Git.Types.Model
        , activeTime : ActiveTime UiId.App
        , systemInfo : Model
    }


{-| Which tab is shown, what of the time in apps, and a display being dragged.
-}
type alias Model =
    { tab : SystemInfo.Types.Tab
    , period : SystemInfo.Types.Period
    , -- The last day shown. Nothing: today, whichever that is.
      lastDay : Maybe ActiveTime.Day
    , -- The display the mouse holds in the picture of them, and how far it moved it there.
      drag : Maybe { display : Display.Connector, by : Coord Units.UiPixels }
    }


init : Model
init =
    { tab = SystemInfo.Types.ComputerTab, period = SystemInfo.Types.OneDay, lastDay = Nothing, drag = Nothing }


{-| The days there are to look at: today, and the first with anything counted.
-}
type alias Days =
    { today : ActiveTime.Day, first : ActiveTime.Day }


{-| Which Elm code runs, for `buildLines`.
-}
type alias Running =
    { -- About.Types.SystemInfo's: "" for the build Elm OS was installed with.
      build : String
    , -- BuildInfo's: the commit elm/src was at ("" with changes that weren't committed), and
      -- the branch.
      commit : String
    , branch : String
    , -- The commit the boot image was made from, "-dirty" with changes that weren't committed.
      imageCommit : String
    , -- The modules a build made here changed from `commit`.
      changed : List String
    , -- The commit that has a build made here's changes, once there is one.
      committedAs : Maybe String
    }


{-| What says which code runs, so it can't be taken for another: the build's name if it was
made on this computer, the commit, what was changed or where it came from. `about` gives what
is known of a commit (its age and subject), or "".
-}
buildLines : (String -> String) -> Running -> List String
buildLines about running =
    let
        named : String -> String
        named commit =
            "commit " ++ String.left 7 commit ++ about commit
    in
    if String.startsWith "local-" running.build then
        (running.build
            ++ ", built on this computer"
            ++ (if String.startsWith "local-js-" running.build then
                    " (as JavaScript)"

                else
                    ""
               )
        )
            :: (case running.committedAs of
                    Just commit ->
                        [ "the same code as " ++ named commit ]

                    Nothing ->
                        if running.commit == "" then
                            [ "from code that wasn't committed, so there is no commit to name" ]

                        else if List.isEmpty running.changed then
                            [ named running.commit, "with no changes" ]

                        else
                            [ named running.commit, "plus changes to " ++ moduleNames running.changed ]
               )

    else
        let
            origin : String
            origin =
                (if running.build == "" then
                    "installed with Elm OS"

                 else
                    "downloaded update"
                )
                    ++ (if running.branch == "" then
                            ""

                        else
                            ", from " ++ running.branch
                       )
        in
        if running.commit /= "" then
            [ named running.commit, origin ]

        else if running.build /= "" then
            -- A downloaded build is named after its commit.
            [ named running.build, origin ]

        else
            [ imageCommitText running.imageCommit, origin ]


{-| Module names, as many as help tell builds apart.
-}
moduleNames : List String -> String
moduleNames names =
    let
        shown : Int
        shown =
            5
    in
    if List.length names <= shown then
        String.join ", " names

    else
        String.join ", " (List.take shown names)
            ++ " and "
            ++ String.fromInt (List.length names - shown)
            ++ " more modules"


{-| `git describe --always --dirty` of what the boot image was made from, in words.
-}
imageCommitText : String -> String
imageCommitText commit =
    if commit == "" || commit == "unknown" || commit == "dev" then
        "an unknown commit"

    else if String.endsWith "-dirty" commit then
        "commit " ++ String.dropRight 6 commit ++ " plus changes that weren't committed"

    else
        "commit " ++ commit


runningCode : Info a -> About.Types.SystemInfo -> Running
runningCode model system =
    { build = system.build
    , commit = BuildInfo.commit
    , branch = BuildInfo.branch
    , imageCommit = system.commit
    , changed = Code.runningChangedModules
    , committedAs =
        if List.isEmpty Code.runningChangedModules then
            Nothing

        else
            Maybe.map Git.CommitHash.toString (Code.runningCommit model.code)
    }


{-| What the Git app has loaded of a commit: how old it is and its subject.
-}
aboutCommit : Info a -> String -> String
aboutCommit model hash =
    case SeqDict.get (Git.CommitHash.fromString hash) model.git.commits of
        Just commit ->
            (case model.time of
                Just now ->
                    ", " ++ Git.relativeTime (Time.posixToMillis now // 1000) commit.time

                Nothing ->
                    ""
            )
                ++ ": "
                ++ commit.subject

        Nothing ->
            ""


{-| The Build rows: the first has the label.
-}
buildRows : Info a -> Coord Units.UiPixels -> List (Ui.Element id)
buildRows model size2 =
    case model.system of
        Just system ->
            List.indexedMap
                (\i text ->
                    line
                        (if i == 0 then
                            "Build"

                         else
                            ""
                        )
                        text
                        size2
                )
                (buildLines (aboutCommit model) (runningCode model system))

        Nothing ->
            [ line "Build" "?" size2 ]


{-| What was flashed (or installed): the commit the host and kernel are from, which a downloaded
build or one made here leaves as they are, and the image's hash.
-}
flashedLine : Info a -> Coord Units.UiPixels -> Ui.Element id
flashedLine model size2 =
    line "Flashed"
        ((case model.system of
            Just system ->
                "from " ++ imageCommitText system.commit ++ ", "

            Nothing ->
                ""
         )
            ++ BootInfo.buildText model.bootInfo
        )
        size2


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen []


{-| A label and its value, on as many lines as the value needs.
-}
line : String -> String -> Coord Units.UiPixels -> Ui.Element id
line label value size2 =
    let
        room : Quantity Int Units.UiPixels
        room =
            Quantity.minus (Units.ui (10 * 10)) (Coord.x size2)
    in
    Ui.rowTop
        0
        [ Ui.monoText (String.padRight 10 ' ' label)
        , Ui.monoText
            (if Coord.x (Sprite.textSize Sprite.Small Sprite.Mono value) |> Quantity.lessThanOrEqualTo room then
                value

             else
                Sprite.wrap Sprite.Small Sprite.Mono room value
            )
        ]


{-| The System info app, with the tabs on top.
-}
view : (UiId.App -> String) -> Info a -> Coord Units.UiPixels -> Ui.Element UiId
view appName model size =
    App.smallWindow
        { title = "System info", size = size }
        (\inside ->
            let
                -- Inside the tabs' section and its border.
                room : Coord Units.UiPixels
                room =
                    Coord.minus (Coord.xy 20 (Coord.yRaw (Ui.size tabs) + 16)) inside

                notice : String -> Ui.Element UiId
                notice text =
                    Ui.customTextWrapped
                        Sprite.Small
                        (Coord.x room)
                        [ { text = text
                          , color = Color.errorColor
                          , font = Sprite.Sans Sprite.Regular
                          , decorations = []
                          , link = Nothing
                          }
                        ]

                outOfMemoryLine : String -> Ui.Element UiId
                outOfMemoryLine id =
                    Ui.row
                        8
                        [ Ui.text (id ++ " ran out of memory.")
                        , Ui.button { id = UiId.RetryJobButton id, pad = Ui.padXY 6 0 } (Ui.text "Retry")
                        , Ui.button { id = UiId.StopJobButton id, pad = Ui.padXY 6 0 } (Ui.text "Stop")
                        ]

                -- On every tab.
                alerts : List (Ui.Element UiId)
                alerts =
                    List.map notice (notices model) ++ List.map outOfMemoryLine model.outOfMemory

                tabs : Ui.Element UiId
                tabs =
                    Ui.tabRow (Ui.padXY 10 2)
                        (List.map
                            (\( tab, label ) ->
                                { id = UiId.SystemInfo (SystemInfo.Types.TabButton tab)
                                , isSelected = model.systemInfo.tab == tab
                                , label = Ui.text label
                                }
                            )
                            [ ( SystemInfo.Types.ComputerTab, "Computer" )
                            , ( SystemInfo.Types.DisplaysTab, "Displays" )
                            , ( SystemInfo.Types.ActiveTimeTab, "Time in apps" )
                            ]
                        )

                -- It scrolls when its rows are taller than the window.
                rows : SystemInfo.Types.UiId -> Int -> List (Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
                rows viewport between elements =
                    Ui.tabViewport
                        (Ui.padXY 8 6)
                        (UiId.SystemInfo viewport)
                        (Ui.fixed2 (Ui.column between (alerts ++ elements)))
            in
            Ui.columnFromTop 0
                [ Ui.fixed2 tabs
                , case model.systemInfo.tab of
                    SystemInfo.Types.ComputerTab ->
                        rows SystemInfo.Types.RowsViewport 3 (computerRows model room)

                    SystemInfo.Types.DisplaysTab ->
                        rows SystemInfo.Types.DisplaysViewport 8 (displaysRows model size room)

                    SystemInfo.Types.ActiveTimeTab ->
                        rows SystemInfo.Types.ActiveTimeViewport 8 (activeTimeRows appName model (Coord.x room))
                ]
                { width = Just (Coord.xRaw inside), height = Just (Coord.yRaw inside) }
        )


{-| The Computer tab: the build, the mouse, frame times and the boot's timings.
-}
computerRows : Info a -> Coord Units.UiPixels -> List (Ui.Element UiId)
computerRows model size2 =
    let
        rendererLine =
            case model.renderer of
                Just { gpu, name } ->
                    Ui.row
                        4
                        [ Ui.monoText (String.padRight 10 ' ' "Renderer")
                        , badge Sprite.Small gpu
                        , Ui.monoText
                            ((if gpu then
                                "GPU, "

                              else
                                "CPU, "
                             )
                                ++ Sprite.ellipsis Sprite.Small Sprite.Mono (Units.ui (40 * 10)) name
                            )
                        ]

                Nothing ->
                    line "Renderer" "?" size2

        cursorLine =
            line "Cursor"
                (case Maybe.map .hardwareCursor model.renderer of
                    Just True ->
                        "cursor plane, moved by the host (orange: Elm's)"

                    _ ->
                        "drawn by Elm"
                )
                size2

        onGpu =
            Maybe.map .gpu model.renderer |> Maybe.withDefault False

        statsLines =
            case model.stats of
                Just stats ->
                    [ line "CPU"
                        (Weather.fixed 0 stats.cpu
                            ++ "% of "
                            ++ String.fromInt stats.cores
                            ++ " cores"
                        )
                        size2
                    , line "1 core"
                        ("Elm "
                            ++ Weather.fixed 0 stats.cpuElm
                            ++ "%, host "
                            ++ Weather.fixed 0 stats.cpuHost
                            ++ "%, elmos-gpu "
                            ++ Weather.fixed 0 stats.cpuGpu
                            ++ "%"
                        )
                        size2
                    , line
                        "Memory"
                        (String.fromInt stats.memUsed
                            ++ " / "
                            ++ String.fromInt stats.memTotal
                            ++ " MB"
                            ++ (case stats.elmMemory of
                                    Just { used, total } ->
                                        " (the Elm program "
                                            ++ String.fromInt used
                                            ++ " of the "
                                            ++ String.fromInt total
                                            ++ " it may use)"

                                    Nothing ->
                                        ""
                               )
                        )
                        size2
                    , line
                        "Disk"
                        (case stats.dataDisk of
                            Just { used, total } ->
                                let
                                    gigabytes : Int -> String
                                    gigabytes mebibytes =
                                        Weather.fixed 1 (toFloat mebibytes / 1024)
                                in
                                gigabytes used
                                    ++ " / "
                                    ++ gigabytes total
                                    ++ " GB, "
                                    ++ gigabytes (total - used)
                                    ++ " GB free"

                            Nothing ->
                                "none, so nothing is saved"
                        )
                        size2
                    ]

                Nothing ->
                    []

        seconds ms =
            Weather.fixed 2 (ms / 1000) ++ " s"
    in
    buildRows model size2
        ++ flashedLine model size2
        :: line "Mouse"
            (String.fromInt (Coord.xRaw model.mouse) ++ ", " ++ String.fromInt (Coord.yRaw model.mouse))
            size2
        :: [ rendererLine
           , cursorLine
           , line "Frame" (frameText model.frameIntervals) size2
           , line "Snapshot" (snapshotText model) size2
           , line "Keys" (String.join ", " (List.map String.fromInt model.lastPressedKeys)) size2
           , line "Battery" (Maybe.withDefault "none" (BootInfo.batteryText model.bootInfo)) size2
           ]
        ++ restartLines model size2
        ++ sleepLines model size2
        ++ timingLines onGpu model.frameTimings size2
        ++ statsLines
        ++ (line "Clock" (BootInfo.clockText model.bootInfo) size2
                :: volumeLine model.volume
                :: Ui.row
                    8
                    [ Ui.monoText (String.padRight 10 ' ' "Sound")
                    , Ui.button
                        { id = UiId.TestSoundButton, pad = Ui.padXY 6 0 }
                        (Ui.monoText "Play a test sound")
                    , Ui.checkbox
                        { id = UiId.OlderSoundDriverButton, pad = Ui.padXY 6 0, isChecked = model.olderSoundDriver }
                        (Ui.monoText "Older driver (no built-in microphones)")
                    ]
                :: List.map
                    (\( label, text ) -> line label text size2)
                    (BootInfo.bootRows seconds model.bootInfo)
           )


{-| What needs attention, at the top of the System info app: an upgrade going on, a newer build that
needs a reflash, low memory (which Main also shows in the corner of the screen,
Notifications.elm), nothing being saved, a data disk low on space, a battery nearly empty (for
which the System info app opens, Main's `showSystemInfo`). Jobs whose worker ran out of memory are listed
there too, and open it (`outOfMemory`).
-}
notices : Info a -> List String
notices model =
    List.filterMap identity
        [ if BootInfo.batteryLow model.bootInfo then
            Maybe.map
                (\battery -> "The battery is low (" ++ battery ++ "). Plug the computer in.")
                (BootInfo.batteryText model.bootInfo)

          else
            Nothing
        , Maybe.map upgradingNotice model.upgradingTo
        , Maybe.map reflashNotice model.reflashNeeded
        , if model.memoryLow then
            Just memoryLowNotice

          else
            Nothing
        , Maybe.map
            (\why ->
                "Nothing is being saved until the next restart (" ++ why ++ "). Changes made until then will be lost."
            )
            model.storage.notSaving
        , if model.storage.low then
            Just
                ("The data disk is running low on space: "
                    ++ String.fromInt model.storage.freeMiB
                    ++ " MiB free. When it is full, nothing more is saved."
                )

          else
            Nothing
        ]


upgradingNotice : String -> String
upgradingNotice build =
    "Upgrade to " ++ build ++ " in progress"


reflashNotice : String -> String
reflashNotice build =
    "Build " ++ build ++ " is out, but it needs a newer Elm OS image to run (a freshly flashed USB stick)"


{-| The host has a newer build it can't use, and says why.
-}
updateRefusedNotice : { build : String, why : String } -> String
updateRefusedNotice { build, why } =
    updateRefusedStart ++ build ++ ": " ++ why


updateRefusedStart : String
updateRefusedStart =
    "Not updating to build "


isUpdateRefusedNotice : String -> Bool
isUpdateRefusedNotice text =
    String.startsWith updateRefusedStart text


{-| Closing apps isn't advice to give here: what an app holds stays in the Model.
-}
memoryLowNotice : String
memoryLowNotice =
    "Memory is almost full. If it runs out, Elm OS restarts itself and carries on from where you were."


brightnessLine : Coord Units.UiPixels -> Brightness.Model -> Ui.Element UiId
brightnessLine size brightness =
    case Brightness.percentText brightness of
        Just percent ->
            Ui.row
                8
                [ Ui.monoText (String.padRight 10 ' ' "Backlight" ++ String.padRight 5 ' ' percent)
                , Ui.button { id = UiId.BrightnessDownButton, pad = Ui.padXY 6 0 } (Ui.monoText "-")
                , Ui.button { id = UiId.BrightnessUpButton, pad = Ui.padXY 6 0 } (Ui.monoText "+")
                ]

        Nothing ->
            line "Backlight" "none (brightness is set on the monitor)" size


{-| The sound's volume, with buttons to change it (the volume keys do too, SoundVolume.elm).
-}
volumeLine : SoundVolume.Model -> Ui.Element UiId
volumeLine volume =
    Ui.row
        8
        [ Ui.monoText (String.padRight 10 ' ' "Volume" ++ String.padRight 6 ' ' (SoundVolume.percentText volume))
        , Ui.button { id = UiId.VolumeDownButton, pad = Ui.padXY 6 0 } (Ui.monoText "-")
        , Ui.button { id = UiId.VolumeUpButton, pad = Ui.padXY 6 0 } (Ui.monoText "+")
        , Ui.checkbox { id = UiId.MuteButton, pad = Ui.padXY 6 0, isChecked = volume.muted } (Ui.monoText "Mute")
        ]


{-| Green for the GPU, orange for the CPU, as the host's old corner badge was.
-}
badge : Sprite.FontSize -> Bool -> Ui.Element id
badge fontSize gpu =
    let
        side =
            Sprite.lineHeight fontSize

        size =
            ( side, side )
    in
    Ui.triangles
        { size = size
        , triangles =
            Sprite.rectangle
                (if gpu then
                    Color.rgb 0.3 0.8 0.45

                 else
                    Color.rgb 1 0.6 0.1
                )
                { topLeft = Coord.origin, bottomRight = Coord.xy 99999 99999 }
                Coord.origin
                size
        }


frameText : List Float -> String
frameText frameIntervals =
    case frameIntervals of
        [] ->
            "waiting"

        intervals ->
            let
                average =
                    List.sum intervals / toFloat (List.length intervals)

                maximum =
                    List.maximum intervals |> Maybe.withDefault 0
            in
            "avg "
                ++ Weather.fixed 1 average
                ++ " ms, max "
                ++ Weather.fixed 1 maximum
                ++ " ms ("
                ++ Weather.fixed 0 (1000 / max 0.001 average)
                ++ " fps)"


{-| Each step of the last few frames (the host's timings, `FrameTiming`), from the host
asking Elm for a frame to it being on the screen: the average and the slowest, in
milliseconds. A frame shows on the vblank after it is ready, so one whose "Shown" is over
a refresh is a frame late.
-}
timingLines : Bool -> List SystemInfo.Types.FrameTiming -> Coord Units.UiPixels -> List (Ui.Element UiId)
timingLines onGpu frames size =
    let
        -- Between two of a frame's times since the ask: Nothing unless both are known.
        between :
            (SystemInfo.Types.FrameTiming -> Maybe Float)
            -> (SystemInfo.Types.FrameTiming -> Maybe Float)
            -> SystemInfo.Types.FrameTiming
            -> Maybe Float
        between from to frame =
            Maybe.map2 (-) (to frame) (from frame)

        answered : SystemInfo.Types.FrameTiming -> Maybe Float
        answered frame =
            Maybe.map (\submit -> frame.elm + submit) frame.submit

        step : ( String, SystemInfo.Types.FrameTiming -> Maybe Float ) -> Maybe (Ui.Element UiId)
        step ( label, value ) =
            case List.filterMap value frames of
                [] ->
                    Nothing

                values ->
                    Just
                        (line label
                            ("avg "
                                ++ Weather.fixed 2 (List.sum values / toFloat (List.length values))
                                ++ ", max "
                                ++ Weather.fixed 2 (List.maximum values |> Maybe.withDefault 0)
                                ++ " ms"
                            )
                            size
                        )

        late : Int
        late =
            List.length (List.filter (\frame -> Maybe.withDefault 0 frame.interval > 25) frames)
    in
    List.filterMap step
        [ ( "Elm", \frame -> Just frame.elm )
        , ( if onGpu then
                "Submit"

            else
                "Raster"
          , .submit
          )
        , -- The pipe to elmos-gpu.
          ( "To GPU", between answered .received )
        , -- Its CPU work: vertices, GL, the page flips.
          ( "elmos-gpu", between .received .queued )
        , ( "GPU", .gpu )
        , -- The GPU finishing, then the wait for the refresh.
          ( "To vblank", between .queued .shown )
        , -- All of it, from the ask.
          ( "Shown", .shown )
        ]
        ++ [ line "Late"
                (String.fromInt late
                    ++ " of the last "
                    ++ String.fromInt (List.length frames)
                    ++ " frames over 25 ms apart"
                )
                size
           ]


{-| Each time since boot that a program hung or crashed and Elm OS started again, newest
first, or that there were none.
-}
restartLines : Info a -> Coord Units.UiPixels -> List (Ui.Element UiId)
restartLines model size =
    case List.reverse (Maybe.map .restarts model.system |> Maybe.withDefault []) of
        [] ->
            [ line "Restarts" "none since boot" size ]

        restarts ->
            List.indexedMap
                (\i restart ->
                    line
                        (if i == 0 then
                            "Restarts"

                         else
                            ""
                        )
                        (Clock.timeOnly model.utcOffsetMinutes (Time.millisToPosix restart.at) ++ ": " ++ restart.why)
                        size
                )
                restarts


{-| The last few sleeps, newest first (how long, how much of it in S0ix, what woke the
computer), and the PCI devices without a driver, which stay powered on while asleep and
can keep the chipset out of S0ix.
-}
sleepLines : Info a -> Coord Units.UiPixels -> List (Ui.Element UiId)
sleepLines model size =
    let
        labelled : String -> List String -> List (Ui.Element UiId)
        labelled label texts =
            List.indexedMap
                (\i text ->
                    line
                        (if i == 0 then
                            label

                         else
                            ""
                        )
                        text
                        size
                )
                texts
    in
    labelled "Sleeps"
        (case List.reverse model.sleeps.reports of
            [] ->
                [ "none since boot" ]

            reports ->
                List.concatMap (sleepText model) (List.take 3 reports)
        )
        ++ labelled "No driver"
            (case model.sleeps.noDriver of
                [] ->
                    [ "none" ]

                devices ->
                    devices
            )


{-| A sleep in two lines, so the window's width doesn't cut off what woke it, and one or two
more about its alarm.
-}
sleepText : Info a -> SystemInfo.Types.SleepReport -> List String
sleepText model report =
    let
        at =
            Clock.timeOnly model.utcOffsetMinutes (Time.millisToPosix report.at)
    in
    if report.error /= "" then
        [ at ++ " failed:", "  " ++ report.error ]

    else
        [ at
            ++ " "
            ++ duration report.asleepS
            ++ " "
            ++ report.kind
            ++ (case report.lowPowerS of
                    Just low ->
                        ", S0ix " ++ Weather.fixed 0 (100 * low / max 1 report.asleepS) ++ "%"

                    Nothing ->
                        ""
               )
        , "  woke: "
            ++ (if report.wokeBy == "" then
                    "?"

                else
                    report.wokeBy
               )
        ]
            ++ (case report.alarmS of
                    Just alarm ->
                        if report.alarmError == "" then
                            [ "  alarm: after " ++ duration alarm ]

                        else
                            [ "  alarm: after " ++ duration alarm ++ ", failed", "  " ++ report.alarmError ]

                    Nothing ->
                        []
               )


duration : Float -> String
duration seconds =
    if seconds < 60 then
        Weather.fixed 0 seconds ++ " s"

    else if seconds < 3600 then
        Weather.fixed 0 (seconds / 60) ++ " min"

    else
        Weather.fixed 1 (seconds / 3600) ++ " h"


{-| The size of the Model's newest snapshot, and when it was written.
-}
snapshotText : Info a -> String
snapshotText model =
    case model.lastSnapshot of
        Nothing ->
            "none yet"

        Just snapshot ->
            let
                kilobytes =
                    Weather.fixed 1 (toFloat snapshot.bytes / 1024) ++ " KB"
            in
            case snapshot.time of
                Just time ->
                    kilobytes
                        ++ " at "
                        ++ Clock.timeOnly model.utcOffsetMinutes time
                        ++ (case model.time of
                                Just now ->
                                    ", "
                                        ++ String.fromInt
                                            (max 0 (Time.posixToMillis now - Time.posixToMillis time) // 1000)
                                        ++ " s ago"

                                Nothing ->
                                    ""
                           )

                Nothing ->
                    kilobytes


type OutMsg
    = NoOutMsg
    | ChangeDisplays Display.Settings


onAppOpen : App.Event SystemInfo.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( { model | lastDay = Nothing }, NoOutMsg )


onAppClose : App.Event SystemInfo.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick :
    Days
    -> Displays a
    -> App.Event SystemInfo.Types.UiId
    -> SystemInfo.Types.UiId
    -> Model
    -> ( Model, OutMsg )
onClick range { displays, displaySettings } _ id model =
    case id of
        SystemInfo.Types.RowsViewport ->
            ( model, NoOutMsg )

        SystemInfo.Types.DisplaysViewport ->
            ( model, NoOutMsg )

        SystemInfo.Types.ActiveTimeViewport ->
            ( model, NoOutMsg )

        SystemInfo.Types.TabButton tab ->
            ( { model | tab = tab }, NoOutMsg )

        SystemInfo.Types.DisplayBox display ->
            ( { model
                | drag =
                    if List.length displays > 1 then
                        Just { display = display, by = Coord.origin }

                    else
                        Nothing
              }
            , NoOutMsg
            )

        SystemInfo.Types.SideBySideButton ->
            ( model
            , ChangeDisplays
                { displaySettings
                    | positions =
                        List.foldl
                            (\display positions -> SeqDict.remove (Display.connector display) positions)
                            displaySettings.positions
                            displays
                }
            )

        SystemInfo.Types.ScaleButton display chosen ->
            ( model
            , ChangeDisplays
                { displaySettings | scales = SeqDict.update display (\_ -> chosen) displaySettings.scales }
            )

        SystemInfo.Types.PeriodButton period ->
            ( { model | period = period }, NoOutMsg )

        SystemInfo.Types.EarlierButton ->
            ( shift -1 range model, NoOutMsg )

        SystemInfo.Types.LaterButton ->
            ( shift 1 range model, NoOutMsg )

        SystemInfo.Types.DayBar day ->
            ( { model | period = SystemInfo.Types.OneDay, lastDay = unlessToday range day }, NoOutMsg )


{-| The mouse moved this far: the display it holds goes with it.
-}
dragBy : Coord Units.UiPixels -> Model -> Model
dragBy by model =
    case model.drag of
        Just drag ->
            { model | drag = Just { drag | by = Coord.plus by drag.by } }

        Nothing ->
            model


{-| The left mouse button went up: a display that was held stays where it is now, next to the others.
-}
onMouseUp : Displays a -> App.Event SystemInfo.Types.UiId -> Model -> ( Model, OutMsg )
onMouseUp { displays, displaySettings } event model =
    case model.drag of
        Just drag ->
            ( { model | drag = Nothing }
            , if drag.by == Coord.origin then
                NoOutMsg

              else
                let
                    arranged : List Display
                    arranged =
                        Display.arrange displaySettings displays
                in
                ChangeDisplays
                    (Display.move
                        drag.display
                        (heldAt (pictureOf event.size arranged) drag arranged)
                        arranged
                        displaySettings
                    )
            )

        Nothing ->
            ( model, NoOutMsg )


{-| Left and right go back and forth in the time in apps, and Escape lets go of a display where it was.
-}
onKey : Days -> App.Event SystemInfo.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey range _ press model =
    ( case model.tab of
        SystemInfo.Types.ComputerTab ->
            model

        SystemInfo.Types.DisplaysTab ->
            if press.key == Keyboard.Escape then
                { model | drag = Nothing }

            else
                model

        SystemInfo.Types.ActiveTimeTab ->
            case press.key of
                Keyboard.ArrowLeft ->
                    shift -1 range model

                Keyboard.ArrowRight ->
                    shift 1 range model

                _ ->
                    model
    , NoOutMsg
    )


{-| There are no sliders to move.
-}
onSlide : App.Event SystemInfo.Types.UiId -> SystemInfo.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event SystemInfo.Types.UiId -> SystemInfo.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )



-- DISPLAYS


{-| The displays there are and what the user chose for them, from the Model.
-}
type alias Displays a =
    { a | displays : List Display, displaySettings : Display.Settings }


{-| The Displays tab: where they are, and about each.
-}
displaysRows : Info a -> Coord Units.UiPixels -> Coord Units.UiPixels -> List (Ui.Element UiId)
displaysRows model windowSize size =
    let
        arranged : List Display
        arranged =
            Display.arrange model.displaySettings model.displays

        sideBySide : List Display
        sideBySide =
            Display.arrange Display.noSettings model.displays

        picture : Picture
        picture =
            pictureOf windowSize arranged
    in
    (if List.length arranged > 1 then
        [ Ui.customTextWrapped
            Sprite.Small
            (Coord.x picture.size)
            [ { text = "Drag the screens to where they stand. The mouse goes from one to the other through the edges marked here."
              , color = Color.dimTextColor
              , font = Sprite.Sans Sprite.Regular
              , decorations = []
              , link = Nothing
              }
            ]
        , displaysPicture picture model.systemInfo.drag arranged
        ]
            ++ (if List.map .position arranged == List.map .position sideBySide then
                    []

                else
                    [ Ui.button
                        { id = UiId.SystemInfo SystemInfo.Types.SideBySideButton, pad = Ui.padXY 8 2 }
                        (Ui.text "Put them side by side")
                    ]
               )

     else
        []
    )
        ++ List.map (displayRows size) model.displays
        ++ [ brightnessLine size model.brightness ]


{-| What a display is called, and its size and UI scale.
-}
displayRows : Coord Units.UiPixels -> Display -> Ui.Element UiId
displayRows size display =
    let
        pixels : Coord units -> String
        pixels coord =
            String.fromInt (Coord.xRaw coord) ++ " x " ++ String.fromInt (Coord.yRaw coord)

        ( width, height ) =
            Tuple.mapBoth toFloat toFloat display.sizeMm

        -- Inches, as screens are sold.
        diagonal : Float
        diagonal =
            sqrt (width * width + height * height) / 25.4

        scale : Maybe Units.UiScale -> String -> Ui.RadioOption UiId
        scale chosen label =
            { id = UiId.SystemInfo (SystemInfo.Types.ScaleButton (Display.connector display) chosen)
            , isSelected = display.chosenScale == chosen
            , label = Ui.text label
            }
    in
    Ui.column
        3
        [ Ui.bigText (displayName display)
        , line "Pixels" (pixels display.size ++ ", " ++ Weather.fixed 0 display.refreshHz ++ " Hz") size
        , line "Size"
            (if diagonal > 0 then
                Weather.fixed 1 diagonal
                    ++ " inches ("
                    ++ Weather.fixed 0 (width / 10)
                    ++ " x "
                    ++ Weather.fixed 0 (height / 10)
                    ++ " cm)"

             else
                "the screen doesn't say"
            )
            size
        , Ui.row
            0
            [ Ui.monoText (String.padRight 10 ' ' "UI scale")
            , Ui.radioRow
                (Ui.padXY 10 2)
                [ scale
                    Nothing
                    ("Automatic ("
                        ++ String.fromInt (Units.scaleInt (Display.uiScale { display | chosenScale = Nothing }))
                        ++ "x)"
                    )
                , scale (Just (Quantity 1)) "1x"
                , scale (Just (Quantity 2)) "2x"
                ]
            ]
        , line "UI size" (pixels (Display.uiSize display) ++ " UI pixels") size
        ]


displayName : Display -> String
displayName display =
    if Display.builtIn display then
        "Built-in screen (" ++ display.name ++ ")"

    else
        display.name


{-| How the displays are drawn: `topLeft` of their space is in the top left corner of a picture of this
size, and each of its pixels is `zoom` of theirs.
-}
type alias Picture =
    { size : Coord Units.UiPixels, zoom : Float, topLeft : ( Float, Float ) }


{-| The picture for a window of this size: with the displays in the middle, and room to have them all in a row
or on top of each other. How big they are drawn doesn't depend on where they are.
-}
pictureOf : Coord Units.UiPixels -> List Display -> Picture
pictureOf windowSize displays =
    let
        largest : (Display -> Int) -> Float
        largest value =
            List.map value displays |> List.maximum |> Maybe.withDefault 0 |> toFloat

        -- All of them, with half of one on each side.
        room : (Display -> Int) -> Float
        room value =
            toFloat (List.sum (List.map value displays)) + largest value

        width : Float
        width =
            largest (\display -> Coord.xRaw display.position + Coord.xRaw display.size)

        height : Float
        height =
            largest (\display -> Coord.yRaw display.position + Coord.yRaw display.size)

        size : Coord Units.UiPixels
        size =
            Coord.xy (max 200 (Coord.xRaw windowSize - 44)) 300

        zoom : Float
        zoom =
            max 1
                (max
                    (room (\display -> Coord.xRaw display.size) / toFloat (Coord.xRaw size))
                    (room (\display -> Coord.yRaw display.size) / toFloat (Coord.yRaw size))
                )
    in
    { size = size
    , zoom = zoom
    , topLeft =
        ( (width - zoom * toFloat (Coord.xRaw size)) / 2
        , (height - zoom * toFloat (Coord.yRaw size)) / 2
        )
    }


{-| Where the display that the mouse holds is now, in the displays' space.
-}
heldAt :
    Picture
    -> { display : Display.Connector, by : Coord Units.UiPixels }
    -> List Display
    -> Coord Units.DevicePixels
heldAt picture drag displays =
    List.filter (\display -> Display.connector display == drag.display) displays
        |> List.head
        |> Maybe.map .position
        |> Maybe.withDefault Coord.origin
        |> Coord.plus
            (Coord.xy
                (round (toFloat (Coord.xRaw drag.by) * picture.zoom))
                (round (toFloat (Coord.yRaw drag.by) * picture.zoom))
            )


{-| The displays as boxes where they are, with the edges the mouse goes through marked. One that is held is under the
mouse, with an outline where it goes when it is let go of.
-}
displaysPicture :
    Picture
    -> Maybe { display : Display.Connector, by : Coord Units.UiPixels }
    -> List Display
    -> Ui.Element UiId
displaysPicture picture drag displays =
    let
        inPicture : Coord Units.DevicePixels -> Coord Units.UiPixels
        inPicture point =
            Coord.xy
                (round ((toFloat (Coord.xRaw point) - Tuple.first picture.topLeft) / picture.zoom))
                (round ((toFloat (Coord.yRaw point) - Tuple.second picture.topLeft) / picture.zoom))

        boxSize : Display -> Coord Units.UiPixels
        boxSize display =
            Coord.minus (inPicture display.position) (inPicture (Coord.plus display.size display.position))

        box : Display -> ( Coord Units.UiPixels, Ui.Element UiId )
        box display =
            let
                size : Coord Units.UiPixels
                size =
                    boxSize display

                label : Color -> String -> Ui.Element UiId
                label color text =
                    Ui.colorText
                        color
                        (Sprite.ellipsis
                            Sprite.Small
                            (Sprite.Sans Sprite.Regular)
                            (Quantity.minus (Units.ui 8) (Coord.x size))
                            text
                        )
            in
            ( inPicture display.position
            , Ui.customButton
                { id = UiId.SystemInfo (SystemInfo.Types.DisplayBox (Display.connector display))
                , pad = Ui.noPadding
                , inFront = []
                , style =
                    Ui.BorderAndFill
                        { borderWidth = 1, borderColor = Color.outlineColor, fillColor = Color.highlightColor }
                , borderAndFillFocus = Ui.defaultButtonBorderAndFillFocus
                }
                (Ui.center
                    { size = size }
                    (Ui.column
                        0
                        [ label Color.textColor
                            (if Display.builtIn display then
                                "Built-in"

                             else
                                display.name
                            )
                        , label Color.dimTextColor
                            (String.fromInt (Coord.xRaw display.size)
                                ++ " x "
                                ++ String.fromInt (Coord.yRaw display.size)
                            )
                        ]
                    )
                )
            )

        -- Where all of them are once the one that is held is let go of.
        landed : List Display
        landed =
            case drag of
                Just held ->
                    Display.landing held.display (heldAt picture held displays) displays

                Nothing ->
                    displays

        ( heldDisplays, others ) =
            List.partition (\display -> Maybe.map .display drag == Just (Display.connector display)) landed

        outline : Display -> ( Coord Units.UiPixels, Ui.Element UiId )
        outline display =
            ( inPicture display.position
            , Ui.el
                { pad = Ui.noPadding
                , style =
                    Ui.BorderOnly { borderWidth = 1, borderColor = Color.focusedUiColor }
                }
                (Ui.triangles { size = boxSize display, triangles = [] })
            )

        crossing :
            { topLeft : Coord Units.DevicePixels, bottomRight : Coord Units.DevicePixels }
            -> ( Coord Units.UiPixels, Ui.Element UiId )
        crossing edge =
            let
                topLeft : Coord Units.UiPixels
                topLeft =
                    Coord.minus (Coord.xy 1 1) (inPicture edge.topLeft)

                size : Coord Units.UiPixels
                size =
                    Coord.minus topLeft (Coord.plus (Coord.xy 2 2) (inPicture edge.bottomRight))
            in
            ( topLeft
            , Ui.triangles
                { size = size
                , triangles =
                    Sprite.rectangle
                        Color.focusedUiColor
                        { topLeft = Coord.origin, bottomRight = size }
                        Coord.origin
                        size
                }
            )
    in
    Ui.el
        { pad = Ui.noPadding, style = Ui.defaultElBorderAndFill }
        (Ui.inFrontClipped
            picture.size
            (List.map box others
                ++ List.map outline heldDisplays
                ++ List.map crossing (Display.crossings landed)
                ++ (case drag of
                        Just held ->
                            List.map
                                (\display -> box { display | position = heldAt picture held displays })
                                heldDisplays

                        Nothing ->
                            []
                   )
            )
        )



-- TIME IN APPS


days : { a | time : Maybe Time.Posix, utcOffsetMinutes : Maybe Int, activeTime : ActiveTime UiId.App } -> Days
days model =
    let
        today : ActiveTime.Day
        today =
            ActiveTime.dayAt model.utcOffsetMinutes (Maybe.withDefault (Time.millisToPosix 0) model.time)
    in
    { today = today, first = Maybe.withDefault today (ActiveTime.firstDay model.activeTime) }


{-| How many days a period has. All of them: Nothing.
-}
periodLength : SystemInfo.Types.Period -> Maybe Int
periodLength period =
    case period of
        SystemInfo.Types.OneDay ->
            Just 1

        SystemInfo.Types.SevenDays ->
            Just 7

        SystemInfo.Types.ThirtyDays ->
            Just 30

        SystemInfo.Types.AllTime ->
            Nothing


{-| Goes this many periods later (or earlier), no further than the days there are.
-}
shift : Int -> Days -> Model -> Model
shift by range model =
    case periodLength model.period of
        Just length ->
            let
                (ActiveTime.Day last) =
                    Maybe.withDefault range.today model.lastDay

                (ActiveTime.Day first) =
                    range.first

                (ActiveTime.Day today) =
                    range.today
            in
            { model | lastDay = unlessToday range (ActiveTime.Day (clamp first today (last + by * length))) }

        Nothing ->
            model


unlessToday : Days -> ActiveTime.Day -> Maybe ActiveTime.Day
unlessToday range day =
    if day == range.today then
        Nothing

    else
        Just day


{-| The Time in apps tab: a period to choose, how long the user was active in it, a chart of when,
and each app's time.
-}
activeTimeRows : (UiId.App -> String) -> Info a -> Quantity Int Units.UiPixels -> List (Ui.Element UiId)
activeTimeRows appName model width =
    let
        range : Days
        range =
            days model

        state : Model
        state =
            model.systemInfo

        (ActiveTime.Day today) =
            range.today

        (ActiveTime.Day first) =
            range.first

        ( start, last ) =
            case periodLength state.period of
                Just length ->
                    let
                        (ActiveTime.Day end) =
                            Maybe.withDefault range.today state.lastDay
                    in
                    ( end - length + 1, end )

                Nothing ->
                    ( first, today )

        shownDays : List ( Int, ActiveTime.HourUse UiId.App )
        shownDays =
            List.map
                (\day ->
                    ( day
                    , ActiveTime.sum (List.map Tuple.second (ActiveTime.hoursOf (ActiveTime.Day day) model.activeTime))
                    )
                )
                (List.range start last)

        all : ActiveTime.HourUse UiId.App
        all =
            ActiveTime.sum (List.map Tuple.second shownDays)

        -- The days of the period since counting began, which the average is over.
        counted : Int
        counted =
            List.length (List.filter (\( day, _ ) -> day >= first && day <= today) shownDays)

        apps : List ( UiId.App, Duration )
        apps =
            List.sortBy (\( _, time ) -> negate (Duration.inSeconds time)) (SeqDict.toList all.apps)

        arrow : SystemInfo.Types.UiId -> String -> Bool -> Ui.Element UiId
        arrow id label canGo =
            Ui.button { id = UiId.SystemInfo id, pad = Ui.padXY 8 0 }
                (Ui.monoColorText
                    (if canGo then
                        Color.textColor

                     else
                        Color.dimTextColor
                    )
                    label
                )

        periodRow : Ui.Element UiId
        periodRow =
            Ui.row
                8
                (Ui.radioRow (Ui.padXY 8 2)
                    (List.map
                        (\( period, label ) ->
                            { id = UiId.SystemInfo (SystemInfo.Types.PeriodButton period)
                            , isSelected = state.period == period
                            , label = Ui.text label
                            }
                        )
                        [ ( SystemInfo.Types.OneDay, "Day" )
                        , ( SystemInfo.Types.SevenDays, "7 days" )
                        , ( SystemInfo.Types.ThirtyDays, "30 days" )
                        , ( SystemInfo.Types.AllTime, "All" )
                        ]
                    )
                    :: (case periodLength state.period of
                            Just _ ->
                                [ arrow SystemInfo.Types.EarlierButton "<" (start > first)
                                , arrow SystemInfo.Types.LaterButton ">" (last < today)
                                ]

                            Nothing ->
                                []
                       )
                    ++ [ Ui.text (periodText state.period { today = today, start = start, last = last }) ]
                )

        summary : Ui.Element UiId
        summary =
            Ui.row
                12
                [ Ui.bigText (spent all.total)
                , case periodLength state.period of
                    Just 1 ->
                        Ui.empty

                    _ ->
                        Ui.colorText
                            Color.dimTextColor
                            (spent (Quantity.divideBy (toFloat (max 1 counted)) all.total) ++ " a day on average")
                ]

        hourChart : List (Ui.Element UiId)
        hourChart =
            let
                hours : SeqDict ActiveTime.HourOfDay (ActiveTime.HourUse UiId.App)
                hours =
                    SeqDict.fromList (ActiveTime.hoursOf (ActiveTime.Day last) model.activeTime)
            in
            [ Ui.colorText Color.dimTextColor "By hour (a full bar is the whole hour)"
            , chart width
                (Duration.hours 1)
                (List.map
                    (\hour ->
                        { value =
                            SeqDict.get (ActiveTime.HourOfDay hour) hours
                                |> Maybe.map .total
                                |> Maybe.withDefault Quantity.zero
                        , above = ""
                        , below =
                            if modBy 3 hour == 0 then
                                String.padLeft 2 '0' (String.fromInt hour)

                            else
                                ""
                        , id = Nothing
                        }
                    )
                    (List.range 0 23)
                )
            ]

        dayChart : Int -> List (Ui.Element UiId)
        dayChart length =
            let
                values : List ( Int, Duration )
                values =
                    List.map (\( day, use ) -> ( day, use.total )) shownDays

                tallest : Duration
                tallest =
                    List.foldl (\( _, value ) highest -> Quantity.max value highest) Quantity.zero values
            in
            [ Ui.colorText
                Color.dimTextColor
                ("By day (the tallest is " ++ spent tallest ++ "). Click a day to see its hours.")
            , chart width
                (Quantity.max (Duration.minutes 1) tallest)
                (List.map
                    (\( day, value ) ->
                        { value = value
                        , above =
                            if length <= 7 then
                                spentShort value

                            else
                                ""
                        , below =
                            Date.format
                                (if length <= 7 then
                                    "EEE d"

                                 else
                                    "d"
                                )
                                (Date.fromRataDie day)
                        , id = Just (UiId.SystemInfo (SystemInfo.Types.DayBar (ActiveTime.Day day)))
                        }
                    )
                    values
                )
            ]

        chartRows : List (Ui.Element UiId)
        chartRows =
            case periodLength state.period of
                Just length ->
                    if length == 1 then
                        hourChart

                    else
                        dayChart length

                Nothing ->
                    []

        nameWidth : Int
        nameWidth =
            180

        timeWidth : Int
        timeWidth =
            110

        barRoom : Int
        barRoom =
            max 10 (Quantity.unwrap width - nameWidth - timeWidth - 50)

        longest : Duration
        longest =
            Maybe.withDefault Quantity.zero (Maybe.map Tuple.second (List.head apps))

        appRow : ( UiId.App, Duration ) -> Ui.Element UiId
        appRow ( app, time ) =
            Ui.row
                8
                [ Ui.left (Units.ui nameWidth) (Ui.monoText (appName app))
                , bar
                    { width = barRoom, height = 10 }
                    { left = 0
                    , top = 0
                    , width = max 2 (round (toFloat barRoom * Quantity.ratio time longest))
                    , height = 10
                    }
                , Ui.right { width = Units.ui timeWidth } (Ui.monoText (spent time))
                ]
    in
    periodRow
        :: summary
        :: chartRows
        ++ (if List.isEmpty apps then
                [ Ui.colorText Color.dimTextColor "No app was used then." ]

            else
                [ Ui.column 3 (List.map appRow apps) ]
           )
        ++ [ Ui.customTextWrapped
                Sprite.Small
                width
                [ { text = "An app counts for 2 minutes after you last did something in it, and while it plays a video or is in a call."
                  , color = Color.dimTextColor
                  , font = Sprite.Sans Sprite.Regular
                  , decorations = []
                  , link = Nothing
                  }
                ]
           ]


{-| What a period is called, from its days (Date.toRataDie's).
-}
periodText : SystemInfo.Types.Period -> { today : Int, start : Int, last : Int } -> String
periodText period { today, start, last } =
    let
        short : Int -> String
        short day =
            if day == today then
                "today"

            else
                Date.format "d MMM" (Date.fromRataDie day)

        range : String
        range =
            short start ++ " to " ++ short last
    in
    case period of
        SystemInfo.Types.OneDay ->
            if last == today then
                "Today"

            else if last == today - 1 then
                "Yesterday"

            else
                Date.format "EEEE d MMMM" (Date.fromRataDie last)

        SystemInfo.Types.SevenDays ->
            range

        SystemInfo.Types.ThirtyDays ->
            range

        SystemInfo.Types.AllTime ->
            "Since " ++ Date.format "d MMMM y" (Date.fromRataDie start)


type alias Bar =
    { value : Duration
    , above : String
    , below : String
    , -- Of the button it is, if clicking it does something.
      id : Maybe UiId
    }


{-| Bars side by side across `width`, as tall as their value is of `full`.
-}
chart : Quantity Int Units.UiPixels -> Duration -> List Bar -> Ui.Element UiId
chart width full bars =
    let
        slot : Int
        slot =
            (Quantity.unwrap width - 10) // max 1 (List.length bars)

        barWidth : Int
        barWidth =
            clamp 1 48 (slot - 4)

        height : Int
        height =
            100

        label : Color -> String -> Ui.Element UiId
        label color text =
            Ui.center { size = Coord.xy slot (Coord.yRaw (Ui.size (Ui.monoText "0"))) } (Ui.monoColorText color text)

        column : Bar -> Ui.Element UiId
        column shown =
            let
                filled : Int
                filled =
                    if Quantity.greaterThan Quantity.zero shown.value then
                        clamp 2 height (round (toFloat height * Quantity.ratio shown.value full))

                    else
                        0

                picture : Ui.Element UiId
                picture =
                    bar
                        { width = slot, height = height }
                        { left = (slot - barWidth) // 2, top = height - filled, width = barWidth, height = filled }
            in
            Ui.column 2
                [ label Color.textColor shown.above
                , case shown.id of
                    Just id ->
                        Ui.customButton
                            { id = id
                            , pad = Ui.noPadding
                            , inFront = []
                            , style = Ui.NoBorderOrFill
                            , borderAndFillFocus = Ui.NoBorderOrFill
                            }
                            picture

                    Nothing ->
                        picture
                , label Color.dimTextColor shown.below
                ]
    in
    Ui.rowTop 0 (List.map column bars)


{-| A space of this size with a bar in it, and a faint line along its bottom.
-}
bar : { width : Int, height : Int } -> { left : Int, top : Int, width : Int, height : Int } -> Ui.Element UiId
bar space filled =
    let
        everything : { topLeft : Coord Units.UiPixels, bottomRight : Coord Units.UiPixels }
        everything =
            { topLeft = Coord.origin, bottomRight = Coord.xy 99999 99999 }

        rectangle : Color -> Int -> Int -> Int -> Int -> List (Sprite.Triangle Units.UiPixels)
        rectangle color left top width2 height2 =
            Sprite.rectangle color everything (Coord.xy left top) (Coord.xy width2 height2)
    in
    Ui.triangles
        { size = Coord.xy space.width space.height
        , triangles =
            rectangle Color.outlineColor 0 (space.height - 1) space.width 1
                ++ rectangle Color.chartBarColor filled.left filled.top filled.width filled.height
        }


{-| "3 h 12 min"
-}
spent : Duration -> String
spent time =
    let
        minutes : Int
        minutes =
            floor (Duration.inSeconds time / 60)
    in
    if minutes >= 60 then
        String.fromInt (minutes // 60) ++ " h " ++ String.fromInt (modBy 60 minutes) ++ " min"

    else if minutes == 0 && Quantity.greaterThan Quantity.zero time then
        "< 1 min"

    else
        String.fromInt minutes ++ " min"


{-| "3h12", for above a bar.
-}
spentShort : Duration -> String
spentShort time =
    let
        minutes : Int
        minutes =
            floor (Duration.inSeconds time / 60)
    in
    if minutes >= 60 then
        String.fromInt (minutes // 60) ++ "h" ++ String.padLeft 2 '0' (String.fromInt (modBy 60 minutes))

    else if minutes >= 1 then
        String.fromInt minutes ++ "m"

    else
        ""
