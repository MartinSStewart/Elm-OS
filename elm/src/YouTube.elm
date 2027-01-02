module YouTube exposing
    ( Effect(..)
    , Model
    , OutMsg(..)
    , Page(..)
    , PictureAddress(..)
    , PictureEntry
    , PictureState
    , RequestId(..)
    , Subtitles(..)
    , Visit
    , Waiting
    , Watched
    , audio
    , gotHttpRequest
    , gotPicture
    , init
    , isPlayingAt
    , isShowingVideo
    , onAppClose
    , onAppOpen
    , onClick
    , onFrame
    , onKey
    , onSlide
    , onTextInput
    , openLink
    , requestIdToString
    , stringToRequestId
    , textInputStyle
    , videoFiles
    , view
    , windowSizes
    )

{-| The YouTube app: searches, plays videos, and subscribes to channels, without an account, on YouTube and also Vimeo and
bilibili. The subscriptions and what was watched are only kept here.

YouTube/Api.elm, YouTube/Vimeo.elm and YouTube/Bilibili.elm are how it talks to the sites, and YouTube/Player.elm plays a
video while it downloads. Vimeo can't be searched without an account, and bilibili's channels can't be listed.

-}

import App
import Array
import Audio exposing (Audio)
import Bytes exposing (Bytes)
import Clock
import Color exposing (Color)
import Coord exposing (Coord)
import Duration exposing (Duration)
import Effect
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Links
import Nonempty exposing (Nonempty(..))
import OneOrGreater
import Quantity
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import SoundVolume
import Sprite
import Streamed
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units
import VideoFile exposing (VideoFile)
import WebViewer.Picture
import YouTube.Api
import YouTube.Bilibili
import YouTube.Player
import YouTube.Subtitles
import YouTube.Types
import YouTube.Vimeo


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { visit : Visit
    , -- The pages Back goes to, the nearest first.
      back : List Visit
    , -- The pages Forward goes to again after Back, the nearest first.
      forward : List Visit
    , -- The video of the page shown, if that has one.
      player : Maybe YouTube.Player.Player
    , subscriptions : List YouTube.Api.Channel
    , -- The newest videos of the channels subscribed to, by the channels' ids.
      feeds : SeqDict YouTube.Types.ChannelId (List YouTube.Api.Video)
    , -- The channels whose newest videos were asked for, by the numbers of the requests.
      feedRequests : SeqDict Int YouTube.Types.ChannelId
    , -- The last watched first.
      history : List Watched
    , -- Which of YouTube's videos the subscriptions and its search results list.
      filter : YouTube.Types.Filter
    , -- The channels whose videos YouTube's search results leave out, with their names; empty while one isn't known.
      hiddenChannels : SeqDict YouTube.Types.ChannelId String
    , -- The hidden channels whose names were asked for, by the numbers of the requests.
      nameRequests : SeqDict Int YouTube.Types.ChannelId
    , -- The channels whose videos show the channel's picture instead of their own, while subscribed to.
      hiddenThumbnails : SeqSet YouTube.Types.ChannelId
    , -- The most lines a video's pictures should have (720 for 720p).
      quality : Int
    , -- The video takes the whole window.
      fillsWindow : Bool
    , showsSubtitles : Bool
    , -- Those of the player's video.
      subtitles : Subtitles
    , -- Whether "Copy link" was pressed since the page was opened, which its button then says.
      hasCopiedLink : Bool
    , -- The videos' and channels' pictures, by their addresses.
      pictures : SeqDict PictureAddress PictureEntry
    , -- The channels subscribed to whose pages were asked for to get their pictures, by the numbers of the requests.
      avatarRequests : SeqDict Int YouTube.Types.ChannelId
    , -- Counts the pages, requests and pictures, which tells them apart.
      counter : Int
    }


{-| A page and what has arrived for it.
-}
type alias Visit =
    { number : Int
    , page : Page
    , channel : Maybe YouTube.Api.Channel
    , items : List YouTube.Api.Item
    , more : Maybe String
    , waiting : Waiting
    , error : Maybe String
    }


type Page
    = SubscriptionsPage
    | HistoryPage
    | ResultsPage String
    | BilibiliResultsPage String
      -- What is watched most on bilibili now.
    | BilibiliPage
    | ChannelPage YouTube.Types.ChannelId
    | WatchPage YouTube.Api.Video
      -- The app's options: the hidden channels.
    | OptionsPage


type Waiting
    = NotWaiting
      -- For the page's list, to show in place of any there.
    | WaitingForList Int
      -- For more of it, to add.
    | WaitingForMore Int


type Subtitles
    = -- They are only asked for once they are to be shown.
      NotAsked
      -- By the number of the request.
    | WaitingForSubtitles Int
      -- None if the video has none.
    | GotSubtitles (List YouTube.Subtitles.Subtitle)
    | SubtitlesFailed String


{-| A video and where it was left, in milliseconds from its start (0 if it was watched to the end).
-}
type alias Watched =
    { video : YouTube.Api.Video, position : Int }


type PictureAddress
    = PictureAddress String


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded WebViewer.Picture.Stored
    | PictureFailed


type RequestId
    = ListRequest Int
    | FeedRequest Int
    | PictureRequest Int
    | PlayerRequest Int
    | SubtitlesRequest Int
    | NameRequest Int
    | AvatarRequest Int


{-| What Main does for the app: ask a server for something, or decode a picture in a worker.
-}
type Effect
    = Fetch RequestId YouTube.Api.Request
    | Decode RequestId (LargeData Bytes)


type OutMsg
    = NoOutMsg
    | Requests (List Effect)
      -- The app's volume, which Main keeps as the app list sets it too: to this level (0 to 1).
    | SetVolume Float
    | ToggleMute
      -- Put this on the clipboard.
    | Copy String


init : Model
init =
    { visit = newVisit 0 SubscriptionsPage
    , back = []
    , forward = []
    , player = Nothing
    , subscriptions = []
    , feeds = SeqDict.empty
    , feedRequests = SeqDict.empty
    , history = []
    , filter = YouTube.Types.AllVideos
    , hiddenChannels = SeqDict.empty
    , nameRequests = SeqDict.empty
    , hiddenThumbnails = SeqSet.empty
    , quality = 720
    , fillsWindow = False
    , showsSubtitles = False
    , subtitles = NotAsked
    , hasCopiedLink = False
    , pictures = SeqDict.empty
    , avatarRequests = SeqDict.empty
    , counter = 1
    }


newVisit : Int -> Page -> Visit
newVisit number page =
    { number = number
    , page = page
    , channel = Nothing
    , items = []
    , more = Nothing
    , waiting = NotWaiting
    , error = Nothing
    }


{-| How many pages Back can go to.
-}
maxBack : Int
maxBack =
    8


{-| How many videos the history has.
-}
maxHistory : Int
maxHistory =
    200


{-| How many of the newest videos of the channels subscribed to are shown.
-}
maxNewest : Int
maxNewest =
    60


requestIdToString : RequestId -> String
requestIdToString requestId =
    case requestId of
        ListRequest number ->
            "list_" ++ String.fromInt number

        FeedRequest number ->
            "feed_" ++ String.fromInt number

        PictureRequest number ->
            "picture_" ++ String.fromInt number

        PlayerRequest number ->
            "player_" ++ String.fromInt number

        SubtitlesRequest number ->
            "subtitles_" ++ String.fromInt number

        NameRequest number ->
            "name_" ++ String.fromInt number

        AvatarRequest number ->
            "avatar_" ++ String.fromInt number


stringToRequestId : List String -> Maybe RequestId
stringToRequestId parts =
    case parts of
        [ "list", number ] ->
            String.toInt number |> Maybe.map ListRequest

        [ "feed", number ] ->
            String.toInt number |> Maybe.map FeedRequest

        [ "picture", number ] ->
            String.toInt number |> Maybe.map PictureRequest

        [ "player", number ] ->
            String.toInt number |> Maybe.map PlayerRequest

        [ "subtitles", number ] ->
            String.toInt number |> Maybe.map SubtitlesRequest

        [ "name", number ] ->
            String.toInt number |> Maybe.map NameRequest

        [ "avatar", number ] ->
            String.toInt number |> Maybe.map AvatarRequest

        _ ->
            Nothing



-- EVENTS (see App.Handlers)


onAppOpen : App.Event YouTube.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    case model.visit.page of
        WatchPage _ ->
            -- It was paused when the window closed, and stays so.
            ( model, NoOutMsg )

        SubscriptionsPage ->
            load model |> toOutMsg

        HistoryPage ->
            load model |> toOutMsg

        OptionsPage ->
            load model |> toOutMsg

        ResultsPage _ ->
            show model |> toOutMsg

        BilibiliResultsPage _ ->
            show model |> toOutMsg

        BilibiliPage ->
            show model |> toOutMsg

        ChannelPage _ ->
            show model |> toOutMsg


onAppClose : App.Event YouTube.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose event model =
    ( rememberPosition event.time { model | player = Maybe.map (YouTube.Player.pause event.time) model.player }
    , NoOutMsg
    )


onClick : App.Event YouTube.Types.UiId -> YouTube.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id model =
    if id == YouTube.Types.MuteButton then
        ( model, ToggleMute )

    else if id == YouTube.Types.CopyLinkButton then
        copyLink model

    else
        click event id model |> toOutMsg


copyLink : Model -> ( Model, OutMsg )
copyLink model =
    case model.player of
        Just player ->
            ( { model | hasCopiedLink = True }, Copy (YouTube.Api.videoAddress (YouTube.Player.videoId player)) )

        Nothing ->
            ( model, NoOutMsg )


