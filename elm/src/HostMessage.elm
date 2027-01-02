module HostMessage exposing (HttpFailure(..), StorageState, ToElm(..), decode, decodeNumbered)

{-| What the host sends on `fromHost` (Effect.elm): Elm's copy of host/protocol's
`ToElm`, one variant for each of its variants, in the same order, and `decode`, which
reads postcard (Postcard.elm) as the host writes it. ProtocolTest checks it against
the host's bytes for every example in host/protocol/examples.json.

Persist.elm takes the data disk's messages and its own files; the rest go to the
program (Main.persistConfig.fromHost).

-}

import Audio
import AudioMix
import Bytes exposing (Bytes)
import Bytes.Decode
import Code.Types
import Display exposing (Display)
import Effect
import Install.Types
import LargeData exposing (LargeData)
import MicrophoneCleaner
import MidiViewer.Types
import Network
import Network.Ipv4
import Network.Types
import Postcard
import Syncthing.Protocol
import SystemInfo.Types
import Time
import Wire


type ToElm
    = -- First, to each program: the connected displays, the built-in one (if any) first.
      Displays (List Display)
      -- Draw a frame now: the host's monotonic clock, in milliseconds (for how long
      -- since the last frame), and the wall clock (it can jump when NTP sets the clock).
    | Frame Float Time.Posix
    | Mouse Int Int
      -- While the cursor is captured (Effect.CapturePointer): how far the mouse moved right and down, as it counts itself.
    | MouseMotion Int Int
    | Button Int Bool
      -- Wheel clicks, positive is up.
    | Wheel Int
      -- A key went down or up (evdev's code), and whether it's the keyboard's autorepeat.
    | Key Int Bool Bool
    | Renderer { gpu : Bool, name : String, hardwareCursor : Bool }
      -- `restarts`: when a program hung or crashed since boot (wall clock, milliseconds
      -- since 1970), and how, oldest first.
    | System
        { kernel : String
        , cpu : String
        , commit : String
        , build : String
        , restarts : List { at : Int, why : String }
        }
      -- Once, when the first frame is on screen: milliseconds since the kernel started.
    | Boot { initMs : Float, elmMs : Float, frameMs : Float }
      -- For the System info app, twice a second: the load, and each frame shown (or skipped)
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
        , elmMemory : Maybe SystemInfo.Types.Usage
        , dataDisk : Maybe SystemInfo.Types.Usage
        , frames :
            List
                { interval : Float
                , elm : Float
                , submit : Float
                , received : Float
                , queued : Float
                , gpu : Float
                , shown : Float
                }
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
    | DataDisk (Maybe String) (List String) (List Effect.SocketId)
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
      -- A newer build is deployed that this computer can't use, and why
      -- (Main.elm).
    | UpdateRefused { build : String, why : String }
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
    | WebSocketOpened Effect.SocketId (List ( String, String ))
      -- id, a message from the server (binary, or text as UTF-8)
    | WebSocketMessage Effect.SocketId Bytes
      -- id, why: it closed, or couldn't open. The id can be used again.
    | WebSocketClosed Effect.SocketId String
      -- id: the TLS connection is open (Effect.TlsOpen).
    | TlsOpened Effect.TlsId
      -- id, bytes from the server as they came: a chunk can end anywhere.
    | TlsData Effect.TlsId Bytes
      -- id, why: it closed, or couldn't open. The id can be used again.
    | TlsClosed Effect.TlsId String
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
      -- driver (the System info app).
    | Sleeps SystemInfo.Types.Sleeps
      -- To a worker process only (Persist.elm): id, the job to run (Effect.Async's).
    | AsyncJob String Bytes
      -- id, a worker's answer to Effect.Async (Async.elm reads it): kept in a file by
      -- the host when it is big, like an HTTP body.
    | AsyncAnswer String (LargeData Bytes)
      -- id, why no answer came: the worker crashed, or couldn't be started.
    | AsyncFailed String String
      -- To the audio process only (Persist.elm, AudioMix.elm): what should be playing,
      -- and sources it doesn't have yet (Effect.Audio's).
    | AudioGraph Bytes (List Audio.SourceData)
      -- To the audio process only: work out these samples.
    | AudioNeed { startMs : Float, frames : Int, sampleRate : Int }
      -- To the audio process only: the next 20 ms from the microphone, to take the echo out of
      -- (MicrophoneCleaner.elm).
    | MicrophoneHeard MicrophoneCleaner.Heard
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
      -- What Effect.MakeCertificate made.
    | Certificate { certificate : Bytes, key : Bytes }
      -- id, the peer's certificate: the connection is open (Effect.TlsOpenPeer).
    | TlsPeerOpened Effect.TlsId Bytes
      -- The port, the address it came from and what it says (Effect.UdpListen).
    | UdpPacket Int String Bytes
      -- The next 20 ms from the microphone (Effect.Microphone): one channel, 16-bit little-endian.
    | MicrophoneSound { sampleRate : Int, samples : Bytes }
      -- Why there is no more sound from it, until it is turned on again.
    | MicrophoneFailed String
      -- What the microphone is called: before its first sound, and when it becomes another.
    | MicrophoneUsed String
      -- id, what the peer of a connection opened with Effect.TlsOpenPeer sent. Only so many come before
      -- Effect.PeerMessagesDone says that they are dealt with.
    | PeerMessage Effect.TlsId Syncthing.Protocol.Received
      -- id, the file Effect.JoinParts put together, or why it couldn't.
    | PartsJoined String (Result String (LargeData Bytes))


{-| How the data disk is (host persist.rs): whether it is low on space (under a tenth
free), how many MiB are free, and why nothing is written to it until the next restart,
if it isn't.
-}
type alias StorageState =
    { low : Bool, freeMiB : Int, notSaving : Maybe String }


sleepReport : Bytes.Decode.Decoder SystemInfo.Types.SleepReport
sleepReport =
    Bytes.Decode.map5
        (\( at, asleepS ) ( kind, lowPowerS ) ( wokeBy, alarmS ) alarmError error ->
            { at = round at
            , asleepS = asleepS
            , kind = kind
            , lowPowerS = lowPowerS
            , wokeBy = wokeBy
            , alarmS = alarmS
            , alarmError = alarmError
            , error = error
            }
        )
        (Postcard.decodeTuple Postcard.decodeFloat64 Postcard.decodeFloat64)
        (Postcard.decodeTuple Postcard.decodeString (Postcard.decodeMaybe Postcard.decodeFloat64))
        (Postcard.decodeTuple Postcard.decodeString (Postcard.decodeMaybe Postcard.decodeFloat64))
        Postcard.decodeString
        Postcard.decodeString


type HttpFailure
    = BadUrl
    | Timeout
    | Network


{-| Nothing if the bytes aren't a message.
-}
decode : Bytes -> Maybe ToElm
decode =
    Bytes.Decode.decode decoder


{-| What comes on `fromHost`: the message's number in the host's message log (if the
host logged it), then the message (protocol::from\_host\_payload).
-}
decodeNumbered : Bytes -> Maybe ( Maybe Int, ToElm )
decodeNumbered =
    Bytes.Decode.decode (Bytes.Decode.map2 Tuple.pair (Postcard.decodeMaybe Postcard.decodeUnsigned) decoder)


decoder : Bytes.Decode.Decoder ToElm
decoder =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\index ->
                case index of
                    0 ->
                        Bytes.Decode.map Displays (Postcard.decodeList Display.decoder)

                    1 ->
                        Bytes.Decode.map2
                            (\ms posix -> Frame ms (Time.millisToPosix (round posix)))
                            Postcard.decodeFloat64
                            Postcard.decodeFloat64

                    2 ->
                        Bytes.Decode.map2 Mouse Postcard.decodeInt Postcard.decodeInt

                    3 ->
                        Bytes.Decode.map2 Button Postcard.decodeInt Postcard.decodeBool

                    4 ->
                        Bytes.Decode.map Wheel Postcard.decodeInt

                    5 ->
                        Bytes.Decode.map3 Key Postcard.decodeUnsigned Postcard.decodeBool Postcard.decodeBool

                    6 ->
                        Bytes.Decode.map3
                            (\gpu name cursor -> Renderer { gpu = gpu, name = name, hardwareCursor = cursor })
                            Postcard.decodeBool
                            Postcard.decodeString
                            Postcard.decodeBool

                    7 ->
                        Bytes.Decode.map5
                            (\kernel cpu commit build restarts ->
                                System
                                    { kernel = kernel, cpu = cpu, commit = commit, build = build, restarts = restarts }
                            )
                            Postcard.decodeString
                            Postcard.decodeString
                            Postcard.decodeString
                            Postcard.decodeString
                            (Postcard.decodeList
                                (Bytes.Decode.map2
                                    (\at why -> { at = round at, why = why })
                                    Postcard.decodeFloat64
                                    Postcard.decodeString
                                )
                            )

                    8 ->
                        Bytes.Decode.map3
                            (\initMs elmMs frameMs -> Boot { initMs = initMs, elmMs = elmMs, frameMs = frameMs })
                            Postcard.decodeFloat64
                            Postcard.decodeFloat64
                            Postcard.decodeFloat64

                    9 ->
                        stats

                    10 ->
                        Bytes.Decode.map WifiDevice (Postcard.decodeMaybe Postcard.decodeString)

                    11 ->
                        Bytes.Decode.map WifiScan (Postcard.decodeList network)

                    12 ->
                        Bytes.Decode.map4
                            (\state ssid ip error ->
                                Bytes.Decode.map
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
                            Postcard.decodeString
                            Postcard.decodeString
                            Postcard.decodeString
                            |> Bytes.Decode.andThen identity

                    13 ->
                        Bytes.Decode.map Wired (Postcard.decodeList wiredLink)

                    14 ->
                        Bytes.Decode.map2 (\geo weather -> NetConfig { geoUrl = geo, weatherUrl = weather })
                            Postcard.decodeString
                            Postcard.decodeString

                    15 ->
                        Bytes.Decode.map3 DataDisk
                            (Postcard.decodeMaybe Postcard.decodeString)
                            (Postcard.decodeList Postcard.decodeString)
                            (Postcard.decodeList (Bytes.Decode.map Effect.SocketId Postcard.decodeString))

                    16 ->
                        Bytes.Decode.map3 httpResponse Postcard.decodeString Postcard.decodeUnsigned largeBody

                    17 ->
                        Bytes.Decode.map3 HttpError Postcard.decodeString httpFailure Postcard.decodeString

                    18 ->
                        Bytes.Decode.map2
                            Dir
                            Postcard.decodeString
                            (Postcard.decodeMaybe (Postcard.decodeList Postcard.decodeString))

                    19 ->
                        Bytes.Decode.map2 Files
                            Postcard.decodeString
                            (Postcard.decodeList
                                (Postcard.decodeTuple
                                    Postcard.decodeString
                                    (Postcard.decodeMaybe Postcard.decodeString)
                                )
                            )

                    20 ->
                        Bytes.Decode.map3
                            Bytes
                            Postcard.decodeString
                            Postcard.decodeUnsigned
                            (Postcard.decodeMaybe Postcard.decodeString)

                    21 ->
                        Bytes.Decode.map2 Sha256 Postcard.decodeString (Postcard.decodeMaybe Postcard.decodeString)

                    22 ->
                        Bytes.Decode.map Switching Postcard.decodeString

                    23 ->
                        Bytes.Decode.map ReflashNeeded Postcard.decodeString

                    24 ->
                        Bytes.Decode.map (\ms -> Tick (Time.millisToPosix (round ms))) Postcard.decodeFloat64

                    25 ->
                        Bytes.Decode.map2 (\data damaged -> Snapshot { data = data, damaged = damaged })
                            (Postcard.decodeMaybe Postcard.decodeBytes)
                            Postcard.decodeBool

                    26 ->
                        Bytes.Decode.map ReplayDone Postcard.decodeUnsigned

                    27 ->
                        Bytes.Decode.map2 WebSocketOpened
                            (Bytes.Decode.map Effect.SocketId Postcard.decodeString)
                            (Postcard.decodeList (Postcard.decodeTuple Postcard.decodeString Postcard.decodeString))

                    28 ->
                        Bytes.Decode.map2
                            WebSocketMessage
                            (Bytes.Decode.map Effect.SocketId Postcard.decodeString)
                            Postcard.decodeBytes

                    29 ->
                        Bytes.Decode.map2
                            WebSocketClosed
                            (Bytes.Decode.map Effect.SocketId Postcard.decodeString)
                            Postcard.decodeString

                    30 ->
                        Bytes.Decode.map DisplaysChanged (Postcard.decodeList Display.decoder)

                    31 ->
                        Bytes.Decode.map Scroll Postcard.decodeFloat64

                    32 ->
                        Bytes.Decode.map ScrollMomentum Postcard.decodeFloat64

                    33 ->
                        Bytes.Decode.map TlsOpened (Bytes.Decode.map Effect.TlsId Postcard.decodeString)

                    34 ->
                        Bytes.Decode.map2
                            TlsData
                            (Bytes.Decode.map Effect.TlsId Postcard.decodeString)
                            Postcard.decodeBytes

                    35 ->
                        Bytes.Decode.map2
                            TlsClosed
                            (Bytes.Decode.map Effect.TlsId Postcard.decodeString)
                            Postcard.decodeString

                    36 ->
                        buildMessage

                    37 ->
                        Bytes.Decode.map3 Gesture Postcard.decodeFloat64 Postcard.decodeFloat64 Postcard.decodeFloat64

                    38 ->
                        Bytes.Decode.map Disks (Postcard.decodeList disk)

                    39 ->
                        Bytes.Decode.map Install installStatus

                    40 ->
                        Bytes.Decode.map Lid Postcard.decodeBool

                    41 ->
                        Bytes.Decode.map2 (\reports noDriver -> Sleeps { reports = reports, noDriver = noDriver })
                            (Postcard.decodeList sleepReport)
                            (Postcard.decodeList Postcard.decodeString)

                    42 ->
                        Bytes.Decode.map2 AsyncJob Postcard.decodeString Postcard.decodeBytes

                    43 ->
                        -- The files of the LargeData in it are for the host.
                        Bytes.Decode.map3 (\id answer _ -> asyncAnswer id answer)
                            Postcard.decodeString
                            largeBody
                            (Postcard.decodeList Postcard.decodeString)

                    44 ->
                        Bytes.Decode.map2 AsyncFailed Postcard.decodeString Postcard.decodeString

                    45 ->
                        Bytes.Decode.map2 AudioGraph Postcard.decodeBytes (Postcard.decodeList AudioMix.decodeSource)

                    46 ->
                        Bytes.Decode.map3
                            (\startMs frames sampleRate ->
                                AudioNeed { startMs = startMs, frames = frames, sampleRate = sampleRate }
                            )
                            Postcard.decodeFloat64
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned

                    47 ->
                        Bytes.Decode.succeed AudioRestarted

                    48 ->
                        Bytes.Decode.map MidiDevices
                            (Postcard.decodeList
                                (Bytes.Decode.map2
                                    (\id name -> { id = id, name = name })
                                    Postcard.decodeUnsigned
                                    Postcard.decodeString
                                )
                            )

                    49 ->
                        Bytes.Decode.map3 (\device time data -> Midi device (Time.millisToPosix (round time)) data)
                            Postcard.decodeUnsigned
                            Postcard.decodeFloat64
                            Postcard.decodeBytes

                    50 ->
                        Bytes.Decode.map2 File Postcard.decodeString (Postcard.decodeMaybe Postcard.decodeBytes)

                    51 ->
                        Bytes.Decode.map AsyncOutOfMemory Postcard.decodeString

                    52 ->
                        Bytes.Decode.map Memory Postcard.decodeBool

                    53 ->
                        Bytes.Decode.map3
                            (\low freeMiB notSaving -> Storage { low = low, freeMiB = freeMiB, notSaving = notSaving })
                            Postcard.decodeBool
                            Postcard.decodeUnsigned
                            (Postcard.decodeMaybe Postcard.decodeString)

                    54 ->
                        Bytes.Decode.map2 (\certificate key -> Certificate { certificate = certificate, key = key })
                            Postcard.decodeBytes
                            Postcard.decodeBytes

                    55 ->
                        Bytes.Decode.map2
                            TlsPeerOpened
                            (Bytes.Decode.map Effect.TlsId Postcard.decodeString)
                            Postcard.decodeBytes

                    56 ->
                        Bytes.Decode.map3 UdpPacket Postcard.decodeUnsigned Postcard.decodeString Postcard.decodeBytes

                    57 ->
                        Bytes.Decode.map2
                            (\sampleRate samples -> MicrophoneSound { sampleRate = sampleRate, samples = samples })
                            Postcard.decodeUnsigned
                            Postcard.decodeBytes

                    58 ->
                        Bytes.Decode.map MicrophoneFailed Postcard.decodeString

                    59 ->
                        Bytes.Decode.map MicrophoneUsed Postcard.decodeString

                    60 ->
                        Bytes.Decode.map4
                            (\sampleRate startMs samples played ->
                                MicrophoneHeard
                                    { sampleRate = sampleRate, startMs = startMs, samples = samples, played = played }
                            )
                            Postcard.decodeUnsigned
                            Postcard.decodeFloat64
                            Postcard.decodeBytes
                            (Postcard.decodeList
                                (Bytes.Decode.map3
                                    (\sampleRate startMs samples ->
                                        { sampleRate = sampleRate, startMs = startMs, samples = samples }
                                    )
                                    Postcard.decodeUnsigned
                                    Postcard.decodeFloat64
                                    Postcard.decodeBytes
                                )
                            )

                    61 ->
                        Bytes.Decode.map2 PeerMessage (Bytes.Decode.map Effect.TlsId Postcard.decodeString) peerMessage

                    62 ->
                        Bytes.Decode.map2 PartsJoined Postcard.decodeString joined

                    63 ->
                        Bytes.Decode.map2 MouseMotion Postcard.decodeInt Postcard.decodeInt

                    64 ->
                        Bytes.Decode.map2 (\build why -> UpdateRefused { build = build, why = why })
                            Postcard.decodeString
                            Postcard.decodeString

                    _ ->
                        Bytes.Decode.fail
            )


peerMessage : Bytes.Decode.Decoder Syncthing.Protocol.Received
peerMessage =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\index ->
                case index of
                    0 ->
                        Bytes.Decode.map Syncthing.Protocol.Greeting Postcard.decodeBytes

                    1 ->
                        Bytes.Decode.map2
                            (\kind body ->
                                Syncthing.Protocol.Body kind (Maybe.withDefault (LargeData.set Effect.noBody) body)
                            )
                            Postcard.decodeUnsigned
                            largeBody

                    2 ->
                        Bytes.Decode.map4
                            (\request error part size ->
                                Syncthing.Protocol.Part
                                    { request = Syncthing.Protocol.RequestId request
                                    , error = error
                                    , part = part
                                    , size = size
                                    }
                            )
                            Postcard.decodeUnsigned
                            Postcard.decodeUnsigned
                            Postcard.decodeString
                            Postcard.decodeUnsigned

                    _ ->
                        Bytes.Decode.fail
            )


