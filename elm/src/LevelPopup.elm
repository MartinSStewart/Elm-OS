module LevelPopup exposing (view)

{-| The slider that shows for a few seconds at the bottom of the screen when a key
changes the screen's brightness (Brightness.elm) or the sound's volume (SoundVolume.elm).
-}

import Color
import Coord exposing (Coord)
import Duration
import Sprite
import Time
import Ui
import Units


sliderSize : Coord Units.UiPixels
sliderSize =
    Coord.xy 300 48


outlineSize : Int
outlineSize =
    2


{-| Where to put it in a window of this size, and the popup: nothing once 5 seconds have
passed since `lastAdjusted`. `level` is 0 to 1; `text` is written on the slider's handle.
-}
view :
    Coord Units.UiPixels
    -> Time.Posix
    -> { lastAdjusted : Time.Posix, level : Float, text : String }
    -> ( Coord Units.UiPixels, Ui.Element id )
view windowSize time { lastAdjusted, level, text } =
    let
        t =
            Duration.inSeconds (Duration.from lastAdjusted time) / 5

        x =
            (Coord.xRaw windowSize - Coord.xRaw sliderSize) // 2

        y =
            Coord.yRaw windowSize - Coord.yRaw sliderSize - 64

        handleSize =
            Coord.yRaw sliderSize

        segment : Sprite.Segment
        segment =
            { color = Color.white
            , text = text
            , font = Sprite.Sans Sprite.Regular
            , decorations = []
            , link = Nothing
            }
    in
    if t > 1 then
        ( Coord.origin, Ui.empty )

    else
        ( Coord.xy x y
        , [ ( Coord.xy
                (round (level * toFloat (Coord.xRaw sliderSize - handleSize)))
                0
            , Ui.elWithSize
                { size = Coord.xy handleSize handleSize
                , pad = Ui.noPadding
                , style = Ui.FillOnly Color.outlineColor
                }
                (\_ -> Ui.empty)
            )
          , ( Coord.xy 0 8
            , Ui.elWithSize
                { size = Coord.minus (Coord.xy 0 16) sliderSize
                , pad = Ui.noPadding
                , style = Ui.FillOnly Color.outlineColor
                }
                (\_ -> Ui.empty)
            )
          , -- Fill
            ( Coord.xy outlineSize (8 + outlineSize)
            , Ui.elWithSize
                { size = Coord.minus (Coord.xy (outlineSize * 2) (16 + 2 * outlineSize)) sliderSize
                , pad = Ui.noPadding
                , style = Ui.FillOnly Color.fillColor
                }
                (\_ -> Ui.empty)
            )
          , ( Coord.xy
                (round (level * toFloat (Coord.xRaw sliderSize - handleSize)) + outlineSize)
                outlineSize
            , Ui.elWithSize
                { size =
                    Coord.xy handleSize handleSize
                        |> Coord.minus (Coord.xy outlineSize outlineSize |> Coord.scaleBy 2)
                , pad = Ui.noPadding
                , style = Ui.FillOnly Color.fillColor
                }
                (\size ->
                    Ui.center
                        { size = size }
                        (Ui.customText
                            Sprite.Big
                            [ segment
                            ]
                        )
                )
            )
          ]
            |> Ui.inFront
        )
