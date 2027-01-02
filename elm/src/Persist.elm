module Persist exposing
    ( Codecs
    , Config
    , Mix(..)
    , Model
    , Msg(..)
    , Process
    , Sent
    , appModel
    , crc32
    , fromHost
    , hash
    , init
    , namedShape
    , program
    , restore
    , update
    )

{-| Keeps the program's Model on disk, so it survives a restart or a power cut.

The host appends every message it sends the program to a log on the data disk before
sending it, numbered (host/common/src/msglog.rs), and now and then the program writes
the whole Model as a snapshot, saying which message it has got up to, and the host
drops the logged messages up to there. After a restart the snapshot is loaded and the
host sends the logged messages after it again, which gives back the Model as it was
after the last message that reached the disk. That only works because `update` is a
pure function of the Msg and the Model: the time, input, and every answer from the
host arrive as messages from the host, so replaying them does exactly what happened
the first time. The effects `update` returns while replaying are thrown away; they
already happened.

So this program only ever encodes its Model, now and then; what it is sent is logged
by the host, as the bytes it sends, which is quick and needs nothing from the Msg type.
And it only encodes the parts of the Model that changed since the snapshot before: a snapshot
is sent in pieces (Pieces.elm), and the host has the others.

  - The disk: the host mounts the partition named "Elm OS data" (on the USB stick,
    or a virtual disk in QEMU) and says where with `HostMessage.DataDisk` (without a
    path when there's none, and then nothing is saved), with the HTTP requests it is
    still answering.
  - Then: `Effect.ReadSnapshot`, answered with what the last snapshot written holds
    (`HostMessage.Snapshot`), then `Effect.ReplayLog { after = n }` with the number
    of the last message the snapshot has, answered with the logged messages after it
    (each carries its number) and then `HostMessage.ReplayDone upto`, the number of
    the last message an earlier program got. Every message after that is new.
  - Messages that come meanwhile wait, and are applied once the log is replayed.
  - A snapshot is format, version, modelHash, n, model, pending and structureHash, in Wire3
    (Wire.elm: Lamdera's format, which the Model's codecs write too), written with
    `Effect.WriteSnapshot { pieces, seq = n }`: the snapshot's bytes in pieces, some of them
    named as ones the snapshot before had. The host keeps the big pieces as files named by
    their SHA-256, then replaces the snapshot file, which lists the pieces, atomically
    (host/common/src/pieces.rs), then drops the logged messages up to `n`. When it reads the
    snapshot back, it checks the pieces and gives them joined up. It checks them in Rust: in
    Elm that took 4 s for a 50 MB snapshot in the JavaScript build, while nothing was drawn.
    `version` is the version of the Model's types (elm/src/Evergreen, see
    tools/wire), `modelHash` is of their shape, with the types' names, and
    `structureHash` of their structure, without them (see `sameTypes`; snapshots
    from before there was one end at `pending`, and a build from then reads only
    as far as that, so it still reads a newer one). A snapshot of an earlier version
    is migrated to this build's. A snapshot that can't be read (or that the host
    found damaged) is kept as `snapshot-unreadable`, and the Model starts afresh (without the log, which
    belongs to that snapshot). `pending` is the ids of the HTTP requests not yet
    answered.
  - The log is replayed whatever build wrote it: it holds the host's messages, whose
    format belongs to the host (a host that can't read one skips it), not the Msgs.
  - An HTTP request doesn't outlive the host, so after a restart or a power cut
    each request still waiting gets `httpInterrupted` as its answer, before
    anything new happens (see `trackRequests`). The host can also start this
    program again without restarting itself (when it crashed, say; host/init/src/elm.rs):
    then the requests it is still answering are listed in `DataDisk`, and their
    answers come as usual.
  - A snapshot is taken at start (once the log is replayed), when the messages since
    the last one add up to `snapshotAfterBytes` or enough of them were slow, before
    powering off or restarting, and before the host replaces this program with a newer build
    (`Effect.SwitchReady`).

Until the host has said whether there is a disk, and while the Model is being
restored, nothing is drawn, so nothing happens to a Model that is about to be
replaced.

-}

import Array exposing (Array)
import Audio exposing (Audio)
import Audio.SourceId
import AudioFile exposing (AudioFile)
import AudioMix
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Eco.GC
import Effect exposing (Effect)
import HostMessage
import MicrophoneCleaner exposing (MicrophoneCleaner)
import Pieces
import Process
import SeqDict
import SeqSet exposing (SeqSet)
import Task
import Time
import Wire


type alias Config model msg =
    { init : model
    , update : msg -> model -> ( model, List Effect )

    -- A message from the host for the program, or why the host's bytes couldn't be read.
    -- Everything the program is told comes from here, so that replaying the host's
    -- messages gives the same Model: there are no subscriptions of its own.
    , fromHost : Result String HostMessage.ToElm -> msg

    -- The id of the HTTP request a Msg is the answer to, if it is one.
    , httpAnswered : msg -> Maybe String

    -- The answer to a request that was cut off by a restart or a power cut.
    , httpInterrupted : String -> msg

    -- Fills in what the Model keeps but isn't saved with it. Called once with the Model from the
    -- snapshot, before the log is replayed on it, as `update` may need it for every message.
    , restored : model -> model

    -- The jobs for workers (Effect.Async) the Model is waiting for, to start again once
    -- it is restored: the host isn't running them any more (after a restart or a power
    -- cut, or a switch to another build). Given the ids the host is still running, which
    -- answer as usual. A job is pure, so running it again gives the same answer.
    , restartJobs : List String -> model -> List Effect

    -- In a worker process (host/init/src/workers.rs): runs a job (Effect.Async's
    -- bytes) and gives the answer's. A worker gets jobs and nothing else, so it never
    -- reads the snapshot or runs the program.
    , runJob : Bytes -> { answer : Bytes, large : Bytes }

    -- What should be playing (Audio.elm), worked out after each message once the Model
    -- is restored. When it changes it goes to the audio process (AudioMix.elm), which
    -- works out the samples; not while replaying, so a sound isn't heard twice.
    , audio : model -> Audio

    -- The WebSockets open now (by id), once the Model is restored: any other the
    -- Model thinks is open was closed by a restart or a power cut.
    , webSocketsOpen : List Effect.SocketId -> msg

    -- Called after `update` with each message that isn't being replayed from the log:
    -- draws a frame if the message asks for one. Drawing here, rather than in `update`,
    -- keeps replaying the log quick, as it holds every frame's message. It may only
    -- change what the Model keeps for drawing (such as last frame's `Ui.lazy`
    -- elements), and isn't saved, as replaying doesn't call it.
    , draw : msg -> model -> ( model, List Effect )

    -- Whether `update` takes milliseconds for the message, with the Model as it was before it.
    -- Replaying many of those after a restart would keep the screen black for long, so a
    -- snapshot is written sooner (`snapshotAfterSlowMessages`).
    , isSlowToReplay : msg -> model -> Bool

    -- Told after a snapshot is written (not logged: it only tells the Model how big the
    -- snapshot was, in bytes, for the System info app), so it isn't part of the snapshot itself.
    , snapshotWritten : Int -> msg
    }


