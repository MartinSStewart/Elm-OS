module Reddit.Api exposing
    ( Comment
    , CommentRow(..)
    , Listing(..)
    , ListingPage
    , Picture
    , Post
    , Screen(..)
    , Sort(..)
    , Thread
    , aboutUrl
    , allowAdultsBody
    , allowAdultsUrl
    , closedReason
    , cookieFromText
    , decodeAbout
    , decodeModhash
    , decodeName
    , decodeThread
    , fullname
    , linkedScreen
    , meUrl
    , readListingPage
    , refusal
    , screenFromTyped
    , screenUrl
    )

{-| Reddit's own JSON (the addresses its website has, with ".json"), which it only answers
for someone logged in: their `reddit_session` cookie goes with each request.

Since November 2026 it refuses (403) a login cookie the sorted listings as JSON ("hot.json"
and the like), and since December posts by name too ("api/info.json"). So a listing is read
from old.reddit.com's page (`readListingPage`).

See <https://www.reddit.com/dev/api>

-}

import HtmlParser
import Json.Decode
import Reddit.CommentId
import Reddit.Messages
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
      -- The chats, one of them, the old private messages' conversations, and one of those.
    | ChatsScreen
    | ChatScreen Reddit.Messages.RoomId
    | OldMessagesScreen
    | OldMessageScreen Reddit.Messages.MessageId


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


{-| What a listing's page says: the posts it holds, and the one the next page comes after
(Nothing on the last page).
-}
type alias ListingPage =
    { posts : List Post, next : Maybe Reddit.PostId.PostId }


host : String
host =
    "https://old.reddit.com"


{-| Who is logged in.
-}
meUrl : String
meUrl =
    host ++ "/api/me.json?raw_json=1"


{-| What Reddit says of a subreddit, asked when its listing doesn't come. This answers to a
name in any capitals, unlike the listing, which sends on to the name in Reddit's own (and the
login isn't sent along with that).
-}
aboutUrl : String -> String
aboutUrl name =
    host ++ "/r/" ++ name ++ "/about.json?raw_json=1"


{-| Reddit's page that asks whether someone is over 18, for this subreddit. It sends the answer
to its own address, and Reddit then keeps it as a setting of their account.
-}
allowAdultsUrl : String -> String
allowAdultsUrl name =
    host ++ "/over18?dest=https%3A%2F%2Fold.reddit.com%2Fr%2F" ++ name ++ "%2F"


allowAdultsBody : String -> String
allowAdultsBody modhash =
    "uh=" ++ modhash ++ "&over18=yes"


pageSize : Int
pageSize =
    25


{-| What to tell the person about an answer of 401 or 403, given its body. Reddit's network
filter turns requests away with a page of its own, both when it dislikes how the request was
made and when the login has run out; Reddit itself gives a reason.
-}
refusal : Int -> String -> String
refusal status body =
    if String.contains "network policy" body || String.contains "network security" body then
        "Reddit's network filter blocked this (" ++ String.fromInt status ++ "). The login may have run out."

    else
        case Json.Decode.decodeString (Json.Decode.field "error" Json.Decode.string) body of
            Ok reason ->
                "Reddit refused ("
                    ++ String.fromInt status
                    ++ ", "
                    ++ reason
                    ++ "): the login may have run out, or you can't see this."

            Err _ ->
                "Reddit refused (" ++ String.fromInt status ++ "): the login may have run out, or you can't see this."


{-| The address of what a screen of posts is read from first: a listing's page, or a
thread's JSON. `after` is the name of the last post of the page before, for the next one.
Nothing for the screens of messages (see Reddit.Messages).
-}
screenUrl : Screen -> Maybe String -> Maybe String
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
            (host
                ++ prefix
                ++ "/"
                ++ sortName
                ++ "/?limit="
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
            )
                |> Just

        ThreadScreen path ->
            let
                -- Without the "/r/name" in front, which Reddit doesn't need.
                short : String
                short =
                    case String.split "/comments/" path of
                        _ :: rest :: _ ->
                            "/comments/" ++ rest

                        _ ->
                            path
            in
            Just (host ++ short ++ ".json?raw_json=1&limit=200&depth=8")

        ChatsScreen ->
            Nothing

        ChatScreen _ ->
            Nothing

        OldMessagesScreen ->
            Nothing

        OldMessageScreen _ ->
            Nothing


