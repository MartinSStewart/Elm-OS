module Reddit exposing
    ( Effect(..)
    , Model
    , OutMsg(..)
    , PictureEntry
    , PictureState
    , RequestId(..)
    , Visit
    , Waiting
    , audio
    , cookieFilesId
    , cookieStyle
    , gotFiles
    , gotHttpRequest
    , gotPicture
    , init
    , mediaListed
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

{-| The Reddit app: reads Reddit as the person logged in to it.

Reddit answers nothing without a login, and its login page is made for browsers only, so
the app is given the `reddit_session` cookie of a browser that is logged in: typed in, or
read from `reddit-cookie.txt` on a USB stick. It is kept in the Model as it is.

-}

import App
import Array
import Bytes exposing (Bytes)
import Clock
import Color exposing (Color)
import Coord exposing (Coord)
import Effect
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import Reddit.Api
import Reddit.CommentId
import Reddit.PostId
import Reddit.Types
import SavedPictures
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Sprite
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units
import WebViewer
import WebViewer.Picture
import WebViewer.Types


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- The `reddit_session` cookie's value, once one has been given.
      cookie : Maybe String

    -- Who the cookie belongs to, once Reddit has said.
    , name : Maybe String
    , visit : Visit

    -- The screens Back goes to, the nearest first.
    , back : List Visit

    -- The pictures of these screens, by their addresses.
    , pictures : SeqDict String PictureEntry

    -- Counts the screens, requests and pictures, which tells them apart.
    , counter : Int

    -- Posts (by id) whose pictures are shown though marked NSFW or spoiler.
    , revealed : SeqSet Reddit.PostId.PostId

    -- Waiting for the cookie from a USB stick.
    , readingUsb : Bool

    -- Why there is no login.
    , loginProblem : Maybe String
    }


{-| A screen and what has arrived for it.
-}
type alias Visit =
    { number : Int
    , screen : Reddit.Api.Screen

    -- A listing's posts, or the one post of a thread.
    , posts : List Reddit.Api.Post
    , comments : List Reddit.Api.CommentRow

    -- Comments (by id) whose text and replies are folded away.
    , folded : SeqSet Reddit.CommentId.CommentId
    , after : Maybe String
    , waiting : Waiting
    , error : Maybe String
    }


type Waiting
    = NotWaiting
      -- For the screen's posts, to show in place of any there.
    | WaitingForPosts Int
      -- For the next page, to add.
    | WaitingForMore Int


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded (LargeData WebViewer.Picture.Picture)
    | PictureFailed


type RequestId
    = -- A screen's first: a listing's page, or a thread.
      PostsRequest Int
      -- The posts a listing's page named, with the one its next page comes after.
    | ListedRequest Int (Maybe Reddit.PostId.PostId)
    | NameRequest Int
    | PictureRequest Int


{-| What Main does for the app: fetch an address (with these headers), decode a picture in
a worker, shrunk to at most this many pixels across and down, or look for the cookie on
USB sticks.
-}
type Effect
    = Fetch RequestId String (List ( String, String ))
    | Decode RequestId Int (LargeData Bytes)
    | MountUsb
    | ReadCookieFiles (List String)


type OutMsg
    = NoOutMsg
    | Requests (List Effect)


init : Model
init =
    { cookie = Nothing
    , name = Nothing
    , visit = newVisit 0 homeScreen
    , back = []
    , pictures = SeqDict.empty
    , counter = 1
    , revealed = SeqSet.empty
    , readingUsb = False
    , loginProblem = Nothing
    }


homeScreen : Reddit.Api.Screen
homeScreen =
    Reddit.Api.ListingScreen Reddit.Api.Home Reddit.Api.Hot


newVisit : Int -> Reddit.Api.Screen -> Visit
newVisit number screen =
    { number = number
    , screen = screen
    , posts = []
    , comments = []
    , folded = SeqSet.empty
    , after = Nothing
    , waiting = NotWaiting
    , error = Nothing
    }


{-| How many screens Back can go to.
-}
maxBack : Int
maxBack =
    8


{-| The most pixels a picture is decoded at, across and down.
-}
picturePixels : Int
picturePixels =
    640


cookieFileName : String
cookieFileName =
    "reddit-cookie.txt"


{-| What the answer to `ReadCookieFiles` is told by.
-}
cookieFilesId : String
cookieFilesId =
    "redditCookie"


requestIdToString : RequestId -> String
requestIdToString requestId =
    case requestId of
        PostsRequest number ->
            "posts_" ++ String.fromInt number

        ListedRequest number (Just next) ->
            "listed_" ++ String.fromInt number ++ "_" ++ Reddit.PostId.toString next

        ListedRequest number Nothing ->
            "listed_" ++ String.fromInt number

        NameRequest number ->
            "name_" ++ String.fromInt number

        PictureRequest number ->
            "picture_" ++ String.fromInt number


stringToRequestId : List String -> Maybe RequestId
stringToRequestId parts =
    case parts of
        [ "posts", number ] ->
            String.toInt number |> Maybe.map PostsRequest

        [ "listed", number, next ] ->
            String.toInt number |> Maybe.map (\int -> ListedRequest int (Just (Reddit.PostId.fromString next)))

        [ "listed", number ] ->
            String.toInt number |> Maybe.map (\int -> ListedRequest int Nothing)

        [ "name", number ] ->
            String.toInt number |> Maybe.map NameRequest

        [ "picture", number ] ->
            String.toInt number |> Maybe.map PictureRequest

        _ ->
            Nothing