{-| How the Model is written down. tools/wire writes these (as the `codecs` of
build/wire/src/ElmOs.elm) from the types themselves, along with the migrations from
each earlier version of the Model's types.
-}
type alias Codecs model =
    { encodeModel : model -> Wire.Value

    -- The same bytes in pieces, given the Model in the last snapshot and what it was encoded as.
    , splitModel : Pieces.Before model -> model -> Pieces.Draft
    , modelDecoder : Wire.Decoder model

    -- The newest version of the Model's types in elm/src/Evergreen, which these
    -- codecs read and write.
    , version : Int
    , modelShape : String

    -- The shape of the Model's types in each version.
    , versionShape : Int -> Maybe String

    -- A Model saved by version n, as version n + 1 would have saved it.
    , migrate : Int -> Bytes -> Maybe Bytes

    -- For a build made on the computer whose types aren't the running build's: the
    -- running build's types (their shape), frozen there, and the one-off migration from
    -- a Model saved by them (tools/wire's --freeze-local, Evergreen.Migrate.Local).
    , local : Maybe { shape : String, migrate : Bytes -> Maybe Bytes }
    }


{-| The program: `config`'s, with its Model kept on the data disk.

The same build also runs as a worker (`RunJob`) and as the audio process (`Mix`): the
host starts it again for those, and sends it only their messages.

-}
program : Config model msg -> Codecs model -> Program () (Process model msg) (Msg msg)
program config codecs =
    Platform.worker
        { init =
            \_ ->
                ( { persist = Tuple.first init
                  , sent = nothingSent
                  , mixer = AudioMix.init
                  , cleaner = MicrophoneCleaner.init
                  , framesSinceGc = 0
                  }
                , Cmd.none
                )
        , update =
            \msg process ->
                processUpdate config codecs msg process
                    |> collectBetweenFrames
                    |> decodeBetweenSamples msg
                    |> collectBeforeSound process msg
        , subscriptions = \process -> subscriptions config process.persist
        }


{-| The effects as a Cmd, and every `framesPerGc` frames a minor garbage collection
once they are sent, while the program waits for the host to ask for the next frame.

eco collects its nursery when it fills, in the middle of whatever is running: with a
frame's worth of garbage made each frame, that was every 17 frames or so, and the
collection (about 2 ms natively, several times that on a laptop on its battery's
clocks) made that frame miss the screen's refresh. A collection costs about the same
whether the nursery holds 1 frame's garbage or 8, as most of its work is copying what
is still alive, so one every 8 frames is little extra work, well before the nursery
fills by itself. Eco.GC is eco's own package (eco/kernel), not a public API.

-}
collectBetweenFrames : ( Process model msg, List Effect ) -> ( Process model msg, Cmd (Msg msg) )
collectBetweenFrames ( process, effects ) =
    if List.any isRender effects then
        if process.framesSinceGc + 1 >= framesPerGc then
            ( { process | framesSinceGc = 0 }
            , Cmd.batch
                [ Effect.toCmd effects

                -- After a timer of 0, so on the event loop's next turn, once the frame
                -- has gone out on the port.
                , Process.sleep 0
                    |> Task.andThen (\() -> Eco.GC.minorGC)
                    |> Task.perform (\_ -> Collected)
                ]
            )

        else
            ( { process | framesSinceGc = process.framesSinceGc + 1 }, Effect.toCmd effects )

    else
        ( process, Effect.toCmd effects )


{-| In the audio process, once the samples the host asked for are sent, gets some of what will
be played after them ready (AudioMix.decodeAhead), if any of it is from a file.
-}
decodeBetweenSamples : Msg msg -> ( Process model msg, Cmd (Msg msg) ) -> ( Process model msg, Cmd (Msg msg) )
decodeBetweenSamples msg ( process, cmd ) =
    case msg of
        Mix (MixNeed request) ->
            if AudioMix.playsFiles process.mixer then
                ( process
                , Cmd.batch
                    [ cmd

                    -- On the event loop's next turn, as in `collectBetweenFrames`.
                    , Process.sleep 0 |> Task.perform (\() -> Mix (MixAhead (requestEnd request)))
                    ]
                )

            else
                ( process, cmd )

        _ ->
            ( process, cmd )


{-| In the audio process, a minor garbage collection when it gets something to play and had
nothing. Its first one has all that the program made when it started to go through, which took
50 ms in a cloud machine: longer than the sound card's buffer lasts, so a gap was heard a few
seconds into the first sound. Later ones take about 5 ms.
-}
collectBeforeSound :
    Process model msg
    -> Msg msg
    -> ( Process model msg, Cmd (Msg msg) )
    -> ( Process model msg, Cmd (Msg msg) )
collectBeforeSound before msg ( process, cmd ) =
    case msg of
        Mix (MixGraph _ _) ->
            if List.isEmpty before.mixer.voices then
                ( process, Cmd.batch [ cmd, Eco.GC.minorGC |> Task.perform (\_ -> Collected) ] )

            else
                ( process, cmd )

        _ ->
            ( process, cmd )


{-| The wall-clock time (ms) up to which the host asked for samples.
-}
requestEnd : { startMs : Float, frames : Int, sampleRate : Int } -> Float
requestEnd request =
    request.startMs + toFloat request.frames * 1000 / toFloat (max 1 request.sampleRate)


isRender : Effect -> Bool
isRender effect =
    case effect of
        Effect.Render _ ->
            True

        _ ->
            False


{-| How many frames between `collectBetweenFrames`'s collections.
-}
framesPerGc : Int
framesPerGc =
    8


{-| The program's Model, and what it last sent the audio process (`sendAudio`); or, in
the audio process, what is playing, and what it knows of the echo.
-}
type alias Process model msg =
    { persist : Model model msg
    , sent : Sent
    , mixer : AudioMix.Mixer
    , cleaner : MicrophoneCleaner

    -- Frames sent since the last garbage collection between frames (`collectBetweenFrames`).
    , framesSinceGc : Int
    }


{-| The voices last sent to the audio process, and the sources they play, which it has.
-}
type alias Sent =
    { voices : List Audio.Voice, sources : SeqSet Audio.SourceId.SourceId }


nothingSent : Sent
nothingSent =
    { voices = [], sources = SeqSet.empty }


processUpdate : Config model msg -> Codecs model -> Msg msg -> Process model msg -> ( Process model msg, List Effect )
processUpdate config codecs msg process =
    case msg of
        Mix (MixGraph graph sources) ->
            ( { process
                | mixer =
                    AudioMix.setGraph
                        (AudioMix.decodeGraph graph |> Maybe.withDefault { voices = [], files = [] })
                        sources
                        process.mixer
              }
            , []
            )

        Mix (MixNeed request) ->
            let
                ( samples, mixer ) =
                    AudioMix.mix request process.mixer
            in
            ( { process | mixer = mixer }
            , [ Effect.AudioSamples
                    { startMs = request.startMs
                    , samples = samples
                    , more = AudioMix.playsAfter (requestEnd request) mixer
                    }
              ]
            )

        Mix (MixMicrophone heard) ->
            let
                ( samples, cleaner ) =
                    MicrophoneCleaner.clean heard process.cleaner
            in
            ( { process | cleaner = cleaner }, [ Effect.MicrophoneCleaned samples ] )

        Mix (MixAhead fromMs) ->
            ( { process | mixer = AudioMix.decodeAhead fromMs process.mixer }, [] )

        AudioRestarted ->
            -- It has nothing: everything goes again.
            sendAudio config { process | sent = nothingSent } []

        DataDisk _ _ _ ->
            persisted config codecs msg process

        GotSnapshot _ ->
            persisted config codecs msg process

        ReplayDone _ ->
            persisted config codecs msg process

        AppMsg _ _ _ ->
            persisted config codecs msg process

        RunJob _ _ ->
            persisted config codecs msg process

        KeepAlive ->
            ( process, [] )

        Collected ->
            ( process, [] )


persisted : Config model msg -> Codecs model -> Msg msg -> Process model msg -> ( Process model msg, List Effect )
persisted config codecs msg process =
    let
        ( persist, effects ) =
            update config codecs msg process.persist
    in
    sendAudio config { process | persist = persist } effects


{-| Sends the audio process what should be playing, when it isn't what was sent last,
with the sources it doesn't have yet (each once, while it plays them).
-}
sendAudio : Config model msg -> Process model msg -> List Effect -> ( Process model msg, List Effect )
sendAudio config process effects =
    case appModel process.persist of
        Just app ->
            let
                ( voices, sources ) =
                    Audio.voices (config.audio app)
            in
            if voices == process.sent.voices then
                ( process, effects )

            else
                let
                    new : List Audio.SourceContents
                    new =
                        sources
                            |> SeqDict.filter (\id _ -> not (SeqSet.member id process.sent.sources))
                            |> SeqDict.values
                            |> List.map Audio.sourceContents

                    samples : List Audio.SourceData
                    samples =
                        List.filterMap
                            (\contents ->
                                case contents of
                                    Audio.Samples data ->
                                        Just data

                                    Audio.File _ ->
                                        Nothing
                            )
                            new

                    files : List AudioFile
                    files =
                        List.filterMap
                            (\contents ->
                                case contents of
                                    Audio.Samples _ ->
                                        Nothing

                                    Audio.File file ->
                                        Just file
                            )
                            new
                in
                ( { process | sent = { voices = voices, sources = SeqSet.fromList (SeqDict.keys sources) } }
                , effects
                    ++ [ Effect.Audio
                            { graph =
                                AudioMix.encodeGraph
                                    { onDisk = hasDisk process.persist }
                                    { voices = voices, files = files }
                            , sources = samples
                            }
                       ]
                )

        Nothing ->
            ( process, effects )


type Model model msg
    = -- Until the host says whether there is a disk. The messages that came meanwhile, newest first.
      WaitingForDisk (List (Arrival msg))
    | -- Until the host sends the snapshot. The disk, and the HTTP requests the host is still answering (see DataDisk).
      ReadingSnapshot Disk (List (Arrival msg))
    | -- Until the host has sent the logged messages again.
      Replaying Disk (Restored model) (List (Arrival msg))
    | -- The ids of the HTTP requests that haven't been answered yet, oldest first.
      Running model (Saving model) (List String)


type alias Disk =
    { dir : String, httpInFlight : List String, webSocketsOpen : List Effect.SocketId }


{-| A message from the host for the program: its number in the host's log (if the host
logged it), how many bytes it was, and the Msg.
-}
type alias Arrival msg =
    { seq : Maybe Int, bytes : Int, msg : msg }


