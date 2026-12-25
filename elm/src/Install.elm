module Install exposing
    ( Choice(..)
    , Model
    , OutMsg(..)
    , audio
    , disksListed
    , fromUsbStick
    , init
    , neverListed
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , programStarted
    , sizeText
    , statusUpdate
    , testFact
    , view
    , windowSizes
    )

{-| Installs Elm OS on one of the computer's disks, so it starts from there instead of
the USB stick (host/init/src/install.rs does the writing).

The app lists the disks with their partitions and free space. You pick free space, a
partition to erase, or a whole disk; the host makes Elm OS's own partitions there and
leaves the rest of the disk as it is. A disk Elm OS is already installed on can be
updated instead, which keeps its data. Nothing is written until you confirm.

-}

import App
import Color exposing (Color)
import Coord exposing (Coord)
import Effect exposing (Effect)
import Install.Types
import Json.Encode
import Layout
import Nonempty exposing (Nonempty(..))
import Sprite
import Ui
import UiId exposing (UiId)
import Units


type alias Model =
    { -- Nothing until the host has listed them.
      disks : Maybe (List Install.Types.Disk)
    , chosen : Maybe Choice
    , keepData : Bool
    , confirming : Bool
    , -- Of the install going on, or the last one.
      status : Maybe Install.Types.Status
    }


type Choice
    = InstallOn String Install.Types.Target
    | UpdateOn String


init : Model
init =
    { disks = Nothing
    , chosen = Nothing
    , keepData = True
    , confirming = False
    , status = Nothing
    }


uiId : Install.Types.UiId -> UiId
uiId =
    UiId.Install


{-| The space Elm OS needs at least. The host checks exactly (its tools partition can be
bigger); this only greys out what is clearly too small.
-}
minimumBytes : Int
minimumBytes =
    2304 * 1024 * 1024


{-| What the Install app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | Host (List Effect)


{-| The window opened: list the disks again.
-}
onAppOpen : App.Event Install.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, Host [ Effect.ListDisks ] )


{-| The window closed: an install waiting to be confirmed is not.
-}
onAppClose : App.Event Install.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | confirming = False }, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event Install.Types.UiId -> Install.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id model =
    case click id model of
        ( clicked, [] ) ->
            ( clicked, NoOutMsg )

        ( clicked, effects ) ->
            ( clicked, Host effects )


onKey : App.Event Install.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Install.Types.UiId -> Install.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Install.Types.UiId -> Install.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


click : Install.Types.UiId -> Model -> ( Model, List Effect )
click id model =
    case id of
        Install.Types.RefreshButton ->
            ( { model | confirming = False }, [ Effect.ListDisks ] )

        Install.Types.RegionButton disk start ->
            ( choose disk (regionTarget disk start model) model, [] )

        Install.Types.WholeDiskButton disk ->
            ( choose disk (Just (InstallOn disk Install.Types.WholeDisk)) model, [] )

        Install.Types.UpdateButton disk ->
            ( choose disk (Just (UpdateOn disk)) model, [] )

        Install.Types.KeepDataButton ->
            ( { model | keepData = not model.keepData }, [] )

        Install.Types.InstallButton ->
            ( { model | confirming = model.chosen /= Nothing }, [] )

        Install.Types.CancelButton ->
            ( { model | confirming = False }, [] )

        Install.Types.ConfirmButton ->
            -- Only from the "Are you sure?" view.
            case ( model.confirming, model.chosen, Maybe.andThen (chosenDisk model) model.chosen ) of
                ( True, Just choice, Just disk ) ->
                    ( { model | confirming = False, status = Just (Install.Types.Running { step = "Starting", done = 0 }) }
                    , [ case choice of
                            InstallOn _ target ->
                                Effect.Install { disk = disk.name, layout = disk.layout, target = target, keepData = model.keepData }

                            UpdateOn _ ->
                                Effect.UpdateInstall { disk = disk.name, layout = disk.layout }
                      ]
                    )

                _ ->
                    ( { model | confirming = False }, [] )

        Install.Types.DoneButton ->
            ( { model | status = Nothing, chosen = Nothing }, [ Effect.ListDisks ] )

        Install.Types.RestartButton ->
            ( model, [ Effect.Power Effect.Restart ] )

        Install.Types.ListViewport ->
            ( model, [] )

        Install.Types.AppFrame ->
            ( model, [] )


