module WebViewer.Types exposing (Block(..), Kind(..), Span, Style(..), UiId(..))

{-| The website viewer's ids, and the data its `Ui.lazy` views take: here rather than in
WebViewer.elm because UiId.elm imports them and can't import a module that imports it.
-}


{-| A piece of a page's text view: a run of lines, or a picture (by its place in the
page's `images`). `spaceBefore` is whether there is a gap between it and what is above it.
-}
type Block
    = TextBlock { kind : Kind, spaceBefore : Bool, spans : List Span }
    | ImageBlock Int


type Kind
    = Paragraph
      -- An <h1>, or a smaller heading.
    | BigHeading
    | Heading
      -- A <pre>, or a page that isn't HTML: a fixed-width font, and spaces and line
      -- breaks as they are.
    | Preformatted


{-| A run of text in one style. `link` is the whole address of the page it links to.
-}
type alias Span =
    { text : String, style : Style, link : Maybe String }


type Style
    = Plain
    | Bold
    | Italic
    | BoldItalic
    | Code


type UiId
    = AppFrame
    | UrlInput
    | GoButton
    | BackButton
    | ForwardButton
    | ReloadButton
    | ArticleModeButton
    | TextModeButton
    | HtmlModeButton
      -- A sound file's player.
    | PlayButton
    | SeekBar
      -- By the number of the page shown, so that each keeps where it is scrolled to.
    | TextViewport Int
    | HtmlViewport Int
      -- A link in the page: which one is found from where the mouse is (Ui.linkAt).
    | PageLink