type Saving model
    = NotSaving
    | Saving (Since model)


{-| Since the last snapshot.
-}
type alias Since model =
    { dir : String

    -- The number of the last logged message applied, and the bytes of the ones since the snapshot.
    , seq : Int
    , logBytes : Int
    , slowMessages : Int

    -- The Model in the snapshot, and the pieces it was sent in, if this program has written one.
    , written : Maybe ( model, Pieces.Part )

    -- The number the next new piece gets.
    , nextPiece : Int
    }


type Msg msg
    = -- The disk, if there is one, and the ids of the HTTP requests an earlier run of
      -- this program made that the host is still answering: those weren't cut off.
      -- And the ids of the WebSockets open now.
      DataDisk (Maybe String) (List String) (List Effect.SocketId)
    | -- What the last snapshot written holds, which the host checked against its
      -- checksums; or Nothing, `damaged` when the file is there but it is cut short, isn't its
      -- checksum or lacks a piece (the host keeps it as snapshot-unreadable).
      GotSnapshot { data : Maybe Bytes, damaged : Bool }
    | ReplayDone Int
      -- A message for the program: its number in the log, its length in bytes, and the Msg.
    | AppMsg (Maybe Int) Int msg
      -- In a worker: a job to run, and its id.
    | RunJob String Bytes
      -- In the audio process.
    | Mix Mix
      -- The audio process started again, without what was sent it.
    | AudioRestarted
    | KeepAlive
      -- A garbage collection between frames is done (`collectBetweenFrames`).
    | Collected


type Mix
    = -- What should be playing (AudioMix.encodeGraph), and sources it doesn't have yet.
      MixGraph Bytes (List Audio.SourceData)
    | -- The samples to work out next.
      MixNeed { startMs : Float, frames : Int, sampleRate : Int }
    | -- Time to decode more of the files that are playing, from this wall-clock time (ms) on.
      MixAhead Float
    | -- What the microphone heard, to take the echo out of.
      MixMicrophone MicrophoneCleaner.Heard


{-| Take a snapshot once the messages since the last one add up to this many bytes.
-}
snapshotAfterBytes : Int
snapshotAfterBytes =
    262144


{-| Or once this many of them were slow (`isSlowToReplay`): 20 seconds of a Game Boy game's
frames, which take a few seconds to replay. The host takes a program that draws nothing for 30
seconds for hung. The frames of one game that fit in `snapshotAfterBytes` would take longer.
-}
snapshotAfterSlowMessages : Int
snapshotAfterSlowMessages =
    1200


{-| The program's Model, once it is running.
-}
appModel : Model model msg -> Maybe model
appModel model =
    case model of
        Running app _ _ ->
            Just app

        WaitingForDisk _ ->
            Nothing

        ReadingSnapshot _ _ ->
            Nothing

        Replaying _ _ _ ->
            Nothing


{-| Whether what the program keeps is saved, so that there is a disk with LargeData's files.
-}
hasDisk : Model model msg -> Bool
hasDisk model =
    case model of
        Running _ (Saving _) _ ->
            True

        Running _ NotSaving _ ->
            False

        WaitingForDisk _ ->
            False

        ReadingSnapshot _ _ ->
            False

        Replaying _ _ _ ->
            False


init : ( Model model msg, List Effect )
init =
    ( WaitingForDisk [], [] )


subscriptions : Config model msg -> Model model msg -> Sub (Msg msg)
subscriptions config _ =
    Sub.batch
        [ Effect.fromHost (fromHost config)

        -- An idle eco program exits; a timer keeps its event loop alive.
        , Time.every 1000 (\_ -> KeepAlive)
        ]


{-| A message from the host (HostMessage.elm): ours, or the program's.
-}
fromHost : Config model msg -> Bytes -> Msg msg
fromHost config bytes =
    case HostMessage.decodeNumbered bytes of
        Just ( seq, message ) ->
            case message of
                HostMessage.DataDisk path httpInFlight webSocketsOpen ->
                    DataDisk path httpInFlight webSocketsOpen

                HostMessage.Snapshot snapshot ->
                    GotSnapshot snapshot

                HostMessage.ReplayDone upto ->
                    ReplayDone upto

                HostMessage.AsyncJob id job ->
                    RunJob id job

                HostMessage.AudioGraph graph sources ->
                    Mix (MixGraph graph sources)

                HostMessage.AudioNeed request ->
                    Mix (MixNeed request)

                HostMessage.MicrophoneHeard heard ->
                    Mix (MixMicrophone heard)

                HostMessage.AudioRestarted ->
                    AudioRestarted

                _ ->
                    AppMsg seq (Bytes.width bytes) (config.fromHost (Ok message))

        Nothing ->
            AppMsg
                Nothing
                0
                (config.fromHost (Err ("its " ++ String.fromInt (Bytes.width bytes) ++ " bytes aren't a HostMessage")))


