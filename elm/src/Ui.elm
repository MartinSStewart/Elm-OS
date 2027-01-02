module Ui exposing
    ( Clickable
    , Element
    , ElementCompact(..)
    , ElementState(..)
    , Frame
    , InputType(..)
    , LazyCache
    , Model
    , NodeId
    , Padding
    , RadioOption
    , RichTextInput
    , RowColumn
    , ScreenRecording
    , Screenshot
    , Source
    , Style(..)
    , TargetSize
    , UiState
    , ViewportData
    , ViewportModel
    , addFrame
    , bigText
    , bottomRight
    , button
    , button2
    , buttons
    , center
    , center2
    , centerX
    , checkbox
    , codeEditor
    , colorSlider
    , colorText
    , colorText2
    , column
    , column2
    , columnFromBottom
    , columnFromTop
    , cursorAt
    , customButton
    , customButton2
    , customText
    , customText2
    , customTextWrapped
    , defaultButtonBorderAndFillFocus
    , defaultElBorderAndFill
    , dragScrollbar
    , el
    , el2
    , elWithId
    , elWithSize
    , elementToScreenshot
    , ellipsisText2
    , empty
    , fadeScrollbars
    , findInput
    , fixed2
    , frameAt
    , getCodeEditor
    , getTextInput
    , getTextInputMultiline
    , getViewport
    , hoverIdOnly
    , image
    , inFront
    , inFrontClipped
    , init
    , insertElement
    , lazy2
    , lazy3
    , lazy4
    , lazy5
    , lazy6
    , lazyCache
    , lazyKeyed
    , left
    , leftAndRight
    , linkAt
    , links
    , monoColorText
    , monoText
    , noLazyCache
    , noPadding
    , onAnimationFrame
    , onMouseDown
    , onMouseUp
    , onWheel
    , padXY
    , picture
    , placedTexts
    , radioColumn
    , radioRow
    , radioRows
    , recordingLength
    , richTextInput
    , richTextInputState
    , right
    , row
    , row2
    , rowBottom
    , rowFromLeft
    , rowFromLeftTop
    , rowFromRight
    , rowTop
    , screenshotSize
    , screenshotView
    , scrollToShow
    , scrollViewportTo
    , scrolls
    , selectableButton
    , selectableButton2
    , setFocus
    , showOnHover
    , shrunkPicture
    , size
    , slider
    , sliderLevel
    , sliderMiddle
    , sourced
    , sourcesAt
    , startRecording
    , stopMomentum
    , stopRecording
    , stretchedImage
    , tabRow
    , tabSection
    , tabViewport
    , text
    , text2
    , textCursorAt
    , textCursorTo
    , textInput
    , textUnder
    , topRight
    , triangles
    , typeKey
    , updateElement
    , view
    , viewport
    , viewport2
    , viewportScroll
    , windowBorderAndFill
    , withOutlineColor
    , withTextCursor
    )

{-| town-collab's UI framework (src/Ui.elm in github.com/MartinSStewart/town-collab),
drawing textured triangles for the render port instead of WebGL meshes.

Elements know their size when they are made, so laying out is one pass: a row puts
its children side by side, a column stacks them, `el` adds pad, a border and a
fill, and the alignment helpers (`center`, `topRight`, ...) pad a child out to a
given size. `view` turns the tree into triangles, and `hover` finds the elements
with ids under a point.

Everything here is in UI pixels (Units.elm); only `view` turns them into device pixels,
with the screen's UI scale. Spacing, pad and border widths are plain Ints of UI
pixels; sizes and widths are Quantities.

Text inputs come from town-collab's TextInput (TextInput.elm, with a US layout in
Keyboard.elm), and multiline ones for the text editor from TextInputMultiline.elm. Left out
for now: underlined text and sprites from town-collab's texture.

-}

import Array exposing (Array)
import Bounds exposing (Bounds)
import CodeEditor
import Color exposing (Color)
import Coord exposing (Coord)
import Cursor exposing (Cursor)
import Duration exposing (Duration)
import Image exposing (Image)
import Interned
import Keyboard
import LargeData exposing (LargeData)
import NonemptyArray exposing (NonemptyArray)
import Quantity exposing (Quantity)
import Scroll
import Scrollbar
import SeqDict exposing (SeqDict)
import Sprite
import TextCursor
import TextInput
import TextInputMultiline
import Time
import Units
import WebViewer.Picture


type alias RowColumn =
    { gap : Int
    , cachedSize : Coord Units.UiPixels
    }


type alias ButtonData id =
    { id : id
    , pad : Padding
    , style : Style
    , borderAndFillFocus : Style
    , borderAndFillHover : Style
    , cachedSize : Coord Units.UiPixels
    , inFront : List (Element id)
    }


{-| A screenshot: one frame and the nodes it is made of.
-}
type alias Screenshot =
    { nodes : Interned.Interner ElementCompact, frame : Frame }


{-| A screen recording: its frames share one table of nodes, so a part of the screen
that didn't change between frames is kept once.
-}
type alias ScreenRecording =
    { nodes : Interned.Interner ElementCompact, frames : NonemptyArray Frame }


{-| When a frame was taken, the UI scale of the screen it was taken on, and the id of its
top node.
-}
type alias Frame =
    { time : Time.Posix, uiScale : Units.UiScale, root : NodeId }


{-| A node's id in a `Screenshot`'s or `ScreenRecording`'s `nodes`.
-}
type alias NodeId =
    Int


{-| An element as a screenshot keeps it: like `Element`, but each child is the id of a
node in an `Interner`, which holds every distinct node once (so equal parts of a picture,
or of the frames of a recording, are one node), and each element with state (text inputs,
viewports, buttons) holds its state itself instead of an id. Nothing in it is hovered or
focused, and a `Lazy`, `Sourced` or `OnHover` is left out, keeping only what it holds.
-}
type ElementCompact
    = CompactTextInput { state : TextInput.Model, style : TextInput.Style, isValid : Bool }
    | CompactTextInputMultiline { state : TextInputMultiline.Model, style : TextInputMultiline.Style }
    | CompactCodeEditor { state : CodeEditor.Model, style : CodeEditor.Style, underlines : CodeEditor.Underlines }
    | CompactText { fontSize : Sprite.FontSize, segments : List Sprite.Segment, cachedSize : Coord Units.UiPixels }
    | CompactButton
        { state : ButtonPress
        , pad : Padding
        , style : Style
        , borderAndFillFocus : Style
        , borderAndFillHover : Style
        , cachedSize : Coord Units.UiPixels
        , inFront : List NodeId
        }
        NodeId
    | CompactRow RowColumn (List NodeId)
    | CompactColumn RowColumn (List NodeId)
    | CompactSingle { pad : Padding, style : Style, cachedSize : Coord Units.UiPixels, hasId : Bool } NodeId
    | CompactInFront { cachedSize : Coord Units.UiPixels } (List ( Coord Units.UiPixels, NodeId ))
    | CompactQuads { size : Coord Units.UiPixels, triangles : List (Sprite.Triangle Units.UiPixels) }
    | CompactPicture
        { size : Coord Units.UiPixels
        , scale : { across : Float, down : Float }
        , image : Image
        , sampling : Sprite.Sampling
        }
    | CompactEmpty
    | CompactViewport { state : ViewportModel, viewportHeight : Quantity Int Units.UiPixels } NodeId


{-| A recording whose first frame is a screenshot of `element`.
-}
startRecording : Time.Posix -> Units.UiScale -> Model id -> Element id -> ScreenRecording
startRecording time uiScale model element =
    let
        screenshot =
            elementToScreenshot time uiScale model element
    in
    { nodes = screenshot.nodes, frames = NonemptyArray.singleton screenshot.frame }


{-| The recording with a screenshot of `element` added as its last frame, unless it looks the
same as the last one (the same node, at the same UI scale): then showing the last frame for longer
shows it.
-}
addFrame : Time.Posix -> Units.UiScale -> Model id -> Element id -> ScreenRecording -> ScreenRecording
addFrame time uiScale model element recording =
    let
        ( root, nodes ) =
            compact model element recording.nodes

        last =
            NonemptyArray.last recording.frames
    in
    if root == last.root && uiScale == last.uiScale then
        { recording | nodes = nodes }

    else
        { nodes = nodes, frames = NonemptyArray.push { time = time, uiScale = uiScale, root = root } recording.frames }


{-| The recording ended at this time: its last frame is shown until then (`addFrame` leaves out
frames that look like the one before, so it may be older).
-}
stopRecording : Time.Posix -> ScreenRecording -> ScreenRecording
stopRecording time recording =
    let
        last =
            NonemptyArray.last recording.frames
    in
    if Time.posixToMillis time > Time.posixToMillis last.time then
        { recording | frames = NonemptyArray.push { last | time = time } recording.frames }

    else
        recording


{-| How long a recording is, in milliseconds: 0 for a screenshot (a recording of one frame).
-}
recordingLength : ScreenRecording -> Int
recordingLength recording =
    Time.posixToMillis (NonemptyArray.last recording.frames).time
        - Time.posixToMillis (NonemptyArray.head recording.frames).time


{-| The frame shown this many milliseconds into a recording, as a screenshot: the last one taken
at or before then.
-}
frameAt : Int -> ScreenRecording -> Screenshot
frameAt ms recording =
    let
        start =
            Time.posixToMillis (NonemptyArray.head recording.frames).time

        offset index =
            NonemptyArray.get index recording.frames
                |> Maybe.map (\frame -> Time.posixToMillis frame.time - start)
                |> Maybe.withDefault 0

        -- The frame at `low` is at or before `ms`; the one at `high` (if there is one) is after it.
        search low high =
            if high - low <= 1 then
                low

            else
                let
                    middle =
                        low + (high - low) // 2
                in
                if offset middle <= ms then
                    search middle high

                else
                    search low middle
    in
    { nodes = recording.nodes
    , frame =
        NonemptyArray.get (search 0 (NonemptyArray.length recording.frames)) recording.frames
            |> Maybe.withDefault (NonemptyArray.head recording.frames)
    }


type Element id
    = TextInput { id : id, style : TextInput.Style, isValid : Bool }
    | TextInputMultiline
        { id : id
        , style : TextInputMultiline.Style
        }
    | CodeEditor
        { id : id
        , style : CodeEditor.Style
        , underlines : CodeEditor.Underlines
        }
    | Text
        { fontSize : Sprite.FontSize
        , segments : List Sprite.Segment

        -- The text before it was wrapped, to copy (TextCursor.elm).
        , unwrapped : List Sprite.Segment
        , cachedSize : Coord Units.UiPixels
        , linkId : Maybe id
        }
    | Button (ButtonData id) (Element id)
    | Row RowColumn (List (Element id))
    | Column RowColumn (List (Element id))
    | Single
        { pad : Padding
        , style : Style
        , cachedSize : Coord Units.UiPixels
        , id : Maybe id
        }
        (Element id)
      -- Elements on top of each other at the same place, each drawn over the ones before
      -- it. `cachedSize` is the first one's size: the others can reach outside it.
    | InFront { cachedSize : Coord Units.UiPixels } (List ( Coord Units.UiPixels, Element id ))
    | Quads { size : Coord Units.UiPixels, triangles : List (Sprite.Triangle Units.UiPixels) }
      -- Quads the mouse can drag along (`slider`).
    | Slider { id : id, size : Coord Units.UiPixels, triangles : List (Sprite.Triangle Units.UiPixels) }
      -- A picture in a file (`picture`): it is only read once it is in sight.
    | Picture { size : Coord Units.UiPixels, picture : LargeData WebViewer.Picture.Picture }
    | Empty
    | Viewport (ViewportData id) (Element id)
      -- What `lazyKeyed` made: its key (which call it was, with the arguments), and
      -- every `Lazy` inside it by key, so that reusing it reuses them too.
    | Lazy id (SeqDict id (Element id)) (Element id)
      -- Where in the source code the element was made: tools/wire puts each element a Ui
      -- function makes in one (see UiSource.elm), for the outline mode's UI Source Map (`sourcesAt`).
    | Sourced Source (Element id)
      -- An element with another in front of it that only shows while the mouse is over
      -- them (`showOnHover`).
    | OnHover { id : id, position : Coord Units.UiPixels, shown : Element id } (Element id)


type alias ViewportData id =
    { id : id
    , viewportHeight : Quantity Int Units.UiPixels
    }


type ElementState
    = TextInputState TextInput.Model
    | TextInputMultilineState TextInputMultiline.Model
    | CodeEditorState CodeEditor.Model
    | ViewportState ViewportModel
    | ButtonState ButtonPress


type alias Model id =
    { focus : Maybe id
    , uiState : UiState id
    , mouseStill : { at : Coord Units.UiPixels, seconds : Duration }
    }


{-| The state of every element that has any, under its id. An app is given every app's
(App.Event), so it is opaque: a state can be looked up by its id, and an app has only its own ids,
but nothing this module exposes may list the ids or the states, or say anything about all of them.
-}
type UiState id
    = UiState (SeqDict id ElementState)


init : Model id
init =
    { focus = Nothing, uiState = UiState SeqDict.empty, mouseStill = { at = Coord.origin, seconds = Quantity.zero } }


type alias ViewportModel =
    { offset : Quantity Float Units.UiPixels
    , target : Quantity Float Units.UiPixels

    -- Gliding after a touchpad scroll: UI pixels a second (positive is down), slowing
    -- down, and the lowest offset it can reach (the bottom of the content).
    , momentum : Float
    , bottom : Quantity Float Units.UiPixels

    -- While the mouse drags the scroll bar: how far below the top of the thumb it holds it.
    , grab : Maybe Int

    -- The scroll bar fades in (0 to 1) while the mouse is over the viewport, and widens
    -- (0 to 1) to the width it can be pressed in while the mouse is over that.
    , scrollbarShown : Float
    , scrollbarWidened : Float
    }


{-| A screenshot of an element, taken on a screen with the given UI scale, with the state of
each element with state (text inputs, viewports, buttons) copied from `model` into its
node, so that a screenshot doesn't hold the app's id types: those can change in a
migration, and the screenshot would have to change with them.
-}
elementToScreenshot : Time.Posix -> Units.UiScale -> Model id -> Element id -> Screenshot
elementToScreenshot time uiScale model element =
    let
        ( root, nodes ) =
            compact model element Interned.empty
    in
    { nodes = nodes, frame = { time = time, uiScale = uiScale, root = root } }


{-| The id of `element`'s node in `nodes`, adding it and the nodes it is made of to `nodes`
where they aren't in it yet.
-}
compact : Model id -> Element id -> Interned.Interner ElementCompact -> ( NodeId, Interned.Interner ElementCompact )
compact model element nodes =
    case element of
        TextInput data ->
            intern
                (CompactTextInput { state = getTextInput data.id model, style = data.style, isValid = data.isValid })
                nodes

        TextInputMultiline data ->
            intern (CompactTextInputMultiline { state = getTextInputMultiline data.id model, style = data.style }) nodes

        CodeEditor data ->
            intern
                (CompactCodeEditor
                    { state = getCodeEditor data.id model, style = data.style, underlines = data.underlines }
                )
                nodes

        Text data ->
            intern
                (CompactText { fontSize = data.fontSize, segments = data.segments, cachedSize = data.cachedSize })
                nodes

        Button data child ->
            let
                ( inFrontIds, nodes2 ) =
                    compactList model data.inFront nodes

                ( childId, nodes3 ) =
                    compact model child nodes2
            in
            intern
                (CompactButton
                    { state = getButton data.id model
                    , pad = data.pad
                    , style = data.style
                    , borderAndFillFocus = data.borderAndFillFocus
                    , borderAndFillHover = data.borderAndFillHover
                    , cachedSize = data.cachedSize
                    , inFront = inFrontIds
                    }
                    childId
                )
                nodes3

        Row data children ->
            let
                ( ids, nodes2 ) =
                    compactList model children nodes
            in
            intern (CompactRow data ids) nodes2

        Column data children ->
            let
                ( ids, nodes2 ) =
                    compactList model children nodes
            in
            intern (CompactColumn data ids) nodes2

        Single data child ->
            let
                ( childId, nodes2 ) =
                    compact model child nodes
            in
            intern
                (CompactSingle
                    { pad = data.pad, style = data.style, cachedSize = data.cachedSize, hasId = data.id /= Nothing }
                    childId
                )
                nodes2

        InFront data children ->
            let
                ( ids, nodes2 ) =
                    List.foldl
                        (\( position, child ) ( done, nodesSoFar ) ->
                            let
                                ( childId, nodesSoFar2 ) =
                                    compact model child nodesSoFar
                            in
                            ( ( position, childId ) :: done, nodesSoFar2 )
                        )
                        ( [], nodes )
                        children
            in
            intern (CompactInFront data (List.reverse ids)) nodes2

        Quads data ->
            intern (CompactQuads data) nodes

        Slider data ->
            intern (CompactQuads { size = data.size, triangles = data.triangles }) nodes

        Picture data ->
            let
                ( position, shown ) =
                    fitted data

                ( id, nodes2 ) =
                    intern (CompactPicture shown) nodes
            in
            intern (CompactInFront { cachedSize = data.size } [ ( position, id ) ]) nodes2

        Empty ->
            intern CompactEmpty nodes

        Viewport data child ->
            let
                ( childId, nodes2 ) =
                    compact model child nodes
            in
            intern
                (CompactViewport { state = getViewport data.id model, viewportHeight = data.viewportHeight } childId)
                nodes2

        Lazy _ _ child ->
            compact model child nodes

        Sourced _ child ->
            compact model child nodes

        OnHover _ child ->
            compact model child nodes


compactList :
    Model id
    -> List (Element id)
    -> Interned.Interner ElementCompact
    -> ( List NodeId, Interned.Interner ElementCompact )
compactList model elements nodes =
    List.foldl
        (\element ( done, nodesSoFar ) ->
            let
                ( id, nodesSoFar2 ) =
                    compact model element nodesSoFar
            in
            ( id :: done, nodesSoFar2 )
        )
        ( [], nodes )
        elements
        |> Tuple.mapFirst List.reverse


intern : ElementCompact -> Interned.Interner ElementCompact -> ( NodeId, Interned.Interner ElementCompact )
intern node nodes =
    Interned.intern node nodes |> Tuple.mapFirst Interned.id