userAgent : ( String, String )
userAgent =
    ( "User-Agent", "linux:elm-os-reddit:1.0 (personal reader)" )


fetchFromReddit : String -> RequestId -> String -> Effect
fetchFromReddit cookie requestId url =
    -- over18: without it the page of a subreddit for adults asks first instead of listing it.
    Fetch requestId url [ userAgent, ( "Cookie", "reddit_session=" ++ cookie ++ "; over18=1" ) ]



-- EVENTS (see App.Handlers)


onAppOpen : App.Event Reddit.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    refresh model |> toOutMsg


onAppClose : App.Event Reddit.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event Reddit.Types.UiId -> Reddit.Types.UiId -> Model -> ( Model, OutMsg )
onClick event uiId model =
    click event uiId model |> toOutMsg


click : App.Event Reddit.Types.UiId -> Reddit.Types.UiId -> Model -> ( Model, List Effect )
click event uiId model =
    case uiId of
        Reddit.Types.CookieInput ->
            ( model, [] )

        Reddit.Types.LoginButton ->
            logInWith (typedText Reddit.Types.CookieInput event) model

        Reddit.Types.UsbButton ->
            ( { model | readingUsb = True, loginProblem = Nothing }, [ MountUsb ] )

        Reddit.Types.LogoutButton ->
            ( { init | counter = model.counter }, [] )

        Reddit.Types.SubredditInput ->
            ( model, [] )

        Reddit.Types.GoButton ->
            goTyped event model

        Reddit.Types.BackButton ->
            goBack model

        Reddit.Types.HomeButton ->
            open homeScreen model

        Reddit.Types.PopularButton ->
            open (Reddit.Api.ListingScreen Reddit.Api.Popular Reddit.Api.Hot) model

        Reddit.Types.RefreshButton ->
            refresh model

        Reddit.Types.HotButton ->
            sortBy Reddit.Api.Hot model

        Reddit.Types.NewButton ->
            sortBy Reddit.Api.New model

        Reddit.Types.TopButton ->
            sortBy Reddit.Api.Top model

        Reddit.Types.MoreButton ->
            loadMore model

        Reddit.Types.PostsViewport _ ->
            ( model, [] )

        Reddit.Types.TitleButton index ->
            withPost index model (\post -> open (Reddit.Api.ThreadScreen post.permalink) model)

        Reddit.Types.CommentsButton index ->
            withPost index model (\post -> open (Reddit.Api.ThreadScreen post.permalink) model)

        Reddit.Types.SubredditButton index ->
            withPost index
                model
                (\post -> open (Reddit.Api.ListingScreen (Reddit.Api.Subreddit post.subreddit) Reddit.Api.Hot) model)

        Reddit.Types.RevealButton index ->
            withPost index model (\post -> fetchPictures { model | revealed = SeqSet.insert post.id model.revealed })

        Reddit.Types.CommentButton index ->
            ( case Array.get index (Array.fromList model.visit.comments) of
                Just (Reddit.Api.CommentRow comment) ->
                    let
                        visit : Visit
                        visit =
                            model.visit

                        folded : SeqSet Reddit.CommentId.CommentId
                        folded =
                            if SeqSet.member comment.id visit.folded then
                                SeqSet.remove comment.id visit.folded

                            else
                                SeqSet.insert comment.id visit.folded
                    in
                    { model | visit = { visit | folded = folded } }

                Just (Reddit.Api.MoreReplies _) ->
                    model

                Nothing ->
                    model
            , []
            )

        Reddit.Types.RepliesButton index ->
            case ( Array.get index (Array.fromList model.visit.comments), model.visit.posts ) of
                ( Just (Reddit.Api.MoreReplies more), post :: _ ) ->
                    open (Reddit.Api.ThreadScreen (post.permalink ++ Reddit.CommentId.toString more.parent ++ "/")) model

                _ ->
                    ( model, [] )

        Reddit.Types.PostLink ->
            -- Main finds the link under the mouse and gives it to `openLink`.
            ( model, [] )

        Reddit.Types.AppFrame ->
            ( model, [] )


typedText : Reddit.Types.UiId -> App.Event Reddit.Types.UiId -> String
typedText id event =
    Ui.getTextInput (UiId.Reddit id) event
        |> .current
        |> .text


withPost : Int -> Model -> (Reddit.Api.Post -> ( Model, List Effect )) -> ( Model, List Effect )
withPost index model change =
    case Array.get index (Array.fromList model.visit.posts) of
        Just post ->
            change post

        Nothing ->
            ( model, [] )


{-| A link to a subreddit or a post, opened here; Nothing for any other.
-}
openLink : String -> Model -> Maybe ( Model, OutMsg )
openLink url model =
    case model.cookie of
        Just _ ->
            Reddit.Api.linkedScreen url |> Maybe.map (\screen -> open screen model |> toOutMsg)

        Nothing ->
            Nothing


