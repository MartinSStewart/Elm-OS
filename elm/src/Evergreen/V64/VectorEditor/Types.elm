module Evergreen.V64.VectorEditor.Types exposing (..)

{-| The vector editor's element ids. They are here and not in VectorEditor.elm because
UiId.elm holds them (see its note).
-}


type UiId
    = AppFrame
    | Canvas
    | UndoButton
    | RedoButton
    | AddLayerButton
    | DuplicateButton
    | MirrorButton
    | LayersViewport
      -- How many pixels across the icon preview is.
    | IconSizeButton Int
      -- A layer, by its id: makes it the current one.
    | LayerButton Int
    | MoveLayerUpButton Int
    | MoveLayerDownButton Int
    | RemoveLayerButton Int
      -- A colour of the palette, by its place in Color.paintPalette.
    | ColorButton Int
      -- Keeps the drawing under the name typed in NameInput.
    | SaveButton
    | NameInput
      -- Shows the saved drawings in the canvas' place, or the canvas again.
    | LoadButton
    | SavedViewport
      -- A saved drawing, by its name: opens it.
    | SavedButton String
    | DeleteSavedButton String
      -- Goes back to the last commit's version of a changed drawing.
    | RevertButton String
      -- A place in code where the open drawing is used, by its place in the list.
    | UsagesViewport
    | UsageButton Int
