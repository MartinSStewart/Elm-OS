module Evergreen.V64.Blogs.Types exposing (..)

{-| The Blogs app's data that its `Ui.lazy` views take, and its ids need: here rather than
in Blogs.elm, as UiId.elm can't import a module that imports it.
-}

import Evergreen.V63.Blogs.PostId
import Evergreen.V64.WebViewer.Types


{-| Where a blog's posts come from: Substack's own API on the blog's host (which may be a
domain of its own), or an RSS feed at an address (Medium, and most other blogs).
-}
type Source
    = Substack String
    | Feed String


type Site
    = SubstackSite
    | MediumSite


{-| A blog a search found, and what it says about itself.
-}
type alias Found =
    { title : String, source : Source, about : String }


{-| A post as a blog's list has it. `id` is Substack's number or Medium's hex id, and empty
for other feeds. `html` is the post's text, which feeds give with the list and Substack
doesn't. `isPaid` is whether only part of it is there without paying.
-}
type alias Post =
    { id : Evergreen.V63.Blogs.PostId.PostId
    , slug : String
    , url : String
    , title : String
    , subtitle : String
    , author : String
    , date : String
    , isPaid : Bool
    , likes : Maybe Int
    , comments : Maybe Int
    , html : String
    }


{-| A comment and its replies. `index` is its place in the order shown (from 0), which
tells the buttons apart; `descendants` counts the replies at every depth under it.
-}
type Comment
    = Comment
        { index : Int
        , author : String
        , date : String
        , likes : Int
        , content : List Evergreen.V64.WebViewer.Types.Span
        , children : List Comment
        , descendants : Int
        , isExpanded : Bool
        , -- Not for replies so deep that indenting them would leave no room for their text.
          indentsReplies : Bool
        }


type UiId
    = AppFrame
    | AddressInput
    | GoButton
    | BlogsButton
    | PostsButton
    | RefreshButton
    | MorePostsButton
    | SavedBlogButton Int
    | RemoveBlogButton Int
    | SavedFavoriteButton Int
    | FavoriteButton Int
    | UnfavoriteButton Int
      -- On a blog's and a post's page: makes it a favorite, or not one.
    | ShownFavoriteButton
    | FoundButton Site Int
    | FoundFavoriteButton Site Int
    | SearchButton
    | PostButton Int
    | CommentToggle Int
      -- A link in a post or a comment: which one is found from where the mouse is (Ui.linkAt).
    | Link
      -- By the number of the blog or post shown, so that each keeps where it is scrolled to.
    | BlogsViewport
    | SearchViewport Int
    | PostsViewport Int
    | PostViewport Int
