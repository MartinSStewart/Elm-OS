module HostMessage exposing (HttpFailure(..), StorageState, ToElm(..), decode, decodeNumbered)

{-| What the host sends on `fromHost` (Effect.elm): Elm's copy of host/protocol's
`ToElm`, one variant for each of its variants, in the same order, and `decode`, which
reads postcard (Postcard.elm) as the host writes it. ProtocolTest checks it against
the host's bytes for every example in host/protocol/examples.json.

Persist.elm takes the data disk's messages and its own files; the rest go to the
program (Main.persistConfig.fromHost).

-}

import Audio exposing (SourceData)
import AudioMix
import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Code.Types
import DebugInfo.Types
import Display exposing (Display)
import Install.Types
import LargeData exposing (LargeData)
import MidiViewer.Types
import Network
import Network.Ipv4 as Ipv4 exposing (Ipv4)
import Network.Types
import Postcard as P
import Time
import Wire


type ToElm
    = -- First, to each program: the connected displays, the built-in one (if any) first.
      Displays (List Display)
      -- Draw a frame now: the host's monotonic clock, in milliseconds (for how long
      -- since the last frame), and the wall clock (it can jump when NTP sets the clock).
    | Frame Float Time.Posix
    | Mouse Int Int
    | Button Int Bool
      -- Wheel clicks, positive is up.
    | Wheel Int
      -- A key went down or up (evdev's code), and whether it's the keyboard's autorepeat.
    | Key Int Bool Bool
    | Renderer { gpu : Bool, name : String, hardwareCursor : Bool }
      -- `restarts`: when a program hung or crashed since boot (wall clock, milliseconds
      -- since 1970), and how, oldest first.
    | System { kernel : String, cpu : String, commit : String, build : String, restarts : List { at : Int, why : String } }
      -- Once, when the first frame is on screen: milliseconds since the kernel started.
    | Boot { initMs : Float, elmMs : Float, frameMs : Float }
      -- For the Debug app, twice a second: the load, and each frame shown (or skipped)
      -- since the last Stats, oldest first (protocol::FrameTiming: milliseconds, -1 for
      -- a step that didn't happen or isn't known).
    | Stats
        { cores : Int
        , cpu : Float
        , cpuElm : Float
        , cpuHost : Float
        , cpuGpu : Float
        , memUsed : Int
        , memTotal : Int
        , frames : List { interval : Float, elm : Float, submit : Float, received : Float, queued : Float, gpu : Float, shown : Float }
        }
      -- The wifi card's name, if there is one.
    | WifiDevice (Maybe String)
    | WifiScan (List Network.WifiNetwork)
    | WifiStatus Network.WifiStatus
    | Wired (List Network.WiredLink)
    | NetConfig { geoUrl : String, weatherUrl : String }
      -- Where the data disk is mounted, if there is one, the HTTP requests an
      -- earlier program made that the host is still working on (Persist.elm), and the
      -- ids of the WebSockets open now (any other is closed).
    | DataDisk (Maybe String) (List String) (List String)
      -- id, status (404 included), body (Effect.bodyToString reads text)
    | HttpResponse String Int (LargeData Bytes)
      -- id, what went wrong, the host's message
    | HttpError String HttpFailure String
      -- Sorted; Nothing if the directory can't be listed.
    | Dir String (Maybe (List String))
      -- The id of the ReadFiles, and each path with its text, Nothing if it can't be read.
    | Files String (List ( String, Maybe String ))
      -- Path, offset, the bytes in hex: Nothing unless all the bytes asked for were read.
    | Bytes String Int (Maybe String)
      -- Path, the SHA-256 in hex: Nothing if the file is shorter than asked or can't be read.
    | Sha256 String (Maybe String)
      -- The host is about to replace this program with this build (Main.elm).
    | Switching String
      -- The newest deployed build, which needs the USB stick flashed again (Main.elm).
    | ReflashNeeded String
      -- Once a second, with the wall clock (the host's CLOCK_REALTIME, set from the
      -- network: host/init/src/net/ntp.rs).
    | Tick Time.Posix
      -- What the last snapshot written holds, which the host checked against its length
      -- and CRC-32 (Persist.elm). `damaged`: the file is cut short or isn't its CRC-32.
    | Snapshot { data : Maybe Bytes, damaged : Bool }
      -- After the logged messages Persist asked for again: the number of the last one
      -- an earlier program got.
    | ReplayDone Int
      -- id, the server's response headers (a cookie it sets, say)
    | WebSocketOpened String (List ( String, String ))
      -- id, a message from the server (binary, or text as UTF-8)
    | WebSocketMessage String Bytes
      -- id, why: it closed, or couldn't open. The id can be used again.
    | WebSocketClosed String String
      -- id: the TLS connection is open (Effect.TlsOpen).
    | TlsOpened String
      -- id, bytes from the server as they came: a chunk can end anywhere.
    | TlsData String Bytes
      -- id, why: it closed, or couldn't open. The id can be used again.
    | TlsClosed String String
      -- A display was plugged in or out: the displays now. Unlike Displays, not the
      -- start of a program.
    | DisplaysChanged (List Display)
      -- Two fingers on a touchpad moved (older logs only; see Gesture): UI pixels the content under the pointer
      -- follows them, positive is down (as for a Wheel click up).
    | Scroll Float
      -- Two fingers on a touchpad moved: UI pixels across and down the content under
      -- the pointer follows them (down is positive, as for a Wheel click up), and
      -- how much they spread (the distance between them over what it was: above 1
      -- zooms in). A report is either a scroll or a pinch.
    | Gesture Float Float Float
      -- The fingers lifted while scrolling: the content keeps going at this many UI
      -- pixels a second (positive is down), slowing down. 0 stops any glide.
    | ScrollMomentum Float
      -- How a build asked for with Effect.Build is going.
    | Build Code.Types.BuildStatus
      -- A build asked for with Effect.Build stopped: the Model's types aren't the
      -- running build's, and it needs this migration (Evergreen/Migrate/Local.elm),
      -- filled in, among its modules (host/init/src/build.rs).
    | MigrationNeeded { path : String, text : String, changes : String }
      -- The copies of the types a migration made on the computer is between
      -- (Evergreen.Local and Evergreen.LocalNew, by path under elm/src), as the host
      -- wrote them for the build asked for: the Code app type checks the migration
      -- against them.
    | LocalTypes (List ( String, String ))
      -- The computer's disks (Effect.ListDisks).
    | Disks (List Install.Types.Disk)
      -- How an install (Effect.Install or UpdateInstall) is going.
    | Install Install.Types.Status
      -- A laptop's lid closed (True) or opened. Also after waking from Effect.Sleep with
      -- the lid still closed, unless the computer woke straight away.
    | Lid Bool
      -- The last few times the computer slept since boot, and the PCI devices without a
      -- driver (the Debug app).
    | Sleeps DebugInfo.Types.Sleeps
      -- To a worker process only (Persist.elm): id, the job to run (Effect.Async's).
    | AsyncJob String Bytes
      -- id, a worker's answer to Effect.Async (Async.elm reads it): kept in a file by
      -- the host when it is big, like an HTTP body.
    | AsyncAnswer String (LargeData Bytes)
      -- id, why no answer came: the worker crashed, or couldn't be started.
    | AsyncFailed String String
      -- To the audio process only (Persist.elm, AudioMix.elm): what should be playing,
      -- and sources it doesn't have yet (Effect.Audio's).
    | AudioGraph Bytes (List SourceData)
      -- To the audio process only: work out these samples.
    | AudioNeed { startMs : Float, frames : Int, sampleRate : Int }
      -- The audio process started again (it crashed, say), without what it was sent:
      -- Persist.elm sends it all again. Not logged.
    | AudioRestarted
      -- The MIDI inputs (USB piano keyboards), at start and when one comes or goes.
    | MidiDevices (List MidiViewer.Types.Device)
      -- Bytes from a MIDI input (its id), as they came, and the wall clock then.
    | Midi Int Time.Posix Bytes
      -- A file Effect.ReadFile asked for, or Nothing if it couldn't be read.
    | File String (Maybe Bytes)
      -- id: Effect.Async got no answer because the computer ran out of memory and its
      -- worker was killed. Main asks whether to run it again.
    | AsyncOutOfMemory String
      -- Whether the computer is low on memory: at start, and when it changes.
    | Memory Bool
      -- The data disk: at start, and when it changes.
    | Storage StorageState


{-| How the data disk is (host persist.rs): whether it is low on space (under a tenth
free), how many MiB are free, and why nothing is written to it until the next restart,
if it isn't.
-}
type alias StorageState =
    { low : Bool, freeMiB : Int, notSaving : Maybe String }


sleepReport : BD.Decoder DebugInfo.Types.SleepReport
sleepReport =
    BD.map5
        (\at asleepS kind lowPowerS ( wokeBy, error ) ->
            { at = round at, asleepS = asleepS, kind = kind, lowPowerS = lowPowerS, wokeBy = wokeBy, error = error }
        )
        P.decodeFloat64
        P.decodeFloat64
        P.decodeString
        (P.decodeMaybe P.decodeFloat64)
        (P.decodeTuple P.decodeString P.decodeString)


type HttpFailure
    = BadUrl
    | Timeout
    | Network


{-| Nothing if the bytes aren't a message.
-}
decode : Bytes -> Maybe ToElm
decode =
    BD.decode decoder


{-| What comes on `fromHost`: the message's number in the host's message log (if the
host logged it), then the message (protocol::from\_host\_payload).
-}
decodeNumbered : Bytes -> Maybe ( Maybe Int, ToElm )
decodeNumbered =
    BD.decode (BD.map2 Tuple.pair (P.decodeMaybe P.decodeUnsigned) decoder)


decoder : BD.Decoder ToElm
decoder =
    P.decodeUnsigned
        |> BD.andThen
            (\index ->
                case index of
                    0 ->
                        BD.map Displays (P.decodeList Display.decoder)

                    1 ->
                        BD.map2 (\ms posix -> Frame ms (Time.millisToPosix (round posix))) P.decodeFloat64 P.decodeFloat64

                    2 ->
                        BD.map2 Mouse P.decodeInt P.decodeInt

                    3 ->
                        BD.map2 Button P.decodeInt P.decodeBool

                    4 ->
                        BD.map Wheel P.decodeInt

                    5 ->
                        BD.map3 Key P.decodeUnsigned P.decodeBool P.decodeBool

                    6 ->
                        BD.map3 (\gpu name cursor -> Renderer { gpu = gpu, name = name, hardwareCursor = cursor })
                            P.decodeBool
                            P.decodeString
                            P.decodeBool

                    7 ->
                        BD.map5 (\kernel cpu commit build restarts -> System { kernel = kernel, cpu = cpu, commit = commit, build = build, restarts = restarts })
                            P.decodeString
                            P.decodeString
                            P.decodeString
                            P.decodeString
                            (P.decodeList (BD.map2 (\at why -> { at = round at, why = why }) P.decodeFloat64 P.decodeString))

                    8 ->
                        BD.map3 (\initMs elmMs frameMs -> Boot { initMs = initMs, elmMs = elmMs, frameMs = frameMs })
                            P.decodeFloat64
                            P.decodeFloat64
                            P.decodeFloat64

                    9 ->
                        stats

                    10 ->
                        BD.map WifiDevice (P.decodeMaybe P.decodeString)

                    11 ->
                        BD.map WifiScan (P.decodeList network)

                    12 ->
                        BD.map4
                            (\state ssid ip error ->
                                BD.map
                                    (\ip2 ->
                                        WifiStatus
                                            { state = state
                                            , ssid = Network.Types.stringToSsid ssid
                                            , ip = ip2
                                            , error = error
                                            }
                                    )
                                    (maybeIpv4 ip)
                            )
                            wifiState
                            P.decodeString
                            P.decodeString
                            P.decodeString
                            |> BD.andThen identity

                    13 ->
                        BD.map Wired (P.decodeList wiredLink)

                    14 ->
                        BD.map2 (\geo weather -> NetConfig { geoUrl = geo, weatherUrl = weather })
                            P.decodeString
                            P.decodeString

                    15 ->
                        BD.map3 DataDisk
                            (P.decodeMaybe P.decodeString)
                            (P.decodeList P.decodeString)
                            (P.decodeList P.decodeString)

                    16 ->
                        BD.map3 httpResponse P.decodeString P.decodeUnsigned largeBody

                    17 ->
                        BD.map3 HttpError P.decodeString httpFailure P.decodeString

                    18 ->
                        BD.map2 Dir P.decodeString (P.decodeMaybe (P.decodeList P.decodeString))

                    19 ->
                        BD.map2 Files
                            P.decodeString
                            (P.decodeList (P.decodeTuple P.decodeString (P.decodeMaybe P.decodeString)))

                    20 ->
                        BD.map3 Bytes P.decodeString P.decodeUnsigned (P.decodeMaybe P.decodeString)

                    21 ->
                        BD.map2 Sha256 P.decodeString (P.decodeMaybe P.decodeString)

                    22 ->
                        BD.map Switching P.decodeString

                    23 ->
                        BD.map ReflashNeeded P.decodeString

                    24 ->
                        BD.map (\ms -> Tick (Time.millisToPosix (round ms))) P.decodeFloat64

                    25 ->
                        BD.map2 (\data damaged -> Snapshot { data = data, damaged = damaged })
                            (P.decodeMaybe P.decodeBytes)
                            P.decodeBool

                    26 ->
                        BD.map ReplayDone P.decodeUnsigned

                    27 ->
                        BD.map2 WebSocketOpened
                            P.decodeString
                            (P.decodeList (P.decodeTuple P.decodeString P.decodeString))

                    28 ->
                        BD.map2 WebSocketMessage P.decodeString P.decodeBytes

                    29 ->
                        BD.map2 WebSocketClosed P.decodeString P.decodeString

                    30 ->
                        BD.map DisplaysChanged (P.decodeList Display.decoder)

                    31 ->
                        BD.map Scroll P.decodeFloat64

                    32 ->
                        BD.map ScrollMomentum P.decodeFloat64

                    33 ->
                        BD.map TlsOpened P.decodeString

                    34 ->
                        BD.map2 TlsData P.decodeString P.decodeBytes

                    35 ->
                        BD.map2 TlsClosed P.decodeString P.decodeString

                    36 ->
                        buildMessage

                    37 ->
                        BD.map3 Gesture P.decodeFloat64 P.decodeFloat64 P.decodeFloat64

                    38 ->
                        BD.map Disks (P.decodeList disk)

                    39 ->
                        BD.map Install installStatus

                    40 ->
                        BD.map Lid P.decodeBool

                    41 ->
                        BD.map2 (\reports noDriver -> Sleeps { reports = reports, noDriver = noDriver })
                            (P.decodeList sleepReport)
                            (P.decodeList P.decodeString)

                    42 ->
                        BD.map2 AsyncJob P.decodeString P.decodeBytes

                    43 ->
                        BD.map2 asyncAnswer P.decodeString largeBody

                    44 ->
                        BD.map2 AsyncFailed P.decodeString P.decodeString

                    45 ->
                        BD.map2 AudioGraph P.decodeBytes (P.decodeList AudioMix.decodeSource)

                    46 ->
                        BD.map3 (\startMs frames sampleRate -> AudioNeed { startMs = startMs, frames = frames, sampleRate = sampleRate })
                            P.decodeFloat64
                            P.decodeUnsigned
                            P.decodeUnsigned

                    47 ->
                        BD.succeed AudioRestarted

                    48 ->
                        BD.map MidiDevices
                            (P.decodeList (BD.map2 (\id name -> { id = id, name = name }) P.decodeUnsigned P.decodeString))

                    49 ->
                        BD.map3 (\device time data -> Midi device (Time.millisToPosix (round time)) data)
                            P.decodeUnsigned
                            P.decodeFloat64
                            P.decodeBytes

                    50 ->
                        BD.map2 File P.decodeString (P.decodeMaybe P.decodeBytes)

                    51 ->
                        BD.map AsyncOutOfMemory P.decodeString

                    52 ->
                        BD.map Memory P.decodeBool

                    53 ->
                        BD.map3 (\low freeMiB notSaving -> Storage { low = low, freeMiB = freeMiB, notSaving = notSaving })
                            P.decodeBool
                            P.decodeUnsigned
                            (P.decodeMaybe P.decodeString)

                    _ ->
                        BD.fail
            )


disk : BD.Decoder Install.Types.Disk
disk =
    BD.map5
        (\name model bytes usb booted ->
            BD.map5
                (\busy installed layout table regions ->
                    { name = name
                    , model = model
                    , bytes = bytes
                    , usb = usb
                    , booted = booted
                    , busy = busy
                    , installed = installed
                    , layout = layout
                    , table = table
                    , regions = regions
                    }
                )
                P.decodeBool
                P.decodeBool
                P.decodeString
                diskTable
                (P.decodeList region)
        )
        P.decodeString
        P.decodeString
        P.decodeUnsigned
        P.decodeBool
        P.decodeBool
        |> BD.andThen identity


diskTable : BD.Decoder Install.Types.Table
diskTable =
    P.decodeUnsigned
        |> BD.andThen
            (\index ->
                case index of
                    0 ->
                        BD.succeed Install.Types.Gpt

                    1 ->
                        BD.succeed Install.Types.Mbr

                    2 ->
                        BD.succeed Install.Types.NoTable

                    _ ->
                        BD.fail
            )


region : BD.Decoder Install.Types.Region
region =
    BD.map3 (\start bytes partition -> { start = start, bytes = bytes, partition = partition })
        P.decodeUnsigned
        P.decodeUnsigned
        (P.decodeMaybe
            (BD.map3 (\number name contents -> { number = number, name = name, contents = contents })
                P.decodeUnsigned
                P.decodeString
                partitionContents
            )
        )


{-| In the order of host/protocol's `Contents`.
-}
partitionContents : BD.Decoder Install.Types.Contents
partitionContents =
    P.decodeUnsigned
        |> BD.andThen
            (\index ->
                case
                    List.drop index
                        [ Install.Types.EfiSystem
                        , Install.Types.Ntfs
                        , Install.Types.BitLocker
                        , Install.Types.Ext4
                        , Install.Types.Btrfs
                        , Install.Types.Fat
                        , Install.Types.Swap
                        , Install.Types.Luks
                        , Install.Types.MicrosoftReserved
                        , Install.Types.WindowsRecovery
                        , Install.Types.ElmOsData
                        , Install.Types.ElmOsTools
                        , Install.Types.Empty
                        , Install.Types.Other
                        ]
                of
                    contents :: _ ->
                        BD.succeed contents

                    [] ->
                        BD.fail
            )


installStatus : BD.Decoder Install.Types.Status
installStatus =
    P.decodeUnsigned
        |> BD.andThen
            (\index ->
                case index of
                    0 ->
                        BD.map2 (\step done -> Install.Types.Running { step = step, done = done }) P.decodeString P.decodeFloat64

                    1 ->
                        BD.map3 (\step message wrote -> Install.Types.Failed { step = step, message = message, wrote = wrote })
                            P.decodeString
                            P.decodeString
                            P.decodeBool

                    2 ->
                        BD.map (\grub -> Install.Types.Installed { grub = grub }) P.decodeString

                    _ ->
                        BD.fail
            )


buildMessage : BD.Decoder ToElm
buildMessage =
    P.decodeUnsigned
        |> BD.andThen
            (\index ->
                case index of
                    0 ->
                        BD.map (\step -> Build (Code.Types.BuildRunning step)) P.decodeString

                    1 ->
                        BD.map2 (\step output -> Build (Code.Types.BuildFailed step output)) P.decodeString P.decodeString

                    2 ->
                        BD.map (\build -> Build (Code.Types.Built build)) P.decodeString

                    3 ->
                        BD.map3 (\path text changes -> MigrationNeeded { path = path, text = text, changes = changes }) P.decodeString P.decodeString P.decodeString

                    4 ->
                        BD.map LocalTypes (P.decodeList (P.decodeTuple P.decodeString P.decodeString))

                    _ ->
                        BD.fail
            )


stats : BD.Decoder ToElm
stats =
    BD.map5
        (\cores cpu cpuElm cpuHost cpuGpu ->
            BD.map3
                (\memUsed memTotal frames ->
                    Stats
                        { cores = cores
                        , cpu = cpu
                        , cpuElm = cpuElm
                        , cpuHost = cpuHost
                        , cpuGpu = cpuGpu
                        , memUsed = memUsed
                        , memTotal = memTotal
                        , frames = frames
                        }
                )
                P.decodeInt
                P.decodeInt
                (P.decodeList frameTiming)
        )
        P.decodeInt
        P.decodeFloat64
        P.decodeFloat64
        P.decodeFloat64
        P.decodeFloat64
        |> BD.andThen identity


frameTiming : BD.Decoder { interval : Float, elm : Float, submit : Float, received : Float, queued : Float, gpu : Float, shown : Float }
frameTiming =
    BD.map5
        (\interval elm submit received queued ->
            BD.map2
                (\gpu shown ->
                    { interval = interval, elm = elm, submit = submit, received = received, queued = queued, gpu = gpu, shown = shown }
                )
                P.decodeFloat32
                P.decodeFloat32
        )
        P.decodeFloat32
        P.decodeFloat32
        P.decodeFloat32
        P.decodeFloat32
        P.decodeFloat32
        |> BD.andThen identity


network : BD.Decoder Network.WifiNetwork
network =
    BD.map3 Network.WifiNetwork (BD.map Network.Types.stringToSsid P.decodeString) P.decodeInt security


{-| protocol::Security's variants, in order.
-}
security : BD.Decoder Network.WifiSecurity
security =
    variants [ Network.Open, Network.Wpa, Network.Wpa3, Network.Enterprise, Network.Wep ]


wifiState : BD.Decoder Network.WifiState
wifiState =
    variants [ Network.Idle, Network.Connecting, Network.Dhcp, Network.Connected, Network.Failed ]


wiredLink : BD.Decoder Network.WiredLink
wiredLink =
    BD.map3
        (\name state ip -> BD.map (\ip2 -> { name = name, state = state, ip = ip2 }) (maybeIpv4 ip))
        P.decodeString
        (variants [ Network.WiredNoCable, Network.WiredDhcp, Network.WiredConnected, Network.WiredFailed ])
        P.decodeString
        |> BD.andThen identity


{-| The host sends "" while there is no address yet.
-}
maybeIpv4 : String -> BD.Decoder (Maybe Ipv4)
maybeIpv4 text =
    if text == "" then
        BD.succeed Nothing

    else
        case Ipv4.fromString text of
            Ok ip ->
                BD.succeed (Just ip)

            Err () ->
                BD.fail


{-| The body as it came, or the file the host wrote it to (a big one, before logging the
message: protocol's Body), which LargeData reads only when it is used; Nothing when
that file isn't there.
-}
largeBody : BD.Decoder (Maybe (LargeData Bytes))
largeBody =
    P.decodeUnsigned
        |> BD.andThen
            (\tag ->
                case tag of
                    0 ->
                        BD.map (\body -> Just (LargeData.set body)) P.decodeBytes

                    1 ->
                        BD.map (LargeData.stored { typeName = "Bytes.Bytes", current = True } (BD.decode Wire.decodeBytes)) P.decodeString

                    _ ->
                        BD.fail
            )


httpResponse : String -> Int -> Maybe (LargeData Bytes) -> ToElm
httpResponse id status body =
    case body of
        Just data ->
            HttpResponse id status data

        Nothing ->
            HttpError id Network "the response's body is gone from the disk"


asyncAnswer : String -> Maybe (LargeData Bytes) -> ToElm
asyncAnswer id answer =
    case answer of
        Just data ->
            AsyncAnswer id data

        Nothing ->
            AsyncFailed id "the worker's answer is gone from the disk"


httpFailure : BD.Decoder HttpFailure
httpFailure =
    variants [ BadUrl, Timeout, Network ]


{-| An enum whose variants have no fields: the nth of these for variant n.
-}
variants : List a -> BD.Decoder a
variants values =
    P.decodeUnsigned
        |> BD.andThen
            (\index ->
                case List.drop index values of
                    value :: _ ->
                        BD.succeed value

                    [] ->
                        BD.fail
            )
