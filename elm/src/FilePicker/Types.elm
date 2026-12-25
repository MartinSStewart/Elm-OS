module FilePicker.Types exposing (Tab(..), UiId(..))

{-| The file picker's ids (FilePicker.elm): here rather than there, as UiId.elm imports them and
can't import a module that imports it.
-}


{-| The kinds of files the picker lists, one at a time.
-}
type Tab
    = Pictures
    | Drawings
    | Songs
    | Videos
    | TextFiles


type UiId
    = TabButton Tab
      -- A file, by FilePicker.File's `id`.
    | ChooseButton String
      -- A Vector editor drawing as SVG rather than the WebP picture ChooseButton makes of it.
    | ChooseSvgButton String
    | CancelButton
    | Viewport
      -- What the picker covers the window with.
    | Overlay
