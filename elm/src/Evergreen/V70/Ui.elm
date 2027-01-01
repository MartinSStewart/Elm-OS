module Evergreen.V70.Ui exposing (..)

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
import Duration exposing (Duration)
import Evergreen.V52.NonemptyArray exposing (NonemptyArray)
import Evergreen.V54.Units
import Evergreen.V57.Color exposing (Color)
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V64.Image exposing (Image)
import Evergreen.V66.CodeEditor
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V67.TextInputMultiline
import Evergreen.V70.TextCursor
import Interned
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Time


type alias RowColumn =
    { gap : Int
    , cachedSize : Coord Evergreen.V54.Units.UiPixels
    }


type alias ButtonData id =
    { id : id
    , pad : Padding
    , style : Style
    , borderAndFillFocus : Style
    , borderAndFillHover : Style
    , cachedSize : Coord Evergreen.V54.Units.UiPixels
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
    { time : Time.Posix, uiScale : Evergreen.V54.Units.UiScale, root : NodeId }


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
    = CompactTextInput { state : Evergreen.V66.TextInput.Model, style : Evergreen.V66.TextInput.Style, isValid : Bool }
    | CompactTextInputMultiline
        { state : Evergreen.V67.TextInputMultiline.Model
        , style : Evergreen.V67.TextInputMultiline.Style
        }
    | CompactCodeEditor
        { state : Evergreen.V66.CodeEditor.Model
        , style : Evergreen.V66.CodeEditor.Style
        , underlines : Evergreen.V66.CodeEditor.Underlines
        }
    | CompactText
        { fontSize : Evergreen.V66.Sprite.FontSize
        , segments : List Evergreen.V66.Sprite.Segment
        , cachedSize : Coord Evergreen.V54.Units.UiPixels
        }
    | CompactButton
        { state : ButtonPress
        , pad : Padding
        , style : Style
        , borderAndFillFocus : Style
        , borderAndFillHover : Style
        , cachedSize : Coord Evergreen.V54.Units.UiPixels
        , inFront : List NodeId
        }
        NodeId
    | CompactRow RowColumn (List NodeId)
    | CompactColumn RowColumn (List NodeId)
    | CompactSingle
        { pad : Padding
        , style : Style
        , cachedSize : Coord Evergreen.V54.Units.UiPixels
        , hasId : Bool
        }
        NodeId
    | CompactInFront
        { cachedSize : Coord Evergreen.V54.Units.UiPixels }
        (List
            ( Coord Evergreen.V54.Units.UiPixels
            , NodeId
            )
        )
    | CompactQuads
        { size : Coord Evergreen.V54.Units.UiPixels
        , triangles : List (Evergreen.V66.Sprite.Triangle Evergreen.V54.Units.UiPixels)
        }
    | CompactPicture
        { size : Coord Evergreen.V54.Units.UiPixels
        , scale : { across : Float, down : Float }
        , image : Image
        , sampling : Evergreen.V66.Sprite.Sampling
        }
    | CompactEmpty
    | CompactViewport { state : ViewportModel, viewportHeight : Quantity Int Evergreen.V54.Units.UiPixels } NodeId


type Element id
    = TextInput { id : id, style : Evergreen.V66.TextInput.Style, isValid : Bool }
    | TextInputMultiline
        { id : id
        , style : Evergreen.V67.TextInputMultiline.Style
        }
    | CodeEditor
        { id : id
        , style : Evergreen.V66.CodeEditor.Style
        , underlines : Evergreen.V66.CodeEditor.Underlines
        }
    | Text
        { fontSize : Evergreen.V66.Sprite.FontSize
        , segments : List Evergreen.V66.Sprite.Segment

        -- The text before it was wrapped, to copy (TextCursor.elm).
        , unwrapped : List Evergreen.V66.Sprite.Segment
        , cachedSize : Coord Evergreen.V54.Units.UiPixels
        , linkId : Maybe id
        }
    | Button (ButtonData id) (Element id)
    | Row RowColumn (List (Element id))
    | Column RowColumn (List (Element id))
    | Single
        { pad : Padding
        , style : Style
        , cachedSize : Coord Evergreen.V54.Units.UiPixels
        , id : Maybe id
        }
        (Element id)
      -- Elements on top of each other at the same place, each drawn over the ones before
      -- it. `cachedSize` is the first one's size: the others can reach outside it.
    | InFront
        { cachedSize : Coord Evergreen.V54.Units.UiPixels }
        (List
            ( Coord Evergreen.V54.Units.UiPixels
            , Element id
            )
        )
    | Quads
        { size : Coord Evergreen.V54.Units.UiPixels
        , triangles : List (Evergreen.V66.Sprite.Triangle Evergreen.V54.Units.UiPixels)
        }
      -- Quads the mouse can drag along (`slider`).
    | Slider
        { id : id
        , size : Coord Evergreen.V54.Units.UiPixels
        , triangles : List (Evergreen.V66.Sprite.Triangle Evergreen.V54.Units.UiPixels)
        }
      -- An image (`image`): its triangles are made in `view`, only for the chunks in sight.
    | Picture
        { size : Coord Evergreen.V54.Units.UiPixels
        , scale : { across : Float, down : Float }
        , image : Image
        , sampling : Evergreen.V66.Sprite.Sampling
        }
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
    | OnHover { id : id, position : Coord Evergreen.V54.Units.UiPixels, shown : Element id } (Element id)


type alias ViewportData id =
    { id : id
    , viewportHeight : Quantity Int Evergreen.V54.Units.UiPixels
    }


type ElementState
    = TextInputState Evergreen.V66.TextInput.Model
    | TextInputMultilineState Evergreen.V67.TextInputMultiline.Model
    | CodeEditorState Evergreen.V66.CodeEditor.Model
    | ViewportState ViewportModel
    | ButtonState ButtonPress


type alias Model id =
    { focus : Maybe id
    , uiState : UiState id
    , mouseStill : { at : Coord Evergreen.V54.Units.UiPixels, seconds : Duration }
    }


{-| The state of every element that has any, under its id. An app is given every app's
(App.Event), so it is opaque: a state can be looked up by its id, and an app has only its own ids,
but nothing this module exposes may list the ids or the states, or say anything about all of them.
-}
type UiState id
    = UiState (SeqDict id ElementState)


init : Model id
init =
    { focus = Nothing
    , uiState = UiState SeqDict.empty
    , mouseStill = { at = Evergreen.V64.Coord.origin, seconds = Quantity.zero }
    }


type alias ViewportModel =
    { offset : Quantity Float Evergreen.V54.Units.UiPixels
    , target : Quantity Float Evergreen.V54.Units.UiPixels

    -- Gliding after a touchpad scroll: UI pixels a second (positive is down), slowing
    -- down, and the lowest offset it can reach (the bottom of the content).
    , momentum : Float
    , bottom : Quantity Float Evergreen.V54.Units.UiPixels

    -- While the mouse drags the scroll bar: how far below the top of the thumb it holds it.
    , grab : Maybe Int

    -- The scroll bar fades in (0 to 1) while the mouse is over the viewport, and widens
    -- (0 to 1) to the width it can be pressed in while the mouse is over that.
    , scrollbarShown : Float
    , scrollbarWidened : Float
    }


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



-- TEXT
-- TEXT INPUTS
-- BUTTONS


empty : Element id
empty =
    Empty


defaultElBorderAndFill : Style
defaultElBorderAndFill =
    BorderAndFill
        { borderWidth = 2, borderColor = Evergreen.V57.Color.outlineColor, fillColor = Evergreen.V57.Color.fillColor }


defaultButtonBorderAndFill : Style
defaultButtonBorderAndFill =
    BorderAndFill
        { borderWidth = 2, borderColor = Evergreen.V57.Color.outlineColor, fillColor = Evergreen.V57.Color.fillColor2 }


defaultButtonBorderAndFillFocus : Style
defaultButtonBorderAndFillFocus =
    BorderAndFill
        { borderWidth = 2
        , borderColor = Evergreen.V57.Color.focusedUiColor
        , fillColor = Evergreen.V57.Color.fillColor2
        }


defaultButtonBorderAndFillHover : Style
defaultButtonBorderAndFillHover =
    BorderAndFill
        { borderWidth = 2, borderColor = Evergreen.V57.Color.outlineColor, fillColor = Evergreen.V57.Color.fillColor3 }


windowBorderAndFill : Style
windowBorderAndFill =
    BorderFillAndDots
        { borderWidth = 1
        , borderColor = Evergreen.V57.Color.outlineColor
        , fillColor = Evergreen.V57.Color.fillColor
        , dotColor = Evergreen.V57.Color.dotGridColor
        }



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
-- TEXT CURSOR
-- DRAWING


{-| Where and when a button was last pressed.
-}
type alias ButtonPress =
    { buttonDown : Maybe ( Time.Posix, Coord Evergreen.V54.Units.LocalUiPixels ) }
