module Bluesky.Url exposing (Url(..), toHttpUrl)

{-| Everything the Bluesky app asks servers for (see HttpUrl).
-}

import Bluesky.Api
import Bluesky.PostUri
import HttpUrl exposing (HttpUrl)


type Url
    = -- A screen's posts, after this cursor if it is for more of them.
      Posts Bluesky.Api.Screen (Maybe String)
    | -- A person's profile, by handle or DID.
      Profile String
    | -- By the address in Bluesky's answer.
      Picture String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    HttpUrl.on
        [ "*.bsky.app" ]
        (case url of
            Posts screen cursor ->
                postsAddress screen cursor

            Profile actor ->
                api ++ "app.bsky.actor.getProfile?actor=" ++ escape actor

            Picture address ->
                address
        )


api : String
api =
    "https://public.api.bsky.app/xrpc/"


popularFeed : String
popularFeed =
    "at://did:plc:z72i7hdynmk6r22z27h6tvur/app.bsky.feed.generator/whats-hot"


pageSize : String
pageSize =
    "30"


postsAddress : Bluesky.Api.Screen -> Maybe String -> String
postsAddress screen cursor =
    let
        after : String
        after =
            case cursor of
                Just text ->
                    "&cursor=" ++ escape text

                Nothing ->
                    ""
    in
    case screen of
        Bluesky.Api.PopularScreen ->
            api ++ "app.bsky.feed.getFeed?feed=" ++ escape popularFeed ++ "&limit=" ++ pageSize ++ after

        Bluesky.Api.ProfileScreen actor ->
            api ++ "app.bsky.feed.getAuthorFeed?actor=" ++ escape actor ++ "&filter=posts_and_author_threads&limit=" ++ pageSize ++ after

        Bluesky.Api.ThreadScreen uri ->
            api ++ "app.bsky.feed.getPostThread?uri=" ++ escape (Bluesky.PostUri.toString uri) ++ "&depth=6&parentHeight=20"


{-| Percent-encodes the characters that would end a query parameter or change it.
-}
escape : String -> String
escape text =
    text
        |> String.replace "%" "%25"
        |> String.replace "&" "%26"
        |> String.replace "#" "%23"
        |> String.replace "+" "%2B"
        |> String.replace "=" "%3D"
        |> String.replace " " "%20"
        |> String.replace "?" "%3F"
