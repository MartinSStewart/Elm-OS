module About exposing (Info, OutMsg(..), audio, onAppClose, onAppOpen, onClick, onKey, onSlide, onTextInput, view, windowSizes)

{-| The About app: what Elm OS is, and what it is running on.
-}

import App
import Coord exposing (Coord)
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity
import Sprite
import Ui
import UiId exposing (UiId)
import Units


{-| What the host says about this computer, where it has said.
-}
type alias Info =
    { commit : Maybe String
    , kernel : Maybe String
    , cpu : Maybe String
    , memTotalMb : Maybe Int
    , graphics : Maybe String
    }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.EighthScreen []


view : Coord Units.UiPixels -> Info -> Ui.Element UiId
view windowSize info =
    let
        line label value size =
            Ui.row
                0
                [ Ui.left (App.em 5) (Ui.text label)
                , Ui.text (Sprite.ellipsis App.bodySize App.sans (Coord.x size |> Quantity.minus (App.em 5)) value)
                ]

        orUnknown =
            Maybe.withDefault "?"
    in
    App.smallWindow
        { title = "Elm OS", size = windowSize }
        (\size ->
            Ui.column
                4
                [ Ui.text
                    (Sprite.wrap
                        App.bodySize
                        App.sans
                        (Coord.x size)
                        "A Linux kernel that boots straight into one Elm program."
                    )
                , Ui.text ""
                , line "Version" (orUnknown info.commit) size
                , line "Kernel" (orUnknown info.kernel) size
                , line "CPU" (orUnknown info.cpu) size
                , line "Memory"
                    (case info.memTotalMb of
                        Just mb ->
                            String.fromFloat (toFloat (round (toFloat mb / 1024 * 10)) / 10) ++ " GB"

                        Nothing ->
                            "?"
                    )
                    size
                , line "Graphics"
                    (orUnknown info.graphics)
                    size
                , Ui.text ""
                , Ui.text
                    (Sprite.wrap App.bodySize
                        App.sans
                        (Coord.x size)
                        ("The Elm program is compiled to native code by eco (github.com/eco-lang/eco-compiler). "
                            ++ "The UI framework and the System info app's pixel font are from town-collab. "
                            ++ "Text is in Noto Sans (SIL Open Font License), emoji are Twemoji's (CC-BY 4.0). "
                            ++ "Weather: open-meteo.com, location: geojs.io."
                        )
                    )
                ]
        )


{-| The app keeps nothing of its own, so its Model is `()`, and asks nothing of the OS. It has no
elements to click or type in either, so its ids are `Never`.
-}
type OutMsg
    = NoOutMsg


onAppOpen : App.Event Never -> () -> ( (), OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


onAppClose : App.Event Never -> () -> ( (), OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio ()
audio =
    App.NoAppAudio


onClick : App.Event Never -> Never -> () -> ( (), OutMsg )
onClick _ _ model =
    ( model, NoOutMsg )


onKey : App.Event Never -> App.KeyPress -> () -> ( (), OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Never -> Never -> Float -> () -> ( (), OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Never -> Never -> String -> () -> ( (), OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )
