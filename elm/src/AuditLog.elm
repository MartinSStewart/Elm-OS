module AuditLog exposing (AuditLog, Entry, EntryId, Line, Reader, ReaderState(..), Source(..), asked, copyText, empty, entryDate, line, newest, older, read, reader, record, starts)

{-| What the program was told and what it asked the host to do, in words, for months: to look back at what
an app has been up to, or at what came before something that went wrong. The Code app's Msgs tab shows it
(Replay.elm).

MsgHistory.elm has the last two minutes, whole. This keeps a line of text for each msg and effect, and none
for those that come all the time while nothing happens (frames, mouse moves...). What a line leaves out:

  - The contents of answers, messages and files: only how big they were.
  - What was typed: only how many characters, and where. It may be a password, and a log is
    something to show to others.
  - Passwords, keys, and the headers of requests, which have cookies and tokens. The addresses are whole.

A line that comes again within minutes is counted rather than added. The newest lines are in the Model, and the others
in parts that are LargeData, so they are on the disk until they are looked at. The oldest part is forgotten when
all are more than `maxSize`.

Only `update`'s effects are in it: not those that Persist.elm adds to save the Model, nor those of drawing.

An `Entry` is text and numbers, so that a change to the Msgs or the effects needs no migration of it.

-}

import Bytes exposing (Bytes)
import Clock
import Date exposing (Date)
import Effect exposing (Effect)
import LargeData exposing (LargeData)
import Network.Types
import Time


type AuditLog
    = AuditLog
        { -- Newest first.
          recent : List Entry
        , recentSize : Int

        -- The older ones, the newest part first.
        , parts : List Part
        , nextId : Int

        -- The first entry since the program started, until it is told the time. The time in the Model is that
        -- of when it was last running.
        , untimedFrom : Maybe Int
        }


type alias Part =
    { -- The oldest entry in it.
      first : EntryId

    -- The earliest time in it.
    , from : Maybe Time.Posix
    , size : Int

    -- Newest first.
    , entries : LargeData Entries
    }


{-| What is in a LargeData has to have a name, for tools/wire.
-}
type alias Entries =
    List Entry


type alias Entry =
    { id : EntryId
    , source : Source
    , text : String

    -- When it first came, and last, as it may have come more often.
    , from : Maybe Time.Posix
    , to : Maybe Time.Posix
    , count : Int

    -- What was sent or received, all times together.
    , bytes : Int
    }


{-| Later ones are higher.
-}
type EntryId
    = EntryId Int


type Source
    = -- The mouse and the keyboard.
      User
    | -- Anything else that the host told.
      Host
    | -- What the program asked of the host.
      Asked


type alias Line =
    { source : Source, text : String, bytes : Int }


line : Source -> String -> Line
line source text =
    { source = source, text = text, bytes = 0 }


empty : AuditLog
empty =
    AuditLog { recent = [], recentSize = 0, parts = [], nextId = 0, untimedFrom = Nothing }


{-| When the newest entries are this many bytes together, they become a part. All of a part is read to see
any of it, and all of the newest entries are looked through for what changed at each snapshot.
-}
partSize : Int
partSize =
    131072


{-| How many bytes all parts together are at most: over a year of days with 2,000 lines each.
-}
maxSize : Int
maxSize =
    100 * 1000 * 1000


{-| The most characters of a line that are kept.
-}
maxLength : Int
maxLength =
    400


{-| About what an entry takes on the disk.
-}
sizeOf : Entry -> Int
sizeOf entry =
    String.length entry.text + 30


{-| The program starts: what comes before it is told the time gets the time it is told then.
-}
starts : AuditLog -> AuditLog
starts (AuditLog log) =
    AuditLog { log | untimedFrom = Just (Maybe.withDefault log.nextId log.untimedFrom) }


{-| Adds a msg and the effects it gave, if they have a line. `isNow` says whether the msg told the time.
-}
record : { time : Maybe Time.Posix, isNow : Bool } -> List Line -> AuditLog -> AuditLog
record { time, isNow } lines ((AuditLog log) as unchanged) =
    case ( lines, isNow && log.untimedFrom /= Nothing ) of
        ( [], False ) ->
            unchanged

        ( _, True ) ->
            List.foldl (add time) (setTime time unchanged) lines |> startPart

        ( _, False ) ->
            List.foldl (add time) unchanged lines |> startPart


setTime : Maybe Time.Posix -> AuditLog -> AuditLog
setTime time (AuditLog log) =
    case log.untimedFrom of
        Just first ->
            AuditLog
                { log
                    | recent =
                        List.map
                            (\entry ->
                                if idToInt entry.id >= first then
                                    { entry | from = time, to = time }

                                else
                                    entry
                            )
                            log.recent
                    , untimedFrom = Nothing
                }

        Nothing ->
            AuditLog log


