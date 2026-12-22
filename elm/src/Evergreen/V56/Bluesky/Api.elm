module Evergreen.V56.Bluesky.Api exposing (..)

{-| Bluesky's public API, which needs no account: the addresses asked for, and the
decoding of the answers into what the app shows.
-}

import Date
import Json.Decode


{-| What the app shows a list of posts for.
-}
type Screen
    = PopularScreen
      -- A handle or a DID.
    | ProfileScreen String
      -- A post's `at://` address.
    | ThreadScreen String


type alias Author =
    { did : String
    , handle : String
    , name : String
    , avatar : Maybe String

    -- They ask for their posts only to be shown to people who are signed in.
    , signedInOnly : Bool

    -- The whole account is labelled as adult or graphic.
    , sensitive : Bool
    }


{-| `width` and `height` give the picture's shape, if the server says.
-}
type alias Picture =
    { url : String, alt : String, size : Maybe ( Int, Int ) }


{-| A run of a post's text, with the address it links to.
-}
type alias Span =
    { text : String, link : Maybe String }


{-| The preview of a web page a post links to.
-}
type alias Card =
    { url : String, title : String, description : String, thumb : Maybe String }


type Quote
    = Quoted { uri : String, author : Author, text : List Span, date : Maybe Int, hasMore : Bool }
      -- Deleted, blocked, or a list or a feed rather than a post.
    | QuoteUnavailable


type alias Post =
    { uri : String
    , author : Author
    , text : List Span
    , date : Maybe Int
    , pictures : List Picture
    , card : Maybe Card
    , quote : Maybe Quote
    , hasVideo : Bool
    , replies : Int
    , reposts : Int
    , likes : Int

    -- Labelled as adult or graphic, so its pictures aren't shown.
    , sensitive : Bool
    }


{-| A post in a list. `depth` is how far a reply is indented in a thread, and `focused`
marks the post a thread is about.
-}
type alias Entry =
    { post : Post
    , repostedBy : Maybe String
    , replyingTo : Maybe String
    , depth : Int
    , focused : Bool
    }


type alias Profile =
    { author : Author
    , description : String
    , followers : Int
    , follows : Int
    , posts : Int
    }



-- ADDRESSES
-- TEXT
-- DECODING
