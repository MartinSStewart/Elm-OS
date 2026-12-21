module App exposing (App, Event, Handlers, KeyPress, Limits, Range, Update, bodySize, em, fixed, focus, heading, headingSize, ignoreClick, ignoreKey, layout, multilineKey, sans, singleLineKey, smallWindow, smallWindow2, unchanged, updated, withEffects)

{-| What the OS needs to know about an app to name it, size its window and draw it: the
same for every app, so Main has one place that builds this for each.

Each field is fixed per app, except `view`, which is drawn every frame.

-}

import Bounds exposing (Bounds)
import Color
import Coord exposing (Coord)
import Keyboard
import Quantity exposing (Quantity)
import Sprite
import TextInput
import TextInputMultiline
import Time
import Ui
import UiId exposing (UiId)
import Units


type alias App =
    { -- The app's name in the test facts.
      name : String
    , -- The app's window contents, given the size of its App. The apps that are always
      -- the same size ignore it.
      view : Coord Units.UiPixels -> Ui.Element UiId
    , -- How big its window can be. A constant: the layout doesn't change as the app does.
      limits : Limits
    }


{-| What happens in an app, as each app module handles it. Every app module has these
four functions, with these types (`Model` and `UiId` its own, `effect` usually Effect), and
Main wires them up the same way for every app (Main's `AppWiring`):

    onAppOpen : App.Event -> Model -> App.Update Model effect
    onAppClose : App.Event -> Model -> App.Update Model effect
    onClick : App.Event -> UiId -> Model -> App.Update Model effect
    onKey : App.Event -> App.KeyPress -> Model -> App.Update Model effect

  - `onAppOpen`: the app's window opened (it wasn't open).
  - `onAppClose`: its window closed.
  - `onClick`: one of its elements was pressed with the left mouse button. The focus is on
    that element already (Ui.onMouseDown).
  - `onKey`: a key went down (or repeated) while the focus is on one of its elements, or,
    with nothing focused, while the mouse is over its window. The keys the OS keeps for
    itself (Ctrl, Shift, the brightness and volume keys, Print Screen...) don't come here.

An app that needs more than this, like what another app has, takes it in arguments before
the Event, which Main gives when it wires the app up.

-}
type alias Handlers model id effect =
    { onAppOpen : Event -> model -> Update model effect
    , onAppClose : Event -> model -> Update model effect
    , onClick : Event -> id -> model -> Update model effect
    , onKey : Event -> KeyPress -> model -> Update model effect
    }


