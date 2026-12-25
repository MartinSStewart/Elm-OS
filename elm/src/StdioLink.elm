module StdioLink exposing (Model, Msg, program)

{-| The program's link to the host over its standard input and output, instead of the ports:
what host/link does for the native build and host/protocol/link.js for the JavaScript one.
Only `make dev-jit` uses it, as a program that `eco run` runs has nothing but Elm in it:
nobody can subscribe to its ports.

The dev runner (host/dev/src/program.rs) gives the program one socket as both. Messages go over
it as host/protocol/src/link.rs has them: a kind byte, the length as a little-endian u32, and
that many bytes. `Debug.log` is no trouble, as eco writes that to stderr.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Effect exposing (Effect)
import Persist
import Process
import Stream
import System
import Task


type alias Model model msg =
    { process : Persist.Process model msg
    , stdin : Stream.Readable Bytes
    , stdout : Stream.Writable Bytes

    -- What has been read and isn't a whole message yet, newest first, and how many bytes that is.
    , unread : List Bytes
    , unreadWidth : Int

    -- How many bytes there must be for the next message to be whole, as far as is known.
    , wanted : Int
    }


type Msg msg
    = PersistMsg (Persist.Msg msg)
    | GotBytes (Result Stream.Error Bytes)
      -- Time to take the next message out of `unread`.
    | TakeMessage


{-| The same program as `Persist.program`'s.
-}
program : Persist.Config model msg -> Persist.Codecs model -> Program System.Environment (Model model msg) (Msg msg)
program config codecs =
    System.program
        { init =
            \environment ->
                ( { process = Persist.atStart
                  , stdin = environment.stdin
                  , stdout = environment.stdout
                  , unread = []
                  , unreadWidth = 0
                  , wanted = headerWidth
                  }
                , read environment.stdin
                )
        , update = update config codecs
        , subscriptions = \_ -> Sub.none
        }


update : Persist.Config model msg -> Persist.Codecs model -> Msg msg -> Model model msg -> ( Model model msg, Cmd (Msg msg) )
update config codecs msg model =
    case msg of
        PersistMsg persistMsg ->
            step config codecs persistMsg model

        GotBytes result ->
            case result of
                Ok bytes ->
                    takeMessage config
                        codecs
                        { model | unread = bytes :: model.unread, unreadWidth = model.unreadWidth + Bytes.width bytes }

                Err _ ->
                    -- The host has gone, so we go too.
                    ( model, System.exit )

        TakeMessage ->
            takeMessage config codecs model


step : Persist.Config model msg -> Persist.Codecs model -> Persist.Msg msg -> Model model msg -> ( Model model msg, Cmd (Msg msg) )
step config codecs msg model =
    let
        ( process, cmd ) =
            Persist.step (send model.stdout) config codecs msg model.process
    in
    ( { model | process = process }, Cmd.map PersistMsg cmd )


{-| Gives the program the first message in what has been read, if a whole one is there, and if
not reads more. One message per update, so what the program sends goes out in order.
-}
takeMessage : Persist.Config model msg -> Persist.Codecs model -> Model model msg -> ( Model model msg, Cmd (Msg msg) )
takeMessage config codecs model =
    if model.unreadWidth < model.wanted then
        ( model, read model.stdin )

    else
        let
            unread : Bytes
            unread =
                List.reverse model.unread |> List.map Bytes.Encode.bytes |> Bytes.Encode.sequence |> Bytes.Encode.encode
        in
        case Bytes.Decode.decode decodeHeader unread of
            Just header ->
                let
                    wanted : Int
                    wanted =
                        headerWidth + header.width
                in
                case Bytes.Decode.decode (decodeMessage header.width (model.unreadWidth - wanted)) unread of
                    Just ( message, rest ) ->
                        let
                            next : Model model msg
                            next =
                                { model | unread = [ rest ], unreadWidth = Bytes.width rest, wanted = headerWidth }

                            -- On the event loop's next turn, once what this message made the
                            -- program send is on its way.
                            takeNext : Cmd (Msg msg)
                            takeNext =
                                Process.sleep 0 |> Task.perform (\() -> TakeMessage)
                        in
                        if header.kind == fromHostKind then
                            let
                                ( stepped, cmd ) =
                                    step config codecs (Persist.fromHost config message) next
                            in
                            ( stepped, Cmd.batch [ cmd, takeNext ] )

                        else
                            ( next, takeNext )

                    Nothing ->
                        ( { model | unread = [ unread ], wanted = wanted }, read model.stdin )

            Nothing ->
                ( { model | unread = [ unread ] }, read model.stdin )


read : Stream.Readable Bytes -> Cmd (Msg msg)
read stdin =
    Stream.read stdin |> Task.attempt GotBytes


{-| Sends the effects, as `Effect.toCmd` does on the port. If that fails the host has gone, which
the next read finds out.
-}
send : Stream.Writable Bytes -> List Effect -> Cmd (Persist.Msg msg)
send stdout effects =
    if List.isEmpty effects then
        Cmd.none

    else
        let
            message : Bytes
            message =
                Effect.message effects
        in
        Stream.write
            (Bytes.Encode.sequence
                [ Bytes.Encode.unsignedInt8 toHostKind
                , Bytes.Encode.unsignedInt32 Bytes.LE (Bytes.width message)
                , Bytes.Encode.bytes message
                ]
                |> Bytes.Encode.encode
            )
            stdout
            |> Task.attempt (\_ -> Persist.Collected)


headerWidth : Int
headerWidth =
    5


{-| link.rs's TO\_HOST.
-}
toHostKind : Int
toHostKind =
    1


{-| link.rs's FROM\_HOST.
-}
fromHostKind : Int
fromHostKind =
    3


decodeHeader : Bytes.Decode.Decoder { kind : Int, width : Int }
decodeHeader =
    Bytes.Decode.map2 (\kind width -> { kind = kind, width = width })
        Bytes.Decode.unsignedInt8
        (Bytes.Decode.unsignedInt32 Bytes.LE)


{-| The message after a header, and what comes after it. Fails if that's a negative width.
-}
decodeMessage : Int -> Int -> Bytes.Decode.Decoder ( Bytes, Bytes )
decodeMessage width restWidth =
    if restWidth < 0 then
        Bytes.Decode.fail

    else
        Bytes.Decode.map3 (\_ message rest -> ( message, rest ))
            (Bytes.Decode.bytes headerWidth)
            (Bytes.Decode.bytes width)
            (Bytes.Decode.bytes restWidth)
