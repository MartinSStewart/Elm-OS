module Reddit.PostId exposing (PostId, fromString)

{-| Reddit's id of a post.
-}


type PostId
    = PostId String


fromString : String -> PostId
fromString =
    PostId
