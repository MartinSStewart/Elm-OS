module Reddit.PostId exposing (PostId, fromString, toString)

{-| Reddit's id of a post.
-}


type PostId
    = PostId String


fromString : String -> PostId
fromString =
    PostId


toString : PostId -> String
toString (PostId id) =
    id
