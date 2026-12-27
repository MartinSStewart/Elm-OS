module Editor.Types exposing (FileName(..), Formatting(..), TextFile, UiId(..))

{-| The text editor's ids and the files it keeps: here rather than in Editor.elm, as UiId.elm
and FilePicker.elm import them and can't import a module that imports them.
-}


{-| What a saved text is called.
-}
type FileName
    = FileName String


{-| A text kept with Save.
-}
type alias TextFile =
    { name : FileName, text : String }


{-| Whether the text shows as it is typed, or with its formatting (headings, bold and so on).
-}
type Formatting
    = Plain
    | Rich


type UiId
    = Input
      -- What is around the text, up to the window's edge: a click there types into the text.
    | AroundText
      -- Writes plain text, or shows its formatting.
    | FormattingButton Formatting
      -- Shows the text as it looks without the markup, or goes back to writing it.
    | PreviewButton
      -- What the preview scrolls in, and its text, whose links can be clicked.
    | Preview
    | PreviewText
      -- The name to save under.
    | NameInput
    | SaveButton
      -- Shows the saved files in the text's place, to load one, or goes back to the text.
    | LoadButton
    | NewButton
    | FilesViewport
    | FileButton FileName
    | DeleteButton FileName
      -- The answers to the question above the text: save what was typed, or lose it, or replace
      -- the file that has the name, or neither.
    | SaveChangesButton
    | DiscardButton
    | ReplaceButton
    | CancelButton
