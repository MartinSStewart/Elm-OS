module Blogs exposing
    ( Blog
    , BlogState
    , BodyState(..)
    , CommentsState(..)
    , Content
    , Effect(..)
    , ListState(..)
    , Model
    , OutMsg(..)
    , Page(..)
    , PostState
    , RequestId(..)
    , SearchPart(..)
    , SearchState
    , audio
    , gotHttpRequest
    , gotPicture
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , openLink
    , requestIdToString
    , stringToRequestId
    , textInputStyle
    , view
    , windowSizes
    )

{-| The Blogs app: reads blogs on Substack and Medium, and most others that have an RSS
feed, with each post's comments under it (Substack's and Medium's).

The first page is where an address or words to search for are typed, and lists the favorite
blogs and the ones read before. A search's page lists the blogs found on Substack and Medium,
a blog's page lists its posts, and a post's page has its text and comments.

-}

import App
import Array exposing (Array)
import Blogs.Address
import Blogs.Comments
import Blogs.Medium
import Blogs.PostId
import Blogs.Rss
import Blogs.Search
import Blogs.Substack
import Blogs.Types
import Bytes exposing (Bytes)
import Color exposing (Color)
import Coord exposing (Coord)
import Effect
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import SavedPictures
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import WebViewer
import WebViewer.Page
import WebViewer.Picture
import WebViewer.Types


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The blogs read before, which the first page lists.
      saved : List Blog
    , favorites : List Blog
    , search : Maybe SearchState
    , page : Page
    , blog : Maybe BlogState
    , post : Maybe PostState

    -- Counts the blogs and posts loaded, so an answer to an older request is told apart.
    , requestCount : Int

    -- Why the address typed can't be read, on the first page.
    , message : String
    }


type alias Blog =
    { title : String, source : Blogs.Types.Source }


type Page
    = BlogsPage
    | SearchPage
    | PostsPage
    | PostPage


