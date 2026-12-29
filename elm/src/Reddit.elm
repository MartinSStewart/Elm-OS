module Reddit exposing
    ( Effect(..)
    , Loading
    , Model
    , OlderMessages
    , OutMsg(..)
    , PictureEntry
    , PictureState
    , Problem
    , RequestId(..)
    , SyncLogin(..)
    , Visit
    , Waiting
    , audio
    , cookieStyle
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

{-| The Reddit app: reads Reddit as the person logged in to it, and their messages (see
Reddit.Messages).

Reddit answers nothing without a login, and its login page is made for browsers only, so
the app is given the `reddit_session` cookie of a browser that is logged in, typed or pasted
in. It is kept in the Model as it is.

-}

import App
import Array
import Bytes exposing (Bytes)
import Clock
import Color exposing (Color)
import Coord exposing (Coord)
import Date
import Effect
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import Reddit.Api
import Reddit.CommentId
import Reddit.Messages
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

    -- Why there is no login.
    , loginProblem : Maybe String

    -- The private messages of the old kind that have come, and how getting them stands.
    , oldMessages : SeqDict Reddit.Messages.MessageId Reddit.Messages.PrivateMessage
    , oldLoading : Loading

    -- The chat server's login, the chats, and how getting them stands.
    , chatLogin : Maybe Reddit.Messages.ChatLogin
    , chats : SeqDict Reddit.Messages.RoomId Reddit.Messages.Room
    , chatLoading : Loading

    -- Older messages of one chat that were asked for.
    , older : Maybe OlderMessages
    }


type Loading
    = NotLoading
      -- The number of the request awaited.
    | Loading Int
    | LoadFailed String


type alias OlderMessages =
    { room : Reddit.Messages.RoomId, loading : Loading }


{-| Whether a chat login was kept from before (one that is refused is made anew) or was
made just now.
-}
type SyncLogin
    = KeptLogin
    | NewLogin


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
    , problem : Maybe Problem
    }


{-| Why a screen's posts didn't come.
-}
type Problem
    = Problem String
      -- This subreddit is for adults, and Reddit hasn't heard yet that the person is one.
    | AdultsOnly String


type Waiting
    = NotWaiting
      -- For the screen's posts, to show in place of any there, or for what has to come first.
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
    = -- A screen's: a listing's page, or a thread.
      PostsRequest Int
      -- What is the matter with a subreddit whose listing didn't come.
    | AboutRequest Int
      -- Saying to be over 18: what a form sent to Reddit has with it, then the form.
    | ModhashRequest Int
    | AllowAdultsRequest Int
    | NameRequest Int
    | PictureRequest Int
      -- A page of a box of old private messages, after this many of that box.
    | OldRequest Int Reddit.Messages.MailBox Int
      -- The chats: a token from reddit.com, a login with it, then everything.
    | ChatTokenRequest Int
    | ChatLoginRequest Int
    | SyncRequest Int SyncLogin
    | OlderRequest Int


{-| What Main does for the app: fetch an address (with these headers), send it a body with
POST, decode a picture in a worker, shrunk to at most this many pixels across and down,
or scroll the screen with this number to its end.
-}
type Effect
    = Fetch RequestId String (List ( String, String ))
    | Send RequestId String (List ( String, String )) String
    | Decode RequestId Int (LargeData Bytes)
    | ScrollToEnd Int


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
    , loginProblem = Nothing
    , oldMessages = SeqDict.empty
    , oldLoading = NotLoading
    , chatLogin = Nothing
    , chats = SeqDict.empty
    , chatLoading = NotLoading
    , older = Nothing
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
    , problem = Nothing
    }


{-| How many screens Back can go to.
-}
maxBack : Int
maxBack =
    8


{-| How many pages (of 100) of a box of old messages are got; Reddit lists no more.
-}
maxMailPages : Int
maxMailPages =
    10


{-| The most pixels a picture is decoded at, across and down.
-}
picturePixels : Int
picturePixels =
    640


requestIdToString : RequestId -> String
requestIdToString requestId =
    case requestId of
        PostsRequest number ->
            "posts_" ++ String.fromInt number

        AboutRequest number ->
            "about_" ++ String.fromInt number

        ModhashRequest number ->
            "modhash_" ++ String.fromInt number

        AllowAdultsRequest number ->
            "allowadults_" ++ String.fromInt number

        NameRequest number ->
            "name_" ++ String.fromInt number

        PictureRequest number ->
            "picture_" ++ String.fromInt number

        OldRequest number Reddit.Messages.ReceivedBox pages ->
            "old_" ++ String.fromInt number ++ "_received_" ++ String.fromInt pages

        OldRequest number Reddit.Messages.SentBox pages ->
            "old_" ++ String.fromInt number ++ "_sent_" ++ String.fromInt pages

        ChatTokenRequest number ->
            "token_" ++ String.fromInt number

        ChatLoginRequest number ->
            "chatlogin_" ++ String.fromInt number

        SyncRequest number KeptLogin ->
            "sync_" ++ String.fromInt number ++ "_kept"

        SyncRequest number NewLogin ->
            "sync_" ++ String.fromInt number ++ "_new"

        OlderRequest number ->
            "older_" ++ String.fromInt number


