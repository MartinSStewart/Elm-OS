port module Effect exposing
    ( Effect(..)
    , HttpError(..)
    , HttpRequest
    , HttpResponse
    , PowerAction(..)
    , ShownVideo
    , SocketId(..)
    , TlsId(..)
    , badBody
    , bodyToString
    , encode
    , fromHost
    , httpErrorToString
    , message
    , noBody
    , toCmd
    )

{-| Everything the Elm program asks the host (host/init, in Rust) to do.

`update` returns a list of these instead of `Cmd`s, so what it does is plain data
that tests can compare, and the host is free to carry it out however it likes (HTTP,
for example, uses Rust's rustls rather than eco's libcurl and OpenSSL). They all go
out on one port, `toHost`, as `Bytes`: each `update`'s Effects in one message
(`message`), which host/init/src/effects.rs reads.

The host answers and reports on one port too, `fromHost`, also as `Bytes`: input
events, frames, wifi, HTTP responses (HostMessage.elm reads them).

Both are postcard, a compact binary format (Postcard.elm). The host's side is in
host/protocol, as Rust types: the order of their variants and fields is the format,
so `encode` follows protocol::Effect's. host/protocol/examples.json has an example of
every message, and elm/tests/ProtocolTest.elm checks these encoders and HostMessage's
decoder give the same bytes as the host's, so the two sides can't drift apart.

-}

import Audio
import AudioMix
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Cursor
import Duration exposing (Duration)
import Install.Types
import LargeData exposing (LargeData)
import Network.Types
import Network.Wpa2Password
import Pieces
import Postcard
import Sprite
import Time
import Units
import VideoFile
import Wire
import WireCodecs
import Workers


port toHost : Bytes -> Cmd msg


port fromHost : (Bytes -> msg) -> Sub msg