update : Config model msg -> Codecs model -> Msg msg -> Model model msg -> ( Model model msg, List Effect )
update config codecs msg model =
    case msg of
        AppMsg seq bytes appMsg ->
            let
                arrival : Arrival msg
                arrival =
                    { seq = seq, bytes = bytes, msg = appMsg }
            in
            case model of
                Running app saving pending ->
                    live config codecs arrival app saving pending

                WaitingForDisk early ->
                    ( WaitingForDisk (arrival :: early), [] )

                ReadingSnapshot disk early ->
                    ( ReadingSnapshot disk (arrival :: early), [] )

                Replaying disk restored early ->
                    ( Replaying disk restored (arrival :: early), [] )

        DataDisk maybeDir httpInFlight webSocketsOpen ->
            case model of
                WaitingForDisk early ->
                    case maybeDir of
                        Just dir ->
                            ( ReadingSnapshot
                                { dir = dir, httpInFlight = httpInFlight, webSocketsOpen = webSocketsOpen }
                                early
                            , [ Effect.ReadSnapshot ]
                            )

                        Nothing ->
                            runAll config
                                codecs
                                ({ seq = Nothing, bytes = 0, msg = config.webSocketsOpen webSocketsOpen }
                                    :: List.reverse early
                                )
                                ( Running config.init NotSaving [], [] )

                ReadingSnapshot _ _ ->
                    ( model, [] )

                Replaying _ _ _ ->
                    ( model, [] )

                Running _ _ _ ->
                    ( model, [] )

        GotSnapshot snapshot ->
            case model of
                ReadingSnapshot disk early ->
                    let
                        restored =
                            if snapshot.damaged then
                                { model = config.init
                                , seq = Nothing
                                , notes = [ "the snapshot is damaged (cut short, not its checksum, or without one of its pieces); starting afresh, and the host kept it as snapshot-unreadable" ]
                                , unreadable = Nothing
                                , pending = []
                                }

                            else
                                restore config codecs snapshot.data
                    in
                    ( Replaying disk { restored | model = config.restored restored.model } early
                    , [ Effect.ReplayLog { after = Maybe.withDefault 0 restored.seq } ]
                    )

                WaitingForDisk _ ->
                    ( model, [] )

                Replaying _ _ _ ->
                    ( model, [] )

                Running _ _ _ ->
                    ( model, [] )

        ReplayDone upto ->
            case model of
                Replaying disk restored early ->
                    resume config codecs disk restored upto (List.reverse early)

                WaitingForDisk _ ->
                    ( model, [] )

                ReadingSnapshot _ _ ->
                    ( model, [] )

                Running _ _ _ ->
                    ( model, [] )

        RunJob id job ->
            let
                { answer, large } =
                    config.runJob job
            in
            ( model, [ Effect.AsyncDone { id = id, answer = answer, large = large } ] )

        Mix _ ->
            -- `processUpdate`'s.
            ( model, [] )

        AudioRestarted ->
            ( model, [] )

        KeepAlive ->
            ( model, [] )

        Collected ->
            ( model, [] )


{-| Once the host has sent the logged messages again (numbered up to `upto`): applies
the ones after the snapshot, quietly, then answers the HTTP requests that were cut
off, then applies the new messages, starts again the jobs for workers that were cut
off, and writes a snapshot.
-}
resume :
    Config model msg
    -> Codecs model
    -> Disk
    -> Restored model
    -> Int
    -> List (Arrival msg)
    -> ( Model model msg, List Effect )
resume config codecs disk restored upto arrivals =
    let
        -- The last message the snapshot has. Fewer than that were logged when the log
        -- was started afresh after it; then all of them are older than the snapshot.
        from : Int
        from =
            case restored.seq of
                Just seq ->
                    min seq upto

                Nothing ->
                    -- The snapshot couldn't be read, and the log goes with it.
                    upto

        ( old, new ) =
            List.partition (\arrival -> Maybe.map (\seq -> seq <= upto) arrival.seq |> Maybe.withDefault False) arrivals

        replayed : { model : model, seq : Int, pending : List String, count : Int }
        replayed =
            old
                |> List.sortBy (\arrival -> Maybe.withDefault 0 arrival.seq)
                |> List.foldl
                    (\arrival state ->
                        let
                            seq =
                                Maybe.withDefault 0 arrival.seq
                        in
                        if seq <= state.seq then
                            -- In the snapshot already, or sent twice.
                            state

                        else
                            let
                                ( next, effects ) =
                                    config.update arrival.msg state.model
                            in
                            { model = next
                            , seq = seq
                            , pending = Tuple.first (trackRequests config arrival.msg effects state.pending)
                            , count = state.count + 1
                            }
                    )
                    { model = restored.model, seq = from, pending = restored.pending, count = 0 }

        -- The host is still answering these: an earlier run of this program made
        -- them, and the host started this one meanwhile.
        interrupted : List (Arrival msg)
        interrupted =
            replayed.pending
                |> List.filter (\id -> not (List.member id disk.httpInFlight))
                |> List.map (\id -> { seq = Nothing, bytes = 0, msg = config.httpInterrupted id })

        notes : List Effect
        notes =
            (restored.notes
                ++ (if replayed.count > 0 then
                        [ "replayed " ++ String.fromInt replayed.count ++ " logged messages" ]

                    else
                        []
                   )
            )
                |> List.map (\note -> Effect.Log ("persist: " ++ note))

        kept : List Effect
        kept =
            case restored.unreadable of
                Just data ->
                    [ Effect.WriteFile { path = disk.dir ++ "/snapshot-unreadable", data = data } ]

                Nothing ->
                    []

        sockets : Arrival msg
        sockets =
            { seq = Nothing, bytes = 0, msg = config.webSocketsOpen disk.webSocketsOpen }

        ( resumed, liveEffects ) =
            runAll config
                codecs
                (interrupted ++ sockets :: new)
                ( Running
                    replayed.model
                    (Saving
                        { dir = disk.dir
                        , seq = replayed.seq
                        , logBytes = 0
                        , slowMessages = 0
                        , written = Nothing
                        , nextPiece = 0
                        }
                    )
                    replayed.pending
                , []
                )
    in
    case resumed of
        Running app saving pending ->
            case saving of
                Saving s ->
                    let
                        ( noted, since, snapshotEffects ) =
                            writeSnapshot config codecs app pending s
                    in
                    ( Running noted (Saving since) pending
                    , notes
                        ++ kept
                        ++ liveEffects
                        ++ config.restartJobs disk.httpInFlight replayed.model
                        ++ snapshotEffects
                    )

                NotSaving ->
                    ( resumed, notes ++ kept ++ liveEffects )

        WaitingForDisk _ ->
            ( resumed, liveEffects )

        ReadingSnapshot _ _ ->
            ( resumed, liveEffects )

        Replaying _ _ _ ->
            ( resumed, liveEffects )