click : App.Event YouTube.Types.UiId -> YouTube.Types.UiId -> Model -> ( Model, List Effect )
click event id model =
    case id of
        YouTube.Types.SearchInput ->
            ( model, [] )

        YouTube.Types.SearchButton ->
            search ResultsPage event model

        YouTube.Types.SearchBilibiliButton ->
            search BilibiliResultsPage event model

        YouTube.Types.BilibiliButton ->
            open event.time BilibiliPage model

        YouTube.Types.VimeoButton ->
            open event.time vimeoPage model

        YouTube.Types.BackButton ->
            goBack event.time model

        YouTube.Types.ForwardButton ->
            goForward event.time model

        YouTube.Types.SubscriptionsButton ->
            open event.time SubscriptionsPage model

        YouTube.Types.HistoryButton ->
            open event.time HistoryPage model

        YouTube.Types.RefreshButton ->
            refresh model

        YouTube.Types.MoreButton ->
            loadMore model

        YouTube.Types.PageViewport _ ->
            ( model, [] )

        YouTube.Types.RelatedViewport ->
            ( model, [] )

        YouTube.Types.ItemButton index ->
            case itemAt index model of
                Just (YouTube.Api.VideoItem video) ->
                    open event.time (WatchPage video) model

                Just (YouTube.Api.ChannelItem channel) ->
                    open event.time (ChannelPage channel.id) model

                Nothing ->
                    ( model, [] )

        YouTube.Types.ItemChannelButton index ->
            case itemAt index model of
                Just (YouTube.Api.VideoItem video) ->
                    case video.channelId of
                        Just channelId ->
                            open event.time (ChannelPage channelId) model

                        Nothing ->
                            ( model, [] )

                Just (YouTube.Api.ChannelItem _) ->
                    ( model, [] )

                Nothing ->
                    ( model, [] )

        YouTube.Types.ChannelButton channelId ->
            open event.time (ChannelPage channelId) model

        YouTube.Types.SubscribeButton ->
            case channelShown model of
                Just channel ->
                    ( { model
                        | subscriptions =
                            if isSubscribed channel.id model then
                                List.filter (\subscribed -> subscribed.id /= channel.id) model.subscriptions

                            else
                                model.subscriptions ++ [ channel ]
                      }
                    , []
                    )

                Nothing ->
                    ( model, [] )

        YouTube.Types.FilterButton filter ->
            fetchPictures { model | filter = filter }

        YouTube.Types.HideChannelButton index ->
            case itemAt index model of
                Just (YouTube.Api.VideoItem video) ->
                    case video.channelId of
                        Just channelId ->
                            hideChannel channelId
                                -- "Somebody and 2 more" isn't the name of the one channel that is hidden.
                                (if String.endsWith " more" video.channel then
                                    ""

                                 else
                                    video.channel
                                )
                                model

                        Nothing ->
                            ( model, [] )

                Just (YouTube.Api.ChannelItem channel) ->
                    hideChannel channel.id channel.name model

                Nothing ->
                    ( model, [] )

        YouTube.Types.UnhideChannelButton channelId ->
            fetchPictures { model | hiddenChannels = SeqDict.remove channelId model.hiddenChannels }

        YouTube.Types.HideThumbnailsButton index ->
            case itemAt index model |> Maybe.andThen channelOf of
                Just channelId ->
                    toggleThumbnails channelId model

                Nothing ->
                    ( model, [] )

        YouTube.Types.ChannelThumbnailsButton ->
            case channelShown model of
                Just channel ->
                    toggleThumbnails channel.id model

                Nothing ->
                    ( model, [] )

        YouTube.Types.OptionsButton ->
            open event.time OptionsPage model

        YouTube.Types.OptionsViewport ->
            ( model, [] )

        YouTube.Types.ClearHistoryButton ->
            ( { model | history = [] }, [] )

        YouTube.Types.Picture ->
            changePlayer (YouTube.Player.playOrPause event.time) event.time model

        YouTube.Types.PlayButton ->
            changePlayer (YouTube.Player.playOrPause event.time) event.time model

        YouTube.Types.SeekBar ->
            ( model, [] )

        YouTube.Types.MuteButton ->
            -- `onClick` handles it.
            ( model, [] )

        YouTube.Types.CopyLinkButton ->
            -- `onClick` handles it.
            ( model, [] )

        YouTube.Types.VolumeSlider ->
            ( model, [] )

        YouTube.Types.WideButton ->
            ( { model | fillsWindow = not model.fillsWindow }, [] )

        YouTube.Types.SubtitlesButton ->
            fetchSubtitles { model | showsSubtitles = not model.showsSubtitles }

        YouTube.Types.QualityButton lines ->
            changePlayer (YouTube.Player.setQuality event.time lines) event.time { model | quality = lines }

        YouTube.Types.TryAgainButton ->
            changePlayer YouTube.Player.tryAgain event.time model

        YouTube.Types.TextLink ->
            -- Main finds the link under the mouse and gives it to `openLink`.
            ( model, [] )


{-| A link to a video or a channel, opened here; Nothing for any other.
-}
openLink : Maybe Time.Posix -> String -> Model -> Maybe ( Model, OutMsg )
openLink now url model =
    YouTube.Api.target url |> Maybe.map (\target -> openTarget now target model |> toOutMsg)


openTarget : Maybe Time.Posix -> YouTube.Api.Target -> Model -> ( Model, List Effect )
openTarget now target model =
    case target of
        YouTube.Api.VideoTarget id ->
            -- The player finds out the rest.
            open now
                (WatchPage
                    { id = id
                    , title = ""
                    , channel = ""
                    , channelId = Nothing
                    , thumbnail = ""
                    , length = ""
                    , views = ""
                    , age = YouTube.Api.Ago ""
                    , isShort = False
                    }
                )
                model

        YouTube.Api.ChannelTarget id ->
            open now (ChannelPage id) model


onKey : App.Event YouTube.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    let
        typing : Bool
        typing =
            event.focus == Just YouTube.Types.SearchInput

        skip : Int -> ( Model, OutMsg )
        skip seconds =
            changePlayer
                (\player -> YouTube.Player.goTo (YouTube.Player.position event.time player + seconds * 1000) player)
                event.time
                model
                |> toOutMsg

        button : YouTube.Types.UiId -> ( Model, OutMsg )
        button id =
            if press.repeat then
                ( model, NoOutMsg )

            else
                onClick event id model
    in
    if event.alt && press.key == Keyboard.ArrowLeft then
        button YouTube.Types.BackButton

    else if event.alt && press.key == Keyboard.ArrowRight then
        button YouTube.Types.ForwardButton

    else if event.ctrl && press.key == Keyboard.Character "r" then
        button YouTube.Types.RefreshButton

    else if event.ctrl || event.alt then
        ( model, NoOutMsg )

    else if typing then
        if press.key == Keyboard.Enter then
            button (searchButtonOf model.visit.page)

        else
            ( model, NoOutMsg )

    else if press.key == Keyboard.Escape then
        if model.fillsWindow && model.player /= Nothing then
            button YouTube.Types.WideButton

        else
            button YouTube.Types.BackButton

    else if model.player == Nothing then
        ( model, NoOutMsg )

    else
        case press.key of
            Keyboard.Spacebar ->
                button YouTube.Types.PlayButton

            Keyboard.Character "k" ->
                button YouTube.Types.PlayButton

            Keyboard.Character "f" ->
                button YouTube.Types.WideButton

            Keyboard.Character "s" ->
                button YouTube.Types.SubtitlesButton

            Keyboard.Character "c" ->
                button YouTube.Types.SubtitlesButton

            Keyboard.ArrowLeft ->
                skip -5

            Keyboard.ArrowRight ->
                skip 5

            Keyboard.Character "j" ->
                skip -10

            Keyboard.Character "l" ->
                skip 10

            Keyboard.Home ->
                changePlayer (YouTube.Player.goTo 0) event.time model |> toOutMsg

            _ ->
                ( model, NoOutMsg )


{-| What Enter in the search box presses: on bilibili's pages it searches bilibili.
-}
searchButtonOf : Page -> YouTube.Types.UiId
searchButtonOf page =
    case page of
        BilibiliPage ->
            YouTube.Types.SearchBilibiliButton

        BilibiliResultsPage _ ->
            YouTube.Types.SearchBilibiliButton

        SubscriptionsPage ->
            YouTube.Types.SearchButton

        HistoryPage ->
            YouTube.Types.SearchButton

        ResultsPage _ ->
            YouTube.Types.SearchButton

        ChannelPage _ ->
            YouTube.Types.SearchButton

        WatchPage _ ->
            YouTube.Types.SearchButton

        OptionsPage ->
            YouTube.Types.SearchButton


{-| The seek bar was moved: the video goes there. Or the volume's slider was.
-}
onSlide : App.Event YouTube.Types.UiId -> YouTube.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide event id level model =
    if id == YouTube.Types.SeekBar then
        changePlayer
            (\player -> YouTube.Player.goTo (round (level * toFloat (YouTube.Player.length player))) player)
            event.time
            model
            |> toOutMsg

    else if id == YouTube.Types.VolumeSlider then
        ( model, SetVolume level )

    else
        ( model, NoOutMsg )


{-| What is in the search box is read when Search is pressed.
-}
onTextInput : App.Event YouTube.Types.UiId -> YouTube.Types.UiId -> String -> Model -> ( Model, OutMsg )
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



-- PAGES


{-| What the page lists, in the order of the ids of its buttons: on the subscriptions and on YouTube's search results,
only what the filter lets through.
-}
itemsOf : Model -> Visit -> List YouTube.Api.Item
itemsOf model visit =
    case visit.page of
        SubscriptionsPage ->
            List.filter (passesFilter model.filter) (allItemsOf model visit) |> List.take maxNewest

        ResultsPage _ ->
            List.filter (\item -> passesFilter model.filter item && not (isHidden item model)) visit.items

        HistoryPage ->
            allItemsOf model visit

        BilibiliResultsPage _ ->
            allItemsOf model visit

        BilibiliPage ->
            allItemsOf model visit

        ChannelPage _ ->
            allItemsOf model visit

        WatchPage _ ->
            allItemsOf model visit

        OptionsPage ->
            allItemsOf model visit


isHidden : YouTube.Api.Item -> Model -> Bool
isHidden item model =
    case channelOf item of
        Just channelId ->
            SeqDict.member channelId model.hiddenChannels

        Nothing ->
            False


{-| The channel of a video, or the channel listed.
-}
channelOf : YouTube.Api.Item -> Maybe YouTube.Types.ChannelId
channelOf item =
    case item of
        YouTube.Api.VideoItem video ->
            video.channelId

        YouTube.Api.ChannelItem channel ->
            Just channel.id


hideChannel : YouTube.Types.ChannelId -> String -> Model -> ( Model, List Effect )
hideChannel channelId name model =
    fetchNames { model | hiddenChannels = SeqDict.insert channelId name model.hiddenChannels }
        |> withPictures


{-| The channel's videos show its picture instead of their own, or their own again.
-}
toggleThumbnails : YouTube.Types.ChannelId -> Model -> ( Model, List Effect )
toggleThumbnails channelId model =
    let
        hidden : SeqSet YouTube.Types.ChannelId
        hidden =
            if SeqSet.member channelId model.hiddenThumbnails then
                SeqSet.remove channelId model.hiddenThumbnails

            else
                SeqSet.insert channelId model.hiddenThumbnails
    in
    -- A channel subscribed to long ago may not have its picture yet.
    fetchAvatars { model | hiddenThumbnails = hidden } |> withPictures


{-| The channel whose picture this video shows instead of its own, if it does.
-}
shownInstead : YouTube.Api.Video -> Model -> Maybe YouTube.Api.Channel
shownInstead video model =
    case video.channelId of
        Just channelId ->
            if SeqSet.member channelId model.hiddenThumbnails then
                List.filter (\channel -> channel.id == channelId) model.subscriptions |> List.head

            else
                Nothing

        Nothing ->
            Nothing


{-| Asks for the names of the hidden channels that have none (a Short in the search results doesn't say its channel's name):
their feeds have them.
-}
fetchNames : Model -> ( Model, List Effect )
fetchNames model =
    let
        unnamed : List YouTube.Types.ChannelId
        unnamed =
            SeqDict.toList model.hiddenChannels
                |> List.filterMap
                    (\( channelId, name ) ->
                        if String.isEmpty name && not (List.member channelId (SeqDict.values model.nameRequests)) then
                            Just channelId

                        else
                            Nothing
                    )

        requests : List ( Int, YouTube.Types.ChannelId )
        requests =
            List.indexedMap (\index channelId -> ( model.counter + index, channelId )) unnamed
    in
    ( { model
        | nameRequests =
            List.foldl
                (\( number, channelId ) -> SeqDict.insert number channelId)
                model.nameRequests
                requests
        , counter = model.counter + List.length requests
      }
    , List.map (\( number, channelId ) -> Fetch (NameRequest number) (feedRequest channelId)) requests
    )