{-| The next Int id, and the state of the elements given ids so far.
-}
type alias ScreenshotIds =
    { next : Int, uiState : SeqDict Int ElementState }


{-| A new Int id, with the element's state (if it has any) kept under it.
-}
screenshotId : Maybe ElementState -> ScreenshotIds -> ( ScreenshotIds, Int )
screenshotId maybeState acc =
    ( { next = acc.next + 1
      , uiState =
            case maybeState of
                Just state ->
                    SeqDict.insert acc.next state acc.uiState

                Nothing ->
                    acc.uiState
      }
    , acc.next
    )


{-| The most elements inside each other in a screenshot.
-}
maxDepth : Int
maxDepth =
    10000


{-| A screenshot as an element that `viewList` can draw: its Ints ids are counted from 0 in
the order they come in the tree, with the state of each element with state under its id.
-}
expand : Int -> Interned.Interner ElementCompact -> NodeId -> ScreenshotIds -> ( ScreenshotIds, Element Int )
expand stepsLeft nodes nodeId acc =
    if stepsLeft <= 0 then
        ( acc, Empty )

    else
        case Interned.byId nodeId nodes |> Maybe.map Interned.value of
            Just (CompactTextInput data) ->
                screenshotId (Just (TextInputState data.state)) acc
                    |> Tuple.mapSecond (\id -> TextInput { id = id, style = data.style, isValid = data.isValid })

            Just (CompactTextInputMultiline data) ->
                screenshotId (Just (TextInputMultilineState data.state)) acc
                    |> Tuple.mapSecond (\id -> TextInputMultiline { id = id, style = data.style })

            Just (CompactCodeEditor data) ->
                screenshotId (Just (CodeEditorState data.state)) acc
                    |> Tuple.mapSecond (\id -> CodeEditor { id = id, style = data.style, underlines = data.underlines })

            Just (CompactText data) ->
                ( acc
                , Text
                    { fontSize = data.fontSize
                    , segments = data.segments
                    , unwrapped = data.segments
                    , cachedSize = data.cachedSize
                    , linkId = Nothing
                    }
                )

            Just (CompactButton data child) ->
                let
                    ( acc2, id ) =
                        screenshotId (Just (ButtonState data.state)) acc

                    ( acc3, inFrontElements ) =
                        expandList (stepsLeft - 1) nodes data.inFront acc2

                    ( acc4, child2 ) =
                        expand (stepsLeft - 1) nodes child acc3
                in
                ( acc4
                , Button
                    { id = id
                    , pad = data.pad
                    , style = data.style
                    , borderAndFillFocus = data.borderAndFillFocus
                    , borderAndFillHover = data.borderAndFillHover
                    , cachedSize = data.cachedSize
                    , inFront = inFrontElements
                    }
                    child2
                )

            Just (CompactRow data children) ->
                expandList (stepsLeft - 1) nodes children acc |> Tuple.mapSecond (Row data)

            Just (CompactColumn data children) ->
                expandList (stepsLeft - 1) nodes children acc |> Tuple.mapSecond (Column data)

            Just (CompactSingle data child) ->
                let
                    ( acc2, maybeId ) =
                        if data.hasId then
                            screenshotId Nothing acc |> Tuple.mapSecond Just

                        else
                            ( acc, Nothing )

                    ( acc3, child2 ) =
                        expand (stepsLeft - 1) nodes child acc2
                in
                ( acc3
                , Single { pad = data.pad, style = data.style, cachedSize = data.cachedSize, id = maybeId } child2
                )

            Just (CompactInFront data children) ->
                List.foldl
                    (\( position, child ) ( acc2, done ) ->
                        let
                            ( acc3, child2 ) =
                                expand (stepsLeft - 1) nodes child acc2
                        in
                        ( acc3, ( position, child2 ) :: done )
                    )
                    ( acc, [] )
                    children
                    |> Tuple.mapSecond (\done -> InFront data (List.reverse done))

            Just (CompactQuads data) ->
                ( acc, Quads data )

            Just (CompactPicture data) ->
                ( acc, stretchedImage data )

            Just CompactEmpty ->
                ( acc, Empty )

            Just (CompactViewport data child) ->
                let
                    ( acc2, id ) =
                        screenshotId (Just (ViewportState data.state)) acc

                    ( acc3, child2 ) =
                        expand (stepsLeft - 1) nodes child acc2
                in
                ( acc3, Viewport { id = id, viewportHeight = data.viewportHeight } child2 )

            Nothing ->
                ( acc, Empty )


expandList :
    Int
    -> Interned.Interner ElementCompact
    -> List NodeId
    -> ScreenshotIds
    -> ( ScreenshotIds, List (Element Int) )
expandList stepsLeft nodes ids acc =
    List.foldl
        (\id ( acc2, done ) ->
            let
                ( acc3, element ) =
                    expand stepsLeft nodes id acc2
            in
            ( acc3, element :: done )
        )
        ( acc, [] )
        ids
        |> Tuple.mapSecond List.reverse


{-| A screenshot as an element with Int ids, and the state of its elements under them.
-}
screenshotElement : Screenshot -> ( Model Int, Element Int )
screenshotElement screenshot =
    let
        ( acc, element ) =
            expand maxDepth screenshot.nodes screenshot.frame.root { next = 0, uiState = SeqDict.empty }
    in
    ( { init | uiState = UiState acc.uiState }, element )


{-| How big a screenshot is, in UI pixels.
-}
screenshotSize : Screenshot -> Coord Units.UiPixels
screenshotSize screenshot =
    sizeHelper (Tuple.second (screenshotElement screenshot))


{-| What a screenshot looked like, as triangles for a screen with the given UI scale (the
same ones `view` makes), with its top left corner at 0, 0. Nothing is hovered or focused.
-}
screenshotView : Screenshot -> List (Sprite.Triangle Units.DevicePixels)
screenshotView screenshot =
    let
        ( uiState, element ) =
            screenshotElement screenshot
    in
    viewList
        uiState
        screenshot.frame.time
        screenshot.frame.uiScale
        False
        Nothing
        { topLeft = Coord.origin, bottomRight = sizeHelper element }
        Coord.origin
        element


{-| Stop every glide (a finger touched the touchpad).
-}
stopMomentum : Model id -> Model id
stopMomentum model =
    { model
        | uiState =
            mapStates
                (\_ value ->
                    case value of
                        ViewportState viewportModel ->
                            ViewportState (Scroll.stop viewportModel)

                        TextInputState _ ->
                            value

                        TextInputMultilineState multiline ->
                            TextInputMultilineState (Scroll.stop multiline)

                        CodeEditorState editor ->
                            CodeEditorState (Scroll.stop editor)

                        ButtonState _ ->
                            value
                )
                model.uiState
    }


{-| The mouse button went up: let go of any scroll bar (a viewport's or a text editor's).
-}
onMouseUp : Model id -> Model id
onMouseUp model =
    { model
        | uiState =
            mapStates
                (\_ value ->
                    case value of
                        ViewportState viewportModel ->
                            ViewportState { viewportModel | grab = Nothing }

                        TextInputState _ ->
                            value

                        TextInputMultilineState multiline ->
                            TextInputMultilineState (TextInputMultiline.mouseUp multiline)

                        CodeEditorState editor ->
                            CodeEditorState (CodeEditor.mouseUp editor)

                        ButtonState _ ->
                            value
                )
                model.uiState
    }


setFocus : Maybe id -> Model id -> Model id
setFocus maybe model =
    { model | focus = maybe }


{-| The state of one element, from a Model or an app's App.Event.
-}
getState : id -> { a | uiState : UiState id } -> Maybe ElementState
getState id model =
    let
        (UiState states) =
            model.uiState
    in
    SeqDict.get id states


insertState : id -> ElementState -> UiState id -> UiState id
insertState id state (UiState states) =
    UiState (SeqDict.insert id state states)


{-| Changes the state of every element.
-}
mapStates : (id -> ElementState -> ElementState) -> UiState id -> UiState id
mapStates change (UiState states) =
    UiState (SeqDict.map change states)


getViewport : id -> Model id -> ViewportModel
getViewport id model =
    case getState id model of
        Just (ViewportState viewportModel) ->
            viewportModel

        _ ->
            initViewportModel


{-| Scrolls a viewport so that `pixels` of its content are above it, at once. Past the end of
the content shows the end.
-}
scrollViewportTo : id -> Int -> Model id -> Model id
scrollViewportTo id pixels model =
    let
        viewportModel : ViewportModel
        viewportModel =
            getViewport id model

        offset : Quantity Float Units.UiPixels
        offset =
            Units.ui (negate (toFloat (max 0 pixels)))
    in
    insertElement id (ViewportState { viewportModel | offset = offset, target = offset, momentum = 0 }) model


{-| How far the viewport `id` in `element` is scrolled down from the top of its content, and
how far down it can scroll, in UI pixels. For apps whose content grows while it is shown (a
chat): compare it before and after to keep the same part in view, or to stay at the bottom.
-}
viewportScroll : id -> Element id -> Model id -> Maybe { scrolled : Float, maxScroll : Float }
viewportScroll id element model =
    case findElement id element of
        Just (Viewport data child) ->
            Just
                { scrolled = negate (Quantity.unwrap (shownViewport data child model).offset)
                , maxScroll = Quantity.unwrap (maxScroll data.viewportHeight (sizeHelper child))
                }

        _ ->
            Nothing


{-| A viewport's state, its offset kept inside its content as it is now: content that got
shorter (a list that lost items) would otherwise show blank, scrolled past its end.
-}
shownViewport :
    { a | id : id, viewportHeight : Quantity Int Units.UiPixels }
    -> Element id
    -> Model id
    -> ViewportModel
shownViewport data child model =
    let
        state : ViewportModel
        state =
            getViewport data.id model

        clamp : Quantity Float Units.UiPixels -> Quantity Float Units.UiPixels
        clamp =
            clampScroll data.viewportHeight (sizeHelper child)
    in
    { state | offset = clamp state.offset, target = clamp state.target }


getTextInput : id -> { a | uiState : UiState id } -> TextInput.Model
getTextInput id model =
    case getState id model of
        Just (TextInputState data) ->
            data

        _ ->
            TextInput.init


getTextInputMultiline : id -> { a | uiState : UiState id } -> TextInputMultiline.Model
getTextInputMultiline id model =
    case getState id model of
        Just (TextInputMultilineState data) ->
            data

        _ ->
            TextInputMultiline.init


getCodeEditor : id -> { a | uiState : UiState id } -> CodeEditor.Model
getCodeEditor id model =
    case getState id model of
        Just (CodeEditorState data) ->
            data

        _ ->
            CodeEditor.init


getButton : id -> Model id -> ButtonPress
getButton id model =
    case getState id model of
        Just (ButtonState data) ->
            data

        _ ->
            { buttonDown = Nothing }


{-| A frame went by: viewports glide or ease to where they are scrolling to, and the
text editors' animations move on. The scroll bars' fading is `fadeScrollbars`, which `draw`
does: it needs what is under the mouse, which takes building the whole UI, and replaying
the message log (Persist.elm) has thousands of frames, so it mustn't do that for each.
-}
onAnimationFrame : Duration -> Coord Units.UiPixels -> Model id -> Model id
onAnimationFrame timeElapsed mouse model =
    { model
        | mouseStill =
            if mouse == model.mouseStill.at then
                { at = mouse, seconds = Quantity.plus model.mouseStill.seconds timeElapsed }

            else
                { at = mouse, seconds = Quantity.zero }
        , uiState =
            mapStates
                (\_ value ->
                    case value of
                        TextInputState _ ->
                            value

                        TextInputMultilineState multiline ->
                            Scroll.animate timeElapsed multiline |> TextInputMultilineState

                        CodeEditorState editor ->
                            Scroll.animate timeElapsed editor |> CodeEditorState

                        ButtonState _ ->
                            value

                        ViewportState viewportModel ->
                            Scroll.animate timeElapsed viewportModel |> ViewportState
                )
                model.uiState
    }


{-| After `onAnimationFrame`, as a frame is drawn. `hovered` is what `hoverIdOnly` gives
for the mouse, at `mouse`: the scroll bars of the viewports under it fade in, and widen
if it is over them; the others fade out. Only how the scroll bars look changes, so it
doesn't matter that replaying the log leaves it out.
-}
fadeScrollbars :
    Duration
    -> Coord Units.UiPixels
    -> List ( id, { relativePositionToUi : Coord Units.UiPixels, ui : Element id } )
    -> Model id
    -> Model id
fadeScrollbars timeElapsed mouse hovered model =
    let
        -- The hovered elements with a scroll bar, whether the mouse is over their scroll
        -- bar, and their state if they don't have one yet.
        hoveredScrollbars : SeqDict id ( Bool, ElementState )
        hoveredScrollbars =
            List.foldl
                (\( id, { relativePositionToUi, ui } ) dict ->
                    case ui of
                        Viewport data child ->
                            SeqDict.insert
                                data.id
                                ( overScrollbar (Coord.minus relativePositionToUi mouse) data.viewportHeight child
                                , ViewportState initViewportModel
                                )
                                dict

                        TextInputMultiline data ->
                            SeqDict.insert
                                data.id
                                ( TextInputMultiline.overScrollbar
                                    data.style
                                    (Coord.minus relativePositionToUi mouse)
                                    (getTextInputMultiline id model)
                                , TextInputMultilineState TextInputMultiline.init
                                )
                                dict

                        CodeEditor data ->
                            SeqDict.insert
                                data.id
                                ( CodeEditor.overScrollbar
                                    data.style
                                    (Coord.minus relativePositionToUi mouse)
                                    (getCodeEditor id model)
                                , CodeEditorState CodeEditor.init
                                )
                                dict

                        _ ->
                            dict
                )
                SeqDict.empty
                hovered

        withHovered : UiState id
        withHovered =
            SeqDict.foldl
                (\id ( _, initState ) dict ->
                    case getState id { uiState = dict } of
                        Just _ ->
                            dict

                        Nothing ->
                            insertState id initState dict
                )
                model.uiState
                hoveredScrollbars

        scrollbarHovered : Bool -> id -> Scrollbar.IsHovered
        scrollbarHovered alwaysShow id =
            if not alwaysShow && (model.mouseStill.seconds |> Quantity.greaterThan (Duration.seconds 1)) then
                Scrollbar.IsNotHovered

            else
                case SeqDict.get id hoveredScrollbars |> Maybe.map Tuple.first of
                    Just True ->
                        Scrollbar.ScrollbarHovered

                    Just False ->
                        Scrollbar.ViewportHovered

                    Nothing ->
                        if alwaysShow then
                            Scrollbar.ViewportHovered

                        else
                            Scrollbar.IsNotHovered
    in
    { model
        | uiState =
            mapStates
                (\id value ->
                    case value of
                        TextInputState _ ->
                            value

                        TextInputMultilineState multiline ->
                            Scrollbar.fade timeElapsed (scrollbarHovered False id) multiline |> TextInputMultilineState

                        CodeEditorState editor ->
                            Scrollbar.fade timeElapsed (scrollbarHovered True id) editor |> CodeEditorState

                        ButtonState _ ->
                            value

                        ViewportState viewportModel ->
                            Scrollbar.fade timeElapsed (scrollbarHovered False id) viewportModel |> ViewportState
                )
                withHovered
    }


insertElement : id -> ElementState -> Model id -> Model id
insertElement id state model =
    { model | uiState = insertState id state model.uiState }


updateElement : id -> (Maybe ElementState -> Maybe ElementState) -> Model id -> Model id
updateElement id state model =
    let
        (UiState states) =
            model.uiState
    in
    { model | uiState = UiState (SeqDict.update id state states) }


onMouseDown :
    Time.Posix
    -> Bool
    -> Coord Units.UiPixels
    -> Coord Units.UiPixels
    -> id
    -> Element id
    -> Model id
    -> Model id
onMouseDown time shift relativePositionToUi cursor id element model =
    onMouseDownHelper time shift relativePositionToUi cursor id element model


onMouseDownHelper :
    Time.Posix
    -> Bool
    -> Coord Units.UiPixels
    -> Coord Units.UiPixels
    -> id
    -> Element id
    -> Model id
    -> Model id
onMouseDownHelper time shift relativePositionToUi cursor id element model =
    case element of
        TextInput textInput2 ->
            let
                state3 =
                    TextInput.mouseDown
                        time
                        shift
                        textInput2.style
                        cursor
                        relativePositionToUi
                        (getTextInput id model)
            in
            { model
                | uiState = insertState id (TextInputState state3) model.uiState
                , focus = Just id
            }

        TextInputMultiline textInput2 ->
            let
                state3 =
                    TextInputMultiline.mouseDown
                        time
                        shift
                        textInput2.style
                        cursor
                        relativePositionToUi
                        (getTextInputMultiline id model)
            in
            { model
                | uiState = insertState id (TextInputMultilineState state3) model.uiState
                , focus = Just id
            }

        CodeEditor editor ->
            let
                state3 =
                    CodeEditor.mouseDown
                        time
                        shift
                        editor.style
                        cursor
                        relativePositionToUi
                        (getCodeEditor id model)
            in
            { model
                | uiState = insertState id (CodeEditorState state3) model.uiState
                , focus = Just id
            }

        Text _ ->
            { model | focus = Nothing }

        Button _ _ ->
            { model
                | uiState =
                    insertState id
                        (buttonMouseDown
                            time
                            (Coord.toLocal relativePositionToUi cursor)
                            (getButton id model)
                            |> ButtonState
                        )
                        model.uiState
                , focus = Nothing
            }

        Row _ _ ->
            { model | focus = Nothing }

        Column _ _ ->
            { model | focus = Nothing }

        Single _ _ ->
            { model | focus = Nothing }

        InFront _ _ ->
            { model | focus = Nothing }

        Quads _ ->
            { model | focus = Nothing }

        Slider _ ->
            { model | focus = Just id }

        Picture _ ->
            { model | focus = Nothing }

        Empty ->
            { model | focus = Nothing }

        Viewport data child ->
            let
                childSize : Coord Units.UiPixels
                childSize =
                    sizeHelper child

                local : Coord Units.UiPixels
                local =
                    Coord.minus relativePositionToUi cursor

                viewportModel =
                    shownViewport data child model
            in
            if overScrollbar local data.viewportHeight child then
                case
                    Scrollbar.press
                        (viewportGeometry data.viewportHeight childSize)
                        (scrolled viewportModel.offset)
                        (Coord.yRaw local)
                of
                    Just pressed ->
                        { model
                            | uiState =
                                insertState
                                    data.id
                                    (ViewportState
                                        (scrollTo
                                            data.viewportHeight
                                            childSize
                                            pressed.scrolled
                                            { viewportModel | grab = Just pressed.grab }
                                        )
                                    )
                                    model.uiState
                            , focus = Just data.id
                        }

                    Nothing ->
                        { model | focus = Nothing }

            else
                { model | focus = Nothing }

        Lazy _ _ _ ->
            { model | focus = Nothing }

        Sourced _ child ->
            onMouseDownHelper time shift relativePositionToUi cursor id child model

        OnHover _ _ ->
            { model | focus = Nothing }