runAll :
    Config model msg
    -> Codecs model
    -> List (Arrival msg)
    -> ( Model model msg, List Effect )
    -> ( Model model msg, List Effect )
runAll config codecs arrivals start =
    List.foldl
        (\arrival ( state, effects ) ->
            case state of
                Running app saving pending ->
                    live config codecs arrival app saving pending |> Tuple.mapSecond (\more -> effects ++ more)

                WaitingForDisk _ ->
                    ( state, effects )

                ReadingSnapshot _ _ ->
                    ( state, effects )

                Replaying _ _ _ ->
                    ( state, effects )
        )
        start
        arrivals


live :
    Config model msg
    -> Codecs model
    -> Arrival msg
    -> model
    -> Saving model
    -> List String
    -> ( Model model msg, List Effect )
live config codecs arrival app saving pending =
    let
        apply () =
            let
                ( next, sent ) =
                    config.update arrival.msg app

                ( drawn, drawEffects ) =
                    config.draw arrival.msg next
            in
            ( drawn, trackRequests config arrival.msg (sent ++ drawEffects) pending )
    in
    case saving of
        NotSaving ->
            let
                ( next, ( nextPending, effects ) ) =
                    apply ()
            in
            ( Running next saving nextPending, effects )

        Saving s ->
            case arrival.seq of
                Just seq ->
                    if seq <= s.seq then
                        -- The host sent it again (a write to this program failed); it's
                        -- been applied.
                        ( Running app saving pending, [] )

                    else
                        let
                            ( next, ( nextPending, effects ) ) =
                                apply ()
                        in
                        saved config
                            codecs
                            next
                            { s
                                | seq = seq
                                , logBytes = s.logBytes + arrival.bytes
                                , slowMessages =
                                    if config.isSlowToReplay arrival.msg app then
                                        s.slowMessages + 1

                                    else
                                        s.slowMessages
                            }
                            nextPending
                            effects

                Nothing ->
                    let
                        ( next, ( nextPending, effects ) ) =
                            apply ()
                    in
                    saved config codecs next s nextPending effects


{-| Writes a snapshot when the log has grown long enough, or the program is about to stop.
-}
saved :
    Config model msg
    -> Codecs model
    -> model
    -> Since model
    -> List String
    -> List Effect
    -> ( Model model msg, List Effect )
saved config codecs app s pending effects =
    if
        s.logBytes
            >= snapshotAfterBytes
            || s.slowMessages
            >= snapshotAfterSlowMessages
            || List.any endsThisRun effects
    then
        -- Before the effects, so it's written before the host powers off or switches builds.
        let
            ( noted, since, snapshotEffects ) =
                writeSnapshot config codecs app pending s
        in
        ( Running noted (Saving since) pending, snapshotEffects ++ effects )

    else
        ( Running app (Saving s) pending, effects )


{-| Keeps track of the HTTP requests waiting for an answer, so that after a restart
or a power cut each one still waiting gets one (`httpInterrupted`) rather than the
program waiting for ever: the host's requests don't outlive it. This works out the
same when the log is replayed, since the requests are effects of the logged messages.
A request whose id is already waiting isn't sent, since its answer couldn't be told
apart from the other's.
-}
trackRequests : Config model msg -> msg -> List Effect -> List String -> ( List String, List Effect )
trackRequests config msg effects pending =
    let
        answered : List String
        answered =
            case config.httpAnswered msg of
                Just id ->
                    List.filter (\p -> p /= id) pending

                Nothing ->
                    pending
    in
    List.foldl
        (\effect ( waiting, kept ) ->
            case effect of
                Effect.Http request ->
                    if List.member request.id waiting then
                        ( waiting
                        , kept
                            ++ [ Effect.Log
                                    ("persist: didn't send HTTP request "
                                        ++ request.id
                                        ++ ", since one with that id is still waiting for its answer"
                                    )
                               ]
                        )

                    else
                        ( waiting ++ [ request.id ], kept ++ [ effect ] )

                _ ->
                    ( waiting, kept ++ [ effect ] )
        )
        ( answered, [] )
        effects


{-| Effects after which this program stops: powering off or restarting, or the host
replacing it with a newer build. A snapshot is written before them, so nothing in
the log needs replaying.
-}
endsThisRun : Effect -> Bool
endsThisRun effect =
    case effect of
        Effect.Power _ ->
            True

        Effect.SwitchReady ->
            True

        _ ->
            False


{-| Writes the Model: encodes what changed since the last snapshot, and tells the Model (after
encoding it) how many bytes the whole snapshot is.
-}
writeSnapshot :
    Config model msg
    -> Codecs model
    -> model
    -> List String
    -> Since model
    -> ( model, Since model, List Effect )