{-| What Reddit calls a post: "t3\_" and its id.
-}
fullname : Reddit.PostId.PostId -> String
fullname id =
    "t3_" ++ Reddit.PostId.toString id


{-| The posts on one of old.reddit.com's listing pages, in its order and without the
adverts. Nothing if it isn't a listing's page, as the login page (where a login that has
run out is sent) isn't.
-}
readListingPage : String -> Maybe ListingPage
readListingPage html =
    case String.split "id=\"siteTable\"" html of
        _ :: table :: _ ->
            Just
                { posts = HtmlParser.parse ("<div " ++ table) |> elements "div" |> List.filterMap listedPost
                , next = nextPage table
                }

        _ ->
            Nothing


{-| What an element of a page says of itself, and what is in it.
-}
type alias PageElement =
    { attributes : List ( String, String ), children : List HtmlParser.Node }


{-| The elements with this tag, at any depth.
-}
elements : String -> List HtmlParser.Node -> List PageElement
elements tag nodes =
    let
        withTag : HtmlParser.Node -> Maybe ( HtmlParser.Attributes, List HtmlParser.Node )
        withTag node =
            case node of
                HtmlParser.Element name attributes children ->
                    if name == tag then
                        Just ( attributes, children )

                    else
                        Nothing

                HtmlParser.Text _ ->
                    Nothing

                HtmlParser.Comment _ ->
                    Nothing
    in
    HtmlParser.findAll (\node -> withTag node /= Nothing) nodes
        |> List.filterMap withTag
        |> List.map
            (\( attributes, children ) -> { attributes = HtmlParser.attributeList attributes, children = children })


attribute : String -> PageElement -> Maybe String
attribute name element =
    List.filter (\( key, _ ) -> key == name) element.attributes
        |> List.head
        |> Maybe.map Tuple.second


hasClass : String -> PageElement -> Bool
hasClass name element =
    attribute "class" element
        |> Maybe.withDefault ""
        |> String.words
        |> List.member name


{-| The post that an element of the listing is. The page writes most about it in the
element's "data-" attributes; what is missing there is left empty, so that a post is still
shown if Reddit changes some of it.
-}
listedPost : PageElement -> Maybe Post
listedPost element =
    let
        data : String -> String
        data name =
            attribute ("data-" ++ name) element |> Maybe.withDefault ""

        number : String -> Int
        number name =
            String.toInt (data name) |> Maybe.withDefault 0

        fullnameHere : String
        fullnameHere =
            data "fullname"
    in
    if String.startsWith "t3_" fullnameHere && data "promoted" /= "true" then
        Maybe.map2
            (\id title ->
                { id = id
                , title = HtmlParser.textContent title.children |> String.trim
                , subreddit = data "subreddit"
                , author =
                    case data "author" of
                        "" ->
                            "[deleted]"

                        author ->
                            author
                , score = number "score"
                , comments = number "comments-count"
                , created = number "timestamp" // 1000
                , permalink =
                    case data "permalink" of
                        "" ->
                            "/comments/" ++ Reddit.PostId.toString id ++ "/"

                        permalink ->
                            permalink
                , url =
                    -- A text post's is its own path.
                    if String.startsWith "http" (data "url") then
                        Just (data "url")

                    else
                        Nothing
                , domain = data "domain"
                , flair =
                    elements "span" element.children
                        |> List.filter (hasClass "linkflairlabel")
                        |> List.head
                        |> Maybe.map (\label -> HtmlParser.textContent label.children |> String.trim)
                        |> Maybe.withDefault ""
                , pinned = hasClass "stickied" element
                , hidden =
                    if data "nsfw" == "true" then
                        Just "NSFW"

                    else if data "spoiler" == "true" then
                        Just "spoiler"

                    else
                        Nothing
                , video = data "domain" == "v.redd.it"
                , pictures = listedPictures element

                -- Only shown with the comments, which come with it.
                , body = []
                }
            )
            (idAtStart (String.dropLeft 3 fullnameHere))
            (elements "a" element.children |> List.filter (hasClass "title") |> List.head)

    else
        Nothing