type Effect
    = -- What each display shows (by Display.id), in its own pixels.
      Render (() -> List { display : Int, triangles : List (Sprite.Triangle Units.DevicePixels) })
      -- The mouse cursor: its picture for the UI scale (Cursor.image, where it is in the
      -- atlas), fill colour and the UI scale. The host draws the cursor on the display's
      -- cursor plane and moves it as the mouse moves, without waiting for a frame. The
      -- scale sets how fast the mouse moves it, so moving the mouse the same distance crosses the same amount of UI
      -- at 1x and 2x. Sent with every frame; the host redraws the cursor only when it
      -- changes.
    | SetCursor { image : Cursor.Image, color : Color, scale : Units.UiScale }
    | WifiScan
    | WifiConnect { ssid : Network.Types.Ssid, password : Maybe Network.Wpa2Password.Wpa2Password }
    | WifiDisconnect
    | Power PowerAction
      -- Answered on `fromHost` with an httpResponse or httpError carrying the same id.
    | Http HttpRequest
      -- Reading files and devices (host/init/src/files.rs), answered on `fromHost`:
      -- the directory's entries, the files' text, bytes in hex, a file's SHA-256 (of
      -- its first `length` bytes, if given). BootInfo.elm decodes the answers.
    | ListDir String
    | ReadFiles { id : String, paths : List String }
    | ReadBytes { path : String, offset : Int, length : Int }
    | Sha256 { path : String, length : Maybe Int }
      -- Writing a kernel setting in /sys (anything else is refused). No answer: read
      -- the file again to see whether it took.
    | WriteSys { path : String, text : String }
      -- Saving files on the data disk (Persist.elm, host/init/src/persist.rs). Only
      -- under the directory the host said it mounted it at. No answer.
      -- AppendFile adds the text to the end of the file (creating it); the host
      -- makes it durable within a second, and before powering off or restarting.
      -- WriteFile replaces the file at once, atomically: after a power cut it has
      -- either its old text or the new.
    | AppendFile { path : String, text : String }
    | WriteFile { path : String, data : Bytes }
      -- A line for the host's log (the serial console), such as why a message from the
      -- host couldn't be read.
    | Log String
      -- The answer to the host's "switching" (it is about to replace this program
      -- with a newer build, host/init/src/elm.rs): the snapshot is written. Persist
      -- writes one before it.
    | SwitchReady
      -- The Model on the data disk (Persist.elm, host/init/src/persist.rs). The host
      -- logs every message it sends; ReadSnapshot is answered with the snapshot file's
      -- bytes, WriteSnapshot replaces it (sent in pieces: Pieces.elm; `large` is the names
      -- of the files it needs, as Wire.afterSnapshot gives them) and
      -- drops the logged messages up to that number, and ReplayLog has the host send
      -- the logged messages after that number again, then ReplayDone.
    | ReadSnapshot
    | WriteSnapshot { pieces : List Pieces.Piece, seq : Int, large : Bytes }
    | ReplayLog { after : Int }
      -- WebSockets (host/init/src/websocket.rs), ws:// or wss://, with extra request
      -- headers (a cookie, say). Answered on `fromHost` with webSocketOpened, a
      -- webSocketMessage for each message, and last webSocketClosed, with the same id.
      -- A socket belongs to the host, so it stays open from one program to the next.
    | WebSocketOpen { id : SocketId, url : String, headers : List ( String, String ) }
    | WebSocketSend { id : SocketId, data : Bytes }
    | WebSocketClose SocketId
      -- A TLS connection to a host and port (host/init/src/tls_socket.rs), for protocols
      -- that aren't HTTP (IMAP, for the email app). Answered on `fromHost` with
      -- tlsOpened, a tlsData for each chunk the server sends, and last tlsClosed, with
      -- the same id. The host only moves bytes.
    | TlsOpen { id : TlsId, host : String, portNumber : Int }
    | TlsSend { id : TlsId, data : Bytes }
    | TlsClose TlsId
      -- Pixels into the texture atlas that triangles sample (Atlas.elm), `width` to a row, as many
      -- rows as `pixels` holds, with the top left one at left, top. Each is 4 bytes: red, green,
      -- blue, alpha, not premultiplied. What falls outside the atlas is dropped. It is empty
      -- when the computer starts; the host keeps what it is sent.
    | WriteTexture { left : Int, top : Int, width : Int, pixels : Bytes }
      -- Builds Elm OS again from these modules (each its path under elm/src and its
      -- text) and switches to the new build (host/init/src/build.rs), which carries
      -- the Model over. `running` is the running build's (SourceCode.sourceCode): when
      -- the Model's types aren't its, the build needs a migration from them among
      -- `modules` (Evergreen/Migrate/Local.elm), and stops with migrationNeeded
      -- without one. Answered on `fromHost` with build messages as it goes, then switching.
    | Build { modules : List ( String, String ), running : List ( String, String ) }
      -- Lists the computer's disks (host/init/src/install.rs). Answered with disks.
    | ListDisks
      -- Installs Elm OS on a disk, in the target (Install.elm). `layout` is the disk's
      -- as listed: the host refuses if the disk changed since. Answered with install
      -- messages as it goes.
    | Install { disk : String, layout : String, target : Install.Types.Target, keepData : Bool }
      -- Replaces the Elm OS installed on a disk with this one, keeping its data.
    | UpdateInstall { disk : String, layout : String }
      -- Leaves a build made by the Code app for the newest deployed one, which the host
      -- otherwise stays away from. A failure comes back as a build message.
    | FollowDeployed
      -- Lights the keyboards' Caps Lock lights, or puts them out (host/init/src/input.rs).
      -- Whether Caps Lock is on is kept here, in the Model. No answer.
    | KeyboardLights { capsLock : Bool }
      -- Runs a job in a worker process (host/init/src/workers.rs): this same build,
      -- started again, so a slow function doesn't hold up frames (Async.elm). Sent in
      -- Wire3 (WireCodecs.encodeJob). Answered on `fromHost` with asyncAnswer or
      -- asyncFailed carrying the same id. Main keeps the jobs waiting for an answer in
      -- its Model, and Persist starts them again after a restart.
    | Async { id : String, job : Workers.Job }
      -- From a worker only (Persist.elm): the answer to its job, a Workers.Answer.
      -- `large`: the files the LargeData in it is in, as in WriteSnapshot.
    | AsyncDone { id : String, answer : Bytes, large : Bytes }
      -- What should be playing (AudioMix.encodeGraph), with the sources the audio
      -- process doesn't have yet. Persist.elm sends it when it changes; the host passes
      -- it on to the audio process (host/init/src/audio.rs).
    | Audio { graph : Bytes, sources : List Audio.SourceData }
      -- From the audio process only: the samples the host asked for (HostMessage.AudioNeed),
      -- 16-bit, left and right, and whether anything plays after them (else the host
      -- stops the sound card until the next Audio).
    | AudioSamples { startMs : Float, samples : Bytes, more : Bool }
      -- From the audio process only: HostMessage.MicrophoneHeard's sound without the echo, at
      -- 48 kHz. The host sends it to the program as HostMessage.MicrophoneSound.
    | MicrophoneCleaned Bytes
      -- Mount the USB sticks plugged in, read-only, under /media; answered with the
      -- Dir of /media.
    | MountRemovable
      -- A whole file (at most 16 MiB), answered with HostMessage.File.
    | ReadFile String
      -- A new key and a certificate signed with it, for TlsOpenPeer. Answered with
      -- HostMessage.Certificate.
    | MakeCertificate String
      -- Like TlsOpen, to a peer known by its certificate (host/init/src/tls_socket.rs),
      -- which HostMessage.TlsPeerOpened brings: check it before sending anything. What it sends
      -- comes as HostMessage.PeerMessage.
    | TlsOpenPeer { id : TlsId, host : String, portNumber : Int, certificate : Bytes, key : Bytes, protocol : String }
      -- The UDP packets to this port, broadcasts too, come as HostMessage.UdpPacket until
      -- the computer restarts. Asking again changes nothing.
    | UdpListen Int
      -- The videos that the triangles of the Render after this show (Sprite.asVideo's number is a place in this list),
      -- each at a moment of it. Sent before each frame that has any, and once without any after the last; a video that
      -- isn't in it any more is closed. VideoStream.elm sends both of these.
    | ShowVideos (List ShownVideo)
      -- The next pictures of a video, in the order they are decoded in, some time before they are shown. With
      -- `restart`, they aren't the ones after those sent before, but start with one that can be decoded on its own.
    | VideoData { video : Int, restart : Bool, pictures : List VideoFile.Picture }
      -- Records from the microphone, as HostMessage.MicrophoneSound, or stops.
    | Microphone Bool
      -- Has a laptop's sound go through the older of the kernel's two drivers (True), which plays but has no built-in
      -- microphones. Nothing on other computers.
    | SoundDriver { older : Bool }
      -- How many of a connection's HostMessage.PeerMessages are dealt with: while too many aren't, the host
      -- reads no more from the other computer. Saying it again changes nothing.
    | PeerMessagesDone { id : TlsId, count : Int }
      -- Puts parts of a file that came in PeerMessages together, in this order, and checks their SHA-256s.
      -- Answered with HostMessage.PartsJoined.
    | JoinParts { id : String, parts : List { name : String, sha256 : Bytes } }
      -- Hides the mouse cursor and keeps it where it is, or lets it go. Meanwhile the mouse's movement comes as
      -- HostMessage.MouseMotion, and its buttons as always. A new program starts with the cursor let go.
    | CapturePointer Bool
      -- Puts the displays (by Display.id) at these positions in the space the mouse moves through, which decides where
      -- it goes from one to another. Answered with HostMessage.DisplaysChanged if that moved any.
    | ArrangeDisplays (List { display : Int, position : Coord Units.DevicePixels })


{-| A video on the screen: `VideoData`'s number for it, the moment it shows, and which numbers its colours are
(VideoFile.colors).
-}
type alias ShownVideo =
    { video : Int, time : Duration, bt709 : Bool, fullRange : Bool }


{-| Which WebSocket: the same text in what Elm asks and what the host answers.
-}
type SocketId
    = SocketId String


{-| Which TLS connection (TlsOpen, TlsOpenPeer).
-}
type TlsId
    = TlsId String


socketIdText : SocketId -> String
socketIdText (SocketId id) =
    id


tlsIdText : TlsId -> String
tlsIdText (TlsId id) =
    id


type PowerAction
    = PowerOff
    | Restart
      -- Suspend to RAM until the lid opens (or the power button wakes it), or until
      -- wakeAt. With the lid still closed, the host stays awake for some seconds then and
      -- sends HostMessage.Lid True again (host/init/src/sleep.rs).
    | Sleep { wakeAt : Maybe Time.Posix }


type alias HttpRequest =
    { id : String
    , method : String
    , url : String
    , headers : List ( String, String )
    , body : Bytes
    , timeoutMs : Maybe Duration
    , -- The longest answer to take, for a download of more than 16 MiB (a longer one is an error); 16 MiB
      -- when it isn't said.
      maxBytes : Maybe Int
    }


{-| An answer from a server: any status, 404 included. The body as it came, so not
necessarily text, and as LargeData since it can be big (a download).
-}
type alias HttpResponse =
    { status : Int
    , body : LargeData Bytes
    }


{-| A request with no body (a GET, say).
-}
noBody : Bytes
noBody =
    Bytes.Encode.encode (Bytes.Encode.sequence [])


{-| A body read as UTF-8 text. Bodies are bytes, as they came from the server, so they
can be images or anything else; text is the usual case.
-}
bodyToString : LargeData Bytes -> Maybe String
bodyToString body =
    let
        bytes =
            LargeData.get body
    in
    Bytes.Decode.decode (Bytes.Decode.string (Bytes.width bytes)) bytes


{-| A response that isn't what was asked for (its status isn't 2xx, or its body can't
be read): BadBody, with the body as text, or empty if it isn't text.
-}
badBody : HttpResponse -> HttpError
badBody response =
    BadBody { status = response.status, body = bodyToString response.body |> Maybe.withDefault "" }


