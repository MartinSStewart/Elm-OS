module Evergreen.V63.Bluesky.PostUri exposing (..)

{-| A post's address in Bluesky's protocol, such as "at://did:plc:.../app.bsky.feed.post/...".
-}


type PostUri
    = PostUri String