joined : Bytes.Decode.Decoder (Result String (LargeData Bytes))
joined =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\index ->
                case index of
                    0 ->
                        Bytes.Decode.map (Result.fromMaybe "it is gone from the disk") largeBody

                    1 ->
                        Bytes.Decode.map Err Postcard.decodeString

                    _ ->
                        Bytes.Decode.fail
            )


disk : Bytes.Decode.Decoder Install.Types.Disk
disk =
    Bytes.Decode.map5
        (\name model bytes usb booted ->
            Bytes.Decode.map5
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
                Postcard.decodeBool
                Postcard.decodeBool
                Postcard.decodeString
                diskTable
                (Postcard.decodeList region)
        )
        Postcard.decodeString
        Postcard.decodeString
        Postcard.decodeUnsigned
        Postcard.decodeBool
        Postcard.decodeBool
        |> Bytes.Decode.andThen identity


diskTable : Bytes.Decode.Decoder Install.Types.Table
diskTable =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\index ->
                case index of
                    0 ->
                        Bytes.Decode.succeed Install.Types.Gpt

                    1 ->
                        Bytes.Decode.succeed Install.Types.Mbr

                    2 ->
                        Bytes.Decode.succeed Install.Types.NoTable

                    _ ->
                        Bytes.Decode.fail
            )


