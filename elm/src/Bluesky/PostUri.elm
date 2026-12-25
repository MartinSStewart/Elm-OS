module Bluesky.PostUri exposing (PostUri, fromString, toString)

{-| A post's address in Bluesky's protocol, such as "at://did:plc:.../app.bsky.feed.post/...".
-}


type PostUri
    = PostUri String


fromString : String -> PostUri
fromString =
    PostUri


toString : PostUri -> String
toString (PostUri id) =
    id