stringToRequestId : List String -> Maybe RequestId
stringToRequestId parts =
    case parts of
        [ "posts", number ] ->
            String.toInt number |> Maybe.map PostsRequest

        [ "about", number ] ->
            String.toInt number |> Maybe.map AboutRequest

        [ "modhash", number ] ->
            String.toInt number |> Maybe.map ModhashRequest

        [ "allowadults", number ] ->
            String.toInt number |> Maybe.map AllowAdultsRequest

        [ "name", number ] ->
            String.toInt number |> Maybe.map NameRequest

        [ "picture", number ] ->
            String.toInt number |> Maybe.map PictureRequest

        [ "old", number, "received", pages ] ->
            Maybe.map2
                (\n after -> OldRequest n Reddit.Messages.ReceivedBox after)
                (String.toInt number)
                (String.toInt pages)

        [ "old", number, "sent", pages ] ->
            Maybe.map2
                (\n after -> OldRequest n Reddit.Messages.SentBox after)
                (String.toInt number)
                (String.toInt pages)

        [ "token", number ] ->
            String.toInt number |> Maybe.map ChatTokenRequest

        [ "chatlogin", number ] ->
            String.toInt number |> Maybe.map ChatLoginRequest

        [ "sync", number, "kept" ] ->
            String.toInt number |> Maybe.map (\n -> SyncRequest n KeptLogin)

        [ "sync", number, "new" ] ->
            String.toInt number |> Maybe.map (\n -> SyncRequest n NewLogin)

        [ "older", number ] ->
            String.toInt number |> Maybe.map OlderRequest

        _ ->
            Nothing


userAgent : ( String, String )
userAgent =
    ( "User-Agent", "linux:elm-os-reddit:1.0 (personal reader)" )


fetchFromReddit : String -> RequestId -> String -> Effect
fetchFromReddit cookie requestId url =
    Fetch requestId url (redditHeaders cookie)


redditHeaders : String -> List ( String, String )
redditHeaders cookie =
    [ userAgent, ( "Cookie", "reddit_session=" ++ cookie ) ]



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

        Reddit.Types.AllowAdultsButton ->
            askForModhash model

        Reddit.Types.MessagesButton ->
            open Reddit.Api.ChatsScreen model

        Reddit.Types.ChatsButton ->
            messagesTab Reddit.Api.ChatsScreen model

        Reddit.Types.OldMessagesButton ->
            messagesTab Reddit.Api.OldMessagesScreen model

        Reddit.Types.ConversationButton index ->
            openConversation index model

        Reddit.Types.OlderButton ->
            loadOlder model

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
                    open
                        (Reddit.Api.ThreadScreen (post.permalink ++ Reddit.CommentId.toString more.parent ++ "/"))
                        model

                _ ->
                    ( model, [] )

        Reddit.Types.PostLink ->
            -- Main finds the link under the mouse and gives it to `openLink`.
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
    if
        (event.alt && press.key == Keyboard.ArrowLeft)
            || (press.key
                    == Keyboard.Escape
                    && not (typing Reddit.Types.SubredditInput)
                    && not (typing Reddit.Types.CookieInput)
               )
    then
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

        Reddit.Api.ChatsScreen ->
            ( model, [] )

        Reddit.Api.ChatScreen _ ->
            ( model, [] )

        Reddit.Api.OldMessagesScreen ->
            ( model, [] )

        Reddit.Api.OldMessageScreen _ ->
            ( model, [] )


{-| The chats or the old messages, in place of the other, so Back doesn't step through them.
-}
messagesTab : Reddit.Api.Screen -> Model -> ( Model, List Effect )
messagesTab screen model =
    if screen == model.visit.screen then
        refresh model

    else
        let
            shown : Model
            shown =
                { model | visit = newVisit model.counter screen, counter = model.counter + 1 }
        in
        -- The old messages don't change, so they are got once (Refresh gets them again).
        if screen == Reddit.Api.OldMessagesScreen && not (SeqDict.isEmpty model.oldMessages) then
            ( shown, [] )

        else
            load shown


{-| The conversation at this place in the list, scrolled to its newest message.
-}
openConversation : Int -> Model -> ( Model, List Effect )
openConversation index model =
    let
        screen : Maybe Reddit.Api.Screen
        screen =
            case model.visit.screen of
                Reddit.Api.ChatsScreen ->
                    Array.get index (Array.fromList (Reddit.Messages.sortedRooms model.chats))
                        |> Maybe.map (\( room, _ ) -> Reddit.Api.ChatScreen room)

                Reddit.Api.OldMessagesScreen ->
                    Array.get index (Array.fromList (Reddit.Messages.conversations model.name model.oldMessages))
                        |> Maybe.map (\conversation -> Reddit.Api.OldMessageScreen conversation.id)

                Reddit.Api.ListingScreen _ _ ->
                    Nothing

                Reddit.Api.ThreadScreen _ ->
                    Nothing

                Reddit.Api.ChatScreen _ ->
                    Nothing

                Reddit.Api.OldMessageScreen _ ->
                    Nothing
    in
    case screen of
        Just conversation ->
            ( { model
                | visit = newVisit model.counter conversation
                , back = List.take maxBack (model.visit :: model.back)
                , counter = model.counter + 1
              }
            , [ ScrollToEnd model.counter ]
            )

        Nothing ->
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
            case visit.screen of
                Reddit.Api.ListingScreen _ _ ->
                    loadIfEmpty shown

                Reddit.Api.ThreadScreen _ ->
                    loadIfEmpty shown

                -- The messages are kept apart from the screens, so they are there.
                Reddit.Api.ChatsScreen ->
                    ( shown, [] )

                Reddit.Api.ChatScreen _ ->
                    ( shown, [] )

                Reddit.Api.OldMessagesScreen ->
                    ( shown, [] )

                Reddit.Api.OldMessageScreen _ ->
                    ( shown, [] )

        [] ->
            ( model, [] )