region : Bytes.Decode.Decoder Install.Types.Region
region =
    Bytes.Decode.map3 (\start bytes partition -> { start = start, bytes = bytes, partition = partition })
        Postcard.decodeUnsigned
        Postcard.decodeUnsigned
        (Postcard.decodeMaybe
            (Bytes.Decode.map3 (\number name contents -> { number = number, name = name, contents = contents })
                Postcard.decodeUnsigned
                Postcard.decodeString
                partitionContents
            )
        )


{-| In the order of host/protocol's `Contents`.
-}
partitionContents : Bytes.Decode.Decoder Install.Types.Contents
partitionContents =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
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
                        Bytes.Decode.succeed contents

                    [] ->
                        Bytes.Decode.fail
            )


installStatus : Bytes.Decode.Decoder Install.Types.Status
installStatus =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\index ->
                case index of
                    0 ->
                        Bytes.Decode.map2
                            (\step done -> Install.Types.Running { step = step, done = done })
                            Postcard.decodeString
                            Postcard.decodeFloat64

                    1 ->
                        Bytes.Decode.map3
                            (\step message wrote ->
                                Install.Types.Failed { step = step, message = message, wrote = wrote }
                            )
                            Postcard.decodeString
                            Postcard.decodeString
                            Postcard.decodeBool

                    2 ->
                        Bytes.Decode.map (\grub -> Install.Types.Installed { grub = grub }) Postcard.decodeString

                    _ ->
                        Bytes.Decode.fail
            )


