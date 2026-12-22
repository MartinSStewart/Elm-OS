module GameBoy.Types exposing (Slider(..), UiId(..))

{-| The ids of the Game Boy app's elements: here rather than in GameBoy.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = AddressInput
    | DownloadAddressButton
      -- A game in the player's list, by its place in it.
    | PlayButton Int
    | RemoveButton Int
      -- A game in Homebrew Hub's list, by its place in it.
    | DownloadButton Int
    | ReloadListButton
    | TitleInput
    | AuthorInput
    | ClearSearchButton
    | MoreButton
      -- An author's name in Homebrew Hub's list: which one is found from where the mouse is.
    | AuthorLink
    | GamesViewport
    | Panel
    | GamesButton
    | PauseButton
    | StartOverButton
    | SoundButton
    | Slider Slider
    | Link


{-| The sliders over a game.
-}
type Slider
    = Volume
    | Brightness
    | Contrast