{-| What went wrong with a request, when no response came back. Any status code,
404 included, comes back as a response.
-}
type HttpError
    = BadUrl String
    | Timeout
    | NetworkError String
      -- A restart or a power cut came before the answer (Persist.elm). Whether the
      -- server got the request is unknown, as with a Timeout.
    | Interrupted
      -- The body as text (badBody), for showing. A String, not Bytes, since this is
      -- kept in the Model.
    | BadBody { status : Int, body : String }
    | FailedToDecodeBody String


httpErrorToString : HttpError -> String
httpErrorToString error =
    case error of
        BadUrl url ->
            "Bad URL " ++ url

        Timeout ->
            "The server took too long"

        NetworkError why ->
            if String.contains "larger than request limit" why then
                "The file is too big to download"

            else
                "Couldn't reach the server"

        Interrupted ->
            "A restart came before the answer"

        BadBody { status } ->
            if status >= 200 && status < 300 then
                "Didn't understand the server's answer"

            else
                "The server answered " ++ String.fromInt status

        FailedToDecodeBody string ->
            string


toCmd : List Effect -> Cmd msg
toCmd effects =
    if List.isEmpty effects then
        Cmd.none

    else
        toHost (message effects)


{-| What `toCmd` sends on `toHost`: the Effects in order (protocol::read\_effects).
-}
message : List Effect -> Bytes
message effects =
    Bytes.Encode.encode (Postcard.list encode effects)


