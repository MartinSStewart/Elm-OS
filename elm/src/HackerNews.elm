module HackerNews exposing
    ( CommentsState(..)
    , Effect(..)
    , HackerNewsState(..)
    , HttpRequestId(..)
    , Model
    , MorePosts
    , MorePostsState(..)
    , OutMsg(..)
    , Page
    , PostPage
    , audio
    , gotHttpRequest
    , httpRequestIdToString
    , init
    , isExternalLink
    , linkedPost
    , loadedPosts
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , postIdToString
    , stringToHttpRequestId
    , view
    , windowSizes
    )

{-| The Hacker News app: the front page's posts, and a page of a post's comments.

The comments are a tree. A comment with replies has a button that shows or hides them,
and replies are hidden at first under a comment with more than 8 of them.

-}

import App
import Color exposing (Color)
import Coord exposing (Coord)
import Effect
import HackerNews.Types
import Hex
import HtmlParser
import Keyboard
import Layout
import Links
import Nonempty exposing (Nonempty(..))
import SeqDict exposing (SeqDict)
import Sprite
import Ui
import UiId exposing (UiId)
import Units


type Effect
    = HttpRequest HttpRequestId String


type alias Model =
    { data : HackerNewsState
    , morePosts : MorePosts
    , page : Page

    -- The comments of the last few posts opened, by post id. `opened` says when (it
    -- counts up from `openCount`), so the longest unopened can go when there are too many.
    , comments : SeqDict HackerNews.Types.PostId { opened : Int, state : CommentsState }
    , openCount : Int
    }


type HackerNewsState
    = NotLoading
    | Loading (Maybe (List HackerNews.Types.Post))
    | Loaded (List HackerNews.Types.Post)
      -- With the posts loaded before, if there were any.
    | LoadFailed Effect.HttpError (List HackerNews.Types.Post)


{-| The pages of posts after the first, which are added to the list one at a time.
`pages` is how many are in it.
-}
type alias MorePosts =
    { pages : Int, state : MorePostsState }


type MorePostsState
    = MoreNotLoading
    | MoreLoading
    | MoreFailed Effect.HttpError


postIdToString : HackerNews.Types.PostId -> String
postIdToString (HackerNews.Types.PostId postId) =
    postId


{-| The list of posts, or one post's comments (in `comments`), with its title.
-}
type Page
    = PostsPage
    | CommentsPage HackerNews.Types.PostId String


type CommentsState
    = CommentsLoading
    | CommentsLoaded PostPage
    | CommentsLoadFailed Effect.HttpError


{-| What a post's own page has: the post, the text written with it (an Ask HN's question,
mostly nothing), and its comments. There is no post on the page of a comment.
-}
type alias PostPage =
    { post : Maybe HackerNews.Types.Post
    , text : List HackerNews.Types.Span
    , comments : List HackerNews.Types.Comment
    }


type HttpRequestId
    = TopPostsRequest
      -- A page of posts after the first (2 is the second).
    | MorePostsRequest Int
    | GetPostRequest HackerNews.Types.PostId


init : Model
init =
    { data = NotLoading, morePosts = firstPage, page = PostsPage, comments = SeqDict.empty, openCount = 0 }


firstPage : MorePosts
firstPage =
    { pages = 1, state = MoreNotLoading }


{-| How many posts' comments are kept. Opening another drops those of the post opened
longest ago.
-}
maxKeptComments : Int
maxKeptComments =
    10


{-| A comment's replies are hidden at first if it has more than this many.
-}
maxExpandedChildren : Int
maxExpandedChildren =
    8



-- UPDATE


gotHttpRequest : HttpRequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> Model
gotHttpRequest requestId result model =
    case requestId of
        TopPostsRequest ->
            case postsResult result of
                Ok posts ->
                    { model | data = Loaded posts, morePosts = firstPage }

                Err error ->
                    { model | data = LoadFailed error (loadedPosts model.data) }

        MorePostsRequest page ->
            if page == model.morePosts.pages + 1 && model.morePosts.state == MoreLoading then
                case postsResult result of
                    Ok more ->
                        let
                            posts : List HackerNews.Types.Post
                            posts =
                                loadedPosts model.data
                        in
                        { model
                            | data =
                                Loaded
                                    (posts
                                        ++ List.filter
                                            (\post -> not (List.any (\other -> other.id == post.id) posts))
                                            more
                                    )
                            , morePosts = { pages = page, state = MoreNotLoading }
                        }

                    Err error ->
                        { model | morePosts = { pages = model.morePosts.pages, state = MoreFailed error } }

            else
                -- The list was loaded again since it was asked for.
                model

        GetPostRequest postId ->
            let
                comments : CommentsState
                comments =
                    case result of
                        Ok data ->
                            if data.status >= 200 && data.status < 300 then
                                Effect.bodyToString data.body
                                    |> Maybe.withDefault ""
                                    |> parsePostPage
                                    |> CommentsLoaded

                            else
                                CommentsLoadFailed (Effect.badBody data)

                        Err error ->
                            CommentsLoadFailed error
            in
            { model | comments = SeqDict.updateIfExists postId (\entry -> { entry | state = comments }) model.comments }