writeSnapshot config codecs app pending since =
    let
        model : Pieces.Saved
        model =
            codecs.splitModel { limits = Pieces.limits, old = since.written } app
                |> Pieces.save since.nextPiece

        -- What is around the Model, which is always new. With `model`, the same bytes as
        -- `Wire.encodeBytes` of the whole Model between them (`decodeSaved`).
        before : Bytes
        before =
            Wire.toBytes
                (Bytes.Encode.sequence
                    [ Wire.encodeString snapshotFormat
                    , Wire.encodeSnapshotInt codecs.version
                    , Wire.encodeString (hash codecs.modelShape)
                    , Wire.encodeSnapshotInt since.seq
                    , Wire.encodeInt model.width
                    ]
                )

        after : Bytes
        after =
            Wire.toBytes
                (Bytes.Encode.sequence
                    [ Wire.encodeList Wire.encodeString pending
                    , Wire.encodeString (structureShape codecs.modelShape |> Maybe.map hash |> Maybe.withDefault "")
                    ]
                )

        -- The LargeData files it needs; and the values nothing saved or reached are
        -- dropped (LargeData.afterSnapshot), so every LargeData the program keeps must
        -- be in its Model (tools/wire checks the rest of what it keeps has none). `model.refs`
        -- are those in it, also in the pieces that weren't encoded again. It is given `before`,
        -- which has the Model's length, so that it is called once the Model is encoded.
        large : Bytes
        large =
            Wire.afterSnapshot before model.refs

        ( noted, noteEffects ) =
            config.update (config.snapshotWritten (Bytes.width before + model.width + Bytes.width after)) app
    in
    ( noted
    , { since
        | logBytes = 0
        , slowMessages = 0
        , written = Just ( app, model.part )
        , nextPiece = model.next + 2
      }
    , Effect.WriteSnapshot
        { pieces = Pieces.New model.next before :: model.pieces ++ [ Pieces.New (model.next + 1) after ]
        , seq = since.seq
        , large = large
        }
        :: noteEffects
    )


{-| Changes whenever this file's format does. Since elmos-persist-6 a snapshot is
Wire3 (Wire.elm): earlier ones were JSON, and can't be read. Since elmos-persist-7 its
Ints past 32 bits are 64-bit integers rather than Lamdera's floats
(Wire.encodeSnapshotInt).
-}
snapshotFormat : String
snapshotFormat =
    "elmos-persist-7"


hash : String -> String
hash shape =
    hex8 (crc32 (Bytes.Encode.encode (Bytes.Encode.string shape)))


{-| The shape with the types' names in a shape from tools/wire (`Codecs.modelShape`,
`versionShape`). tools/wire gives two lines, its structure and then that, and gave
only that before structures.
-}
namedShape : String -> String
namedShape shape =
    String.lines shape |> List.filter (String.startsWith "root=") |> List.head |> Maybe.withDefault shape