{-| A listed post's pictures: those the page would show when the post is unfolded, which it
has as HTML inside an attribute, or else the small one beside the title.
-}
listedPictures : PageElement -> List Picture
listedPictures element =
    let
        unfolded : List Picture
        unfolded =
            elements "div" element.children
                |> List.filterMap (attribute "data-cachedhtml")
                |> List.concatMap (\html -> HtmlParser.parse html |> elements "img")
                |> List.filter (hasClass "preview")
                |> List.filterMap pagePicture
                |> oneSizeEach
    in
    if List.isEmpty unfolded then
        elements "a" element.children
            |> List.filter (hasClass "thumbnail")
            |> List.concatMap (\link -> elements "img" link.children)
            |> List.filterMap pagePicture

    else
        unfolded


{-| A gallery has each of its pictures twice, small and large: one of the two, by what the
addresses have before the "?".
-}
oneSizeEach : List Picture -> List Picture
oneSizeEach pictures =
    let
        file : Picture -> String
        file picture =
            String.split "?" picture.url |> List.head |> Maybe.withDefault picture.url
    in
    List.foldl
        (\picture files ->
            if List.member (file picture) files then
                files

            else
                file picture :: files
        )
        []
        pictures
        |> List.reverse
        |> List.filterMap (\name -> List.filter (\picture -> file picture == name) pictures |> bestSize)


pagePicture : PageElement -> Maybe Picture
pagePicture element =
    Maybe.map3 Picture
        (attribute "src" element
            |> Maybe.andThen
                (\url ->
                    if String.startsWith "//" url then
                        Just ("https:" ++ url)

                    else if String.startsWith "https://" url then
                        Just url

                    else
                        Nothing
                )
        )
        (attribute "width" element |> Maybe.andThen String.toInt)
        (attribute "height" element |> Maybe.andThen String.toInt)


{-| The post in the address of the "next" button.
-}
nextPage : String -> Maybe Reddit.PostId.PostId
nextPage table =
    case String.split "class=\"next-button\"" table of
        _ :: button :: _ ->
            case String.split "after=t3_" (String.split "</a>" button |> List.head |> Maybe.withDefault "") of
                _ :: rest :: _ ->
                    idAtStart rest

                _ ->
                    Nothing

        _ ->
            Nothing


{-| The id that ends at the next quote or "&".
-}
idAtStart : String -> Maybe Reddit.PostId.PostId
idAtStart text =
    let
        id : String
        id =
            String.split "\"" text
                |> List.head
                |> Maybe.withDefault ""
                |> String.split "&"
                |> List.head
                |> Maybe.withDefault ""
    in
    if id /= "" && String.all Char.isAlphaNum id then
        Just (Reddit.PostId.fromString id)

    else
        Nothing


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
    String.length name
        >= 2
        && String.length name
        <= 21
        && String.all (\char -> Char.isAlphaNum char || char == '_') name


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


{-| What a form sent to Reddit has with it, to show that it comes from the one logged in.
-}
decodeModhash : Json.Decode.Decoder String
decodeModhash =
    Json.Decode.at [ "data", "modhash" ] Json.Decode.string


{-| A subreddit's name in Reddit's own capitals, and whether it is for adults only.
-}
decodeAbout : Json.Decode.Decoder { name : String, forAdults : Bool }
decodeAbout =
    Json.Decode.field "data"
        (Json.Decode.map2 (\name forAdults -> { name = name, forAdults = forAdults })
            (Json.Decode.field "display_name" Json.Decode.string)
            (Json.Decode.field "over18" Json.Decode.bool)
        )


{-| Why Reddit doesn't show a subreddit, if its answer about that subreddit says so.
-}
closedReason : String -> String -> Maybe String
closedReason name body =
    case Json.Decode.decodeString (Json.Decode.field "reason" Json.Decode.string) body of
        Ok "private" ->
            Just ("r/" ++ name ++ " is private.")

        Ok "banned" ->
            Just ("Reddit has banned r/" ++ name ++ ".")

        Ok "gold_only" ->
            Just ("r/" ++ name ++ " is only for Reddit Premium members.")

        Ok "quarantined" ->
            Just
                ("r/"
                    ++ name
                    ++ " is quarantined: Reddit wants you to agree to see it first. Open it once in a browser where you are logged in, then refresh here."
                )

        Ok reason ->
            Just ("Reddit doesn't show r/" ++ name ++ " (" ++ reason ++ ").")

        Err _ ->
            Nothing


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
                                [ MoreReplies
                                    { count = count
                                    , parent = Reddit.CommentId.fromString (String.dropLeft 3 parent)
                                    , depth = depth
                                    }
                                ]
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
