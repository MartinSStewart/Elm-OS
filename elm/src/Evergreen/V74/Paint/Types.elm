module Evergreen.V74.Paint.Types exposing (..)

{-| The ids of the paint program's elements. They are here and not in Paint.elm because
UiId.elm holds them (see its note).
-}

import Evergreen.V58.Sprites


{-| What the mouse does on the canvas.
-}
type Tool
    = Pen
    | Fill


{-| The colour space the colour sliders show.
-}
type Space
    = Rgb
    | Hsl
    | Hsv
      -- CIELAB.
    | Lab


type UiId
    = ClearButton
    | UndoButton
    | RedoButton
    | Canvas
      -- A colour of the palette, by its place in Color.paintPalette.
    | ColorButton Int
      -- Painting with it makes pixels transparent.
    | TransparentButton
      -- A brush, by its radius.
    | BrushButton Int
      -- A tool, by which one.
    | ToolButton Tool
      -- Turns dithering on and off: painting only some of the pixels.
    | DitherButton
      -- How many of each 16 pixels dithering paints.
    | DitherSlider
      -- The canvas size, typed as width x height in pixels: Enter (or ResizeButton) applies it.
    | SizeInput
    | ResizeButton
      -- Keeps the canvas as a picture under the name typed in NameInput, and shows the pictures.
    | SaveButton
    | NameInput
      -- Shows the saved pictures and the sprites to open, instead of the canvas.
    | LoadButton
    | PicturesViewport
      -- A saved picture, by its name: opens it.
    | SavedButton String
      -- Goes back to the last commit's version of a changed picture.
    | RevertButton String
    | DeleteButton String
      -- A place in code where the open picture is used, by its place in the list: shows it in Code.
    | UsagesViewport
    | UsageButton Int
      -- A sprite of the texture atlas at a UI scale (1 or 2): opens it.
    | SpriteButton Evergreen.V58.Sprites.Name Int
      -- A colour slider, by its channel (0 to 2).
    | ColorSlider Int
    | SpaceButton Space
      -- The next click, anywhere, chooses the colour under the mouse.
    | PickButton
    | ZoomOutButton
    | ZoomInButton
    | ActualSizeButton
      -- Zooms to show the whole canvas.
    | FitButton