onKey : App.Event Reddit.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    let
        typing : Reddit.Types.UiId -> Bool
        typing id =
            event.focus == Just id

        enter : Bool
        enter =
            press.key == Keyboard.Enter && not event.ctrl
    in
    if (event.alt && press.key == Keyboard.ArrowLeft) || (press.key == Keyboard.Escape && not (typing Reddit.Types.SubredditInput) && not (typing Reddit.Types.CookieInput)) then
        goBack model |> toOutMsg

    else if event.ctrl && press.key == Keyboard.Character "r" && not press.repeat then
        refresh model |> toOutMsg

    else if typing Reddit.Types.SubredditInput && enter then
        goTyped event model |> toOutMsg

    else if typing Reddit.Types.CookieInput && enter then
        logInWith (typedText Reddit.Types.CookieInput event) model |> toOutMsg

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Reddit.Types.UiId -> Reddit.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Reddit.Types.UiId -> Reddit.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


toOutMsg : ( Model, List Effect ) -> ( Model, OutMsg )
toOutMsg ( model, effects ) =
    ( model
    , if List.isEmpty effects then
        NoOutMsg

      else
        Requests effects
    )



-- LOGGING IN


logInWith : String -> Model -> ( Model, List Effect )
logInWith text model =
    case Reddit.Api.cookieFromText text of
        Just cookie ->
            let
                ( loading, effects ) =
                    load
                        { init
                            | cookie = Just cookie
                            , counter = model.counter + 1
                            , visit = newVisit model.counter homeScreen
                        }
            in
            ( loading, fetchFromReddit cookie (NameRequest loading.counter) Reddit.Api.meUrl :: effects )

        Nothing ->
            ( { model | loginProblem = Just "That doesn't look like a reddit_session cookie." }, [] )


{-| The folders of /media after `MountUsb`, one for each partition of each stick.
-}
mediaListed : List String -> Model -> ( Model, List Effect )
mediaListed folders model =
    if model.readingUsb then
        if List.isEmpty folders then
            ( { model | readingUsb = False, loginProblem = Just "No USB stick found." }, [] )

        else
            ( model, [ ReadCookieFiles (List.map (\folder -> "/media/" ++ folder ++ "/" ++ cookieFileName) folders) ] )

    else
        ( model, [] )


{-| What was in the files `ReadCookieFiles` asked for: Nothing for one that isn't there.
-}
gotFiles : List (Maybe String) -> Model -> ( Model, List Effect )
gotFiles files model =
    if model.readingUsb then
        case List.filterMap identity files of
            text :: _ ->
                logInWith text { model | readingUsb = False }

            [] ->
                ( { model | readingUsb = False, loginProblem = Just ("No " ++ cookieFileName ++ " on the USB stick.") }, [] )

    else
        ( model, [] )



-- MOVING BETWEEN SCREENS


goTyped : App.Event Reddit.Types.UiId -> Model -> ( Model, List Effect )
goTyped event model =
    case Reddit.Api.screenFromTyped (typedText Reddit.Types.SubredditInput event) of
        Just screen ->
            open screen model

        Nothing ->
            ( model, [] )


sortBy : Reddit.Api.Sort -> Model -> ( Model, List Effect )
sortBy sort model =
    case model.visit.screen of
        Reddit.Api.ListingScreen listing before ->
            if sort == before then
                refresh model

            else
                -- The same screen sorted another way, so Back doesn't step through sorts.
                load
                    { model
                        | visit = newVisit model.counter (Reddit.Api.ListingScreen listing sort)
                        , counter = model.counter + 1
                    }

        Reddit.Api.ThreadScreen _ ->
            ( model, [] )


{-| Shows a new screen, after the one shown.
-}
open : Reddit.Api.Screen -> Model -> ( Model, List Effect )
open screen model =
    if screen == model.visit.screen then
        refresh model

    else
        load
            { model
                | visit = newVisit model.counter screen
                , back = List.take maxBack (model.visit :: model.back)
                , counter = model.counter + 1
            }


goBack : Model -> ( Model, List Effect )
goBack model =
    case model.back of
        visit :: back ->
            let
                shown : Model
                shown =
                    { model | visit = visit, back = back }
            in
            if List.isEmpty visit.posts && visit.waiting == NotWaiting then
                load shown

            else
                fetchPictures shown

        [] ->
            ( model, [] )


{-| Loads the screen shown again, and the pictures that failed.
-}
refresh : Model -> ( Model, List Effect )
refresh model =
    load { model | pictures = SeqDict.filter (\_ picture -> picture.state /= PictureFailed) model.pictures }


load : Model -> ( Model, List Effect )
load model =
    case model.cookie of
        Just cookie ->
            let
                visit : Visit
                visit =
                    model.visit
            in
            ( { model
                | visit = { visit | waiting = WaitingForPosts model.counter, error = Nothing }
                , counter = model.counter + 1
              }
            , [ fetchFromReddit cookie (PostsRequest model.counter) (Reddit.Api.screenUrl visit.screen Nothing) ]
            )

        Nothing ->
            ( model, [] )


loadMore : Model -> ( Model, List Effect )
loadMore model =
    let
        visit : Visit
        visit =
            model.visit
    in
    case ( model.cookie, visit.waiting == NotWaiting, visit.after ) of
        ( Just cookie, True, Just after ) ->
            ( { model
                | visit = { visit | waiting = WaitingForMore model.counter, error = Nothing }
                , counter = model.counter + 1
              }
            , [ fetchFromReddit cookie (PostsRequest model.counter) (Reddit.Api.screenUrl visit.screen (Just after)) ]
            )

        _ ->
            ( model, [] )