{-| The mouse moved with its button down after pressing the scroll bar of the viewport
`id` (found with `findInput`): move the thumb with it. `mouse` is in the UI pixels of the
display the viewport is on.
-}
dragScrollbar :
    id
    -> Coord Units.UiPixels
    ->
        { position : Coord Units.UiPixels
        , viewportHeight : Quantity Int Units.UiPixels
        , contentSize : Coord Units.UiPixels
        }
    -> Model id
    -> Model id
dragScrollbar id mouse { position, viewportHeight, contentSize } model =
    case getState id model of
        Just (ViewportState state) ->
            case state.grab of
                Just grab ->
                    { model
                        | uiState =
                            insertState
                                id
                                (ViewportState
                                    (scrollTo
                                        viewportHeight
                                        contentSize
                                        (Scrollbar.drag
                                            (viewportGeometry viewportHeight contentSize)
                                            grab
                                            (Coord.yRaw mouse - Coord.yRaw position)
                                        )
                                        state
                                    )
                                )
                                model.uiState
                    }

                Nothing ->
                    model

        _ ->
            model


{-| Scroll the content `pixels` down from its top, at once.
-}
scrollTo : Quantity Int Units.UiPixels -> Coord Units.UiPixels -> Float -> ViewportModel -> ViewportModel
scrollTo viewportHeight contentSize pixels state =
    let
        offset : Quantity Float Units.UiPixels
        offset =
            Units.ui (negate pixels) |> clampScroll viewportHeight contentSize
    in
    { state | offset = offset, target = offset, momentum = 0 }


{-| Scrolls a viewport as little as it takes to show the part of its content from `top` to
`bottom` (UI pixels from the top of the content). `height` is the viewport's height.
-}
scrollToShow : id -> { top : Int, bottom : Int, height : Int } -> Model id -> Model id
scrollToShow id { top, bottom, height } model =
    let
        state : ViewportModel
        state =
            getViewport id model

        -- How far down it is scrolled, or on its way to.
        down : Float
        down =
            scrolled state.target

        shown : Float
        shown =
            clamp (toFloat (bottom - height)) (toFloat top) down
    in
    insertElement id (ViewportState { state | target = Units.ui (negate shown), momentum = 0 }) model


onWheel : id -> Scroll.By -> Element id -> Model id -> Model id
onWheel id scrollBy element model =
    onWheelHelper id scrollBy element { model | mouseStill = { at = model.mouseStill.at, seconds = Quantity.zero } }


onWheelHelper : id -> Scroll.By -> Element id -> Model id -> Model id
onWheelHelper id scrollBy element model =
    case element of
        TextInput _ ->
            model

        TextInputMultiline textInput2 ->
            let
                state3 =
                    TextInputMultiline.scroll textInput2.style scrollBy (getTextInputMultiline id model)
            in
            { model | uiState = insertState id (TextInputMultilineState state3) model.uiState }

        CodeEditor editor ->
            let
                state3 =
                    CodeEditor.scroll editor.style scrollBy (getCodeEditor id model)
            in
            { model | uiState = insertState id (CodeEditorState state3) model.uiState }

        Text _ ->
            model

        Button _ _ ->
            model

        Row _ _ ->
            model

        Column _ _ ->
            model

        Single _ _ ->
            model

        InFront _ _ ->
            model

        Quads _ ->
            model

        Slider _ ->
            model

        Picture _ ->
            model

        Empty ->
            model

        Lazy _ _ _ ->
            model

        Sourced _ child ->
            onWheelHelper id scrollBy child model

        OnHover _ _ ->
            model

        Viewport data element2 ->
            let
                state3 : ViewportModel
                state3 =
                    scroll
                        scrollBy
                        (sizeHelper element2)
                        data
                        (case getState id model of
                            Just (ViewportState state2) ->
                                state2

                            _ ->
                                initViewportModel
                        )
            in
            { model | uiState = insertState id (ViewportState state3) model.uiState }


{-| Whether the wheel does something over this element. The wheel goes to the
innermost hovered element that scrolls, so wheeling over a button inside a viewport
scrolls the viewport.
-}
scrolls : Element id -> Bool
scrolls element =
    case element of
        Viewport _ _ ->
            True

        TextInputMultiline _ ->
            True

        CodeEditor _ ->
            True

        TextInput _ ->
            False

        Text _ ->
            False

        Button _ _ ->
            False

        Row _ _ ->
            False

        Column _ _ ->
            False

        Single _ _ ->
            False

        InFront _ _ ->
            False

        Quads _ ->
            False

        Slider _ ->
            False

        Picture _ ->
            False

        Empty ->
            False

        Lazy _ _ _ ->
            False

        Sourced _ child ->
            scrolls child

        OnHover _ _ ->
            False


initViewportModel : ViewportModel
initViewportModel =
    { offset = Quantity.zero
    , target = Quantity.zero
    , momentum = 0
    , bottom = Quantity.zero
    , grab = Nothing
    , scrollbarShown = 0
    , scrollbarWidened = 0
    }


scroll : Scroll.By -> Coord Units.UiPixels -> ViewportData id -> ViewportModel -> ViewportModel
scroll scrollBy size2 data model =
    Scroll.by scrollBy (maxScroll data.viewportHeight size2) model


{-| Keep an offset between the top of the content and its bottom. Content no taller than
the viewport doesn't scroll at all.
-}
clampScroll :
    Quantity Int Units.UiPixels
    -> Coord Units.UiPixels
    -> Quantity Float Units.UiPixels
    -> Quantity Float Units.UiPixels
clampScroll viewportHeight contentSize offset =
    Quantity.clamp (Quantity.negate (maxScroll viewportHeight contentSize)) Quantity.zero offset


{-| How far the content can scroll: how much taller it is than the inside of the
viewport, or 0.
-}
maxScroll : Quantity Int Units.UiPixels -> Coord Units.UiPixels -> Quantity Float Units.UiPixels
maxScroll viewportHeight contentSize =
    Coord.y contentSize
        |> Quantity.minus (insideHeight viewportHeight)
        |> Quantity.max Quantity.zero
        |> Quantity.toFloatQuantity


{-| How tall the inside of a viewport (and its scroll bar) is: its height less the outline.
-}
insideHeight : Quantity Int Units.UiPixels -> Quantity Int Units.UiPixels
insideHeight viewportHeight =
    viewportHeight |> Quantity.max Quantity.zero


{-| A viewport's scroll bar: its track is the inside of the viewport.
-}
viewportGeometry : Quantity Int Units.UiPixels -> Coord Units.UiPixels -> Scrollbar.Geometry
viewportGeometry viewportHeight contentSize =
    { track = Quantity.unwrap (insideHeight viewportHeight), content = Coord.yRaw contentSize }


{-| How far a viewport's content is scrolled down (its offset is how far it is moved up).
-}
scrolled : Quantity Float Units.UiPixels -> Float
scrolled offset =
    negate (Quantity.unwrap offset)