idToInt : EntryId -> Int
idToInt (EntryId id) =
    id


add : Maybe Time.Posix -> Line -> AuditLog -> AuditLog
add time new (AuditLog log) =
    let
        text : String
        text =
            if String.length new.text > maxLength then
                String.left maxLength new.text ++ "…"

            else
                new.text
    in
    case addToSame lookBack [] (Maybe.withDefault 0 log.untimedFrom) time { new | text = text } log.recent of
        Just recent ->
            AuditLog { log | recent = recent }

        Nothing ->
            let
                entry : Entry
                entry =
                    { id = EntryId log.nextId
                    , source = new.source
                    , text = text
                    , from = time
                    , to = time
                    , count = 1
                    , bytes = new.bytes
                    }
            in
            AuditLog
                { log
                    | recent = entry :: log.recent
                    , recentSize = log.recentSize + sizeOf entry
                    , nextId = log.nextId + 1
                }


{-| Among how many of the newest entries the same line is looked for.
-}
lookBack : Int
lookBack =
    40


{-| For how long the same line is counted in one entry, in milliseconds.
-}
sameForMs : Int
sameForMs =
    10 * 60 * 1000


{-| The entries with the line counted in one that says the same, if one does. What the user did is only counted with
what they did last, as the order says something there.
-}
addToSame : Int -> List Entry -> Int -> Maybe Time.Posix -> Line -> List Entry -> Maybe (List Entry)
addToSame left passed first time new entries =
    case entries of
        entry :: rest ->
            if left <= 0 || idToInt entry.id < first then
                Nothing

            else if entry.source == new.source && entry.text == new.text then
                if isRecent entry.from time then
                    Just
                        (List.foldl
                            (::)
                            ({ entry | to = time, count = entry.count + 1, bytes = entry.bytes + new.bytes } :: rest)
                            passed
                        )

                else
                    Nothing

            else if entry.source == User && new.source == User then
                Nothing

            else
                addToSame (left - 1) (entry :: passed) first time new rest

        [] ->
            Nothing


isRecent : Maybe Time.Posix -> Maybe Time.Posix -> Bool
isRecent from now =
    case ( from, now ) of
        ( Just before, Just after ) ->
            abs (Time.posixToMillis after - Time.posixToMillis before) < sameForMs

        ( Nothing, Nothing ) ->
            True

        ( Just _, Nothing ) ->
            False

        ( Nothing, Just _ ) ->
            False


startPart : AuditLog -> AuditLog
startPart (AuditLog log) =
    case ( List.reverse log.recent, log.recentSize >= partSize && log.untimedFrom == Nothing ) of
        ( oldest :: _, True ) ->
            let
                part : Part
                part =
                    { first = oldest.id
                    , from =
                        List.filterMap (\entry -> Maybe.map Time.posixToMillis entry.from) log.recent
                            |> List.minimum
                            |> Maybe.map Time.millisToPosix
                    , size = log.recentSize
                    , entries = LargeData.set log.recent
                    }
            in
            AuditLog { log | recent = [], recentSize = 0, parts = keepSize maxSize (part :: log.parts) }

        _ ->
            AuditLog log


keepSize : Int -> List Part -> List Part
keepSize size parts =
    case parts of
        part :: rest ->
            if part.size > size then
                []

            else
                part :: keepSize (size - part.size) rest

        [] ->
            []



-- WHAT AN EFFECT IS


