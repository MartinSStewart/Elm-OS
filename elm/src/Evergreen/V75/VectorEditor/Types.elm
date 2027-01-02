module Evergreen.V75.VectorEditor.Types exposing (..)

{-| The vector editor's element ids. They are here and not in VectorEditor.elm because
UiId.elm holds them (see its note).
-}

import Evergreen.V74.Paint.Types


{-| A modifier of the current layer, by its place in the stack (0 is applied first).
-}
type ModifierIndex
    = ModifierIndex Int


{-| What shows under the tabs at the bottom of the sidebar: where code uses the drawing, how it
looks small and tiled, or the current layer's modifiers.
-}
type Panel
    = UsagesPanel
    | PreviewPanel
    | ModifiersPanel


type UiId
    = Canvas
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
      -- A colour slider, by its channel (0 to 2).
    | ColorSlider Int
    | SpaceButton Evergreen.V74.Paint.Types.Space
      -- The next click, anywhere, chooses the colour under the mouse.
    | PickButton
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
      -- One of the tabs of the sidebar, and what scrolls under it.
    | PanelButton Panel
    | PanelViewport Panel
      -- A place in code where the open drawing is used, by its place in the list.
    | UsageButton Int
      -- The current layer's modifiers.
    | AddMirrorButton
    | AddCopiesButton
    | ModifierCheckbox ModifierIndex
    | MoveModifierUpButton ModifierIndex
    | MoveModifierDownButton ModifierIndex
    | RemoveModifierButton ModifierIndex
    | MirrorAngleSlider ModifierIndex
    | FewerCopiesButton ModifierIndex
    | MoreCopiesButton ModifierIndex