{-| What every event handler of every app is told, besides what happened.
-}
type alias Event =
    { ctrl : Bool
    , shift : Bool
    , alt : Bool
    , -- The wall clock, once the host has said it.
      time : Maybe Time.Posix
    , -- The size of the app's window.
      size : Coord Units.UiPixels
    , -- The state of every element (text boxes' text, the focus...), of every app.
      uiState : Ui.Model UiId
    , clipboard : String
    }


type alias KeyPress =
    { key : Keyboard.Key
    , -- Held down long enough that it types again.
      repeat : Bool
    }


{-| What an event handler gives back: the app's Model, the elements' state and the
clipboard (as they were in the Event if it didn't change them), and what else to do.
-}
type alias Update model effect =
    { model : model
    , uiState : Ui.Model UiId
    , clipboard : String
    , effects : List effect
    }


{-| The app's Model is now this, and nothing else changed.
-}
unchanged : Event -> model -> Update model effect
unchanged event model =
    { model = model, uiState = event.uiState, clipboard = event.clipboard, effects = [] }


{-| The app's Model and what else to do, as many of the apps' own functions give them;
the elements' state and the clipboard didn't change.
-}
updated : Event -> ( model, List effect ) -> Update model effect
updated event ( model, effects ) =
    { model = model, uiState = event.uiState, clipboard = event.clipboard, effects = effects }


withEffects : List effect -> Update model effect -> Update model effect
withEffects effects update =
    { update | effects = update.effects ++ effects }


{-| Moves the focus (Nothing: to nothing).
-}
focus : Maybe UiId -> Update model effect -> Update model effect
focus id update =
    { update | uiState = Ui.setFocus id update.uiState }


{-| For an app whose elements do nothing when clicked.
-}
ignoreClick : Event -> id -> model -> Update model effect
ignoreClick event _ model =
    unchanged event model


{-| For an app that takes no keys.
-}
ignoreKey : Event -> KeyPress -> model -> Update model effect
ignoreKey event _ model =
    unchanged event model


{-| A key typed in the one-line text box `id`: Escape leaves it, Ctrl+V pastes (on one
line), and the rest edits it. What is copied out of a `secret` box (a password) doesn't go
on the clipboard.
-}
singleLineKey : { secret : Bool } -> UiId -> Event -> KeyPress -> model -> Update model effect
singleLineKey box id event press model =
    let
        same : Update model effect
        same =
            unchanged event model
    in
    if not event.ctrl && press.key == Keyboard.Escape then
        focus Nothing same

    else if event.ctrl && press.key == Keyboard.Character "v" then
        { same
            | uiState =
                Ui.insertElement id
                    (Ui.TextInputState
                        (TextInput.paste
                            (String.replace "\n" " " event.clipboard)
                            (Ui.getTextInput id event.uiState)
                        )
                    )
                    event.uiState
        }

    else
        let
            ( state, outMsg ) =
                TextInput.keyMsg event.ctrl event.shift press.key (Ui.getTextInput id event.uiState)
        in
        { same
            | uiState = Ui.insertElement id (Ui.TextInputState state) event.uiState
            , clipboard =
                case outMsg of
                    TextInput.CopyText text ->
                        if box.secret then
                            event.clipboard

                        else
                            text

                    TextInput.NoOutMsg ->
                        event.clipboard
        }


{-| A key typed in the text box with many lines `id`: Escape leaves it, Ctrl+V pastes, and
the rest edits it.
-}
multilineKey : TextInputMultiline.Style -> UiId -> Event -> KeyPress -> model -> Update model effect
multilineKey style id event press model =
    let
        same : Update model effect
        same =
            unchanged event model
    in
    if not event.ctrl && press.key == Keyboard.Escape then
        focus Nothing same

    else if event.ctrl && press.key == Keyboard.Character "v" then
        { same
            | uiState =
                Ui.insertElement id
                    (Ui.TextInputMultilineState
                        (TextInputMultiline.paste style event.clipboard (Ui.getTextInputMultiline id event.uiState))
                    )
                    event.uiState
        }

    else
        let
            ( editor, outMsg ) =
                TextInputMultiline.keyMsg style event.ctrl event.shift press.key (Ui.getTextInputMultiline id event.uiState)
        in
        { same
            | uiState = Ui.insertElement id (Ui.TextInputMultilineState editor) event.uiState
            , clipboard =
                case outMsg of
                    TextInput.CopyText text ->
                        text

                    TextInput.NoOutMsg ->
                        event.clipboard
        }


{-| How big an app's window can be, in UI pixels.
-}
type alias Limits =
    { min : Coord Units.UiPixels, preferred : Coord Units.UiPixels, max : Coord Units.UiPixels }


{-| An app that is always the same size.
-}
fixed : Coord Units.UiPixels -> Limits
fixed size =
    { min = size, preferred = size, max = size }


type alias Range =
    { min : Int, preferred : Int, max : Int }


{-| Lay the windows out in `area`, `gap` UI pixels apart, oldest first. Each window's
bounds are relative to the area's top left corner and within its app's limits. The
oldest windows are left out of the result when they don't all fit; the newest is always
in it, smaller than its minimum if even it alone doesn't fit.
-}
layout : Int -> Coord Units.UiPixels -> List ( a, Limits ) -> List ( a, Bounds Units.UiPixels )
layout gap area windows =
    case windows of
        [] ->
            []

        first :: rest ->
            if not (List.isEmpty rest) && (List.length windows > maxWindows || not (minimumsFit area windows)) then
                -- The search below tries every split into columns, 2^(n-1) of them, so the
                -- oldest windows go first when they can't all fit anyway, or are too many
                -- to search (16 windows took seconds a frame).
                layout gap area rest

            else
                layoutAll gap area first rest


{-| The most windows `layout` searches the layouts of. More don't fit on a screen anyway.
-}
maxWindows : Int
maxWindows =
    8


{-| Whether the windows' smallest sizes add up to no more than the area: they can't all
fit otherwise.
-}
minimumsFit : Coord Units.UiPixels -> List ( a, Limits ) -> Bool
minimumsFit area windows =
    let
        needed =
            List.foldl (\( _, limits ) sum -> sum + Coord.xRaw limits.min * Coord.yRaw limits.min) 0 windows
    in
    needed <= Coord.xRaw area * Coord.yRaw area


layoutAll : Int -> Coord Units.UiPixels -> ( a, Limits ) -> List ( a, Limits ) -> List ( a, Bounds Units.UiPixels )
layoutAll gap area first rest =
    let
        candidates =
            columnSplits first rest
                |> List.map (place gap area)

        best =
            List.foldl
                (\candidate soFar ->
                    if candidate.score < soFar.score then
                        candidate

                    else
                        soFar
                )
                { score = 1 / 0, fits = False, bounds = [] }
                candidates
    in
    if best.fits || List.isEmpty rest then
        best.bounds

    else
        layout gap area rest


{-| Every way of splitting the windows, in order, into columns. Fewer columns first, so
that of two equally good layouts the one with fewer columns wins.
-}
columnSplits : b -> List b -> List (List (List b))
columnSplits first rest =
    splits first rest
        |> List.sortBy List.length


splits : b -> List b -> List (List (List b))
splits first rest =
    case rest of
        [] ->
            [ [ [ first ] ] ]

        next :: others ->
            List.concatMap
                (\split ->
                    case split of
                        column :: columns ->
                            [ (first :: column) :: columns
                            , [ first ] :: column :: columns
                            ]

                        [] ->
                            []
                )
                (splits next others)


place : Int -> Coord Units.UiPixels -> List (List ( a, Limits )) -> { score : Float, fits : Bool, bounds : List ( a, Bounds Units.UiPixels ) }
place gap area columns =
    let
        ( areaWidth, areaHeight ) =
            Coord.toTuple area

        widths =
            distribute
                (areaWidth - gap * (List.length columns - 1))
                (List.map (\column -> columnRange (List.map (\( _, limits ) -> horizontal limits) column)) columns)

        placed =
            List.map2 Tuple.pair widths columns
                |> List.foldl
                    (\( width, column ) ( x, soFar ) ->
                        ( x + width + gap, soFar ++ placeColumn gap areaHeight x width column )
                    )
                    ( 0, [] )
                |> Tuple.second
    in
    { score = List.foldl (\( _, limits, size ) sum -> sum + penalty limits size) 0 placed
    , fits = List.all (\( _, limits, ( _, size ) ) -> Coord.xRaw size >= Coord.xRaw limits.min && Coord.yRaw size >= Coord.yRaw limits.min) placed
    , bounds =
        List.map
            (\( a, _, ( topLeft, size ) ) -> ( a, { topLeft = topLeft, bottomRight = Coord.plus topLeft size } ))
            placed
    }


placeColumn : Int -> Int -> Int -> Int -> List ( a, Limits ) -> List ( a, Limits, ( Coord Units.UiPixels, Coord Units.UiPixels ) )
placeColumn gap areaHeight x width column =
    let
        heights =
            distribute
                (areaHeight - gap * (List.length column - 1))
                (List.map (\( _, limits ) -> vertical limits) column)
    in
    List.map2 Tuple.pair heights column
        |> List.foldl
            (\( height, ( a, limits ) ) ( y, soFar ) ->
                ( y + height + gap
                , soFar ++ [ ( a, limits, ( Coord.xy x y, Coord.xy (min width (horizontal limits).max) height ) ) ]
                )
            )
            ( 0, [] )
        |> Tuple.second


{-| How far a window of this size is from what its app wants.
-}
penalty : Limits -> ( Coord Units.UiPixels, Coord Units.UiPixels ) -> Float
penalty limits ( _, size ) =
    axisPenalty (horizontal limits) (Coord.xRaw size) + axisPenalty (vertical limits) (Coord.yRaw size)


axisPenalty : Range -> Int -> Float
axisPenalty wants actual =
    let
        short wanted =
            if actual < wanted then
                toFloat (wanted - actual) / toFloat (max 1 wanted)

            else
                0
    in
    short wants.preferred + 10 * short wants.min


horizontal : Limits -> Range
horizontal limits =
    range (Coord.xRaw limits.min) (Coord.xRaw limits.preferred) (Coord.xRaw limits.max)


vertical : Limits -> Range
vertical limits =
    range (Coord.yRaw limits.min) (Coord.yRaw limits.preferred) (Coord.yRaw limits.max)


{-| Limits that make sense whatever an app said: min <= preferred <= max.
-}
range : Int -> Int -> Int -> Range
range min_ preferred max_ =
    let
        low =
            max 0 min_

        high =
            max low max_
    in
    { min = low, preferred = clamp low high preferred, max = high }


{-| A column is as wide as its widest window wants to be.
-}
columnRange : List Range -> Range
columnRange ranges =
    { min = List.foldl (\r m -> max m r.min) 0 ranges
    , preferred = List.foldl (\r m -> max m r.preferred) 0 ranges
    , max = List.foldl (\r m -> max m r.max) 0 ranges
    }


{-| Share `total` out: first each gets its minimum, then the rest goes towards the
preferred sizes and then the maximums, in proportion to how far each has to go. When
even the minimums don't fit, each gets the same share of its minimum.
-}
distribute : Int -> List Range -> List Int
distribute total ranges =
    let
        sumOf f =
            List.foldl (\r sum -> sum + f r) 0 ranges

        mins =
            sumOf .min

        toPreferred =
            sumOf (\r -> r.preferred - r.min)

        toMax =
            sumOf (\r -> r.max - r.preferred)

        extra =
            total - mins
    in
    if extra <= 0 then
        List.map (\r -> share r.min (max 0 total) mins) ranges

    else if extra <= toPreferred then
        List.map (\r -> r.min + share (r.preferred - r.min) extra toPreferred) ranges

    else if extra - toPreferred <= toMax then
        List.map (\r -> r.preferred + share (r.max - r.preferred) (extra - toPreferred) toMax) ranges

    else
        List.map .max ranges


{-| `part` of `whole`, scaled to `total`: part \* total / whole without overflowing on
big maximums.
-}
share : Int -> Int -> Int -> Int
share part total whole =
    if whole <= 0 then
        0

    else
        floor (toFloat part * toFloat total / toFloat whole)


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
    Ui.customText headingSize [ { text = string, color = Color.textColor, font = sans, decorations = [], link = Nothing } ]


{-| `smallWindow` made exactly the target size, with its rows given the room under the title.
-}
smallWindow2 : { title : String, close : UiId } -> (Ui.TargetSize -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
smallWindow2 { title, close } rows =
    Ui.el2
        { pad = { left = 6, right = 6, bottom = 6, top = 2 }, style = Ui.windowBorderAndFill }
        (Ui.columnFromTop
            4
            [ Ui.rowFromRight
                0
                [ Ui.fixed2 (heading title)
                , Ui.el2
                    { pad = { left = 0, right = 0, bottom = 0, top = 4 }, style = Ui.NoBorderOrFill }
                    (Ui.button2 { id = close, pad = Ui.padXY 6 3 } (Ui.text2 "Close"))
                ]

            -- A lambda, not `rows` itself: eco 0.2.0-rc3 then calls every function in
            -- this list as if it were the first one, and crashes (SSCCE
            -- eco-singleton-fast-sscce.tar.gz).
            , \target -> rows target
            ]
        )


{-| A small app's window: a bordered box with a title and a Close button above its rows.
-}
smallWindow : { title : String, close : UiId, size : Coord Units.UiPixels } -> (Coord Units.UiPixels -> Ui.Element UiId) -> Ui.Element UiId
smallWindow { title, close, size } rows =
    smallWindow2
        { title = title, close = close }
        (\target -> rows (Coord.xy (Maybe.withDefault 0 target.width) (Maybe.withDefault 0 target.height)))
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }
