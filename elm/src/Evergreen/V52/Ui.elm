module Evergreen.V52.Ui exposing (..)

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

import Duration exposing (Duration, Seconds)
import Evergreen.V29.Button
import Evergreen.V29.Color exposing (Color)
import Evergreen.V29.Coord exposing (Coord)
import Evergreen.V29.Image exposing (Image)
import Evergreen.V29.Units exposing (DevicePixels, UiPixels, UiScale)
import Evergreen.V45.CodeEditor
import Evergreen.V45.Sprite exposing (Triangle)
import Evergreen.V45.TextInput
import Evergreen.V45.TextInputMultiline
import Evergreen.V52.NonemptyArray exposing (NonemptyArray)
import Interned exposing (Interner)
import Quantity exposing (Quantity, Rate)
import SeqDict exposing (SeqDict)
import Time


type alias RowColumn =
    { gap : Int
    , cachedSize : Coord UiPixels
    }


type alias ButtonData id lazy =
    { id : id
    , pad : Padding
    , style : Style
    , borderAndFillFocus : Style
    , borderAndFillHover : Style
    , cachedSize : Coord UiPixels
    , inFront : List (ElementFull id lazy)
    }


type Element id
    = Element (ElementFull id (SeqDict id (Element id)))


{-| A screenshot: one frame and the nodes it is made of.
-}
type alias Screenshot =
    { nodes : Interner ElementCompact, frame : Frame }


{-| A screen recording: its frames share one table of nodes, so a part of the screen
that didn't change between frames is kept once.
-}
type alias ScreenRecording =
    { nodes : Interner ElementCompact, frames : NonemptyArray Frame }


{-| When a frame was taken, the UI scale of the screen it was taken on, and the id of its
top node.
-}
type alias Frame =
    { time : Time.Posix, uiScale : UiScale, root : NodeId }


{-| A node's id in a `Screenshot`'s or `ScreenRecording`'s `nodes`.
-}
type alias NodeId =
    Int


{-| An element as a screenshot keeps it: like `ElementFull`, but each child is the id of a
node in an `Interner`, which holds every distinct node once (so equal parts of a picture,
or of the frames of a recording, are one node), and each element with state (text inputs,
viewports, buttons) holds its state itself instead of an id. Nothing in it is hovered or
focused, and a `Lazy` or `Sourced` is left out, keeping only what it holds.
-}
type ElementCompact
    = CompactTextInput { state : Evergreen.V45.TextInput.Model, style : Evergreen.V45.TextInput.Style, isValid : Bool }
    | CompactTextInputMultiline
        { state : Evergreen.V45.TextInputMultiline.Model
        , style : Evergreen.V45.TextInputMultiline.Style
        }
    | CompactCodeEditor
        { state : Evergreen.V45.CodeEditor.Model
        , style : Evergreen.V45.CodeEditor.Style
        , underlines : Evergreen.V45.CodeEditor.Underlines
        }
    | CompactText
        { fontSize : Evergreen.V45.Sprite.FontSize
        , segments : List Evergreen.V45.Sprite.Segment
        , cachedSize : Coord UiPixels
        }
    | CompactButton
        { state : Evergreen.V29.Button.Model
        , pad : Padding
        , style : Style
        , borderAndFillFocus : Style
        , borderAndFillHover : Style
        , cachedSize : Coord UiPixels
        , inFront : List NodeId
        }
        NodeId
    | CompactRow RowColumn (List NodeId)
    | CompactColumn RowColumn (List NodeId)
    | CompactSingle { pad : Padding, style : Style, cachedSize : Coord UiPixels, hasId : Bool } NodeId
    | CompactInFront { cachedSize : Coord UiPixels } (List ( Coord UiPixels, NodeId ))
    | CompactQuads { size : Coord UiPixels, triangles : List (Triangle UiPixels) }
    | CompactPicture { size : Coord UiPixels, scale : Float, image : Image, sampling : Evergreen.V45.Sprite.Sampling }
    | CompactEmpty
    | CompactViewport { state : ViewportModel, viewportHeight : Quantity Int UiPixels } NodeId