{-| Nothing for the effects of each frame, and for reading how the computer is doing, again and again.
-}
asked : Effect -> Maybe Line
asked effect =
    let
        says : String -> Maybe Line
        says text =
            Just (line Asked text)

        sends : String -> Bytes -> Maybe Line
        sends text data =
            Just { source = Asked, text = text, bytes = Bytes.width data }

        socket : Effect.SocketId -> String
        socket (Effect.SocketId id) =
            id

        tls : Effect.TlsId -> String
        tls (Effect.TlsId id) =
            id
    in
    case effect of
        Effect.Render _ ->
            Nothing

        Effect.SetCursor _ ->
            Nothing

        Effect.WifiScan ->
            says "Look for wifi networks"

        Effect.WifiConnect { ssid } ->
            says ("Connect to the wifi " ++ Network.Types.ssidToString ssid)

        Effect.WifiDisconnect ->
            says "Disconnect the wifi"

        Effect.Power action ->
            says
                (case action of
                    Effect.PowerOff ->
                        "Power off"

                    Effect.Restart ->
                        "Restart"

                    Effect.Sleep _ ->
                        "Sleep"
                )

        Effect.Http { id, method, url, body } ->
            sends (method ++ " " ++ url ++ " (" ++ id ++ ")") body

        Effect.ListDir path ->
            ifNotKernels [ path ] ("List the folder " ++ path)

        Effect.ReadFiles { paths } ->
            ifNotKernels paths ("Read " ++ String.join ", " paths)

        Effect.ReadBytes { path } ->
            ifNotKernels [ path ] ("Read from " ++ path)

        Effect.Sha256 { path } ->
            says ("Work out the SHA-256 of " ++ path)

        Effect.WriteSys { path, text } ->
            says ("Write " ++ text ++ " to " ++ path)

        Effect.AppendFile { path, text } ->
            Just { source = Asked, text = "Add to the file " ++ path, bytes = String.length text }

        Effect.WriteFile { path, data } ->
            sends ("Write the file " ++ path) data

        Effect.Log text ->
            says ("Log: " ++ text)

        Effect.SwitchReady ->
            says "Ready for the new build"

        Effect.ReadSnapshot ->
            Nothing

        Effect.WriteSnapshot _ ->
            Nothing

        Effect.ReplayLog _ ->
            Nothing

        Effect.WebSocketOpen { id, url } ->
            says ("Open the WebSocket " ++ url ++ " (" ++ socket id ++ ")")

        Effect.WebSocketSend { id, data } ->
            sends ("Send on the WebSocket " ++ socket id) data

        Effect.WebSocketClose id ->
            says ("Close the WebSocket " ++ socket id)

        Effect.TlsOpen { id, host, portNumber } ->
            says ("Connect to " ++ host ++ ":" ++ String.fromInt portNumber ++ " (" ++ tls id ++ ")")

        Effect.TlsSend { id, data } ->
            sends ("Send on the connection " ++ tls id) data

        Effect.TlsClose id ->
            says ("Close the connection " ++ tls id)

        Effect.WriteTexture _ ->
            Nothing

        Effect.Build { modules } ->
            says ("Build Elm OS, from " ++ String.fromInt (List.length modules) ++ " modules")

        Effect.ListDisks ->
            says "List the disks"

        Effect.Install { disk } ->
            says ("Install Elm OS on " ++ disk)

        Effect.UpdateInstall { disk } ->
            says ("Update the Elm OS on " ++ disk)

        Effect.FollowDeployed ->
            says "Follow the deployed builds"

        Effect.KeyboardLights _ ->
            Nothing

        Effect.Async { id } ->
            says ("Start a worker (" ++ id ++ ")")

        Effect.AsyncDone _ ->
            Nothing

        Effect.Audio _ ->
            Nothing

        Effect.AudioSamples _ ->
            Nothing

        Effect.MicrophoneCleaned _ ->
            Nothing

        Effect.MountRemovable ->
            says "Mount the USB sticks"

        Effect.ReadFile path ->
            says ("Read " ++ path)

        Effect.MakeCertificate _ ->
            says "Make a certificate"

        Effect.TlsOpenPeer { id, host, portNumber } ->
            says ("Connect to the device at " ++ host ++ ":" ++ String.fromInt portNumber ++ " (" ++ tls id ++ ")")

        Effect.UdpListen portNumber ->
            says ("Listen for UDP packets on port " ++ String.fromInt portNumber)

        Effect.ShowVideos _ ->
            Nothing

        Effect.VideoData _ ->
            Nothing

        Effect.Microphone isOn ->
            says
                (if isOn then
                    "Turn on the microphone"

                 else
                    "Turn off the microphone"
                )

        Effect.SoundDriver driver ->
            says
                (if driver.older then
                    "Use the older sound driver"

                 else
                    "Use the newer sound driver"
                )

        Effect.CapturePointer isCaptured ->
            says
                (if isCaptured then
                    "Keep the mouse for a game"

                 else
                    "Let go of the mouse"
                )

        Effect.ArrangeDisplays _ ->
            says "Arrange the displays"

        Effect.PeerMessagesDone _ ->
            Nothing

        Effect.JoinParts { id, parts } ->
            says ("Put together a file from " ++ String.fromInt (List.length parts) ++ " parts (" ++ id ++ ")")


{-| Nothing if all are of the kernel's own files, which tell how the computer is: the battery, the brightness...
-}
ifNotKernels : List String -> String -> Maybe Line
ifNotKernels paths text =
    if List.all (\path -> String.startsWith "/sys/" path || String.startsWith "/proc/" path) paths then
        Nothing

    else
        Just (line Asked text)



-- READING IT


{-| A page of the entries that a search finds, while it is looked for: `read` goes through one part at a time.
-}
type alias Reader =
    { -- In lower case. An entry has all of them.
      words : List String

    -- Nothing that began after this.
    , upTo : Maybe Time.Posix

    -- Only entries before this one are left to look at. Nothing: all are.
    , before : Maybe EntryId

    -- Newest first.
    , found : List Entry
    , state : ReaderState
    }