{-| Loads the screen shown again, and the pictures that failed, and who is logged in if that
isn't known.
-}
refresh : Model -> ( Model, List Effect )
refresh model =
    let
        ( loading, effects ) =
            load { model | pictures = SeqDict.filter (\_ picture -> picture.state /= PictureFailed) model.pictures }
    in
    case ( model.cookie, model.name ) of
        ( Just cookie, Nothing ) ->
            ( loading, fetchFromReddit cookie (NameRequest loading.counter) Reddit.Api.meUrl :: effects )

        _ ->
            ( loading, effects )


load : Model -> ( Model, List Effect )
load model =
    case model.cookie of
        Just cookie ->
            case model.visit.screen of
                Reddit.Api.ListingScreen _ _ ->
                    loadPosts cookie model

                Reddit.Api.ThreadScreen _ ->
                    loadPosts cookie model

                Reddit.Api.ChatsScreen ->
                    loadChats cookie model

                Reddit.Api.ChatScreen _ ->
                    loadChats cookie model

                Reddit.Api.OldMessagesScreen ->
                    loadOldMessages cookie model

                Reddit.Api.OldMessageScreen _ ->
                    loadOldMessages cookie model

        Nothing ->
            ( model, [] )


loadIfEmpty : Model -> ( Model, List Effect )
loadIfEmpty model =
    if List.isEmpty model.visit.posts && model.visit.waiting == NotWaiting then
        load model

    else
        fetchPictures model


loadPosts : String -> Model -> ( Model, List Effect )
loadPosts cookie model =
    let
        ( visit, effects ) =
            askForPosts cookie model.counter model.visit
    in
    ( { model | visit = visit, counter = model.counter + 1 }, effects )


askForPosts : String -> Int -> Visit -> ( Visit, List Effect )
askForPosts cookie number visit =
    case Reddit.Api.screenUrl visit.screen Nothing of
        Just url ->
            ( { visit | waiting = WaitingForPosts number, problem = Nothing }
            , [ fetchFromReddit cookie (PostsRequest number) url ]
            )

        Nothing ->
            ( visit, [] )


{-| The first step of telling Reddit that the person is over 18, for the subreddit shown.
-}
askForModhash : Model -> ( Model, List Effect )
askForModhash model =
    let
        visit : Visit
        visit =
            model.visit
    in
    case ( model.cookie, visit.problem ) of
        ( Just cookie, Just (AdultsOnly _) ) ->
            ( { model
                | visit = { visit | waiting = WaitingForPosts model.counter, problem = Nothing }
                , counter = model.counter + 1
              }
            , [ fetchFromReddit cookie (ModhashRequest model.counter) Reddit.Api.meUrl ]
            )

        _ ->
            ( model, [] )


loadOldMessages : String -> Model -> ( Model, List Effect )
loadOldMessages cookie model =
    ( { model | oldLoading = Loading model.counter, counter = model.counter + 1 }
    , [ fetchMail cookie model.counter Reddit.Messages.ReceivedBox 0 Nothing ]
    )


fetchMail : String -> Int -> Reddit.Messages.MailBox -> Int -> Maybe String -> Effect
fetchMail cookie number box pages after =
    fetchFromReddit cookie (OldRequest number box pages) (Reddit.Messages.mailBoxUrl box after)


loadChats : String -> Model -> ( Model, List Effect )
loadChats cookie model =
    let
        number : Int
        number =
            model.counter

        loading : Model
        loading =
            { model | chatLoading = Loading number, counter = number + 1, older = Nothing }
    in
    ( loading
    , case model.chatLogin of
        Just login ->
            [ sync number KeptLogin login ]

        Nothing ->
            [ askForToken number cookie ]
    )


sync : Int -> SyncLogin -> Reddit.Messages.ChatLogin -> Effect
sync number login chatLogin =
    Fetch (SyncRequest number login) Reddit.Messages.syncUrl (chatHeaders chatLogin)


chatHeaders : Reddit.Messages.ChatLogin -> List ( String, String )
chatHeaders login =
    [ userAgent, ( "Authorization", "Bearer " ++ login.accessToken ) ]


askForToken : Int -> String -> Effect
askForToken number cookie =
    Send (ChatTokenRequest number)
        Reddit.Messages.chatTokenUrl
        [ userAgent
        , ( "Cookie", "reddit_session=" ++ cookie ++ "; csrf_token=" ++ Reddit.Messages.csrfToken )
        , ( "Content-Type", "application/json" )

        -- Without it the answer is 403, {"error":"Forbidden"}, whoever asks.
        , ( "Origin", "https://www.reddit.com" )
        ]
        Reddit.Messages.chatTokenBody


