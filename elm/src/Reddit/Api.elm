module Reddit.Api exposing
    ( Comment
    , CommentRow(..)
    , Listing(..)
    , Picture
    , Post
    , Screen(..)
    , Sort(..)
    , Thread
    , cookieFromText
    , decodeListing
    , decodeName
    , decodeThread
    , linkedScreen
    , meUrl
    , screenFromTyped
    , screenUrl
    )

{-| Reddit's own JSON (the addresses its website has, with ".json"), which it only answers
for someone logged in: their `reddit_session` cookie goes with each request.

See <https://www.reddit.com/dev/api>

-}

import Json.Decode
import Reddit.CommentId
import Reddit.PostId
import WebViewer.Page
import WebViewer.Types


type Sort
    = Hot
    | New
    | Top


type Listing
    = Home
    | Popular
    | Subreddit String


type Screen
    = ListingScreen Listing Sort
      -- A post and its comments, by its path ("/r/elm/comments/abc/title/"). A path that
      -- goes on to a comment's id shows that comment and the replies to it.
    | ThreadScreen String


type alias Post =
    { id : Reddit.PostId.PostId
    , title : String
    , subreddit : String
    , author : String
    , score : Int
    , comments : Int
    , created : Int
    , permalink : String

    -- Where a link post goes; Nothing for a text post.
    , url : Maybe String
    , domain : String
    , flair : String
    , pinned : Bool

    -- Marked adult or spoiler: its pictures are only shown when asked for.
    , hidden : Maybe String
    , video : Bool
    , pictures : List Picture
    , body : List WebViewer.Types.Block
    }


type alias Picture =
    { url : String, width : Int, height : Int }


type alias Comment =
    { id : Reddit.CommentId.CommentId
    , author : String
    , score : Maybe Int
    , created : Int
    , depth : Int
    , pinned : Bool
    , body : List WebViewer.Types.Block
    }