-- ANSWERS


{-| An answer to one of the app's requests: the new model, and what to do next.
-}
gotHttpRequest : RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotHttpRequest requestId result model =
    case requestId of
        PostsRequest number ->
            let
                -- At most one screen is waiting for this answer: the one shown, or one behind it.
                answered : List ( Visit, Maybe Reddit.Api.ListingPage )
                answered =
                    List.map (gotScreen number result) model.back

                ( visit, page ) =
                    gotScreen number result model.visit

                ( shown, fetches ) =
                    fetchPictures { model | visit = visit, back = List.map Tuple.first answered }

                postsFetches : List Effect
                postsFetches =
                    case model.cookie of
                        Just cookie ->
                            List.filterMap identity (page :: List.map Tuple.second answered)
                                |> List.map
                                    (\listed -> fetchFromReddit cookie (ListedRequest number listed.next) (Reddit.Api.postsUrl listed.ids))

                        Nothing ->
                            []
            in
            ( shown, postsFetches ++ fetches )

        ListedRequest number next ->
            fetchPictures
                { model
                    | visit = gotListed number next result model.visit
                    , back = List.map (gotListed number next result) model.back
                }

        NameRequest _ ->
            case ( model.cookie, decodeBody Reddit.Api.decodeName result ) of
                ( Just _, Ok name ) ->
                    ( { model | name = Just name }, [] )

                _ ->
                    -- The screen's own request says what is wrong.
                    ( model, [] )

        PictureRequest number ->
            case pictureAt number model of
                Just _ ->
                    case result of
                        Ok response ->
                            if response.status >= 200 && response.status < 300 then
                                ( model, [ Decode requestId picturePixels response.body ] )

                            else
                                ( setPicture number PictureFailed model, [] )

                        Err _ ->
                            ( setPicture number PictureFailed model, [] )

                Nothing ->
                    ( model, [] )


{-| A worker's answer to a `Decode`.
-}
gotPicture : RequestId -> Result String WebViewer.Picture.Picture -> Model -> Model
gotPicture requestId result model =
    case requestId of
        PictureRequest number ->
            setPicture number
                (case result of
                    Ok picture ->
                        PictureLoaded (LargeData.set picture)

                    Err _ ->
                        PictureFailed
                )
                model

        PostsRequest _ ->
            model

        ListedRequest _ _ ->
            model

        NameRequest _ ->
            model


{-| What a response holds, or what to tell the person instead.
-}
responseText : Result Effect.HttpError Effect.HttpResponse -> Result String String
responseText result =
    case result of
        Ok response ->
            if response.status == 401 || response.status == 403 then
                Err ("Reddit refused (" ++ String.fromInt response.status ++ "): the login may have run out, or you can't see this.")

            else if response.status == 404 then
                Err "Reddit has nothing there."

            else if response.status == 429 then
                Err "Too many requests. Wait a minute, then refresh."

            else if response.status >= 200 && response.status < 300 then
                Ok (Effect.bodyToString response.body |> Maybe.withDefault "")

            else
                Err ("Reddit answered " ++ String.fromInt response.status ++ ".")

        Err error ->
            Err (Effect.httpErrorToString error)


{-| A login that has run out is answered by a redirect to the login page, which is HTML.
-}
runOut : String
runOut =
    "Reddit answered with a web page, not posts. The login may have run out: log out and give a new cookie."


{-| The JSON in a response, or what to tell the person instead.
-}
decodeBody : Json.Decode.Decoder a -> Result Effect.HttpError Effect.HttpResponse -> Result String a
decodeBody decoder result =
    responseText result
        |> Result.andThen
            (\body ->
                case Json.Decode.decodeString decoder body of
                    Ok value ->
                        Ok value

                    Err _ ->
                        if String.startsWith "<" (String.trimLeft body) then
                            Err runOut

                        else
                            Err "Reddit's answer wasn't understood."
            )


failed : String -> Visit -> Visit
failed error visit =
    { visit | waiting = NotWaiting, error = Just error }


{-| The answer to a screen's first request. A thread's is all of it. A listing's page only
names the posts, so what it says is given back, for them to be asked for.
-}
gotScreen : Int -> Result Effect.HttpError Effect.HttpResponse -> Visit -> ( Visit, Maybe Reddit.Api.ListingPage )
gotScreen number result visit =
    if visit.waiting == WaitingForPosts number || visit.waiting == WaitingForMore number then
        case visit.screen of
            Reddit.Api.ListingScreen _ _ ->
                case responseText result |> Result.andThen (\body -> Result.fromMaybe runOut (Reddit.Api.readListingPage body)) of
                    Ok page ->
                        if List.isEmpty page.ids then
                            ( addPosts [] Nothing visit, Nothing )

                        else
                            ( visit, Just page )

                    Err error ->
                        ( failed error visit, Nothing )

            Reddit.Api.ThreadScreen _ ->
                case decodeBody Reddit.Api.decodeThread result of
                    Ok { post, comments } ->
                        ( { visit | posts = [ post ], comments = comments, waiting = NotWaiting }, Nothing )

                    Err error ->
                        ( failed error visit, Nothing )

    else
        ( visit, Nothing )