loadOlder : Model -> ( Model, List Effect )
loadOlder model =
    case model.visit.screen of
        Reddit.Api.ChatScreen room ->
            case model.chatLogin of
                Just login ->
                    case SeqDict.get room model.chats |> Maybe.andThen .before of
                        Just before ->
                            ( { model
                                | older = Just { room = room, loading = Loading model.counter }
                                , counter = model.counter + 1
                              }
                            , [ Fetch
                                    (OlderRequest model.counter)
                                    (Reddit.Messages.historyUrl room before)
                                    (chatHeaders login)
                              ]
                            )

                        Nothing ->
                            ( model, [] )

                Nothing ->
                    ( model, [] )

        Reddit.Api.ChatsScreen ->
            ( model, [] )

        Reddit.Api.OldMessagesScreen ->
            ( model, [] )

        Reddit.Api.OldMessageScreen _ ->
            ( model, [] )

        Reddit.Api.ListingScreen _ _ ->
            ( model, [] )

        Reddit.Api.ThreadScreen _ ->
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
            case Reddit.Api.screenUrl visit.screen (Just after) of
                Just url ->
                    ( { model
                        | visit = { visit | waiting = WaitingForMore model.counter, problem = Nothing }
                        , counter = model.counter + 1
                      }
                    , [ fetchFromReddit cookie (PostsRequest model.counter) url ]
                    )

                Nothing ->
                    ( model, [] )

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
                ( answered, asked ) =
                    changeWaiting number (gotScreen model.counter result) model

                ( shown, fetches ) =
                    fetchPictures answered
            in
            ( shown, asked ++ fetches )

        AboutRequest number ->
            changeWaiting number (gotAbout model.counter result) model

        ModhashRequest number ->
            changeWaiting number (gotModhash model.counter result) model

        AllowAdultsRequest number ->
            changeWaiting number (gotAllowAdults model.counter result) model

        OldRequest number box pages ->
            gotMail number box pages result model

        ChatTokenRequest number ->
            gotToken number result model

        ChatLoginRequest number ->
            gotChatLogin number result model

        SyncRequest number login ->
            gotSync number login result model

        OlderRequest number ->
            gotOlder number result model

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

        AboutRequest _ ->
            model

        ModhashRequest _ ->
            model

        AllowAdultsRequest _ ->
            model

        NameRequest _ ->
            model

        OldRequest _ _ _ ->
            model

        ChatTokenRequest _ ->
            model

        ChatLoginRequest _ ->
            model

        SyncRequest _ _ ->
            model

        OlderRequest _ ->
            model


{-| What a response holds, or what to tell the person instead.
-}
responseText : Result Effect.HttpError Effect.HttpResponse -> Result String String
responseText result =
    case result of
        Ok response ->
            if response.status == 401 || response.status == 403 then
                Err (Reddit.Api.refusal response.status (Effect.bodyToString response.body |> Maybe.withDefault ""))

            else if response.status == 404 then
                Err "Reddit has nothing there."

            else if response.status == 429 then
                -- It allows 100 in ten minutes (its x-ratelimit headers).
                Err "Too many requests: Reddit wants a break of up to 10 minutes. Then refresh."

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
    { visit | waiting = NotWaiting, problem = Just (Problem error) }


gotMail :
    Int
    -> Reddit.Messages.MailBox
    -> Int
    -> Result Effect.HttpError Effect.HttpResponse
    -> Model
    -> ( Model, List Effect )
gotMail number box pages result model =
    case model.cookie of
        Just cookie ->
            if model.oldLoading /= Loading number then
                ( model, [] )

            else
                case decodeBody Reddit.Messages.decodeMailBox result of
                    Ok page ->
                        let
                            got : Model
                            got =
                                { model
                                    | oldMessages =
                                        List.foldl
                                            (\message -> SeqDict.insert message.id message)
                                            model.oldMessages
                                            page.messages
                                }

                            next : Maybe Effect
                            next =
                                case page.after of
                                    Just after ->
                                        if pages + 1 < maxMailPages then
                                            Just (fetchMail cookie number box (pages + 1) (Just after))

                                        else
                                            otherBox cookie number box

                                    Nothing ->
                                        otherBox cookie number box
                        in
                        case next of
                            Just fetch ->
                                ( got, [ fetch ] )

                            Nothing ->
                                ( { got | oldLoading = NotLoading }, [] )

                    Err error ->
                        ( { model | oldLoading = LoadFailed ("Old messages: " ++ error) }, [] )

        Nothing ->
            ( model, [] )


{-| The sent messages follow the received ones.
-}
otherBox : String -> Int -> Reddit.Messages.MailBox -> Maybe Effect
otherBox cookie number box =
    case box of
        Reddit.Messages.ReceivedBox ->
            Just (fetchMail cookie number Reddit.Messages.SentBox 0 Nothing)

        Reddit.Messages.SentBox ->
            Nothing


chatFailed : String -> String -> Model -> ( Model, List Effect )
chatFailed step error model =
    ( { model | chatLoading = LoadFailed (step ++ ": " ++ error) }, [] )


gotToken : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotToken number result model =
    if model.chatLoading /= Loading number then
        ( model, [] )

    else
        case decodeBody Reddit.Messages.decodeChatToken result of
            Ok token ->
                ( model
                , [ Send (ChatLoginRequest number)
                        Reddit.Messages.loginUrl
                        [ userAgent, ( "Content-Type", "application/json" ) ]
                        (Reddit.Messages.loginBody token)
                  ]
                )

            Err error ->
                chatFailed "Chat token from reddit.com" error model


gotChatLogin : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotChatLogin number result model =
    if model.chatLoading /= Loading number then
        ( model, [] )

    else
        case decodeBody Reddit.Messages.decodeChatLogin result of
            Ok login ->
                ( { model | chatLogin = Just login }, [ sync number NewLogin login ] )

            Err error ->
                chatFailed "Chat login" error model


gotSync : Int -> SyncLogin -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotSync number login result model =
    case model.cookie of
        Just cookie ->
            if model.chatLoading /= Loading number then
                ( model, [] )

            else
                case login of
                    KeptLogin ->
                        -- The kept login has run out.
                        if isUnauthorized result then
                            ( { model | chatLogin = Nothing }, [ askForToken number cookie ] )

                        else
                            gotChats result model

                    NewLogin ->
                        gotChats result model

        Nothing ->
            ( model, [] )