type CommentRow
    = CommentRow Comment
      -- Replies Reddit left out: how many (0 when it doesn't say), and the comment they
      -- are under (its id), at the depth they would be.
    | MoreReplies { count : Int, parent : Reddit.CommentId.CommentId, depth : Int }


type alias Thread =
    { post : Post, comments : List CommentRow }


host : String
host =
    "https://old.reddit.com"


{-| Who is logged in.
-}
meUrl : String
meUrl =
    host ++ "/api/me.json?raw_json=1"


pageSize : Int
pageSize =
    25


{-| The address of a screen's JSON; `after` is the last listing's, for the next page.
-}
screenUrl : Screen -> Maybe String -> String
screenUrl screen after =
    case screen of
        ListingScreen listing sort ->
            let
                sortName : String
                sortName =
                    case sort of
                        Hot ->
                            "hot"

                        New ->
                            "new"

                        Top ->
                            "top"

                prefix : String
                prefix =
                    case listing of
                        Home ->
                            ""

                        Popular ->
                            "/r/popular"

                        Subreddit name ->
                            "/r/" ++ name
            in
            host
                ++ prefix
                ++ "/"
                ++ sortName
                ++ ".json?raw_json=1&limit="
                ++ String.fromInt pageSize
                ++ (case sort of
                        Top ->
                            "&t=week"

                        Hot ->
                            ""

                        New ->
                            ""
                   )
                ++ (case after of
                        Just name ->
                            "&after=" ++ name

                        Nothing ->
                            ""
                   )

        ThreadScreen path ->
            host ++ path ++ ".json?raw_json=1&limit=200&depth=8"


{-| The `reddit_session` cookie in what was typed or read from a file: its value alone,
"reddit\_session=value", or a whole Cookie header.
-}
cookieFromText : String -> Maybe String
cookieFromText text =
    let
        trimmed : String
        trimmed =
            String.trim text

        value : String
        value =
            case String.indexes "reddit_session=" trimmed of
                index :: _ ->
                    String.dropLeft (index + 15) trimmed
                        |> String.split ";"
                        |> List.head
                        |> Maybe.withDefault ""
                        |> String.trim

                [] ->
                    trimmed
    in
    if String.length value >= 20 && String.all isCookieChar value then
        Just value

    else
        Nothing


isCookieChar : Char -> Bool
isCookieChar char =
    let
        code : Int
        code =
            Char.toCode char
    in
    code > 0x20 && code < 0x7F && char /= ';' && char /= '"' && char /= '=' && char /= ','


isName : String -> Bool
isName name =
    String.length name >= 2 && String.length name <= 21 && String.all (\char -> Char.isAlphaNum char || char == '_') name


{-| The screen for what was typed in the subreddit box: "elm", "r/elm" or a reddit.com
address.
-}
screenFromTyped : String -> Maybe Screen
screenFromTyped typed =
    let
        trimmed : String
        trimmed =
            String.trim typed
    in
    case linkedScreen trimmed of
        Just screen ->
            Just screen

        Nothing ->
            let
                name : String
                name =
                    if String.startsWith "r/" trimmed then
                        String.dropLeft 2 trimmed

                    else if String.startsWith "/r/" trimmed then
                        String.dropLeft 3 trimmed

                    else
                        trimmed
            in
            if isName name then
                Just (ListingScreen (Subreddit name) Hot)

            else
                Nothing


{-| The screen a link to reddit.com is shown in here; Nothing for any other link.
-}
linkedScreen : String -> Maybe Screen
linkedScreen url =
    let
        withoutScheme : String
        withoutScheme =
            if String.startsWith "https://" url then
                String.dropLeft 8 url

            else if String.startsWith "http://" url then
                String.dropLeft 7 url

            else
                url

        parts : List String
        parts =
            withoutScheme
                |> String.split "?"
                |> List.head
                |> Maybe.withDefault ""
                |> String.split "#"
                |> List.head
                |> Maybe.withDefault ""
                |> String.split "/"
                |> List.filter (\part -> part /= "")
    in
    case parts of
        domain :: "r" :: name :: rest ->
            if List.member domain [ "reddit.com", "www.reddit.com", "old.reddit.com" ] && isName name then
                case rest of
                    [] ->
                        Just (ListingScreen (Subreddit name) Hot)

                    "comments" :: _ ->
                        Just (ThreadScreen ("/" ++ String.join "/" (List.drop 1 parts) ++ "/"))

                    _ ->
                        Nothing

            else
                Nothing

        _ ->
            Nothing



-- DECODING


decodeName : Json.Decode.Decoder String
decodeName =
    Json.Decode.at [ "data", "name" ] Json.Decode.string


decodeListing : Json.Decode.Decoder { posts : List Post, after : Maybe String }
decodeListing =
    Json.Decode.field "data"
        (Json.Decode.map2 (\posts after -> { posts = posts, after = after })
            (Json.Decode.field "children"
                (Json.Decode.list (Json.Decode.field "data" decodePost))
            )
            (Json.Decode.field "after" (Json.Decode.nullable Json.Decode.string))
        )


decodeThread : Json.Decode.Decoder Thread
decodeThread =
    Json.Decode.map2 Thread
        (Json.Decode.index 0 decodeListing
            |> Json.Decode.andThen
                (\listing ->
                    case listing.posts of
                        post :: _ ->
                            Json.Decode.succeed post

                        [] ->
                            Json.Decode.fail "no post"
                )
        )
        (Json.Decode.index 1 (decodeReplies 0))


{-| SkipHaltCheck: the JSON it reads has only so many comments inside each other.
-}
decodeReplies : Int -> Json.Decode.Decoder (List CommentRow)
decodeReplies depth =
    Json.Decode.at [ "data", "children" ] (Json.Decode.list (decodeReply depth))
        |> Json.Decode.map List.concat


{-| A comment followed by the replies to it, or a count of replies left out.
-}
decodeReply : Int -> Json.Decode.Decoder (List CommentRow)
decodeReply depth =
    Json.Decode.field "kind" Json.Decode.string
        |> Json.Decode.andThen
            (\kind ->
                Json.Decode.field "data"
                    (if kind == "more" then
                        Json.Decode.map2
                            (\count parent ->
                                [ MoreReplies { count = count, parent = Reddit.CommentId.fromString (String.dropLeft 3 parent), depth = depth } ]
                            )
                            (Json.Decode.field "count" Json.Decode.int)
                            (Json.Decode.field "parent_id" Json.Decode.string)

                     else
                        Json.Decode.map2 (\comment replies -> CommentRow comment :: replies)
                            (decodeComment depth)
                            -- "" when there are none.
                            (Json.Decode.oneOf
                                [ Json.Decode.field "replies" (Json.Decode.lazy (\() -> decodeReplies (depth + 1)))
                                , Json.Decode.succeed []
                                ]
                            )
                    )
            )


decodeComment : Int -> Json.Decode.Decoder Comment
decodeComment depth =
    Json.Decode.map6
        (\id author score created pinned body ->
            { id = id
            , author = author
            , score = score
            , created = created
            , depth = depth
            , pinned = pinned
            , body = body
            }
        )
        (Json.Decode.field "id" (Json.Decode.map Reddit.CommentId.fromString Json.Decode.string))
        (Json.Decode.field "author" Json.Decode.string)
        (Json.Decode.map2
            (\hidden score ->
                if hidden then
                    Nothing

                else
                    Just score
            )
            (optional False "score_hidden" Json.Decode.bool)
            (Json.Decode.field "score" Json.Decode.int)
        )
        decodeCreated
        (optional False "stickied" Json.Decode.bool)
        (decodeHtml "body_html")


decodeCreated : Json.Decode.Decoder Int
decodeCreated =
    Json.Decode.field "created_utc" (Json.Decode.map round Json.Decode.float)


{-| A field that may be missing or null.
-}
optional : a -> String -> Json.Decode.Decoder a -> Json.Decode.Decoder a
optional default name decoder =
    Json.Decode.oneOf [ Json.Decode.field name decoder, Json.Decode.succeed default ]


decodeHtml : String -> Json.Decode.Decoder (List WebViewer.Types.Block)
decodeHtml name =
    optional "" name Json.Decode.string
        |> Json.Decode.map
            (\html ->
                if String.isEmpty html then
                    []

                else
                    (WebViewer.Page.read "https://www.reddit.com/" html).blocks
                        |> List.filter isText
            )


isText : WebViewer.Types.Block -> Bool
isText block =
    case block of
        WebViewer.Types.TextBlock _ ->
            True

        WebViewer.Types.ImageBlock _ ->
            False


decodePost : Json.Decode.Decoder Post
decodePost =
    Json.Decode.map8
        (\( id, title, subreddit ) ( author, score, comments ) created permalink ( url, domain ) ( flair, pinned, hidden ) ( video, pictures ) body ->
            { id = id
            , title = title
            , subreddit = subreddit
            , author = author
            , score = score
            , comments = comments
            , created = created
            , permalink = permalink
            , url = url
            , domain = domain
            , flair = flair
            , pinned = pinned
            , hidden = hidden
            , video = video
            , pictures = pictures
            , body = body
            }
        )
        (Json.Decode.map3 (\a b c -> ( a, b, c ))
            (Json.Decode.field "id" (Json.Decode.map Reddit.PostId.fromString Json.Decode.string))
            (Json.Decode.field "title" Json.Decode.string)
            (Json.Decode.field "subreddit" Json.Decode.string)
        )
        (Json.Decode.map3 (\a b c -> ( a, b, c ))
            (Json.Decode.field "author" Json.Decode.string)
            (Json.Decode.field "score" Json.Decode.int)
            (Json.Decode.field "num_comments" Json.Decode.int)
        )
        decodeCreated
        (Json.Decode.field "permalink" Json.Decode.string)
        (Json.Decode.map3
            (\isSelf url domain ->
                ( if isSelf then
                    Nothing

                  else
                    Just url
                , domain
                )
            )
            (optional False "is_self" Json.Decode.bool)
            (optional "" "url" Json.Decode.string)
            (optional "" "domain" Json.Decode.string)
        )
        (Json.Decode.map4
            (\flair pinned adult spoiler ->
                ( flair
                , pinned
                , if adult then
                    Just "NSFW"

                  else if spoiler then
                    Just "spoiler"

                  else
                    Nothing
                )
            )
            (optional "" "link_flair_text" Json.Decode.string)
            (optional False "stickied" Json.Decode.bool)
            (optional False "over_18" Json.Decode.bool)
            (optional False "spoiler" Json.Decode.bool)
        )
        (Json.Decode.map2 Tuple.pair
            (optional False "is_video" Json.Decode.bool)
            decodePictures
        )
        (decodeHtml "selftext_html")


{-| The widest of Reddit's smaller copies of a picture that isn't wider than this is used.
-}
pictureWidth : Int
pictureWidth =
    640


bestSize : List Picture -> Maybe Picture
bestSize sizes =
    let
        sorted : List Picture
        sorted =
            List.sortBy .width sizes
    in
    case List.reverse (List.filter (\size -> size.width <= pictureWidth) sorted) of
        size :: _ ->
            Just size

        [] ->
            List.head sorted


{-| A gallery's pictures, in its order, or the preview of a post with one.
-}
decodePictures : Json.Decode.Decoder (List Picture)
decodePictures =
    Json.Decode.oneOf
        [ Json.Decode.map2
            (\ids media ->
                List.filterMap
                    (\id ->
                        List.filter (\( key, _ ) -> key == id) media
                            |> List.head
                            |> Maybe.andThen (\( _, sizes ) -> bestSize sizes)
                    )
                    ids
            )
            (Json.Decode.at [ "gallery_data", "items" ]
                (Json.Decode.list (Json.Decode.field "media_id" Json.Decode.string))
            )
            (Json.Decode.field "media_metadata"
                (Json.Decode.keyValuePairs
                    (optional []
                        "p"
                        (Json.Decode.list
                            (Json.Decode.map3 Picture
                                (Json.Decode.field "u" Json.Decode.string)
                                (Json.Decode.field "x" Json.Decode.int)
                                (Json.Decode.field "y" Json.Decode.int)
                            )
                        )
                    )
                )
            )
        , Json.Decode.at [ "preview", "images" ]
            (Json.Decode.index 0
                (Json.Decode.field "resolutions"
                    (Json.Decode.list
                        (Json.Decode.map3 Picture
                            (Json.Decode.field "url" Json.Decode.string)
                            (Json.Decode.field "width" Json.Decode.int)
                            (Json.Decode.field "height" Json.Decode.int)
                        )
                    )
                )
            )
            |> Json.Decode.map (\sizes -> bestSize sizes |> Maybe.map List.singleton |> Maybe.withDefault [])
        , Json.Decode.succeed []
        ]