{-| The answer with the posts a listing's page named.
-}
gotListed : Int -> Maybe Reddit.PostId.PostId -> Result Effect.HttpError Effect.HttpResponse -> Visit -> Visit
gotListed number next result visit =
    if visit.waiting == WaitingForPosts number || visit.waiting == WaitingForMore number then
        case decodeBody Reddit.Api.decodeListing result of
            Ok listing ->
                addPosts listing.posts next visit

            Err error ->
                failed error visit

    else
        visit


{-| A page of a listing has come: in place of the posts there, or after them.
-}
addPosts : List Reddit.Api.Post -> Maybe Reddit.PostId.PostId -> Visit -> Visit
addPosts posts next visit =
    let
        before : List Reddit.Api.Post
        before =
            case visit.waiting of
                WaitingForMore _ ->
                    visit.posts

                WaitingForPosts _ ->
                    []

                NotWaiting ->
                    visit.posts

        have : SeqSet Reddit.PostId.PostId
        have =
            SeqSet.fromList (List.map .id before)
    in
    { visit
        | posts = before ++ List.filter (\post -> not (SeqSet.member post.id have)) posts
        , after = Maybe.map Reddit.Api.fullname next
        , waiting = NotWaiting
    }



-- PICTURES


shownPictures : Model -> Visit -> List Reddit.Api.Picture
shownPictures model visit =
    List.concatMap
        (\post ->
            if isHidden model post then
                []

            else
                case visit.screen of
                    Reddit.Api.ListingScreen _ _ ->
                        -- A gallery's first; the rest are in the post's own screen.
                        List.take 1 post.pictures

                    Reddit.Api.ThreadScreen _ ->
                        post.pictures
        )
        visit.posts


isHidden : Model -> Reddit.Api.Post -> Bool
isHidden model post =
    post.hidden /= Nothing && not (SeqSet.member post.id model.revealed)


{-| Asks for the pictures of the screen shown that aren't there, and drops those no screen
shows any more.
-}
fetchPictures : Model -> ( Model, List Effect )
fetchPictures model =
    let
        allWanted : SeqSet String
        allWanted =
            List.concatMap (shownPictures model) (model.visit :: model.back)
                |> List.map .url
                |> SeqSet.fromList

        add : Reddit.Api.Picture -> ( Model, List Effect ) -> ( Model, List Effect )
        add picture ( model2, fetches ) =
            if SeqDict.member picture.url model2.pictures then
                ( model2, fetches )

            else
                ( { model2
                    | pictures = SeqDict.insert picture.url { number = model2.counter, state = PictureLoading } model2.pictures
                    , counter = model2.counter + 1
                  }
                  -- Pictures need no login, so the cookie isn't sent to their server.
                , Fetch (PictureRequest model2.counter) picture.url [ userAgent, ( "Accept", "image/jpeg,image/png,*/*;q=0.1" ) ] :: fetches
                )

        ( added, reversed ) =
            List.foldl add
                ( { model | pictures = SeqDict.filter (\url _ -> SeqSet.member url allWanted) model.pictures }, [] )
                (shownPictures model model.visit)
    in
    ( added, List.reverse reversed )


pictureAt : Int -> Model -> Maybe ( String, PictureEntry )
pictureAt number model =
    SeqDict.toList model.pictures
        |> List.filter (\( _, picture ) -> picture.number == number)
        |> List.head


setPicture : Int -> PictureState -> Model -> Model
setPicture number state model =
    case pictureAt number model of
        Just ( url, _ ) ->
            { model | pictures = SeqDict.insert url { number = number, state = state } model.pictures }

        Nothing ->
            model



-- VIEW


{-| Only room for the window's border: what is in it goes to the screen's edge.
-}
windowPadding : Int
windowPadding =
    1


gap : Int
gap =
    8


postSpacing : Int
postSpacing =
    16


replyIndent : Int
replyIndent =
    16


maxIndent : Int
maxIndent =
    8


{-| The box a picture fits in (UI pixels), in a list and in a post's own screen.
-}
pictureBox : Reddit.Api.Screen -> ( Int, Int )
pictureBox screen =
    case screen of
        Reddit.Api.ListingScreen _ _ ->
            ( 400, 300 )

        Reddit.Api.ThreadScreen _ ->
            ( 640, 640 )


textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 250, masked = False }


cookieStyle : TextInput.Style
cookieStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 250, masked = True }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen, Layout.EighthScreen ]