buildMessage : Bytes.Decode.Decoder ToElm
buildMessage =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\index ->
                case index of
                    0 ->
                        Bytes.Decode.map (\step -> Build (Code.Types.BuildRunning step)) Postcard.decodeString

                    1 ->
                        Bytes.Decode.map2
                            (\step output -> Build (Code.Types.BuildFailed step output))
                            Postcard.decodeString
                            Postcard.decodeString

                    2 ->
                        Bytes.Decode.map (\build -> Build (Code.Types.Built build)) Postcard.decodeString

                    3 ->
                        Bytes.Decode.map3
                            (\path text changes -> MigrationNeeded { path = path, text = text, changes = changes })
                            Postcard.decodeString
                            Postcard.decodeString
                            Postcard.decodeString

                    4 ->
                        Bytes.Decode.map
                            LocalTypes
                            (Postcard.decodeList (Postcard.decodeTuple Postcard.decodeString Postcard.decodeString))

                    _ ->
                        Bytes.Decode.fail
            )


stats : Bytes.Decode.Decoder ToElm
stats =
    Bytes.Decode.map5
        (\cores cpu cpuElm cpuHost cpuGpu ->
            Bytes.Decode.map5
                (\memUsed memTotal elmMemory dataDisk frames ->
                    Stats
                        { cores = cores
                        , cpu = cpu
                        , cpuElm = cpuElm
                        , cpuHost = cpuHost
                        , cpuGpu = cpuGpu
                        , memUsed = memUsed
                        , memTotal = memTotal
                        , elmMemory = elmMemory
                        , dataDisk = dataDisk
                        , frames = frames
                        }
                )
                Postcard.decodeInt
                Postcard.decodeInt
                (Postcard.decodeMaybe usage)
                (Postcard.decodeMaybe usage)
                (Postcard.decodeList frameTiming)
        )
        Postcard.decodeInt
        Postcard.decodeFloat64
        Postcard.decodeFloat64
        Postcard.decodeFloat64
        Postcard.decodeFloat64
        |> Bytes.Decode.andThen identity


