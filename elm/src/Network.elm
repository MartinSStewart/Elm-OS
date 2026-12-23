module Network exposing
    ( Network
    , OutMsg(..)
    , WifiDevice(..)
    , WifiNetwork
    , WifiSecurity(..)
    , WifiState(..)
    , WifiStatus
    , WiredLink
    , WiredState(..)
    , gotDevice
    , gotScan
    , gotStatus
    , gotWired
    , init
    , isOnline
    , isWiredConnected
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , passwordId
    , passwordStyle
    , programStarted
    , reconnect
    , typedPassword
    , view
    , windowSizes
    )

{-| The network app (wired Ethernet: plug in a cable; wifi: pick a network, type its
password) and what the host's networking threads (host/init/src/net) tell Elm about the
cards. The ids of its elements are in Network/Types.elm.
-}

import App
import Color exposing (Color)
import Coord exposing (Coord)
import Effect exposing (Effect)
import Keyboard
import Layout
import Network.Ipv4
import Network.Types
import Network.Wpa2Password
import Nonempty exposing (Nonempty(..))
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units


type alias Network =
    { wifiDevice : WifiDevice
    , networks : List WifiNetwork
    , scanning : Bool
    , wifiStatus : WifiStatus
    , wired : List WiredLink -- empty until the host says, and on computers without a wired card
    , selected : Maybe WifiNetwork
    , -- save passwords here for networks that have been connected to before
      savedWifiPasswords : SeqDict Network.Types.Ssid Network.Wpa2Password.Wpa2Password
    , showPassword : Bool
    }