type ElementFull id lazy
    = TextInput { id : id, style : Evergreen.V45.TextInput.Style, isValid : Bool }
    | TextInputMultiline
        { id : id
        , style : Evergreen.V45.TextInputMultiline.Style
        }
    | CodeEditor
        { id : id
        , style : Evergreen.V45.CodeEditor.Style
        , underlines : Evergreen.V45.CodeEditor.Underlines
        }
    | Text
        { fontSize : Evergreen.V45.Sprite.FontSize
        , segments : List Evergreen.V45.Sprite.Segment
        , cachedSize : Coord UiPixels
        , linkId : Maybe id
        }
    | Button (ButtonData id lazy) (ElementFull id lazy)
    | Row RowColumn (List (ElementFull id lazy))
    | Column RowColumn (List (ElementFull id lazy))
    | Single
        { pad : Padding
        , style : Style
        , cachedSize : Coord UiPixels
        , id : Maybe id
        }
        (ElementFull id lazy)
      -- Elements on top of each other at the same place, each drawn over the ones before
      -- it. `cachedSize` is the first one's size: the others can reach outside it.
    | InFront { cachedSize : Coord UiPixels } (List ( Coord UiPixels, ElementFull id lazy ))
    | Quads { size : Coord UiPixels, triangles : List (Triangle UiPixels) }
      -- An image (`image`): its triangles are made in `view`, only for the chunks in sight.
    | Picture { size : Coord UiPixels, scale : Float, image : Image, sampling : Evergreen.V45.Sprite.Sampling }
    | Empty
    | Viewport (ViewportData id) (ElementFull id lazy)
      -- What `lazyKeyed` made: its key (which call it was, with the arguments), and
      -- every `Lazy` inside it by key, so that reusing it reuses them too.
    | Lazy id lazy (ElementFull id lazy)
      -- Where in the source code the element was made: tools/wire puts each element a Ui
      -- function makes in one (see UiSource.elm), for the outline mode's UI Source Map (`sourcesAt`).
    | Sourced Source (ElementFull id lazy)


type alias ViewportData id =
    { id : id
    , viewportHeight : Quantity Int UiPixels
    }


type ElementState
    = TextInputState Evergreen.V45.TextInput.Model
    | TextInputMultilineState Evergreen.V45.TextInputMultiline.Model
    | CodeEditorState Evergreen.V45.CodeEditor.Model
    | ViewportState ViewportModel
    | ButtonState Evergreen.V29.Button.Model


type alias Model id =
    { focus : Maybe id
    , uiState : SeqDict id ElementState
    , mouseStill : { at : Coord UiPixels, seconds : Duration }
    }


type alias ViewportModel =
    { offset : Quantity Float UiPixels
    , target : Quantity Float UiPixels

    -- Gliding after a touchpad scroll: UI pixels a second (positive is down), slowing
    -- down, and the lowest offset it can reach (the bottom of the content).
    , momentum : Float
    , bottom : Quantity Float UiPixels

    -- While the mouse drags the scroll bar: how far below the top of the thumb it holds it.
    , grab : Maybe Int

    -- The scroll bar fades in (0 to 1) while the mouse is over the viewport, and widens
    -- (0 to 1) to the width it can be pressed in while the mouse is over that.
    , scrollbarShown : Float
    , scrollbarWidened : Float
    }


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



-- TEXT
-- TEXT INPUTS
-- BUTTONS
-- LAYOUT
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



-- WIDTH HELPERS
-- TARGET SIZES (TRYING OUT: the functions ending in 2)
-- WHERE ELEMENTS ARE MADE


{-| Where an element was made: the module, the line, and the Ui function called there.
-}
type alias Source =
    { module_ : String, line : Int, function : String }



-- BUTTONS
-- HOVER AND FOCUS
-- DRAWING
