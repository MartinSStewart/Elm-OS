module ColorPicker exposing (Ids, Picked, channelsFor, checkeredRectangle, view, withChannel)

{-| The colour UI of Paint and the Vector editor: the colour as a swatch and its hex code,
sliders for its channels in a colour space to pick, the swatches of Color.paintPalette and
Pick, which takes a colour from anywhere on the screen. The app makes the ids and does what
their clicks and slides ask for.
-}

import App
import Color exposing (Color)
import Coord exposing (Coord)
import Hex
import OneOrGreater exposing (OneOrGreater)
import Paint.ColorSpace
import Paint.Types
import Sprite
import Ui
import Units


type alias Ids id =
    { space : Paint.Types.Space -> id

    -- The slider of a channel (0 to 2).
    , slider : Int -> id

    -- A colour of Color.paintPalette, by its place in it.
    , swatch : Int -> id
    , pick : id
    }


{-| The colour that's chosen, and what the sliders show.
-}
type alias Picked =
    { color : Color
    , space : Paint.Types.Space

    -- The colour's channels in that space (Paint.ColorSpace), 0 to 1. They are kept apart
    -- from the colour so that a grey doesn't lose its hue as you drag.
    , channels : ( Float, Float, Float )

    -- The next click, anywhere, chooses the colour under the mouse.
    , pickingColor : Bool
    }


{-| The channels to show for a colour: the ones kept if they make it (so that a grey keeps
its hue), or else its own.
-}
channelsFor : Paint.Types.Space -> ( Float, Float, Float ) -> Color -> ( Float, Float, Float )
channelsFor space kept color =
    if Paint.ColorSpace.fromChannels space 255 kept == color then
        kept

    else
        Paint.ColorSpace.toChannels space color


{-| The channels with one of them (0 to 2) set.
-}
withChannel : Int -> Float -> ( Float, Float, Float ) -> ( Float, Float, Float )
withChannel channel value ( a, b, c ) =
    case channel of
        0 ->
            ( value, b, c )

        1 ->
            ( a, value, c )

        _ ->
            ( a, b, value )


swatchSize : Int
swatchSize =
    20


{-| The parts, to put in a column. `width` is the column's, `sliderWidth` the length of the sliders, `perRow` how
many swatches fit beside each other and `extra` swatches that go after the palette's.
-}
view :
    { ids : Ids id, width : Int, sliderWidth : Int, perRow : OneOrGreater, extra : List (Ui.Element id) }
    -> Picked
    -> List (Ui.Element id)
view config picked =
    let
        swatches : List (Ui.Element id)
        swatches =
            List.indexedMap (colorButton config.ids picked.color) Color.paintPalette ++ config.extra
    in
    preview picked
        :: Ui.column 0
            [ Ui.tabRow (Ui.padXY 6 3)
                (List.map
                    (spaceOption config.ids picked.space)
                    [ ( Paint.Types.Rgb, "RGB" )
                    , ( Paint.Types.Hsl, "HSL" )
                    , ( Paint.Types.Hsv, "HSV" )
                    , ( Paint.Types.Lab, "Lab" )
                    ]
                )
            , Ui.tabSection
                (Ui.padXY 4 4)
                (Ui.fixed2
                    (Ui.column 6 (List.map (colorSlider config.ids config.sliderWidth picked) [ 0, 1, 2 ]))
                )
                { width = Just config.width, height = Nothing }
            ]
        :: List.map (Ui.row 4) (OneOrGreater.chunksOf config.perRow swatches)
        ++ [ Ui.checkbox
                { id = config.ids.pick, pad = Ui.padXY 6 3, isChecked = picked.pickingColor }
                (App.hotkeyLabel "Pic" "k" " a colour")
           ]


{-| The colour that's chosen, as a swatch and its hex code.
-}
preview : Picked -> Ui.Element id
preview picked =
    let
        n =
            Color.toInt picked.color // 256

        hex =
            "#" ++ String.padLeft 6 '0' (Hex.toString n)
    in
    Ui.row 8
        [ Ui.triangles
            { size = Coord.xy 56 28
            , triangles =
                if picked.color == Color.transparent then
                    checkeredRectangle 56 28

                else
                    rectangle picked.color 56 28
            }
        , Ui.text
            (if picked.pickingColor then
                "Click a colour"

             else if picked.color == Color.transparent then
                "Transparent"

             else
                hex
            )
        ]


rectangle : Color -> Float -> Float -> List (Sprite.Triangle units)
rectangle color w h =
    [ Sprite.triangle color ( 0, 0 ) ( w, 0 ) ( w, h )
    , Sprite.triangle color ( 0, 0 ) ( w, h ) ( 0, h )
    ]


{-| Two rows of grey squares, for a transparent colour.
-}
checkeredRectangle : Int -> Int -> List (Sprite.Triangle Units.UiPixels)
checkeredRectangle w h =
    let
        s =
            h // 2
    in
    List.concatMap
        (\i ->
            let
                topLeft : Coord Units.UiPixels
                topLeft =
                    Coord.xy (modBy (w // s) i * s) (i // (w // s) * s)
            in
            Sprite.rectangle
                (Color.checkerColor (modBy 2 (modBy (w // s) i + i // (w // s)) == 0))
                { topLeft = Coord.origin, bottomRight = Coord.xy w h }
                topLeft
                (Coord.xy s s)
        )
        (List.range 0 (2 * (w // s) - 1))


spaceOption : Ids id -> Paint.Types.Space -> ( Paint.Types.Space, String ) -> Ui.RadioOption id
spaceOption ids shown ( space, name ) =
    { id = ids.space space, isSelected = space == shown, label = Ui.text name }


{-| A slider for one channel: its name, a track showing the colours the channel runs
through (the others as they are), a mark where it is, and its number.
-}
colorSlider : Ids id -> Int -> Picked -> Int -> Ui.Element id
colorSlider ids sliderWidth picked channel =
    let
        ( nameA, nameB, nameC ) =
            Paint.ColorSpace.channelNames picked.space

        ( a, b, c ) =
            picked.channels

        value =
            case channel of
                0 ->
                    a

                1 ->
                    b

                _ ->
                    c
    in
    Ui.row 6
        [ Ui.left (Units.ui 14)
            (Ui.text
                (case channel of
                    0 ->
                        nameA

                    1 ->
                        nameB

                    _ ->
                        nameC
                )
            )
        , Ui.colorSlider
            { id = ids.slider channel
            , width = Units.ui sliderWidth
            , level = value
            , colorAt =
                \level ->
                    Paint.ColorSpace.fromChannels picked.space 255 (withChannel channel level picked.channels)
            }
        , Ui.text (Paint.ColorSpace.channelText picked.space channel value)
        ]


colorButton : Ids id -> Color -> Int -> Color -> Ui.Element id
colorButton ids chosen index color =
    Ui.selectableButton { id = ids.swatch index, pad = Ui.padXY 3 3 }
        (color == chosen)
        (Ui.triangles
            { size = Coord.xy swatchSize swatchSize
            , triangles = rectangle color (toFloat swatchSize) (toFloat swatchSize)
            }
        )
