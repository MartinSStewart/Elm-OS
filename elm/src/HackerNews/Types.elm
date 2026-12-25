module HackerNews.Types exposing (Comment(..), Post, PostId(..), Span, UiId(..))

{-| The Hacker News app's data that its `Ui.lazy` views take, and its ids need: here
rather than in HackerNews.elm, as UiId.elm can't import a module that imports it.
-}


type PostId
    = PostId String


{-| A post, as the front page and the post's own page have it. `url` is the page it links
to, if that isn't on Hacker News itself, and `site` that page's site (`example.com`).
`points` and `author` are missing for a job. `age` is how old it was when it was fetched
(`3 hours ago`).
-}
type alias Post =
    { id : PostId
    , title : String
    , url : Maybe String
    , site : Maybe String
    , points : Maybe Int
    , author : Maybe String
    , age : Maybe String
    , comments : Int
    }


{-| A run of a comment's text in one style: `link` is the address of the `<a>` it is inside, `isItalic`
for text inside an `<i>`.
-}
type alias Span =
    { text : String, link : Maybe String, isItalic : Bool }


{-| A comment and its replies. `index` is its place in the page (from 0), which tells
the buttons apart; `descendants` counts the replies at every depth under it. `date` is
when it was written, as the page gives it (UTC), if it does. `grey` is how light its text
is, from 0 (black) up: Hacker News fades the text of a comment that was voted down.
-}
type Comment
    = Comment
        { index : Int
        , author : String
        , date : Maybe String
        , grey : Int
        , content : List Span
        , children : List Comment
        , descendants : Int
        , isExpanded : Bool
        }


type UiId
    = AppFrame
    | PostButton PostId
    | PostsViewport
    | CommentsViewport PostId
    | BackButton
    | RefreshButton
    | MorePostsButton
    | CommentToggle Int
      -- A link in a text (a comment, or a post's site or title): which one is found from
      -- where the mouse is (Ui.linkAt).
    | CommentLink