choose : String -> Maybe Choice -> Model -> Model
choose disk choice model =
    case findDisk disk model of
        Just _ ->
            { model | chosen = choice, confirming = False }

        Nothing ->
            model


regionTarget : String -> Int -> Model -> Maybe Choice
regionTarget diskName start model =
    findDisk diskName model
        |> Maybe.andThen (\disk -> List.filter (\r -> r.start == start) disk.regions |> List.head)
        |> Maybe.map
            (\region ->
                case region.partition of
                    Just partition ->
                        InstallOn diskName (Install.Types.InPartition partition.number)

                    Nothing ->
                        InstallOn diskName (Install.Types.FreeSpace region.start)
            )


findDisk : String -> Model -> Maybe Install.Types.Disk
findDisk name model =
    Maybe.withDefault [] model.disks |> List.filter (\d -> d.name == name) |> List.head


chosenDisk : Model -> Choice -> Maybe Install.Types.Disk
chosenDisk model choice =
    case choice of
        InstallOn disk _ ->
            findDisk disk model

        UpdateOn disk ->
            findDisk disk model


{-| Whether Elm OS started from a USB stick: only then is there an Install app, since
installing copies what Elm OS started from (and an installed Elm OS has nothing to
install). Known once the disks are listed, which Main asks for as each program starts.
-}
fromUsbStick : Model -> Bool
fromUsbStick model =
    List.any (\disk -> disk.booted && disk.usb) (Maybe.withDefault [] model.disks)


{-| The host listed the disks: a choice on a disk that changed (or went) is dropped, and
Main closes the app unless Elm OS started from a USB stick (`fromUsbStick`).
-}
disksListed : List Install.Types.Disk -> Model -> Model
disksListed disks model =
    let
        stillThere : Install.Types.Disk -> Bool
        stillThere old =
            List.any (\new -> new.name == old.name && new.layout == old.layout) disks
    in
    { model
        | disks = Just disks
        , chosen =
            case Maybe.andThen (chosenDisk model) model.chosen of
                Just old ->
                    if stillThere old then
                        model.chosen

                    else
                        Nothing

                Nothing ->
                    Nothing
        , confirming = False
    }


{-| Whether the disks were never listed in this Model: it is new (see `Main`, which then
opens the app if Elm OS started from a USB stick).
-}
neverListed : Model -> Bool
neverListed model =
    model.disks == Nothing


{-| A program starts: an install that was going on is no more (the computer restarted, or
this is the disk it was installed on, whose data was copied part way through), and the
disks may have changed: choose again. The disks listed before may be another computer's
(the stick's data goes wherever the stick goes), so they are forgotten too (empty, not
`Nothing`: see `neverListed`); `Main` lists them again.
-}
programStarted : Model -> Model
programStarted model =
    { model
        | disks = Maybe.map (\_ -> []) model.disks
        , status =
            case model.status of
                Just (Install.Types.Running _) ->
                    Nothing

                Just (Install.Types.Failed _) ->
                    model.status

                Just (Install.Types.Installed _) ->
                    model.status

                Nothing ->
                    Nothing
        , chosen = Nothing
        , confirming = False
    }


statusUpdate : Install.Types.Status -> Model -> Model
statusUpdate status model =
    { model | status = Just status }


{-| Whether the person may pick this region.
-}
canPick : Install.Types.Disk -> Install.Types.Region -> Bool
canPick disk region =
    not disk.busy
        && (disk.table == Install.Types.Gpt || disk.table == Install.Types.NoTable)
        && region.bytes
        >= minimumBytes
        && (case region.partition of
                Just partition ->
                    partition.contents /= Install.Types.EfiSystem

                Nothing ->
                    True
           )



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen []


view : Model -> Coord Units.UiPixels -> Ui.Element UiId
view model size =
    App.smallWindow2
        { id = UiId.Install Install.Types.AppFrame, title = "Install Elm OS" }
        (body model)
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


small : Ui.Padding
small =
    Ui.padXY 6 3


button : Install.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
button id label =
    Ui.button2 { id = uiId id, pad = small } (Ui.text2 label)


