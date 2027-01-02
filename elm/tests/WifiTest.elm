module WifiTest exposing (suite)

{-| Joining a wifi network again by itself, with the password saved when the user
joined it (Network.reconnect, Network.gotStatus).
-}

import Effect exposing (Effect)
import Expect
import HostMessage
import Main
import Network exposing (Network)
import Network.Types
import Network.Wpa2Password
import SeqDict
import Test exposing (Test)
import TestEvent
import Unsafe


run : List HostMessage.ToElm -> Main.Model -> ( Main.Model, List Effect )
run messages model =
    List.foldl
        (\message ( m, effects ) ->
            Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) m
                |> Tuple.mapSecond (\more -> effects ++ more)
        )
        ( model, [] )
        messages


connects : List Effect -> List String
connects effects =
    List.filterMap
        (\effect ->
            case effect of
                Effect.WifiConnect { ssid, password } ->
                    Just
                        (Network.Types.ssidToString ssid
                            ++ " "
                            ++ (case password of
                                    Just password2 ->
                                        Network.Wpa2Password.toString password2

                                    Nothing ->
                                        ""
                               )
                        )

                _ ->
                    Nothing
        )
        effects


saved : Main.Model
saved =
    let
        init : Main.Model
        init =
            Main.persistConfig.init

        network : Network
        network =
            init.network
    in
    { init
        | network =
            { network
                | savedWifiPasswords =
                    SeqDict.fromList
                        [ ( Network.Types.stringToSsid "Home", Unsafe.wpa2Password "password" ) ]
            }
    }


scan : HostMessage.ToElm
scan =
    HostMessage.WifiScan
        [ { ssid = Network.Types.stringToSsid "Other", signal = -30, security = Network.Wpa }
        , { ssid = Network.Types.stringToSsid "Cafe", signal = -70, security = Network.Open }
        , { ssid = Network.Types.stringToSsid "Home", signal = -40, security = Network.Wpa }
        ]


status : Network.WifiState -> String -> HostMessage.ToElm
status state ssid =
    HostMessage.WifiStatus { state = state, ssid = Network.Types.stringToSsid ssid, ip = Nothing, error = "" }


refused : String -> HostMessage.ToElm
refused ssid =
    HostMessage.WifiStatus
        { state = Network.Failed, ssid = Network.Types.stringToSsid ssid, ip = Nothing, error = "Wrong password" }


home : Network.Types.Ssid
home =
    Network.Types.stringToSsid "Home"


suite : Test
suite =
    Test.describe "Wifi"
        [ Test.test "while idle, a scan with saved networks joins the strongest of them"
            (\_ ->
                run [ status Network.Idle "", scan ] saved
                    |> Tuple.second
                    |> connects
                    |> Expect.equal [ "Home password" ]
            )
        , Test.test "after losing a saved network, a scan joins again"
            (\_ ->
                run [ status Network.Failed "Home", scan ] saved
                    |> Tuple.second
                    |> connects
                    |> Expect.equal [ "Home password" ]
            )
        , Test.test "after a saved password was refused, scans don't try it again"
            (\_ ->
                run [ refused "Home", scan ] saved
                    |> Tuple.second
                    |> connects
                    |> Expect.equal []
            )
        , Test.test "after failing to join a network that isn't saved, scans don't join another"
            (\_ ->
                run [ status Network.Failed "Cafe", scan ] saved
                    |> Tuple.second
                    |> connects
                    |> Expect.equal []
            )
        , Test.test "after Disconnect, scans don't join again, until a program starts"
            (\_ ->
                let
                    disconnected : Network
                    disconnected =
                        saved.network
                            |> Network.gotStatus { state = Network.Connected, ssid = home, ip = Nothing, error = "" }
                            |> Network.onClick TestEvent.event Network.Types.DisconnectButton
                            |> Tuple.first
                            |> Network.gotStatus
                                { state = Network.Idle, ssid = Network.Types.stringToSsid "", ip = Nothing, error = "" }
                            |> Network.gotScan [ { ssid = home, signal = -40, security = Network.Wpa } ]
                in
                [ disconnected, Network.programStarted disconnected ]
                    |> List.map (\network -> Network.reconnect network /= Nothing)
                    |> Expect.equal [ False, True ]
            )
        , Test.test "picking the network it is on doesn't forget its password"
            (\_ ->
                run [ status Network.Connected "Home", scan ] saved
                    |> Tuple.first
                    |> .network
                    |> Network.onClick TestEvent.event (Network.Types.NetworkButton home)
                    |> Tuple.first
                    |> Network.gotStatus { state = Network.Connected, ssid = home, ip = Nothing, error = "" }
                    |> .savedWifiPasswords
                    |> SeqDict.member home
                    |> Expect.equal True
            )
        , Test.test "a saved network is joined without typing its password"
            (\_ ->
                run [ status Network.Idle "" ] saved
                    |> Tuple.first
                    |> .network
                    |> Network.gotScan [ { ssid = home, signal = -40, security = Network.Wpa } ]
                    |> Network.onClick TestEvent.event (Network.Types.NetworkButton home)
                    |> Tuple.first
                    |> Network.onClick TestEvent.event Network.Types.ConnectButton
                    |> Tuple.second
                    |> Expect.equal
                        (Network.Connect
                            [ Effect.WifiConnect { ssid = home, password = Just (Unsafe.wpa2Password "password") } ]
                        )
            )
        , Test.test "while connected, scans don't join anything"
            (\_ ->
                run [ status Network.Connected "Cafe", scan ] saved
                    |> Tuple.second
                    |> connects
                    |> Expect.equal []
            )
        , Test.test "without saved networks, nothing is joined"
            (\_ ->
                run [ status Network.Idle "", scan ] Main.persistConfig.init
                    |> Tuple.second
                    |> connects
                    |> Expect.equal []
            )
        ]