{-| The posts in a page of them.
-}
postsResult : Result Effect.HttpError Effect.HttpResponse -> Result Effect.HttpError (List HackerNews.Types.Post)
postsResult result =
    case result of
        Ok data ->
            if data.status >= 200 && data.status < 300 then
                case parsePosts (Effect.bodyToString data.body |> Maybe.withDefault "") of
                    [] ->
                        Err (Effect.BadBody { status = data.status, body = "No posts in the page" })

                    posts ->
                        Ok posts

            else
                Err (Effect.badBody data)

        Err error ->
            Err error


{-| The posts there are to show, whatever else is going on.
-}
loadedPosts : HackerNewsState -> List HackerNews.Types.Post
loadedPosts data =
    case data of
        NotLoading ->
            []

        Loading maybePosts ->
            Maybe.withDefault [] maybePosts

        Loaded posts ->
            posts

        LoadFailed _ posts ->
            posts


httpRequestIdToString : HttpRequestId -> String
httpRequestIdToString id =
    case id of
        TopPostsRequest ->
            "TopPostsRequest"

        MorePostsRequest page ->
            "MorePostsRequest_" ++ String.fromInt page

        GetPostRequest (HackerNews.Types.PostId postId) ->
            "GetPostRequest_" ++ postId


stringToHttpRequestId : List String -> Maybe HttpRequestId
stringToHttpRequestId list =
    case list of
        [ "TopPostsRequest" ] ->
            Just TopPostsRequest

        [ "MorePostsRequest", page ] ->
            String.toInt page |> Maybe.map MorePostsRequest

        [ "GetPostRequest", postId ] ->
            Just (GetPostRequest (HackerNews.Types.PostId postId))

        _ ->
            Nothing


