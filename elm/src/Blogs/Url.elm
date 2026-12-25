module Blogs.Url exposing (Url(..), toHttpUrl)

{-| Everything the Blogs app asks servers for (see HttpUrl). A blog can be on any server, and so can the
pictures in its posts.
-}

import Blogs.PostId
import HttpUrl exposing (HttpUrl)


type Url
    = -- The posts of the blog on this Substack server, from this cursor on.
      SubstackPosts String (Maybe String)
    | SubstackPost { host : String, slug : String }
    | SubstackComments String Blogs.PostId.PostId
    | -- Substack's search of publications answers nothing without a signed in reader, so the
      -- people are searched, and each one's publication is listed.
      SubstackSearch String
    | -- What Medium's own site uses, for its comments and its search. The question is in the body.
      MediumApi
    | -- An RSS feed, by its address.
      Feed String
    | -- A picture in a post, by its address.
      Picture String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    case url of
        SubstackPosts host cursor ->
            HttpUrl.anywhere
                ("https://"
                    ++ host
                    ++ "/api/v1/archive?sort=new&limit=20"
                    ++ (case cursor of
                            Just text ->
                                "&cursor=" ++ encodeCursor text

                            Nothing ->
                                ""
                       )
                )

        SubstackPost { host, slug } ->
            HttpUrl.anywhere ("https://" ++ host ++ "/api/v1/posts/" ++ slug)

        SubstackComments host postId ->
            HttpUrl.anywhere
                ("https://" ++ host ++ "/api/v1/post/" ++ Blogs.PostId.toString postId ++ "/comments?all_comments=true&sort=best_first")

        SubstackSearch query ->
            HttpUrl.on
                [ "substack.com" ]
                ("https://substack.com/api/v1/profile/search?page=0&query=" ++ HttpUrl.encode query)

        MediumApi ->
            HttpUrl.on [ "medium.com" ] "https://medium.com/_/graphql"

        Feed address ->
            HttpUrl.anywhere address

        Picture address ->
            HttpUrl.anywhere address


{-| A cursor is base64: the characters of it that mean something else in an address.
-}
encodeCursor : String -> String
encodeCursor cursor =
    cursor
        |> String.replace "+" "%2B"
        |> String.replace "/" "%2F"
        |> String.replace "=" "%3D"