{-| A button that erases something: red, as the toolbar's to power off is.
-}
dangerButton : Install.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
dangerButton id label =
    Ui.customButton2
        { id = uiId id
        , pad = small
        , inFront = []
        , style = Ui.BorderAndFill { borderWidth = 2, borderColor = Color.outlineColor, fillColor = Color.dangerColor }
        , borderAndFillFocus = Ui.defaultButtonBorderAndFillFocus
        }
        (Ui.text2 label)


wrapped : String -> Ui.TargetSize -> Ui.Element UiId
wrapped =
    wrappedColor Color.textColor


wrappedColor : Color -> String -> Ui.TargetSize -> Ui.Element UiId
wrappedColor color text target =
    Ui.customTextWrapped
        Sprite.Small
        (Units.ui (Maybe.withDefault 600 target.width))
        [ { text = text, color = color, font = App.sans, decorations = [], link = Nothing } ]


body : Model -> Ui.TargetSize -> Ui.Element UiId
body model =
    case model.status of
        Just (Install.Types.Running { step, done }) ->
            Ui.column2 8
                [ wrapped ("Installing: " ++ step ++ " (" ++ String.fromInt (round (done * 100)) ++ "%)")
                , progressBar done
                , wrappedColor Color.dimTextColor "Don't turn the computer off until it's done."

                -- In case the computer restarted part way, so no more news of it comes.
                , button Install.Types.DoneButton "Hide"
                ]

        Just (Install.Types.Failed { step, message, wrote }) ->
            Ui.column2 8
                [ wrappedColor Color.errorColor ("It stopped at \"" ++ step ++ "\": " ++ message)
                , wrapped
                    (if wrote then
                        "The disk was partly written, so what was picked is now unusable. Nothing else on the disk was changed. You can install again."

                     else
                        "Nothing was written to the disk."
                    )
                , button Install.Types.DoneButton "Back"
                ]

        Just (Install.Types.Installed { grub }) ->
            Ui.column2 8
                [ Ui.colorText2 Color.successColor "Elm OS is installed."
                , wrapped
                    "Restart to start Elm OS from the disk, which is now first in the computer's boot order. If it starts from the USB stick again, take the stick out and restart. If another system starts instead, pick \"Elm OS\" in the computer's boot menu (a key such as F12, F11, F8 or Esc as it starts)."
                , wrapped
                    "To start Elm OS from Linux Mint's GRUB menu instead, add these lines to the end of /etc/grub.d/40_custom in Mint, then run sudo update-grub:"
                , Ui.fixed2 (Ui.column 0 (List.map (\line -> Ui.monoText (String.replace "\t" "    " line)) (String.lines grub)))
                , Ui.fixed2
                    (Ui.row 8
                        [ Ui.button { id = uiId Install.Types.RestartButton, pad = small } (Ui.text "Restart")
                        , Ui.button { id = uiId Install.Types.DoneButton, pad = small } (Ui.text "Done")
                        ]
                    )
                ]

        Nothing ->
            if model.confirming then
                confirmView model

            else
                pickView model


{-| How far through it is, 0 to 1.
-}
progressBar : Float -> Ui.TargetSize -> Ui.Element UiId
progressBar done target =
    let
        width : Int
        width =
            Maybe.withDefault 600 target.width

        bar : Color -> Int -> List (Sprite.Triangle Units.UiPixels)
        bar color barWidth =
            Sprite.rectangle color
                { topLeft = Coord.origin, bottomRight = Coord.xy 99999 99999 }
                Coord.origin
                (Coord.xy barWidth 12)
    in
    Ui.triangles
        { size = Coord.xy width 12
        , triangles = bar Color.fillColor3 width ++ bar Color.successColor (round (clamp 0 1 done * toFloat width))
        }


pickView : Model -> Ui.TargetSize -> Ui.Element UiId
pickView model =
    Ui.columnFromTop 8
        [ Ui.rowFromRight 8
            [ wrapped "Pick where Elm OS goes. Only what you pick is erased; it makes its own partitions there."
            , button Install.Types.RefreshButton "Refresh"
            ]
        , Ui.columnFromBottom 8
            [ case model.disks of
                Nothing ->
                    Ui.text2 "Looking at the disks…"

                Just [] ->
                    Ui.text2 "There are no disks."

                Just disks ->
                    Ui.viewport2 (uiId Install.Types.ListViewport)
                        (Ui.column2 12 (List.map (\disk -> diskView model disk) disks))
            , choiceView model
            ]
        ]