{-| A channel is listed with the normal videos.
-}
passesFilter : YouTube.Types.Filter -> YouTube.Api.Item -> Bool
passesFilter filter item =
    case filter of
        YouTube.Types.AllVideos ->
            True

        YouTube.Types.NormalVideos ->
            case item of
                YouTube.Api.VideoItem video ->
                    not video.isShort

                YouTube.Api.ChannelItem _ ->
                    True

        YouTube.Types.ShortVideos ->
            case item of
                YouTube.Api.VideoItem video ->
                    video.isShort

                YouTube.Api.ChannelItem _ ->
                    False


{-| What there is for the page, whatever the filter.
-}
allItemsOf : Model -> Visit -> List YouTube.Api.Item
allItemsOf model visit =
    case visit.page of
        SubscriptionsPage ->
            List.filterMap (\channel -> SeqDict.get channel.id model.feeds) model.subscriptions
                |> List.concat
                |> List.sortBy
                    (\video ->
                        case video.age of
                            YouTube.Api.At seconds ->
                                -seconds

                            YouTube.Api.Ago _ ->
                                0
                    )
                |> List.map YouTube.Api.VideoItem

        HistoryPage ->
            List.map (\watched -> YouTube.Api.VideoItem watched.video) model.history

        ResultsPage _ ->
            visit.items

        BilibiliResultsPage _ ->
            visit.items

        BilibiliPage ->
            visit.items

        ChannelPage _ ->
            visit.items

        WatchPage _ ->
            visit.items

        OptionsPage ->
            visit.items


itemAt : Int -> Model -> Maybe YouTube.Api.Item
itemAt index model =
    itemsOf model model.visit |> Array.fromList |> Array.get index


{-| The channel the page is about, if it is about one: that of its video, or its own.
-}
channelShown : Model -> Maybe YouTube.Api.Channel
channelShown model =
    case model.visit.page of
        WatchPage video ->
            case video.channelId of
                Just id ->
                    -- What is beside the video says more of its channel, once that has come.
                    case model.visit.channel of
                        Just channel ->
                            if channel.id == id then
                                Just channel

                            else
                                channelOfVideo id video model

                        Nothing ->
                            channelOfVideo id video model

                Nothing ->
                    Nothing

        ChannelPage _ ->
            model.visit.channel

        SubscriptionsPage ->
            Nothing

        HistoryPage ->
            Nothing

        ResultsPage _ ->
            Nothing

        BilibiliResultsPage _ ->
            Nothing

        BilibiliPage ->
            Nothing

        OptionsPage ->
            Nothing


{-| A video's channel, from what the video says. A Short from the search results has no channel name until its streams'
answer comes.
-}
channelOfVideo : YouTube.Types.ChannelId -> YouTube.Api.Video -> Model -> Maybe YouTube.Api.Channel
channelOfVideo id video model =
    if String.isEmpty video.channel then
        Nothing

    else
        Just { id = id, name = video.channel, about = "", avatar = avatarOf id model }


{-| The address of a channel's picture, from the page shown or the subscriptions; empty if neither has it.
-}
avatarOf : YouTube.Types.ChannelId -> Model -> String
avatarOf channelId model =
    (case model.visit.channel of
        Just shown ->
            shown :: model.subscriptions

        Nothing ->
            model.subscriptions
    )
        |> List.filter (\channel -> channel.id == channelId && not (String.isEmpty channel.avatar))
        |> List.head
        |> Maybe.map .avatar
        |> Maybe.withDefault ""


isSubscribed : YouTube.Types.ChannelId -> Model -> Bool
isSubscribed channelId model =
    List.any (\{ id } -> id == channelId) model.subscriptions


{-| Vimeo's page here: the videos its staff likes, as searching it needs an account.
-}
vimeoPage : Page
vimeoPage =
    ChannelPage (YouTube.Types.VimeoChannel "channels/staffpicks")


{-| Searches for what is typed, or opens it if it is the address of a video or a channel.
-}
search : (String -> Page) -> App.Event YouTube.Types.UiId -> Model -> ( Model, List Effect )
search results event model =
    let
        typed : String
        typed =
            Ui.getTextInput (UiId.YouTube YouTube.Types.SearchInput) event |> .current |> .text |> String.trim
    in
    case YouTube.Api.target typed of
        Just target ->
            openTarget event.time target model

        Nothing ->
            if String.isEmpty typed then
                ( model, [] )

            else
                open event.time (results typed) model


{-| Shows a new page, after the one shown.
-}
open : Maybe Time.Posix -> Page -> Model -> ( Model, List Effect )
open now page model =
    if page == model.visit.page then
        refresh model

    else
        goTo now
            { model
                | visit = newVisit model.counter page
                , back = List.take maxBack (model.visit :: model.back)
                , forward = []
                , counter = model.counter + 1
            }


goBack : Maybe Time.Posix -> Model -> ( Model, List Effect )
goBack now model =
    case model.back of
        visit :: back ->
            goTo now { model | visit = visit, back = back, forward = model.visit :: model.forward }

        [] ->
            ( model, [] )


goForward : Maybe Time.Posix -> Model -> ( Model, List Effect )
goForward now model =
    case model.forward of
        visit :: forward ->
            goTo now { model | visit = visit, back = model.visit :: model.back, forward = forward }

        [] ->
            ( model, [] )


{-| The page changed: the video of the one before stops, and that of the new one starts where it was left.
-}
goTo : Maybe Time.Posix -> Model -> ( Model, List Effect )
goTo now changed =
    let
        left : Model
        left =
            rememberPosition now changed

        model : Model
        model =
            { left | hasCopiedLink = False }
    in
    case model.visit.page of
        WatchPage video ->
            let
                position : Int
                position =
                    List.filter (\watched -> watched.video.id == video.id) model.history
                        |> List.head
                        |> Maybe.map .position
                        |> Maybe.withDefault 0

                ( shown, effects ) =
                    show
                        { model
                            | player =
                                Just
                                    (YouTube.Player.start
                                        { id = video.id, quality = model.quality, position = position }
                                    )
                            , subtitles = NotAsked
                            , history =
                                { video = video, position = position }
                                    :: List.filter (\watched -> watched.video.id /= video.id) model.history
                                    |> List.take maxHistory
                        }

                ( playing, playerEffects ) =
                    changePlayer identity now shown

                ( withSubtitles, subtitleEffects ) =
                    fetchSubtitles playing
            in
            ( withSubtitles, playerEffects ++ subtitleEffects ++ effects )

        SubscriptionsPage ->
            show { model | player = Nothing }

        HistoryPage ->
            show { model | player = Nothing }

        ResultsPage _ ->
            show { model | player = Nothing }

        BilibiliResultsPage _ ->
            show { model | player = Nothing }

        BilibiliPage ->
            show { model | player = Nothing }

        ChannelPage _ ->
            show { model | player = Nothing }

        OptionsPage ->
            show { model | player = Nothing }


{-| Notes where the video is in the history, to go on from there the next time.
-}
rememberPosition : Maybe Time.Posix -> Model -> Model
rememberPosition now model =
    case model.player of
        Just player ->
            let
                position : Int
                position =
                    YouTube.Player.position now player
            in
            { model
                | history =
                    List.map
                        (\watched ->
                            if watched.video.id == YouTube.Player.videoId player then
                                { watched
                                    | position =
                                        -- The last seconds count as the end.
                                        if position + 5000 > YouTube.Player.length player then
                                            0

                                        else
                                            position
                                }

                            else
                                watched
                        )
                        model.history
            }

        Nothing ->
            model


{-| Gets what the page is missing.
-}
show : Model -> ( Model, List Effect )
show model =
    if List.isEmpty (allItemsOf model model.visit) && model.visit.waiting == NotWaiting then
        load model

    else if model.visit.page == SubscriptionsPage then
        withPictures (fetchAvatars model)

    else
        fetchPictures model


{-| Loads the page shown again, and the pictures that failed.
-}
refresh : Model -> ( Model, List Effect )
refresh model =
    load { model | pictures = SeqDict.filter (\_ picture -> picture.state /= PictureFailed) model.pictures }


load : Model -> ( Model, List Effect )
load model =
    case model.visit.page of
        SubscriptionsPage ->
            let
                requests : List ( Int, YouTube.Types.ChannelId )
                requests =
                    List.indexedMap (\index channel -> ( model.counter + index, channel.id )) model.subscriptions

                ( withAvatars, avatarEffects ) =
                    fetchAvatars
                        { model
                            | feedRequests = SeqDict.fromList requests
                            , counter = model.counter + List.length requests
                            , visit = withoutError model.visit
                        }
            in
            withPictures
                ( withAvatars
                , List.map
                    (\( number, channelId ) -> Fetch (FeedRequest number) (feedRequest channelId))
                    requests
                    ++ avatarEffects
                )

        HistoryPage ->
            fetchPictures model

        OptionsPage ->
            fetchNames model

        ResultsPage query ->
            loadList (YouTube.Api.searchRequest query) model

        BilibiliResultsPage query ->
            loadList (YouTube.Bilibili.searchRequest query 1) model

        BilibiliPage ->
            loadList (YouTube.Bilibili.popularRequest 1) model

        ChannelPage (YouTube.Types.YouTubeChannel id) ->
            loadList (YouTube.Api.channelRequest id) model

        ChannelPage (YouTube.Types.VimeoChannel name) ->
            loadList (YouTube.Vimeo.feedRequest name) model

        WatchPage video ->
            case video.id of
                YouTube.Types.YouTubeVideo id ->
                    loadList (YouTube.Api.relatedRequest id) model

                YouTube.Types.BilibiliVideo id ->
                    loadList (YouTube.Bilibili.relatedRequest id) model

                YouTube.Types.VimeoVideo _ ->
                    -- Vimeo doesn't say what is like it.
                    fetchPictures model


{-| Asks for the pages of the YouTube channels subscribed to that have no picture: those subscribed to before the app
showed channels' pictures, or from a video before what is beside it came. Their feeds don't have them.
-}
fetchAvatars : Model -> ( Model, List Effect )
fetchAvatars model =
    let
        asked : List YouTube.Types.ChannelId
        asked =
            SeqDict.values model.avatarRequests

        missing : List ( YouTube.Types.ChannelId, String )
        missing =
            List.filterMap
                (\channel ->
                    case channel.id of
                        YouTube.Types.YouTubeChannel id ->
                            if String.isEmpty channel.avatar && not (List.member channel.id asked) then
                                Just ( channel.id, id )

                            else
                                Nothing

                        YouTube.Types.VimeoChannel _ ->
                            Nothing
                )
                model.subscriptions

        requests : List ( Int, ( YouTube.Types.ChannelId, String ) )
        requests =
            List.indexedMap (\index channel -> ( model.counter + index, channel )) missing
    in
    ( { model
        | avatarRequests =
            List.foldl (\( number, ( channelId, _ ) ) -> SeqDict.insert number channelId) model.avatarRequests requests
        , counter = model.counter + List.length requests
      }
    , List.map (\( number, ( _, id ) ) -> Fetch (AvatarRequest number) (YouTube.Api.channelRequest id)) requests
    )