{-| What the Hacker News app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | Requests (List Effect)


toOutMsg : ( Model, List Effect ) -> ( Model, OutMsg )
toOutMsg ( model, effects ) =
    ( model
    , if List.isEmpty effects then
        NoOutMsg

      else
        Requests effects
    )


{-| The window opened: load the posts again, unless they are being loaded already.
-}
onAppOpen : App.Event HackerNews.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    loadPosts model |> toOutMsg


loadPosts : Model -> ( Model, List Effect )
loadPosts model =
    let
        load : Maybe (List HackerNews.Types.Post) -> ( Model, List Effect )
        load shown =
            ( { model | data = Loading shown, morePosts = { pages = model.morePosts.pages, state = MoreNotLoading } }
            , [ HttpRequest TopPostsRequest "https://news.ycombinator.com/" ]
            )
    in
    case model.data of
        Loading _ ->
            ( model, [] )

        Loaded posts ->
            load (Just posts)

        NotLoading ->
            load Nothing

        LoadFailed _ [] ->
            load Nothing

        LoadFailed _ posts ->
            load (Just posts)


{-| Adds the next page of posts to the list.
-}
loadMorePosts : Model -> ( Model, List Effect )
loadMorePosts model =
    let
        page : Int
        page =
            model.morePosts.pages + 1

        load : ( Model, List Effect )
        load =
            ( { model | morePosts = { pages = model.morePosts.pages, state = MoreLoading } }
            , [ HttpRequest
                    (MorePostsRequest page)
                    ("https://news.ycombinator.com/?p=" ++ String.fromInt page)
              ]
            )
    in
    case model.morePosts.state of
        MoreLoading ->
            ( model, [] )

        MoreNotLoading ->
            load

        MoreFailed _ ->
            load


{-| Loads the page shown again.
-}
refresh : Model -> ( Model, List Effect )
refresh model =
    case model.page of
        PostsPage ->
            loadPosts model

        CommentsPage postId _ ->
            case SeqDict.get postId model.comments |> Maybe.map .state of
                Just CommentsLoading ->
                    ( model, [] )

                _ ->
                    ( { model
                        | comments =
                            SeqDict.insert postId { opened = model.openCount, state = CommentsLoading } model.comments
                                |> dropOldest
                        , openCount = model.openCount + 1
                      }
                    , [ loadComments postId ]
                    )


loadComments : HackerNews.Types.PostId -> Effect
loadComments postId =
    HttpRequest
        (GetPostRequest postId)
        ("https://news.ycombinator.com/item?id=" ++ postIdToString postId)


{-| The window closed.
-}
onAppClose : App.Event HackerNews.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event HackerNews.Types.UiId -> HackerNews.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ uiId model =
    click uiId model |> toOutMsg


{-| Escape goes back to the posts, and Ctrl+R loads the page shown again.
-}
onKey : App.Event HackerNews.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if press.key == Keyboard.Escape then
        ( { model | page = PostsPage }, NoOutMsg )

    else if event.ctrl && press.key == Keyboard.Character "r" && not press.repeat then
        refresh model |> toOutMsg

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event HackerNews.Types.UiId -> HackerNews.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event HackerNews.Types.UiId -> HackerNews.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


click : HackerNews.Types.UiId -> Model -> ( Model, List Effect )
click uiId model =
    case uiId of
        HackerNews.Types.PostsViewport ->
            ( model, [] )

        HackerNews.Types.CommentsViewport _ ->
            ( model, [] )

        HackerNews.Types.PostButton postId ->
            let
                cached : Maybe CommentsState
                cached =
                    SeqDict.get postId model.comments |> Maybe.map .state

                opened : Model
                opened =
                    { model
                        | page = CommentsPage postId (postTitle postId model.data)
                        , comments =
                            SeqDict.insert
                                postId
                                { opened = model.openCount
                                , state =
                                    case cached of
                                        Just (CommentsLoaded comments) ->
                                            CommentsLoaded comments

                                        Just CommentsLoading ->
                                            CommentsLoading

                                        Just (CommentsLoadFailed _) ->
                                            CommentsLoading

                                        Nothing ->
                                            CommentsLoading
                                }
                                model.comments
                                |> dropOldest
                        , openCount = model.openCount + 1
                    }

                load : List Effect
                load =
                    [ loadComments postId ]
            in
            ( opened
            , case cached of
                Just (CommentsLoaded _) ->
                    []

                Just CommentsLoading ->
                    []

                Just (CommentsLoadFailed _) ->
                    load

                Nothing ->
                    load
            )

        HackerNews.Types.BackButton ->
            ( { model | page = PostsPage }, [] )

        HackerNews.Types.RefreshButton ->
            refresh model

        HackerNews.Types.MorePostsButton ->
            loadMorePosts model

        HackerNews.Types.CommentLink ->
            -- Main opens it, if it isn't a link to Hacker News itself.
            ( model, [] )

        HackerNews.Types.CommentToggle index ->
            case model.page of
                CommentsPage id _ ->
                    ( { model
                        | comments =
                            SeqDict.updateIfExists
                                id
                                (\entry ->
                                    case entry.state of
                                        CommentsLoaded comments ->
                                            { entry
                                                | state =
                                                    CommentsLoaded
                                                        { comments
                                                            | comments = List.map (toggle index) comments.comments
                                                        }
                                            }

                                        CommentsLoading ->
                                            entry

                                        CommentsLoadFailed _ ->
                                            entry
                                )
                                model.comments
                      }
                    , []
                    )

                PostsPage ->
                    ( model, [] )


{-| Drops the comments opened longest ago while more than `maxKeptComments` are kept.
-}
dropOldest :
    SeqDict HackerNews.Types.PostId { opened : Int, state : CommentsState }
    -> SeqDict HackerNews.Types.PostId { opened : Int, state : CommentsState }
dropOldest comments =
    SeqDict.toList comments
        |> List.sortBy (\( _, entry ) -> entry.opened)
        |> List.take (SeqDict.size comments - maxKeptComments)
        |> List.foldl (\( id, _ ) kept -> SeqDict.remove id kept) comments


postTitle : HackerNews.Types.PostId -> HackerNewsState -> String
postTitle postId data =
    findPost postId data |> Maybe.map .title |> Maybe.withDefault ""


{-| The post with this id in the list.
-}
findPost : HackerNews.Types.PostId -> HackerNewsState -> Maybe HackerNews.Types.Post
findPost postId data =
    loadedPosts data |> List.filter (\post -> post.id == postId) |> List.head


{-| Shows or hides the replies of the comment with this index. Indexes go up through
the tree in order, so only one branch is gone down.
-}
toggle : Int -> HackerNews.Types.Comment -> HackerNews.Types.Comment
toggle index (HackerNews.Types.Comment comment) =
    if comment.index == index then
        HackerNews.Types.Comment { comment | isExpanded = not comment.isExpanded }

    else if index > comment.index && index <= comment.index + comment.descendants then
        HackerNews.Types.Comment { comment | children = List.map (toggle index) comment.children }

    else
        HackerNews.Types.Comment comment


{-| The post (or comment) a link in a comment is to, if it is to one: the `123` of
`https://news.ycombinator.com/item?id=123`, which may be written without the site.
-}
linkedPost : String -> Maybe HackerNews.Types.PostId
linkedPost url =
    if isExternalLink url then
        Nothing

    else
        case String.split "item?id=" url of
            [ _, rest ] ->
                case String.split "&" rest |> List.concatMap (String.split "#") of
                    id :: _ ->
                        String.toInt id |> Maybe.map (\_ -> HackerNews.Types.PostId id)

                    [] ->
                        Nothing

            _ ->
                Nothing


{-| Whether a link in a comment points away from Hacker News: it has a scheme and
isn't on news.ycombinator.com.
-}
isExternalLink : String -> Bool
isExternalLink url =
    (String.startsWith "http://" url || String.startsWith "https://" url)
        && not
            (String.startsWith "https://news.ycombinator.com/" url
                || String.startsWith "http://news.ycombinator.com/" url
            )



-- PARSING


{-| The posts on the front page: each is a `<tr class="athing submission" id="...">`
with the title in the link in its `<span class="titleline">`.
-}
parsePosts : String -> List HackerNews.Types.Post
parsePosts html =
    HtmlParser.parse html |> postsIn


{-| The posts in these nodes. The row after a post's has the rest about it, in a
`<td class="subtext">`: `<span class="score">3 points</span> by <a href="user?id=...">`,
`<span class="age">`, and the number of comments in a link (`16&nbsp;comments`, or
`discuss` for none, and no link for a job).
-}
postsIn : List HtmlParser.Node -> List HackerNews.Types.Post
postsIn nodes =
    HtmlParser.findAll
        (\node -> isElement "tr" "submission" node || isElement "td" "subtext" node)
        nodes
        |> postsInRows


postsInRows : List HtmlParser.Node -> List HackerNews.Types.Post
postsInRows rows =
    case rows of
        [] ->
            []

        row :: rest ->
            let
                ( subtext, others ) =
                    case rest of
                        next :: afterNext ->
                            if isElement "td" "subtext" next then
                                ( [ next ], afterNext )

                            else
                                ( [], rest )

                        [] ->
                            ( [], [] )
            in
            case parsePost row subtext of
                Just post ->
                    post :: postsInRows others

                Nothing ->
                    postsInRows rest


parsePost : HtmlParser.Node -> List HtmlParser.Node -> Maybe HackerNews.Types.Post
parsePost row subtext =
    let
        subtextLinks : List HtmlParser.Node
        subtextLinks =
            HtmlParser.findAll (isElement "a" "") subtext

        nodeText : HtmlParser.Node -> String
        nodeText node =
            HtmlParser.textContent [ node ] |> String.trim

        first : String -> String -> List HtmlParser.Node -> Maybe String
        first name class nodes =
            HtmlParser.findAll (isElement name class) nodes |> List.head |> Maybe.map nodeText
    in
    Maybe.map2
        (\id titleLink ->
            { id = HackerNews.Types.PostId id
            , title = nodeText titleLink
            , url =
                attribute "href" titleLink
                    |> Maybe.andThen
                        (\href ->
                            if isExternalLink href then
                                Just href

                            else
                                Nothing
                        )
            , site = first "span" "sitestr" [ row ]
            , points = first "span" "score" subtext |> Maybe.andThen numberIn
            , author =
                List.filter
                    (\link -> attribute "href" link |> Maybe.withDefault "" |> String.startsWith "user?id=")
                    subtextLinks
                    |> List.head
                    |> Maybe.map nodeText
            , age = first "span" "age" subtext
            , comments =
                List.map nodeText subtextLinks
                    |> List.filter (String.contains "comment")
                    |> List.head
                    |> Maybe.andThen numberIn
                    |> Maybe.withDefault 0
            }
        )
        (attribute "id" row)
        (HtmlParser.findAll (isElement "span" "titleline") [ row ]
            |> List.concatMap nodeChildren
            |> HtmlParser.findAll (isElement "a" "")
            |> List.head
        )


{-| The number a text like `16 comments` starts with.
-}
numberIn : String -> Maybe Int
numberIn text =
    String.filter Char.isDigit text |> String.toInt


{-| A post's page: the table about the post itself, with any text it has in a
`<div class="toptext">`, and the comments. A comment has a page like it too, with the
comment itself in place of the post, and the replies to it.
-}
parsePostPage : String -> PostPage
parsePostPage html =
    let
        nodes : List HtmlParser.Node
        nodes =
            HtmlParser.parse html

        about : List HtmlParser.Node
        about =
            HtmlParser.findAll (isElement "table" "fatitem") nodes
    in
    { post = postsIn about |> List.head
    , text =
        HtmlParser.findAll (\node -> isElement "div" "toptext" node || isElement "div" "commtext" node) about
            |> List.head
            |> Maybe.map (\node -> commentText (nodeChildren node) |> List.concatMap linkAddresses)
            |> Maybe.withDefault []
    , comments = commentsIn nodes
    }


{-| Hacker News makes links of the addresses in comments, but not of those in a post's text.
-}
linkAddresses : HackerNews.Types.Span -> List HackerNews.Types.Span
linkAddresses span =
    case span.link of
        Just _ ->
            [ span ]

        Nothing ->
            Links.inText span.text
                |> List.map (\piece -> { text = piece.text, link = piece.link, isItalic = span.isItalic })


{-| The comments on a post's page, in a tree. Each is a `<tr class="athing comtr">` with
an `indent` attribute on its `<td class="ind">`, its author in the first link in its
`<span class="comhead">`, its date in the `title` of its `<span class="age">` (the
text inside is only "1 hour ago"), its grey level in a class like `c5A` of the
`<div class="commtext">` (`c00` is black), and its text in a `<div class="comment">`, before the reply
link. A flagged or deleted comment has no text but "[flagged]" or "[deleted]"; it is
kept, so the comments under it stay under it.
-}
commentsIn : List HtmlParser.Node -> List HackerNews.Types.Comment
commentsIn nodes =
    nodes
        |> HtmlParser.findAll (isElement "tr" "comtr")
        |> List.filterMap
            (\row ->
                Maybe.map2
                    (\indent content ->
                        { indent = indent
                        , author =
                            HtmlParser.findAll (isElement "span" "comhead") [ row ]
                                |> List.concatMap nodeChildren
                                |> List.filter (isElement "a" "")
                                |> List.head
                                |> Maybe.map (\link -> HtmlParser.textContent [ link ] |> String.trim)
                                |> Maybe.withDefault ""
                        , date =
                            HtmlParser.findAll (isElement "span" "age") [ row ]
                                |> List.head
                                |> Maybe.andThen (attribute "title")
                                |> Maybe.andThen (\title -> String.words title |> List.head)
                                |> Maybe.map (\date -> String.left 16 date |> String.replace "T" " ")
                        , grey =
                            HtmlParser.findAll (isElement "div" "commtext") [ row ]
                                |> List.head
                                |> Maybe.andThen (attribute "class")
                                |> Maybe.map greyLevel
                                |> Maybe.withDefault 0
                        , content = content
                        }
                    )
                    (HtmlParser.findAll (isElement "td" "ind") [ row ]
                        |> List.head
                        |> Maybe.andThen (attribute "indent")
                        |> Maybe.andThen String.toInt
                    )
                    (HtmlParser.findAll (isElement "div" "comment") [ row ]
                        |> List.head
                        |> Maybe.map (\comment -> commentText (nodeChildren comment))
                    )
            )
        |> (\rows -> buildTree (List.length rows) 0 0 rows)
        |> Tuple.first


{-| The grey level from the class of a comment's text, which holds a class like `c5A`
(two hex digits, the level) besides `commtext`. Black if it has none.
-}
greyLevel : String -> Int
greyLevel classes =
    String.words classes
        |> List.filterMap
            (\class ->
                if String.length class == 3 && String.startsWith "c" class then
                    String.dropLeft 1 class |> String.toLower |> Hex.fromString |> Result.toMaybe

                else
                    Nothing
            )
        |> List.head
        |> Maybe.withDefault 0


{-| Whether a node is a tag with this name and class (any class, for "").
-}
isElement : String -> String -> HtmlParser.Node -> Bool
isElement name class node =
    case node of
        HtmlParser.Element tag attributes _ ->
            tag
                == name
                && (String.isEmpty class
                        || (HtmlParser.getAttribute "class" attributes
                                |> Maybe.withDefault ""
                                |> String.words
                                |> List.member class
                           )
                   )

        HtmlParser.Text _ ->
            False

        HtmlParser.Comment _ ->
            False


attribute : String -> HtmlParser.Node -> Maybe String
attribute name node =
    case node of
        HtmlParser.Element _ attributes _ ->
            HtmlParser.getAttribute name attributes

        HtmlParser.Text _ ->
            Nothing

        HtmlParser.Comment _ ->
            Nothing


nodeChildren : HtmlParser.Node -> List HtmlParser.Node
nodeChildren node =
    case node of
        HtmlParser.Element _ _ nodes ->
            nodes

        HtmlParser.Text _ ->
            []

        HtmlParser.Comment _ ->
            []


{-| A comment's text: a paragraph starts after an empty line, links (`<a>`) and italics
(`<i>`) are marked, and the reply link is left out.
-}
commentText : List HtmlParser.Node -> List HackerNews.Types.Span
commentText nodes =
    commentSpans Nothing False nodes |> mergeSpans


commentSpans : Maybe String -> Bool -> List HtmlParser.Node -> List HackerNews.Types.Span
commentSpans link isItalic nodes =
    List.concatMap
        (\node ->
            case node of
                HtmlParser.Text text ->
                    [ { text = String.replace "\n" " " text, link = link, isItalic = isItalic } ]

                HtmlParser.Comment _ ->
                    []

                HtmlParser.Element "p" _ nodes2 ->
                    { text = "\n\n", link = Nothing, isItalic = False } :: commentSpans link isItalic nodes2

                HtmlParser.Element "a" attributes nodes2 ->
                    commentSpans
                        (case HtmlParser.getAttribute "href" attributes of
                            Just href ->
                                Just href

                            Nothing ->
                                link
                        )
                        isItalic
                        nodes2

                HtmlParser.Element "i" _ nodes2 ->
                    commentSpans link True nodes2

                HtmlParser.Element _ attributes nodes2 ->
                    if HtmlParser.getAttribute "class" attributes == Just "reply" then
                        []

                    else
                        commentSpans link isItalic nodes2
        )
        nodes


{-| Neighbouring spans in the same style become one, empty ones go, and the text is
trimmed at both ends.
-}
mergeSpans : List HackerNews.Types.Span -> List HackerNews.Types.Span
mergeSpans spans =
    let
        merged : List HackerNews.Types.Span
        merged =
            List.foldr
                (\span result ->
                    case result of
                        next :: rest ->
                            if span.link == next.link && span.isItalic == next.isItalic then
                                { text = span.text ++ next.text, link = span.link, isItalic = span.isItalic } :: rest

                            else
                                span :: result

                        [] ->
                            [ span ]
                )
                []
                spans
                |> List.filter (\span -> not (String.isEmpty span.text))
    in
    case merged of
        [] ->
            []

        first :: rest ->
            { text = String.trimLeft first.text, link = first.link, isItalic = first.isItalic } :: trimLast rest


trimLast : List HackerNews.Types.Span -> List HackerNews.Types.Span
trimLast spans =
    case spans of
        [] ->
            []

        [ last ] ->
            [ { text = String.trimRight last.text, link = last.link, isItalic = last.isItalic } ]

        first :: rest ->
            first :: trimLast rest


{-| Turn a flat list of comments with their indentation into a tree, a comment's
children being the deeper ones that follow it, numbering them in order from `index`.
Also gives the index after the last.
-}
buildTree :
    Int
    -> Int
    -> Int
    -> List { indent : Int, author : String, date : Maybe String, grey : Int, content : List HackerNews.Types.Span }
    -> ( List HackerNews.Types.Comment, Int )
buildTree stepsLeft indentation index rows =
    if stepsLeft <= 0 then
        ( [], index )

    else
        case rows of
            [] ->
                ( [], index )

            row :: rest ->
                let
                    ( childRows, siblingRows ) =
                        spanWhile (\next -> next.indent > row.indent) rest

                    ( children, afterChildren ) =
                        buildTree (stepsLeft - 1) (indentation + 1) (index + 1) childRows

                    ( siblings, afterSiblings ) =
                        buildTree (stepsLeft - 1) indentation afterChildren siblingRows
                in
                ( HackerNews.Types.Comment
                    { index = index
                    , author = row.author
                    , date = row.date
                    , grey = row.grey
                    , content = row.content
                    , children = children
                    , descendants = afterChildren - index - 1
                    , isExpanded = indentation == 0 || List.length children <= maxExpandedChildren
                    }
                    :: siblings
                , afterSiblings
                )


spanWhile : (a -> Bool) -> List a -> ( List a, List a )
spanWhile predicate list =
    case list of
        [] ->
            ( [], [] )

        first :: rest ->
            if predicate first then
                let
                    ( taken, remaining ) =
                        spanWhile predicate rest
                in
                ( first :: taken, remaining )

            else
                ( [], list )



-- VIEW


postPadding : Int
postPadding =
    2


commentSpacing : Int
commentSpacing =
    8


{-| Only room for the window's border: what is in it goes to the screen's edge.
-}
windowPadding : Int
windowPadding =
    1


titleSpacing : Int
titleSpacing =
    8


{-| How far a reply is indented from the comment it replies to.
-}
replyIndent : Int
replyIndent =
    16


{-| Room for the button that shows or hides a comment's replies, left of its text.
-}
toggleWidth : Int
toggleWidth =
    Sprite.textSize Sprite.Small Sprite.Mono "[+000]" |> Coord.xRaw


toggleSpacing : Int
toggleSpacing =
    4


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen ]


