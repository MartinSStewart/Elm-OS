module Evergreen.V70.Reddit.Types exposing (..)

{-| The ids of the Reddit app's elements: here rather than in Reddit.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = CookieInput
    | LoginButton
    | LogoutButton
    | SubredditInput
    | GoButton
    | BackButton
    | HomeButton
    | PopularButton
    | RefreshButton
    | HotButton
    | NewButton
    | TopButton
    | MoreButton
      -- Saying to be over 18, where Reddit asks it.
    | AllowAdultsButton
      -- The messages: opening them, which kind, a conversation by its place in the list,
      -- and a chat's older messages.
    | MessagesButton
    | ChatsButton
    | OldMessagesButton
    | ConversationButton Int
    | OlderButton
      -- By the number of the screen shown, so that each keeps where it is scrolled to.
    | PostsViewport Int
      -- A post's title and comment count, by its place in the list (0 in a post's own
      -- screen), its subreddit, and showing its hidden pictures.
    | TitleButton Int
    | CommentsButton Int
    | SubredditButton Int
    | RevealButton Int
      -- A comment's name line (folds it) and the replies under it that aren't loaded, by
      -- the comment's place in the list.
    | CommentButton Int
    | RepliesButton Int
      -- A link in a text: which one is found from where the mouse is (Ui.linkAt).
    | PostLink