{-| Whether a point (from the viewport's top left) is on the scroll bar: in the strip
down the right of its inside, when its content scrolls. The scroll bar lies over the
content there.
-}
overScrollbar : Coord Units.UiPixels -> Quantity Int Units.UiPixels -> Element id -> Bool
overScrollbar point viewportHeight child =
    let
        childSize : Coord Units.UiPixels
        childSize =
            sizeHelper child
    in
    Scrollbar.isOver
        (viewportGeometry viewportHeight childSize)
        (Coord.minus (Coord.xy (Coord.xRaw childSize - Scrollbar.width) 0) point)


type Style
    = NoBorderOrFill
    | BorderOnly { borderWidth : Int, borderColor : Color }
    | FillOnly Color
    | BorderAndFill { borderWidth : Int, borderColor : Color, fillColor : Color }
      -- A fill with a faint grid of dots over it (Sprite.dotGrid): app windows.
    | BorderFillAndDots { borderWidth : Int, borderColor : Color, fillColor : Color, dotColor : Color }


{-| Room left empty around an element's child, on each side (UI pixels).
-}
type alias Padding =
    { top : Int, bottom : Int, left : Int, right : Int }


noPadding : Padding
noPadding =
    { top = 0, bottom = 0, left = 0, right = 0 }


{-| `x` on the left and right, `y` on the top and bottom.
-}
padXY : Int -> Int -> Padding
padXY x y =
    { top = y, bottom = y, left = x, right = x }


{-| Where the child goes, from the element's top left.
-}
paddingTopLeft : Padding -> Coord Units.UiPixels
paddingTopLeft pad =
    Coord.xy pad.left pad.top



-- TEXT


{-| Black text in the small regular sans font. '\\n' starts a new line. For any other
size or font use `monoText` or `customText`.
-}
text : String -> Element id
text =
    colorText Color.textColor


{-| `text` in a given colour.
-}
colorText : Color -> String -> Element id
colorText color string =
    customText
        Sprite.Small
        [ { text = string, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing } ]


bigText : String -> Element id
bigText string =
    customText
        Sprite.Big
        [ { text = string
          , color = Color.textColor
          , font = Sprite.Sans Sprite.Regular
          , decorations = []
          , link = Nothing
          }
        ]


{-| Black text in the small monospace font. '\\n' starts a new line.
-}
monoText : String -> Element id
monoText =
    monoColorText Color.textColor


{-| `monoText` in a given colour.
-}
monoColorText : Color -> String -> Element id
monoColorText color string =
    customText Sprite.Small [ { text = string, color = color, font = Sprite.Mono, decorations = [], link = Nothing } ]


{-| Runs of text one after another, each in its own colour and font. They all share one
font size, so every line is the same height whichever fonts it mixes. '\\n' in any of
them starts a new line. It's laid out the same at every UI scale (see Sprite).

    Ui.customText Sprite.Small
        [ { text = "Run ", color = Color.textColor, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing }
        , { text = "make check", color = Color.textColor, font = Sprite.Mono, decorations = [ Sprite.Underline ], link = Nothing }
        , { text = " first.", color = Color.textColor, font = Sprite.Sans Sprite.Italic, decorations = [], link = Nothing }
        ]

Each segment's `decorations` underline it or strike it through (see Sprite.Decoration).

-}
customText : Sprite.FontSize -> List Sprite.Segment -> Element id
customText fontSize segments =
    Text
        { fontSize = fontSize
        , segments = segments
        , unwrapped = segments
        , cachedSize = Sprite.customTextSize fontSize segments
        , linkId = Nothing
        }


{-| `customText` with word wrap: lines are broken between words so that none is wider
than `maxWidth` (see Sprite.wrapLines). '\\n' still starts a new line too.
-}
customTextWrapped : Sprite.FontSize -> Quantity Int Units.UiPixels -> List Sprite.Segment -> Element id
customTextWrapped fontSize maxWidth segments =
    let
        ( wrapped, cachedSize ) =
            Sprite.wrapWithSize fontSize maxWidth segments
    in
    Text { fontSize = fontSize, segments = wrapped, unwrapped = segments, cachedSize = cachedSize, linkId = Nothing }


{-| Makes the segments of a text that have a `link` hoverable: over one, `hover` finds the
text with this id, and the mouse cursor is a hand. `linkAt` then says which link. Anything but a text is left as it is.
-}
links : id -> Element id -> Element id
links id element =
    linksHelper id element


linksHelper : id -> Element id -> Element id
linksHelper id element =
    case element of
        Text data ->
            Text { data | linkId = Just id }

        -- What the UI Source Map's code generator wraps an element in.
        Sourced source child ->
            Sourced source (linksHelper id child)

        -- What `fitTo` pads or clips a text with.
        Single data child ->
            Single data (linksHelper id child)

        _ ->
            element


{-| The address of the link under a point, if the element is a text with links and the
point is on one.
-}
linkAt : Coord Units.UiPixels -> Element id -> Maybe String
linkAt point element =
    linkAtHelper point element


linkAtHelper : Coord Units.UiPixels -> Element id -> Maybe String
linkAtHelper point element =
    case element of
        Text data ->
            Sprite.linkAt data.fontSize data.segments point

        Sourced _ child ->
            linkAtHelper point child

        _ ->
            Nothing



-- TEXT INPUTS


textInput : { id : id, style : TextInput.Style, isValid : Bool } -> Element id
textInput data =
    TextInput data


{-| A text box with many lines that shows its text styled as it is typed. `segments` is the box's
text (from `getTextInputMultiline`) cut up into looks: every character is in one, markup such as
the stars around \*bold\* too. The box is as tall as its text, from `minLines` to `maxLines`, and shows
`placeholder` while it is empty. Its state is a `TextInputMultilineState`.
-}
richTextInput : RichTextInput id -> Element id
richTextInput data =
    TextInputMultiline { id = data.id, style = TextInputMultiline.rich data }


type alias RichTextInput id =
    { id : id
    , width : Quantity Int Units.UiPixels
    , fontSize : Sprite.FontSize
    , minLines : Int
    , maxLines : Int
    , placeholder : String
    , segments : List TextInputMultiline.Segment
    }


{-| The state of a `richTextInput` that the app puts text in, scrolled to its cursor. `segments` are
that text's.
-}
richTextInputState : RichTextInput id -> TextInput.State -> ElementState
richTextInputState data state =
    TextInputMultilineState (TextInputMultiline.withState (TextInputMultiline.rich data) state)


{-| The Code app's text box (CodeEditor.elm).
-}
codeEditor : { id : id, style : CodeEditor.Style, underlines : CodeEditor.Underlines } -> Element id
codeEditor data =
    CodeEditor data



-- BUTTONS


empty : Element id
empty =
    Empty


button : { id : id, pad : Padding } -> Element id -> Element id
button data child =
    customButton
        { id = data.id
        , pad = data.pad
        , inFront = []
        , style = defaultButtonBorderAndFill
        , borderAndFillFocus = defaultButtonBorderAndFillFocus
        }
        child


defaultElBorderAndFill : Style
defaultElBorderAndFill =
    BorderAndFill { borderWidth = 2, borderColor = Color.outlineColor, fillColor = Color.fillColor }


defaultButtonBorderAndFill : Style
defaultButtonBorderAndFill =
    BorderAndFill { borderWidth = 2, borderColor = Color.outlineColor, fillColor = Color.fillColor2 }


defaultButtonBorderAndFillFocus : Style
defaultButtonBorderAndFillFocus =
    BorderAndFill { borderWidth = 2, borderColor = Color.focusedUiColor, fillColor = Color.fillColor2 }


defaultButtonBorderAndFillHover : Style
defaultButtonBorderAndFillHover =
    BorderAndFill { borderWidth = 2, borderColor = Color.outlineColor, fillColor = Color.fillColor3 }


windowBorderAndFill : Style
windowBorderAndFill =
    BorderFillAndDots
        { borderWidth = 1
        , borderColor = Color.outlineColor
        , fillColor = Color.fillColor
        , dotColor = Color.dotGridColor
        }


customButton :
    { id : id
    , pad : Padding
    , inFront : List (Element id)
    , style : Style
    , borderAndFillFocus : Style
    }
    -> Element id
    -> Element id
customButton data child =
    Button
        { id = data.id
        , pad = data.pad
        , inFront = data.inFront
        , style = data.style
        , borderAndFillFocus = data.borderAndFillFocus
        , borderAndFillHover = defaultButtonBorderAndFillHover
        , cachedSize = paddedSize data.pad child
        }
        child


{-| A button that is lighter while it is selected, for the rows of a list, colour swatches and
the like. For something on or off use `checkbox`, and for a few choices `radioRow` or `radioColumn`.
-}
selectableButton : { id : id, pad : Padding } -> Bool -> Element id -> Element id
selectableButton data isSelected child =
    let
        fill =
            if isSelected then
                Color.highlightColor

            else
                Color.fillColor2
    in
    customButton
        { id = data.id
        , pad = data.pad
        , inFront = []
        , style = BorderAndFill { borderWidth = 2, borderColor = Color.outlineColor, fillColor = fill }
        , borderAndFillFocus = BorderAndFill { borderWidth = 2, borderColor = Color.focusedUiColor, fillColor = fill }
        }
        child


{-| A `button` that turns something on or off, with a box to the left of its content that is
ticked while it is on. The app flips it in its `onClick`. For picking one of several choices, use
`radioRow` or `radioColumn`.
-}
checkbox : { id : id, pad : Padding, isChecked : Bool } -> Element id -> Element id
checkbox { id, pad, isChecked } child =
    button
        { id = id, pad = pad }
        (row 6
            [ center
                { size = Coord.xy checkboxSize (max checkboxSize (Coord.yRaw (sizeHelper child))) }
                (checkboxBox isChecked)
            , child
            ]
        )


checkboxSize : Int
checkboxSize =
    16


checkboxBox : Bool -> Element id
checkboxBox isChecked =
    let
        boxSize : Coord Units.UiPixels
        boxSize =
            Coord.xy checkboxSize checkboxSize

        square : Color -> Int -> List (Sprite.Triangle Units.UiPixels)
        square color inset =
            Sprite.rectangle color
                { topLeft = Coord.origin, bottomRight = boxSize }
                (Coord.xy inset inset)
                (Coord.xy (checkboxSize - 2 * inset) (checkboxSize - 2 * inset))

        -- A line of the tick, 3 tall all along. Both go at 45 degrees, as slanted edges
        -- aren't smoothed.
        stroke : ( Float, Float ) -> ( Float, Float ) -> List (Sprite.Triangle Units.UiPixels)
        stroke ( x1, y1 ) ( x2, y2 ) =
            [ Sprite.triangle Color.white ( x1, y1 ) ( x2, y2 ) ( x2, y2 + 3 )
            , Sprite.triangle Color.white ( x1, y1 ) ( x2, y2 + 3 ) ( x1, y1 + 3 )
            ]
    in
    Quads
        { size = boxSize
        , triangles =
            if isChecked then
                square Color.focusedUiColor 0 ++ stroke ( 3, 7 ) ( 6, 10 ) ++ stroke ( 6, 10 ) ( 13, 3 )

            else
                square Color.outlineColor 0 ++ square Color.fillColor3 2
        }


{-| One of the choices of a radio button. Clicks on it arrive in the app's `onClick`, as a
button's do.
-}
type alias RadioOption id =
    { id : id, isSelected : Bool, label : Element id }


{-| Choices of which one is selected, side by side with no gap between them, and rounded at both
ends of the row. The padding is around each label.
-}
radioRow : Padding -> List (RadioOption id) -> Element id
radioRow pad options =
    radioRows pad [ options ]


{-| A `radioRow` that chooses which section of the UI shows. It has no border below, as it sits
right on top of the section (`tabSection`), with no gap:

    Ui.columnFromTop 0
        [ Ui.fixed2 (Ui.tabRow pad tabs)
        , Ui.tabSection (Ui.padXY 6 6) section
        ]

Buttons beside the tabs look best if they are less tall, so that they don't touch the section.

-}
tabRow : Padding -> List (RadioOption id) -> Element id
tabRow pad options =
    joinedOptions { hasBottomBorder = False } pad [ options ]


{-| The section that a `tabRow` on top of it chose. The padding is inside its border.
-}
tabSection : Padding -> (TargetSize -> Element id) -> TargetSize -> Element id
tabSection pad =
    el2
        { pad =
            { top = pad.top + radioBorder
            , bottom = pad.bottom + radioBorder
            , left = pad.left + radioBorder
            , right = pad.right + radioBorder
            }
        , style = defaultElBorderAndFill
        }


{-| A `tabSection` that is one viewport, with the padding around what scrolls in it.
-}
tabViewport : Padding -> id -> (TargetSize -> Element id) -> TargetSize -> Element id
tabViewport pad id content =
    let
        -- The viewport's own outline goes over the inner part of the section's border.
        around : Int
        around =
            radioBorder - viewportOutlineWidth
    in
    el2 { pad = padXY around around, style = defaultElBorderAndFill }
        (viewport2 id
            (el2
                { pad =
                    { top = pad.top + viewportOutlineWidth
                    , bottom = pad.bottom + viewportOutlineWidth
                    , left = pad.left + viewportOutlineWidth
                    , right = pad.right + viewportOutlineWidth
                    }
                , style = NoBorderOrFill
                }
                content
            )
        )


{-| `radioRow` with the choices under each other, all as wide as the widest.
-}
radioColumn : Padding -> List (RadioOption id) -> Element id
radioColumn pad options =
    radioRows pad (List.map List.singleton options)


{-| `radioRow` for more choices than fit in one row. Together the rows are one rectangle, and the
choices in a row are equally wide.
-}
radioRows : Padding -> List (List (RadioOption id)) -> Element id
radioRows pad rows =
    joinedOptions { hasBottomBorder = True } pad rows


joinedOptions : { hasBottomBorder : Bool } -> Padding -> List (List (RadioOption id)) -> Element id
joinedOptions { hasBottomBorder } pad rows =
    let
        shownRows : List (List (RadioOption id))
        shownRows =
            List.filter (\options -> not (List.isEmpty options)) rows

        naturalSize : RadioOption id -> Coord Units.UiPixels
        naturalSize option =
            paddedSize pad option.label

        widest : List (RadioOption id) -> Int
        widest options =
            List.map (\option -> Coord.xRaw (naturalSize option)) options |> List.maximum |> Maybe.withDefault 0

        width : Int
        width =
            List.map (\options -> widest options * List.length options) shownRows |> List.maximum |> Maybe.withDefault 0

        rowView : Int -> List (RadioOption id) -> Element id
        rowView rowIndex options =
            let
                count : Int
                count =
                    List.length options

                height : Int
                height =
                    List.map (\option -> Coord.yRaw (naturalSize option)) options |> List.maximum |> Maybe.withDefault 0

                -- A lone row has nothing to line up with, so there each choice is as wide as it is.
                optionWidth : Int -> RadioOption id -> Int
                optionWidth index option =
                    if List.length shownRows == 1 then
                        Coord.xRaw (naturalSize option)

                    else
                        -- Rounded so that they add up to `width`.
                        width * (index + 1) // count - width * index // count

                optionView : Int -> RadioOption id -> Element id
                optionView index option =
                    radioOption
                        { isLeft = index == 0
                        , isRight = index == count - 1
                        , isTop = rowIndex == 0
                        , isBottom = hasBottomBorder && rowIndex == List.length shownRows - 1
                        }
                        (Coord.xy (optionWidth index option) height)
                        option
            in
            row 0 (List.indexedMap optionView options)
    in
    column 0 (List.indexedMap rowView shownRows)


{-| `edges` says which edges of the whole radio button the option is at, leaving out one with no
border. The line between two options belongs to the one on the right or below.
-}
radioOption :
    { isLeft : Bool, isRight : Bool, isTop : Bool, isBottom : Bool }
    -> Coord Units.UiPixels
    -> RadioOption id
    -> Element id
radioOption edges optionSize { id, isSelected, label } =
    let
        rounded : { topLeft : Bool, topRight : Bool, bottomLeft : Bool, bottomRight : Bool }
        rounded =
            { topLeft = edges.isTop && edges.isLeft
            , topRight = edges.isTop && edges.isRight
            , bottomLeft = edges.isBottom && edges.isLeft
            , bottomRight = edges.isBottom && edges.isRight
            }

        borderAt : Bool -> Int
        borderAt isEdge =
            if isEdge then
                radioBorder

            else
                0

        shape : Color -> Element id
        shape color =
            Quads
                { size = optionSize
                , triangles =
                    Sprite.roundedRectangle Color.outlineColor radioOutsideDisc rounded Coord.origin optionSize
                        ++ Sprite.roundedRectangle
                            color
                            radioInsideDisc
                            rounded
                            (Coord.xy radioBorder radioBorder)
                            (optionSize
                                |> Coord.minus
                                    (Coord.xy
                                        (radioBorder + borderAt edges.isRight)
                                        (radioBorder + borderAt edges.isBottom)
                                    )
                            )
                }
    in
    inFront
        [ ( Coord.origin
          , if isSelected then
                shape Color.radioSelectedColor

            else
                showOnHover id ( Coord.origin, shape Color.fillColor3 ) (shape Color.fillColor2)
          )

        -- Its own border and fill would be over the rounded corners, so it has none.
        , ( Coord.origin
          , Button
                { id = id
                , pad = noPadding
                , inFront = []
                , style = NoBorderOrFill
                , borderAndFillFocus = NoBorderOrFill
                , borderAndFillHover = NoBorderOrFill
                , cachedSize = optionSize
                }
                (center { size = optionSize } label)
          )
        ]


radioBorder : Int
radioBorder =
    2


radioOutsideDisc : Sprite.Disc
radioOutsideDisc =
    Sprite.disc 6


radioInsideDisc : Sprite.Disc
radioInsideDisc =
    Sprite.disc (6 - radioBorder)



-- LAYOUT


paddedSize : Padding -> Element id -> Coord Units.UiPixels
paddedSize pad child =
    Coord.plus (Coord.xy (pad.left + pad.right) (pad.top + pad.bottom)) (sizeHelper child)


{-| Children beside each other, each centered vertically in the height of the tallest, so
that buttons, text and text inputs of different heights line up. For panels, or text of
several lines beside something small, see `rowTop`.
-}
row : Int -> List (Element id) -> Element id
row gap children =
    let
        height : Quantity Int Units.UiPixels
        height =
            List.foldl (\child tallest -> Quantity.max (Coord.y (sizeHelper child)) tallest) Quantity.zero children
    in
    rowTop gap (List.map (centerY height) children)


{-| A `row` whose children all end at the bottom.
-}
rowBottom : Int -> List (Element id) -> Element id
rowBottom gap children =
    let
        height : Quantity Int Units.UiPixels
        height =
            List.foldl (\child tallest -> Quantity.max (Coord.y (sizeHelper child)) tallest) Quantity.zero children
    in
    rowTop gap (List.map (alignY 2 height) children)


{-| A `row` whose children all start at the top.
-}
rowTop : Int -> List (Element id) -> Element id
rowTop data children =
    let
        children2 =
            List.filterMap
                (\a ->
                    if a == Empty then
                        Nothing

                    else
                        Just a
                )
                children
    in
    Row { gap = data, cachedSize = rowSize data children2 } children2


column : Int -> List (Element id) -> Element id
column gap children =
    let
        children2 =
            List.filterMap
                (\a ->
                    if a == Empty then
                        Nothing

                    else
                        Just a
                )
                children
    in
    Column { gap = gap, cachedSize = columnSize gap children2 } children2


el : { pad : Padding, style : Style } -> Element id -> Element id
el data child =
    Single
        { pad = data.pad
        , style = data.style
        , cachedSize = paddedSize data.pad child
        , id = Nothing
        }
        child


{-| An `el` that `hover` finds, so a click anywhere on it (and not on a button in it) is a
click on `id`. For windows, so clicking one gives it the keyboard.
-}
elWithId : id -> { pad : Padding, style : Style } -> Element id -> Element id
elWithId id data child =
    Single
        { pad = data.pad
        , style = data.style
        , cachedSize = paddedSize data.pad child
        , id = Just id
        }
        child


{-| `child`, with `shown` in front of it at this place (from its top left corner) while the mouse
is over it, such as a button on a picture. `shown` can only be pressed where it is inside the
child. The id is the child's: with the mouse over the child but not over a button, `hover` finds
it, and a click on it does nothing.
-}
showOnHover : id -> ( Coord Units.UiPixels, Element id ) -> Element id -> Element id
showOnHover id ( position, shown ) child =
    OnHover { id = id, position = position, shown = shown } child


inFront : List ( Coord Units.UiPixels, Element id ) -> Element id
inFront inFront2 =
    InFront
        { cachedSize =
            List.foldl
                (\( position, a ) coord -> Coord.componentMax coord (Coord.plus position (sizeHelper a)))
                Coord.origin
                inFront2
        }
        inFront2


{-| `inFront`, exactly this big whatever is in it: what goes past its edges is cut off, so it
can show a part of something bigger, such as a canvas that is dragged around.
-}
inFrontClipped : Coord Units.UiPixels -> List ( Coord Units.UiPixels, Element id ) -> Element id
inFrontClipped size2 children =
    InFront { cachedSize = size2 } children


viewport : { id : id, viewportHeight : Quantity Int Units.UiPixels } -> Element id -> Element id
viewport { id, viewportHeight } child =
    Viewport { id = id, viewportHeight = viewportHeight } child



-- LAZY


{-| The `lazy` elements of the last frame, by their keys.
-}
type LazyCache id
    = LazyCache (SeqDict id (Element id))


{-| Nothing remembered: every `lazy` calls its function.
-}
noLazyCache : LazyCache id
noLazyCache =
    LazyCache SeqDict.empty


{-| What the next frame's `lazy` calls can reuse: every `lazy` element in these (the
UI of every display).
-}
lazyCache : List (Element id) -> LazyCache id
lazyCache elements =
    LazyCache (lazyElements elements)


{-| Every `Lazy` in these elements, by key. Each `Lazy` already holds the ones inside
it, so the walk stops there, and the biggest of those is added to rather than copied:
a frame that reuses a big lazy part costs little here.
-}
lazyElements : List (Element id) -> SeqDict id (Element id)
lazyElements elements =
    let
        found : List (SeqDict id (Element id))
        found =
            List.foldl lazyParts [] elements
    in
    case List.sortBy (\dict -> negate (SeqDict.size dict)) found of
        biggest :: rest ->
            List.foldl (\dict acc -> SeqDict.foldl SeqDict.insert acc dict) biggest rest

        [] ->
            SeqDict.empty


lazyParts : Element id -> List (SeqDict id (Element id)) -> List (SeqDict id (Element id))
lazyParts element found =
    case element of
        Lazy key inner child ->
            if SeqDict.isEmpty inner then
                -- No Lazy inside it: look anyway, as it's quick.
                lazyParts child (SeqDict.singleton key element :: found)

            else
                SeqDict.insert key element inner :: found

        Button data child ->
            List.foldl lazyParts (lazyParts child found) data.inFront

        Row _ children ->
            List.foldl lazyParts found children

        Column _ children ->
            List.foldl lazyParts found children

        Single _ child ->
            lazyParts child found

        Sourced _ child ->
            lazyParts child found

        OnHover data child ->
            lazyParts data.shown (lazyParts child found)

        InFront _ children ->
            List.foldl lazyParts found (List.map Tuple.second children)

        Viewport _ child ->
            lazyParts child found

        TextInput _ ->
            found

        TextInputMultiline _ ->
            found

        CodeEditor _ ->
            found

        Text _ ->
            found

        Quads _ ->
            found

        Slider _ ->
            found

        Picture _ ->
            found

        Empty ->
            found


lazy6 : LazyCache id -> (a -> b -> c -> d -> e -> f -> Element id) -> a -> b -> c -> d -> e -> f -> Element id
lazy6 _ func a b c d e f =
    func a b c d e f


{-| `f a b c`, built only when `a`, `b` or `c` has changed since the last frame; like
`Html.Lazy.lazy3`, for parts of the UI that are slow to build and seldom change, such
as a long list of wrapped text. (`lazy` and `lazy7` and so on can join it once something
uses them: the code rules allow no unused exports.)

This is what you write; as it stands it just calls `f`. At build time tools/wire
(elm/src/WireGen/Lazy.elm) turns each call into a `lazyKeyed` whose key is a variant
it adds to `UiId.LazyKey`, holding the arguments (`UiId.Lazy` holds the key). So `f`
must be a function defined at the top level of the module that calls `lazy3`, with a
type annotation. The `LazyCache` arguments are left out of the key; the others can't
hold functions, and their types must be in modules that don't import UiId (such as an
app's `<App>/Types.elm`), as UiId.elm imports them.

-}
lazy3 : LazyCache id -> (a -> b -> c -> Element id) -> a -> b -> c -> Element id
lazy3 _ f a b c =
    f a b c


lazy4 : LazyCache id -> (a -> b -> c -> d -> Element id) -> a -> b -> c -> d -> Element id
lazy4 _ f a b c d =
    f a b c d


lazy5 : LazyCache id -> (a -> b -> c -> d -> e -> Element id) -> a -> b -> c -> d -> e -> Element id
lazy5 _ f a b c d e =
    f a b c d e


lazy2 : LazyCache id -> (a -> b -> Element id) -> a -> b -> Element id
lazy2 _ f a b =
    f a b


{-| What the code generator turns a `lazy` call into: the element that last frame's
`lazy` with an equal (`==`) key made, or else what `build` gives. `==` is quick
when nothing changed, as it first checks whether the two are the very same value.
-}
lazyKeyed : LazyCache id -> id -> (() -> Element id) -> Element id
lazyKeyed (LazyCache cache) key build =
    case SeqDict.get key cache of
        Just element ->
            element

        Nothing ->
            let
                child =
                    build ()
            in
            Lazy key (lazyElements [ child ]) child


triangles : { size : Coord Units.UiPixels, triangles : List (Sprite.Triangle Units.UiPixels) } -> Element id
triangles data =
    Quads data


{-| A line with a mark on it at `level` (0 at the left end, 1 at the right), brighter up to the
mark. While the mouse holds it, Main tells the app where the mark should go with the app's
`onSlide` (App.Handlers).
-}
slider : { id : id, width : Quantity Int Units.UiPixels, level : Float } -> Element id
slider { id, width, level } =
    let
        size2 : Coord Units.UiPixels
        size2 =
            Coord.xy (Quantity.unwrap width) sliderHeight

        markLeft : Int
        markLeft =
            sliderMarkLeft size2 level

        part : Color -> Coord Units.UiPixels -> Coord Units.UiPixels -> List (Sprite.Triangle Units.UiPixels)
        part color =
            Sprite.rectangle color { topLeft = Coord.origin, bottomRight = size2 }
    in
    Slider
        { id = id
        , size = size2
        , triangles =
            part (Color.sliderColor False) (Coord.xy 0 8) (Coord.xy (Coord.xRaw size2) 4)
                ++ part (Color.sliderColor True) (Coord.xy 0 8) (Coord.xy (markLeft + sliderMarkRadius) 4)
                ++ part Color.textColor (Coord.xy markLeft 0) (Coord.xy (2 * sliderMarkRadius) sliderHeight)
        }


{-| A `slider` whose line is as tall as the mark, and shows the colour `colorAt` gives for each
level.
-}
colorSlider : { id : id, width : Quantity Int Units.UiPixels, level : Float, colorAt : Float -> Color } -> Element id
colorSlider { id, width, level, colorAt } =
    let
        size2 : Coord Units.UiPixels
        size2 =
            Coord.xy (Quantity.unwrap width) sliderHeight

        markLeft : Int
        markLeft =
            sliderMarkLeft size2 level

        part : Color -> Int -> Int -> List (Sprite.Triangle Units.UiPixels)
        part color left2 right2 =
            Sprite.rectangle
                color
                { topLeft = Coord.origin, bottomRight = size2 }
                (Coord.xy left2 0)
                (Coord.xy (right2 - left2) sliderHeight)

        bands : Int
        bands =
            40

        bandLeft : Int -> Int
        bandLeft band =
            Coord.xRaw size2 * band // bands
    in
    Slider
        { id = id
        , size = size2
        , triangles =
            List.concatMap
                (\band ->
                    part
                        (colorAt (levelAt size2 (toFloat (bandLeft band + bandLeft (band + 1)) / 2)))
                        (bandLeft band)
                        (bandLeft (band + 1))
                )
                (List.range 0 (bands - 1))
                ++ part Color.black (markLeft + 2) (markLeft + 2 * sliderMarkRadius - 2)
                ++ part Color.white (markLeft + 4) (markLeft + 2 * sliderMarkRadius - 4)
        }