gotChats : Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotChats result model =
    case decodeBody Reddit.Messages.decodeSync result of
        Ok sent ->
            ( { model | chats = Reddit.Messages.mergeSync sent model.chats, chatLoading = NotLoading }
            , if isChatScreen model.visit.screen then
                [ ScrollToEnd model.visit.number ]

              else
                []
            )

        Err error ->
            chatFailed "Chats" error model


isChatScreen : Reddit.Api.Screen -> Bool
isChatScreen screen =
    case screen of
        Reddit.Api.ChatScreen _ ->
            True

        Reddit.Api.ChatsScreen ->
            False

        Reddit.Api.OldMessagesScreen ->
            False

        Reddit.Api.OldMessageScreen _ ->
            False

        Reddit.Api.ListingScreen _ _ ->
            False

        Reddit.Api.ThreadScreen _ ->
            False


isUnauthorized : Result Effect.HttpError Effect.HttpResponse -> Bool
isUnauthorized result =
    case result of
        Ok response ->
            response.status == 401

        Err _ ->
            False


gotOlder : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotOlder number result model =
    case model.older of
        Just older ->
            if older.loading /= Loading number then
                ( model, [] )

            else
                case decodeBody Reddit.Messages.decodeHistory result of
                    Ok history ->
                        ( { model
                            | chats =
                                SeqDict.update
                                    older.room
                                    (Maybe.map (Reddit.Messages.mergeHistory history))
                                    model.chats
                            , older = Nothing
                          }
                        , []
                        )

                    Err error ->
                        ( { model | older = Just { older | loading = LoadFailed ("Older messages: " ++ error) } }, [] )

        Nothing ->
            ( model, [] )


{-| Changes the screen that waits for the answer to the request with this number: at most one
does, the one shown or one behind it.
-}
changeWaiting : Int -> (String -> Visit -> ( Visit, List Effect )) -> Model -> ( Model, List Effect )
changeWaiting number change model =
    case model.cookie of
        Just cookie ->
            let
                changeOne : Visit -> ( Visit, List Effect )
                changeOne visit =
                    if visit.waiting == WaitingForPosts number || visit.waiting == WaitingForMore number then
                        change cookie visit

                    else
                        ( visit, [] )

                ( visit2, effects ) =
                    changeOne model.visit

                ( back, backEffects ) =
                    List.map changeOne model.back |> List.unzip
            in
            ( { model | visit = visit2, back = back, counter = model.counter + 1 }, effects ++ List.concat backEffects )

        Nothing ->
            ( model, [] )


{-| The answer to a screen's request. If it isn't what was asked for, `next` is the number of
the request that finds out why.
-}
gotScreen : Int -> Result Effect.HttpError Effect.HttpResponse -> String -> Visit -> ( Visit, List Effect )
gotScreen next result cookie visit =
    case visit.screen of
        Reddit.Api.ListingScreen listing _ ->
            case
                responseText result
                    |> Result.andThen (\body -> Result.fromMaybe runOut (Reddit.Api.readListingPage body))
            of
                Ok page ->
                    ( addPosts page.posts page.next visit, [] )

                Err error ->
                    case ( listing, result ) of
                        ( Reddit.Api.Subreddit name, Ok response ) ->
                            if response.status == 429 then
                                ( failed error visit, [] )

                            else
                                ( { visit | waiting = WaitingForPosts next }
                                , [ fetchFromReddit cookie (AboutRequest next) (Reddit.Api.aboutUrl name) ]
                                )

                        _ ->
                            ( failed error visit, [] )

        Reddit.Api.ThreadScreen _ ->
            case decodeBody Reddit.Api.decodeThread result of
                Ok { post, comments } ->
                    ( { visit | posts = [ post ], comments = comments, waiting = NotWaiting }, [] )

                Err error ->
                    ( failed error visit, [] )

        Reddit.Api.ChatsScreen ->
            ( visit, [] )

        Reddit.Api.ChatScreen _ ->
            ( visit, [] )

        Reddit.Api.OldMessagesScreen ->
            ( visit, [] )

        Reddit.Api.OldMessageScreen _ ->
            ( visit, [] )


{-| What Reddit says of the subreddit whose listing didn't come. Under a name that isn't in
Reddit's own capitals none comes, so then it is asked for under that one.
-}
gotAbout : Int -> Result Effect.HttpError Effect.HttpResponse -> String -> Visit -> ( Visit, List Effect )
gotAbout next result cookie visit =
    case visit.screen of
        Reddit.Api.ListingScreen (Reddit.Api.Subreddit name) sort ->
            case ( decodeBody Reddit.Api.decodeAbout result, result ) of
                ( Ok about, _ ) ->
                    if about.name /= name then
                        askForPosts cookie
                            next
                            { visit | screen = Reddit.Api.ListingScreen (Reddit.Api.Subreddit about.name) sort }

                    else if about.forAdults then
                        ( { visit | waiting = NotWaiting, problem = Just (AdultsOnly name) }, [] )

                    else
                        ( failed "Reddit answered with another page than the posts." visit, [] )

                ( Err error, Ok response ) ->
                    ( failed
                        (case
                            Reddit.Api.closedReason
                                name
                                (Effect.bodyToString response.body |> Maybe.withDefault "")
                         of
                            Just reason ->
                                reason

                            Nothing ->
                                -- A name nobody has is sent on to a search, which gives a web
                                -- page. (To a login that has run out, the answer is 403.)
                                if response.status == 200 || response.status == 404 then
                                    "There is no r/" ++ name ++ "."

                                else
                                    error
                        )
                        visit
                    , []
                    )

                ( Err error, Err _ ) ->
                    ( failed error visit, [] )

        _ ->
            ( failed runOut visit, [] )


