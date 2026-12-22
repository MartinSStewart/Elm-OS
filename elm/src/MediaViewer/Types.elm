module MediaViewer.Types exposing (UiId(..))

{-| The ids of the media viewer's elements. They are here and not in
MediaViewer.elm because UiId.elm holds them (see its note).
-}


type UiId
    = PreviewList
      -- The picture's place in the list: the screenshots, newest first, then the textures.
    | Preview Int
    | ImageArea
    | ZoomInButton
    | ZoomOutButton
    | ActualSizeButton
    | FitButton
    | DeleteButton
    | PlayButton
    | SeekBar