{-| The picture of a channel subscribed to is at this address.
-}
setAvatar : YouTube.Types.ChannelId -> String -> Model -> Model
setAvatar channelId avatar model =
    { model
        | subscriptions =
            List.map
                (\channel ->
                    if channel.id == channelId then
                        { channel | avatar = avatar }

                    else
                        channel
                )
                model.subscriptions
    }


{-| A channel's page, and what is beside a video, say what the channel's picture is now.
-}
learnAvatar : Model -> Model
learnAvatar model =
    case model.visit.channel of
        Just channel ->
            if String.isEmpty channel.avatar then
                model

            else
                setAvatar channel.id channel.avatar model

        Nothing ->
            model


feedRequest : YouTube.Types.ChannelId -> YouTube.Api.Request
feedRequest channelId =
    case channelId of
        YouTube.Types.YouTubeChannel id ->
            YouTube.Api.feedRequest id

        YouTube.Types.VimeoChannel name ->
            YouTube.Vimeo.feedRequest name


withoutError : Visit -> Visit
withoutError visit =
    { visit | error = Nothing }


loadList : YouTube.Api.Request -> Model -> ( Model, List Effect )
loadList request model =
    let
        visit : Visit
        visit =
            model.visit
    in
    withPictures
        ( { model
            | visit = { visit | waiting = WaitingForList model.counter, error = Nothing }
            , counter = model.counter + 1
          }
        , [ Fetch (ListRequest model.counter) request ]
        )


loadMore : Model -> ( Model, List Effect )
loadMore model =
    let
        visit : Visit
        visit =
            model.visit

        with : (String -> YouTube.Api.Request) -> ( Model, List Effect )
        with toRequest =
            case ( visit.waiting == NotWaiting, visit.more ) of
                ( True, Just more ) ->
                    ( { model
                        | visit = { visit | waiting = WaitingForMore model.counter, error = Nothing }
                        , counter = model.counter + 1
                      }
                    , [ Fetch (ListRequest model.counter) (toRequest more) ]
                    )

                _ ->
                    ( model, [] )
    in
    case visit.page of
        ResultsPage _ ->
            with YouTube.Api.moreResultsRequest

        -- For bilibili, what there is more of is a page number.
        BilibiliResultsPage query ->
            with (\more -> YouTube.Bilibili.searchRequest query (pageNumber more))

        BilibiliPage ->
            with (\more -> YouTube.Bilibili.popularRequest (pageNumber more))

        ChannelPage (YouTube.Types.YouTubeChannel _) ->
            with YouTube.Api.moreOfChannelRequest

        -- A feed is all there is of a Vimeo channel.
        ChannelPage (YouTube.Types.VimeoChannel _) ->
            ( model, [] )

        SubscriptionsPage ->
            ( model, [] )

        HistoryPage ->
            ( model, [] )

        WatchPage _ ->
            ( model, [] )

        OptionsPage ->
            ( model, [] )


pageNumber : String -> Int
pageNumber text =
    String.toInt text |> Maybe.withDefault 1



-- PLAYING


{-| Changes the player, and asks for what it needs then.
-}
changePlayer : (YouTube.Player.Player -> YouTube.Player.Player) -> Maybe Time.Posix -> Model -> ( Model, List Effect )
changePlayer change now model =
    case model.player of
        Just before ->
            let
                ( player, requests ) =
                    YouTube.Player.fetch now model.counter (change before)
            in
            ( { model | player = Just player, counter = model.counter + List.length requests }
            , List.map (\( number, request ) -> Fetch (PlayerRequest number) request) requests
            )

        Nothing ->
            ( model, [] )


{-| Asks for the video's subtitles if they are to be shown and aren't there. Showing them again tries again after a failure.
-}
fetchSubtitles : Model -> ( Model, List Effect )
fetchSubtitles model =
    let
        ask : YouTube.Player.Player -> ( Model, List Effect )
        ask player =
            case YouTube.Player.videoId player of
                YouTube.Types.YouTubeVideo id ->
                    ( { model | subtitles = WaitingForSubtitles model.counter, counter = model.counter + 1 }
                    , [ Fetch (SubtitlesRequest model.counter) (YouTube.Subtitles.request id) ]
                    )

                -- Only YouTube's subtitles are got.
                YouTube.Types.VimeoVideo _ ->
                    ( model, [] )

                YouTube.Types.BilibiliVideo _ ->
                    ( model, [] )
    in
    case ( model.showsSubtitles, model.player ) of
        ( True, Just player ) ->
            case model.subtitles of
                NotAsked ->
                    ask player

                SubtitlesFailed _ ->
                    ask player

                WaitingForSubtitles _ ->
                    ( model, [] )

                GotSubtitles _ ->
                    ( model, [] )

        _ ->
            ( model, [] )


{-| A frame, while the window is open.
-}
onFrame : Time.Posix -> Model -> ( Model, List Effect )
onFrame now model =
    changePlayer (YouTube.Player.onFrame now) (Just now) model


{-| Whether this is where a video plays now.
-}
isPlayingAt : YouTube.Types.UiId -> Model -> Bool
isPlayingAt id model =
    id == YouTube.Types.Picture && (Maybe.map YouTube.Player.isPlaying model.player |> Maybe.withDefault False)


{-| Whether a video is playing now, rather than paused or waiting for its download.
-}
isShowingVideo : Model -> Bool
isShowingVideo model =
    case model.player of
        Just player ->
            YouTube.Player.isPlaying player && not (YouTube.Player.isWaiting player)

        Nothing ->
            False


{-| For Main.videoFiles.
-}
videoFiles : Model -> List VideoFile
videoFiles model =
    case Maybe.andThen YouTube.Player.streamed model.player of
        Just streamed ->
            [ Streamed.video streamed ]

        Nothing ->
            []


audio : App.AppAudio Model
audio =
    App.AppAudio soundNow


soundNow : Model -> Audio
soundNow model =
    case model.player of
        Just player ->
            YouTube.Player.audio player

        Nothing ->
            Audio.silence


{-| Fills in what wasn't known of a video when it was opened from its address.
-}
describe : YouTube.Types.VideoId -> YouTube.Api.Info -> Model -> Model
describe id info model =
    let
        describeVideo : YouTube.Api.Video -> YouTube.Api.Video
        describeVideo video =
            if video.id == id && String.isEmpty video.title then
                { video
                    | title = info.title
                    , channel = info.channel
                    , channelId = info.channelId
                    , thumbnail = info.thumbnail
                    , length = Clock.longClock (info.seconds * 1000)
                    , views =
                        -- Vimeo doesn't say how many.
                        if info.views > 0 then
                            YouTube.Api.viewsText info.views

                        else
                            ""
                }

            else if video.id == id && (video.channelId == Nothing || String.isEmpty video.channel) then
                { video | channel = info.channel, channelId = info.channelId }

            else
                video
    in
    updateVisits
        (\visit ->
            case visit.page of
                WatchPage video ->
                    { visit | page = WatchPage (describeVideo video) }

                SubscriptionsPage ->
                    visit

                HistoryPage ->
                    visit

                ResultsPage _ ->
                    visit

                BilibiliResultsPage _ ->
                    visit

                BilibiliPage ->
                    visit

                ChannelPage _ ->
                    visit

                OptionsPage ->
                    visit
        )
        { model | history = List.map (\watched -> { watched | video = describeVideo watched.video }) model.history }



-- ANSWERS


{-| An answer to one of the app's requests: the new model, and what to do next.
-}
gotHttpRequest :
    Maybe Time.Posix
    -> RequestId
    -> Result Effect.HttpError Effect.HttpResponse
    -> Model
    -> ( Model, List Effect )
gotHttpRequest now requestId result model =
    case requestId of
        ListRequest number ->
            fetchPictures (learnAvatar (updateVisits (gotList number result) model))

        FeedRequest number ->
            case SeqDict.get number model.feedRequests of
                Just channelId ->
                    fetchPictures
                        (gotFeed channelId result { model | feedRequests = SeqDict.remove number model.feedRequests })

                Nothing ->
                    ( model, [] )

        PictureRequest number ->
            if pictureAt number model == Nothing then
                ( model, [] )

            else
                case okBody result of
                    Ok body ->
                        ( model, [ Decode requestId body ] )

                    Err _ ->
                        ( setPicture number PictureFailed model, [] )

        PlayerRequest number ->
            let
                ( answered, effects ) =
                    changePlayer (YouTube.Player.gotAnswer now number result) now model
            in
            ( case answered.player of
                Just player ->
                    case YouTube.Player.info player of
                        Just info ->
                            describe (YouTube.Player.videoId player) info answered

                        Nothing ->
                            answered

                Nothing ->
                    answered
            , effects
            )

        NameRequest number ->
            case SeqDict.get number model.nameRequests of
                Just channelId ->
                    ( gotName channelId result { model | nameRequests = SeqDict.remove number model.nameRequests }, [] )

                Nothing ->
                    ( model, [] )

        AvatarRequest number ->
            case SeqDict.get number model.avatarRequests of
                Just channelId ->
                    let
                        answered : Model
                        answered =
                            { model | avatarRequests = SeqDict.remove number model.avatarRequests }
                    in
                    case decodeAnswer YouTube.Api.decodeChannelAvatar result of
                        Ok avatar ->
                            fetchPictures (setAvatar channelId avatar answered)

                        -- Opening the subscriptions asks again.
                        Err _ ->
                            ( answered, [] )

                Nothing ->
                    ( model, [] )

        SubtitlesRequest number ->
            ( if model.subtitles == WaitingForSubtitles number then
                { model
                    | subtitles =
                        case decodeAnswer YouTube.Subtitles.decode result of
                            Ok subtitles ->
                                GotSubtitles subtitles

                            Err error ->
                                SubtitlesFailed error
                }

              else
                model
            , []
            )


okBody : Result Effect.HttpError Effect.HttpResponse -> Result Effect.HttpError (LargeData Bytes)
okBody result =
    case result of
        Ok response ->
            if response.status >= 200 && response.status < 300 then
                Ok response.body

            else
                Err (Effect.badBody response)

        Err error ->
            Err error


decodeAnswer : Json.Decode.Decoder a -> Result Effect.HttpError Effect.HttpResponse -> Result String a
decodeAnswer decoder result =
    okBody result
        |> Result.mapError YouTube.Api.errorText
        |> Result.andThen
            (\body ->
                Effect.bodyToString body
                    |> Maybe.withDefault ""
                    |> Json.Decode.decodeString decoder
                    |> Result.mapError (\_ -> "YouTube's answer wasn't understood.")
            )


updateVisits : (Visit -> Visit) -> Model -> Model
updateVisits change model =
    { model | visit = change model.visit, back = List.map change model.back, forward = List.map change model.forward }


gotList : Int -> Result Effect.HttpError Effect.HttpResponse -> Visit -> Visit
gotList number result visit =
    let
        finish : (List YouTube.Api.Item -> List YouTube.Api.Item) -> Visit
        finish combine =
            case listAnswer (visit.waiting == WaitingForList number) visit result of
                Ok ( channel, page ) ->
                    { visit | channel = channel, items = combine page.items, more = page.more, waiting = NotWaiting }

                Err error ->
                    { visit | waiting = NotWaiting, error = Just error }
    in
    if visit.waiting == WaitingForList number then
        finish (withoutRepeats SeqSet.empty)

    else if visit.waiting == WaitingForMore number then
        finish (\items -> withoutRepeats SeqSet.empty (visit.items ++ items))

    else
        visit