diskView : Model -> Install.Types.Disk -> Ui.TargetSize -> Ui.Element UiId
diskView model disk =
    let
        title : String
        title =
            String.join " · "
                (List.filter (\part -> part /= "")
                    [ disk.name, disk.model, sizeText disk.bytes ]
                )
                ++ (if disk.booted then
                        " (Elm OS is running from it)"

                    else if disk.busy then
                        " (in use)"

                    else if disk.usb then
                        " (USB)"

                    else
                        ""
                   )

        note : List (Ui.TargetSize -> Ui.Element UiId)
        note =
            case disk.table of
                Install.Types.Mbr ->
                    if disk.busy then
                        []

                    else
                        [ wrappedColor Color.dimTextColor "Its partition table is the old (MBR) kind: Elm OS can only go on the whole disk." ]

                Install.Types.Gpt ->
                    []

                Install.Types.NoTable ->
                    []

        actions : List (Ui.TargetSize -> Ui.Element UiId)
        actions =
            if disk.busy then
                []

            else
                [ Ui.row2 8
                    (Ui.selectableButton2
                        { id = uiId (Install.Types.WholeDiskButton disk.name), pad = small }
                        (model.chosen == Just (InstallOn disk.name Install.Types.WholeDisk))
                        (Ui.text2 "The whole disk")
                        :: (if disk.installed then
                                [ Ui.selectableButton2
                                    { id = uiId (Install.Types.UpdateButton disk.name), pad = small }
                                    (model.chosen == Just (UpdateOn disk.name))
                                    (Ui.text2 "Update the Elm OS on it")
                                ]

                            else
                                []
                           )
                    )
                ]
    in
    Ui.column2 4
        (Ui.fixed2 (App.heading title)
            :: note
            ++ List.map (\region -> regionView model disk region) disk.regions
            ++ actions
        )


regionView : Model -> Install.Types.Disk -> Install.Types.Region -> Ui.TargetSize -> Ui.Element UiId
regionView model disk region =
    let
        label : String
        label =
            regionText region

        selected : Bool
        selected =
            regionTarget disk.name region.start model == model.chosen && model.chosen /= Nothing
    in
    if canPick disk region then
        Ui.selectableButton2 { id = uiId (Install.Types.RegionButton disk.name region.start), pad = small } selected (Ui.text2 label)

    else
        Ui.el2 { pad = small, style = Ui.NoBorderOrFill } (Ui.colorText2 Color.dimTextColor label)


regionText : Install.Types.Region -> String
regionText region =
    case region.partition of
        Just partition ->
            "Partition "
                ++ String.fromInt partition.number
                ++ (if String.isEmpty partition.name then
                        ""

                    else
                        " \"" ++ partition.name ++ "\""
                   )
                ++ " · "
                ++ contentsText partition.contents
                ++ " · "
                ++ sizeText region.bytes

        Nothing ->
            "Free space · " ++ sizeText region.bytes


contentsText : Install.Types.Contents -> String
contentsText contents =
    case contents of
        Install.Types.EfiSystem ->
            "EFI system partition (other systems start from it)"

        Install.Types.Ntfs ->
            "Windows files (NTFS)"

        Install.Types.BitLocker ->
            "Windows, encrypted (BitLocker)"

        Install.Types.Ext4 ->
            "Linux files (ext4)"

        Install.Types.Btrfs ->
            "Linux files (btrfs)"

        Install.Types.Fat ->
            "FAT"

        Install.Types.Swap ->
            "Linux swap"

        Install.Types.Luks ->
            "Linux, encrypted (LUKS)"

        Install.Types.MicrosoftReserved ->
            "Windows reserved"

        Install.Types.WindowsRecovery ->
            "Windows recovery"

        Install.Types.ElmOsData ->
            "Elm OS data"

        Install.Types.ElmOsTools ->
            "Elm OS tools"

        Install.Types.Empty ->
            "empty"

        Install.Types.Other ->
            "unknown contents"