{-| 60 bytes per triangle, as host/protocol's `read_render` reads them (`Sprite.encoder`).
-}
renderBytes : List (Sprite.Triangle Units.DevicePixels) -> Bytes
renderBytes triangles =
    let
        -- A local list, so eco fuses the encoder into one loop over it.
        inAtlas =
            List.map (Sprite.inAtlas 1) triangles
    in
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Sprite.encoder inAtlas))


{-| One Effect, as protocol::Effect: its variant's number there, then its fields.
-}
encode : Effect -> Bytes.Encode.Encoder
encode effect =
    case effect of
        Render scenes ->
            Postcard.variant 0
                [ Postcard.list
                    (\{ display, triangles } ->
                        Bytes.Encode.sequence [ Postcard.unsigned display, Postcard.bytes (renderBytes triangles) ]
                    )
                    (scenes ())
                ]

        SetCursor { image, color, scale } ->
            Postcard.variant 1
                (Postcard.unsigned (Color.toInt color)
                    :: Postcard.unsigned (Units.scaleInt scale)
                    :: Cursor.encode image
                )

        WifiScan ->
            Postcard.variant 2 []

        WifiConnect { ssid, password } ->
            Postcard.variant
                3
                [ Postcard.string (Network.Types.ssidToString ssid)
                , Postcard.string
                    (case password of
                        Just password2 ->
                            Network.Wpa2Password.toString password2

                        Nothing ->
                            ""
                    )
                ]

        WifiDisconnect ->
            Postcard.variant 4 []

        Power action ->
            Postcard.variant 5
                [ case action of
                    PowerOff ->
                        Postcard.variant 0 []

                    Restart ->
                        Postcard.variant 1 []

                    Sleep { wakeAt } ->
                        Postcard.variant 2
                            [ Postcard.maybe (\time -> Postcard.float64 (toFloat (Time.posixToMillis time))) wakeAt ]
                ]

        Http request ->
            Postcard.variant 6
                [ Postcard.string request.id
                , Postcard.string request.method
                , Postcard.string request.url
                , Postcard.list
                    (\( name, value ) -> Bytes.Encode.sequence [ Postcard.string name, Postcard.string value ])
                    request.headers
                , Postcard.bytes request.body
                , Postcard.maybe (\a -> Duration.inMilliseconds a |> Postcard.float64) request.timeoutMs
                , Postcard.maybe Postcard.unsigned request.maxBytes
                ]

        ListDir path ->
            Postcard.variant 7 [ Postcard.string path ]

        ReadFiles { id, paths } ->
            Postcard.variant 8 [ Postcard.string id, Postcard.list Postcard.string paths ]

        ReadBytes { path, offset, length } ->
            Postcard.variant 9 [ Postcard.string path, Postcard.unsigned offset, Postcard.unsigned length ]

        Sha256 { path, length } ->
            Postcard.variant 10 [ Postcard.string path, Postcard.maybe Postcard.unsigned length ]

        WriteSys { path, text } ->
            Postcard.variant 11 [ Postcard.string path, Postcard.string text ]

        AppendFile { path, text } ->
            Postcard.variant 12 [ Postcard.string path, Postcard.string text ]

        WriteFile { path, data } ->
            Postcard.variant 13 [ Postcard.string path, Postcard.bytes data ]

        Log text ->
            Postcard.variant 14 [ Postcard.string text ]

        SwitchReady ->
            Postcard.variant 15 []

        ReadSnapshot ->
            Postcard.variant 16 []

        WriteSnapshot { pieces, seq, large } ->
            Postcard.variant 17 [ Postcard.list encodePiece pieces, Postcard.unsigned seq, largeFiles large ]

        ReplayLog { after } ->
            Postcard.variant 18 [ Postcard.unsigned after ]

        WebSocketOpen { id, url, headers } ->
            Postcard.variant 19
                [ Postcard.string (socketIdText id)
                , Postcard.string url
                , Postcard.list
                    (\( name, value ) -> Bytes.Encode.sequence [ Postcard.string name, Postcard.string value ])
                    headers
                ]

        WebSocketSend { id, data } ->
            Postcard.variant 20 [ Postcard.string (socketIdText id), Postcard.bytes data ]

        WebSocketClose id ->
            Postcard.variant 21 [ Postcard.string (socketIdText id) ]

        TlsOpen { id, host, portNumber } ->
            Postcard.variant 22 [ Postcard.string (tlsIdText id), Postcard.string host, Postcard.unsigned portNumber ]

        TlsSend { id, data } ->
            Postcard.variant 23 [ Postcard.string (tlsIdText id), Postcard.bytes data ]

        TlsClose id ->
            Postcard.variant 24 [ Postcard.string (tlsIdText id) ]

        WriteTexture { left, top, width, pixels } ->
            Postcard.variant
                25
                [ Postcard.unsigned left, Postcard.unsigned top, Postcard.unsigned width, Postcard.bytes pixels ]

        Build { modules, running } ->
            let
                files =
                    Postcard.list
                        (\( path, text ) -> Bytes.Encode.sequence [ Postcard.string path, Postcard.string text ])
            in
            Postcard.variant 26 [ files modules, files running ]

        ListDisks ->
            Postcard.variant 27 []

        Install { disk, layout, target, keepData } ->
            Postcard.variant 28
                [ Postcard.string disk
                , Postcard.string layout
                , case target of
                    Install.Types.FreeSpace start ->
                        Postcard.variant 0 [ Postcard.unsigned start ]

                    Install.Types.InPartition number ->
                        Postcard.variant 1 [ Postcard.unsigned number ]

                    Install.Types.WholeDisk ->
                        Postcard.variant 2 []
                , Bytes.Encode.unsignedInt8
                    (if keepData then
                        1

                     else
                        0
                    )
                ]

        UpdateInstall { disk, layout } ->
            Postcard.variant 29 [ Postcard.string disk, Postcard.string layout ]

        FollowDeployed ->
            Postcard.variant 30 []

        KeyboardLights { capsLock } ->
            Postcard.variant 31
                [ Bytes.Encode.unsignedInt8
                    (if capsLock then
                        1

                     else
                        0
                    )
                ]

        Async { id, job } ->
            Postcard.variant 32 [ Postcard.string id, Postcard.bytes (Wire.toBytes (WireCodecs.encodeJob job)) ]

        AsyncDone { id, answer, large } ->
            Postcard.variant 33 [ Postcard.string id, Postcard.bytes answer, largeFiles large ]

        Audio { graph, sources } ->
            Postcard.variant 34 [ Postcard.bytes graph, Postcard.list AudioMix.encodeSource sources ]

        AudioSamples { startMs, samples, more } ->
            Postcard.variant 35
                [ Postcard.float64 startMs
                , Postcard.bytes samples
                , Bytes.Encode.unsignedInt8
                    (if more then
                        1

                     else
                        0
                    )
                ]

        MountRemovable ->
            Postcard.variant 36 []

        ReadFile path ->
            Postcard.variant 37 [ Postcard.string path ]

        MakeCertificate name ->
            Postcard.variant 38 [ Postcard.string name ]

        TlsOpenPeer { id, host, portNumber, certificate, key, protocol } ->
            Postcard.variant 39
                [ Postcard.string (tlsIdText id)
                , Postcard.string host
                , Postcard.unsigned portNumber
                , Postcard.bytes certificate
                , Postcard.bytes key
                , Postcard.string protocol
                ]

        UdpListen portNumber ->
            Postcard.variant 40 [ Postcard.unsigned portNumber ]

        ShowVideos videos ->
            Postcard.variant 41
                [ Postcard.list
                    (\shown ->
                        Bytes.Encode.sequence
                            [ Postcard.unsigned shown.video
                            , Postcard.float64 (Duration.inMilliseconds shown.time)
                            , encodeBool shown.bt709
                            , encodeBool shown.fullRange
                            ]
                    )
                    videos
                ]

        VideoData { video, restart, pictures } ->
            Postcard.variant 42
                [ Postcard.unsigned video
                , encodeBool restart
                , Postcard.list
                    (\{ time, data } ->
                        Bytes.Encode.sequence [ Postcard.float64 (Duration.inMilliseconds time), Postcard.bytes data ]
                    )
                    pictures
                ]

        Microphone on ->
            Postcard.variant 43 [ encodeBool on ]

        SoundDriver { older } ->
            Postcard.variant 44 [ encodeBool older ]

        MicrophoneCleaned samples ->
            Postcard.variant 45 [ Postcard.bytes samples ]

        PeerMessagesDone { id, count } ->
            Postcard.variant 46 [ Postcard.string (tlsIdText id), Postcard.unsigned count ]

        JoinParts { id, parts } ->
            Postcard.variant 47
                [ Postcard.string id
                , Postcard.list
                    (\{ name, sha256 } -> Bytes.Encode.sequence [ Postcard.string name, Postcard.bytes sha256 ])
                    parts
                ]

        CapturePointer isCaptured ->
            Postcard.variant 48 [ encodeBool isCaptured ]

        ArrangeDisplays places ->
            Postcard.variant 49
                [ Postcard.list
                    (\{ display, position } ->
                        Bytes.Encode.sequence
                            [ Postcard.unsigned display
                            , Postcard.int (Coord.xRaw position)
                            , Postcard.int (Coord.yRaw position)
                            ]
                    )
                    places
                ]


encodeBool : Bool -> Bytes.Encode.Encoder
encodeBool bool =
    Bytes.Encode.unsignedInt8
        (if bool then
            1

         else
            0
        )


{-| The names of LargeData files, as Wire.afterSnapshot gives them: 64 letters each, after a byte with that
number. That is how Postcard writes a list of them after its length. There can be 100,000s, so they aren't made
Strings on the way.
-}
largeFiles : Bytes -> Bytes.Encode.Encoder
largeFiles names =
    Bytes.Encode.sequence [ Postcard.unsigned (Bytes.width names // 65), Bytes.Encode.bytes names ]


encodePiece : Pieces.Piece -> Bytes.Encode.Encoder
encodePiece piece =
    case piece of
        Pieces.New id data ->
            Postcard.variant 0 [ Postcard.unsigned id, Postcard.bytes data ]

        Pieces.Again id ->
            Postcard.variant 1 [ Postcard.unsigned id ]