{-| The page's list in an answer, and the channel it is of. `isFirst` is for the list itself, not more of it.
-}
listAnswer :
    Bool
    -> Visit
    -> Result Effect.HttpError Effect.HttpResponse
    -> Result String ( Maybe YouTube.Api.Channel, YouTube.Api.Page )
listAnswer isFirst visit result =
    let
        youTube : Json.Decode.Decoder YouTube.Api.Page -> Result String ( Maybe YouTube.Api.Channel, YouTube.Api.Page )
        youTube decoder =
            decodeAnswer (Json.Decode.map (Tuple.pair visit.channel) decoder) result

        bilibili :
            Json.Decode.Decoder (Result String YouTube.Api.Page)
            -> Result String ( Maybe YouTube.Api.Channel, YouTube.Api.Page )
        bilibili decoder =
            decodeAnswer decoder result |> Result.andThen identity |> Result.map (Tuple.pair Nothing)

        -- Which part of bilibili's list this is.
        number : Int
        number =
            if isFirst then
                1

            else
                Maybe.map pageNumber visit.more |> Maybe.withDefault 1
    in
    case visit.page of
        SubscriptionsPage ->
            youTube YouTube.Api.decodePage

        HistoryPage ->
            youTube YouTube.Api.decodePage

        -- Nothing is asked for.
        OptionsPage ->
            youTube YouTube.Api.decodePage

        ResultsPage _ ->
            youTube YouTube.Api.decodePage

        BilibiliResultsPage _ ->
            bilibili (YouTube.Bilibili.decodeSearch number)

        BilibiliPage ->
            bilibili (YouTube.Bilibili.decodePopular number)

        ChannelPage (YouTube.Types.YouTubeChannel _) ->
            if isFirst then
                decodeAnswer (Json.Decode.map (Tuple.mapFirst Just) YouTube.Api.decodeChannel) result

            else
                youTube YouTube.Api.decodePage
                    |> Result.map
                        (Tuple.mapSecond
                            (\page ->
                                case visit.channel of
                                    Just channel ->
                                        { page | items = List.map (YouTube.Api.videoFrom channel) page.items }

                                    Nothing ->
                                        page
                            )
                        )

        ChannelPage (YouTube.Types.VimeoChannel name) ->
            okBody result
                |> Result.mapError Effect.httpErrorToString
                |> Result.map
                    (\body ->
                        let
                            ( channel, videos ) =
                                Effect.bodyToString body |> Maybe.withDefault "" |> YouTube.Vimeo.decodeFeed name
                        in
                        ( Just channel, { items = List.map YouTube.Api.VideoItem videos, more = Nothing } )
                    )

        WatchPage video ->
            case video.id of
                YouTube.Types.YouTubeVideo _ ->
                    decodeAnswer YouTube.Api.decodeRelated result

                YouTube.Types.BilibiliVideo _ ->
                    bilibili YouTube.Bilibili.decodeRelated

                -- Nothing is asked for.
                YouTube.Types.VimeoVideo _ ->
                    youTube YouTube.Api.decodePage


type ItemId
    = VideoItemId YouTube.Types.VideoId
    | ChannelItemId YouTube.Types.ChannelId


{-| YouTube can give the same video twice in a list.
-}
withoutRepeats : SeqSet ItemId -> List YouTube.Api.Item -> List YouTube.Api.Item
withoutRepeats seen items =
    List.foldl
        (\item ( seen2, kept ) ->
            let
                id : ItemId
                id =
                    case item of
                        YouTube.Api.VideoItem video ->
                            VideoItemId video.id

                        YouTube.Api.ChannelItem channel ->
                            ChannelItemId channel.id
            in
            if SeqSet.member id seen2 then
                ( seen2, kept )

            else
                ( SeqSet.insert id seen2, item :: kept )
        )
        ( seen, [] )
        items
        |> Tuple.second
        |> List.reverse


gotFeed : YouTube.Types.ChannelId -> Result Effect.HttpError Effect.HttpResponse -> Model -> Model
gotFeed channelId result model =
    case okBody result of
        Ok body ->
            { model
                | feeds =
                    SeqDict.insert channelId
                        (feedVideos channelId (Effect.bodyToString body |> Maybe.withDefault ""))
                        model.feeds
            }

        Err error ->
            updateVisits
                (\visit ->
                    if visit.page == SubscriptionsPage then
                        { visit | error = Just (YouTube.Api.errorText error) }

                    else
                        visit
                )
                model


{-| If this fails, opening the options asks again.
-}
gotName : YouTube.Types.ChannelId -> Result Effect.HttpError Effect.HttpResponse -> Model -> Model
gotName channelId result model =
    case okBody result of
        Ok body ->
            { model
                | hiddenChannels =
                    SeqDict.update channelId
                        (Maybe.map
                            (\_ -> Effect.bodyToString body |> Maybe.withDefault "" |> YouTube.Api.inside "name")
                        )
                        model.hiddenChannels
            }

        Err _ ->
            model


feedVideos : YouTube.Types.ChannelId -> String -> List YouTube.Api.Video
feedVideos channelId text =
    case channelId of
        YouTube.Types.YouTubeChannel _ ->
            YouTube.Api.parseFeed text

        YouTube.Types.VimeoChannel name ->
            YouTube.Vimeo.decodeFeed name text |> Tuple.second



-- PICTURES


{-| A worker's answer to a `Decode`.
-}
gotPicture : RequestId -> Result String WebViewer.Picture.Picture -> Model -> Model
gotPicture requestId result model =
    case requestId of
        PictureRequest number ->
            setPicture number
                (case result of
                    Ok picture ->
                        PictureLoaded (WebViewer.Picture.store picture)

                    Err _ ->
                        PictureFailed
                )
                model

        ListRequest _ ->
            model

        FeedRequest _ ->
            model

        PlayerRequest _ ->
            model

        SubtitlesRequest _ ->
            model

        NameRequest _ ->
            model

        AvatarRequest _ ->
            model


withPictures : ( Model, List Effect ) -> ( Model, List Effect )
withPictures ( model, effects ) =
    fetchPictures model |> Tuple.mapSecond (\pictureEffects -> effects ++ pictureEffects)


{-| Asks for the pictures of the page shown that aren't there, and drops those no page shows any more. The pictures of the
channels subscribed to are always kept.
-}
fetchPictures : Model -> ( Model, List Effect )
fetchPictures model =
    let
        pictureOfItem : YouTube.Api.Item -> String
        pictureOfItem item =
            case item of
                YouTube.Api.VideoItem video ->
                    video.thumbnail

                YouTube.Api.ChannelItem channel ->
                    channel.avatar

        picturesOf : Visit -> List YouTube.Api.Item -> List String
        picturesOf visit items =
            case visit.channel of
                Just channel ->
                    channel.avatar :: List.map pictureOfItem items

                Nothing ->
                    List.map pictureOfItem items

        addresses : List String -> List PictureAddress
        addresses found =
            List.filter (\address -> not (String.isEmpty address)) found
                |> List.map PictureAddress

        subscribed : List String
        subscribed =
            List.map .avatar model.subscriptions

        -- Those the filter hides are kept, but only asked for once they show.
        allWanted : SeqSet PictureAddress
        allWanted =
            List.concatMap
                (\visit -> picturesOf visit (allItemsOf model visit))
                (model.visit :: model.back ++ model.forward)
                ++ subscribed
                |> addresses
                |> SeqSet.fromList

        add : PictureAddress -> ( Model, List Effect ) -> ( Model, List Effect )
        add (PictureAddress url) ( model2, fetches ) =
            if SeqDict.member (PictureAddress url) model2.pictures then
                ( model2, fetches )

            else
                ( { model2
                    | pictures =
                        SeqDict.insert
                            (PictureAddress url)
                            { number = model2.counter, state = PictureLoading }
                            model2.pictures
                    , counter = model2.counter + 1
                  }
                , Fetch
                    (PictureRequest model2.counter)
                    { url = url, headers = [], body = Nothing }
                    :: fetches
                )
    in
    List.foldl add
        ( { model | pictures = SeqDict.filter (\address _ -> SeqSet.member address allWanted) model.pictures }, [] )
        (addresses (picturesOf model.visit (itemsOf model model.visit) ++ subscribed))
        |> Tuple.mapSecond List.reverse


pictureAt : Int -> Model -> Maybe PictureAddress
pictureAt number model =
    SeqDict.toList model.pictures
        |> List.filter (\( _, picture ) -> picture.number == number)
        |> List.head
        |> Maybe.map Tuple.first


setPicture : Int -> PictureState -> Model -> Model
setPicture number state model =
    case pictureAt number model of
        Just id ->
            { model | pictures = SeqDict.insert id { number = number, state = state } model.pictures }

        Nothing ->
            model



-- VIEW


{-| Between the window's sides and what is in it, in UI pixels.
-}
windowPadding : Int
windowPadding =
    6


gap : Int
gap =
    8


{-| Between a scrolled page's sides and what is in it.
-}
pagePadding : Int
pagePadding =
    8


{-| What the page's sides and its scroll bar take of its width.
-}
scrolledPadding : Int
scrolledPadding =
    2 * pagePadding + 20


{-| Between the cards of a grid.
-}
cardGap : Int
cardGap =
    16


{-| How big a channel's picture is in the list of videos and on its page; `smallAvatar` is what it is beside its name.
The pictures that are asked for are this big (YouTube.Api).
-}
bigAvatar : Int
bigAvatar =
    88


smallAvatar : Int
smallAvatar =
    44


{-| How big a video's picture is in a list. YouTube's are 320 x 180.
-}
pictureSize : Coord Units.UiPixels
pictureSize =
    Coord.xy 240 135


{-| The videos beside the one that plays are in a column this wide.
-}
besideWidth : Int
besideWidth =
    Coord.xRaw pictureSize + scrolledPadding


{-| In a window at least this wide there are videos beside the one that plays; in others they are under it.
-}
wideWindow : Int
wideWindow =
    1200


textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 300, masked = False }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen ]


{-| When a video fills the window, its controls show for this long after the mouse moved.
-}
controlsShownFor : Duration
controlsShownFor =
    Duration.seconds 2


{-| `mouseStill` is how long ago the mouse moved, and `volume` the app's, which Main keeps.
-}
view : Coord Units.UiPixels -> Maybe Time.Posix -> Duration -> SoundVolume.Model -> Model -> Ui.Element UiId
view windowSize time mouseStill volume model =
    case ( model.fillsWindow, model.player ) of
        ( True, Just player ) ->
            filledView windowSize time mouseStill volume model player

        _ ->
            windowView windowSize time volume model


{-| Only the video, and its controls in front of it while the mouse moves.
-}
filledView :
    Coord Units.UiPixels
    -> Maybe Time.Posix
    -> Duration
    -> SoundVolume.Model
    -> Model
    -> YouTube.Player.Player
    -> Ui.Element UiId