sliderHeight : Int
sliderHeight =
    20


sliderMarkRadius : Int
sliderMarkRadius =
    5


{-| How far a slider's mark goes from one end to the other.
-}
sliderTravel : Coord Units.UiPixels -> Int
sliderTravel sliderSize =
    max 1 (Coord.xRaw sliderSize - 2 * sliderMarkRadius)


sliderMarkLeft : Coord Units.UiPixels -> Float -> Int
sliderMarkLeft sliderSize level =
    round (clamp 0 1 level * toFloat (sliderTravel sliderSize))


{-| How far from the left end of a slider this wide the middle of its mark is at this level, for
drawing something else there.
-}
sliderMiddle : Quantity Int Units.UiPixels -> Float -> Int
sliderMiddle width level =
    sliderMarkLeft (Coord.xy (Quantity.unwrap width) sliderHeight) level + sliderMarkRadius


{-| The level (0 to 1) whose mark has its middle this far from the slider's left end.
-}
levelAt : Coord Units.UiPixels -> Float -> Float
levelAt sliderSize x =
    clamp 0 1 ((x - toFloat sliderMarkRadius) / toFloat (sliderTravel sliderSize))


{-| Where the mouse puts the mark of a slider found with `findInput`, also from past its ends.
-}
sliderLevel : { position : Coord Units.UiPixels, size : Coord Units.UiPixels } -> Coord Units.UiPixels -> Float
sliderLevel found mouse =
    levelAt found.size (toFloat (Coord.xRaw mouse - Coord.xRaw found.position))


{-| An image (Image.elm), `scale` UI pixels to an image pixel, cut off at `size`. Unlike
`quads` of `Sprite.image`, it costs next to nothing when it is out of sight, and only
the chunks in sight are drawn, however big the image is.
-}
image : { size : Coord Units.UiPixels, scale : Float, image : Image, sampling : Sprite.Sampling } -> Element id
image data =
    stretchedImage
        { size = data.size
        , scale = { across = data.scale, down = data.scale }
        , image = data.image
        , sampling = data.sampling
        }


{-| `image`, for pixels that aren't square: `across` UI pixels wide and `down` high.
-}
stretchedImage :
    { size : Coord Units.UiPixels, scale : { across : Float, down : Float }, image : Image, sampling : Sprite.Sampling }
    -> Element id
stretchedImage data =
    Quads { size = data.size, triangles = imageTriangles data }


{-| An image's triangles, two for each of its chunks, in UI pixels from its top left corner.
-}
imageTriangles :
    { a | scale : { across : Float, down : Float }, image : Image, sampling : Sprite.Sampling }
    -> List (Sprite.Triangle Units.UiPixels)
imageTriangles data =
    Sprite.image data.image
        |> Sprite.stretchAndMove data.scale ( 0, 0 )
        |> Sprite.sampled data.sampling


