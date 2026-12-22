module Evergreen.V56.Music.Types exposing (..)

{-| The ids of the Music app's elements: here rather than in Music.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = LibraryButton
    | FindButton
    | AddressInput
    | AddButton
    | PreviousButton
    | PlayButton
    | NextButton
    | SeekBar
    | LibraryViewport
      -- By the song's id.
    | SongButton Int
    | RemoveButton Int
    | SearchInput
    | SearchButton
    | BackButton
    | FindViewport
      -- By its place in the list.
    | AlbumButton Int
    | TrackButton Int
    | AddAllButton
