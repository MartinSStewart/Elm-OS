module Evergreen.V64.MediaViewer.Types exposing (..)

{-| The ids of the media viewer's elements. They are here and not in
MediaViewer.elm because UiId.elm holds them (see its note).
-}


type UiId
    = AppFrame
    | PreviewList
      -- The picture's place in the list: Main's, newest first, then the texture atlas.
    | Preview Int
    | ImageArea
    | ZoomInButton
    | ZoomOutButton
    | ActualSizeButton
    | FitButton
    | DeleteButton
    | PlayButton
    | SeekBar
      -- What a saved picture says about itself, and the button that shows where it was taken.
    | DetailsViewport
    | MapButton
      -- Shows the panel for adding videos (MediaViewer.Videos), or puts it away. The rest are in it.
    | AddVideoButton
    | AddressInput
    | AddButton
      -- A film's place in the panel's list.
    | FilmButton Int
