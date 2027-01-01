module ProtocolTest exposing (suite)

{-| The Elm side of the messages between Elm and the host, against the examples in
host/protocol/examples.json, which the host's side (host/protocol, `cargo test -p
protocol`) is tested against too. ProtocolExamples has each example with the bytes the
host's own encoder gives it; it is written when the tests run (make elm-tests).
-}

import Audio.SourceId
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Color
import Coord
import Duration
import Effect exposing (Effect)
import Expect
import HostMessage
import Install.Types
import Main
import Network.Types
import Persist
import Pieces
import Postcard
import ProtocolExamples
import Quantity exposing (Quantity(..))
import Sprite
import Test exposing (Test)
import Time
import Units
import Unsafe
import Workers


{-| As LargeData.afterSnapshot gives the names of files.
-}
largeFiles : List String -> Bytes
largeFiles names =
    Bytes.Encode.encode
        (Bytes.Encode.sequence
            (List.concatMap (\name -> [ Bytes.Encode.unsignedInt8 64, Bytes.Encode.string name ]) names)
        )


byteList : List Int -> Bytes
byteList list =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 list))


{-| Each Effect, in the order of examples.json's toHost.
-}
effects : List Effect
effects =
    [ Effect.SetCursor
        { image = { width = 24, height = 38, hotSpot = ( 1, 2 ), fill = ( 1, 3585 ), outline = Just ( 27, 3585 ) }
        , color = Color.rgb255 255 0 0
        , scale = Units.scaleFor (Quantity 2560)
        }
    , Effect.WifiScan
    , Effect.WifiConnect { ssid = Network.Types.stringToSsid "Home", password = Unsafe.wpa2Password "password" |> Just }
    , Effect.WifiDisconnect
    , Effect.Power Effect.PowerOff
    , Effect.Power Effect.Restart
    , Effect.Power (Effect.Sleep { wakeAt = Nothing })
    , Effect.Power (Effect.Sleep { wakeAt = Just (Time.millisToPosix 1796342400000) })
    , Effect.Http
        { id = "weather"
        , method = "GET"
        , url = "https://example.com/a?b=1"
        , headers = [ ( "Accept", "application/json" ) ]
        , body = Effect.noBody
        , timeoutMs = Just (Duration.seconds 30)
        , maxBytes = Nothing
        }
    , Effect.Http
        { id = "post"
        , method = "POST"
        , url = "https://example.com/"
        , headers = []
        , body = Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 [ 123, 125, 0, 255 ]))
        , timeoutMs = Nothing
        , maxBytes = Just 1073741824
        }
    , Effect.ListDir "/sys/block"
    , Effect.ReadFiles { id = "persist", paths = [ "/data/snapshot", "/data/log" ] }
    , Effect.ReadBytes { path = "/dev/sda", offset = 512, length = 512 }
    , Effect.Sha256 { path = "/sys/firmware/initrd", length = Nothing }
    , Effect.Sha256 { path = "/dev/sda", length = Just 1048576 }
    , Effect.WriteSys { path = "/sys/devices/system/cpu/cpufreq/policy0/scaling_governor", text = "performance" }
    , Effect.AppendFile { path = "/data/log", text = "5 12345678 [0,1]\n" }
    , Effect.WriteFile { path = "/data/snapshot-unreadable", data = byteList [ 1, 2, 255 ] }
    , Effect.Log "couldn't read a message from the host"
    , Effect.SwitchReady
    , Effect.ReadSnapshot
    , Effect.WriteSnapshot
        { pieces = [ Pieces.New 0 (byteList [ 0, 1, 255 ]), Pieces.New 200 (byteList []) ]
        , seq = 300
        , large = largeFiles []
        }
    , Effect.WriteSnapshot
        { pieces = [ Pieces.Again 200, Pieces.New 201 (byteList [ 7 ]) ]
        , seq = 1
        , large =
            largeFiles
                [ "4f53cda18c2baa0c0354bb5f9a3ecbe5ed12ab4d8e11ba873c2f11161202b945"
                , "abababababababababababababababababababababababababababababababab"
                ]
        }
    , Effect.ReplayLog { after = 12 }
    , Effect.WebSocketOpen
        { id = Effect.SocketId "ascii-collab"
        , url = "wss://ascii-collab.app/_w"
        , headers = [ ( "Cookie", "sid=abc" ) ]
        }
    , Effect.WebSocketSend { id = Effect.SocketId "ascii-collab", data = byteList [ 2, 1, 0, 255 ] }
    , Effect.WebSocketClose (Effect.SocketId "ascii-collab")
    , Effect.TlsOpen { id = Effect.TlsId "email", host = "imap.fastmail.com", portNumber = 993 }
    , Effect.TlsSend { id = Effect.TlsId "email", data = byteList [ 97, 49, 32, 76, 79, 71, 79, 85, 84, 13, 10 ] }
    , Effect.TlsClose (Effect.TlsId "email")
    , Effect.WriteTexture { left = 3, top = 300, width = 2, pixels = byteList [ 255, 0, 0, 255, 0, 0, 255, 128 ] }
    , Effect.Build
        { modules = [ ( "Main.elm", "module Main exposing (main)\n" ), ( "Code/Types.elm", "" ) ]
        , running = [ ( "Main.elm", "module Main exposing (main)\n" ) ]
        }
    , Effect.ListDisks
    , Effect.Install { disk = "nvme0n1", layout = "3f2a", target = Install.Types.FreeSpace 1048576, keepData = True }
    , Effect.Install { disk = "sda", layout = "", target = Install.Types.InPartition 4, keepData = False }
    , Effect.Install { disk = "vdb", layout = "x", target = Install.Types.WholeDisk, keepData = True }
    , Effect.UpdateInstall { disk = "nvme0n1", layout = "3f2a" }
    , Effect.FollowDeployed
    , Effect.KeyboardLights { capsLock = True }
    , Effect.Async { id = "async 3", job = Workers.SelfTest [ 5 ] }
    , Effect.AsyncDone
        { id = "async 3"
        , answer = byteList [ 1, 2, 255 ]
        , large = largeFiles [ "4f53cda18c2baa0c0354bb5f9a3ecbe5ed12ab4d8e11ba873c2f11161202b945" ]
        }
    , Effect.Audio
        { graph = byteList [ 0 ]
        , sources =
            [ { id = Audio.SourceId.fromInt 300
              , sampleRate = 48000
              , channels = 1
              , samples = byteList [ 1, 0, 255, 255 ]
              }
            ]
        }
    , Effect.AudioSamples { startMs = 1796342400010.5, samples = byteList [ 0, 0, 1, 0 ], more = True }
    , Effect.MountRemovable
    , Effect.ReadFile "/media/sdb1/Songs/Für Elise.mid"
    , Effect.MakeCertificate "syncthing"
    , Effect.TlsOpenPeer
        { id = Effect.TlsId "syncthing-1"
        , host = "192.168.1.5"
        , portNumber = 22000
        , certificate = byteList [ 48, 1 ]
        , key = byteList [ 48, 2, 255 ]
        , protocol = "bep/1.0"
        }
    , Effect.UdpListen 21027
    , Effect.ShowVideos
        [ { video = 3000000000, time = Duration.milliseconds 1234.5, bt709 = True, fullRange = False }
        , { video = 7, time = Duration.milliseconds 0, bt709 = False, fullRange = True }
        ]
    , Effect.ShowVideos []
    , Effect.Microphone True
    , Effect.SoundDriver { older = True }
    , Effect.CapturePointer True
    , Effect.ArrangeDisplays
        [ { display = 33, position = Coord.xy 0 300 }, { display = 34, position = Coord.xy 2560 -20 } ]
    , Effect.MicrophoneCleaned (byteList [ 1, 0, 255, 255 ])
    , Effect.PeerMessagesDone { id = Effect.TlsId "syncthing-1", count = 300 }
    , Effect.JoinParts
        { id = "syncthing-joined-7"
        , parts =
            [ { name = "syncthing-1-0", sha256 = byteList [ 1, 2, 255 ] }
            , { name = "syncthing-1-300", sha256 = byteList [] }
            ]
        }
    , Effect.VideoData
        { video = 7
        , restart = True
        , pictures =
            [ { time = Duration.milliseconds 0, data = byteList [ 0, 0, 0, 1, 101, 136 ] }
            , { time = Duration.milliseconds 33.5, data = byteList [ 0, 0, 0, 1, 65 ] }
            ]
        }
    , Effect.Render
        (\() ->
            [ { display = 33
              , triangles = Sprite.atlasRectangle Color.white (Coord.xy 0 0) (Coord.xy 10 10) ( 4, 3588 )
              }
            , { display = 34, triangles = [] }
            ]
        )
    ]


{-| What the host sends gets read: Persist takes it, or the program reads it without
logging that it couldn't.
-}
readsHostMessage : String -> Expect.Expectation
readsHostMessage hexText =
    case fromHex hexText of
        Nothing ->
            Expect.fail "not hex"

        Just bytes ->
            case HostMessage.decode bytes of
                Nothing ->
                    Expect.fail "HostMessage.decode can't read it"

                Just _ ->
                    -- As it comes on fromHost: not numbered (protocol::from_host_payload).
                    case Maybe.map (Persist.fromHost Main.persistConfig) (fromHex ("00" ++ hexText)) of
                        Just (Persist.AppMsg _ _ msg) ->
                            logs msg |> Expect.equal []

                        Just _ ->
                            Expect.pass

                        Nothing ->
                            Expect.fail "not hex"


logs : Main.Msg -> List String
logs msg =
    Main.persistConfig.update msg Main.persistConfig.init
        |> Tuple.second
        |> List.filterMap
            (\effect ->
                case effect of
                    Effect.Log line ->
                        Just line

                    _ ->
                        Nothing
            )


{-| Bytes as lower-case hex.
-}
hex : Bytes -> Maybe String
hex bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, digits ) ->
                if left == 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (String.concat (List.reverse digits)))

                else
                    Bytes.Decode.unsignedInt8
                        |> Bytes.Decode.map
                            (\byte ->
                                Bytes.Decode.Loop
                                    ( left - 1
                                    , (String.slice (byte // 16) (byte // 16 + 1) hexDigits
                                        ++ String.slice (modBy 16 byte) (modBy 16 byte + 1) hexDigits
                                      )
                                        :: digits
                                    )
                            )
            )
        )
        bytes


fromHex : String -> Maybe Bytes
fromHex text =
    let
        digit : Char -> Maybe Int
        digit c =
            String.indexes (String.fromChar c) hexDigits |> List.head

        bytes : List Char -> Maybe (List Int)
        bytes chars =
            case chars of
                high :: low :: rest ->
                    Maybe.map3 (\h l more -> (h * 16 + l) :: more) (digit high) (digit low) (bytes rest)

                [] ->
                    Just []

                [ _ ] ->
                    Nothing
    in
    bytes (String.toList text)
        |> Maybe.map (\list -> Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 list)))


hexDigits : String
hexDigits =
    "0123456789abcdef"


suite : Test
suite =
    Test.describe "The messages between Elm and the host (host/protocol/examples.json)"
        [ Test.test "every Effect is encoded as the host encodes the examples"
            (\_ ->
                List.map (\effect -> hex (Bytes.Encode.encode (Effect.encode effect))) effects
                    |> Expect.equal (List.map (\( _, bytes ) -> Just bytes) ProtocolExamples.toHost)
            )
        , Test.test "a message is the number of Effects, then each"
            (\_ ->
                Effect.message [ Effect.WifiScan, Effect.Log "a" ]
                    |> hex
                    |> Expect.equal (Just "02020e0161")
            )
        , Test.test "varints: 7 bits a byte, low first; signed ones zigzagged"
            (\_ ->
                [ Postcard.unsigned 0
                , Postcard.unsigned 127
                , Postcard.unsigned 128
                , Postcard.unsigned 300
                , Postcard.unsigned (2 ^ 53 - 1)
                , Postcard.int -1
                , Postcard.int 1
                , Postcard.int -150
                ]
                    |> List.map (\encoder -> Bytes.Encode.encode encoder)
                    |> List.map (\bytes -> ( hex bytes, Bytes.Decode.decode Postcard.decodeUnsigned bytes ))
                    |> Expect.equal
                        [ ( Just "00", Just 0 )
                        , ( Just "7f", Just 127 )
                        , ( Just "8001", Just 128 )
                        , ( Just "ac02", Just 300 )
                        , ( Just "ffffffffffffff0f", Just (2 ^ 53 - 1) )
                        , ( Just "01", Just 1 )
                        , ( Just "02", Just 2 )
                        , ( Just "ab02", Just 299 )
                        ]
            )
        , Test.test "signed varints come back"
            (\_ ->
                [ 0, -1, 1, -150, 1000000, -(2 ^ 52) ]
                    |> List.map (\n -> Bytes.Decode.decode Postcard.decodeInt (Bytes.Encode.encode (Postcard.int n)))
                    |> Expect.equal (List.map Just [ 0, -1, 1, -150, 1000000, -(2 ^ 52) ])
            )
        , Test.describe "every message the host sends is read"
            (List.map (\( json, bytes ) -> Test.test json (\_ -> readsHostMessage bytes)) ProtocolExamples.fromHost)
        , Test.test "a message from the host carries its number in the host's log"
            (\_ ->
                -- Some(300), then Tick at 0.0 (an f64).
                fromHex "01ac02180000000000000000"
                    |> Maybe.map (Persist.fromHost Main.persistConfig)
                    |> Expect.equal
                        (Just
                            (Persist.AppMsg
                                (Just 300)
                                12
                                (Main.persistConfig.fromHost (Ok (HostMessage.Tick (Time.millisToPosix 0))))
                            )
                        )
            )
        , Test.test "a message from the host that can't be read is logged, and nothing else happens"
            (\_ ->
                [ "63", "", "02" ]
                    |> List.filterMap fromHex
                    |> List.map
                        (\bytes ->
                            case Persist.fromHost Main.persistConfig bytes of
                                Persist.AppMsg _ _ msg ->
                                    logs msg

                                _ ->
                                    []
                        )
                    |> Expect.equal
                        [ [ "couldn't read a message from the host: its 1 bytes aren't a HostMessage" ]
                        , [ "couldn't read a message from the host: its 0 bytes aren't a HostMessage" ]
                        , [ "couldn't read a message from the host: its 1 bytes aren't a HostMessage" ]
                        ]
            )
        ]