view : SavedPictures.Model -> Coord Units.UiPixels -> Maybe Time.Posix -> Model -> Ui.Element UiId
view savedPictures windowSize time model =
    let
        header : Ui.TargetSize -> Ui.Element UiId
        header =
            Ui.customText2 Sprite.Small
                [ { text = "Reddit", color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing }
                , { text =
                        case model.name of
                            Just name ->
                                "  u/" ++ name

                            Nothing ->
                                ""
                  , color = Color.dimTextColor
                  , font = Sprite.Sans Sprite.Regular
                  , decorations = []
                  , link = Nothing
                  }
                ]
    in
    Ui.elWithId2
        (UiId.Reddit Reddit.Types.AppFrame)
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.windowBorderAndFill }
        (Ui.columnFromTop
            gap
            (header
                :: (case model.cookie of
                        Just _ ->
                            readerView savedPictures time model

                        Nothing ->
                            loginView model
                   )
            )
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


loginView : Model -> List (Ui.TargetSize -> Ui.Element UiId)
loginView model =
    [ Ui.text2 "Reddit only answers someone who is logged in, so give this app the login cookie of a browser."
    , dimText "1. On a computer, log in to old.reddit.com."
    , dimText "2. Open the developer tools (F12), then Storage or Application, then Cookies."
    , dimText ("3. Copy the value of reddit_session into a file called " ++ cookieFileName ++ " on a USB stick.")
    , smallButton Reddit.Types.UsbButton "Read it from the USB stick"
    , dimText "Or type or paste it here:"
    , Ui.rowFromLeft
        gap
        [ Ui.fixed2 (Ui.textInput { id = UiId.Reddit Reddit.Types.CookieInput, style = cookieStyle, isValid = True })
        , \_ -> Ui.button { id = UiId.Reddit Reddit.Types.LoginButton, pad = Ui.padXY 6 0 } (Ui.text "Log in")
        ]
    , case model.loginProblem of
        Just problem ->
            Ui.colorText2 Color.errorColor problem

        Nothing ->
            if model.readingUsb then
                dimText "Looking on the USB stick..."

            else
                Ui.fixed2 Ui.empty
    , dimText "The cookie is stored on this device unencrypted. Anyone who has it can use your account."
    ]


readerView : SavedPictures.Model -> Maybe Time.Posix -> Model -> List (Ui.TargetSize -> Ui.Element UiId)
readerView savedPictures time model =
    let
        visit : Visit
        visit =
            model.visit

        status : Ui.TargetSize -> Ui.Element UiId
        status =
            case visit.error of
                Just _ ->
                    Ui.fixed2 Ui.empty

                Nothing ->
                    if visit.waiting == NotWaiting then
                        Ui.fixed2 Ui.empty

                    else
                        Ui.ellipsisText2 { color = Color.dimTextColor, font = Sprite.Sans Sprite.Regular } "Loading..."

        button : Reddit.Types.UiId -> String -> Color -> Ui.TargetSize -> Ui.Element UiId
        button id label color =
            Ui.button2 { id = UiId.Reddit id, pad = Ui.padXY 6 0 } (Ui.colorText2 color label)

        sortOption : Reddit.Types.UiId -> String -> Bool -> Ui.RadioOption UiId
        sortOption id label isSelected =
            { id = UiId.Reddit id, isSelected = isSelected, label = Ui.text label }

        ( title, sortButtons ) =
            case visit.screen of
                Reddit.Api.ListingScreen listing sort ->
                    ( case listing of
                        Reddit.Api.Home ->
                            "Home"

                        Reddit.Api.Popular ->
                            "r/popular"

                        Reddit.Api.Subreddit name ->
                            "r/" ++ name
                    , [ Ui.radioRow (Ui.padXY 6 0)
                            [ sortOption Reddit.Types.HotButton "Hot" (sort == Reddit.Api.Hot)
                            , sortOption Reddit.Types.NewButton "New" (sort == Reddit.Api.New)
                            , sortOption Reddit.Types.TopButton "Top this week" (sort == Reddit.Api.Top)
                            ]
                            |> Ui.fixed2
                      ]
                    )

                Reddit.Api.ThreadScreen _ ->
                    ( "Comments", [] )
    in
    [ Ui.rowFromLeft
        gap
        [ Ui.fixed2 (Ui.textInput { id = UiId.Reddit Reddit.Types.SubredditInput, style = textInputStyle, isValid = True })
        , \_ -> Ui.button { id = UiId.Reddit Reddit.Types.GoButton, pad = Ui.padXY 6 0 } (Ui.text "Go to subreddit")
        ]
    , Ui.rowFromLeft
        gap
        [ button Reddit.Types.BackButton
            "< Back"
            (if List.isEmpty model.back then
                Color.dimTextColor

             else
                Color.textColor
            )
        , button Reddit.Types.HomeButton "Home" Color.textColor
        , button Reddit.Types.PopularButton "Popular" Color.textColor
        , button Reddit.Types.RefreshButton "Refresh" Color.textColor
        , button Reddit.Types.LogoutButton "Log out" Color.textColor
        , status
        ]
    , Ui.rowFromLeft
        gap
        (Ui.fixed2 (Ui.customText Sprite.Small [ segment Color.textColor (Sprite.Sans Sprite.Bold) title ])
            :: sortButtons
            ++ [ Ui.fixed2 Ui.empty ]
        )
    , case visit.error of
        Just error ->
            Ui.colorText2 Color.errorColor error

        Nothing ->
            Ui.fixed2 Ui.empty
    , Ui.viewport2
        (UiId.Reddit (Reddit.Types.PostsViewport visit.number))
        (Ui.column2
            postSpacing
            (List.indexedMap (postView savedPictures time model) visit.posts
                ++ commentViews time visit
                ++ footer visit
            )
        )
    ]


{-| A button as wide as its label, on a line of its own or first in a row.
-}
smallButton : Reddit.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
smallButton id label =
    Ui.rowFromLeft
        0
        [ Ui.fixed2 (Ui.button { id = UiId.Reddit id, pad = Ui.padXY 6 0 } (Ui.text label))
        , Ui.fixed2 Ui.empty
        ]


{-| Under the last post: a button that adds the next page of them.
-}
footer : Visit -> List (Ui.TargetSize -> Ui.Element UiId)
footer visit =
    if visit.waiting /= NotWaiting then
        []

    else
        case visit.screen of
            Reddit.Api.ListingScreen _ _ ->
                if List.isEmpty visit.posts then
                    case visit.error of
                        Just _ ->
                            []

                        Nothing ->
                            [ dimText "No posts." ]

                else
                    case visit.after of
                        Just _ ->
                            [ smallButton Reddit.Types.MoreButton "More posts" ]

                        Nothing ->
                            []

            Reddit.Api.ThreadScreen _ ->
                []


segment : Color -> Sprite.Font -> String -> Sprite.Segment
segment color font text =
    { text = text, color = color, font = font, decorations = [], link = Nothing }


dimText : String -> Ui.TargetSize -> Ui.Element UiId
dimText =
    Ui.colorText2 Color.dimTextColor


{-| Text whose links are opened by `openLink`.
-}
linkView : List Sprite.Segment -> Ui.TargetSize -> Ui.Element UiId
linkView segments target =
    Ui.customText2 Sprite.Small segments target
        |> Ui.links (UiId.Reddit Reddit.Types.PostLink)


{-| A button that looks like the text in it.
-}
textButton : Reddit.Types.UiId -> (Ui.TargetSize -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
textButton id child =
    Ui.customButton2
        { id = UiId.Reddit id
        , pad = Ui.noPadding
        , inFront = []
        , style = Ui.NoBorderOrFill
        , borderAndFillFocus = Ui.BorderOnly { borderWidth = 1, borderColor = Color.highlightColor }
        }
        child


{-| A picture shrunk or grown to fit in a box this size (UI pixels), keeping its shape.
-}
fitImage : ( Int, Int ) -> WebViewer.Picture.Picture -> Ui.Element UiId
fitImage ( width, height ) picture =
    let
        scale : Float
        scale =
            min
                (toFloat width / toFloat (max 1 picture.width))
                (toFloat height / toFloat (max 1 picture.height))
                |> min 1
    in
    Ui.image
        { size =
            Coord.xy
                (max 1 (floor (toFloat picture.width * scale)))
                (max 1 (floor (toFloat picture.height * scale)))
        , scale = scale
        , image = picture.image
        , sampling = Sprite.Linear
        }


pictureView : SavedPictures.Model -> String -> SeqDict String PictureEntry -> ( Int, Int ) -> Reddit.Api.Picture -> Ui.TargetSize -> Ui.Element UiId
pictureView savedPictures title pictures ( boxWidth, boxHeight ) picture target =
    case SeqDict.get picture.url pictures |> Maybe.map .state of
        Just (PictureLoaded data) ->
            Ui.fixed2
                (fitImage ( min boxWidth (Maybe.withDefault boxWidth target.width), boxHeight ) (LargeData.get data)
                    |> SavedPictures.saveable savedPictures { address = picture.url, description = title }
                )
                target

        Just PictureLoading ->
            dimText "[loading picture]" target

        Just PictureFailed ->
            dimText "[picture that couldn't be loaded]" target

        Nothing ->
            dimText "[picture]" target


{-| Text from Reddit's HTML, as the web viewer draws a page's.
-}
bodyView : List WebViewer.Types.Block -> List (Ui.TargetSize -> Ui.Element UiId)
bodyView blocks =
    List.filterMap
        (\block ->
            case block of
                WebViewer.Types.TextBlock text ->
                    Just (WebViewer.textBlock (UiId.Reddit Reddit.Types.PostLink) text)

                WebViewer.Types.ImageBlock _ ->
                    Nothing
        )
        blocks


plural : Int -> String -> String -> String
plural number one many =
    String.fromInt number
        ++ " "
        ++ (if number == 1 then
                one

            else
                many
           )


postView : SavedPictures.Model -> Maybe Time.Posix -> Model -> Int -> Reddit.Api.Post -> Ui.TargetSize -> Ui.Element UiId
postView savedPictures time model index post =
    let
        inThread : Bool
        inThread =
            case model.visit.screen of
                Reddit.Api.ListingScreen _ _ ->
                    False

                Reddit.Api.ThreadScreen _ ->
                    True

        labels : String
        labels =
            (if post.pinned then
                "[pinned] "

             else
                ""
            )
                ++ (case post.hidden of
                        Just label ->
                            "[" ++ label ++ "] "

                        Nothing ->
                            ""
                   )
                ++ (if String.isEmpty post.flair then
                        ""

                    else
                        "[" ++ post.flair ++ "] "
                   )

        title : Ui.TargetSize -> Ui.Element UiId
        title =
            Ui.customText2 Sprite.Small
                [ segment Color.dimTextColor (Sprite.Sans Sprite.Regular) labels
                , segment Color.textColor (Sprite.Sans Sprite.Bold) post.title
                ]

        pictures : List (Ui.TargetSize -> Ui.Element UiId)
        pictures =
            if List.isEmpty post.pictures then
                []

            else if isHidden model post then
                [ smallButton (Reddit.Types.RevealButton index) "Show picture" ]

            else if inThread then
                List.map (pictureView savedPictures post.title model.pictures (pictureBox model.visit.screen)) post.pictures

            else
                List.map (pictureView savedPictures post.title model.pictures (pictureBox model.visit.screen)) (List.take 1 post.pictures)
                    ++ (if List.length post.pictures > 1 then
                            [ dimText (plural (List.length post.pictures - 1) "more picture" "more pictures") ]

                        else
                            []
                       )
    in
    Ui.column2
        4
        (List.concat
            [ [ Ui.rowFromLeft
                    gap
                    [ \_ -> textButton (Reddit.Types.SubredditButton index) (Ui.fixed2 (Ui.colorText Color.linkColor ("r/" ++ post.subreddit))) { width = Nothing, height = Nothing }
                    , dimText ("u/" ++ post.author ++ "  " ++ Clock.age time post.created)
                    ]
              , textButton (Reddit.Types.TitleButton index) title
              ]
            , case post.url of
                Just url ->
                    [ linkView [ { text = post.domain, color = Color.linkColor, font = Sprite.Sans Sprite.Regular, decorations = [ Sprite.Underline ], link = Just url } ] ]

                Nothing ->
                    []
            , pictures
            , if post.video then
                [ dimText "[video: not played here]" ]

              else
                []
            , if inThread then
                bodyView post.body

              else
                []
            , [ Ui.rowFromLeft
                    0
                    [ Ui.fixed2
                        (Ui.customButton
                            { id = UiId.Reddit (Reddit.Types.CommentsButton index)
                            , pad = Ui.noPadding
                            , inFront = []
                            , style = Ui.NoBorderOrFill
                            , borderAndFillFocus = Ui.BorderOnly { borderWidth = 1, borderColor = Color.highlightColor }
                            }
                            (Ui.colorText Color.dimTextColor
                                (plural post.score "point" "points" ++ "   " ++ plural post.comments "comment" "comments")
                            )
                        )
                    , Ui.fixed2 Ui.empty
                    ]
              ]
            ]
        )


{-| The comments, leaving out the replies to a folded one.
-}
commentViews : Maybe Time.Posix -> Visit -> List (Ui.TargetSize -> Ui.Element UiId)
commentViews time visit =
    let
        add :
            ( Int, Reddit.Api.CommentRow )
            -> ( Maybe Int, List (Ui.TargetSize -> Ui.Element UiId) )
            -> ( Maybe Int, List (Ui.TargetSize -> Ui.Element UiId) )
        add ( index, row ) ( foldedAt, views ) =
            let
                depth : Int
                depth =
                    case row of
                        Reddit.Api.CommentRow comment ->
                            comment.depth

                        Reddit.Api.MoreReplies more ->
                            more.depth

                underFolded : Bool
                underFolded =
                    case foldedAt of
                        Just foldedDepth ->
                            depth > foldedDepth

                        Nothing ->
                            False
            in
            if underFolded then
                ( foldedAt, views )

            else
                case row of
                    Reddit.Api.CommentRow comment ->
                        let
                            folded : Bool
                            folded =
                                SeqSet.member comment.id visit.folded
                        in
                        ( if folded then
                            Just comment.depth

                          else
                            Nothing
                        , indented comment.depth (commentView time folded index comment) :: views
                        )

                    Reddit.Api.MoreReplies more ->
                        -- Those left out below the top level can be opened; more top-level
                        -- comments can't, without Reddit's other API.
                        ( Nothing
                        , indented more.depth
                            (if more.depth == 0 then
                                dimText (plural more.count "more comment" "more comments" ++ " not loaded")

                             else
                                smallButton (Reddit.Types.RepliesButton index)
                                    (if more.count == 0 then
                                        "Continue this thread"

                                     else
                                        "Show " ++ plural more.count "more reply" "more replies"
                                    )
                            )
                            :: views
                        )
    in
    List.foldl add ( Nothing, [] ) (List.indexedMap Tuple.pair visit.comments)
        |> Tuple.second
        |> List.reverse


indented : Int -> (Ui.TargetSize -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
indented depth child =
    if depth == 0 then
        child

    else
        Ui.rowFromLeft
            0
            [ Ui.fixed2 (Ui.left (Units.ui (replyIndent * min maxIndent depth)) Ui.empty)
            , child
            ]


commentView : Maybe Time.Posix -> Bool -> Int -> Reddit.Api.Comment -> Ui.TargetSize -> Ui.Element UiId
commentView time folded index comment =
    let
        nameLine : Ui.TargetSize -> Ui.Element UiId
        nameLine =
            Ui.customText2 Sprite.Small
                [ segment Color.textColor (Sprite.Sans Sprite.Bold) comment.author
                , segment Color.dimTextColor
                    (Sprite.Sans Sprite.Regular)
                    ("  "
                        ++ (case comment.score of
                                Just score ->
                                    plural score "point" "points" ++ "  "

                                Nothing ->
                                    ""
                           )
                        ++ Clock.age time comment.created
                        ++ (if comment.pinned then
                                "  [pinned]"

                            else
                                ""
                           )
                        ++ (if folded then
                                "  [+]"

                            else
                                ""
                           )
                    )
                ]
    in
    Ui.column2
        4
        (textButton (Reddit.Types.CommentButton index) nameLine
            :: (if folded then
                    []

                else
                    bodyView comment.body
               )
        )
