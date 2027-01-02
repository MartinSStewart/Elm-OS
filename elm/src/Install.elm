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
updated instead, which keeps its data: that comes first, and far from the button for the
whole disk. The partitions of an installed Elm OS are one item (`Item`), erased together.
Nothing is written until you confirm.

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


{-| The space Elm OS needs at least: a copy of the USB stick's data partition, which has
8 GiB, and about 1 GiB to start from and for the tools. The host checks exactly; this only
greys out what is clearly too small.
-}
minimumBytes : Int
minimumBytes =
    9 * 1024 * 1024 * 1024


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
                    ( { model
                        | confirming = False
                        , status = Just (Install.Types.Running { step = "Starting", done = 0 })
                      }
                    , [ case choice of
                            InstallOn _ target ->
                                Effect.Install
                                    { disk = disk.name
                                    , layout = disk.layout
                                    , target = target
                                    , keepData = model.keepData
                                    }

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
        |> Maybe.andThen (\disk -> List.filter (\item -> itemStart item == start) (items disk.regions) |> List.head)
        |> Maybe.map (\item -> InstallOn diskName (itemTarget item))


{-| What a disk's list shows on one line and picks as one: a region, or the three
partitions of an installed Elm OS.
-}
type Item
    = OneRegion Install.Types.Region
    | ElmOs { number : Int, start : Int, bytes : Int, partitions : List Int }


{-| An Elm OS is its EFI partition with its tools and data partitions right after it, in
either order (install.rs's `elm_os_regions` checks the same). With anything between them,
they are listed one by one.
-}
items : List Install.Types.Region -> List Item
items regions =
    case regions of
        first :: others ->
            case others of
                second :: third :: rest ->
                    case elmOs first second third of
                        Just item ->
                            item :: items rest

                        Nothing ->
                            OneRegion first :: items others

                _ ->
                    List.map OneRegion regions

        [] ->
            []


elmOs : Install.Types.Region -> Install.Types.Region -> Install.Types.Region -> Maybe Item
elmOs first second third =
    case List.filterMap .partition [ first, second, third ] of
        [ efi, a, b ] ->
            if
                (efi.name == "Elm OS")
                    && (efi.contents == Install.Types.EfiSystem)
                    && List.member
                        [ a.contents, b.contents ]
                        [ [ Install.Types.ElmOsTools, Install.Types.ElmOsData ]
                        , [ Install.Types.ElmOsData, Install.Types.ElmOsTools ]
                        ]
            then
                Just
                    (ElmOs
                        { number = efi.number
                        , start = first.start
                        , bytes = third.start + third.bytes - first.start
                        , partitions = [ efi.number, a.number, b.number ]
                        }
                    )

            else
                Nothing

        _ ->
            Nothing


itemStart : Item -> Int
itemStart item =
    case item of
        OneRegion region ->
            region.start

        ElmOs { start } ->
            start


{-| The (first) partition of an item. Free space has none.
-}
itemPartition : Item -> Maybe Int
itemPartition item =
    case item of
        OneRegion region ->
            Maybe.map .number region.partition

        ElmOs { number } ->
            Just number


itemTarget : Item -> Install.Types.Target
itemTarget item =
    case item of
        OneRegion region ->
            case region.partition of
                Just partition ->
                    Install.Types.InPartition partition.number

                Nothing ->
                    Install.Types.FreeSpace region.start

        ElmOs { number } ->
            -- Its EFI partition stands for all three (install.rs).
            Install.Types.InPartition number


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


{-| Whether the person may pick this item.
-}
canPick : Install.Types.Disk -> Item -> Bool
canPick disk item =
    not disk.busy
        && (disk.table == Install.Types.Gpt || disk.table == Install.Types.NoTable)
        && (case item of
                OneRegion region ->
                    (region.bytes >= minimumBytes)
                        && (Maybe.map .contents region.partition /= Just Install.Types.EfiSystem)

                ElmOs { bytes } ->
                    bytes >= minimumBytes
           )


{-| The partitions that hold someone's files and not Elm OS: what erasing the whole disk
would lose for good.
-}
othersFiles : Install.Types.Disk -> List Install.Types.Region
othersFiles disk =
    List.filter
        (\region ->
            case Maybe.map .contents region.partition of
                Nothing ->
                    False

                Just contents ->
                    holdsFiles contents
        )
        disk.regions


holdsFiles : Install.Types.Contents -> Bool
holdsFiles contents =
    case contents of
        Install.Types.EfiSystem ->
            False

        Install.Types.Ntfs ->
            True

        Install.Types.BitLocker ->
            True

        Install.Types.Ext4 ->
            True

        Install.Types.Btrfs ->
            True

        Install.Types.Fat ->
            True

        Install.Types.Swap ->
            False

        Install.Types.Luks ->
            True

        Install.Types.MicrosoftReserved ->
            False

        Install.Types.WindowsRecovery ->
            False

        Install.Types.ElmOsData ->
            False

        Install.Types.ElmOsTools ->
            False

        Install.Types.Empty ->
            False

        Install.Types.Other ->
            True



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen []


view : Model -> Coord Units.UiPixels -> Ui.Element UiId
view model size =
    App.smallWindow2
        "Install Elm OS"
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
                , Ui.fixed2
                    (Ui.column
                        0
                        (List.map (\line -> Ui.monoText (String.replace "\t" "    " line)) (String.lines grub))
                    )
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
                        [ wrappedColor
                            Color.dimTextColor
                            "Its partition table is the old (MBR) kind: Elm OS can only go on the whole disk."
                        ]

                Install.Types.Gpt ->
                    []

                Install.Types.NoTable ->
                    []

        -- What an Elm OS already there is mostly wanted for, so it comes first.
        update : List (Ui.TargetSize -> Ui.Element UiId)
        update =
            if disk.installed && not disk.busy then
                [ Ui.row2 8
                    [ Ui.selectableButton2
                        { id = uiId (Install.Types.UpdateButton disk.name), pad = small }
                        (model.chosen == Just (UpdateOn disk.name))
                        (Ui.text2 "Update the Elm OS on it, keeping its data")
                    ]
                , wrappedColor Color.dimTextColor "Or install it anew in place of one of these, erasing what is there:"
                ]

            else
                []

        -- Last, with the partitions between it and the update.
        wholeDisk : List (Ui.TargetSize -> Ui.Element UiId)
        wholeDisk =
            if disk.busy then
                []

            else
                [ Ui.row2 8
                    [ Ui.selectableButton2
                        { id = uiId (Install.Types.WholeDiskButton disk.name), pad = small }
                        (model.chosen == Just (InstallOn disk.name Install.Types.WholeDisk))
                        (Ui.text2 "Erase the whole disk")
                    ]
                ]
    in
    Ui.column2 16
        (Ui.column2 4
            (Ui.fixed2 (App.heading title)
                :: note
                ++ update
                ++ List.map (\item -> itemView model disk item) (items disk.regions)
            )
            :: wholeDisk
        )


itemView : Model -> Install.Types.Disk -> Item -> Ui.TargetSize -> Ui.Element UiId
itemView model disk item =
    let
        label : String
        label =
            itemText item

        selected : Bool
        selected =
            model.chosen == Just (InstallOn disk.name (itemTarget item))
    in
    if canPick disk item then
        Ui.selectableButton2
            { id = uiId (Install.Types.RegionButton disk.name (itemStart item)), pad = small }
            selected
            (Ui.text2 label)

    else
        Ui.el2 { pad = small, style = Ui.NoBorderOrFill } (Ui.colorText2 Color.dimTextColor label)


itemText : Item -> String
itemText item =
    case item of
        OneRegion region ->
            regionText region

        ElmOs { partitions, bytes } ->
            "Elm OS (" ++ partitionsText partitions ++ ") · " ++ sizeText bytes


{-| Such as "partitions 3, 4 and 5".
-}
partitionsText : List Int -> String
partitionsText numbers =
    case List.reverse (List.map String.fromInt numbers) of
        [] ->
            "no partitions"

        [ only ] ->
            "partition " ++ only

        last :: before ->
            "partitions " ++ String.join ", " (List.reverse before) ++ " and " ++ last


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

        ( InstallOn _ ((Install.Types.InPartition number) as target), Just disk ) ->
            case List.filter (\item -> itemTarget item == target) (items disk.regions) of
                (ElmOs { partitions }) :: _ ->
                    "This ERASES the Elm OS on "
                        ++ disk.name
                        ++ " ("
                        ++ partitionsText partitions
                        ++ "), with all its data, and installs this one there. Everything else on the disk stays. To keep its data, update it instead."

                (OneRegion region) :: _ ->
                    "This ERASES partition "
                        ++ String.fromInt number
                        ++ " ("
                        ++ regionText region
                        ++ ") on "
                        ++ disk.name
                        ++ ". Everything else stays."

                [] ->
                    ""

        ( InstallOn _ Install.Types.WholeDisk, Just disk ) ->
            "This ERASES EVERYTHING on "
                ++ disk.name
                ++ (case
                        List.filterMap
                            (\item -> Maybe.map (\_ -> itemText item) (itemPartition item))
                            (items disk.regions)
                    of
                        [] ->
                            "."

                        there ->
                            " (" ++ String.join ", " there ++ ")."
                   )

        ( UpdateOn _, Just disk ) ->
            "This replaces the Elm OS on " ++ disk.name ++ " with this one, keeping its data."

        ( _, Nothing ) ->
            ""


{-| `erases`, and in red what of another system's the choice destroys.
-}
erasesView : Model -> Choice -> Ui.TargetSize -> Ui.Element UiId
erasesView model choice =
    Ui.column2 6
        (wrappedColor
            (if erasesOthersPartition model choice then
                Color.errorColor

             else
                Color.textColor
            )
            (erases model choice)
            :: (case otherSystemWarning model choice of
                    Just warning ->
                        [ wrappedColor Color.errorColor warning ]

                    Nothing ->
                        []
               )
        )


{-| Whether it goes in place of a partition with another system's files.
-}
erasesOthersPartition : Model -> Choice -> Bool
erasesOthersPartition model choice =
    case choice of
        InstallOn name (Install.Types.InPartition number) ->
            findDisk name model
                |> Maybe.map othersFiles
                |> Maybe.withDefault []
                |> List.any (\region -> Maybe.map .number region.partition == Just number)

        InstallOn _ _ ->
            False

        UpdateOn _ ->
            False


{-| Said when erasing the whole disk would take more with it than an Elm OS.
-}
otherSystemWarning : Model -> Choice -> Maybe String
otherSystemWarning model choice =
    case choice of
        InstallOn name Install.Types.WholeDisk ->
            case Maybe.map (\disk -> ( disk, othersFiles disk )) (findDisk name model) of
                Just ( disk, first :: rest ) ->
                    Just
                        ("Another system or its files are on this disk, and will be gone for good: "
                            ++ String.join ", " (List.map regionText (first :: rest))
                            ++ "."
                            ++ (if disk.installed then
                                    " To only get a newer Elm OS, pick \"Update the Elm OS on it\" instead."

                                else
                                    ""
                               )
                        )

                _ ->
                    Nothing

        InstallOn _ _ ->
            Nothing

        UpdateOn _ ->
            Nothing


choiceView : Model -> Ui.TargetSize -> Ui.Element UiId
choiceView model =
    case model.chosen of
        Nothing ->
            Ui.fixed2 Ui.empty

        Just choice ->
            Ui.column2 6
                [ erasesView model choice
                , Ui.row2 8
                    ((case choice of
                        InstallOn _ _ ->
                            [ Ui.checkbox
                                { id = uiId Install.Types.KeepDataButton, pad = small, isChecked = model.keepData }
                                (Ui.text "Copy this USB stick's data to it")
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
                , erasesView model choice
                , case choice of
                    InstallOn _ _ ->
                        wrapped
                            (if model.keepData then
                                "The USB stick's data (apps' state, builds) is copied to it. What you do after this stays on the USB stick."

                             else
                                "Elm OS starts fresh there, without any data."
                            )

                    UpdateOn _ ->
                        Ui.fixed2 Ui.empty
                , Ui.row2 8
                    [ case choice of
                        InstallOn _ (Install.Types.FreeSpace _) ->
                            button Install.Types.ConfirmButton "Yes, install"

                        InstallOn _ Install.Types.WholeDisk ->
                            dangerButton Install.Types.ConfirmButton "Yes, erase the whole disk"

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
