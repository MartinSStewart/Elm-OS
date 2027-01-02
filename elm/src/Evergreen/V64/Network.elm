module Evergreen.V64.Network exposing (..)

{-| The network app (wired Ethernet: plug in a cable; wifi: pick a network, type its
password) and what the host's networking threads (host/init/src/net) tell Elm about the
cards. The ids of its elements are in Network/Types.elm.
-}

import Evergreen.V29.Network.Ipv4
import Evergreen.V29.Network.Wpa2Password
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V63.Effect
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.Network.Types
import Evergreen.V64.Sprite
import Evergreen.V64.TextInput
import Evergreen.V64.Ui
import Evergreen.V64.UiId exposing (UiId)
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)


type alias Network =
    { wifiDevice : WifiDevice
    , networks : List WifiNetwork
    , scanning : Bool
    , wifiStatus : WifiStatus
    , wired : List WiredLink -- empty until the host says, and on computers without a wired card
    , selected : Maybe WifiNetwork
    , -- save passwords here for networks that have been connected to before
      savedWifiPasswords : SeqDict Evergreen.V64.Network.Types.Ssid Evergreen.V29.Network.Wpa2Password.Wpa2Password
    , showPassword : Bool
    }


init : Network
init =
    { wifiDevice = Unknown
    , networks = []
    , scanning = True
    , wifiStatus = { state = Idle, ssid = Evergreen.V64.Network.Types.stringToSsid "", ip = Nothing, error = "" }
    , wired = []
    , selected = Nothing
    , savedWifiPasswords = SeqDict.empty
    , showPassword = False
    }


type WifiDevice
    = Unknown
    | NoCard
    | Card String


type WifiSecurity
    = Open
    | Wpa
    | Enterprise
    | Wep
    | Wpa3 -- WPA3 only: wpa_supplicant is built without the crypto it needs (see Makefile)


type alias WifiNetwork =
    { ssid : Evergreen.V64.Network.Types.Ssid, signal : Int, security : WifiSecurity }


type WifiState
    = Idle
      -- Idle since the Disconnect button: saved networks aren't joined by themselves.
    | DisconnectedByUser
    | Connecting
    | Dhcp
    | Connected
    | Failed


type alias WifiStatus =
    { state : WifiState
    , ssid : Evergreen.V64.Network.Types.Ssid
    , ip : Maybe Evergreen.V29.Network.Ipv4.Ipv4
    , error : String
    }


type WiredState
    = WiredNoCable
    | WiredDhcp
    | WiredConnected
    | WiredFailed


type alias WiredLink =
    { name : String, state : WiredState, ip : Maybe Evergreen.V29.Network.Ipv4.Ipv4 }
