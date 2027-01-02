module Bluesky.Api exposing
    ( Author
    , Card
    , Entry
    , Picture
    , Post
    , Profile
    , Quote(..)
    , Screen(..)
    , Span
    , decodeFeed
    , decodeProfile
    , decodeThread
    , facetSpans
    , feedUrl
    , linkedScreen
    , profileUrl
    , screenFromTyped
    )

{-| Bluesky's public API, which needs no account: the addresses asked for, and the
decoding of the answers into what the app shows.
-}

import Bluesky.Did
import Bluesky.PostUri
import Date
import Json.Decode


{-| What the app shows a list of posts for.
-}
type Screen
    = PopularScreen
      -- A handle or a DID.
    | ProfileScreen String
      -- A post's `at://` address.
    | ThreadScreen Bluesky.PostUri.PostUri


type alias Author =
    { did : Bluesky.Did.Did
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
    = Quoted { uri : Bluesky.PostUri.PostUri, author : Author, text : List Span, date : Maybe Int, hasMore : Bool }
      -- Deleted, blocked, or a list or a feed rather than a post.
    | QuoteUnavailable


type alias Post =
    { uri : Bluesky.PostUri.PostUri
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


host : String
host =
    "https://public.api.bsky.app/xrpc/"


popularFeed : String
popularFeed =
    "at://did:plc:z72i7hdynmk6r22z27h6tvur/app.bsky.feed.generator/whats-hot"


pageSize : String
pageSize =
    "30"


{-| The address of a screen's posts, after `cursor` if this is for more of them.
-}
feedUrl : Screen -> Maybe String -> String
feedUrl screen cursor =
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
        PopularScreen ->
            host ++ "app.bsky.feed.getFeed?feed=" ++ escape popularFeed ++ "&limit=" ++ pageSize ++ after

        ProfileScreen actor ->
            host
                ++ "app.bsky.feed.getAuthorFeed?actor="
                ++ escape actor
                ++ "&filter=posts_and_author_threads&limit="
                ++ pageSize
                ++ after

        ThreadScreen uri ->
            host
                ++ "app.bsky.feed.getPostThread?uri="
                ++ escape (Bluesky.PostUri.toString uri)
                ++ "&depth=6&parentHeight=20"


profileUrl : String -> String
profileUrl actor =
    host ++ "app.bsky.actor.getProfile?actor=" ++ escape actor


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


{-| The screen a link to bsky.app is for, if it is for a profile or a post.
-}
linkedScreen : String -> Maybe Screen
linkedScreen url =
    let
        path : String
        path =
            url
                |> String.split "?"
                |> List.head
                |> Maybe.withDefault ""
    in
    case String.split "/" path |> List.filter (\part -> not (String.isEmpty part)) of
        [ scheme, "bsky.app", "profile", actor ] ->
            if scheme == "https:" || scheme == "http:" then
                Just (ProfileScreen actor)

            else
                Nothing

        [ scheme, "bsky.app", "profile", actor, "post", key ] ->
            if scheme == "https:" || scheme == "http:" then
                Just (ThreadScreen (Bluesky.PostUri.fromString ("at://" ++ actor ++ "/app.bsky.feed.post/" ++ key)))

            else
                Nothing

        _ ->
            Nothing


{-| What to show for what was typed in the box: a handle (`@name.example`, or just `name`
for `name.bsky.social`), a DID, or a bsky.app address.
-}
screenFromTyped : String -> Maybe Screen
screenFromTyped typed =
    let
        trimmed : String
        trimmed =
            String.trim typed
    in
    if String.startsWith "https://" trimmed || String.startsWith "http://" trimmed then
        linkedScreen trimmed

    else if String.startsWith "bsky.app/" trimmed then
        linkedScreen ("https://" ++ trimmed)

    else if String.startsWith "did:" trimmed then
        Just (ProfileScreen trimmed)

    else
        let
            handle : String
            handle =
                if String.startsWith "@" trimmed then
                    String.toLower (String.dropLeft 1 trimmed)

                else
                    String.toLower trimmed
        in
        if
            String.isEmpty handle
                || not (String.all (\char -> Char.isAlphaNum char || char == '.' || char == '-') handle)
        then
            Nothing

        else if String.contains "." handle then
            Just (ProfileScreen handle)

        else
            Just (ProfileScreen (handle ++ ".bsky.social"))



-- TEXT


{-| A post's text, cut where its links are. Bluesky gives where a link is as a range of
bytes of the text as UTF-8.
-}
facetSpans : String -> List { start : Int, end : Int, url : String } -> List Span
facetSpans text facets =
    let
        sorted : List { start : Int, end : Int, url : String }
        sorted =
            List.sortBy .start facets

        linkAtByte : Int -> Maybe String
        linkAtByte byte =
            List.filter (\facet -> byte >= facet.start && byte < facet.end) sorted
                |> List.head
                |> Maybe.map .url

        step :
            Char
            -> { byte : Int, link : Maybe String, chars : List Char, spans : List Span }
            -> { byte : Int, link : Maybe String, chars : List Char, spans : List Span }
        step char state =
            let
                link : Maybe String
                link =
                    if List.isEmpty sorted then
                        Nothing

                    else
                        linkAtByte state.byte

                next : Int
                next =
                    state.byte + utf8Width char
            in
            if link == state.link then
                { byte = next, link = link, chars = char :: state.chars, spans = state.spans }

            else
                { byte = next, link = link, chars = [ char ], spans = addSpan state.chars state.link state.spans }

        final : { byte : Int, link : Maybe String, chars : List Char, spans : List Span }
        final =
            String.foldl step { byte = 0, link = Nothing, chars = [], spans = [] } text
    in
    addSpan final.chars final.link final.spans |> List.reverse


addSpan : List Char -> Maybe String -> List Span -> List Span
addSpan reversedChars link spans =
    if List.isEmpty reversedChars then
        spans

    else
        { text = String.fromList (List.reverse reversedChars), link = link } :: spans


utf8Width : Char -> Int
utf8Width char =
    let
        code : Int
        code =
            Char.toCode char
    in
    if code < 0x80 then
        1

    else if code < 0x0800 then
        2

    else if code < 0x00010000 then
        3

    else
        4



-- DECODING


{-| A field that may be missing, or be something else.
-}
optional : String -> Json.Decode.Decoder a -> Json.Decode.Decoder (Maybe a)
optional name decoder =
    Json.Decode.maybe (Json.Decode.field name decoder)


withDefault : String -> Json.Decode.Decoder a -> a -> Json.Decode.Decoder a
withDefault name decoder fallback =
    optional name decoder |> Json.Decode.map (Maybe.withDefault fallback)


andMap : Json.Decode.Decoder a -> Json.Decode.Decoder (a -> b) -> Json.Decode.Decoder b
andMap decoder function =
    Json.Decode.map2 (\f value -> f value) function decoder


labels : Json.Decode.Decoder (List String)
labels =
    withDefault "labels" (Json.Decode.list (Json.Decode.field "val" Json.Decode.string)) []


decodeAuthor : Json.Decode.Decoder Author
decodeAuthor =
    Json.Decode.map5
        (\did handle name avatar values ->
            { did = did
            , handle = handle
            , name =
                case name of
                    Just text ->
                        if String.isEmpty (String.trim text) then
                            handle

                        else
                            String.trim text

                    Nothing ->
                        handle
            , avatar = Maybe.map (\url -> jpeg (String.replace "/img/avatar/" "/img/avatar_thumbnail/" url)) avatar
            , signedInOnly = List.member "!no-unauthenticated" values
            , sensitive = isSensitive values
            }
        )
        (Json.Decode.field "did" (Json.Decode.map Bluesky.Did.fromString Json.Decode.string))
        (Json.Decode.field "handle" Json.Decode.string)
        (optional "displayName" Json.Decode.string)
        (optional "avatar" Json.Decode.string)
        labels


{-| Bluesky's picture server answers with WebP unless asked for a JPEG, which is quicker to decode.
-}
jpeg : String -> String
jpeg url =
    if String.startsWith "https://cdn.bsky.app/img/" url && not (String.contains "@" url) then
        url ++ "@jpeg"

    else
        url


{-| When a post was made, in seconds since 1970, from a time such as
"2026-12-22T08:59:01.123Z" or "2026-12-22T03:59:01-05:00".
-}
date : String -> Maybe Int
date text =
    let
        number : Int -> Int -> Maybe Int
        number from to =
            String.toInt (String.slice from to text)

        -- How far ahead of UTC the time written is, in seconds.
        offset : Int
        offset =
            case String.right 6 text |> String.toList of
                [ sign, hourTens, hourOnes, ':', minuteTens, minuteOnes ] ->
                    let
                        seconds : Int
                        seconds =
                            (Maybe.withDefault 0 (String.toInt (String.fromList [ hourTens, hourOnes ])) * 3600)
                                + (Maybe.withDefault 0 (String.toInt (String.fromList [ minuteTens, minuteOnes ])) * 60)
                    in
                    if sign == '-' then
                        -seconds

                    else
                        seconds

                _ ->
                    0
    in
    Maybe.map4
        (\day hour minute second ->
            -- 719163 is 1 January 1970 counted the way `Date.toRataDie` counts.
            (Date.toRataDie day - 719163) * 86400 + hour * 3600 + minute * 60 + second - offset
        )
        (Date.fromIsoString (String.left 10 text) |> Result.toMaybe)
        (number 11 13)
        (number 14 16)
        (number 17 19)


{-| The `text` and `createdAt` of a post's record, its links as spans.
-}
decodeRecord : Json.Decode.Decoder ( List Span, Maybe Int )
decodeRecord =
    Json.Decode.map3 (\text facets created -> ( facetSpans text (List.concat facets), date created ))
        (withDefault "text" Json.Decode.string "")
        (withDefault "facets" (Json.Decode.list decodeFacet) [])
        (withDefault "createdAt" Json.Decode.string "")


{-| A facet's links: to a web page, or to the profile of someone mentioned.
-}
decodeFacet : Json.Decode.Decoder (List { start : Int, end : Int, url : String })
decodeFacet =
    Json.Decode.map3
        (\start end urls -> List.filterMap (Maybe.map (\url -> { start = start, end = end, url = url })) urls)
        (Json.Decode.at [ "index", "byteStart" ] Json.Decode.int)
        (Json.Decode.at [ "index", "byteEnd" ] Json.Decode.int)
        (Json.Decode.field "features"
            (Json.Decode.list
                (Json.Decode.oneOf
                    [ Json.Decode.map Just (Json.Decode.field "uri" Json.Decode.string)
                    , Json.Decode.map
                        (\did -> Just ("https://bsky.app/profile/" ++ did))
                        (Json.Decode.field "did" Json.Decode.string)
                    , Json.Decode.succeed Nothing
                    ]
                )
            )
        )


type alias Embed =
    { pictures : List Picture, card : Maybe Card, quote : Maybe Quote, hasVideo : Bool }


noEmbed : Embed
noEmbed =
    { pictures = [], card = Nothing, quote = Nothing, hasVideo = False }


{-| What is attached to a post: told apart by the fields it has.
-}
decodeEmbed : Json.Decode.Decoder Embed
decodeEmbed =
    Json.Decode.map4
        (\media recordMedia quote nested ->
            let
                both : Embed
                both =
                    Maybe.withDefault media nested
            in
            { pictures = both.pictures
            , card = both.card
            , hasVideo = both.hasVideo
            , quote =
                case recordMedia of
                    Just found ->
                        Just found

                    Nothing ->
                        quote
            }
        )
        decodeMedia
        -- A quote with pictures or a card: `record.record` is the quoted post.
        (optional "record" (Json.Decode.field "record" decodeQuote))
        (optional "record" decodeQuote)
        (optional "media" decodeMedia)


decodeMedia : Json.Decode.Decoder Embed
decodeMedia =
    Json.Decode.map4
        (\images gallery card video ->
            { pictures = Maybe.withDefault [] images ++ Maybe.withDefault [] gallery
            , card = card
            , quote = Nothing
            , hasVideo = video /= Nothing
            }
        )
        (optional "images" (Json.Decode.list (decodePicture "thumb")))
        (optional "items" (Json.Decode.list (decodePicture "thumbnail")))
        (optional "external" decodeCard)
        (optional "playlist" Json.Decode.string)


decodePicture : String -> Json.Decode.Decoder Picture
decodePicture urlField =
    Json.Decode.map3 (\url alt size -> { url = jpeg url, alt = alt, size = size })
        (Json.Decode.field urlField Json.Decode.string)
        (withDefault "alt" Json.Decode.string "")
        (optional "aspectRatio"
            (Json.Decode.map2 Tuple.pair
                (Json.Decode.field "width" Json.Decode.int)
                (Json.Decode.field "height" Json.Decode.int)
            )
        )


decodeCard : Json.Decode.Decoder Card
decodeCard =
    Json.Decode.map4
        (\url title description thumb ->
            { url = url, title = title, description = description, thumb = Maybe.map jpeg thumb }
        )
        (Json.Decode.field "uri" Json.Decode.string)
        (withDefault "title" Json.Decode.string "")
        (withDefault "description" Json.Decode.string "")
        (optional "thumb" Json.Decode.string)


decodeQuote : Json.Decode.Decoder Quote
decodeQuote =
    Json.Decode.oneOf
        [ Json.Decode.map4
            (\uri author ( text, created ) embeds ->
                Quoted
                    { uri = uri
                    , author = author
                    , text = text
                    , date = created
                    , hasMore = not (List.isEmpty (Maybe.withDefault [] embeds))
                    }
            )
            (Json.Decode.field "uri" (Json.Decode.map Bluesky.PostUri.fromString Json.Decode.string))
            (Json.Decode.field "author" decodeAuthor)
            (Json.Decode.field "value" decodeRecord)
            (optional "embeds" (Json.Decode.list Json.Decode.value))
        , Json.Decode.succeed QuoteUnavailable
        ]


isSensitive : List String -> Bool
isSensitive values =
    List.any (\value -> List.member value sensitiveLabels) values


sensitiveLabels : List String
sensitiveLabels =
    [ "porn", "sexual", "nudity", "graphic-media", "gore", "!hide", "!warn" ]


count : String -> Json.Decode.Decoder Int
count name =
    withDefault name Json.Decode.int 0


decodePost : Json.Decode.Decoder Post
decodePost =
    Json.Decode.succeed
        (\uri author ( text, created ) embed replies reposts likes values ->
            { uri = uri
            , author = author
            , text = text
            , date = created
            , pictures = embed.pictures
            , card = embed.card
            , quote = embed.quote
            , hasVideo = embed.hasVideo
            , replies = replies
            , reposts = reposts
            , likes = likes
            , sensitive = isSensitive values
            }
        )
        |> andMap (Json.Decode.field "uri" (Json.Decode.map Bluesky.PostUri.fromString Json.Decode.string))
        |> andMap (Json.Decode.field "author" decodeAuthor)
        |> andMap (Json.Decode.field "record" decodeRecord)
        |> andMap (withDefault "embed" decodeEmbed noEmbed)
        |> andMap (count "replyCount")
        |> andMap (count "repostCount")
        |> andMap (count "likeCount")
        |> andMap labels


{-| A page of a feed, and where the next one starts.
-}
decodeFeed : Json.Decode.Decoder { entries : List Entry, cursor : Maybe String }
decodeFeed =
    Json.Decode.map2 (\entries cursor -> { entries = entries, cursor = cursor })
        (Json.Decode.field "feed" (Json.Decode.list decodeFeedEntry))
        (optional "cursor" Json.Decode.string)


decodeFeedEntry : Json.Decode.Decoder Entry
decodeFeedEntry =
    Json.Decode.map3
        (\post repostedBy replyingTo ->
            { post = post, repostedBy = repostedBy, replyingTo = replyingTo, depth = 0, focused = False }
        )
        (Json.Decode.field "post" decodePost)
        (Json.Decode.maybe (Json.Decode.at [ "reason", "by" ] decodeAuthor) |> Json.Decode.map (Maybe.map .name))
        (Json.Decode.maybe (Json.Decode.at [ "reply", "parent", "author", "handle" ] Json.Decode.string))


{-| A post in a thread, with the posts above and below it. `Gone` is a deleted or blocked
one.
-}
type Thread
    = Thread { post : Post, parent : Maybe Thread, replies : List Thread }
    | Gone


{-| SkipHaltCheck: the JSON it reads has only so many posts inside each other.
-}
decodeThreadNode : Json.Decode.Decoder Thread
decodeThreadNode =
    Json.Decode.oneOf
        [ Json.Decode.map3 (\post parent replies -> Thread { post = post, parent = parent, replies = replies })
            (Json.Decode.field "post" decodePost)
            (optional "parent" (Json.Decode.lazy (\() -> decodeThreadNode)))
            (withDefault "replies" (Json.Decode.list (Json.Decode.lazy (\() -> decodeThreadNode))) [])
        , Json.Decode.succeed Gone
        ]


{-| A thread as a list: the posts it replies to (the first first), the post itself, and
its replies, each followed by its own, the most liked first.
-}
decodeThread : Json.Decode.Decoder (List Entry)
decodeThread =
    Json.Decode.field "thread" decodeThreadNode
        |> Json.Decode.andThen
            (\thread ->
                case thread of
                    Thread node ->
                        Json.Decode.succeed
                            (parentEntries node.parent []
                                ++ { post = node.post
                                   , repostedBy = Nothing
                                   , replyingTo = Nothing
                                   , depth = 0
                                   , focused = True
                                   }
                                :: replyEntries 1 node.replies
                            )

                    Gone ->
                        Json.Decode.fail "The post is gone"
            )


parentEntries : Maybe Thread -> List Entry -> List Entry
parentEntries parent below =
    case parent of
        Just (Thread node) ->
            parentEntries node.parent
                ({ post = node.post, repostedBy = Nothing, replyingTo = Nothing, depth = 0, focused = False } :: below)

        Just Gone ->
            below

        Nothing ->
            below


replyEntries : Int -> List Thread -> List Entry
replyEntries depth replies =
    replies
        |> List.filterMap
            (\reply ->
                case reply of
                    Thread node ->
                        Just node

                    Gone ->
                        Nothing
            )
        |> List.sortBy (\node -> negate node.post.likes)
        |> List.concatMap
            (\node ->
                { post = node.post, repostedBy = Nothing, replyingTo = Nothing, depth = depth, focused = False }
                    :: replyEntries (depth + 1) node.replies
            )


decodeProfile : Json.Decode.Decoder Profile
decodeProfile =
    Json.Decode.map5
        (\author description followers follows posts ->
            { author = author, description = description, followers = followers, follows = follows, posts = posts }
        )
        decodeAuthor
        (withDefault "description" Json.Decode.string "")
        (count "followersCount")
        (count "followsCount")
        (count "postsCount")
