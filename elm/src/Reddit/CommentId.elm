module Reddit.CommentId exposing (CommentId, fromString, toString)

{-| Reddit's id of a comment.
-}


type CommentId
    = CommentId String


fromString : String -> CommentId
fromString =
    CommentId


toString : CommentId -> String
toString (CommentId id) =
    id
