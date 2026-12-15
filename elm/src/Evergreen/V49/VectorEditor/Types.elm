module Evergreen.V49.VectorEditor.Types exposing (..)

{-| The vector editor's element ids. They are here and not in VectorEditor.elm because
UiId.elm holds them (see its note).
-}


type UiId
    = OpenButton
    | CloseButton
    | Canvas
    | UndoButton
    | RedoButton
    | AddLayerButton
    | DuplicateButton
    | MirrorButton
    | LayersViewport
      -- A layer, by its id: makes it the current one.
    | LayerButton Int
    | MoveLayerUpButton Int
    | MoveLayerDownButton Int
    | RemoveLayerButton Int
      -- A colour of the palette, by its place in Color.paintPalette.
    | ColorButton Int
