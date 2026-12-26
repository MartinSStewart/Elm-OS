module Editor.Types exposing (UiId(..))

{-| The text editor's ids: here rather than in Editor.elm, as UiId.elm imports them and
can't import a module that imports it.
-}


type UiId
    = Input
    | AppFrame
      -- Shows the text as it looks without the markup, or goes back to writing it.
    | PreviewButton
      -- What the preview scrolls in, and its text, whose links can be clicked.
    | Preview
    | PreviewText