gotModhash : Int -> Result Effect.HttpError Effect.HttpResponse -> String -> Visit -> ( Visit, List Effect )
gotModhash next result cookie visit =
    case ( visit.screen, decodeBody Reddit.Api.decodeModhash result ) of
        ( Reddit.Api.ListingScreen (Reddit.Api.Subreddit name) _, Ok modhash ) ->
            ( { visit | waiting = WaitingForPosts next }
            , [ Send (AllowAdultsRequest next)
                    (Reddit.Api.allowAdultsUrl name)
                    (( "Content-Type", "application/x-www-form-urlencoded" ) :: redditHeaders cookie)
                    (Reddit.Api.allowAdultsBody modhash)
              ]
            )

        ( _, Err error ) ->
            ( failed error visit, [] )

        ( _, Ok _ ) ->
            ( failed runOut visit, [] )


{-| Reddit has heard that the person is over 18. It sends on to the subreddit, but the login
isn't sent along with that, so the listing is asked for again.
-}
gotAllowAdults : Int -> Result Effect.HttpError Effect.HttpResponse -> String -> Visit -> ( Visit, List Effect )
gotAllowAdults next result cookie visit =
    case responseText result of
        Ok _ ->
            askForPosts cookie next visit

        Err error ->
            ( failed error visit, [] )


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

                    Reddit.Api.ChatsScreen ->
                        []

                    Reddit.Api.ChatScreen _ ->
                        []

                    Reddit.Api.OldMessagesScreen ->
                        []

                    Reddit.Api.OldMessageScreen _ ->
                        []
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
                    | pictures =
                        SeqDict.insert
                            picture.url
                            { number = model2.counter, state = PictureLoading }
                            model2.pictures
                    , counter = model2.counter + 1
                  }
                  -- Pictures need no login, so the cookie isn't sent to their server.
                , Fetch
                    (PictureRequest model2.counter)
                    picture.url
                    [ userAgent, ( "Accept", "image/jpeg,image/png,*/*;q=0.1" ) ]
                    :: fetches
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

        Reddit.Api.ChatsScreen ->
            ( 400, 300 )

        Reddit.Api.ChatScreen _ ->
            ( 400, 300 )

        Reddit.Api.OldMessagesScreen ->
            ( 400, 300 )

        Reddit.Api.OldMessageScreen _ ->
            ( 400, 300 )


textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 250, masked = False }


cookieStyle : TextInput.Style
cookieStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 250, masked = True }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen, Layout.EighthScreen ]