usage : Bytes.Decode.Decoder SystemInfo.Types.Usage
usage =
    Bytes.Decode.map2 (\used total -> { used = used, total = total }) Postcard.decodeUnsigned Postcard.decodeUnsigned


frameTiming :
    Bytes.Decode.Decoder
        { interval : Float
        , elm : Float
        , submit : Float
        , received : Float
        , queued : Float
        , gpu : Float
        , shown : Float
        }
frameTiming =
    Bytes.Decode.map5
        (\interval elm submit received queued ->
            Bytes.Decode.map2
                (\gpu shown ->
                    { interval = interval
                    , elm = elm
                    , submit = submit
                    , received = received
                    , queued = queued
                    , gpu = gpu
                    , shown = shown
                    }
                )
                Postcard.decodeFloat32
                Postcard.decodeFloat32
        )
        Postcard.decodeFloat32
        Postcard.decodeFloat32
        Postcard.decodeFloat32
        Postcard.decodeFloat32
        Postcard.decodeFloat32
        |> Bytes.Decode.andThen identity


network : Bytes.Decode.Decoder Network.WifiNetwork
network =
    Bytes.Decode.map3
        Network.WifiNetwork
        (Bytes.Decode.map Network.Types.stringToSsid Postcard.decodeString)
        Postcard.decodeInt
        security