{-| The window, filling a window this big (UI pixels).
-}
view : Ui.LazyCache UiId -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view lazyCache windowSize model =
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (case model.page of
            PostsPage ->
                postsView lazyCache model

            CommentsPage id title ->
                commentsView
                    lazyCache
                    (findPost id model.data)
                    id
                    title
                    (SeqDict.get id model.comments |> Maybe.map .state |> Maybe.withDefault CommentsLoading)
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


postsView : Ui.LazyCache UiId -> Model -> Ui.TargetSize -> Ui.Element UiId
postsView lazyCache model =
    let
        posts : List HackerNews.Types.Post
        posts =
            loadedPosts model.data

        status : Ui.TargetSize -> Ui.Element UiId
        status =
            case model.data of
                NotLoading ->
                    Ui.fixed2 Ui.empty

                Loading _ ->
                    Ui.ellipsisText2 { color = Color.dimTextColor, font = Sprite.Sans Sprite.Regular } "Loading..."

                Loaded _ ->
                    Ui.fixed2 Ui.empty

                LoadFailed error _ ->
                    Ui.ellipsisText2
                        { color = Color.errorColor, font = Sprite.Sans Sprite.Regular }
                        (Effect.httpErrorToString error)
    in
    Ui.columnFromTop
        titleSpacing
        [ Ui.rowFromLeft
            8
            [ Ui.customText2
                Sprite.Small
                [ { text = "Hacker News"
                  , color = Color.textColor
                  , font = Sprite.Sans Sprite.Bold
                  , decorations = []
                  , link = Nothing
                  }
                ]
            , refreshButton
            , status
            ]
        , Ui.viewport2
            (UiId.HackerNews HackerNews.Types.PostsViewport)
            (Ui.column2
                0
                (List.indexedMap (\index post -> Ui.lazy3 lazyCache postView index post) posts
                    ++ (if List.isEmpty posts then
                            []

                        else
                            [ morePostsView model.morePosts.state ]
                       )
                )
            )
        ]


refreshButton : Ui.TargetSize -> Ui.Element UiId
refreshButton =
    Ui.button2 { id = UiId.HackerNews HackerNews.Types.RefreshButton, pad = Ui.padXY 6 0 } (Ui.text2 "Refresh")


{-| Under the last post: a button that adds the next page of them.
-}
morePostsView : MorePostsState -> Ui.TargetSize -> Ui.Element UiId
morePostsView state =
    let
        button : String -> Ui.TargetSize -> Ui.Element UiId
        button label =
            Ui.button2 { id = UiId.HackerNews HackerNews.Types.MorePostsButton, pad = Ui.padXY 6 0 } (Ui.text2 label)
    in
    Ui.el2
        { pad = Ui.padXY 0 titleSpacing, style = Ui.NoBorderOrFill }
        (Ui.rowFromLeft
            8
            (case state of
                MoreNotLoading ->
                    [ button "More posts", Ui.fixed2 Ui.empty ]

                MoreLoading ->
                    [ Ui.colorText2 Color.dimTextColor "Loading more posts..." ]

                MoreFailed error ->
                    [ button "Try again"
                    , Ui.colorText2 Color.errorColor (Effect.httpErrorToString error)
                    ]
            )
        )


{-| A post's row: a press opens its comments, but one on its site opens the page the post
is about.
-}
postView : Int -> HackerNews.Types.Post -> Ui.TargetSize -> Ui.Element UiId
postView index post target =
    let
        sansText : String -> Int
        sansText text =
            Sprite.textSize Sprite.Small (Sprite.Sans Sprite.Regular) text |> Coord.xRaw

        spacing : Int
        spacing =
            8

        numberWidth : Int
        numberWidth =
            sansText "00."

        commentsWidth : Int
        commentsWidth =
            sansText "0000 comments"

        width : Int
        width =
            Maybe.withDefault 1000 target.width

        site : String
        site =
            case post.url of
                Just _ ->
                    Maybe.withDefault "link" post.site
                        |> Sprite.ellipsis Sprite.Small (Sprite.Sans Sprite.Regular) (Units.ui (width // 4))

                Nothing ->
                    ""

        title : String
        title =
            Sprite.ellipsis
                Sprite.Small
                (Sprite.Sans Sprite.Regular)
                (Units.ui (width - numberWidth - commentsWidth - sansText site - 4 * spacing))
                post.title

        rightText : Int -> String -> Ui.TargetSize -> Ui.Element UiId
        rightText textWidth text =
            Ui.colorText Color.dimTextColor text |> Ui.right { width = Units.ui textWidth } |> Ui.fixed2
    in
    Ui.inFront
        [ ( Coord.origin
          , Ui.customButton2
                { id = UiId.HackerNews (HackerNews.Types.PostButton post.id)
                , pad = Ui.padXY 0 postPadding
                , inFront = []
                , style = Ui.NoBorderOrFill
                , borderAndFillFocus = Ui.BorderOnly { borderWidth = 2, borderColor = Color.highlightColor }
                }
                (Ui.rowFromLeft
                    spacing
                    [ rightText numberWidth (String.fromInt (index + 1) ++ ".")
                    , Ui.rowFromRight spacing
                        [ Ui.fixed2 (Ui.text title)
                        , rightText commentsWidth (plural post.comments "comment")
                        ]
                    ]
                )
                target
          )
        , ( Coord.xy (numberWidth + spacing + sansText title + spacing) postPadding
          , siteLink site post.url
          )
        ]


{-| A post's site, a link to the page the post is about.
-}
siteLink : String -> Maybe String -> Ui.Element UiId
siteLink site url =
    Ui.customText
        Sprite.Small
        [ { text = site
          , color = Color.linkColor
          , font = Sprite.Sans Sprite.Regular
          , decorations = []
          , link = url
          }
        ]
        |> Ui.links (UiId.HackerNews HackerNews.Types.CommentLink)


plural : Int -> String -> String
plural count thing =
    String.fromInt count
        ++ " "
        ++ thing
        ++ (if count == 1 then
                ""

            else
                "s"
           )


commentsView :
    Ui.LazyCache UiId
    -> Maybe HackerNews.Types.Post
    -> HackerNews.Types.PostId
    -> String
    -> CommentsState
    -> Ui.TargetSize
    -> Ui.Element UiId
commentsView lazyCache listedPost postId title comments =
    let
        -- The page's own is newer than the list's, and a post opened from a link isn't
        -- in the list.
        maybePost : Maybe HackerNews.Types.Post
        maybePost =
            case comments of
                CommentsLoaded page ->
                    case page.post of
                        Just post ->
                            Just post

                        Nothing ->
                            listedPost

                CommentsLoading ->
                    listedPost

                CommentsLoadFailed _ ->
                    listedPost
    in
    Ui.columnFromTop
        titleSpacing
        [ Ui.rowFromLeft
            8
            [ Ui.button2 { id = UiId.HackerNews HackerNews.Types.BackButton, pad = Ui.padXY 6 0 } (Ui.text2 "< Posts")
            , refreshButton
            , Ui.ellipsisText2
                { color = Color.textColor, font = Sprite.Sans Sprite.Bold }
                (Maybe.map .title maybePost |> Maybe.withDefault title)
            ]
        , Ui.viewport2
            (UiId.HackerNews (HackerNews.Types.CommentsViewport postId))
            (Ui.column2
                titleSpacing
                ((case maybePost of
                    Just post ->
                        [ aboutPost post ]

                    Nothing ->
                        []
                 )
                    ++ (case comments of
                            CommentsLoading ->
                                [ Ui.text2 "Loading comments..." ]

                            CommentsLoaded page ->
                                (if List.isEmpty page.text then
                                    []

                                 else
                                    [ postText page.text ]
                                )
                                    ++ [ case page.comments of
                                            [] ->
                                                Ui.text2 "No comments yet."

                                            _ ->
                                                commentsColumn lazyCache page.comments
                                       ]

                            CommentsLoadFailed error ->
                                [ Ui.text2 (Effect.httpErrorToString error) ]
                       )
                )
            )
        ]


{-| The text written with a post, or the comment a page is about.
-}
postText : List HackerNews.Types.Span -> Ui.TargetSize -> Ui.Element UiId
postText spans target =
    Ui.customText2 Sprite.Small (List.map (spanSegment Color.textColor) spans) target
        |> Ui.links (UiId.HackerNews HackerNews.Types.CommentLink)


{-| Above a post's comments: a link to the page it is about, and who posted it.
-}
aboutPost : HackerNews.Types.Post -> Ui.TargetSize -> Ui.Element UiId
aboutPost post target =
    let
        segment : String -> Sprite.Segment
        segment text =
            { text = text
            , color = Color.dimTextColor
            , font = Sprite.Sans Sprite.Regular
            , decorations = []
            , link = Nothing
            }

        about : String
        about =
            List.filterMap identity
                [ Maybe.map (\points -> plural points "point") post.points
                , Maybe.map (\author -> "by " ++ author) post.author
                , post.age
                , Just (plural post.comments "comment")
                ]
                |> String.join ", "
    in
    Ui.customText2
        Sprite.Small
        (case post.url of
            Just url ->
                [ { text = url
                  , color = Color.linkColor
                  , font = Sprite.Sans Sprite.Regular
                  , decorations = [ Sprite.Underline ]
                  , link = Just url
                  }
                , segment ("\n" ++ about)
                ]

            Nothing ->
                [ segment about ]
        )
        target
        |> Ui.links (UiId.HackerNews HackerNews.Types.CommentLink)


commentsColumn : Ui.LazyCache UiId -> List HackerNews.Types.Comment -> Ui.TargetSize -> Ui.Element UiId
commentsColumn lazyCache comments =
    Ui.column2
        commentSpacing
        (List.map (\comment -> Ui.lazy3 lazyCache commentView lazyCache comment) comments)


{-| A comment, and under it its replies if they are shown.
-}
commentView : Ui.LazyCache UiId -> HackerNews.Types.Comment -> Ui.TargetSize -> Ui.Element UiId
commentView lazyCache (HackerNews.Types.Comment comment) =
    let
        repliesButton : Ui.TargetSize -> Ui.Element UiId
        repliesButton =
            (if comment.isExpanded then
                toggleButton comment.index "[-]"

             else
                toggleButton comment.index ("[+" ++ String.fromInt comment.descendants ++ "]")
            )
                |> Ui.right { width = Units.ui toggleWidth }
                |> Ui.fixed2
    in
    if comment.isExpanded then
        Ui.column2
            commentSpacing
            [ Ui.rowFromLeftTop
                toggleSpacing
                [ repliesButton
                , \target ->
                    Ui.customText2
                        Sprite.Small
                        (commentHeader comment.author comment.date
                            ++ List.map (spanSegment (greyColor comment.grey)) comment.content
                        )
                        target
                        |> Ui.links (UiId.HackerNews HackerNews.Types.CommentLink)
                ]
            , Ui.rowFromLeft
                0
                [ Ui.fixed2 (Ui.left (Units.ui replyIndent) Ui.empty)
                , commentsColumn lazyCache comment.children
                ]
            ]

    else
        Ui.rowFromLeft
            toggleSpacing
            [ repliesButton
            , Ui.customText2 Sprite.Small (commentHeader comment.author comment.date)
            ]


{-| A link is in the link color and underlined, italics in italic.
-}
spanSegment : Color -> HackerNews.Types.Span -> Sprite.Segment
spanSegment color span =
    { text = span.text
    , color =
        case span.link of
            Just _ ->
                Color.linkColor

            Nothing ->
                color
    , font =
        if span.isItalic then
            Sprite.Sans Sprite.Italic

        else
            Sprite.Sans Sprite.Regular
    , decorations =
        case span.link of
            Just _ ->
                [ Sprite.Underline ]

            Nothing ->
                []
    , link = span.link
    }


{-| A comment's author, in bold, and the date it was written if there is one.
-}
commentHeader : String -> Maybe String -> List Sprite.Segment
commentHeader author date =
    { text = author ++ "  ", color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing }
        :: (case date of
                Just text ->
                    [ { text = text ++ "  "
                      , color = Color.dimTextColor
                      , font = Sprite.Sans Sprite.Regular
                      , decorations = []
                      , link = Nothing
                      }
                    ]

                Nothing ->
                    []
           )


{-| The color of comment text that is `grey` light on Hacker News's page: that share of
the way from black to white there, so here that share of the way from our text color to
the window's fill, so that it fades the same into our background.
-}
greyColor : Int -> Color
greyColor grey =
    let
        textInt : Int
        textInt =
            Color.toInt Color.textColor

        fill : Int
        fill =
            Color.toInt Color.fillColor

        channel : Int -> Int
        channel shift =
            let
                from =
                    modBy 256 (textInt // shift)

                to =
                    modBy 256 (fill // shift)
            in
            from + (to - from) * grey // 255
    in
    Color.rgb255 (channel 16777216) (channel 65536) (channel 256)


toggleButton : Int -> String -> Ui.Element UiId
toggleButton index label =
    Ui.monoColorText Color.dimTextColor label
        |> Ui.customButton
            { id = UiId.HackerNews (HackerNews.Types.CommentToggle index)
            , pad = Ui.noPadding
            , inFront = []
            , style = Ui.NoBorderOrFill
            , borderAndFillFocus = Ui.NoBorderOrFill
            }