{-| The blog whose posts are listed. `number` is that of the request its answer is to, and
`opened` that of its first one (which keeps the list's scroll).
-}
type alias BlogState =
    { number : Int
    , opened : Int
    , source : Blogs.Types.Source
    , title : String
    , posts : List Blogs.Types.Post
    , nextCursor : Maybe String
    , state : ListState

    -- A post to open when the list is in (Medium: its text is in the list).
    , wanted : Maybe String

    -- Whether it was opened from the search's page, which back then goes to.
    , fromSearch : Bool
    }


type alias SearchState =
    { number : Int
    , query : String
    , substack : SearchPart
    , medium : SearchPart
    }


type SearchPart
    = SearchLoading
    | SearchLoaded (List Blogs.Types.Found)
    | SearchFailed String


type ListState
    = ListLoading
    | ListLoaded
    | ListFailed String


{-| The post shown. `post` is Nothing while one that was opened by its address loads.
`key` is what it was opened by (a Substack slug or a Medium id).
-}
type alias PostState =
    { number : Int
    , source : Blogs.Types.Source
    , key : String
    , post : Maybe Blogs.Types.Post
    , body : BodyState
    , comments : CommentsState
    }


type BodyState
    = BodyLoading
    | BodyLoaded Content
    | BodyFailed String


type alias Content =
    { blocks : List WebViewer.Types.Block
    , images : Array WebViewer.PageImage
    }


type CommentsState
    = CommentsLoading
    | CommentsLoaded (List Blogs.Types.Comment)
      -- Why there are none to show.
    | CommentsUnavailable String


type RequestId
    = ListRequest Int
    | MoreRequest Int
    | PostRequest Int
    | CommentsRequest Int
      -- The post's number, and the picture's place in its `images`.
    | ImageRequest Int Int
    | SearchRequest Blogs.Types.Site Int


type Effect
    = Get RequestId String
    | PostJson RequestId String String
      -- A fetched picture, to decode in a worker.
    | Decode RequestId (LargeData Bytes)


{-| What the app asks of the OS. Main does what each one says (`blogsApp`).
-}
type OutMsg
    = NoOutMsg
    | Requests (List Effect)


init : Model
init =
    { saved = []
    , favorites = []
    , search = Nothing
    , page = BlogsPage
    , blog = Nothing
    , post = Nothing
    , requestCount = 0
    , message = ""
    }


requestIdToString : RequestId -> String
requestIdToString requestId =
    case requestId of
        ListRequest number ->
            "list_" ++ String.fromInt number

        MoreRequest number ->
            "more_" ++ String.fromInt number

        PostRequest number ->
            "post_" ++ String.fromInt number

        CommentsRequest number ->
            "comments_" ++ String.fromInt number

        ImageRequest number index ->
            "image_" ++ String.fromInt number ++ "_" ++ String.fromInt index

        SearchRequest site number ->
            case site of
                Blogs.Types.SubstackSite ->
                    "searchsubstack_" ++ String.fromInt number

                Blogs.Types.MediumSite ->
                    "searchmedium_" ++ String.fromInt number


stringToRequestId : List String -> Maybe RequestId
stringToRequestId parts =
    case parts of
        [ "list", number ] ->
            String.toInt number |> Maybe.map ListRequest

        [ "more", number ] ->
            String.toInt number |> Maybe.map MoreRequest

        [ "post", number ] ->
            String.toInt number |> Maybe.map PostRequest

        [ "comments", number ] ->
            String.toInt number |> Maybe.map CommentsRequest

        [ "image", number, index ] ->
            Maybe.map2 ImageRequest (String.toInt number) (String.toInt index)

        [ "searchsubstack", number ] ->
            String.toInt number |> Maybe.map (SearchRequest Blogs.Types.SubstackSite)

        [ "searchmedium", number ] ->
            String.toInt number |> Maybe.map (SearchRequest Blogs.Types.MediumSite)

        _ ->
            Nothing


toOutMsg : ( Model, List Effect ) -> ( Model, OutMsg )
toOutMsg ( model, effects ) =
    ( model
    , if List.isEmpty effects then
        NoOutMsg

      else
        Requests effects
    )



-- EVENTS (see App.Handlers)


onAppOpen : App.Event Blogs.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


onAppClose : App.Event Blogs.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event Blogs.Types.UiId -> Blogs.Types.UiId -> Model -> ( Model, OutMsg )
onClick event uiId model =
    case uiId of
        Blogs.Types.AddressInput ->
            ( model, NoOutMsg )

        Blogs.Types.GoButton ->
            goTyped event model

        Blogs.Types.BlogsButton ->
            ( { model | page = BlogsPage }, NoOutMsg )

        Blogs.Types.PostsButton ->
            showPosts model |> toOutMsg

        Blogs.Types.RefreshButton ->
            refresh model |> toOutMsg

        Blogs.Types.MorePostsButton ->
            morePosts model |> toOutMsg

        Blogs.Types.SavedBlogButton index ->
            case List.drop index model.saved of
                blog :: _ ->
                    openBlog blog.source Nothing model |> toOutMsg

                [] ->
                    ( model, NoOutMsg )

        Blogs.Types.SavedFavoriteButton index ->
            case List.drop index model.saved of
                blog :: _ ->
                    ( toggleFavorite blog model, NoOutMsg )

                [] ->
                    ( model, NoOutMsg )

        Blogs.Types.FavoriteButton index ->
            case List.drop index model.favorites of
                blog :: _ ->
                    openBlog blog.source Nothing model |> toOutMsg

                [] ->
                    ( model, NoOutMsg )

        Blogs.Types.UnfavoriteButton index ->
            ( { model | favorites = List.take index model.favorites ++ List.drop (index + 1) model.favorites }
            , NoOutMsg
            )

        Blogs.Types.ShownFavoriteButton ->
            case shownBlog model of
                Just blog ->
                    ( toggleFavorite blog model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Blogs.Types.FoundButton site index ->
            case foundAt site index model of
                Just found ->
                    openFound found model |> toOutMsg

                Nothing ->
                    ( model, NoOutMsg )

        Blogs.Types.FoundFavoriteButton site index ->
            case foundAt site index model of
                Just found ->
                    ( toggleFavorite { title = found.title, source = found.source } model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Blogs.Types.SearchButton ->
            ( { model | page = SearchPage }, NoOutMsg )

        Blogs.Types.SearchViewport _ ->
            ( model, NoOutMsg )

        Blogs.Types.RemoveBlogButton index ->
            ( { model | saved = List.take index model.saved ++ List.drop (index + 1) model.saved }, NoOutMsg )

        Blogs.Types.PostButton index ->
            case model.blog of
                Just blog ->
                    case List.drop index blog.posts of
                        post :: _ ->
                            openListed blog.source post model |> toOutMsg

                        [] ->
                            ( model, NoOutMsg )

                Nothing ->
                    ( model, NoOutMsg )

        Blogs.Types.CommentToggle index ->
            ( { model
                | post =
                    Maybe.map
                        (\post ->
                            case post.comments of
                                CommentsLoaded comments ->
                                    { post
                                        | comments = CommentsLoaded (List.map (Blogs.Comments.toggle index) comments)
                                    }

                                CommentsLoading ->
                                    post

                                CommentsUnavailable _ ->
                                    post
                        )
                        model.post
              }
            , NoOutMsg
            )

        Blogs.Types.Link ->
            -- Main opens it (`openLink`, or else the Web viewer).
            ( model, NoOutMsg )

        Blogs.Types.BlogsViewport ->
            ( model, NoOutMsg )

        Blogs.Types.PostsViewport _ ->
            ( model, NoOutMsg )

        Blogs.Types.PostViewport _ ->
            ( model, NoOutMsg )


{-| Enter in the address box opens what is typed, Escape goes back a page, and Ctrl+R
loads the page shown again.
-}
onKey : App.Event Blogs.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if press.key == Keyboard.Escape then
        case model.page of
            BlogsPage ->
                ( model, NoOutMsg )

            SearchPage ->
                ( { model | page = BlogsPage }, NoOutMsg )

            PostsPage ->
                case model.blog of
                    Just blog ->
                        ( { model
                            | page =
                                if blog.fromSearch then
                                    SearchPage

                                else
                                    BlogsPage
                          }
                        , NoOutMsg
                        )

                    Nothing ->
                        ( { model | page = BlogsPage }, NoOutMsg )

            PostPage ->
                showPosts model |> toOutMsg

    else if event.ctrl && press.key == Keyboard.Character "r" && not press.repeat then
        refresh model |> toOutMsg

    else if event.focus == Just Blogs.Types.AddressInput && press.key == Keyboard.Enter && not event.ctrl then
        goTyped event model

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Blogs.Types.UiId -> Blogs.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Blogs.Types.UiId -> Blogs.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


addressInputId : UiId
addressInputId =
    UiId.Blogs Blogs.Types.AddressInput


goTyped : App.Event Blogs.Types.UiId -> Model -> ( Model, OutMsg )
goTyped event model =
    let
        typed : String
        typed =
            Ui.getTextInput addressInputId event |> .current |> .text
    in
    if isAddress typed then
        case Blogs.Address.parse typed of
            Just target ->
                open target model |> toOutMsg

            Nothing ->
                ( { model | message = "That isn't a blog's address." }, NoOutMsg )

    else if String.isEmpty (String.trim typed) then
        ( model, NoOutMsg )

    else
        search (String.trim typed) model |> toOutMsg


{-| Whether what was typed is a blog's address, and not words to search for.
-}
isAddress : String -> Bool
isAddress typed =
    let
        trimmed : String
        trimmed =
            String.trim typed
    in
    not (String.contains " " trimmed)
        && (String.contains "." trimmed || String.contains "/" trimmed || String.startsWith "@" trimmed)


search : String -> Model -> ( Model, List Effect )
search query model =
    let
        number : Int
        number =
            model.requestCount + 1
    in
    ( { model
        | page = SearchPage
        , requestCount = number
        , message = ""
        , search = Just { number = number, query = query, substack = SearchLoading, medium = SearchLoading }
      }
    , [ Get (SearchRequest Blogs.Types.SubstackSite number) (Blogs.Search.substackUrl query)
      , PostJson (SearchRequest Blogs.Types.MediumSite number) Blogs.Search.mediumUrl (Blogs.Search.mediumQuery query)
      ]
    )


foundAt : Blogs.Types.Site -> Int -> Model -> Maybe Blogs.Types.Found
foundAt site index model =
    case model.search of
        Just state ->
            let
                part : SearchPart
                part =
                    case site of
                        Blogs.Types.SubstackSite ->
                            state.substack

                        Blogs.Types.MediumSite ->
                            state.medium
            in
            case part of
                SearchLoaded found ->
                    List.drop index found |> List.head

                SearchLoading ->
                    Nothing

                SearchFailed _ ->
                    Nothing

        Nothing ->
            Nothing


openFound : Blogs.Types.Found -> Model -> ( Model, List Effect )
openFound found model =
    let
        ( opened, effects ) =
            openBlog found.source Nothing model
    in
    ( { opened
        | blog =
            Maybe.map (\blog -> { blog | title = found.title, fromSearch = True }) opened.blog
      }
    , effects
    )


isFavorite : Blogs.Types.Source -> Model -> Bool
isFavorite source model =
    List.any (\blog -> blog.source == source) model.favorites


toggleFavorite : Blog -> Model -> Model
toggleFavorite blog model =
    if isFavorite blog.source model then
        { model | favorites = List.filter (\other -> other.source /= blog.source) model.favorites }

    else
        { model | favorites = model.favorites ++ [ blog ] }


{-| The blog whose posts, or one of whose posts, is shown.
-}
shownBlog : Model -> Maybe Blog
shownBlog model =
    let
        listed : Maybe Blog
        listed =
            Maybe.map (\blog -> { title = blog.title, source = blog.source }) model.blog
    in
    case model.page of
        BlogsPage ->
            Nothing

        SearchPage ->
            Nothing

        PostsPage ->
            listed

        PostPage ->
            case model.post of
                Just post ->
                    case model.blog of
                        Just blog ->
                            if blog.source == post.source then
                                listed

                            else
                                Just { title = savedTitle post.source model, source = post.source }

                        Nothing ->
                            Just { title = savedTitle post.source model, source = post.source }

                Nothing ->
                    Nothing


{-| A link pressed in a post or a comment: if it is to a post on Substack or on a blog read
before, this app opens it, and otherwise it is left to the Web viewer.
-}
openLink : String -> Model -> Maybe ( Model, OutMsg )
openLink url model =
    case Blogs.Address.parse url of
        Just (Blogs.Address.OpenPost source key) ->
            let
                isKnown : Bool
                isKnown =
                    List.any (\blog -> blog.source == source) (model.favorites ++ model.saved)
                        || (case source of
                                Blogs.Types.Substack host ->
                                    String.endsWith ".substack.com" host

                                Blogs.Types.Feed _ ->
                                    False
                           )
            in
            if isKnown then
                Just (open (Blogs.Address.OpenPost source key) model |> toOutMsg)

            else
                Nothing

        Just (Blogs.Address.OpenBlog _) ->
            Nothing

        Nothing ->
            Nothing



-- UPDATE


open : Blogs.Address.Target -> Model -> ( Model, List Effect )
open target model =
    case target of
        Blogs.Address.OpenBlog source ->
            openBlog source Nothing model

        Blogs.Address.OpenPost source key ->
            case source of
                Blogs.Types.Substack host ->
                    let
                        number : Int
                        number =
                            model.requestCount + 1
                    in
                    ( { model
                        | page = PostPage
                        , requestCount = number
                        , message = ""
                        , post =
                            Just
                                { number = number
                                , source = source
                                , key = key
                                , post = Nothing
                                , body = BodyLoading
                                , comments = CommentsLoading
                                }
                      }
                    , [ Get (PostRequest number) (Blogs.Substack.postUrl host key) ]
                    )

                Blogs.Types.Feed _ ->
                    openBlog source (Just key) model


openBlog : Blogs.Types.Source -> Maybe String -> Model -> ( Model, List Effect )
openBlog source wanted model =
    let
        number : Int
        number =
            model.requestCount + 1

        -- What is listed already stays while it loads again.
        ( shown, opened, ( title, fromSearch ) ) =
            case model.blog of
                Just blog ->
                    if blog.source == source then
                        ( blog.posts, blog.opened, ( blog.title, blog.fromSearch ) )

                    else
                        ( [], number, ( savedTitle source model, False ) )

                Nothing ->
                    ( [], number, ( savedTitle source model, False ) )

        blogState : BlogState
        blogState =
            { number = number
            , opened = opened
            , source = source
            , title = title
            , posts = shown
            , nextCursor = Nothing
            , state = ListLoading
            , wanted = wanted
            , fromSearch = fromSearch
            }
    in
    ( { model | page = PostsPage, blog = Just blogState, requestCount = number, message = "" }
    , [ listEffect (ListRequest number) source Nothing ]
    )


listEffect : RequestId -> Blogs.Types.Source -> Maybe String -> Effect
listEffect requestId source cursor =
    case source of
        Blogs.Types.Substack host ->
            Get requestId (Blogs.Substack.archiveUrl host cursor)

        Blogs.Types.Feed url ->
            Get requestId url


savedTitle : Blogs.Types.Source -> Model -> String
savedTitle source model =
    case List.filter (\blog -> blog.source == source) (model.favorites ++ model.saved) of
        blog :: _ ->
            blog.title

        [] ->
            case source of
                Blogs.Types.Substack host ->
                    withoutWww host

                Blogs.Types.Feed url ->
                    url


withoutWww : String -> String
withoutWww host =
    if String.startsWith "www." host then
        String.dropLeft 4 host

    else
        host


remember : Blogs.Types.Source -> String -> List Blog -> List Blog
remember source title saved =
    if List.any (\blog -> blog.source == source) saved then
        saved

    else
        saved ++ [ { title = title, source = source } ]


{-| Back from a post to its blog's posts, which are loaded if a link led to the post.
-}
showPosts : Model -> ( Model, List Effect )
showPosts model =
    case model.post of
        Just post ->
            case model.blog of
                Just blog ->
                    if blog.source == post.source then
                        ( { model | page = PostsPage }, [] )

                    else
                        openBlog post.source Nothing model

                Nothing ->
                    openBlog post.source Nothing model

        Nothing ->
            ( { model | page = BlogsPage }, [] )


refresh : Model -> ( Model, List Effect )
refresh model =
    case model.page of
        BlogsPage ->
            ( model, [] )

        SearchPage ->
            case model.search of
                Just state ->
                    search state.query model

                Nothing ->
                    ( model, [] )

        PostsPage ->
            case model.blog of
                Just blog ->
                    openBlog blog.source Nothing model

                Nothing ->
                    ( model, [] )

        PostPage ->
            case model.post of
                Just post ->
                    case post.source of
                        Blogs.Types.Substack _ ->
                            open (Blogs.Address.OpenPost post.source post.key) model

                        Blogs.Types.Feed _ ->
                            openBlog post.source (Just post.key) model

                Nothing ->
                    ( model, [] )


morePosts : Model -> ( Model, List Effect )
morePosts model =
    case model.blog of
        Just blog ->
            case ( blog.nextCursor, blog.state ) of
                ( Just cursor, ListLoaded ) ->
                    ( { model | blog = Just { blog | state = ListLoading } }
                    , [ listEffect (MoreRequest blog.number) blog.source (Just cursor) ]
                    )

                _ ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


{-| Opens a post of the list. A feed's has its text already.
-}
openListed : Blogs.Types.Source -> Blogs.Types.Post -> Model -> ( Model, List Effect )
openListed source post model =
    let
        number : Int
        number =
            model.requestCount + 1

        key : String
        key =
            case source of
                Blogs.Types.Substack _ ->
                    post.slug

                Blogs.Types.Feed _ ->
                    Blogs.PostId.toString post.id

        postState : BodyState -> CommentsState -> PostState
        postState body comments =
            { number = number
            , source = source
            , key = key
            , post = Just post
            , body = body
            , comments = comments
            }

        -- The one opened last is shown as it was.
        isShownAlready : Bool
        isShownAlready =
            case model.post of
                Just shown ->
                    shown.source == source && Maybe.map .url shown.post == Just post.url

                Nothing ->
                    False

        opened : PostState -> Model
        opened state =
            { model | page = PostPage, post = Just state, requestCount = number }
    in
    if isShownAlready then
        ( { model | page = PostPage }, [] )

    else
        case source of
            Blogs.Types.Substack host ->
                ( opened (postState BodyLoading CommentsLoading)
                , [ Get (PostRequest number) (Blogs.Substack.postUrl host key)
                  , Get (CommentsRequest number) (Blogs.Substack.commentsUrl host post.id)
                  ]
                )

            Blogs.Types.Feed _ ->
                let
                    ( content, pictures ) =
                        readPost number post
                in
                if String.isEmpty (Blogs.PostId.toString post.id) then
                    ( opened
                        (postState
                            (BodyLoaded content)
                            (CommentsUnavailable "Comments aren't shown for this blog, only for Substack and Medium.")
                        )
                    , pictures
                    )

                else
                    ( opened (postState (BodyLoaded content) CommentsLoading)
                    , PostJson (CommentsRequest number) Blogs.Medium.graphqlUrl (Blogs.Medium.commentsQuery post.id)
                        :: pictures
                    )


{-| A post's text as blocks, and the requests for its pictures.
-}
readPost : Int -> Blogs.Types.Post -> ( Content, List Effect )
readPost number post =
    let
        contents : WebViewer.Page.Contents
        contents =
            WebViewer.Page.read post.url (prepare post.html)

        images : List WebViewer.PageImage
        images =
            List.map (\( src, alt ) -> { url = src, alt = alt, state = WebViewer.ImageLoading }) contents.images
    in
    ( { blocks = contents.blocks, images = Array.fromList images }
    , List.indexedMap (\index image -> ( index, image.url )) images
        |> List.foldl
            (\( index, url ) ( seen, fetches ) ->
                if List.member url seen then
                    ( seen, fetches )

                else
                    ( url :: seen, Get (ImageRequest number index) url :: fetches )
            )
            ( [], [] )
        |> Tuple.second
        |> List.reverse
    )


{-| A post's HTML made ready to read: Substack's pictures asked for smaller, and without
Medium's picture that counts views.
-}
prepare : String -> String
prepare html =
    let
        withoutCounter : String
        withoutCounter =
            case String.split "<img src=\"https://medium.com/_/stat" html of
                first :: rest ->
                    first
                        ++ String.concat
                            (List.map
                                (\part ->
                                    case String.indexes ">" part of
                                        end :: _ ->
                                            String.dropLeft (end + 1) part

                                        [] ->
                                            ""
                                )
                                rest
                            )

                [] ->
                    html
    in
    withoutCounter
        |> String.replace ",w_1456," ",w_800,"


gotHttpRequest : RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotHttpRequest requestId result model =
    case requestId of
        ListRequest number ->
            updateBlog number (gotList result) model

        MoreRequest number ->
            updateBlog number (gotMore result) model

        PostRequest number ->
            updatePost number (gotPost result) model

        CommentsRequest number ->
            updatePost number (gotComments result) model

        ImageRequest number index ->
            case textOrBytes result of
                Ok body ->
                    ( model, [ Decode requestId body ] )

                Err error ->
                    updatePost
                        number
                        (\post state ->
                            ( { post | body = setImage index (WebViewer.ImageFailed error) post.body }, state, [] )
                        )
                        model

        SearchRequest site number ->
            case model.search of
                Just state ->
                    if state.number == number then
                        ( { model | search = Just (gotSearch site result state) }, [] )

                    else
                        ( model, [] )

                Nothing ->
                    ( model, [] )


gotSearch : Blogs.Types.Site -> Result Effect.HttpError Effect.HttpResponse -> SearchState -> SearchState
gotSearch site result state =
    let
        part : Json.Decode.Decoder (List Blogs.Types.Found) -> SearchPart
        part decoder =
            case json decoder result of
                Ok found ->
                    SearchLoaded found

                Err error ->
                    SearchFailed error
    in
    case site of
        Blogs.Types.SubstackSite ->
            { state | substack = part Blogs.Search.decodeSubstack }

        Blogs.Types.MediumSite ->
            { state | medium = part Blogs.Search.decodeMedium }


updateBlog : Int -> (BlogState -> Model -> ( Model, List Effect )) -> Model -> ( Model, List Effect )
updateBlog number change model =
    case model.blog of
        Just blog ->
            if blog.number == number then
                change blog model

            else
                ( model, [] )

        Nothing ->
            ( model, [] )


updatePost : Int -> (PostState -> Model -> ( PostState, Model, List Effect )) -> Model -> ( Model, List Effect )
updatePost number change model =
    case model.post of
        Just post ->
            if post.number == number then
                let
                    ( post2, model2, effects ) =
                        change post model
                in
                ( { model2 | post = Just post2 }, effects )

            else
                ( model, [] )

        Nothing ->
            ( model, [] )


{-| The body of a 2xx answer, or why there is none.
-}
textOrBytes : Result Effect.HttpError Effect.HttpResponse -> Result String (LargeData Bytes)
textOrBytes result =
    case result of
        Ok response ->
            if response.status >= 200 && response.status < 300 then
                Ok response.body

            else if response.status == 403 then
                Err "The site refused the request (403). Its protection against bots blocks some networks."

            else
                Err ("The server answered " ++ String.fromInt response.status)

        Err error ->
            Err (Effect.httpErrorToString error)


text : Result Effect.HttpError Effect.HttpResponse -> Result String String
text result =
    textOrBytes result
        |> Result.andThen (\body -> Effect.bodyToString body |> Result.fromMaybe "The answer isn't text.")


json : Json.Decode.Decoder a -> Result Effect.HttpError Effect.HttpResponse -> Result String a
json decoder result =
    text result
        |> Result.andThen
            (\body ->
                Json.Decode.decodeString decoder body
                    |> Result.mapError (\_ -> "The answer couldn't be read.")
            )


type alias PostList =
    { title : String, posts : List Blogs.Types.Post, nextCursor : Maybe String }


postList : BlogState -> Result Effect.HttpError Effect.HttpResponse -> Result String PostList
postList blog result =
    case blog.source of
        Blogs.Types.Substack _ ->
            json Blogs.Substack.decodeArchive result
                |> Result.map (\page -> { title = blog.title, posts = page.posts, nextCursor = page.nextCursor })

        Blogs.Types.Feed _ ->
            text result
                |> Result.andThen
                    (\body -> Blogs.Rss.parse body |> Result.fromMaybe "There is no feed of posts there.")
                |> Result.map (\feed -> { title = feed.title, posts = feed.posts, nextCursor = Nothing })


gotList : Result Effect.HttpError Effect.HttpResponse -> BlogState -> Model -> ( Model, List Effect )
gotList result blog model =
    case postList blog result of
        Ok list ->
            let
                model2 : Model
                model2 =
                    { model
                        | blog =
                            Just
                                { blog
                                    | title = list.title
                                    , posts = list.posts
                                    , nextCursor = list.nextCursor
                                    , state = ListLoaded
                                    , wanted = Nothing
                                }
                        , saved = remember blog.source list.title model.saved
                    }
            in
            case blog.wanted of
                Just id ->
                    case List.filter (\post -> Blogs.PostId.toString post.id == id) list.posts of
                        post :: _ ->
                            openListed blog.source post { model2 | post = Nothing }

                        [] ->
                            ( { model2
                                | blog =
                                    Maybe.map
                                        (\shown ->
                                            { shown
                                                | state =
                                                    ListFailed
                                                        "That post isn't among the newest, which is all the feed has."
                                            }
                                        )
                                        model2.blog
                              }
                            , []
                            )

                Nothing ->
                    ( model2, [] )

        Err error ->
            case blog.source of
                -- Not on Substack after all: try the feed most other blogs have.
                Blogs.Types.Substack host ->
                    let
                        source : Blogs.Types.Source
                        source =
                            Blogs.Types.Feed ("https://" ++ withoutWww host ++ "/feed")
                    in
                    ( { model | blog = Just { blog | source = source, title = savedTitle source model } }
                    , [ listEffect (ListRequest blog.number) source Nothing ]
                    )

                Blogs.Types.Feed _ ->
                    ( { model | blog = Just { blog | state = ListFailed error } }, [] )


gotMore : Result Effect.HttpError Effect.HttpResponse -> BlogState -> Model -> ( Model, List Effect )
gotMore result blog model =
    ( { model
        | blog =
            Just
                (case postList blog result of
                    Ok list ->
                        { blog | posts = blog.posts ++ list.posts, nextCursor = list.nextCursor, state = ListLoaded }

                    Err error ->
                        { blog | state = ListFailed error }
                )
      }
    , []
    )


gotPost : Result Effect.HttpError Effect.HttpResponse -> PostState -> Model -> ( PostState, Model, List Effect )
gotPost result state model =
    case json Blogs.Substack.decodePost result of
        Ok post ->
            let
                ( content, pictures ) =
                    readPost state.number post

                -- Opened by its address, the comments couldn't be asked for before the
                -- post's number was known.
                comments : List Effect
                comments =
                    case ( state.post, state.source ) of
                        ( Nothing, Blogs.Types.Substack host ) ->
                            [ Get (CommentsRequest state.number) (Blogs.Substack.commentsUrl host post.id) ]

                        _ ->
                            []
            in
            ( { state | post = Just post, body = BodyLoaded content }
            , { model | saved = remember state.source (savedTitle state.source model) model.saved }
            , comments ++ pictures
            )

        Err error ->
            ( { state
                | body = BodyFailed error
                , comments =
                    case state.post of
                        Nothing ->
                            CommentsUnavailable ""

                        Just _ ->
                            state.comments
              }
            , model
            , []
            )


gotComments : Result Effect.HttpError Effect.HttpResponse -> PostState -> Model -> ( PostState, Model, List Effect )
gotComments result state model =
    let
        comments : Result String (List Blogs.Types.Comment)
        comments =
            case state.source of
                Blogs.Types.Substack _ ->
                    json Blogs.Substack.decodeComments result

                Blogs.Types.Feed _ ->
                    json Blogs.Medium.decodeComments result
    in
    ( { state
        | comments =
            case comments of
                Ok list ->
                    CommentsLoaded list

                Err error ->
                    CommentsUnavailable ("Couldn't load the comments. " ++ error)
      }
    , model
    , []
    )


{-| A worker's answer to a `Decode`: the picture, or why it couldn't be decoded.
-}
gotPicture : RequestId -> Result String WebViewer.Picture.Picture -> Model -> Model
gotPicture requestId result model =
    case requestId of
        ImageRequest number index ->
            updatePost
                number
                (\post state ->
                    ( { post
                        | body =
                            setImage
                                index
                                (case result of
                                    Ok picture ->
                                        WebViewer.ImageLoaded (WebViewer.Picture.store picture)

                                    Err error ->
                                        WebViewer.ImageFailed error
                                )
                                post.body
                      }
                    , state
                    , []
                    )
                )
                model
                |> Tuple.first

        ListRequest _ ->
            model

        MoreRequest _ ->
            model

        PostRequest _ ->
            model

        CommentsRequest _ ->
            model

        SearchRequest _ _ ->
            model


{-| Sets the state of the picture at `index`, and of every other one from the same address
(which was fetched once).
-}
setImage : Int -> WebViewer.ImageState -> BodyState -> BodyState
setImage index state body =
    case body of
        BodyLoaded content ->
            case Array.get index content.images of
                Just image ->
                    BodyLoaded
                        { content
                            | images =
                                Array.map
                                    (\other ->
                                        if other.url == image.url then
                                            { other | state = state }

                                        else
                                            other
                                    )
                                    content.images
                        }

                Nothing ->
                    body

        BodyLoading ->
            body

        BodyFailed _ ->
            body



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen, Layout.EighthScreen ]


{-| Only room for the window's border: what is in it goes to the screen's edge.
-}
windowPadding : Int
windowPadding =
    1


gap : Int
gap =
    8


goButtonWidth : Int
goButtonWidth =
    40


textInputStyle : Coord Units.UiPixels -> TextInput.Style
textInputStyle windowSize =
    { font = Sprite.Sans Sprite.Regular
    , fontSize = Sprite.Small
    , width = Units.ui (max 100 (Coord.xRaw windowSize - 2 * windowPadding - goButtonWidth - gap - 8))
    , masked = False
    }


view : Ui.LazyCache UiId -> SavedPictures.Model -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view lazyCache savedPictures windowSize model =
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (case model.page of
            BlogsPage ->
                blogsView windowSize model

            SearchPage ->
                case model.search of
                    Just state ->
                        searchView model state

                    Nothing ->
                        blogsView windowSize model

            PostsPage ->
                case model.blog of
                    Just blog ->
                        postsView (isFavorite blog.source model) blog

                    Nothing ->
                        blogsView windowSize model

            PostPage ->
                case model.post of
                    Just post ->
                        postView lazyCache
                            savedPictures
                            (shownBlog model
                                |> Maybe.map (\blog -> isFavorite blog.source model)
                                |> Maybe.withDefault False
                            )
                            post

                    Nothing ->
                        blogsView windowSize model
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


button : Blogs.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
button id label =
    Ui.button2 { id = UiId.Blogs id, pad = Ui.padXY 6 0 } (Ui.text2 label)


header : List (Ui.TargetSize -> Ui.Element UiId) -> String -> Ui.TargetSize -> Ui.Element UiId
header buttons title =
    Ui.rowFromLeft
        gap
        (buttons ++ [ Ui.ellipsisText2 { color = Color.textColor, font = Sprite.Sans Sprite.Bold } title ])


blogsView : Coord Units.UiPixels -> Model -> Ui.TargetSize -> Ui.Element UiId
blogsView windowSize model =
    Ui.columnFromTop
        gap
        [ header [] "Blogs"
        , Ui.rowFromLeft
            gap
            [ Ui.fixed2 (Ui.textInput { id = addressInputId, style = textInputStyle windowSize, isValid = True })
            , \_ -> Ui.button { id = UiId.Blogs Blogs.Types.GoButton, pad = Ui.padXY 6 0 } (Ui.text "Go")
            ]
        , Ui.viewport2
            (UiId.Blogs Blogs.Types.BlogsViewport)
            (Ui.column2
                gap
                ((if String.isEmpty model.message then
                    []

                  else
                    [ Ui.colorText2 Color.errorColor model.message ]
                 )
                    ++ (if List.isEmpty model.saved && List.isEmpty model.favorites then
                            [ dimText
                                "Type words to search Substack and Medium, or the address of a blog or a post: astralcodexten.com, name.substack.com, medium.com/@name, or any blog with an RSS feed. Blogs you read are listed here."
                            ]

                        else
                            savedRows model
                       )
                )
            )
        ]


{-| The favorite blogs, then the other ones read before.
-}
savedRows : Model -> List (Ui.TargetSize -> Ui.Element UiId)
savedRows model =
    let
        others : List (Ui.TargetSize -> Ui.Element UiId)
        others =
            List.indexedMap Tuple.pair model.saved
                |> List.filter (\( _, blog ) -> not (isFavorite blog.source model))
                |> List.map
                    (\( index, blog ) ->
                        Ui.rowFromRight
                            gap
                            [ button (Blogs.Types.SavedBlogButton index) blog.title
                            , button (Blogs.Types.SavedFavoriteButton index) "Favorite"
                            , button (Blogs.Types.RemoveBlogButton index) "Remove"
                            ]
                    )
    in
    (if List.isEmpty model.favorites then
        []

     else
        dimText "Favorites"
            :: List.indexedMap
                (\index blog ->
                    Ui.rowFromRight
                        gap
                        [ button (Blogs.Types.FavoriteButton index) blog.title
                        , button (Blogs.Types.UnfavoriteButton index) "Unfavorite"
                        ]
                )
                model.favorites
    )
        ++ (if List.isEmpty others then
                []

            else
                dimText "Read before" :: others
           )


searchView : Model -> SearchState -> Ui.TargetSize -> Ui.Element UiId
searchView model state =
    Ui.columnFromTop
        gap
        [ header
            [ button Blogs.Types.BlogsButton "< Blogs", button Blogs.Types.RefreshButton "Refresh" ]
            ("Search: " ++ state.query)
        , Ui.viewport2
            (UiId.Blogs (Blogs.Types.SearchViewport state.number))
            (Ui.column2
                gap
                (dimText "Substack"
                    :: foundRows model Blogs.Types.SubstackSite state.substack
                    ++ (dimText "Medium" :: foundRows model Blogs.Types.MediumSite state.medium)
                )
            )
        ]


foundRows : Model -> Blogs.Types.Site -> SearchPart -> List (Ui.TargetSize -> Ui.Element UiId)
foundRows model site part =
    case part of
        SearchLoading ->
            [ dimText "Searching..." ]

        SearchFailed error ->
            [ Ui.customText2 Sprite.Small [ plain Color.errorColor Sprite.Regular error ] ]

        SearchLoaded [] ->
            [ dimText "No blogs found." ]

        SearchLoaded found ->
            List.indexedMap
                (\index blog ->
                    Ui.rowFromRight
                        gap
                        [ titledRow (Blogs.Types.FoundButton site index) blog.title blog.about
                        , button
                            (Blogs.Types.FoundFavoriteButton site index)
                            (favoriteLabel (isFavorite blog.source model))
                        ]
                )
                found


favoriteLabel : Bool -> String
favoriteLabel favorite =
    if favorite then
        "Unfavorite"

    else
        "Favorite"


dimText : String -> Ui.TargetSize -> Ui.Element UiId
dimText string =
    Ui.customText2 Sprite.Small [ plain Color.dimTextColor Sprite.Regular string ]


plain : Color -> Sprite.Style -> String -> Sprite.Segment
plain color style string =
    { text = string, color = color, font = Sprite.Sans style, decorations = [], link = Nothing }


postsView : Bool -> BlogState -> Ui.TargetSize -> Ui.Element UiId
postsView favorite blog =
    Ui.columnFromTop
        gap
        [ header
            ((if blog.fromSearch then
                [ button Blogs.Types.SearchButton "< Search" ]

              else
                []
             )
                ++ [ button Blogs.Types.BlogsButton "< Blogs"
                   , button Blogs.Types.RefreshButton "Refresh"
                   , button Blogs.Types.ShownFavoriteButton (favoriteLabel favorite)
                   ]
            )
            blog.title
        , Ui.viewport2
            (UiId.Blogs (Blogs.Types.PostsViewport blog.opened))
            (Ui.column2
                0
                (List.indexedMap postRow blog.posts
                    ++ [ case blog.state of
                            ListLoading ->
                                dimText "Loading..."

                            ListFailed error ->
                                Ui.customText2 Sprite.Small [ plain Color.errorColor Sprite.Regular error ]

                            ListLoaded ->
                                case blog.nextCursor of
                                    Just _ ->
                                        Ui.rowFromLeft
                                            0
                                            [ button Blogs.Types.MorePostsButton "More posts", Ui.fixed2 Ui.empty ]

                                    Nothing ->
                                        Ui.fixed2 Ui.empty
                       ]
                )
            )
        ]


{-| A post's row: its title, and under it when it was posted and what people made of it.
-}
postRow : Int -> Blogs.Types.Post -> Ui.TargetSize -> Ui.Element UiId
postRow index post =
    titledRow (Blogs.Types.PostButton index) post.title (aboutText post)


{-| A button of a title with a dim line under it.
-}
titledRow : Blogs.Types.UiId -> String -> String -> Ui.TargetSize -> Ui.Element UiId
titledRow id title under =
    Ui.customButton2
        { id = UiId.Blogs id
        , pad = Ui.padXY 0 4
        , inFront = []
        , style = Ui.NoBorderOrFill
        , borderAndFillFocus = Ui.BorderOnly { borderWidth = 2, borderColor = Color.highlightColor }
        }
        (Ui.customText2
            Sprite.Small
            [ plain Color.textColor Sprite.Bold title
            , plain Color.dimTextColor Sprite.Regular ("\n" ++ under)
            ]
        )


{-| `1 like`, `2 likes`.
-}
counted : String -> Int -> String
counted thing number =
    String.fromInt number
        ++ " "
        ++ thing
        ++ (if number == 1 then
                ""

            else
                "s"
           )


aboutText : Blogs.Types.Post -> String
aboutText post =
    List.filterMap identity
        [ if String.isEmpty post.date then
            Nothing

          else
            Just post.date
        , if String.isEmpty post.author then
            Nothing

          else
            Just post.author
        , Maybe.map (counted "like") post.likes
        , Maybe.map (counted "comment") post.comments
        , if post.isPaid then
            Just "for paid subscribers"

          else
            Nothing
        ]
        |> String.join ", "


postView : Ui.LazyCache UiId -> SavedPictures.Model -> Bool -> PostState -> Ui.TargetSize -> Ui.Element UiId
postView lazyCache savedPictures favorite state =
    let
        title : String
        title =
            Maybe.map .title state.post |> Maybe.withDefault ""
    in
    Ui.columnFromTop
        gap
        [ header
            [ button Blogs.Types.PostsButton "< Posts"
            , button Blogs.Types.RefreshButton "Refresh"
            , button Blogs.Types.ShownFavoriteButton (favoriteLabel favorite)
            ]
            title
        , Ui.viewport2
            (UiId.Blogs (Blogs.Types.PostViewport state.number))
            (Ui.column2
                gap
                ((case state.post of
                    Just post ->
                        [ aboutPost post ]

                    Nothing ->
                        []
                 )
                    ++ [ case state.body of
                            BodyLoading ->
                                dimText "Loading..."

                            BodyFailed error ->
                                Ui.customText2 Sprite.Small [ plain Color.errorColor Sprite.Regular error ]

                            BodyLoaded content ->
                                Ui.column2
                                    0
                                    (List.map (viewBlock lazyCache savedPictures content.images) content.blocks)
                       ]
                    ++ (case state.post of
                            Just post ->
                                if post.isPaid then
                                    [ dimText "The rest of this post is for paid subscribers." ]

                                else
                                    []

                            Nothing ->
                                []
                       )
                    ++ [ Ui.customText2 Sprite.Big [ plain Color.textColor Sprite.Bold "Comments" ]
                       , case state.comments of
                            CommentsLoading ->
                                dimText "Loading comments..."

                            CommentsUnavailable why ->
                                dimText why

                            CommentsLoaded [] ->
                                dimText "No comments yet."

                            CommentsLoaded comments ->
                                commentsColumn lazyCache comments
                       ]
                )
            )
        ]


{-| Above a post's text: its title, who wrote it and when, and a link to its page.
-}
aboutPost : Blogs.Types.Post -> Ui.TargetSize -> Ui.Element UiId
aboutPost post =
    Ui.column2
        4
        [ Ui.customText2 Sprite.Big [ plain Color.textColor Sprite.Bold post.title ]
        , \target ->
            Ui.customText2
                Sprite.Small
                ((if String.isEmpty post.subtitle then
                    []

                  else
                    [ plain Color.dimTextColor Sprite.Italic (post.subtitle ++ "\n") ]
                 )
                    ++ [ plain Color.dimTextColor Sprite.Regular (aboutText post ++ "  ")
                       , { text = "Original page"
                         , color = Color.linkColor
                         , font = Sprite.Sans Sprite.Regular
                         , decorations = [ Sprite.Underline ]
                         , link = Just post.url
                         }
                       ]
                )
                target
                |> Ui.links (UiId.Blogs Blogs.Types.Link)
        ]


viewBlock :
    Ui.LazyCache UiId
    -> SavedPictures.Model
    -> Array WebViewer.PageImage
    -> WebViewer.Types.Block
    -> Ui.TargetSize
    -> Ui.Element UiId
viewBlock lazyCache savedPictures images block =
    case block of
        WebViewer.Types.TextBlock textBlock ->
            Ui.lazy2 lazyCache blockText textBlock

        WebViewer.Types.ImageBlock index ->
            case Array.get index images of
                Just image ->
                    if WebViewer.isShown image then
                        \target ->
                            Ui.el2
                                { pad = { left = 0, right = 0, top = gap, bottom = 0 }, style = Ui.NoBorderOrFill }
                                (\inside -> WebViewer.viewImage savedPictures (Maybe.withDefault 0 inside.width) image)
                                target

                    else
                        Ui.fixed2 Ui.empty

                Nothing ->
                    Ui.fixed2 Ui.empty


blockText :
    { kind : WebViewer.Types.Kind, spaceBefore : Bool, spans : List WebViewer.Types.Span }
    -> Ui.TargetSize
    -> Ui.Element UiId
blockText textBlock =
    WebViewer.textBlock (UiId.Blogs Blogs.Types.Link) textBlock


commentsColumn : Ui.LazyCache UiId -> List Blogs.Types.Comment -> Ui.TargetSize -> Ui.Element UiId
commentsColumn lazyCache comments =
    Ui.column2
        gap
        (List.map (\comment -> Ui.lazy3 lazyCache commentView lazyCache comment) comments)


{-| Room for the button that shows or hides a comment's replies, left of its text.
-}
toggleWidth : Int
toggleWidth =
    Sprite.textSize Sprite.Small Sprite.Mono "[+000]" |> Coord.xRaw


{-| A comment, and under it its replies if they are shown.
-}
commentView : Ui.LazyCache UiId -> Blogs.Types.Comment -> Ui.TargetSize -> Ui.Element UiId
commentView lazyCache (Blogs.Types.Comment comment) =
    let
        heading : List Sprite.Segment
        heading =
            [ plain Color.textColor Sprite.Bold (comment.author ++ "  ")
            , plain Color.dimTextColor
                Sprite.Regular
                (comment.date
                    ++ (if comment.likes > 0 then
                            "  " ++ counted "like" comment.likes

                        else
                            ""
                       )
                )
            ]

        toggle : Ui.TargetSize -> Ui.Element UiId
        toggle =
            Ui.monoColorText
                Color.dimTextColor
                (if List.isEmpty comment.children then
                    ""

                 else if comment.isExpanded then
                    "[-]"

                 else
                    "[+" ++ String.fromInt comment.descendants ++ "]"
                )
                |> Ui.customButton
                    { id = UiId.Blogs (Blogs.Types.CommentToggle comment.index)
                    , pad = Ui.noPadding
                    , inFront = []
                    , style = Ui.NoBorderOrFill
                    , borderAndFillFocus = Ui.NoBorderOrFill
                    }
                |> Ui.right { width = Units.ui toggleWidth }
                |> Ui.fixed2

        row : List Sprite.Segment -> Ui.TargetSize -> Ui.Element UiId
        row segments =
            Ui.rowFromLeftTop
                4
                [ toggle
                , \target -> Ui.customText2 Sprite.Small segments target |> Ui.links (UiId.Blogs Blogs.Types.Link)
                ]
    in
    if comment.isExpanded then
        Ui.column2
            gap
            [ row (heading ++ plain Color.textColor Sprite.Regular "\n" :: List.map spanSegment comment.content)
            , Ui.rowFromLeft
                0
                [ Ui.fixed2
                    (Ui.left
                        (Units.ui
                            (if comment.indentsReplies then
                                16

                             else
                                0
                            )
                        )
                        Ui.empty
                    )
                , commentsColumn lazyCache comment.children
                ]
            ]

    else
        row heading


spanSegment : WebViewer.Types.Span -> Sprite.Segment
spanSegment span =
    case span.link of
        Just _ ->
            { text = span.text
            , color = Color.linkColor
            , font = Sprite.Sans Sprite.Regular
            , decorations = [ Sprite.Underline ]
            , link = span.link
            }

        Nothing ->
            plain Color.textColor Sprite.Regular span.text