init : Network
init =
    { wifiDevice = Unknown
    , networks = []
    , scanning = True
    , wifiStatus = { state = Idle, ssid = Network.Types.stringToSsid "", ip = Nothing, error = "" }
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
    { ssid : Network.Types.Ssid, signal : Int, security : WifiSecurity }


type WifiState
    = Idle
      -- Idle since the Disconnect button: saved networks aren't joined by themselves.
    | DisconnectedByUser
    | Connecting
    | Dhcp
    | Connected
    | Failed


type alias WifiStatus =
    { state : WifiState, ssid : Network.Types.Ssid, ip : Maybe Network.Ipv4.Ipv4, error : String }


type WiredState
    = WiredNoCable
    | WiredDhcp
    | WiredConnected
    | WiredFailed


type alias WiredLink =
    { name : String, state : WiredState, ip : Maybe Network.Ipv4.Ipv4 }


{-| The id of one of the network app's elements.
-}
uiId : Network.Types.UiId -> UiId
uiId =
    UiId.Network


isWiredConnected : Network -> Bool
isWiredConnected network =
    List.any (\link -> link.state == WiredConnected) network.wired


isOnline : Network -> Bool
isOnline network =
    network.wifiStatus.state == Connected || isWiredConnected network


needsPassword : WifiNetwork -> Bool
needsPassword network =
    network.security /= Open


gotDevice : WifiDevice -> Network -> Network
gotDevice device network =
    { network | wifiDevice = device, scanning = device /= NoCard && network.scanning }


gotScan : List WifiNetwork -> Network -> Network
gotScan networks network =
    { network | networks = networks, scanning = False }


gotStatus : WifiStatus -> Network -> Network
gotStatus status network =
    { network
        | wifiStatus =
            if status.state == Idle && network.wifiStatus.state == DisconnectedByUser then
                -- The host doesn't tell why it is idle.
                { status | state = DisconnectedByUser }

            else
                status
    }


{-| A program starts, as after a restart: saved networks are joined by themselves again.
-}
programStarted : Network -> Network
programStarted network =
    let
        status : WifiStatus
        status =
            network.wifiStatus
    in
    if status.state == DisconnectedByUser then
        { network | wifiStatus = { status | state = Idle } }

    else
        network


{-| The user disconnects. The host then says it is idle, which `gotStatus` takes into account.
-}
disconnect : Network -> Network
disconnect network =
    { network | wifiStatus = { state = DisconnectedByUser, ssid = network.wifiStatus.ssid, ip = Nothing, error = "" } }


gotWired : List WiredLink -> Network -> Network
gotWired links network =
    { network | wired = links }


refresh : Network -> Network
refresh network =
    { network | scanning = True }


{-| Picks the network with this name from the last scan, if it is there.
-}
select : Network.Types.Ssid -> Network -> Maybe Network
select ssid network =
    case List.filter (\n -> n.ssid == ssid) network.networks of
        head :: _ ->
            Just
                { network
                    | selected =
                        if Just ssid == Maybe.map .ssid network.selected then
                            Nothing

                        else
                            Just head
                }

        [] ->
            Nothing


{-| Whether the network picked needs its password typed: it isn't saved.
-}
selectedNeedsPassword : Network -> Bool
selectedNeedsPassword network =
    case network.selected of
        Just selected ->
            needsPassword selected && usablePassword selected.ssid network == Nothing

        Nothing ->
            False


toggleShowPassword : Network -> Network
toggleShowPassword network =
    { network | showPassword = not network.showPassword }


{-| The saved password to join a network with, unless the network has just refused it.
-}
usablePassword : Network.Types.Ssid -> Network -> Maybe Network.Wpa2Password.Wpa2Password
usablePassword ssid network =
    if network.wifiStatus.ssid == ssid && passwordRefused network.wifiStatus then
        Nothing

    else
        SeqDict.get ssid network.savedWifiPasswords


{-| The error is the host's (host/init/src/net/mod.rs).
-}
passwordRefused : WifiStatus -> Bool
passwordRefused status =
    status.state == Failed && String.toLower status.error == "wrong password"


{-| After a scan, while wifi is idle (as after a restart), join the strongest network
there is a saved password for. Also after failing to join a saved network, or losing it
(out of its range, say), but not when its password was refused: that would be tried
again after every scan, every 30 seconds. Nor after the user disconnected.
-}
reconnect : Network -> Maybe ( Network, Effect )
reconnect network =
    let
        known : List ( WifiNetwork, Network.Wpa2Password.Wpa2Password )
        known =
            List.filterMap
                (\n -> SeqDict.get n.ssid network.savedWifiPasswords |> Maybe.map (Tuple.pair n))
                network.networks
                |> List.sortBy (\( n, _ ) -> negate n.signal)

        mayJoin : Bool
        mayJoin =
            case network.wifiStatus.state of
                Idle ->
                    True

                Failed ->
                    usablePassword network.wifiStatus.ssid network /= Nothing

                DisconnectedByUser ->
                    False

                Connecting ->
                    False

                Dhcp ->
                    False

                Connected ->
                    False
    in
    case known of
        ( strongest, password ) :: _ ->
            if mayJoin then
                Just
                    ( { network | wifiStatus = { state = Connecting, ssid = strongest.ssid, ip = Nothing, error = "" } }
                    , Effect.WifiConnect { ssid = strongest.ssid, password = Just password }
                    )

            else
                Nothing

        [] ->
            Nothing


{-| Joins the picked network, with its saved password or else what is typed in the password
box (`passwordText`), which is saved. It asks the host to when there is a password that can
be used, or none is needed.
-}
connect : Maybe String -> Network -> ( Network, List Effect )
connect passwordText network =
    case network.selected of
        Just selected ->
            let
                join : Maybe Network.Wpa2Password.Wpa2Password -> Network -> ( Network, List Effect )
                join password network2 =
                    ( { network2
                        | wifiStatus = { state = Connecting, ssid = selected.ssid, ip = Nothing, error = "" }
                      }
                    , [ Effect.WifiConnect { ssid = selected.ssid, password = password } ]
                    )
            in
            if needsPassword selected then
                case usablePassword selected.ssid network of
                    Just password ->
                        join (Just password) network

                    Nothing ->
                        case Network.Wpa2Password.fromString (Maybe.withDefault "" passwordText) of
                            Ok password ->
                                join
                                    (Just password)
                                    { network
                                        | savedWifiPasswords =
                                            SeqDict.insert selected.ssid password network.savedWifiPasswords
                                    }

                            Err error ->
                                ( { network
                                    | wifiStatus = { state = Failed, ssid = selected.ssid, ip = Nothing, error = error }
                                  }
                                , []
                                )

            else
                join Nothing network

        Nothing ->
            ( network, [] )


{-| `n` times the body text size (16 UI pixels), for widths that should fit some text.
-}
em : Int -> Quantity Int Units.UiPixels
em n =
    Units.ui (16 * n)


sans : Sprite.Font
sans =
    Sprite.Sans Sprite.Regular


bodySize : Sprite.FontSize
bodySize =
    Sprite.Small


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.EighthScreen []


{-| What the network app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- Look for wifi networks.
      Scan
    | Disconnect
    | -- Join a network (the host effects). Wifi is about to go or change networks, so
      -- what needed it (the weather) goes too, unless a cable keeps the computer online.
      Connect (List Effect)
    | -- The password box takes the keys, empty.
      TypePassword
    | LeavePassword


onAppOpen : App.Event Network.Types.UiId -> Network -> ( Network, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


onAppClose : App.Event Network.Types.UiId -> Network -> ( Network, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


onClick : App.Event Network.Types.UiId -> Network.Types.UiId -> Network -> ( Network, OutMsg )
onClick event id model =
    case id of
        Network.Types.RefreshButton ->
            ( refresh model, Scan )

        Network.Types.NetworkButton ssid ->
            case select ssid model of
                Just network ->
                    ( network
                    , if selectedNeedsPassword network then
                        TypePassword

                      else
                        LeavePassword
                    )

                Nothing ->
                    ( model, NoOutMsg )

        Network.Types.PasswordInput ->
            ( model, NoOutMsg )

        Network.Types.ShowPasswordButton ->
            ( toggleShowPassword model, NoOutMsg )

        Network.Types.ConnectButton ->
            connectTyped event model

        Network.Types.NetworkListViewport ->
            ( model, NoOutMsg )

        Network.Types.DisconnectButton ->
            ( disconnect model, Disconnect )

        Network.Types.ForgetButton ->
            case model.selected of
                Just selected ->
                    ( { model | savedWifiPasswords = SeqDict.remove selected.ssid model.savedWifiPasswords }
                    , if isJoined selected.ssid model then
                        NoOutMsg

                      else
                        TypePassword
                    )

                Nothing ->
                    ( model, NoOutMsg )


{-| Whether this is the network wifi is on, or joining.
-}
isJoined : Network.Types.Ssid -> Network -> Bool
isJoined ssid network =
    (network.wifiStatus.ssid == ssid)
        && (case network.wifiStatus.state of
                Idle ->
                    False

                DisconnectedByUser ->
                    False

                Failed ->
                    False

                Connecting ->
                    True

                Dhcp ->
                    True

                Connected ->
                    True
           )


{-| Enter in the password box connects.
-}
onKey : App.Event Network.Types.UiId -> App.KeyPress -> Network -> ( Network, OutMsg )
onKey event press model =
    if event.focus == Just Network.Types.PasswordInput && press.key == Keyboard.Enter && not event.ctrl then
        connectTyped event model

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Network.Types.UiId -> Network.Types.UiId -> Float -> Network -> ( Network, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Network.Types.UiId -> Network.Types.UiId -> String -> Network -> ( Network, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


{-| Connects to the network picked, with the password typed.
-}
connectTyped : App.Event Network.Types.UiId -> Network -> ( Network, OutMsg )
connectTyped event model =
    case connect (typedPassword event) model of
        ( network, [] ) ->
            ( network, NoOutMsg )

        ( network, effects ) ->
            ( network, Connect effects )


{-| What is typed in the password box.
-}
typedPassword : { a | uiState : Ui.UiState UiId } -> Maybe String
typedPassword event =
    Just (Ui.getTextInput passwordId event).current.text


passwordId : UiId
passwordId =
    UiId.Network Network.Types.PasswordInput


{-| `passwordValid`: what is typed in the password box can be a password (WPA's have at
most 63 characters).
-}
view : Bool -> Network -> Coord Units.UiPixels -> Ui.Element UiId
view passwordValid network size =
    App.smallWindow2
        { title = "Network" }
        (rows passwordValid network)
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


small : Ui.Padding
small =
    Ui.padXY 6 3


rows : Bool -> Network -> Ui.TargetSize -> Ui.Element UiId
rows passwordValid model =
    let
        title : String
        title =
            case model.wifiDevice of
                Card name ->
                    "Wifi (" ++ name ++ ")"

                Unknown ->
                    "Wifi"

                NoCard ->
                    "Wifi"

        header : Ui.TargetSize -> Ui.Element UiId
        header =
            case model.wifiDevice of
                Card _ ->
                    Ui.rowFromRight
                        0
                        [ Ui.text2 title
                        , Ui.button2 { id = uiId Network.Types.RefreshButton, pad = small }
                            (Ui.text2
                                (if model.scanning then
                                    "Scanning"

                                 else
                                    "Refresh"
                                )
                            )
                        ]

                Unknown ->
                    Ui.text2 title

                NoCard ->
                    Ui.text2 title

        status : WifiStatus
        status =
            model.wifiStatus

        ssid : String
        ssid =
            Network.Types.ssidToString model.wifiStatus.ssid

        statusLine : Ui.TargetSize -> Ui.Element UiId
        statusLine =
            case model.wifiDevice of
                Unknown ->
                    Ui.text2 "Looking for a wifi card…"

                NoCard ->
                    Ui.text2 "No wifi card found"

                Card _ ->
                    case status.state of
                        Idle ->
                            Ui.text2 "Not connected. Pick a network:"

                        DisconnectedByUser ->
                            Ui.text2 "Disconnected. Pick a network:"

                        Connecting ->
                            Ui.ellipsisText2 { color = Color.textColor, font = sans } ("Joining " ++ ssid ++ "…")

                        Dhcp ->
                            Ui.ellipsisText2 { color = Color.textColor, font = sans } ("Getting an address on " ++ ssid)

                        Connected ->
                            Ui.rowFromRight
                                0
                                [ Ui.colorText2
                                    connectedColor
                                    ("Connected to "
                                        ++ ssid
                                        ++ (case status.ip of
                                                Just ip ->
                                                    ", " ++ Network.Ipv4.toString ip

                                                Nothing ->
                                                    ""
                                           )
                                    )
                                , Ui.button2
                                    { id = uiId Network.Types.DisconnectButton, pad = small }
                                    (Ui.text2 "Disconnect")
                                ]

                        Failed ->
                            Ui.colorText2 Color.errorColor status.error

        networkList : Ui.TargetSize -> Ui.Element UiId
        networkList =
            case model.wifiDevice of
                Card _ ->
                    if List.isEmpty model.networks then
                        Ui.text2
                            (if model.scanning then
                                "Looking for networks…"

                             else
                                "No networks found"
                            )

                    else
                        Ui.viewport2
                            (uiId Network.Types.NetworkListViewport)
                            (Ui.column2 4 (List.map (\network -> networkRow passwordValid model network) model.networks))

                Unknown ->
                    Ui.fixed2 Ui.empty

                NoCard ->
                    Ui.fixed2 Ui.empty
    in
    if model.wifiDevice == NoCard && not (List.isEmpty model.wired) then
        Ui.column2 4 (wiredRows model)

    else
        Ui.columnFromTop
            4
            [ Ui.column2 4 (wiredRows model)
            , header
            , statusLine
            , networkList
            ]


joinRows : Bool -> Network -> Ui.TargetSize -> Ui.Element UiId
joinRows passwordValid model =
    case model.selected of
        Just selected ->
            if isJoined selected.ssid model then
                if SeqDict.member selected.ssid model.savedWifiPasswords then
                    Ui.row2 4 [ forgetButton ]

                else
                    Ui.fixed2 Ui.empty

            else if selected.security == Enterprise || selected.security == Wep || selected.security == Wpa3 then
                Ui.colorText2 Color.errorColor "That kind of network isn't supported yet"

            else
                Ui.column2
                    4
                    [ if selectedNeedsPassword model then
                        Ui.row
                            6
                            [ -- lined up with the text in the box, which is inset by its pad
                              Ui.el { pad = Ui.padXY 0 4, style = Ui.NoBorderOrFill } (Ui.text "Password")
                            , passwordInput passwordValid model
                            , Ui.button { id = uiId Network.Types.ShowPasswordButton, pad = small }
                                (Ui.text
                                    (if model.showPassword then
                                        "Hide"

                                     else
                                        "Show"
                                    )
                                )
                            ]
                            |> Ui.fixed2

                      else
                        Ui.fixed2 Ui.empty
                    , Ui.row2
                        4
                        (Ui.button2 { id = uiId Network.Types.ConnectButton, pad = small } (Ui.text2 "Connect")
                            :: (if needsPassword selected && not (selectedNeedsPassword model) then
                                    [ forgetButton ]

                                else
                                    []
                               )
                        )
                    ]

        Nothing ->
            Ui.fixed2 Ui.empty


forgetButton : Ui.TargetSize -> Ui.Element UiId
forgetButton =
    Ui.button2 { id = uiId Network.Types.ForgetButton, pad = small } (Ui.text2 "Forget password")


{-| The password box: town-collab's text input, showing dots unless "Show" is on.
-}
passwordStyle : Network -> TextInput.Style
passwordStyle model =
    { font = sans, fontSize = bodySize, width = em 14, masked = not model.showPassword }


passwordInput : Bool -> Network -> Ui.Element UiId
passwordInput passwordValid model =
    Ui.textInput
        { id = uiId Network.Types.PasswordInput
        , style = passwordStyle model
        , isValid = passwordValid
        }


{-| Two lines for each wired card: its name, and whether it has a cable and an address.
-}
wiredRows : Network -> List (Ui.TargetSize -> Ui.Element UiId)
wiredRows model =
    let
        link : WiredLink -> List (Ui.TargetSize -> Ui.Element id)
        link l =
            [ Ui.text2 ("Wired (" ++ l.name ++ ")")
            , case l.state of
                WiredNoCable ->
                    Ui.text2 "No cable plugged in"

                WiredDhcp ->
                    Ui.text2 "Getting an address…"

                WiredConnected ->
                    Ui.ellipsisText2
                        { color = connectedColor, font = sans }
                        (case l.ip of
                            Just ip ->
                                "Connected, " ++ Network.Ipv4.toString ip

                            Nothing ->
                                "Connected"
                        )

                WiredFailed ->
                    Ui.colorText2 Color.errorColor "Cable plugged in, but no address from the network (DHCP)"
            ]

        divider : Ui.TargetSize -> Ui.Element id
        divider target =
            let
                width : Quantity Int Units.UiPixels
                width =
                    Units.ui (Maybe.withDefault 0 target.width)
            in
            Ui.triangles
                { size = ( width, Units.ui 6 )
                , triangles =
                    Sprite.rectangle
                        Color.outlineColor
                        { topLeft = Coord.origin, bottomRight = Coord.xy 99999 99999 }
                        (Coord.xy 0 2)
                        ( width, Units.ui 2 )
                }
    in
    case model.wired of
        [] ->
            []

        links ->
            List.concatMap link links
                ++ (if model.wifiDevice == NoCard then
                        []

                    else
                        [ divider ]
                   )


connectedColor : Color
connectedColor =
    Color.successColor


networkRow : Bool -> Network -> WifiNetwork -> Ui.TargetSize -> Ui.Element UiId
networkRow passwordValid model network =
    let
        connectedHere =
            model.wifiStatus.ssid == network.ssid && model.wifiStatus.state == Connected

        label =
            if connectedHere then
                "connected"

            else if usablePassword network.ssid model /= Nothing then
                "saved"

            else
                case network.security of
                    Open ->
                        "open"

                    Wpa ->
                        "locked"

                    Enterprise ->
                        "802.1X"

                    Wep ->
                        "WEP"

                    Wpa3 ->
                        "WPA3"
    in
    Ui.column2
        0
        [ Ui.selectableButton2 { id = uiId (Network.Types.NetworkButton network.ssid), pad = Ui.padXY 4 2 }
            (Maybe.map .ssid model.selected == Just network.ssid)
            (Ui.rowFromLeft
                6
                [ Ui.fixed2 (signalBars network.signal)
                , Ui.rowFromRight 6
                    [ Ui.ellipsisText2
                        { color = Color.textColor, font = sans }
                        (Network.Types.ssidToString network.ssid)
                    , Ui.fixed2 (Ui.right { width = em 5 } (Ui.text label))
                    ]
                ]
            )
        , case model.selected of
            Just selected ->
                if selected.ssid == network.ssid then
                    Ui.el2 { pad = Ui.padXY 8 4, style = Ui.NoBorderOrFill } (joinRows passwordValid model)

                else
                    Ui.fixed2 Ui.empty

            Nothing ->
                Ui.fixed2 Ui.empty
        ]


{-| Four bars, filled by signal strength in dBm.
-}
signalBars : Int -> Ui.Element id
signalBars dbm =
    let
        filled =
            if dbm >= -55 then
                4

            else if dbm >= -65 then
                3

            else if dbm >= -75 then
                2

            else
                1

        bar i =
            let
                h =
                    4 + 4 * i
            in
            Sprite.rectangle
                (if i < filled then
                    Color.textColor

                 else
                    Color.outlineColor
                )
                { topLeft = Coord.origin, bottomRight = Coord.xy 99999 99999 }
                (Coord.xy (i * 4) (18 - h))
                (Coord.xy 3 h)
    in
    Ui.triangles { size = Coord.xy 16 18, triangles = List.concatMap bar (List.range 0 3) }