{-| A picture in a file, as big as fits in the middle of an area of this size. It is only read (if it isn't in memory)
once some of it is in sight, so a list can hold thousands of these. That's why the area's size can't come from the
picture: use the size kept beside it (`WebViewer.Picture.Stored`), or `shrunkPicture`.
-}
picture : { size : Coord Units.UiPixels, picture : LargeData WebViewer.Picture.Picture } -> Element id
picture data =
    Picture data


{-| `picture` in its own size, a UI pixel for each of its pixels, or shrunk to be at most this wide and high.
-}
shrunkPicture : ( Int, Int ) -> WebViewer.Picture.Stored -> Element id
shrunkPicture ( width, height ) stored =
    let
        scale : Float
        scale =
            min
                (toFloat width / toFloat (max 1 stored.width))
                (toFloat height / toFloat (max 1 stored.height))
                |> min 1
    in
    picture
        { size =
            Coord.xy
                (max 1 (floor (toFloat stored.width * scale)))
                (max 1 (floor (toFloat stored.height * scale)))
        , picture = stored.picture
        }


{-| What `stretchedImage` takes to draw a `picture`, and where in its area that goes. This reads the picture.
-}
fitted :
    { size : Coord Units.UiPixels, picture : LargeData WebViewer.Picture.Picture }
    ->
        ( Coord Units.UiPixels
        , { size : Coord Units.UiPixels
          , scale : { across : Float, down : Float }
          , image : Image
          , sampling : Sprite.Sampling
          }
        )
fitted data =
    let
        read : WebViewer.Picture.Picture
        read =
            LargeData.get data.picture

        ( width, height ) =
            ( toFloat (max 1 read.width), toFloat (max 1 read.height) )

        scale : Float
        scale =
            min (toFloat (Coord.xRaw data.size) / width) (toFloat (Coord.yRaw data.size) / height)

        ( shownWidth, shownHeight ) =
            ( min (Coord.xRaw data.size) (ceiling (width * scale))
            , min (Coord.yRaw data.size) (ceiling (height * scale))
            )
    in
    ( Coord.xy ((Coord.xRaw data.size - shownWidth) // 2) ((Coord.yRaw data.size - shownHeight) // 2)
    , { size = Coord.xy shownWidth shownHeight
      , scale = { across = scale, down = scale }
      , image = read.image
      , sampling =
            if scale >= 2 then
                Sprite.Nearest

            else
                Sprite.Linear
      }
    )


{-| Put a child somewhere in an area of the given size. `fx` and `fy` go from 0 (left, top) to 2 (right, bottom).
-}
align : Int -> Int -> Coord Units.UiPixels -> Element id -> Element id
align fx fy areaSize child =
    let
        ( sizeX, sizeY ) =
            Coord.toTuple areaSize

        ( childX, childY ) =
            Coord.toTuple (sizeHelper child)

        left2 =
            (sizeX - childX) * fx // 2

        top =
            (sizeY - childY) * fy // 2
    in
    Single
        { pad =
            { top = top
            , bottom = sizeY - childY - top
            , left = left2
            , right = sizeX - childX - left2
            }
        , style = NoBorderOrFill
        , cachedSize = areaSize
        , id = Nothing
        }
        child


{-| A child at the left of a space at least `width` wide, for lining things up in columns.
-}
left : Quantity Int Units.UiPixels -> Element id -> Element id
left width child =
    align 0 0 ( Quantity.max width (Coord.x (sizeHelper child)), Coord.y (sizeHelper child) ) child


centerX : Quantity Int Units.UiPixels -> Element id -> Element id
centerX width child =
    align 1 0 ( Quantity.max width (Coord.x (sizeHelper child)), Coord.y (sizeHelper child) ) child


{-| A child centered in a space this tall. One that is that tall already, or `empty`, stays
as it is.
-}
centerY : Quantity Int Units.UiPixels -> Element id -> Element id
centerY height child =
    alignY 1 height child


{-| `centerY`, or at the top (0) or bottom (2) instead of the center (1).
-}
alignY : Int -> Quantity Int Units.UiPixels -> Element id -> Element id
alignY side height child =
    if child == Empty || Coord.y (sizeHelper child) == height then
        child

    else
        align 0 side ( Coord.x (sizeHelper child), height ) child


{-| Two children in a row at least `width` wide: one at the left, the other at the right.
-}
leftAndRight : Quantity Int Units.UiPixels -> Element id -> Element id -> Element id
leftAndRight width leftChild rightChild =
    row 0 [ left (width |> Quantity.minus (Coord.x (sizeHelper rightChild))) leftChild, rightChild ]


center : { size : Coord Units.UiPixels } -> Element id -> Element id
center data child =
    align 1 1 data.size child


center2 : Element id -> TargetSize -> Element id
center2 child targetSize =
    let
        childSize =
            sizeHelper child
    in
    align
        1
        1
        (Coord.xy
            (Maybe.withDefault (Coord.xRaw childSize) targetSize.width)
            (Maybe.withDefault (Coord.yRaw childSize) targetSize.height)
        )
        child


right : { width : Quantity Int Units.UiPixels } -> Element id -> Element id
right data child =
    align 2 0 ( data.width, Coord.y (sizeHelper child) ) child


topRight : { size : Coord Units.UiPixels } -> Element id -> Element id
topRight data child =
    align 2 0 data.size child


bottomRight : { size : Coord Units.UiPixels } -> Element id -> Element id
bottomRight data child =
    align 2 2 data.size child


size : Element id -> Coord Units.UiPixels
size element =
    sizeHelper element


sizeHelper : Element id -> Coord Units.UiPixels
sizeHelper element =
    case element of
        TextInput data ->
            TextInput.size data.style

        TextInputMultiline data ->
            TextInputMultiline.size data.style

        CodeEditor data ->
            CodeEditor.size data.style

        Text data ->
            data.cachedSize

        Button data _ ->
            data.cachedSize

        Row data _ ->
            data.cachedSize

        Column data _ ->
            data.cachedSize

        Single data _ ->
            data.cachedSize

        InFront data _ ->
            data.cachedSize

        Quads data ->
            data.size

        Slider data ->
            data.size

        Picture data ->
            data.size

        Empty ->
            Coord.origin

        Viewport data child ->
            viewportSize data child

        Lazy _ _ child ->
            sizeHelper child

        Sourced _ child ->
            sizeHelper child

        OnHover _ child ->
            sizeHelper child


viewportSize : { id : id, viewportHeight : Quantity Int Units.UiPixels } -> Element id -> Coord Units.UiPixels
viewportSize data child =
    ( Coord.x (sizeHelper child)
    , data.viewportHeight
    )


{-| Where a viewport's content is, from the viewport's top left: inside the outline,
moved up by the scroll offset.
-}
contentPosition : { a | offset : Quantity Float Units.UiPixels } -> Coord Units.UiPixels
contentPosition data =
    Coord.xy 0 (round (Quantity.unwrap data.offset))


{-| The inside of a viewport at `position`, which its content shows through: all but the
outline, so that nothing covers it. The content isn't moved in to make room for the outline (it
stays lined up with what is above and below the viewport), so its outermost pixels are hidden.
-}
viewportInside :
    Coord Units.UiPixels
    -> { a | viewportHeight : Quantity Int Units.UiPixels }
    -> Element id
    -> Bounds Units.UiPixels
viewportInside position data child =
    { topLeft = position
    , bottomRight =
        Coord.plus
            (Coord.xy
                (Coord.xRaw (sizeHelper child))
                (Quantity.unwrap (insideHeight data.viewportHeight))
            )
            position
    }
        |> Bounds.shrink (Units.ui viewportOutlineWidth)


viewportOutlineWidth : Int
viewportOutlineWidth =
    1


rowSize : Int -> List (Element id) -> Coord Units.UiPixels
rowSize gap children =
    let
        ( w, h ) =
            List.foldl
                (\child ( x, y ) -> ( Coord.xRaw (sizeHelper child) + gap + x, max (Coord.yRaw (sizeHelper child)) y ))
                ( 0, 0 )
                children
    in
    Coord.xy
        (if List.isEmpty children then
            w

         else
            w - gap
        )
        h


columnSize : Int -> List (Element id) -> Coord Units.UiPixels
columnSize gap children =
    let
        ( w, h ) =
            List.foldl
                (\child ( x, y ) -> ( max (Coord.xRaw (sizeHelper child)) x, Coord.yRaw (sizeHelper child) + gap + y ))
                ( 0, 0 )
                children
    in
    Coord.xy
        w
        (if List.isEmpty children then
            h

         else
            h - gap
        )


{-| Like childPositions, but only allocate positions for children that can
intersect the clip along the layout axis. Keep scanning after the far edge:
a negative gap can bring later children back into view.
-}
visibleChildPositions :
    (child -> Coord Units.UiPixels)
    -> Bool
    -> Int
    -> Coord Units.UiPixels
    -> Bounds Units.UiPixels
    -> List child
    -> List ( Coord Units.UiPixels, child )
visibleChildPositions sizeOf isRow gap position clip children =
    let
        along =
            if isRow then
                Coord.xRaw

            else
                Coord.yRaw

        start =
            along clip.topLeft

        end =
            along clip.bottomRight

        walk at remaining acc =
            case remaining of
                [] ->
                    List.reverse acc

                child :: rest ->
                    let
                        after =
                            at + along (sizeOf child)
                    in
                    if at < end && after > start then
                        let
                            point =
                                if isRow then
                                    Coord.xy at (Coord.yRaw position)

                                else
                                    Coord.xy (Coord.xRaw position) at
                        in
                        walk (after + gap) rest (( point, child ) :: acc)

                    else
                        walk (after + gap) rest acc
    in
    walk (along position) children []


{-| Where each child of a row or column goes, from the size of each.
-}
childPositions :
    (child -> Coord Units.UiPixels)
    -> Bool
    -> Int
    -> Coord Units.UiPixels
    -> List child
    -> List ( Coord Units.UiPixels, child )
childPositions sizeOf isRow gap position children =
    List.foldl
        (\child ( at, acc ) ->
            ( Coord.plus
                (if isRow then
                    Coord.xy (Coord.xRaw (sizeOf child) + gap) 0

                 else
                    Coord.xy 0 (Coord.yRaw (sizeOf child) + gap)
                )
                at
            , ( at, child ) :: acc
            )
        )
        ( position, [] )
        children
        |> Tuple.second
        |> List.reverse



-- WIDTH HELPERS


elWithSize :
    { size : Coord Units.UiPixels, pad : Padding, style : Style }
    -> (Coord Units.UiPixels -> Element id)
    -> Element id
elWithSize data child =
    let
        pad =
            data.pad

        innerSize =
            data.size
                |> Coord.minus (Coord.xy pad.left pad.top)
                |> Coord.minus (Coord.xy pad.right pad.bottom)

        child2 =
            child innerSize

        missingPadding : Coord Units.UiPixels
        missingPadding =
            innerSize |> Coord.minus (size child2)
    in
    el
        { pad =
            { pad
                | right = Coord.xRaw missingPadding + pad.right
                , bottom = Coord.yRaw missingPadding + pad.bottom
            }
        , style = data.style
        }
        child2



-- TARGET SIZES (TRYING OUT: the functions ending in 2)


{-| The size an element should be. A `Just` side is exact: the element is padded out to it,
or clipped to it. A `Nothing` side is as big as the content.
-}
type alias TargetSize =
    { width : Maybe Int, height : Maybe Int }


{-| An element made exactly `target` big: padded out to it, or clipped to it, along each
side that is `Just`.
-}
fitTo : TargetSize -> Element id -> Element id
fitTo target child =
    let
        ( width, height ) =
            Coord.toTuple (sizeHelper child)

        targetWidth : Int
        targetWidth =
            Maybe.withDefault width target.width

        targetHeight : Int
        targetHeight =
            Maybe.withDefault height target.height
    in
    if targetWidth == width && targetHeight == height then
        child

    else
        Single
            { pad = { top = 0, left = 0, right = targetWidth - width, bottom = targetHeight - height }
            , style = NoBorderOrFill
            , cachedSize = Coord.xy targetWidth targetHeight
            , id = Nothing
            }
            child


{-| The target inside some padding.
-}
insidePadding : Padding -> TargetSize -> TargetSize
insidePadding pad target =
    { width = Maybe.map (\width -> width - pad.left - pad.right) target.width
    , height = Maybe.map (\height -> height - pad.top - pad.bottom) target.height
    }


{-| Any element, padded out or clipped to the target. For ones whose size doesn't depend on
the room they're given, such as a text input.
-}
fixed2 : Element id -> TargetSize -> Element id
fixed2 element target =
    fitTo target element


{-| `text` that wraps to the target width, if there is one.
-}
text2 : String -> TargetSize -> Element id
text2 =
    colorText2 Color.textColor


{-| `text2` in a given colour.
-}
colorText2 : Color -> String -> TargetSize -> Element id
colorText2 color text3 =
    customText2
        Sprite.Small
        [ { text = text3, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing } ]


{-| `customText` that wraps to the target width, if there is one.
-}
customText2 : Sprite.FontSize -> List Sprite.Segment -> TargetSize -> Element id
customText2 fontSize segments target =
    (case target.width of
        Just width ->
            customTextWrapped fontSize (Units.ui width) segments

        Nothing ->
            customText fontSize segments
    )
        |> fitTo target


{-| One line of text in the small size, cut short with an ellipsis to fit the target width.
-}
ellipsisText2 : { color : Color, font : Sprite.Font } -> String -> TargetSize -> Element id
ellipsisText2 { color, font } text3 target =
    customText
        Sprite.Small
        [ { text =
                case target.width of
                    Just width ->
                        Sprite.ellipsis Sprite.Small font (Units.ui width) text3

                    Nothing ->
                        text3
          , color = color
          , font = font
          , decorations = []
          , link = Nothing
          }
        ]
        |> fitTo target


{-| The element with its outermost border (an `el`'s or a button's, inside nothing but other
wrappers of the same size) in this colour: an app's window with the focus in it. A button keeps
its own colours while it has the focus or the mouse is over it. Of elements in front of each other,
each one's border.
-}
withOutlineColor : Color -> Element id -> Element id
withOutlineColor color element =
    case element of
        Single data child ->
            Single { data | style = styleWithBorderColor color data.style } child

        Sourced source child ->
            Sourced source (withOutlineColor color child)

        TextInput _ ->
            element

        TextInputMultiline _ ->
            element

        CodeEditor _ ->
            element

        Text _ ->
            element

        Button data child ->
            Button { data | style = styleWithBorderColor color data.style } child

        Row _ _ ->
            element

        Column _ _ ->
            element

        InFront data children ->
            -- Such as the file picker in front of the app that asked for a file.
            InFront data (List.map (\( position, child ) -> ( position, withOutlineColor color child )) children)

        Quads _ ->
            element

        Slider _ ->
            element

        Picture _ ->
            element

        Empty ->
            element

        Viewport _ _ ->
            element

        Lazy _ _ _ ->
            element

        OnHover _ _ ->
            element


styleWithBorderColor : Color -> Style -> Style
styleWithBorderColor color style =
    case style of
        NoBorderOrFill ->
            style

        BorderOnly data ->
            BorderOnly { data | borderColor = color }

        FillOnly _ ->
            style

        BorderAndFill data ->
            BorderAndFill { data | borderColor = color }

        BorderFillAndDots data ->
            BorderFillAndDots { data | borderColor = color }


{-| `el` whose child is given the target less the padding.
-}
el2 : { pad : Padding, style : Style } -> (TargetSize -> Element id) -> TargetSize -> Element id
el2 data child target =
    el data (child (insidePadding data.pad target)) |> fitTo target


{-| `button` whose child is given the target less the padding.
-}
button2 : { id : id, pad : Padding } -> (TargetSize -> Element id) -> TargetSize -> Element id
button2 data child target =
    button data (child (insidePadding data.pad target)) |> fitTo target


{-| `selectableButton` whose child is given the target less the padding.
-}
selectableButton2 : { id : id, pad : Padding } -> Bool -> (TargetSize -> Element id) -> TargetSize -> Element id
selectableButton2 data isSelected child target =
    selectableButton data isSelected (child (insidePadding data.pad target)) |> fitTo target


{-| `customButton` whose child is given the target less the padding.
-}
customButton2 :
    { id : id
    , pad : Padding
    , inFront : List (Element id)
    , style : Style
    , borderAndFillFocus : Style
    }
    -> (TargetSize -> Element id)
    -> TargetSize
    -> Element id
customButton2 data child target =
    customButton data (child (insidePadding data.pad target)) |> fitTo target


{-| A row. Every child is given the row's target height and no width, so each is as
wide as it is.
-}
row2 : Int -> List (TargetSize -> Element id) -> TargetSize -> Element id
row2 gap children target =
    List.map (\child -> child { width = Nothing, height = target.height }) children
        |> row gap
        |> fitTo target


{-| A column. Every child is given the column's target width and no height, so each is as
tall as it is.
-}
column2 : Int -> List (TargetSize -> Element id) -> TargetSize -> Element id
column2 gap children target =
    List.map (\child -> child { width = target.width, height = Nothing }) children
        |> column gap
        |> fitTo target


{-| A row made from the left. Every child is given the row's target height. Each child but
the last is given no width and is as wide as it is; the last one is given exactly the width
the others and the gaps leave. For a child in the middle that fills, make the last child a
`rowFromRight`:

    Ui.rowFromLeft 8
        [ number
        , Ui.rowFromRight 8 [ title, commentCount ]
        ]

-}
rowFromLeft : Int -> List (TargetSize -> Element id) -> TargetSize -> Element id
rowFromLeft gap children target =
    fromStart Coord.xRaw (\along -> { width = along, height = target.height }) target.width gap children
        |> row gap
        |> fitTo target


{-| A `rowFromLeft` whose children all start at the top, for text of several lines beside
something small, such as a picture or a button.
-}
rowFromLeftTop : Int -> List (TargetSize -> Element id) -> TargetSize -> Element id
rowFromLeftTop gap children target =
    fromStart Coord.xRaw (\along -> { width = along, height = target.height }) target.width gap children
        |> rowTop gap
        |> fitTo target


{-| `rowFromLeft` the other way round: each child but the first is as wide as it is, and the
first one is given exactly the width the others and the gaps leave.
-}
rowFromRight : Int -> List (TargetSize -> Element id) -> TargetSize -> Element id
rowFromRight gap children target =
    fromEnd Coord.xRaw (\along -> { width = along, height = target.height }) target.width gap children
        |> row gap
        |> fitTo target


{-| A column made from the top. Every child is given the column's target width. Each child
but the last is given no height and is as tall as it is; the last one is given exactly the
height the others and the gaps leave.
-}
columnFromTop : Int -> List (TargetSize -> Element id) -> TargetSize -> Element id
columnFromTop gap children target =
    fromStart Coord.yRaw (\along -> { width = target.width, height = along }) target.height gap children
        |> column gap
        |> fitTo target


{-| `columnFromTop` the other way round: each child but the first is as tall as it is, and
the first one is given exactly the height the others and the gaps leave.
-}
columnFromBottom : Int -> List (TargetSize -> Element id) -> TargetSize -> Element id
columnFromBottom gap children target =
    fromEnd Coord.yRaw (\along -> { width = target.width, height = along }) target.height gap children
        |> column gap
        |> fitTo target


{-| The children of a `rowFromLeft` or `columnFromTop`, made: all but the last with no size
along the line, then the last with what they leave of `total`. `along` reads a size along
the line; `targetFor` makes a child's target from its size along it.
-}
fromStart :
    (Coord Units.UiPixels -> Int)
    -> (Maybe Int -> TargetSize)
    -> Maybe Int
    -> Int
    -> List (TargetSize -> Element id)
    -> List (Element id)
fromStart along targetFor total gap children =
    case List.reverse children of
        last :: before ->
            let
                made : List (Element id)
                made =
                    List.map (\child -> child (targetFor Nothing)) (List.reverse before)
            in
            made ++ [ last (targetFor (leftOver along total gap made)) ]

        [] ->
            []


{-| The children of a `rowFromRight` or `columnFromBottom`, made: all but the first with no
size along the line, then the first with what they leave of `total`.
-}
fromEnd :
    (Coord Units.UiPixels -> Int)
    -> (Maybe Int -> TargetSize)
    -> Maybe Int
    -> Int
    -> List (TargetSize -> Element id)
    -> List (Element id)
fromEnd along targetFor total gap children =
    case children of
        first :: after ->
            let
                made : List (Element id)
                made =
                    List.map (\child -> child (targetFor Nothing)) after
            in
            first (targetFor (leftOver along total gap made)) :: made

        [] ->
            []


{-| What `made` and a gap after each of them leave of `total`, none below zero.
-}
leftOver : (Coord Units.UiPixels -> Int) -> Maybe Int -> Int -> List (Element id) -> Maybe Int
leftOver along total gap made =
    Maybe.map
        (\total2 -> max 0 (List.foldl (\element rest -> rest - along (size element) - gap) total2 made))
        total


{-| A viewport as tall as the target. Its content is given the target width and no height,
so it can be as tall as it likes. With no target height it's just the content.
-}
viewport2 : id -> (TargetSize -> Element id) -> TargetSize -> Element id
viewport2 id child target =
    let
        content : Element id
        content =
            child { width = target.width, height = Nothing }
    in
    (case target.height of
        Just height ->
            viewport { id = id, viewportHeight = Units.ui height } content

        Nothing ->
            content
    )
        |> fitTo target



-- WHERE ELEMENTS ARE MADE


{-| Where an element was made: the module, the line, and the Ui function called there.
-}
type alias Source =
    { module_ : String, line : Int, function : String }


{-| `element`, knowing where it was made. Only UiSource.elm calls it, for tools/wire
(see there).
-}
sourced : Source -> Element id -> Element id
sourced source element =
    case element of
        -- `row` and `column` leave out an `empty`, which they can only see if it's bare.
        Empty ->
            Empty

        _ ->
            Sourced source element


{-| For the outline mode's UI Source Map: the elements under `point` that know where they
were made (see UiSource.elm), innermost first, each with the part of it that can be seen (a
viewport hides what is scrolled out of it). It finds what can be seen at the point,
and goes by the element drawn in front where they overlap. An element with nothing at
the point to see (an `el` with no border or fill, or the gap between a row's children)
is seen through, as is a viewport's scroll bar.
-}
sourcesAt : Model id -> Coord Units.UiPixels -> Element id -> List { source : Source, bounds : Bounds Units.UiPixels }
sourcesAt model point element =
    sourcesAtHelper
        model
        point
        { topLeft = Coord.xy -100000 -100000, bottomRight = Coord.xy 100000 100000 }
        Coord.origin
        element
        []
        |> Maybe.withDefault []


sourcesAtHelper :
    Model id
    -> Coord Units.UiPixels
    -> Bounds Units.UiPixels
    -> Coord Units.UiPixels
    -> Element id
    -> List { source : Source, bounds : Bounds Units.UiPixels }
    -> Maybe (List { source : Source, bounds : Bounds Units.UiPixels })
sourcesAtHelper model point clip position element found =
    let
        elementSize : Coord Units.UiPixels
        elementSize =
            sizeHelper element

        -- What the first of `children` (each at its position) that has something at the
        -- point found.
        firstOf :
            List ( Coord Units.UiPixels, Element id )
            -> Maybe (List { source : Source, bounds : Bounds Units.UiPixels })
        firstOf children =
            findFirst (\( at, child ) -> inElement at child) children

        inElement :
            Coord Units.UiPixels
            -> Element id
            -> Maybe (List { source : Source, bounds : Bounds Units.UiPixels })
        inElement at child =
            sourcesAtHelper model point clip at child found

        orItself :
            Maybe (List { source : Source, bounds : Bounds Units.UiPixels })
            -> Maybe (List { source : Source, bounds : Bounds Units.UiPixels })
        orItself result =
            case result of
                Just _ ->
                    result

                Nothing ->
                    Just found
    in
    if contains point position elementSize then
        case element of
            Sourced source child ->
                sourcesAtHelper
                    model
                    point
                    clip
                    position
                    child
                    (case
                        Bounds.intersection
                            clip
                            { topLeft = position, bottomRight = Coord.plus position elementSize }
                     of
                        Just visible ->
                            { source = source, bounds = visible } :: found

                        Nothing ->
                            found
                    )

            TextInput _ ->
                Just found

            TextInputMultiline _ ->
                Just found

            CodeEditor _ ->
                Just found

            Text _ ->
                Just found

            Quads _ ->
                Just found

            Slider _ ->
                Just found

            Picture _ ->
                Just found

            Empty ->
                Nothing

            Button data child ->
                -- The ones in front first.
                case findFirst (inElement position) (List.reverse data.inFront) of
                    Just inFront2 ->
                        Just inFront2

                    Nothing ->
                        inElement (Coord.plus (paddingTopLeft data.pad) position) child |> orItself

            Row data children ->
                firstOf (childPositions sizeHelper True data.gap position children)

            Column data children ->
                firstOf (childPositions sizeHelper False data.gap position children)

            Single data child ->
                let
                    inChild =
                        inElement (Coord.plus (paddingTopLeft data.pad) position) child
                in
                -- Only a fill can be seen everywhere in it.
                case data.style of
                    NoBorderOrFill ->
                        inChild

                    BorderOnly _ ->
                        inChild

                    FillOnly _ ->
                        orItself inChild

                    BorderAndFill _ ->
                        orItself inChild

                    BorderFillAndDots _ ->
                        orItself inChild

            InFront _ children ->
                findFirst (\( coord, child ) -> inElement (Coord.plus coord position) child) (List.reverse children)

            Viewport data child ->
                let
                    inside : Bounds Units.UiPixels
                    inside =
                        viewportInside position data child

                    viewportModel : ViewportModel
                    viewportModel =
                        shownViewport data child model
                in
                case Bounds.intersection clip inside of
                    Just clip2 ->
                        if
                            contains point inside.topLeft (Coord.minus inside.topLeft inside.bottomRight)
                                && not (overScrollbar (Coord.minus position point) data.viewportHeight child)
                        then
                            sourcesAtHelper
                                model
                                point
                                clip2
                                (Coord.plus (contentPosition viewportModel) position)
                                child
                                found
                                |> orItself

                        else
                            Just found

                    Nothing ->
                        Just found

            Lazy _ _ child ->
                sourcesAtHelper model point clip position child found

            OnHover data child ->
                -- The mouse is over it, so what only shows then is in front of it.
                case inElement (Coord.plus data.position position) data.shown of
                    Just inShown ->
                        Just inShown

                    Nothing ->
                        inElement position child

    else
        Nothing



-- BUTTONS


{-| Every button and text box that can be seen (or the part of it that can), in the
order they come in the tree, with its text: for a button the text inside it, joined
with spaces ("" for a button with none), and for a text box what is typed in it; and
whether it has the keyboard focus. Only
the QEMU tests use it, to click things by what they say (Main.testFacts).
-}
buttons : Model id -> Element id -> List Clickable
buttons model element =
    buttonsHelper
        model
        { topLeft = Coord.xy -100000 -100000, bottomRight = Coord.xy 100000 100000 }
        Coord.origin
        element
        []
        |> List.reverse


type alias Clickable =
    { label : String, textBox : Bool, focused : Bool, bounds : Bounds Units.UiPixels }


buttonsHelper :
    Model id
    -> Bounds Units.UiPixels
    -> Coord Units.UiPixels
    -> Element id
    -> List Clickable
    -> List Clickable
buttonsHelper model clip position element found =
    let
        add : id -> Bool -> String -> List Clickable
        add id textBox label =
            case Bounds.intersection clip (Bounds.fromTopLeftAndSize position (sizeHelper element)) of
                Just visible ->
                    { label = label, textBox = textBox, focused = model.focus == Just id, bounds = visible } :: found

                Nothing ->
                    found
    in
    case element of
        Button data child ->
            let
                withThis =
                    add data.id False (String.join " " (textsIn child []))
            in
            List.foldl
                (\child2 found2 -> buttonsHelper model clip position child2 found2)
                (buttonsHelper model clip (Coord.plus (paddingTopLeft data.pad) position) child withThis)
                data.inFront

        Row data children ->
            List.foldl
                (\( at, child ) found2 -> buttonsHelper model clip at child found2)
                found
                (childPositions sizeHelper True data.gap position children)

        Column data children ->
            List.foldl
                (\( at, child ) found2 -> buttonsHelper model clip at child found2)
                found
                (childPositions sizeHelper False data.gap position children)

        Single data child ->
            buttonsHelper model clip (Coord.plus (paddingTopLeft data.pad) position) child found

        InFront _ children ->
            List.foldl
                (\( coord, child ) found2 -> buttonsHelper model clip (Coord.plus coord position) child found2)
                found
                children

        Viewport data child ->
            case Bounds.intersection clip (viewportInside position data child) of
                Just inside ->
                    buttonsHelper
                        model
                        inside
                        (Coord.plus (contentPosition (shownViewport data child model)) position)
                        child
                        found

                Nothing ->
                    found

        Lazy _ _ child ->
            buttonsHelper model clip position child found

        Sourced _ child ->
            buttonsHelper model clip position child found

        OnHover data child ->
            -- They show once the mouse gets there.
            buttonsHelper model clip position child found
                |> buttonsHelper model clip (Coord.plus data.position position) data.shown

        TextInput data ->
            add data.id True (getTextInput data.id model).current.text

        TextInputMultiline data ->
            add data.id True (getTextInputMultiline data.id model).input.current.text

        CodeEditor data ->
            add data.id True (CodeEditor.text (getCodeEditor data.id model))

        Text _ ->
            found

        Quads _ ->
            found

        Slider _ ->
            found

        Picture _ ->
            found

        Empty ->
            found


{-| The texts in an element, in order, before `found`.
-}
textsIn : Element id -> List String -> List String
textsIn element found =
    case element of
        Text data ->
            String.concat (List.map .text data.segments) :: found

        Button data child ->
            textsIn child (List.foldr textsIn found data.inFront)

        Row _ children ->
            List.foldr textsIn found children

        Column _ children ->
            List.foldr textsIn found children

        Single _ child ->
            textsIn child found

        InFront _ children ->
            List.foldr (\( _, child ) found2 -> textsIn child found2) found children

        Viewport _ child ->
            textsIn child found

        Lazy _ _ child ->
            textsIn child found

        Sourced _ child ->
            textsIn child found

        OnHover _ child ->
            textsIn child found

        TextInput _ ->
            found

        TextInputMultiline _ ->
            found

        CodeEditor _ ->
            found

        Quads _ ->
            found

        Slider _ ->
            found

        Picture _ ->
            found

        Empty ->
            found



-- HOVER AND FOCUS


hover :
    Model id
    -> Coord Units.UiPixels
    -> Element id
    -> List ( Maybe id, { relativePositionToUi : Coord Units.UiPixels, ui : Element id } )
hover uiState point element =
    hoverHelper uiState [] point Coord.origin element


{-| All of the elements with ids that contain the given point (usually the mouse cursor position).
The first element in the list is the top most visible element.
-}
hoverIdOnly :
    Model id
    -> Coord Units.UiPixels
    -> Element id
    -> List ( id, { relativePositionToUi : Coord Units.UiPixels, ui : Element id } )
hoverIdOnly uiState point element =
    List.filterMap
        (\( maybeId, element2 ) ->
            case maybeId of
                Just id ->
                    Just ( id, element2 )

                Nothing ->
                    Nothing
        )
        (hover uiState point element)


{-| The mouse cursor for the given point: a hand over a button, an I-beam over a text
input, and the arrow anywhere else. It goes by the top most element with an id, the one
`hoverIdOnly` gives first, which is also the one a click goes to and the one drawn
hovered.
-}
cursorAt : Model id -> Coord Units.UiPixels -> Element id -> Cursor
cursorAt uiState point element =
    case hoverIdOnly uiState point element of
        ( id, { relativePositionToUi, ui } ) :: _ ->
            case ui of
                Button _ _ ->
                    Cursor.Pointer

                TextInput _ ->
                    Cursor.Text

                TextInputMultiline data ->
                    if
                        TextInputMultiline.overScrollbar
                            data.style
                            (Coord.minus relativePositionToUi point)
                            (getTextInputMultiline id uiState)
                    then
                        Cursor.Arrow

                    else
                        Cursor.Text

                CodeEditor data ->
                    if
                        CodeEditor.overScrollbar
                            data.style
                            (Coord.minus relativePositionToUi point)
                            (getCodeEditor id uiState)
                    then
                        Cursor.Arrow

                    else
                        Cursor.Text

                Text _ ->
                    -- Only a text with links over the link has an id.
                    Cursor.Pointer

                Row _ _ ->
                    Cursor.Arrow

                Column _ _ ->
                    Cursor.Arrow

                Single _ _ ->
                    Cursor.Arrow

                InFront _ _ ->
                    Cursor.Arrow

                Quads _ ->
                    Cursor.Arrow

                Slider _ ->
                    Cursor.Arrow

                Picture _ ->
                    Cursor.Arrow

                Empty ->
                    Cursor.Arrow

                Viewport _ _ ->
                    Cursor.Arrow

                Lazy _ _ _ ->
                    Cursor.Arrow

                Sourced _ _ ->
                    Cursor.Arrow

                OnHover _ _ ->
                    Cursor.Arrow

        [] ->
            Cursor.Arrow


{-| Triangles placed at `position`, in device pixels, and only what is inside the bounds.
-}
viewTriangles :
    Units.UiScale
    -> Bounds Units.UiPixels
    -> Coord Units.UiPixels
    -> List (Sprite.Triangle Units.UiPixels)
    -> List (Sprite.Triangle Units.DevicePixels)
viewTriangles scale clipBounds position list =
    let
        area : { left : Float, top : Float, right : Float, bottom : Float }
        area =
            boundsToArea clipBounds

        ( x, y ) =
            Coord.toTuple position |> Tuple.mapBoth toFloat toFloat
    in
    -- What is out of sight goes before anything else is done with it.
    Sprite.clipTo { left = area.left - x, top = area.top - y, right = area.right - x, bottom = area.bottom - y } list
        |> Sprite.move position
        |> Sprite.toDevice scale


contains : Coord Units.UiPixels -> Coord Units.UiPixels -> Coord Units.UiPixels -> Bool
contains point position size2 =
    let
        ( px, py ) =
            Coord.toTuple point

        ( x, y ) =
            Coord.toTuple position

        ( w, h ) =
            Coord.toTuple size2
    in
    px >= x && py >= y && px < x + w && py < y + h


hoverHelper :
    Model id
    -> List ( Maybe id, { relativePositionToUi : Coord Units.UiPixels, ui : Element id } )
    -> Coord Units.UiPixels
    -> Coord Units.UiPixels
    -> Element id
    -> List ( Maybe id, { relativePositionToUi : Coord Units.UiPixels, ui : Element id } )
hoverHelper model hovers point position element =
    if contains point position (sizeHelper element) then
        case element of
            TextInput data ->
                ( Just data.id, { relativePositionToUi = position, ui = element } ) :: hovers

            TextInputMultiline data ->
                ( Just data.id, { relativePositionToUi = position, ui = element } ) :: hovers

            CodeEditor data ->
                ( Just data.id, { relativePositionToUi = position, ui = element } ) :: hovers

            Button data _ ->
                ( Just data.id, { relativePositionToUi = position, ui = element } ) :: hovers

            Row data children ->
                childPositions sizeHelper True data.gap position children
                    |> List.foldl (\( at, child ) acc -> hoverHelper model acc point at child) hovers

            Column data children ->
                childPositions sizeHelper False data.gap position children
                    |> List.foldl (\( at, child ) acc -> hoverHelper model acc point at child) hovers

            Single data child ->
                hoverHelper
                    model
                    (( data.id, { relativePositionToUi = position, ui = element } ) :: hovers)
                    point
                    (Coord.plus (paddingTopLeft data.pad) position)
                    child

            InFront _ children ->
                -- Each is drawn over the ones before it, so it goes nearer the front of the list.
                List.foldl
                    (\( coord, child ) acc -> hoverHelper model acc point (Coord.plus coord position) child)
                    hovers
                    children

            Text data ->
                ( data.linkId
                    |> Maybe.andThen
                        (\id ->
                            Sprite.linkAt data.fontSize data.segments (Coord.minus position point)
                                |> Maybe.map (\_ -> id)
                        )
                , { relativePositionToUi = position, ui = element }
                )
                    :: hovers

            Quads _ ->
                ( Nothing, { relativePositionToUi = position, ui = element } ) :: hovers

            Slider data ->
                ( Just data.id, { relativePositionToUi = position, ui = element } ) :: hovers

            Picture _ ->
                ( Nothing, { relativePositionToUi = position, ui = element } ) :: hovers

            Empty ->
                hovers

            Viewport data child ->
                let
                    inside : Bounds Units.UiPixels
                    inside =
                        viewportInside position data child

                    hovers2 =
                        ( Just data.id, { relativePositionToUi = position, ui = element } ) :: hovers

                    viewportModel =
                        shownViewport data child model
                in
                -- Content scrolled out of sight, or under the scroll bar, can't be hovered.
                if
                    contains point inside.topLeft (Coord.minus inside.topLeft inside.bottomRight)
                        && not (overScrollbar (Coord.minus position point) data.viewportHeight child)
                then
                    hoverHelper model hovers2 point (Coord.plus (contentPosition viewportModel) position) child

                else
                    hovers2

            Lazy _ _ child ->
                hoverHelper model hovers point position child

            Sourced _ child ->
                hoverHelper model hovers point position child

            OnHover data child ->
                let
                    inChild =
                        hoverHelper
                            model
                            (( Just data.id, { relativePositionToUi = position, ui = element } ) :: hovers)
                            point
                            position
                            child
                in
                hoverHelper model inChild point (Coord.plus data.position position) data.shown

    else
        hovers


type InputType id
    = ButtonType { position : Coord Units.UiPixels, size : Coord Units.UiPixels }
    | TextInputType { position : Coord Units.UiPixels, size : Coord Units.UiPixels }
    | TextInputMultilineType { position : Coord Units.UiPixels, style : TextInputMultiline.Style }
    | SliderType { position : Coord Units.UiPixels, size : Coord Units.UiPixels }
    | ViewportType
        { position : Coord Units.UiPixels
        , viewportHeight : Quantity Int Units.UiPixels
        , contentSize : Coord Units.UiPixels
        }


findInput : Model id -> id -> Element id -> Maybe (InputType id)
findInput uiState id element =
    findInputHelper uiState id Coord.origin element


findInputHelper : Model id -> id -> Coord Units.UiPixels -> Element id -> Maybe (InputType id)
findInputHelper model id position element =
    case element of
        TextInput data ->
            if data.id == id then
                Just (TextInputType { position = position, size = TextInput.size data.style })

            else
                Nothing

        TextInputMultiline data ->
            if data.id == id then
                Just (TextInputMultilineType { position = position, style = data.style })

            else
                Nothing

        CodeEditor data ->
            if data.id == id then
                Just (TextInputType { position = position, size = CodeEditor.size data.style })

            else
                Nothing

        Button data _ ->
            if data.id == id then
                Just
                    (ButtonType
                        { position = position
                        , size = data.cachedSize
                        }
                    )

            else
                Nothing

        Row data children ->
            findFirst
                (\( at, child ) -> findInputHelper model id at child)
                (childPositions sizeHelper True data.gap position children)

        Column data children ->
            findFirst
                (\( at, child ) -> findInputHelper model id at child)
                (childPositions sizeHelper False data.gap position children)

        Single data child ->
            findInputHelper model id (Coord.plus (paddingTopLeft data.pad) position) child

        InFront _ children ->
            findFirst
                (\( coord, child ) -> findInputHelper model id (Coord.plus coord position) child)
                (List.reverse children)

        Text _ ->
            Nothing

        Quads _ ->
            Nothing

        Slider data ->
            if data.id == id then
                Just (SliderType { position = position, size = data.size })

            else
                Nothing

        Picture _ ->
            Nothing

        Empty ->
            Nothing

        Viewport data child ->
            if data.id == id then
                Just
                    (ViewportType
                        { position = position, viewportHeight = data.viewportHeight, contentSize = sizeHelper child }
                    )

            else
                findInputHelper model id (Coord.plus (contentPosition (shownViewport data child model)) position) child

        Lazy _ _ child ->
            findInputHelper model id position child

        Sourced _ child ->
            findInputHelper model id position child

        OnHover data child ->
            case findInputHelper model id (Coord.plus data.position position) data.shown of
                Just found ->
                    Just found

                Nothing ->
                    findInputHelper model id position child


{-| A key for the text box that has the focus, if one has: Escape leaves it, Ctrl+V pastes
`clipboard` (on one line in a one-line box), and the rest edit it. Gives the new state,
the box's text if the key changed it, and the text copied out of it (Ctrl+C, Ctrl+X), if
any: never out of a masked box (a password). Nothing when the focus isn't on a text box
in `element`.
-}
typeKey :
    { ctrl : Bool, shift : Bool, time : Time.Posix, clipboard : String }
    -> Keyboard.Key
    -> Element id
    -> Model id
    -> Maybe { model : Model id, changedText : Maybe String, copied : Maybe String }
typeKey keys key element model =
    case model.focus of
        Just id ->
            case findElement id element of
                Just (TextInput data) ->
                    let
                        before : TextInput.Model
                        before =
                            getTextInput id model

                        ( after, outMsg ) =
                            if keys.ctrl && key == Keyboard.Character "v" then
                                ( TextInput.paste (String.replace "\n" " " keys.clipboard) before, TextInput.NoOutMsg )

                            else
                                TextInput.keyMsg keys.ctrl keys.shift key before
                    in
                    typed id
                        key
                        (TextInputState after)
                        (changed before.current.text after.current.text)
                        (if data.style.masked then
                            Nothing

                         else
                            copiedText outMsg
                        )
                        model
                        |> Just

                Just (TextInputMultiline data) ->
                    let
                        before : TextInputMultiline.Model
                        before =
                            getTextInputMultiline id model

                        ( after, outMsg ) =
                            if keys.ctrl && key == Keyboard.Character "v" then
                                ( TextInputMultiline.paste data.style keys.clipboard before, TextInput.NoOutMsg )

                            else
                                TextInputMultiline.keyMsg data.style keys.ctrl keys.shift key before
                    in
                    typed id
                        key
                        (TextInputMultilineState after)
                        (changed before.input.current.text after.input.current.text)
                        (copiedText outMsg)
                        model
                        |> Just

                Just (CodeEditor data) ->
                    let
                        before : CodeEditor.Model
                        before =
                            getCodeEditor id model

                        ( edited, outMsg ) =
                            if keys.ctrl && key == Keyboard.Character "v" then
                                ( CodeEditor.paste data.style keys.clipboard before, TextInput.NoOutMsg )

                            else
                                CodeEditor.keyMsg data.style keys.ctrl keys.shift key before

                        after : CodeEditor.Model
                        after =
                            CodeEditor.chunkEdit keys.time before edited
                    in
                    typed id
                        key
                        (CodeEditorState after)
                        -- Joining a long module's lines takes a while, so only for an edit.
                        (if before.revision == after.revision then
                            Nothing

                         else
                            Just (CodeEditor.text after)
                        )
                        (copiedText outMsg)
                        model
                        |> Just

                Just (Button _ _) ->
                    Nothing

                Just (Row _ _) ->
                    Nothing

                Just (Column _ _) ->
                    Nothing

                Just (Single _ _) ->
                    Nothing

                Just (InFront _ _) ->
                    Nothing

                Just (Text _) ->
                    Nothing

                Just (Quads _) ->
                    Nothing

                Just (Slider _) ->
                    Nothing

                Just (Picture _) ->
                    Nothing

                Just Empty ->
                    Nothing

                Just (Viewport _ _) ->
                    Nothing

                Just (Lazy _ _ _) ->
                    Nothing

                Just (Sourced _ _) ->
                    Nothing

                Just (OnHover _ _) ->
                    Nothing

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


typed :
    id
    -> Keyboard.Key
    -> ElementState
    -> Maybe String
    -> Maybe String
    -> Model id
    -> { model : Model id, changedText : Maybe String, copied : Maybe String }
typed id key state changedText copied model =
    if key == Keyboard.Escape then
        { model = setFocus Nothing model, changedText = Nothing, copied = Nothing }

    else
        { model = insertElement id state model, changedText = changedText, copied = copied }


changed : String -> String -> Maybe String
changed before after =
    if before == after then
        Nothing

    else
        Just after


{-| What a key copied, if anything: Ctrl+C with nothing selected leaves the clipboard as it is.
-}
copiedText : TextInput.OutMsg -> Maybe String
copiedText outMsg =
    case outMsg of
        TextInput.CopyText copied ->
            if copied == "" then
                Nothing

            else
                Just copied

        TextInput.NoOutMsg ->
            Nothing


{-| The element with this id, if it is in `element`.
-}
findElement : id -> Element id -> Maybe (Element id)
findElement id element =
    let
        found : { a | id : id } -> Maybe (Element id)
        found data =
            if data.id == id then
                Just element

            else
                Nothing
    in
    case element of
        TextInput data ->
            found data

        TextInputMultiline data ->
            found data

        CodeEditor data ->
            found data

        Button data child ->
            case found data of
                Just _ ->
                    Just element

                Nothing ->
                    findElement id child

        Row _ children ->
            findFirst (findElement id) children

        Column _ children ->
            findFirst (findElement id) children

        Single _ child ->
            findElement id child

        InFront _ children ->
            findFirst (\( _, child ) -> findElement id child) children

        Text data ->
            if data.linkId == Just id then
                Just element

            else
                Nothing

        Quads _ ->
            Nothing

        Slider data ->
            found data

        Picture _ ->
            Nothing

        Empty ->
            Nothing

        Viewport data child ->
            case found data of
                Just _ ->
                    Just element

                Nothing ->
                    findElement id child

        Lazy _ _ child ->
            findElement id child

        Sourced _ child ->
            findElement id child

        OnHover data child ->
            findFirst (findElement id) [ data.shown, child ]


findFirst : (a -> Maybe b) -> List a -> Maybe b
findFirst f list =
    case list of
        [] ->
            Nothing

        first :: rest ->
            case f first of
                Just b ->
                    Just b

                Nothing ->
                    findFirst f rest



-- TEXT CURSOR


{-| The texts `cursor` can go through, those in its scope, in the order they come in the tree.
Texts that only show while the mouse is over something (`showOnHover`) aren't among them.
-}
placedTexts : Model id -> TextCursor.Cursor id -> Element id -> Array (TextCursor.Placed id)
placedTexts model cursor element =
    findTexts model (InScope cursor.scope) element


{-| The element with what `cursor` has selected marked, and the cursor drawn: only for drawing.
-}
withTextCursor : Model id -> TextCursor.Cursor id -> Element id -> Element id
withTextCursor model cursor element =
    let
        texts : Array (TextCursor.Placed id)
        texts =
            placedTexts model cursor element
    in
    if Array.isEmpty texts then
        element

    else
        walkTexts
            model
            startWalkingIn
            Coord.origin
            element
            { scope = InScope cursor.scope, next = 0, marks = Marking (TextCursor.marks texts cursor), found = [] }
            |> Tuple.first


{-| The text under a point that a cursor can be put in: one with nothing in front of it, such as a
paragraph, a link or what a button says.
-}
textUnder : Model id -> Coord Units.UiPixels -> Element id -> Maybe (TextCursor.Placed id)
textUnder model point element =
    lastUnder model point element (findTexts model Everywhere element) |> Maybe.map Tuple.second


{-| A cursor put in the text under a point, if there is one. Its scope is the innermost viewport the
text is in, or else the outermost element with an id: an app's window.
-}
textCursorAt : Model id -> Coord Units.UiPixels -> Element id -> Maybe (TextCursor.Cursor id)
textCursorAt model point element =
    case textUnder model point element of
        Just under ->
            let
                scope : Maybe id
                scope =
                    case under.viewport of
                        Just viewport3 ->
                            Just viewport3.id

                        Nothing ->
                            under.outermost
            in
            lastUnder model point element (findTexts model (InScope scope) element)
                |> Maybe.map (\( index, placed ) -> TextCursor.placeAt point scope index placed)

        Nothing ->
            Nothing


{-| `cursor` moved to the text under a point, selecting what is between. If that text isn't in its
scope, the scope becomes one that has both: the viewport that text is in, or else the app. Nothing
if there is no text there, or it is in another app.
-}
textCursorTo : Model id -> Coord Units.UiPixels -> TextCursor.Cursor id -> Element id -> Maybe (TextCursor.Cursor id)
textCursorTo model point cursor element =
    let
        texts : Array (TextCursor.Placed id)
        texts =
            placedTexts model cursor element

        selectIn : Array (TextCursor.Placed id) -> TextCursor.Cursor id -> Maybe (TextCursor.Cursor id)
        selectIn scopeTexts from =
            lastUnder model point element scopeTexts
                |> Maybe.map (\( index, placed ) -> TextCursor.selectTo point index placed scopeTexts from)

        widen : Maybe id -> Maybe (TextCursor.Cursor id)
        widen scope =
            let
                wider : Array (TextCursor.Placed id)
                wider =
                    findTexts model (InScope scope) element
            in
            TextCursor.inScope scope wider texts cursor |> Maybe.andThen (selectIn wider)
    in
    case selectIn texts cursor of
        Just selected ->
            Just selected

        Nothing ->
            case textUnder model point element of
                Just under ->
                    case under.viewport |> Maybe.andThen (\inside -> widen (Just inside.id)) of
                        Just selected ->
                            Just selected

                        Nothing ->
                            widen under.outermost

                Nothing ->
                    Nothing


{-| The last of the texts (the one drawn over the others) that shows at the point, if it is what the
mouse is on there, itself or as part of a button.
-}
lastUnder :
    Model id
    -> Coord Units.UiPixels
    -> Element id
    -> Array (TextCursor.Placed id)
    -> Maybe ( Int, TextCursor.Placed id )
lastUnder model point element texts =
    let
        inBounds : Bounds Units.UiPixels -> Maybe ( Int, TextCursor.Placed id )
        inBounds bounds =
            Array.toIndexedList texts
                |> List.filter
                    (\( _, placed ) ->
                        contains point placed.position placed.size
                            && Bounds.contains point placed.clip
                            && Bounds.contains placed.position bounds
                    )
                |> List.reverse
                |> List.head
    in
    case hover model point element of
        ( _, { relativePositionToUi, ui } ) :: _ ->
            case ui of
                Text data ->
                    inBounds (Bounds.fromTopLeftAndSize relativePositionToUi data.cachedSize)

                Button data _ ->
                    inBounds (Bounds.fromTopLeftAndSize relativePositionToUi data.cachedSize)

                _ ->
                    Nothing

        [] ->
            Nothing


{-| Which texts to find: all, or those in the element with this id, or with Nothing those in no
element with an id.
-}
type TextScope id
    = Everywhere
    | InScope (Maybe id)


{-| Whether `walkTexts` finds the texts, or puts these marks on them (in the order of the texts).
-}
type Marks
    = Finding
    | Marking (List TextCursor.Mark)


{-| How far `walkTexts` is: the index of the next text in the scope, and those found (last first).
-}
type alias TextWalk id =
    { scope : TextScope id, next : Int, marks : Marks, found : List (TextCursor.Placed id) }


{-| What an element being walked through is in.
-}
type alias WalkingIn id =
    { clip : Bounds Units.UiPixels
    , viewport : Maybe (TextCursor.Viewport id)
    , outermost : Maybe id
    , inScope : Bool
    }


startWalkingIn : WalkingIn id
startWalkingIn =
    { clip = { topLeft = Coord.xy -100000 -100000, bottomRight = Coord.xy 100000 100000 }
    , viewport = Nothing
    , outermost = Nothing
    , inScope = False
    }


findTexts : Model id -> TextScope id -> Element id -> Array (TextCursor.Placed id)
findTexts model scope element =
    walkTexts model startWalkingIn Coord.origin element { scope = scope, next = 0, marks = Finding, found = [] }
        |> Tuple.second
        |> .found
        |> List.reverse
        |> Array.fromList


{-| Goes through the texts of an element at `position`, to find or to mark them: one function, so
that both count them alike.
-}
walkTexts : Model id -> WalkingIn id -> Coord Units.UiPixels -> Element id -> TextWalk id -> ( Element id, TextWalk id )
walkTexts model within position element walk =
    if walk.marks == Marking [] then
        ( element, walk )

    else
        case element of
            Text data ->
                let
                    isIn : Bool
                    isIn =
                        case walk.scope of
                            Everywhere ->
                                True

                            InScope (Just _) ->
                                within.inScope

                            InScope Nothing ->
                                within.outermost == Nothing
                in
                if isIn && List.any (\segment -> segment.text /= "") data.unwrapped then
                    case walk.marks of
                        Finding ->
                            ( element
                            , { walk
                                | next = walk.next + 1
                                , found =
                                    { position = position
                                    , size = data.cachedSize
                                    , clip = within.clip
                                    , fontSize = data.fontSize
                                    , shown = data.segments
                                    , written = data.unwrapped
                                    , viewport = within.viewport
                                    , outermost = within.outermost
                                    }
                                        :: walk.found
                              }
                            )

                        Marking (mark :: rest) ->
                            if mark.index == walk.next then
                                ( markText mark data.cachedSize element
                                , { walk | next = walk.next + 1, marks = Marking rest }
                                )

                            else
                                ( element, { walk | next = walk.next + 1 } )

                        Marking [] ->
                            ( element, walk )

                else
                    ( element, walk )

            Button data child ->
                let
                    inButton : WalkingIn id
                    inButton =
                        walkInto data.id walk within

                    ( child2, walk2 ) =
                        walkTexts model inButton (Coord.plus (paddingTopLeft data.pad) position) child walk

                    ( inFront2, walk3 ) =
                        List.foldl
                            (\inFrontOf ( done, walked ) ->
                                walkTexts model inButton position inFrontOf walked |> addWalked done
                            )
                            ( [], walk2 )
                            data.inFront
                            |> Tuple.mapFirst List.reverse
                in
                ( Button { data | inFront = inFront2 } child2, walk3 )

            Row data children ->
                childPositions sizeHelper True data.gap position children
                    |> List.foldl
                        (\( at, child ) ( done, walked ) -> walkTexts model within at child walked |> addWalked done)
                        ( [], walk )
                    |> Tuple.mapFirst (\done -> Row data (List.reverse done))

            Column data children ->
                childPositions sizeHelper False data.gap position children
                    |> List.foldl
                        (\( at, child ) ( done, walked ) -> walkTexts model within at child walked |> addWalked done)
                        ( [], walk )
                    |> Tuple.mapFirst (\done -> Column data (List.reverse done))

            Single data child ->
                walkTexts
                    model
                    (case data.id of
                        Just id ->
                            walkInto id walk within

                        Nothing ->
                            within
                    )
                    (Coord.plus (paddingTopLeft data.pad) position)
                    child
                    walk
                    |> Tuple.mapFirst (Single data)

            InFront data children ->
                List.foldl
                    (\( coord, child ) ( done, walked ) ->
                        walkTexts model within (Coord.plus coord position) child walked
                            |> Tuple.mapFirst (Tuple.pair coord)
                            |> addWalked done
                    )
                    ( [], walk )
                    children
                    |> Tuple.mapFirst (\done -> InFront data (List.reverse done))

            Viewport data child ->
                let
                    inViewport : WalkingIn id
                    inViewport =
                        walkInto data.id walk within

                    contentAt : Coord Units.UiPixels
                    contentAt =
                        Coord.plus (contentPosition (shownViewport data child model)) position
                in
                walkTexts
                    model
                    { inViewport
                        | clip =
                            Bounds.intersection within.clip (viewportInside position data child)
                                |> Maybe.withDefault { topLeft = Coord.origin, bottomRight = Coord.origin }
                        , viewport =
                            Just
                                { id = data.id
                                , contentTop = Coord.yRaw contentAt
                                , height = Quantity.unwrap (insideHeight data.viewportHeight)
                                }
                    }
                    contentAt
                    child
                    walk
                    |> Tuple.mapFirst (Viewport data)

            Lazy id lazies child ->
                walkTexts model within position child walk |> Tuple.mapFirst (Lazy id lazies)

            Sourced source child ->
                walkTexts model within position child walk |> Tuple.mapFirst (Sourced source)

            OnHover data child ->
                walkTexts model within position child walk |> Tuple.mapFirst (OnHover data)

            TextInput _ ->
                ( element, walk )

            TextInputMultiline _ ->
                ( element, walk )

            CodeEditor _ ->
                ( element, walk )

            Quads _ ->
                ( element, walk )

            Slider _ ->
                ( element, walk )

            Picture _ ->
                ( element, walk )

            Empty ->
                ( element, walk )


{-| Adds what `walkTexts` made of a child to the children before it (last first).
-}
addWalked : List child -> ( child, TextWalk id ) -> ( List child, TextWalk id )
addWalked done ( child, walk ) =
    ( child :: done, walk )


{-| What is in an element with this id.
-}
walkInto : id -> TextWalk id -> WalkingIn id -> WalkingIn id
walkInto id walk within =
    { clip = within.clip
    , viewport = within.viewport
    , outermost =
        case within.outermost of
            Just _ ->
                within.outermost

            Nothing ->
                Just id
    , inScope = within.inScope || walk.scope == InScope (Just id)
    }


{-| A text with the selected part of it marked behind it, and the cursor in front.
-}
markText : TextCursor.Mark -> Coord Units.UiPixels -> Element id -> Element id
markText mark textSize element =
    let
        filled : Color -> List (Bounds Units.UiPixels) -> ( Coord Units.UiPixels, Element id )
        filled color areas =
            ( Coord.origin
            , Quads
                { size = textSize
                , triangles =
                    List.concatMap
                        (\area -> Sprite.rectangle color area area.topLeft (Coord.minus area.topLeft area.bottomRight))
                        areas
                }
            )
    in
    InFront
        { cachedSize = textSize }
        [ filled Color.selectionColor mark.selected
        , ( Coord.origin, element )
        , filled Color.textColor
            (case mark.caret of
                Just caret ->
                    [ caret ]

                Nothing ->
                    []
            )
        ]



-- DRAWING


{-| The triangles that draw the UI in drawing order (back to front), given the hovered and
focused ids, on a screen with the given UI scale. A parent draws before its children, and
`inFront` elements after the child.
-}
view :
    Model id
    -> Time.Posix
    -> Units.UiScale
    -> Bool
    -> Maybe id
    -> Coord Units.DevicePixels
    -> Element id
    -> List (Sprite.Triangle Units.DevicePixels)
view uiState time scale showUiBorder maybeHover screenSize element =
    viewList
        uiState
        time
        scale
        showUiBorder
        maybeHover
        { topLeft = Coord.origin, bottomRight = Coord.toUi scale screenSize }
        Coord.origin
        element


viewList :
    Model id
    -> Time.Posix
    -> Units.UiScale
    -> Bool
    -> Maybe id
    -> Bounds Units.UiPixels
    -> Coord Units.UiPixels
    -> Element id
    -> List (Sprite.Triangle Units.DevicePixels)
viewList model time scale showUiBorder maybeHover clipBounds position element =
    case
        Bounds.intersection
            clipBounds
            { topLeft = position, bottomRight = Coord.plus position (sizeHelper element) }
    of
        Just viewport3 ->
            case element of
                TextInput data ->
                    TextInput.view
                        scale
                        viewport3
                        data.style
                        position
                        (model.focus == Just data.id)
                        data.isValid
                        (getTextInput data.id model).current

                TextInputMultiline data ->
                    let
                        state =
                            getTextInputMultiline data.id model
                    in
                    TextInputMultiline.view
                        scale
                        viewport3
                        data.style
                        position
                        (model.focus == Just data.id)
                        state

                CodeEditor data ->
                    CodeEditor.view
                        scale
                        viewport3
                        data.style
                        position
                        (model.focus == Just data.id)
                        data.underlines
                        (getCodeEditor data.id model)

                Text data ->
                    (if showUiBorder then
                        borderAndFillView
                            scale
                            viewport3
                            position
                            (BorderOnly { borderWidth = 1, borderColor = Color.focusedUiColor })
                            data.cachedSize

                     else
                        []
                    )
                        ++ Sprite.customText scale data.fontSize viewport3 data.segments position

                Button data child ->
                    let
                        state : ButtonPress
                        state =
                            getButton data.id model
                    in
                    borderAndFillView
                        scale
                        viewport3
                        position
                        (if Just data.id == maybeHover then
                            data.borderAndFillHover

                         else if Just data.id == model.focus then
                            data.borderAndFillFocus

                         else
                            data.style
                        )
                        data.cachedSize
                        ++ (case state.buttonDown of
                                Just ( buttonDownAt, buttonDownPos ) ->
                                    let
                                        timeElapsed : Duration
                                        timeElapsed =
                                            Duration.from buttonDownAt time

                                        opacity =
                                            50 - round (Duration.inSeconds timeElapsed * 100)
                                    in
                                    if opacity > 0 then
                                        Sprite.circle
                                            (Color.pressColor opacity)
                                            1
                                            (Coord.toTuple buttonDownPos |> Tuple.mapBoth toFloat toFloat)
                                            (Quantity.at buttonCircleGrowSpeed timeElapsed |> Units.inUi |> min 100)
                                            |> Sprite.move position
                                            |> Sprite.clipTo (boundsToArea (Bounds.shrink (Units.ui 2) viewport3))
                                            |> Sprite.toDevice scale

                                    else
                                        []

                                Nothing ->
                                    []
                           )
                        ++ viewList
                            model
                            time
                            scale
                            showUiBorder
                            maybeHover
                            viewport3
                            (Coord.plus (paddingTopLeft data.pad) position)
                            child
                        ++ List.concatMap
                            (viewList model time scale showUiBorder maybeHover viewport3 position)
                            data.inFront

                Row data children ->
                    visibleChildPositions sizeHelper True data.gap position viewport3 children
                        |> List.concatMap
                            (\( at, child ) -> viewList model time scale showUiBorder maybeHover viewport3 at child)

                Column data children ->
                    visibleChildPositions sizeHelper False data.gap position viewport3 children
                        |> List.concatMap
                            (\( at, child ) -> viewList model time scale showUiBorder maybeHover viewport3 at child)

                Single data child ->
                    borderAndFillView
                        scale
                        viewport3
                        position
                        (if showUiBorder then
                            case data.style of
                                NoBorderOrFill ->
                                    BorderOnly { borderWidth = 1, borderColor = Color.focusedUiColor }

                                BorderOnly _ ->
                                    BorderOnly { borderWidth = 1, borderColor = Color.focusedUiColor }

                                FillOnly fillColor ->
                                    BorderAndFill
                                        { borderWidth = 1, borderColor = Color.focusedUiColor, fillColor = fillColor }

                                BorderAndFill data2 ->
                                    BorderAndFill
                                        { borderWidth = 1
                                        , borderColor = Color.focusedUiColor
                                        , fillColor = data2.fillColor
                                        }

                                BorderFillAndDots data2 ->
                                    BorderFillAndDots { data2 | borderWidth = 1, borderColor = Color.focusedUiColor }

                         else
                            data.style
                        )
                        data.cachedSize
                        ++ viewList
                            model
                            time
                            scale
                            showUiBorder
                            maybeHover
                            viewport3
                            (Coord.plus (paddingTopLeft data.pad) position)
                            child

                InFront _ children ->
                    List.concatMap
                        (\( coord, child ) ->
                            viewList
                                model
                                time
                                scale
                                showUiBorder
                                maybeHover
                                viewport3
                                (Coord.plus coord position)
                                child
                        )
                        children

                Quads data ->
                    viewTriangles scale viewport3 position data.triangles

                Slider data ->
                    viewTriangles scale viewport3 position data.triangles

                Picture data ->
                    let
                        ( offset, shown ) =
                            fitted data
                    in
                    viewTriangles scale viewport3 (Coord.plus offset position) (imageTriangles shown)

                Empty ->
                    []

                Viewport data child ->
                    let
                        childSize : Coord Units.UiPixels
                        childSize =
                            sizeHelper child

                        viewportModel =
                            shownViewport data child model
                    in
                    borderAndFillView
                        scale
                        viewport3
                        position
                        (BorderOnly { borderWidth = viewportOutlineWidth, borderColor = Color.outlineColor })
                        (viewportSize data child)
                        ++ (case Bounds.intersection viewport3 (viewportInside position data child) of
                                Just inside ->
                                    viewList
                                        model
                                        time
                                        scale
                                        showUiBorder
                                        maybeHover
                                        inside
                                        (Coord.plus (contentPosition viewportModel) position)
                                        child
                                        ++ (Scrollbar.view
                                                inside
                                                -- The scroll bar's strip, over the right of the content.
                                                (Coord.plus
                                                    (Coord.xy (Coord.xRaw childSize - Scrollbar.width) 0)
                                                    position
                                                )
                                                (viewportGeometry data.viewportHeight childSize)
                                                (scrolled viewportModel.offset)
                                                viewportModel
                                                |> Sprite.toDevice scale
                                           )

                                Nothing ->
                                    []
                           )

                Lazy _ _ child ->
                    viewList model time scale showUiBorder maybeHover viewport3 position child

                Sourced _ child ->
                    viewList model time scale showUiBorder maybeHover viewport3 position child

                OnHover data child ->
                    let
                        isShown : Bool
                        isShown =
                            case maybeHover of
                                Just hoverId ->
                                    (hoverId == data.id)
                                        || (findElement hoverId child /= Nothing)
                                        || (findElement hoverId data.shown /= Nothing)

                                Nothing ->
                                    False
                    in
                    viewList model time scale showUiBorder maybeHover viewport3 position child
                        ++ (if isShown then
                                viewList
                                    model
                                    time
                                    scale
                                    showUiBorder
                                    maybeHover
                                    viewport3
                                    (Coord.plus data.position position)
                                    data.shown

                            else
                                []
                           )

        Nothing ->
            []


buttonCircleGrowSpeed : Quantity Float (Quantity.Rate Units.UiPixels Duration.Seconds)
buttonCircleGrowSpeed =
    Quantity.rate (Units.ui 250) Duration.second


borderAndFillView :
    Units.UiScale
    -> Bounds Units.UiPixels
    -> Coord Units.UiPixels
    -> Style
    -> Coord Units.UiPixels
    -> List (Sprite.Triangle Units.DevicePixels)
borderAndFillView scale clipBounds position style size2 =
    case style of
        NoBorderOrFill ->
            []

        BorderOnly { borderWidth, borderColor } ->
            let
                verticalSize =
                    Coord.xy borderWidth (Coord.yRaw size2)

                horizontalSize =
                    Coord.xy (Coord.xRaw size2) borderWidth
            in
            Sprite.rectangle borderColor clipBounds position verticalSize
                ++ Sprite.rectangle borderColor
                    clipBounds
                    (Coord.plus
                        ( Coord.x size2 |> Quantity.minus (Units.ui borderWidth), Quantity.zero )
                        position
                    )
                    verticalSize
                ++ Sprite.rectangle borderColor clipBounds position horizontalSize
                ++ Sprite.rectangle borderColor
                    clipBounds
                    (Coord.plus
                        ( Quantity.zero, Coord.y size2 |> Quantity.minus (Units.ui borderWidth) )
                        position
                    )
                    horizontalSize
                |> Sprite.toDevice scale

        FillOnly fillColor ->
            Sprite.rectangle fillColor clipBounds position size2 |> Sprite.toDevice scale

        BorderAndFill { borderWidth, borderColor, fillColor } ->
            Sprite.rectangle borderColor clipBounds position size2
                ++ Sprite.rectangle
                    fillColor
                    clipBounds
                    (Coord.plus (Coord.xy borderWidth borderWidth) position)
                    (size2 |> Coord.minus (Coord.xy (2 * borderWidth) (2 * borderWidth)))
                |> Sprite.toDevice scale

        BorderFillAndDots { borderWidth, borderColor, fillColor, dotColor } ->
            let
                inside =
                    Coord.plus (Coord.xy borderWidth borderWidth) position

                insideSize =
                    size2 |> Coord.minus (Coord.xy (2 * borderWidth) (2 * borderWidth))
            in
            Sprite.rectangle borderColor clipBounds position size2
                ++ Sprite.rectangle fillColor clipBounds inside insideSize
                ++ Sprite.dotGrid dotColor clipBounds inside insideSize
                |> Sprite.toDevice scale


{-| A viewport as `Sprite.clipTo` takes it.
-}
boundsToArea : Bounds Units.UiPixels -> { left : Float, top : Float, right : Float, bottom : Float }
boundsToArea bounds =
    { left = toFloat (Coord.xRaw bounds.topLeft)
    , top = toFloat (Coord.yRaw bounds.topLeft)
    , right = toFloat (Coord.xRaw bounds.bottomRight)
    , bottom = toFloat (Coord.yRaw bounds.bottomRight)
    }


{-| Where and when a button was last pressed.
-}
type alias ButtonPress =
    { buttonDown : Maybe ( Time.Posix, Coord Units.LocalUiPixels ) }


buttonMouseDown : Time.Posix -> Coord Units.LocalUiPixels -> ButtonPress -> ButtonPress
buttonMouseDown time point model =
    { model | buttonDown = Just ( time, point ) }
