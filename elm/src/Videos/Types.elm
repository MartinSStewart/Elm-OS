module Videos.Types exposing (UiId(..))

{-| The ids of the Videos app's elements: here rather than in Videos.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = AddressInput
    | AddButton
    | LibraryViewport
      -- The number of the video.
    | VideoButton Int
    | RemoveButton Int
      -- The place of a film in `Videos.films`.
    | FilmButton Int
    | BackButton
    | PlayButton
    | SeekBar
    | Picture
