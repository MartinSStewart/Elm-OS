module Notifications exposing (Model, Notification, dismiss, init, notify, notifyFor, onFrame, view)

{-| Short notices from the OS in the top right corner of the main display, over the windows:
a new build starting, or memory running out. Clicking one closes it. Main decides what is
said, and when.
-}

import Color
import Coord exposing (Coord)
import Duration exposing (Duration)
import Quantity
import Sprite
import Ui
import UiId exposing (UiId)
import Units


{-| The newest first. No two have the same text.
-}
type alias Model =
    List Notification


type alias Notification =
    { text : String

    -- How much longer it shows. Nothing: until it is clicked, or `dismiss`ed.
    , timeLeft : Maybe Duration
    }


init : Model
init =
    []


{-| Shows this until it is clicked, or `dismiss`ed.
-}
notify : String -> Model -> Model
notify text model =
    { text = text, timeLeft = Nothing } :: dismiss text model


{-| Shows this for so long, unless it is clicked before.
-}
notifyFor : Duration -> String -> Model -> Model
notifyFor duration text model =
    { text = text, timeLeft = Just duration } :: dismiss text model


{-| Takes the one that says this away, if there is one.
-}
dismiss : String -> Model -> Model
dismiss text model =
    List.filter (\notification -> notification.text /= text) model


{-| This much time has passed. It is counted in frames, not from a time of day, so that a
notice from just before a restart still shows after it, however long the computer was off.
-}
onFrame : Duration -> Model -> Model
onFrame elapsed model =
    List.filterMap
        (\notification ->
            case notification.timeLeft of
                Just timeLeft ->
                    if timeLeft |> Quantity.greaterThan elapsed then
                        Just { notification | timeLeft = Just (Quantity.minus elapsed timeLeft) }

                    else
                        Nothing

                Nothing ->
                    Just notification
        )
        model


{-| The notices under each other, against the right edge of a display this wide, from `top`
down: where that goes, and what it looks like.
-}
view : { displayWidth : Int, top : Int } -> Model -> ( Coord Units.UiPixels, Ui.Element UiId )
view { displayWidth, top } model =
    let
        column : Ui.Element UiId
        column =
            Ui.column margin (List.map notificationView model)
    in
    ( Coord.xy (displayWidth - Coord.xRaw (Ui.size column) - margin) top, column )


notificationView : Notification -> Ui.Element UiId
notificationView notification =
    Ui.button
        { id = UiId.NotificationButton notification.text, pad = Ui.padXY 10 6 }
        -- As wide as each other, however long the texts are.
        (Ui.elWithSize
            { size = Coord.xy textWidth (Coord.yRaw (Ui.size (notificationText notification)))
            , pad = Ui.noPadding
            , style = Ui.NoBorderOrFill
            }
            (\_ -> notificationText notification)
        )


notificationText : Notification -> Ui.Element UiId
notificationText notification =
    Ui.customTextWrapped
        Sprite.Small
        (Units.ui textWidth)
        [ { color = Color.textColor
          , text = notification.text
          , font = Sprite.Sans Sprite.Regular
          , decorations = []
          , link = Nothing
          }
        ]


textWidth : Int
textWidth =
    260


{-| Between the notices, and between them and the display's edge.
-}
margin : Int
margin =
    8
