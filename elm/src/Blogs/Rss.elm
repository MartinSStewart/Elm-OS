module Blogs.Rss exposing (parse)

{-| An RSS feed, which is how Medium (and most blogs that aren't on Substack) list their
newest posts, text and all.
-}

import Blogs.Address
import Blogs.PostId
import Blogs.Types
import HtmlParser


{-| The feed's title and posts, or nothing if this isn't a feed.
-}
parse : String -> Maybe { title : String, posts : List Blogs.Types.Post }
parse xml =
    if String.contains "<rss" xml then
        case String.split "<item>" xml of
            channel :: items ->
                Just
                    { title = value "title" channel
                    , posts = List.map post items
                    }

            [] ->
                Nothing

    else
        Nothing


post : String -> Blogs.Types.Post
post item =
    let
        full : String
        full =
            value "content:encoded" item

        description : String
        description =
            value "description" item

        url : String
        url =
            value "link" item |> String.split "?source=" |> List.head |> Maybe.withDefault ""

        guid : String
        guid =
            value "guid" item

        -- Medium gives a member-only story just a teaser, in the description.
        isTeaser : Bool
        isTeaser =
            String.isEmpty full && String.contains "medium-feed-item" description
    in
    { id =
        Blogs.PostId.fromString
            (if String.startsWith "https://medium.com/p/" guid then
                String.dropLeft 21 guid

             else
                Blogs.Address.mediumId url |> Maybe.withDefault ""
            )
    , slug = ""
    , url = url
    , title = value "title" item
    , subtitle = ""
    , author = value "dc:creator" item
    , date = value "pubDate" item |> String.words |> List.drop 1 |> List.take 3 |> String.join " "
    , isPaid = isTeaser
    , likes = Nothing
    , comments = Nothing
    , html =
        if String.isEmpty full then
            description

        else
            full
    }


{-| What is in the first element with this name: a CDATA section as it is, or else text
with its entities.
-}
value : String -> String -> String
value name xml =
    case String.split ("<" ++ name) xml of
        _ :: after :: _ ->
            let
                -- After the rest of the opening tag (its attributes and `>`).
                inside : String
                inside =
                    String.split ("</" ++ name ++ ">") after
                        |> List.head
                        |> Maybe.withDefault ""

                text : String
                text =
                    case String.indexes ">" inside of
                        end :: _ ->
                            String.dropLeft (end + 1) inside |> String.trim

                        [] ->
                            ""
            in
            if String.startsWith "<![CDATA[" text then
                String.dropLeft 9 text |> String.split "]]>" |> List.head |> Maybe.withDefault ""

            else
                HtmlParser.textContent (HtmlParser.parse text)

        _ ->
            ""
