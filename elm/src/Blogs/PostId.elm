module Blogs.PostId exposing (PostId, fromString, toString)

{-| A post's id at Substack or Medium, "" when its feed says none.
-}


type PostId
    = PostId String


fromString : String -> PostId
fromString =
    PostId


toString : PostId -> String
toString (PostId id) =
    id