view : SavedPictures.Model -> Coord Units.UiPixels -> Maybe Time.Posix -> Maybe Int -> Model -> Ui.Element UiId
view savedPictures windowSize time utcOffsetMinutes model =
    let
        header : Ui.TargetSize -> Ui.Element UiId
        header =
            Ui.customText2 Sprite.Small
                [ { text = "Reddit"
                  , color = Color.textColor
                  , font = Sprite.Sans Sprite.Bold
                  , decorations = []
                  , link = Nothing
                  }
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
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (Ui.columnFromTop
            gap
            (header
                :: (case model.cookie of
                        Just _ ->
                            readerView savedPictures time utcOffsetMinutes model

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
    , dimText "3. Copy the value of reddit_session, send it to yourself (in at-chat, say) and paste it here:"
    , Ui.rowFromLeft
        gap
        [ Ui.fixed2 (Ui.textInput { id = UiId.Reddit Reddit.Types.CookieInput, style = cookieStyle, isValid = True })
        , \_ -> Ui.button { id = UiId.Reddit Reddit.Types.LoginButton, pad = Ui.padXY 6 0 } (Ui.text "Log in")
        ]
    , case model.loginProblem of
        Just problem ->
            Ui.colorText2 Color.errorColor problem

        Nothing ->
            Ui.fixed2 Ui.empty
    , dimText "The cookie is stored on this device unencrypted. Anyone who has it can use your account."
    ]


readerView : SavedPictures.Model -> Maybe Time.Posix -> Maybe Int -> Model -> List (Ui.TargetSize -> Ui.Element UiId)
readerView savedPictures time utcOffsetMinutes model =
    let
        visit : Visit
        visit =
            model.visit

        state : { busy : Bool, problem : Maybe String }
        state =
            progress model

        status : Ui.TargetSize -> Ui.Element UiId
        status =
            if state.busy then
                Ui.ellipsisText2 { color = Color.dimTextColor, font = Sprite.Sans Sprite.Regular } "Loading..."

            else
                Ui.fixed2 Ui.empty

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

                Reddit.Api.ChatsScreen ->
                    ( "Messages", [ messageTabs True ] )

                Reddit.Api.OldMessagesScreen ->
                    ( "Messages", [ messageTabs False ] )

                Reddit.Api.ChatScreen room ->
                    ( case SeqDict.get room model.chats of
                        Just chat ->
                            Reddit.Messages.roomTitle (Maybe.map .userId model.chatLogin) chat

                        Nothing ->
                            "Chat"
                    , []
                    )

                Reddit.Api.OldMessageScreen id ->
                    ( case findConversation id model of
                        Just conversation ->
                            conversation.other ++ ": " ++ conversation.subject

                        Nothing ->
                            "Message"
                    , []
                    )

        content : List (Ui.TargetSize -> Ui.Element UiId)
        content =
            case visit.screen of
                Reddit.Api.ListingScreen _ _ ->
                    postViews savedPictures time model

                Reddit.Api.ThreadScreen _ ->
                    postViews savedPictures time model

                Reddit.Api.ChatsScreen ->
                    chatRows time model

                Reddit.Api.OldMessagesScreen ->
                    oldMessageRows time model

                Reddit.Api.ChatScreen room ->
                    chatView utcOffsetMinutes room model

                Reddit.Api.OldMessageScreen id ->
                    case findConversation id model of
                        Just conversation ->
                            List.map
                                (\message -> messageView utcOffsetMinutes message.from message.created message.body)
                                conversation.messages

                        Nothing ->
                            []
    in
    [ Ui.rowFromLeft
        gap
        [ Ui.fixed2
            (Ui.textInput { id = UiId.Reddit Reddit.Types.SubredditInput, style = textInputStyle, isValid = True })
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
        , button Reddit.Types.MessagesButton "Messages" Color.textColor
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
    , case state.problem of
        Just problem ->
            Ui.colorText2 Color.errorColor problem

        Nothing ->
            Ui.fixed2 Ui.empty
    , Ui.viewport2
        (UiId.Reddit (Reddit.Types.PostsViewport visit.number))
        (Ui.column2 postSpacing content)
    ]


postViews : SavedPictures.Model -> Maybe Time.Posix -> Model -> List (Ui.TargetSize -> Ui.Element UiId)
postViews savedPictures time model =
    List.indexedMap (postView savedPictures time model) model.visit.posts
        ++ commentViews time model.visit
        ++ footer model.visit


{-| Whether the screen shown is waiting for something, and what went wrong getting it.
-}
progress : Model -> { busy : Bool, problem : Maybe String }
progress model =
    case model.visit.screen of
        Reddit.Api.ListingScreen _ _ ->
            postsProgress model.visit

        Reddit.Api.ThreadScreen _ ->
            postsProgress model.visit

        Reddit.Api.ChatsScreen ->
            loadingProgress model.chatLoading

        Reddit.Api.ChatScreen room ->
            case model.older of
                Just older ->
                    if older.room == room && model.chatLoading == NotLoading then
                        loadingProgress older.loading

                    else
                        loadingProgress model.chatLoading

                Nothing ->
                    loadingProgress model.chatLoading

        Reddit.Api.OldMessagesScreen ->
            loadingProgress model.oldLoading

        Reddit.Api.OldMessageScreen _ ->
            loadingProgress model.oldLoading


postsProgress : Visit -> { busy : Bool, problem : Maybe String }
postsProgress visit =
    { busy = visit.waiting /= NotWaiting && visit.problem == Nothing, problem = Maybe.map problemText visit.problem }


problemText : Problem -> String
problemText problem =
    case problem of
        Problem text ->
            text

        AdultsOnly name ->
            "r/" ++ name ++ " is only for people over 18, and Reddit asks you to say that you are."


loadingProgress : Loading -> { busy : Bool, problem : Maybe String }
loadingProgress loading =
    case loading of
        NotLoading ->
            { busy = False, problem = Nothing }

        Loading _ ->
            { busy = True, problem = Nothing }

        LoadFailed problem ->
            { busy = False, problem = Just problem }


{-| The choice between chats and the old private messages.
-}
messageTabs : Bool -> Ui.TargetSize -> Ui.Element UiId
messageTabs chatsShown =
    Ui.radioRow (Ui.padXY 6 0)
        [ { id = UiId.Reddit Reddit.Types.ChatsButton, isSelected = chatsShown, label = Ui.text "Chat" }
        , { id = UiId.Reddit Reddit.Types.OldMessagesButton, isSelected = not chatsShown, label = Ui.text "Old inbox" }
        ]
        |> Ui.fixed2


{-| A conversation in the list of them: who with, how long since the last message, and a
line of it.
-}
conversationRow : Maybe Time.Posix -> Int -> String -> Int -> String -> Ui.TargetSize -> Ui.Element UiId
conversationRow time index title latest line =
    textButton (Reddit.Types.ConversationButton index)
        (Ui.column2
            2
            [ Ui.customText2 Sprite.Small
                [ segment Color.textColor (Sprite.Sans Sprite.Bold) title
                , segment Color.dimTextColor
                    (Sprite.Sans Sprite.Regular)
                    (if latest == 0 then
                        ""

                     else
                        "  " ++ Clock.age time latest
                    )
                ]
            , Ui.ellipsisText2 { color = Color.dimTextColor, font = Sprite.Sans Sprite.Regular }
                (String.join " " (String.lines (String.left 300 line)))
            ]
        )


chatRows : Maybe Time.Posix -> Model -> List (Ui.TargetSize -> Ui.Element UiId)
chatRows time model =
    if SeqDict.isEmpty model.chats then
        noneYet "No chats." model.chatLoading

    else
        List.indexedMap
            (\index ( _, room ) ->
                let
                    title : String
                    title =
                        Reddit.Messages.roomTitle (Maybe.map .userId model.chatLogin) room
                in
                case List.head (List.reverse room.messages) of
                    Just last ->
                        conversationRow
                            time
                            index
                            title
                            last.sent
                            (Reddit.Messages.userName room last.sender ++ ": " ++ last.text)

                    Nothing ->
                        conversationRow time
                            index
                            title
                            0
                            (if room.invited then
                                "Message request"

                             else
                                "No messages"
                            )
            )
            (Reddit.Messages.sortedRooms model.chats)


oldMessageRows : Maybe Time.Posix -> Model -> List (Ui.TargetSize -> Ui.Element UiId)
oldMessageRows time model =
    if SeqDict.isEmpty model.oldMessages then
        noneYet "No old messages." model.oldLoading

    else
        List.indexedMap
            (\index conversation ->
                conversationRow time index conversation.other conversation.latest conversation.subject
            )
            (Reddit.Messages.conversations model.name model.oldMessages)


{-| What an empty list says, once it has been got.
-}
noneYet : String -> Loading -> List (Ui.TargetSize -> Ui.Element UiId)
noneYet text loading =
    case loading of
        NotLoading ->
            [ dimText text ]

        Loading _ ->
            []

        LoadFailed _ ->
            []


findConversation : Reddit.Messages.MessageId -> Model -> Maybe Reddit.Messages.Conversation
findConversation id model =
    Reddit.Messages.conversations model.name model.oldMessages
        |> List.filter (\conversation -> conversation.id == id)
        |> List.head


chatView : Maybe Int -> Reddit.Messages.RoomId -> Model -> List (Ui.TargetSize -> Ui.Element UiId)
chatView utcOffsetMinutes roomId model =
    case SeqDict.get roomId model.chats of
        Just room ->
            (if room.invited then
                [ dimText "A message request. Accept it on reddit.com to read it." ]

             else
                []
            )
                ++ (case room.before of
                        Just _ ->
                            [ if isLoadingOlder roomId model.older then
                                dimText "Loading older messages..."

                              else
                                smallButton Reddit.Types.OlderButton "Older messages"
                            ]

                        Nothing ->
                            []
                   )
                ++ List.map
                    (\message ->
                        messageView utcOffsetMinutes
                            (Reddit.Messages.userName room message.sender)
                            message.sent
                            (Reddit.Messages.messageBlocks message.text)
                    )
                    room.messages

        Nothing ->
            []


isLoadingOlder : Reddit.Messages.RoomId -> Maybe OlderMessages -> Bool
isLoadingOlder room older =
    case older of
        Just asked ->
            asked.room == room && (loadingProgress asked.loading).busy

        Nothing ->
            False


messageView : Maybe Int -> String -> Int -> List WebViewer.Types.Block -> Ui.TargetSize -> Ui.Element UiId
messageView utcOffsetMinutes sender sent body =
    let
        posix : Time.Posix
        posix =
            Time.millisToPosix (sent * 1000)

        day : String
        day =
            Clock.date (Date.fromPosix (Time.customZone (Maybe.withDefault 0 utcOffsetMinutes) []) posix)
    in
    Ui.column2
        4
        (Ui.customText2 Sprite.Small
            [ segment Color.textColor (Sprite.Sans Sprite.Bold) sender
            , segment
                Color.dimTextColor
                (Sprite.Sans Sprite.Regular)
                ("  " ++ day ++ ", " ++ Clock.timeOnly utcOffsetMinutes posix)
            ]
            :: bodyView body
        )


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
                    case visit.problem of
                        Just (AdultsOnly name) ->
                            [ smallButton Reddit.Types.AllowAdultsButton "I'm over 18, show it"
                            , dimText
                                ("Your Reddit account remembers this, for all such subreddits. If it doesn't work, open old.reddit.com/r/"
                                    ++ name
                                    ++ " in a browser where you are logged in, press \"continue\" there, and refresh here."
                                )
                            ]

                        Just (Problem _) ->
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

            Reddit.Api.ChatsScreen ->
                []

            Reddit.Api.ChatScreen _ ->
                []

            Reddit.Api.OldMessagesScreen ->
                []

            Reddit.Api.OldMessageScreen _ ->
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


pictureView :
    SavedPictures.Model
    -> String
    -> SeqDict String PictureEntry
    -> ( Int, Int )
    -> Reddit.Api.Picture
    -> Ui.TargetSize
    -> Ui.Element UiId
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


postView :
    SavedPictures.Model
    -> Maybe Time.Posix
    -> Model
    -> Int
    -> Reddit.Api.Post
    -> Ui.TargetSize
    -> Ui.Element UiId
postView savedPictures time model index post =
    let
        inThread : Bool
        inThread =
            case model.visit.screen of
                Reddit.Api.ListingScreen _ _ ->
                    False

                Reddit.Api.ThreadScreen _ ->
                    True

                Reddit.Api.ChatsScreen ->
                    False

                Reddit.Api.ChatScreen _ ->
                    False

                Reddit.Api.OldMessagesScreen ->
                    False

                Reddit.Api.OldMessageScreen _ ->
                    False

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
                List.map
                    (pictureView savedPictures post.title model.pictures (pictureBox model.visit.screen))
                    post.pictures

            else
                List.map
                    (pictureView savedPictures post.title model.pictures (pictureBox model.visit.screen))
                    (List.take 1 post.pictures)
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
                    [ \_ ->
                        textButton
                            (Reddit.Types.SubredditButton index)
                            (Ui.fixed2 (Ui.colorText Color.linkColor ("r/" ++ post.subreddit)))
                            { width = Nothing, height = Nothing }
                    , dimText ("u/" ++ post.author ++ "  " ++ Clock.age time post.created)
                    ]
              , textButton (Reddit.Types.TitleButton index) title
              ]
            , case post.url of
                Just url ->
                    [ linkView
                        [ { text = post.domain
                          , color = Color.linkColor
                          , font = Sprite.Sans Sprite.Regular
                          , decorations = [ Sprite.Underline ]
                          , link = Just url
                          }
                        ]
                    ]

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
                                (plural post.score "point" "points"
                                    ++ "   "
                                    ++ plural post.comments "comment" "comments"
                                )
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
