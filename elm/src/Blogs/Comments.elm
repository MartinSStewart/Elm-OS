module Blogs.Comments exposing (Raw(..), toggle, tree)

{-| The comments under a post, as a tree with buttons that show or hide replies.
-}

import Blogs.Types
import WebViewer.Page


{-| A comment as a server has it: its text is plain.
-}
type Raw
    = Raw { author : String, date : String, likes : Int, body : String, children : List Raw }


{-| A comment's replies are hidden at first if it has more than this many, unless it is at
the top.
-}
maxExpandedChildren : Int
maxExpandedChildren =
    8


{-| Replies are indented under the comments this many deep, and no further.
-}
maxIndent : Int
maxIndent =
    5


{-| Numbers the comments in the order they are shown, and finds the links in them.
-}
tree : List Raw -> List Blogs.Types.Comment
tree comments =
    number 0 0 comments |> Tuple.first


number : Int -> Int -> List Raw -> ( List Blogs.Types.Comment, Int )
number depth index comments =
    case comments of
        [] ->
            ( [], index )

        (Raw raw) :: rest ->
            let
                ( children, afterChildren ) =
                    number (depth + 1) (index + 1) raw.children

                ( siblings, afterSiblings ) =
                    number depth afterChildren rest
            in
            ( Blogs.Types.Comment
                { index = index
                , author = raw.author
                , date = raw.date
                , likes = raw.likes
                , content = WebViewer.Page.linkedSpans (String.trim raw.body)
                , children = children
                , descendants = afterChildren - index - 1
                , isExpanded = depth == 0 || List.length children <= maxExpandedChildren
                , indentsReplies = depth < maxIndent
                }
                :: siblings
            , afterSiblings
            )


{-| Shows or hides the replies of the comment with this index. Indexes go up through the
tree in order, so only one branch is gone down.
-}
toggle : Int -> Blogs.Types.Comment -> Blogs.Types.Comment
toggle index (Blogs.Types.Comment comment) =
    if comment.index == index then
        Blogs.Types.Comment { comment | isExpanded = not comment.isExpanded }

    else if index > comment.index && index <= comment.index + comment.descendants then
        Blogs.Types.Comment { comment | children = List.map (toggle index) comment.children }

    else
        Blogs.Types.Comment comment