{-| protocol::Security's variants, in order.
-}
security : Bytes.Decode.Decoder Network.WifiSecurity
security =
    variants [ Network.Open, Network.Wpa, Network.Wpa3, Network.Enterprise, Network.Wep ]


wifiState : Bytes.Decode.Decoder Network.WifiState
wifiState =
    variants [ Network.Idle, Network.Connecting, Network.Dhcp, Network.Connected, Network.Failed ]


wiredLink : Bytes.Decode.Decoder Network.WiredLink
wiredLink =
    Bytes.Decode.map3
        (\name state ip -> Bytes.Decode.map (\ip2 -> { name = name, state = state, ip = ip2 }) (maybeIpv4 ip))
        Postcard.decodeString
        (variants [ Network.WiredNoCable, Network.WiredDhcp, Network.WiredConnected, Network.WiredFailed ])
        Postcard.decodeString
        |> Bytes.Decode.andThen identity


{-| The host sends "" while there is no address yet.
-}
maybeIpv4 : String -> Bytes.Decode.Decoder (Maybe Network.Ipv4.Ipv4)
maybeIpv4 text =
    if text == "" then
        Bytes.Decode.succeed Nothing

    else
        case Network.Ipv4.fromString text of
            Ok ip ->
                Bytes.Decode.succeed (Just ip)

            Err () ->
                Bytes.Decode.fail


{-| The body as it came, or the file the host wrote it to (a big one, before logging the
message: protocol's Body), which LargeData reads only when it is used; Nothing when
that file isn't there.
-}
largeBody : Bytes.Decode.Decoder (Maybe (LargeData Bytes))
largeBody =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\tag ->
                case tag of
                    0 ->
                        Bytes.Decode.map (\body -> Just (LargeData.set body)) Postcard.decodeBytes

                    1 ->
                        Bytes.Decode.map Wire.storedBytes Postcard.decodeString

                    _ ->
                        Bytes.Decode.fail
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


httpFailure : Bytes.Decode.Decoder HttpFailure
httpFailure =
    variants [ BadUrl, Timeout, Network ]


{-| An enum whose variants have no fields: the nth of these for variant n.
-}
variants : List a -> Bytes.Decode.Decoder a
variants values =
    Postcard.decodeUnsigned
        |> Bytes.Decode.andThen
            (\index ->
                case List.drop index values of
                    value :: _ ->
                        Bytes.Decode.succeed value

                    [] ->
                        Bytes.Decode.fail
            )