filledView size time mouseStill volume model player =
    let
        controls : Ui.Element UiId
        controls =
            Ui.el
                { pad = Ui.padXY windowPadding windowPadding, style = Ui.windowBorderAndFill }
                (controlsView (Coord.xRaw size - 2 * windowPadding) time volume model player)
    in
    Ui.inFrontClipped size
        (if mouseStill |> Quantity.lessThan controlsShownFor then
            [ ( Coord.origin, screenView size (Coord.yRaw (Ui.size controls)) time model player )
            , ( Coord.xy 0 (Coord.yRaw size - Coord.yRaw (Ui.size controls)), controls )
            ]

         else
            [ ( Coord.origin, screenView size 0 time model player ) ]
        )


windowView : Coord Units.UiPixels -> Maybe Time.Posix -> SoundVolume.Model -> Model -> Ui.Element UiId
windowView windowSize time volume model =
    let
        sizeOf : Ui.TargetSize -> Coord Units.UiPixels
        sizeOf target =
            Coord.xy (Maybe.withDefault 0 target.width) (Maybe.withDefault 0 target.height)

        -- A page that is one viewport.
        scrollingPage : YouTube.Types.UiId -> (Ui.TargetSize -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
        scrollingPage id =
            Ui.tabViewport (Ui.padXY pagePadding pagePadding) (UiId.YouTube id)

        page : Ui.TargetSize -> Ui.Element UiId
        page =
            case ( model.visit.page, model.player ) of
                ( WatchPage video, Just player ) ->
                    Ui.tabSection Ui.noPadding
                        (\target -> watchView (sizeOf target) time volume model video player)

                ( OptionsPage, _ ) ->
                    scrollingPage YouTube.Types.OptionsViewport (optionsView model)

                _ ->
                    \target ->
                        scrollingPage
                            (YouTube.Types.PageViewport model.visit.number)
                            (listView (sizeOf target) time model)
                            target
    in
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (Ui.columnFromTop
            gap
            [ headerView model
            , Ui.columnFromTop 0
                [ tabsView model, page ]
            ]
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


pageViewport : Coord Units.UiPixels -> (Ui.TargetSize -> Ui.Element UiId) -> Model -> Ui.Element UiId
pageViewport size content model =
    Ui.viewport2
        (UiId.YouTube (YouTube.Types.PageViewport model.visit.number))
        (Ui.el2 { pad = Ui.padXY pagePadding pagePadding, style = Ui.NoBorderOrFill } content)
        (exactly size)


exactly : Coord Units.UiPixels -> Ui.TargetSize
exactly size =
    { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


headerView : Model -> Ui.TargetSize -> Ui.Element UiId
headerView model =
    Ui.rowFromLeft
        gap
        [ headerButton YouTube.Types.BackButton "< Back" (not (List.isEmpty model.back))
        , headerButton YouTube.Types.ForwardButton "Forward >" (not (List.isEmpty model.forward))
        , Ui.fixed2
            (Ui.textInput { id = UiId.YouTube YouTube.Types.SearchInput, style = textInputStyle, isValid = True })
        , headerButton YouTube.Types.SearchButton "Search YouTube" True
        , headerButton YouTube.Types.SearchBilibiliButton "Search bilibili" True
        , Ui.fixed2 Ui.empty
        ]


headerButton : YouTube.Types.UiId -> String -> Bool -> Ui.TargetSize -> Ui.Element UiId
headerButton id label isUseful =
    Ui.button { id = UiId.YouTube id, pad = Ui.padXY 6 1 }
        (Ui.colorText
            (if isUseful then
                Color.textColor

             else
                Color.dimTextColor
            )
            label
        )
        |> Ui.fixed2


{-| The pages, on top of the one that shows.
-}
tabsView : Model -> Ui.TargetSize -> Ui.Element UiId
tabsView model =
    let
        -- None is selected while a video, a channel or a search is shown.
        pageOption : YouTube.Types.UiId -> String -> Page -> Ui.RadioOption UiId
        pageOption id label page =
            { id = UiId.YouTube id, isSelected = model.visit.page == page, label = Ui.text label }
    in
    Ui.rowFromLeft
        gap
        [ Ui.tabRow (Ui.padXY 8 4)
            [ pageOption YouTube.Types.SubscriptionsButton "YouTube" SubscriptionsPage
            , pageOption YouTube.Types.BilibiliButton "bilibili" BilibiliPage
            , pageOption YouTube.Types.VimeoButton "Vimeo" vimeoPage
            , pageOption YouTube.Types.HistoryButton "History" HistoryPage
            , pageOption YouTube.Types.OptionsButton "Options" OptionsPage
            ]
            |> Ui.fixed2
        , headerButton YouTube.Types.RefreshButton "Refresh" True
        , statusView model
        ]


statusView : Model -> Ui.TargetSize -> Ui.Element UiId
statusView model =
    case model.visit.error of
        Just error ->
            Ui.ellipsisText2 { color = Color.errorColor, font = App.sans } error

        Nothing ->
            if
                model.visit.waiting
                    /= NotWaiting
                    || (model.visit.page == SubscriptionsPage && not (SeqDict.isEmpty model.feedRequests))
            then
                Ui.ellipsisText2 { color = Color.dimTextColor, font = App.sans } "Loading..."

            else
                Ui.fixed2 Ui.empty


{-| The channels hidden from the search results, each with a button that unhides it.
-}
optionsView : Model -> Ui.TargetSize -> Ui.Element UiId
optionsView model =
    Ui.column2
        4
        (Ui.fixed2 (App.heading "Hidden from search results")
            :: (if SeqDict.isEmpty model.hiddenChannels then
                    [ dimText "No channels. \"Hide channel\" under a search result hides one." ]

                else
                    SeqDict.toList model.hiddenChannels
                        |> List.sortBy (\( _, name ) -> String.toLower name)
                        |> List.map
                            (\( channelId, name ) ->
                                Ui.rowFromLeft
                                    gap
                                    [ Ui.fixed2 (textButton (YouTube.Types.UnhideChannelButton channelId) "Unhide")
                                    , Ui.fixed2
                                        (textButton
                                            (YouTube.Types.ChannelButton channelId)
                                            (if String.isEmpty name then
                                                "(name not known yet)"

                                             else
                                                name
                                            )
                                        )
                                    , Ui.fixed2 Ui.empty
                                    ]
                            )
               )
        )


{-| A page that isn't a video's: what is said about it, and its list as a grid.
-}
listView : Coord Units.UiPixels -> Maybe Time.Posix -> Model -> Ui.TargetSize -> Ui.Element UiId
listView size time model =
    let
        items : List YouTube.Api.Item
        items =
            itemsOf model model.visit

        nothingFound : String -> List (Ui.TargetSize -> Ui.Element UiId)
        nothingFound query =
            if List.isEmpty items && model.visit.waiting == NotWaiting && model.visit.error == Nothing then
                if List.isEmpty (allItemsOf model model.visit) then
                    [ dimText ("Nothing found for " ++ query ++ ".") ]

                else
                    [ dimText "The filter and the hidden channels leave none of these results." ]

            else
                []

        filterRow : Ui.TargetSize -> Ui.Element UiId
        filterRow =
            let
                option : YouTube.Types.Filter -> String -> Ui.RadioOption UiId
                option filter label =
                    { id = UiId.YouTube (YouTube.Types.FilterButton filter)
                    , isSelected = model.filter == filter
                    , label = Ui.text label
                    }
            in
            Ui.fixed2
                (Ui.radioRow (Ui.padXY 6 1)
                    [ option YouTube.Types.AllVideos "All"
                    , option YouTube.Types.NormalVideos "Videos"
                    , option YouTube.Types.ShortVideos "Shorts"
                    ]
                )

        top : List (Ui.TargetSize -> Ui.Element UiId)
        top =
            case model.visit.page of
                SubscriptionsPage ->
                    if List.isEmpty model.subscriptions then
                        [ dimText
                            "The newest videos of the channels you subscribe to will be here. Search for something to watch, or paste the address of a video or a channel in the box above."
                        ]

                    else
                        [ Ui.fixed2 (channelButtons (Coord.xRaw size) model), filterRow ]
                            ++ (if List.isEmpty items && SeqDict.isEmpty model.feedRequests then
                                    case model.filter of
                                        YouTube.Types.AllVideos ->
                                            []

                                        YouTube.Types.NormalVideos ->
                                            [ dimText "None of the newest videos are normal videos." ]

                                        YouTube.Types.ShortVideos ->
                                            [ dimText "None of the newest videos are Shorts." ]

                                else
                                    []
                               )

                HistoryPage ->
                    if List.isEmpty model.history then
                        [ dimText "The videos you watch will be here." ]

                    else
                        [ Ui.fixed2 (textButton YouTube.Types.ClearHistoryButton "Clear history") ]

                ResultsPage query ->
                    filterRow :: nothingFound query

                BilibiliResultsPage query ->
                    nothingFound query

                BilibiliPage ->
                    [ dimText "Popular on bilibili now." ]

                ChannelPage _ ->
                    case model.visit.channel of
                        Just channel ->
                            [ Ui.fixed2
                                (Ui.row
                                    gap
                                    (avatarView model bigAvatar channel.avatar
                                        ++ [ App.heading channel.name, subscribeButton channel.id model ]
                                        ++ channelThumbnails channel.id model
                                    )
                                )
                            , describedText channel.about
                            ]

                        Nothing ->
                            []

                WatchPage _ ->
                    []

                -- `optionsView` is shown instead.
                OptionsPage ->
                    []
    in
    Ui.column2
        cardGap
        (top
            ++ [ Ui.fixed2 (gridView (Coord.xRaw size - scrolledPadding) time model items) ]
            ++ moreView model
        )


moreView : Model -> List (Ui.TargetSize -> Ui.Element UiId)
moreView model =
    case ( model.visit.waiting, model.visit.more ) of
        ( NotWaiting, Just _ ) ->
            [ Ui.fixed2 (textButton YouTube.Types.MoreButton "More") ]

        _ ->
            []


{-| Buttons for channels, as many side by side as fit in this width.
-}
channelButtons : Int -> Model -> Ui.Element UiId
channelButtons width model =
    model.subscriptions
        |> List.map (\channel -> channelButton model channel.id channel.name channel.avatar)
        |> List.foldl
            (\button ( rowWidth, row, rows ) ->
                let
                    buttonWidth : Int
                    buttonWidth =
                        Coord.xRaw (Ui.size button) + gap
                in
                if rowWidth + buttonWidth > width - scrolledPadding && not (List.isEmpty row) then
                    ( buttonWidth, [ button ], List.reverse row :: rows )

                else
                    ( rowWidth + buttonWidth, button :: row, rows )
            )
            ( 0, [], [] )
        |> (\( _, row, rows ) -> List.reverse (List.reverse row :: rows))
        |> List.map (Ui.row gap)
        |> Ui.column gap


gridView : Int -> Maybe Time.Posix -> Model -> List YouTube.Api.Item -> Ui.Element UiId
gridView width time model items =
    let
        across : Int
        across =
            max 1 ((width + cardGap) // (Coord.xRaw pictureSize + cardGap))
    in
    List.indexedMap (itemView time model) items
        |> OneOrGreater.chunksOf (OneOrGreater.atLeastOne across)
        |> List.map cardRow
        |> Ui.column cardGap


{-| A video or a channel in a list, and the button at its bottom, if it has one.
-}
type alias Card =
    { content : Ui.Element UiId, button : Maybe (Ui.Element UiId) }


{-| Cards side by side, each as tall as the tallest, so that their buttons are level at the bottom.
-}
cardRow : List Card -> Ui.Element UiId
cardRow cards =
    let
        between : Int
        between =
            2

        height : Int
        height =
            List.foldl
                (\card tallest ->
                    let
                        below : Int
                        below =
                            case card.button of
                                Just button ->
                                    between + Coord.yRaw (Ui.size button)

                                Nothing ->
                                    0
                    in
                    max (Coord.yRaw (Ui.size card.content) + below) tallest
                )
                0
                cards
    in
    List.map
        (\card ->
            case card.button of
                Just button ->
                    Ui.columnFromBottom between
                        [ Ui.fixed2 card.content, Ui.fixed2 button ]
                        { width = Nothing, height = Just height }

                Nothing ->
                    card.content
        )
        cards
        |> Ui.rowTop cardGap


{-| A video or a channel in a list: as wide as a picture. A channel subscribed to can have its videos' pictures hidden,
and one found by a search that isn't can be hidden itself.
-}
itemView : Maybe Time.Posix -> Model -> Int -> YouTube.Api.Item -> Card
itemView time model index item =
    let
        thumbnails : YouTube.Types.ChannelId -> Ui.Element UiId
        thumbnails channelId =
            thumbnailsCheckbox (YouTube.Types.HideThumbnailsButton index) channelId model

        button : Maybe (Ui.Element UiId)
        button =
            case channelOf item of
                Just channelId ->
                    case model.visit.page of
                        ResultsPage _ ->
                            if isSubscribed channelId model then
                                Just (thumbnails channelId)

                            else
                                Just (textButton (YouTube.Types.HideChannelButton index) "Hide channel")

                        SubscriptionsPage ->
                            if isSubscribed channelId model then
                                Just (thumbnails channelId)

                            else
                                Nothing

                        HistoryPage ->
                            Nothing

                        BilibiliResultsPage _ ->
                            Nothing

                        BilibiliPage ->
                            Nothing

                        ChannelPage _ ->
                            Nothing

                        WatchPage _ ->
                            Nothing

                        OptionsPage ->
                            Nothing

                Nothing ->
                    Nothing

        width : Ui.TargetSize
        width =
            { width = Just (Coord.xRaw pictureSize), height = Nothing }

        clickable : YouTube.Types.UiId -> Ui.Element UiId -> Ui.Element UiId
        clickable id =
            Ui.customButton
                { id = UiId.YouTube id
                , pad = Ui.noPadding
                , inFront = []
                , style = Ui.NoBorderOrFill
                , borderAndFillFocus = Ui.BorderOnly { borderWidth = 1, borderColor = Color.highlightColor }
                }
    in
    case item of
        YouTube.Api.VideoItem video ->
            { content =
                Ui.column
                    2
                    [ clickable (YouTube.Types.ItemButton index)
                        (Ui.column
                            4
                            [ pictureView model video
                            , Ui.customText2
                                Sprite.Small
                                [ segment Color.textColor (Sprite.Sans Sprite.Bold) (shortened 90 video.title) ]
                                width
                            ]
                        )
                    , if String.isEmpty video.channel then
                        Ui.empty

                      else
                        clickable (YouTube.Types.ItemChannelButton index)
                            (Ui.colorText
                                Color.dimTextColor
                                (Sprite.ellipsis App.bodySize App.sans (Coord.x pictureSize) video.channel)
                            )
                    , dimText (joined [ video.views, ageText time video.age ]) width
                    ]
            , button = button
            }

        YouTube.Api.ChannelItem channel ->
            { content =
                clickable (YouTube.Types.ItemButton index)
                    (Ui.column
                        4
                        [ Ui.inFrontClipped pictureSize
                            [ ( Coord.origin, greyBox pictureSize )
                            , ( Coord.origin, channelPictureView model channel.avatar "Channel" )
                            ]
                        , Ui.customText2
                            Sprite.Small
                            [ segment Color.textColor (Sprite.Sans Sprite.Bold) (shortened 90 channel.name) ]
                            width
                        , dimText channel.about width
                        ]
                    )
            , button = button
            }


{-| A video's picture, with its length in the corner.
-}
pictureView : Model -> YouTube.Api.Video -> Ui.Element UiId
pictureView model video =
    let
        length : Ui.Element UiId
        length =
            if String.isEmpty video.length then
                Ui.empty

            else
                Ui.el { pad = Ui.padXY 4 0, style = Ui.FillOnly Color.black } (Ui.colorText Color.white video.length)
    in
    Ui.inFrontClipped pictureSize
        [ ( Coord.origin, greyBox pictureSize )
        , ( Coord.origin
          , case shownInstead video model of
                Just channel ->
                    channelPictureView model
                        channel.avatar
                        (Sprite.ellipsis App.bodySize App.sans (Coord.x pictureSize) channel.name)

                Nothing ->
                    pictureAtAddress model (Coord.xRaw pictureSize) video.thumbnail |> Maybe.withDefault Ui.empty
          )
        , ( Coord.origin, Ui.bottomRight { size = pictureSize } length )
        ]


{-| A channel's picture in the middle of a space as big as a video's picture, or `otherwise` until it has come.
-}
channelPictureView : Model -> String -> String -> Ui.Element UiId
channelPictureView model address otherwise =
    Ui.center
        { size = pictureSize }
        (pictureAtAddress model bigAvatar address |> Maybe.withDefault (Ui.text otherwise))


greyBox : Coord Units.UiPixels -> Ui.Element UiId
greyBox size =
    Ui.triangles
        { size = size
        , triangles = Sprite.rectangle Color.fillColor2 { topLeft = Coord.origin, bottomRight = size } Coord.origin size
        }


{-| The picture from this address this many UI pixels wide, if it has come.
-}
pictureAtAddress : Model -> Int -> String -> Maybe (Ui.Element UiId)
pictureAtAddress model width address =
    case SeqDict.get (PictureAddress address) model.pictures |> Maybe.map .state of
        Just (PictureLoaded data) ->
            Ui.picture
                { size = Coord.xy width (round (toFloat (data.height * width) / toFloat (max 1 data.width)))
                , picture = data.picture
                }
                |> Just

        Just PictureLoading ->
            Nothing

        Just PictureFailed ->
            Nothing

        Nothing ->
            Nothing


{-| A channel's picture as big as beside its name; grey until it has come, and nothing for one whose picture isn't known.
-}
avatarView : Model -> Int -> String -> List (Ui.Element UiId)
avatarView model size address =
    if String.isEmpty address then
        []

    else
        [ pictureAtAddress model size address |> Maybe.withDefault (greyBox (Coord.xy size size)) ]


ageText : Maybe Time.Posix -> YouTube.Api.Age -> String
ageText time age =
    case age of
        YouTube.Api.Ago text ->
            text

        YouTube.Api.At seconds ->
            case Clock.age time seconds of
                "" ->
                    ""

                known ->
                    known ++ " ago"


{-| The texts there are, with dots between them.
-}
joined : List String -> String
joined texts =
    List.filter (\text -> text /= "") texts |> String.join " · "


shortened : Int -> String -> String
shortened most string =
    if String.length string > most then
        String.trimRight (String.left (most - 1) string) ++ "…"

    else
        string


dimText : String -> Ui.TargetSize -> Ui.Element UiId
dimText =
    Ui.colorText2 Color.dimTextColor


textButton : YouTube.Types.UiId -> String -> Ui.Element UiId
textButton id label =
    Ui.button { id = UiId.YouTube id, pad = Ui.padXY 6 1 } (Ui.text label)


{-| Goes to a channel's page: its picture, if it has one, and its name.
-}
channelButton : Model -> YouTube.Types.ChannelId -> String -> String -> Ui.Element UiId
channelButton model channelId name avatar =
    Ui.button
        { id = UiId.YouTube (YouTube.Types.ChannelButton channelId), pad = Ui.padXY 6 1 }
        (Ui.row gap (avatarView model smallAvatar avatar ++ [ Ui.text name ]))


subscribeButton : YouTube.Types.ChannelId -> Model -> Ui.Element UiId
subscribeButton channelId model =
    Ui.checkbox
        { id = UiId.YouTube YouTube.Types.SubscribeButton
        , pad = Ui.padXY 6 1
        , isChecked = isSubscribed channelId model
        }
        (Ui.text "Subscribed")


{-| Whether a channel's videos show its picture instead of their own.
-}
thumbnailsCheckbox : YouTube.Types.UiId -> YouTube.Types.ChannelId -> Model -> Ui.Element UiId
thumbnailsCheckbox id channelId model =
    Ui.checkbox
        { id = UiId.YouTube id
        , pad = Ui.padXY 6 1
        , isChecked = SeqSet.member channelId model.hiddenThumbnails
        }
        (Ui.text "Hide thumbnails")


{-| `thumbnailsCheckbox` on a channel's page. Vimeo's videos don't say which channel here they are from, and its channels
have no pictures.
-}
channelThumbnails : YouTube.Types.ChannelId -> Model -> List (Ui.Element UiId)
channelThumbnails channelId model =
    case channelId of
        YouTube.Types.YouTubeChannel _ ->
            if isSubscribed channelId model then
                [ thumbnailsCheckbox YouTube.Types.ChannelThumbnailsButton channelId model ]

            else
                []

        YouTube.Types.VimeoChannel _ ->
            []


segment : Color -> Sprite.Font -> String -> Sprite.Segment
segment color font text =
    { text = text, color = color, font = font, decorations = [], link = Nothing }


{-| A text in which the web addresses can be clicked.
-}
describedText : String -> Ui.TargetSize -> Ui.Element UiId
describedText text target =
    Ui.customText2
        Sprite.Small
        (Links.inText text
            |> List.map
                (\piece ->
                    case piece.link of
                        Just _ ->
                            { text = piece.text
                            , color = Color.linkColor
                            , font = App.sans
                            , decorations = [ Sprite.Underline ]
                            , link = piece.link
                            }

                        Nothing ->
                            segment Color.textColor App.sans piece.text
                )
        )
        target
        |> Ui.links (UiId.YouTube YouTube.Types.TextLink)



-- VIEW: A VIDEO


watchView :
    Coord Units.UiPixels
    -> Maybe Time.Posix
    -> SoundVolume.Model
    -> Model
    -> YouTube.Api.Video
    -> YouTube.Player.Player
    -> Ui.Element UiId
watchView size time volume model video player =
    let
        controls : Int -> Ui.Element UiId
        controls inWidth =
            controlsView inWidth time volume model player

        controlsHeight : Int
        controlsHeight =
            Coord.yRaw (Ui.size (controls (Coord.xRaw size)))

        -- Whether there is a column beside the video, for those like it. Vimeo doesn't say which are.
        isWide : Bool
        isWide =
            Coord.xRaw size
                >= wideWindow
                && (case video.id of
                        YouTube.Types.YouTubeVideo _ ->
                            True

                        YouTube.Types.BilibiliVideo _ ->
                            True

                        YouTube.Types.VimeoVideo _ ->
                            False
                   )

        width : Int
        width =
            if isWide then
                Coord.xRaw size - besideWidth - gap

            else
                Coord.xRaw size

        -- At least a third of the height is for what is under it.
        screen : Coord Units.UiPixels
        screen =
            Coord.xy width (min (width * 9 // 16) ((Coord.yRaw size - controlsHeight - 2 * gap) * 4 // 5))

        described : Int -> List (Ui.TargetSize -> Ui.Element UiId) -> Ui.Element UiId
        described height more =
            pageViewport (Coord.xy width height) (Ui.column2 cardGap (aboutView time model video player :: more)) model

        under : Int
        under =
            Coord.yRaw size - Coord.yRaw screen - controlsHeight - 2 * gap

        related : Int -> Ui.Element UiId
        related inWidth =
            gridView inWidth time model model.visit.items
    in
    if isWide then
        Ui.rowTop
            gap
            [ Ui.column gap [ screenView screen 0 time model player, controls width, described under [] ]
            , Ui.viewport2
                (UiId.YouTube YouTube.Types.RelatedViewport)
                (Ui.el2
                    { pad = Ui.padXY pagePadding pagePadding, style = Ui.NoBorderOrFill }
                    (Ui.fixed2 (related (Coord.xRaw pictureSize)))
                )
                { width = Just besideWidth, height = Just (Coord.yRaw size) }
            ]

    else
        Ui.column
            gap
            [ screenView screen 0 time model player
            , controls width
            , described under [ Ui.fixed2 (related (width - scrolledPadding)) ]
            ]


{-| The video's title, channel and description.
-}
aboutView : Maybe Time.Posix -> Model -> YouTube.Api.Video -> YouTube.Player.Player -> Ui.TargetSize -> Ui.Element UiId
aboutView time model video player =
    Ui.column2
        gap
        [ Ui.customText2 App.headingSize [ segment Color.textColor App.sans video.title ]
        , Ui.fixed2
            (Ui.row
                gap
                ((case video.channelId of
                    Just channelId ->
                        [ channelButton model channelId video.channel (avatarOf channelId model)
                        , subscribeButton channelId model
                        ]

                    Nothing ->
                        [ Ui.text video.channel ]
                 )
                    ++ [ Ui.colorText Color.dimTextColor (joined [ video.views, ageText time video.age ])

                       -- Last, so that nothing moves when what it says changes.
                       , textButton YouTube.Types.CopyLinkButton
                            (if model.hasCopiedLink then
                                "Link copied"

                             else
                                "Copy link"
                            )
                       ]
                )
            )
        , case YouTube.Player.info player of
            Just info ->
                describedText info.description

            Nothing ->
                Ui.fixed2 Ui.empty
        ]


{-| The video's picture in the middle of a black box this big, and what it waits for, if it does. The lowest `covered` pixels are
behind something.
-}
screenView : Coord Units.UiPixels -> Int -> Maybe Time.Posix -> Model -> YouTube.Player.Player -> Ui.Element UiId
screenView size covered time model player =
    let
        black : List (Sprite.Triangle Units.UiPixels)
        black =
            Sprite.rectangle Color.black { topLeft = Coord.origin, bottomRight = size } Coord.origin size

        picture : List (Sprite.Triangle Units.UiPixels)
        picture =
            case YouTube.Player.streamed player of
                Just streamed ->
                    let
                        file : VideoFile
                        file =
                            Streamed.video streamed

                        own : { width : Int, height : Int }
                        own =
                            VideoFile.size file

                        scale : Float
                        scale =
                            min
                                (toFloat (Coord.xRaw size) / toFloat (max 1 own.width))
                                (toFloat (Coord.yRaw size) / toFloat (max 1 own.height))

                        shown : Coord Units.UiPixels
                        shown =
                            Coord.xy (round (toFloat own.width * scale)) (round (toFloat own.height * scale))
                    in
                    Sprite.video file (Duration.milliseconds (toFloat (YouTube.Player.position time player))) shown
                        |> Sprite.scaleAndMove 1
                            ( toFloat ((Coord.xRaw size - Coord.xRaw shown) // 2)
                            , toFloat ((Coord.yRaw size - Coord.yRaw shown) // 2)
                            )

                Nothing ->
                    []

        note : Ui.Element UiId -> ( Coord Units.UiPixels, Ui.Element UiId )
        note element =
            ( Coord.origin
            , Ui.center { size = size } (Ui.el { pad = Ui.padXY 8 4, style = Ui.FillOnly Color.black } element)
            )

        notes : List ( Coord Units.UiPixels, Ui.Element UiId )
        notes =
            case YouTube.Player.error player of
                Just error ->
                    [ note
                        (Ui.column
                            gap
                            [ Ui.customTextWrapped Sprite.Small
                                (Units.ui (min 500 (Coord.xRaw size - 40)))
                                [ segment Color.errorColor App.sans error ]
                            , textButton YouTube.Types.TryAgainButton "Try again"
                            ]
                        )
                    ]

                Nothing ->
                    if YouTube.Player.isWaiting player then
                        [ note (Ui.colorText Color.white "Loading...") ]

                    else
                        []
    in
    Ui.inFrontClipped size
        (( Coord.origin
         , Ui.customButton
            { id = UiId.YouTube YouTube.Types.Picture
            , pad = Ui.noPadding
            , inFront = []
            , style = Ui.NoBorderOrFill
            , borderAndFillFocus = Ui.NoBorderOrFill
            }
            (Ui.triangles { size = size, triangles = black ++ picture })
         )
            :: subtitlesView (Coord.minus (Coord.xy 0 covered) size) time model player
            ++ notes
        )


{-| What is said now, at the bottom of the picture.
-}
subtitlesView :
    Coord Units.UiPixels
    -> Maybe Time.Posix
    -> Model
    -> YouTube.Player.Player
    -> List ( Coord Units.UiPixels, Ui.Element UiId )
subtitlesView size time model player =
    let
        fontSize : Sprite.FontSize
        fontSize =
            -- Only a video that fills the screen is this wide: others that have subtitles are next to more videos.
            if Coord.xRaw size >= 1800 then
                Sprite.VeryBig

            else if Coord.xRaw size >= 900 then
                Sprite.Big

            else
                Sprite.Small

        width : Int
        width =
            min 1000 (Coord.xRaw size * 9 // 10)

        line : List Sprite.Segment -> Ui.Element UiId
        line segments =
            Ui.centerX (Units.ui width)
                (Ui.el
                    { pad = Ui.padXY 8 0, style = Ui.FillOnly (Color.rgba255 0 0 0 200) }
                    (Ui.customText fontSize segments)
                )

        textView : Color -> String -> List ( Coord Units.UiPixels, Ui.Element UiId )
        textView color text =
            let
                lines : Ui.Element UiId
                lines =
                    Sprite.wrapLines fontSize (Units.ui (width - 16)) [ segment color App.sans text ]
                        |> List.map line
                        |> Ui.column 0
            in
            [ ( Coord.xy ((Coord.xRaw size - width) // 2) (Coord.yRaw size - Coord.yRaw (Ui.size lines) - 12), lines ) ]
    in
    if model.showsSubtitles then
        case model.subtitles of
            GotSubtitles [] ->
                textView Color.dimTextColor "This video has no subtitles."

            GotSubtitles subtitles ->
                case YouTube.Subtitles.at (YouTube.Player.position time player) subtitles of
                    Just text ->
                        textView Color.white text

                    Nothing ->
                        []

            SubtitlesFailed error ->
                textView Color.errorColor ("No subtitles: " ++ error)

            WaitingForSubtitles _ ->
                textView Color.dimTextColor "Loading subtitles..."

            NotAsked ->
                []

    else
        []


{-| The row under the picture.
-}
controlsView : Int -> Maybe Time.Posix -> SoundVolume.Model -> Model -> YouTube.Player.Player -> Ui.Element UiId
controlsView width time volume model player =
    let
        length : Int
        length =
            YouTube.Player.length player

        position : Int
        position =
            YouTube.Player.position time player

        -- As wide as it gets, so that the bar doesn't change its size as it plays.
        playButton : Ui.Element UiId
        playButton =
            Ui.button { id = UiId.YouTube YouTube.Types.PlayButton, pad = Ui.padXY 6 1 }
                (Ui.left (Coord.x (Ui.size (Ui.text "Pause")))
                    (Ui.text
                        (if YouTube.Player.isPlaying player then
                            "Pause"

                         else
                            "Play"
                        )
                    )
                )

        timeText : Int -> Ui.Element UiId
        timeText at =
            Ui.text (Clock.longClock at ++ " / " ++ Clock.longClock length)

        quality : { lines : Int, framesPerSecond : Int } -> Ui.RadioOption UiId
        quality { lines, framesPerSecond } =
            { id = UiId.YouTube (YouTube.Types.QualityButton lines)
            , isSelected = YouTube.Player.quality player == Just lines
            , label =
                Ui.text
                    (String.fromInt lines
                        ++ "p"
                        ++ (if framesPerSecond > 30 then
                                String.fromInt framesPerSecond

                            else
                                ""
                           )
                    )
            }

        subtitlesButton : List (Ui.Element UiId)
        subtitlesButton =
            case YouTube.Player.videoId player of
                YouTube.Types.YouTubeVideo _ ->
                    [ Ui.checkbox
                        { id = UiId.YouTube YouTube.Types.SubtitlesButton
                        , pad = Ui.padXY 6 1
                        , isChecked = model.showsSubtitles
                        }
                        (App.hotkeyLabel "" "S" "ubtitles")
                    ]

                YouTube.Types.VimeoVideo _ ->
                    []

                YouTube.Types.BilibiliVideo _ ->
                    []

        after : Ui.Element UiId
        after =
            Ui.row
                gap
                (Ui.left (Coord.x (Ui.size (timeText length))) (timeText position)
                    :: Ui.radioRow (Ui.padXY 6 1) (List.map quality (YouTube.Player.qualities player))
                    :: SoundVolume.controls
                        { muteId = UiId.YouTube YouTube.Types.MuteButton
                        , sliderId = UiId.YouTube YouTube.Types.VolumeSlider
                        , sliderWidth = Units.ui 80
                        }
                        volume
                    :: subtitlesButton
                    ++ [ Ui.checkbox
                            { id = UiId.YouTube YouTube.Types.WideButton
                            , pad = Ui.padXY 6 1
                            , isChecked = model.fillsWindow
                            }
                            (App.hotkeyLabel "" "F" "ill window")
                       ]
                )

        height : Int
        height =
            Coord.yRaw (Ui.size playButton)

        seekBar : Int -> Ui.Element UiId
        seekBar barWidth =
            let
                slider : Ui.Element UiId
                slider =
                    Ui.slider
                        { id = UiId.YouTube YouTube.Types.SeekBar
                        , width = Units.ui barWidth
                        , level = toFloat position / toFloat (max 1 length)
                        }
            in
            Ui.el
                { pad = Ui.padXY 0 (max 0 ((height - Coord.yRaw (Ui.size slider)) // 2)), style = Ui.NoBorderOrFill }
                slider

        besideBar : Int
        besideBar =
            Coord.xRaw (Ui.size playButton) + Coord.xRaw (Ui.size after) + 2 * gap
    in
    if width - besideBar >= 200 then
        Ui.row gap [ playButton, seekBar (width - besideBar), after ]

    else
        Ui.column 4 [ Ui.row gap [ playButton, seekBar (width - Coord.xRaw (Ui.size playButton) - gap) ], after ]
