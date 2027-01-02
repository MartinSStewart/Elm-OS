module App exposing (App, AppAudio(..), Event, Handlers, KeyPress, bodySize, em, heading, headingSize, hotkeyLabel, sans, smallWindow, smallWindow2)

{-| What the OS needs to know about an app to name it, size its window and draw it: the
same for every app, so Main has one place that builds this for each.

Each field is fixed per app, except `view`, which is drawn every frame.

-}

import Audio exposing (Audio)
import Color
import Coord exposing (Coord)
import Keyboard
import Layout
import Nonempty exposing (Nonempty)
import Quantity exposing (Quantity)
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units


type alias App =
    { -- The app's name, in the app list and the test facts.
      name : String
    , -- The app's window contents, which must fill the size it's given: the window's, one
      -- of `sizes` on the display it is on. Main draws the window's border and fill behind it, so
      -- it keeps the border's 1 pixel free (but a video can cover it).
      view : Coord Units.UiPixels -> Ui.Element UiId
    , -- How big its window can be. It is as big as it can be with the others open. A
      -- constant (the app's `windowSizes`): the layout doesn't change as the app does.
      sizes : Nonempty Layout.Size
    }


{-| Whether an app makes sound, and what it should be playing now. Every app module has its
`audio : App.AppAudio Model`. The app list shows a volume slider and a Mute button on the
windows of the apps with `AppAudio`, and Main plays their sound at that volume.
-}
type AppAudio model
    = NoAppAudio
    | AppAudio (model -> Audio)


{-| What happens in an app, as each app module handles it. Every app module has these
functions, with these types (`Model`, `UiId` and `OutMsg` its own), and Main wires them up
the same way for every app (Main's `AppWiring`):

    onAppOpen : App.Event UiId -> Model -> ( Model, OutMsg )
    onAppClose : App.Event UiId -> Model -> ( Model, OutMsg )
    onClick : App.Event UiId -> UiId -> Model -> ( Model, OutMsg )
    onKey : App.Event UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
    onSlide : App.Event UiId -> UiId -> Float -> Model -> ( Model, OutMsg )
    onTextInput : App.Event UiId -> UiId -> String -> Model -> ( Model, OutMsg )

  - `onAppOpen`: the app's window opened (it wasn't open).
  - `onAppClose`: its window closed.
  - `onClick`: one of its elements was pressed with the left mouse button. The focus is on
    that element already (Ui.onMouseDown).
  - `onKey`: a key went down (or repeated) while the focus is on one of its elements, or,
    with nothing focused, while the mouse is over its window. The keys the OS keeps for
    itself (Ctrl, Shift, the brightness and volume keys, Print Screen...) don't come here.
    If the app gives back its `NoOutMsg` and a text box has the focus, the key then goes to
    the box (Ui.typeKey: Escape leaves it, Ctrl+V pastes, Ctrl+C copies...); any other
    OutMsg keeps the key from the box.
  - `onSlide`: the mouse pressed or is dragging one of its sliders (Ui.slider), and this is
    the level (0 to 1) to put it at. `onClick` isn't called for a slider. The focus is on it,
    and moving the focus elsewhere ends the drag.
  - `onTextInput`: the text in one of its text boxes changed, to this.

The OutMsg says what the app asks of the OS: effects for the host, moving the focus, and so
on. Each app has its own type, with `NoOutMsg` for nothing, and Main does what each says.
An app that needs more than the Event, like what another app has, takes it in arguments
before the Event, which Main gives when it wires the app up.

-}
type alias Handlers model id outMsg =
    { onAppOpen : Event id -> model -> ( model, outMsg )
    , onAppClose : Event id -> model -> ( model, outMsg )
    , onClick : Event id -> id -> model -> ( model, outMsg )
    , onKey : Event id -> KeyPress -> model -> ( model, outMsg )
    , onSlide : Event id -> id -> Float -> model -> ( model, outMsg )
    , onTextInput : Event id -> id -> String -> model -> ( model, outMsg )
    }


{-| What every event handler of every app is told, besides what happened.
-}
type alias Event id =
    { ctrl : Bool
    , shift : Bool
    , alt : Bool
    , -- The wall clock, once the host has said it.
      time : Maybe Time.Posix
    , -- The size of the app's window.
      size : Coord Units.UiPixels
    , -- Whether the app has the focus: its window's border is highlighted, and keys go to it.
      hasFocus : Bool
    , -- The app's element that has the focus. Nothing if none has it, or one that isn't the app's.
      focus : Maybe id
    , -- The state of every element (text boxes' text...), of every app. It is opaque: an app gets
      -- at one of its own with its id (`Ui.getTextInput id event`).
      uiState : Ui.UiState UiId
    }


type alias KeyPress =
    { key : Keyboard.Key
    , -- Held down long enough that it types again.
      repeat : Bool
    }


{-| `n` times the body text size (16 UI pixels), for widths that should fit some text.
-}
em : Int -> Quantity Int Units.UiPixels
em n =
    Units.ui (16 * n)


{-| The UI's font: Noto Sans Regular.
-}
sans : Sprite.Font
sans =
    Sprite.Sans Sprite.Regular


bodySize : Sprite.FontSize
bodySize =
    Sprite.Small


{-| For titles and the temperature: the next size up.
-}
headingSize : Sprite.FontSize
headingSize =
    Sprite.Big


{-| A title in `headingSize`.
-}
heading : String -> Ui.Element id
heading string =
    Ui.customText
        headingSize
        [ { text = string, color = Color.textColor, font = sans, decorations = [], link = Nothing } ]


{-| Between the sides of a small app's window and its rows, in UI pixels.
-}
smallWindowPadding : Int
smallWindowPadding =
    6


{-| `smallWindow` made exactly the target size, with its rows given the room under the title.
-}
smallWindow2 : String -> (Ui.TargetSize -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
smallWindow2 title rows =
    Ui.el2
        { pad = { left = smallWindowPadding, right = smallWindowPadding, bottom = 6, top = 2 }
        , style = Ui.NoBorderOrFill
        }
        (Ui.columnFromTop
            4
            [ Ui.fixed2 (heading title)

            -- A lambda, not `rows` itself: eco 0.2.0-rc3 then calls every function in
            -- this list as if it were the first one, and crashes (SSCCE
            -- eco-singleton-fast-sscce.tar.gz).
            , \target -> rows target
            ]
        )


{-| What is in a small app's window: a title above its rows.
-}
smallWindow :
    { title : String, size : Coord Units.UiPixels }
    -> (Coord Units.UiPixels -> Ui.Element UiId)
    -> Ui.Element UiId
smallWindow { title, size } rows =
    smallWindow2
        title
        (\target -> rows (Coord.xy (Maybe.withDefault 0 target.width) (Maybe.withDefault 0 target.height)))
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


{-| A button label whose hotkey letter is underlined: `hotkeyLabel "" "P" "lay"` is "Play" with
the P underlined.
-}
hotkeyLabel : String -> String -> String -> Ui.Element id
hotkeyLabel before key after =
    let
        segment decorations string =
            { text = string
            , color = Color.textColor
            , font = Sprite.Sans Sprite.Regular
            , decorations = decorations
            , link = Nothing
            }
    in
    Ui.customText Sprite.Small
        (List.filter (\seg -> seg.text /= "")
            [ segment [] before, segment [ Sprite.Underline ] key, segment [] after ]
        )