{-| The structure in a shape from tools/wire, if it has one: the Model's types without
their names (tools/wire's `rootStructure`), so a type moved to another module keeps it.
-}
structureShape : String -> Maybe String
structureShape shape =
    String.lines shape |> List.filter (String.startsWith "structure;") |> List.head


{-| Whether a snapshot's Model is of the types `shape` describes, so its bytes read as
them: the same structure, or for a snapshot with no structure hash, the same shape.
The same shape means the same structure too, but not the other way: moving a type to
another module changes the shape only.
-}
sameTypes : String -> Saved -> Bool
sameTypes shape snapshot =
    case ( structureShape shape, snapshot.structureHash ) of
        ( Just structure, Just savedStructure ) ->
            hash structure == savedStructure

        _ ->
            hash (namedShape shape) == snapshot.modelHash



-- RESTORING


type alias Restored model =
    { model : model

    -- The number of the last logged message the snapshot has; Nothing when the
    -- snapshot couldn't be read, so the log (which follows it) mustn't be replayed.
    , seq : Maybe Int

    -- What happened, for the host's log.
    , notes : List String

    -- A snapshot that couldn't be read, to keep rather than write over.
    , unreadable : Maybe Bytes

    -- The HTTP requests that were waiting for an answer.
    , pending : List String
    }


{-| The Model in the snapshot file. Starts from `init` when there is no snapshot, or
it can't be read. A snapshot saved by an earlier version of the Model's types is
migrated to this one.
-}
restore : Config model msg -> Codecs model -> Maybe Bytes -> Restored model
restore config codecs file =
    case file of
        Nothing ->
            { model = config.init, seq = Just 0, notes = [], unreadable = Nothing, pending = [] }

        Just data ->
            if Bytes.width data == 0 then
                { model = config.init, seq = Just 0, notes = [], unreadable = Nothing, pending = [] }

            else
                case readSnapshot codecs data of
                    Ok snapshot ->
                        snapshot

                    Err problem ->
                        { model = config.init
                        , seq = Nothing
                        , notes = [ problem ++ "; starting afresh, and keeping it as snapshot-unreadable" ]
                        , unreadable = Just data
                        , pending = []
                        }


type alias Saved =
    { version : Int, modelHash : String, seq : Int, model : Bytes, pending : List String, structureHash : Maybe String }


{-| This format only: earlier ones (JSON) start afresh. With its structure hash, or
without when it has none (`withStructure` False).
-}
decodeSaved : Bool -> Bytes.Decode.Decoder Saved
decodeSaved withStructure =
    Wire.decodeString
        |> Bytes.Decode.andThen
            (\format ->
                if format == snapshotFormat then
                    Bytes.Decode.map5
                        (\version modelHash seq model pending -> Saved version modelHash seq model pending Nothing)
                        Wire.decodeSnapshotInt
                        Wire.decodeString
                        Wire.decodeSnapshotInt
                        Wire.decodeBytes
                        (Wire.decodeList Wire.decodeString)
                        |> Bytes.Decode.andThen
                            (\base ->
                                if withStructure then
                                    Wire.decodeString
                                        |> Bytes.Decode.map
                                            (\structureHash ->
                                                { base
                                                    | structureHash =
                                                        if structureHash == "" then
                                                            Nothing

                                                        else
                                                            Just structureHash
                                                }
                                            )

                                else
                                    Bytes.Decode.succeed base
                            )

                else
                    Bytes.Decode.fail
            )


readSnapshot : Codecs model -> Bytes -> Result String (Restored model)
readSnapshot codecs data =
    case orElse (\_ -> Bytes.Decode.decode (decodeSaved False) data) (Bytes.Decode.decode (decodeSaved True) data) of
        Nothing ->
            Err "the snapshot isn't in this build's format"

        Just s ->
            let
                restored model notes =
                    Ok { model = model, seq = Just s.seq, pending = s.pending, unreadable = Nothing, notes = notes }

                local =
                    codecs.local
                        |> Maybe.andThen
                            (\l ->
                                if sameTypes l.shape s then
                                    Just l

                                else
                                    Nothing
                            )
            in
            if structureShape codecs.modelShape /= Nothing && sameTypes codecs.modelShape s then
                -- Of this build's very types, whatever version it says (a build made
                -- on the computer keeps its version's number with types of its own).
                case Bytes.Decode.decode codecs.modelDecoder s.model of
                    Just model ->
                        restored model []

                    Nothing ->
                        Err "the snapshot's Model is of this build's types, but couldn't be read"

            else if local /= Nothing then
                case
                    local
                        |> Maybe.andThen (\l -> l.migrate s.model)
                        |> Maybe.andThen (Bytes.Decode.decode codecs.modelDecoder)
                of
                    Just model ->
                        restored model [ "migrated the Model with the migration made on this computer" ]

                    Nothing ->
                        Err
                            "the snapshot's Model is of the types frozen on this computer, but couldn't be read or migrated"

            else if s.version > codecs.version then
                Err
                    ("the snapshot is of version "
                        ++ String.fromInt s.version
                        ++ " of the Model, newer than this build's "
                        ++ String.fromInt codecs.version
                    )

            else if Maybe.map (\shape -> sameTypes shape s) (codecs.versionShape s.version) /= Just True then
                Err ("the snapshot's Model isn't of the types that version " ++ String.fromInt s.version ++ " has here")

            else
                case migrateFrom codecs s.version s.model |> Maybe.andThen (Bytes.Decode.decode codecs.modelDecoder) of
                    Just model ->
                        Ok
                            { model = model
                            , seq = Just s.seq
                            , pending = s.pending
                            , unreadable = Nothing
                            , notes =
                                if s.version == codecs.version then
                                    []

                                else
                                    [ "migrated the Model from version "
                                        ++ String.fromInt s.version
                                        ++ " to "
                                        ++ String.fromInt codecs.version
                                    ]
                            }

                    Nothing ->
                        Err
                            ("the snapshot's Model (version "
                                ++ String.fromInt s.version
                                ++ ") couldn't be read or migrated"
                            )


{-| A Model saved by `version`, as this build's version would have saved it.
-}
migrateFrom : Codecs model -> Int -> Bytes -> Maybe Bytes
migrateFrom codecs version model =
    if version >= codecs.version then
        Just model

    else
        codecs.migrate version model |> Maybe.andThen (migrateFrom codecs (version + 1))


hex8 : Int -> String
hex8 n =
    String.fromList
        (List.map
            (\shift -> hexDigit (Bitwise.and 15 (Bitwise.shiftRightZfBy shift n)))
            [ 28, 24, 20, 16, 12, 8, 4, 0 ]
        )


hexDigit : Int -> Char
hexDigit d =
    if d < 10 then
        Char.fromCode (48 + d)

    else
        Char.fromCode (87 + d)



-- CRC-32


{-| The CRC-32 (as zlib and PNG use) of the bytes, from 0 to 2^32 - 1.
-}
crc32 : Bytes -> Int
crc32 data =
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width data, 0xFFFFFFFF ) crcStep) data
        |> Maybe.withDefault 0
        |> Bitwise.xor 0xFFFFFFFF
        |> Bitwise.shiftRightZfBy 0


crcStep : ( Int, Int ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, Int ) Int)
crcStep ( left, crc ) =
    if left >= 4 then
        Bytes.Decode.map
            (\word ->
                Bytes.Decode.Loop
                    ( left - 4
                    , crc
                        |> crcByte (Bitwise.and 0xFF (Bitwise.shiftRightZfBy 24 word))
                        |> crcByte (Bitwise.and 0xFF (Bitwise.shiftRightZfBy 16 word))
                        |> crcByte (Bitwise.and 0xFF (Bitwise.shiftRightZfBy 8 word))
                        |> crcByte (Bitwise.and 0xFF word)
                    )
            )
            (Bytes.Decode.unsignedInt32 Bytes.BE)

    else if left > 0 then
        Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, crcByte byte crc )) Bytes.Decode.unsignedInt8

    else
        Bytes.Decode.succeed (Bytes.Decode.Done crc)


crcByte : Int -> Int -> Int
crcByte byte crc =
    let
        entry =
            Array.get (Bitwise.and 0xFF (Bitwise.xor crc byte)) crcTable |> Maybe.withDefault 0
    in
    Bitwise.xor entry (Bitwise.shiftRightZfBy 8 crc) |> Bitwise.shiftRightZfBy 0


crcTable : Array Int
crcTable =
    Array.initialize 256
        (\n ->
            List.foldl
                (\_ c ->
                    if Bitwise.and c 1 == 1 then
                        Bitwise.xor 0xEDB88320 (Bitwise.shiftRightZfBy 1 c) |> Bitwise.shiftRightZfBy 0

                    else
                        Bitwise.shiftRightZfBy 1 c
                )
                n
                (List.range 1 8)
        )


orElse : (() -> Maybe a) -> Maybe a -> Maybe a
orElse other first =
    case first of
        Just _ ->
            first

        Nothing ->
            other ()