type ReaderState
    = Reading
    | PageFull
    | AtEnd


{-| How many entries a page has.
-}
pageLength : Int
pageLength =
    200


{-| `search` is words, and the date (2026-12-28) of the last day to look at. `before` is for the next page (`older`).
-}
reader : Int -> String -> Maybe EntryId -> Reader
reader utcOffsetMinutes search before =
    let
        words : List String
        words =
            String.words (String.toLower search)

        dates : List Date
        dates =
            List.filterMap
                (\word -> Date.fromIsoString word |> Result.toMaybe)
                (List.filter (\word -> String.length word == 10) words)
    in
    { words = List.filter (\word -> not (List.member word (List.map Date.toIsoString dates))) words
    , upTo =
        List.head dates
            |> Maybe.map
                (\date ->
                    -- The first moment of the day after, there.
                    ((Date.toRataDie date + 1 - Date.toRataDie (Date.fromPosix Time.utc (Time.millisToPosix 0)))
                        * 86400000
                    )
                        - (utcOffsetMinutes * 60000)
                        |> Time.millisToPosix
                )
    , before = before
    , found = []
    , state = Reading
    }


newest : Maybe EntryId
newest =
    Nothing


{-| Where the page after this one starts, if there may be one.
-}
older : Reader -> Maybe EntryId
older page =
    case page.state of
        PageFull ->
            page.before

        Reading ->
            Nothing

        AtEnd ->
            Nothing


{-| Looks through the next part, unless the page is done.
-}
read : AuditLog -> Reader -> Reader
read (AuditLog log) page =
    let
        isLeft : EntryId -> Bool
        isLeft id =
            case page.before of
                Just before ->
                    idToInt id < idToInt before

                Nothing ->
                    True

        isInTime : Maybe Time.Posix -> Bool
        isInTime from =
            case ( page.upTo, from ) of
                ( Just upTo, Just time ) ->
                    Time.posixToMillis time < Time.posixToMillis upTo

                ( Just _, Nothing ) ->
                    True

                ( Nothing, _ ) ->
                    True

        matches : Entry -> Bool
        matches entry =
            isLeft entry.id
                && isInTime entry.from
                && (List.isEmpty page.words
                        || (let
                                text : String
                                text =
                                    String.toLower entry.text
                            in
                            List.all (\word -> String.contains word text) page.words
                           )
                   )

        lookThrough : EntryId -> List Entry -> Reader
        lookThrough first entries =
            let
                matching : List Entry
                matching =
                    List.filter matches entries

                fitting : List Entry
                fitting =
                    List.take (pageLength - List.length page.found) matching

                found : List Entry
                found =
                    page.found ++ fitting
            in
            case ( List.length found >= pageLength, List.reverse fitting ) of
                ( True, last :: _ ) ->
                    { page | found = found, before = Just last.id, state = PageFull }

                _ ->
                    { page | found = found, before = Just first }
    in
    case page.state of
        Reading ->
            case List.reverse log.recent |> List.filter (\entry -> isLeft entry.id) of
                oldest :: _ ->
                    lookThrough oldest.id log.recent

                [] ->
                    case List.filter (\part -> isLeft part.first && isInTime part.from) log.parts of
                        part :: _ ->
                            lookThrough part.first (LargeData.get part.entries)

                        [] ->
                            { page | state = AtEnd }

        PageFull ->
            page

        AtEnd ->
            page


entryDate : Int -> Entry -> Maybe Date
entryDate utcOffsetMinutes entry =
    Maybe.map (Date.fromPosix (Time.customZone utcOffsetMinutes [])) entry.from


{-| The page as text, a line for each entry.
-}
copyText : Int -> Reader -> String
copyText utcOffsetMinutes page =
    let
        time : Maybe Time.Posix -> String
        time at =
            Maybe.map (Clock.timeWithSeconds utcOffsetMinutes) at |> Maybe.withDefault "--:--:--"

        entryText : Entry -> String
        entryText entry =
            (Maybe.map Date.toIsoString (entryDate utcOffsetMinutes entry) |> Maybe.withDefault "----------")
                ++ " "
                ++ time entry.from
                ++ (case entry.source of
                        User ->
                            " user  "

                        Host ->
                            " got   "

                        Asked ->
                            " asked "
                   )
                ++ entry.text
                ++ (if entry.count > 1 then
                        " (" ++ String.fromInt entry.count ++ " times, until " ++ time entry.to ++ ")"

                    else
                        ""
                   )
                ++ (if entry.bytes > 0 then
                        " [" ++ String.fromInt entry.bytes ++ " bytes]"

                    else
                        ""
                   )
    in
    List.map entryText page.found |> String.join "\n"