{-| In gigabytes (1000^3 bytes, as disks are sold), or megabytes below one.
-}
sizeText : Int -> String
sizeText bytes =
    let
        oneDecimal : Float -> String
        oneDecimal x =
            String.fromFloat (toFloat (round (x * 10)) / 10)
    in
    if bytes >= 1000 * 1000 * 1000 * 1000 then
        oneDecimal (toFloat bytes / 1.0e12) ++ " TB"

    else if bytes >= 1000 * 1000 * 1000 then
        oneDecimal (toFloat bytes / 1.0e9) ++ " GB"

    else
        String.fromInt (round (toFloat bytes / 1.0e6)) ++ " MB"


{-| What the choice erases, in words.
-}
erases : Model -> Choice -> String
erases model choice =
    case ( choice, Maybe.andThen (chosenDisk model) model.chosen ) of
        ( InstallOn _ (Install.Types.FreeSpace _), _ ) ->
            "Nothing is erased: Elm OS goes in the free space."

        ( InstallOn _ (Install.Types.InPartition number), Just disk ) ->
            "This ERASES partition "
                ++ String.fromInt number
                ++ (case List.filter (\r -> Maybe.map .number r.partition == Just number) disk.regions of
                        region :: _ ->
                            " (" ++ regionText region ++ ")"

                        [] ->
                            ""
                   )
                ++ " on "
                ++ disk.name
                ++ ". Everything else stays."

        ( InstallOn _ Install.Types.WholeDisk, Just disk ) ->
            "This ERASES EVERYTHING on "
                ++ disk.name
                ++ " ("
                ++ String.join ", " (List.filterMap (\r -> Maybe.map (\_ -> regionText r) r.partition) disk.regions)
                ++ ")."

        ( UpdateOn _, Just disk ) ->
            "This replaces the Elm OS on " ++ disk.name ++ " with this one, keeping its data."

        ( _, Nothing ) ->
            ""


choiceView : Model -> Ui.TargetSize -> Ui.Element UiId
choiceView model =
    case model.chosen of
        Nothing ->
            Ui.fixed2 Ui.empty

        Just choice ->
            Ui.column2 6
                [ wrapped (erases model choice)
                , Ui.row2 8
                    ((case choice of
                        InstallOn _ _ ->
                            [ Ui.checkbox { id = uiId Install.Types.KeepDataButton, pad = small, isChecked = model.keepData } (Ui.text "Take my data along")
                                |> Ui.fixed2
                            ]

                        UpdateOn _ ->
                            []
                     )
                        ++ [ button Install.Types.InstallButton
                                (case choice of
                                    InstallOn _ _ ->
                                        "Install…"

                                    UpdateOn _ ->
                                        "Update…"
                                )
                           ]
                    )
                ]


confirmView : Model -> Ui.TargetSize -> Ui.Element UiId
confirmView model =
    case model.chosen of
        Just choice ->
            Ui.column2 8
                [ Ui.fixed2 (App.heading "Are you sure?")
                , wrapped (erases model choice)
                , case choice of
                    InstallOn _ _ ->
                        wrapped
                            (if model.keepData then
                                "Your data (apps' state, builds) is copied along. What you do after this stays on the USB stick."

                             else
                                "Elm OS starts fresh there, without your data."
                            )

                    UpdateOn _ ->
                        Ui.fixed2 Ui.empty
                , Ui.row2 8
                    [ case choice of
                        InstallOn _ (Install.Types.FreeSpace _) ->
                            button Install.Types.ConfirmButton "Yes, install"

                        InstallOn _ _ ->
                            dangerButton Install.Types.ConfirmButton "Yes, erase and install"

                        UpdateOn _ ->
                            button Install.Types.ConfirmButton "Yes, update"
                    , button Install.Types.CancelButton "Cancel"
                    ]
                ]

        Nothing ->
            Ui.fixed2 Ui.empty


{-| For the QEMU tests: where the install is.
-}
testFact : Model -> Json.Encode.Value
testFact model =
    Json.Encode.object
        [ ( "disks", Json.Encode.list (\d -> Json.Encode.string d.name) (Maybe.withDefault [] model.disks) )
        , ( "status"
          , Json.Encode.string
                (case model.status of
                    Nothing ->
                        "none"

                    Just (Install.Types.Running _) ->
                        "running"

                    Just (Install.Types.Failed { message }) ->
                        "failed: " ++ message

                    Just (Install.Types.Installed _) ->
                        "installed"
                )
          )
        ]
