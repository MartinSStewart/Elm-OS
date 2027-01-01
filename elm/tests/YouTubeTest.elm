module YouTubeTest exposing (suite)

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import ClipMp4
import Coord
import Dict
import Duration
import Effect
import Expect
import Json.Decode
import LargeData
import SeqDict
import SoundVolume
import Test exposing (Test)
import TestEvent
import Time
import Ui
import UiId
import YouTube
import YouTube.Api
import YouTube.Bilibili
import YouTube.Player
import YouTube.Subtitles
import YouTube.Types
import YouTube.Vimeo


suite : Test
suite =
    Test.describe "YouTube"
        [ Test.describe "addresses"
            (List.map
                (\( address, expected ) ->
                    Test.test address (\_ -> YouTube.Api.target address |> Expect.equal expected)
                )
                [ ( "https://www.youtube.com/watch?v=aqz-KE-bpKQ", Just youTubeVideo )
                , ( "https://m.youtube.com/watch?list=abc&v=aqz-KE-bpKQ&t=30#here", Just youTubeVideo )
                , ( "youtu.be/aqz-KE-bpKQ?si=abc", Just youTubeVideo )
                , ( "https://www.youtube.com/shorts/aqz-KE-bpKQ", Just youTubeVideo )
                , ( "https://www.youtube.com/channel/UCSMOQeBJ2RAnuFungnQOxLg/videos"
                  , Just (YouTube.Api.ChannelTarget (YouTube.Types.YouTubeChannel "UCSMOQeBJ2RAnuFungnQOxLg"))
                  )
                , ( "https://www.youtube.com/watch?v=short", Nothing )
                , ( "https://www.youtube.com/feed/trending", Nothing )
                , ( "https://example.com/watch?v=aqz-KE-bpKQ", Nothing )
                , ( "big buck bunny", Nothing )
                , ( "https://vimeo.com/76979871", vimeoVideo "76979871" )
                , ( "https://vimeo.com/76979871/8272103f6e", vimeoVideo "76979871/8272103f6e" )
                , ( "https://player.vimeo.com/video/76979871?h=8272103f6e", vimeoVideo "76979871/8272103f6e" )
                , ( "https://vimeo.com/channels/staffpicks/1234009463", vimeoVideo "1234009463" )
                , ( "https://vimeo.com/channels/staffpicks", vimeoChannel "channels/staffpicks" )
                , ( "vimeo.com/someone", vimeoChannel "someone" )
                , ( "https://vimeo.com/", Nothing )
                , ( "https://www.bilibili.com/video/BV1GJ411x7h7/?spm_id_from=333"
                  , Just (YouTube.Api.VideoTarget (YouTube.Types.BilibiliVideo "BV1GJ411x7h7"))
                  )
                , ( "https://www.bilibili.com/", Nothing )
                ]
            )
        , Test.test "the address that Copy link gives leads back to the video"
            (\_ ->
                let
                    videos : List YouTube.Types.VideoId
                    videos =
                        [ YouTube.Types.YouTubeVideo "aqz-KE-bpKQ"
                        , YouTube.Types.VimeoVideo "76979871"
                        , YouTube.Types.VimeoVideo "76979871/8272103f6e"
                        , YouTube.Types.BilibiliVideo "BV1GJ411x7h7"
                        ]
                in
                List.map (\video -> YouTube.Api.target (YouTube.Api.videoAddress video)) videos
                    |> Expect.equal (List.map (\video -> Just (YouTube.Api.VideoTarget video)) videos)
            )
        , Test.test "Copy link copies the address of the video shown, and says so until another page is"
            (\_ ->
                let
                    watching : YouTube.Model
                    watching =
                        YouTube.init |> (\init -> { init | player = Just playing.player })

                    ( copied, outMsg ) =
                        YouTube.onClick TestEvent.event YouTube.Types.CopyLinkButton watching

                    ( left, _ ) =
                        YouTube.onClick TestEvent.event YouTube.Types.HistoryButton copied
                in
                ( outMsg, copied.hasCopiedLink, left.hasCopiedLink )
                    |> Expect.equal ( YouTube.Copy "https://www.youtube.com/watch?v=aqz-KE-bpKQ", True, False )
            )
        , Test.test "search results are videos and channels, without what isn't known"
            (\_ ->
                Json.Decode.decodeString YouTube.Api.decodePage searchAnswer
                    |> Expect.equal
                        (Ok
                            { items =
                                [ YouTube.Api.VideoItem
                                    { id = YouTube.Types.YouTubeVideo "aqz-KE-bpKQ"
                                    , title = "Big Buck Bunny"
                                    , channel = "Blender"
                                    , channelId = Just (YouTube.Types.YouTubeChannel "UCSMOQeBJ2RAnuFungnQOxLg")
                                    , thumbnail = thumbnail
                                    , length = "10:35"
                                    , views = "23 views"
                                    , age = YouTube.Api.Ago "12 years ago"
                                    , isShort = False
                                    }
                                , YouTube.Api.ChannelItem
                                    { id = uc1
                                    , name = "Bunnies"
                                    , about = "5 subscribers"
                                    , avatar = "https://yt3.ggpht.com/bunnies=s88-c-k-c0x00ffffff-no-rj-mo"
                                    }
                                ]
                            , more = Just "next page"
                            }
                        )
            )
        , Test.test "a channel's videos are the channel's"
            (\_ ->
                Json.Decode.decodeString YouTube.Api.decodeChannel channelAnswer
                    |> Expect.equal
                        (Ok
                            ( { id = uc1, name = "Blender", about = "Films", avatar = blenderAvatar }
                            , { items =
                                    [ YouTube.Api.VideoItem
                                        { id = YouTube.Types.YouTubeVideo "aqz-KE-bpKQ"
                                        , title = "Big Buck Bunny"
                                        , channel = "Blender"
                                        , channelId = Just uc1
                                        , thumbnail = thumbnail
                                        , length = "10:35"
                                        , views = "23K views"
                                        , age = YouTube.Api.Ago "1 month ago"
                                        , isShort = False
                                        }
                                    ]
                              , more = Nothing
                              }
                            )
                        )
            )
        , Test.test "the answer about what is beside a video says whose it is, with the channel's picture"
            (\_ ->
                Json.Decode.decodeString YouTube.Api.decodeRelated relatedAnswer
                    |> Expect.equal
                        (Ok
                            ( Just { id = uc1, name = "Blender", about = "5 subscribers", avatar = blenderAvatar }
                            , { items = [], more = Nothing }
                            )
                        )
            )
        , Test.test "a subscription without a picture gets one from its channel's page"
            (\_ ->
                let
                    model : YouTube.Model
                    model =
                        YouTube.init
                            |> (\init ->
                                    { init
                                        | subscriptions = [ { id = uc1, name = "Blender", about = "", avatar = "" } ]
                                    }
                               )

                    ( opened, openedOutMsg ) =
                        YouTube.onAppOpen TestEvent.event model

                    pageRequests : List YouTube.RequestId
                    pageRequests =
                        case openedOutMsg of
                            YouTube.Requests effects ->
                                List.filterMap
                                    (\effect ->
                                        case effect of
                                            YouTube.Fetch (YouTube.AvatarRequest number) request ->
                                                if request == YouTube.Api.channelRequest "UC1" then
                                                    Just (YouTube.AvatarRequest number)

                                                else
                                                    Nothing

                                            _ ->
                                                Nothing
                                    )
                                    effects

                            _ ->
                                []

                    answered : ( YouTube.Model, List YouTube.Effect )
                    answered =
                        List.foldl
                            (\requestId ( model2, _ ) ->
                                YouTube.gotHttpRequest
                                    Nothing
                                    requestId
                                    (Ok
                                        { status = 200
                                        , body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string channelAnswer))
                                        }
                                    )
                                    model2
                            )
                            ( opened, [] )
                            pageRequests

                    pictureAddresses : List String
                    pictureAddresses =
                        List.filterMap
                            (\effect ->
                                case effect of
                                    YouTube.Fetch (YouTube.PictureRequest _) request ->
                                        Just request.url

                                    _ ->
                                        Nothing
                            )
                            (Tuple.second answered)
                in
                ( List.length pageRequests, List.map .avatar (Tuple.first answered).subscriptions, pictureAddresses )
                    |> Expect.equal ( 1, [ blenderAvatar ], [ blenderAvatar ] )
            )
        , Test.test "a feed has the times of its videos"
            (\_ ->
                YouTube.Api.parseFeed feedAnswer
                    |> Expect.equal
                        [ { id = YouTube.Types.YouTubeVideo "aqz-KE-bpKQ"
                          , title = "Buck & Bunny"
                          , channel = "Blender"
                          , channelId = Just uc1
                          , thumbnail = thumbnail
                          , length = ""
                          , views = "1.2K views"
                          , age = YouTube.Api.At 1795542598
                          , isShort = False
                          }
                        ]
            )
        , Test.test "a feed says which videos are Shorts"
            (\_ ->
                String.replace
                    "<yt:videoId>"
                    "<link rel=\"alternate\" href=\"https://www.youtube.com/shorts/aqz-KE-bpKQ\"/><yt:videoId>"
                    feedAnswer
                    |> YouTube.Api.parseFeed
                    |> List.map .isShort
                    |> Expect.equal [ True ]
            )
        , Test.test "search results have the Shorts of their shelf"
            (\_ ->
                Json.Decode.decodeString YouTube.Api.decodePage shortsAnswer
                    |> Expect.equal
                        (Ok
                            { items =
                                [ YouTube.Api.VideoItem
                                    { id = YouTube.Types.YouTubeVideo "aqz-KE-bpKQ"
                                    , title = "A short bunny"
                                    , channel = ""
                                    , channelId = Just (YouTube.Types.YouTubeChannel "UCSMOQeBJ2RAnuFungnQOxLg")
                                    , thumbnail = thumbnail
                                    , length = ""
                                    , views = "45M views"
                                    , age = YouTube.Api.Ago "3y ago"
                                    , isShort = True
                                    }
                                ]
                            , more = Nothing
                            }
                        )
            )
        , Test.test "a video that can't be played says why"
            (\_ ->
                Json.Decode.decodeString
                    YouTube.Api.decodeInfo
                    """{"playabilityStatus":{"status":"LOGIN_REQUIRED","reason":"Sign in to confirm your age"}}"""
                    |> Expect.equal (Ok (Err "YouTube says: Sign in to confirm your age"))
            )
        , Test.test "a video plays from its start to its end"
            (\_ ->
                let
                    positions : List Int
                    positions =
                        (run 40 works playing).positions

                    steps : List Int
                    steps =
                        List.map2 (\before after -> after - before) positions (List.drop 1 positions)
                in
                ( List.maximum positions, List.minimum steps, List.maximum steps )
                    |> Expect.equal ( Just 1000, Just 0, Just 50 )
            )
        , Test.test "the best pictures there are up to the quality that was chosen"
            (\_ ->
                let
                    player : YouTube.Player.Player
                    player =
                        (run 5 works playing).player
                in
                ( YouTube.Player.qualities player, YouTube.Player.quality player )
                    |> Expect.equal
                        ( [ { lines = 1080, framesPerSecond = 60 }, { lines = 360, framesPerSecond = 30 } ], Just 360 )
            )
        , Test.test "it waits where a piece is missing, and goes on when it comes"
            (\_ ->
                let
                    -- The end of the pictures doesn't come.
                    slow : Server
                    slow url from =
                        if url == "small" && from == 2101 then
                            Nothing

                        else
                            works url from

                    waiting : Run
                    waiting =
                        run 40 slow playing
                in
                ( List.maximum waiting.positions, YouTube.Player.isWaiting waiting.player )
                    |> Expect.all
                        [ Expect.equal ( Just 0, True )
                        , \_ ->
                            run 40 works { waiting | positions = [] }
                                |> .positions
                                |> List.maximum
                                |> Expect.equal (Just 1000)
                        ]
            )
        , Test.test "addresses that don't work any more are asked for again"
            (\_ ->
                let
                    old : Server
                    old url from =
                        if url == "player" then
                            works url from

                        else
                            Just ( 403, noBytes )

                    refused : Run
                    refused =
                        run 3 old playing
                in
                run 100 works refused
                    |> (\{ positions, asked } ->
                            ( List.maximum positions, List.length (List.filter ((==) "player") asked) )
                       )
                    |> Expect.equal ( Just 1000, 2 )
            )
        , Test.test "it gives up when they never work, and tries again when it is told to"
            (\_ ->
                let
                    never : Server
                    never url from =
                        if url == "player" then
                            works url from

                        else
                            Just ( 403, noBytes )

                    gaveUp : Run
                    gaveUp =
                        run 1200 never playing
                in
                ( YouTube.Player.error gaveUp.player, List.length gaveUp.asked < 30 )
                    |> Expect.all
                        [ Expect.equal ( Just "YouTube answered with an error (403).", True )
                        , \_ ->
                            run 40 works { gaveUp | player = YouTube.Player.tryAgain gaveUp.player }
                                |> .positions
                                |> List.maximum
                                |> Expect.equal (Just 1000)
                        ]
            )
        , Test.test "when YouTube refuses to say anything it is asked once"
            (\_ ->
                run 200 (\_ _ -> Just ( 403, noBytes )) playing
                    |> .asked
                    |> Expect.equal [ "player" ]
            )
        , Test.test "subtitles are asked for by the video's id"
            (\_ ->
                (YouTube.Subtitles.request "aqz-KE-bpKQ").body
                    |> Maybe.andThen (\body -> Bytes.Decode.decode (Bytes.Decode.string (Bytes.width body)) body)
                    |> Maybe.andThen
                        (\body ->
                            Json.Decode.decodeString (Json.Decode.field "params" Json.Decode.string) body
                                |> Result.toMaybe
                        )
                    |> Expect.equal (Just "qgkPCgthcXotS0UtYnBLURgB")
            )
        , Test.test
            "subtitles last until the next one, or as long as it takes to say them, and chapters' names aren't any"
            (\_ ->
                Json.Decode.decodeString YouTube.Subtitles.decode subtitlesAnswer
                    |> Expect.equal
                        (Ok
                            [ { from = 195192, until = 197752, text = "[music]" }
                            , { from = 239000, until = 240500, text = "Hello there." }
                            , { from = 240500, until = 243140, text = "Goodbye." }
                            ]
                        )
            )
        , Test.test "a video without subtitles has none"
            (\_ ->
                Json.Decode.decodeString YouTube.Subtitles.decode """{"trackingParams":"a"}""" |> Expect.equal (Ok [])
            )
        , Test.test "a video whose subtitles are turned off can still have chapters, which have none"
            (\_ ->
                Json.Decode.decodeString
                    YouTube.Subtitles.decode
                    """{"content":{"engagementPanelSectionListRenderer":{"content":{"sectionListRenderer":{"contents":[
{"itemSectionRenderer":{"header":{"macroMarkersPanelItemViewModel":{"item":{"timelineChapterViewModel":{"title":"Chapter 1"}}}}}},
{"itemSectionRenderer":{"header":{"macroMarkersPanelItemViewModel":{"item":{"timelineChapterViewModel":{"title":"Chapter 2"}}}}}}
]}}}}}"""
                    |> Expect.equal (Ok [])
            )
        , Test.test "a long paragraph is shown in parts, one after another"
            (\_ ->
                let
                    text : String
                    text =
                        List.repeat 40 "word" |> String.join " "

                    subtitles : List YouTube.Subtitles.Subtitle
                    subtitles =
                        Json.Decode.decodeString
                            YouTube.Subtitles.decode
                            (String.replace "Hello there." text subtitlesAnswer)
                            |> Result.withDefault []
                            |> List.filter (\subtitle -> subtitle.from >= 239000 && subtitle.until <= 240500)
                in
                ( List.map .text subtitles |> String.join " "
                , List.map (\subtitle -> String.length subtitle.text < 90) subtitles
                , ( List.drop 1 subtitles |> List.map .from, List.map .until subtitles )
                )
                    |> Expect.equal ( text, [ True, True, True ], ( [ 239527, 240055 ], [ 239527, 240055, 240500 ] ) )
            )
        , Test.test "a video that fills the window has its controls while the mouse moves"
            (\_ ->
                let
                    model : YouTube.Model
                    model =
                        YouTube.init
                            |> (\init ->
                                    { init
                                        | player =
                                            Just
                                                (YouTube.Player.start
                                                    { id = YouTube.Types.YouTubeVideo "aqz-KE-bpKQ"
                                                    , quality = 720
                                                    , position = 0
                                                    }
                                                )
                                        , fillsWindow = True
                                    }
                               )

                    hasButton : YouTube.Types.UiId -> Float -> Bool
                    hasButton id secondsStill =
                        YouTube.view (Coord.xy 1920 1080) Nothing (Duration.seconds secondsStill) SoundVolume.init model
                            |> Ui.findInput Ui.init (UiId.YouTube id)
                            |> (/=) Nothing
                in
                [ hasButton YouTube.Types.PlayButton 0.5
                , hasButton YouTube.Types.PlayButton 3
                , hasButton YouTube.Types.Picture 0.5
                , hasButton YouTube.Types.Picture 3
                ]
                    |> Expect.equal [ True, False, True, True ]
            )
        , Test.test "the subscriptions list all videos, only the normal ones, or only the Shorts"
            (\_ ->
                let
                    model : YouTube.Model
                    model =
                        YouTube.init
                            |> (\init ->
                                    { init
                                        | subscriptions = [ { id = uc1, name = "Blender", about = "", avatar = "" } ]
                                        , feeds =
                                            SeqDict.singleton uc1
                                                (YouTube.Api.parseFeed feedAnswer
                                                    ++ List.map
                                                        (\video -> { video | isShort = True })
                                                        (YouTube.Api.parseFeed feedAnswer)
                                                    ++ YouTube.Api.parseFeed feedAnswer
                                                )
                                    }
                               )

                    listed : YouTube.Types.Filter -> List Bool
                    listed filter =
                        List.map
                            (\index ->
                                YouTube.view
                                    (Coord.xy 1920 1080)
                                    Nothing
                                    (Duration.seconds 0)
                                    SoundVolume.init
                                    { model | filter = filter }
                                    |> Ui.findInput Ui.init (UiId.YouTube (YouTube.Types.ItemButton index))
                                    |> (/=) Nothing
                            )
                            [ 0, 1, 2 ]
                in
                List.map listed [ YouTube.Types.AllVideos, YouTube.Types.NormalVideos, YouTube.Types.ShortVideos ]
                    |> Expect.equal [ [ True, True, True ], [ True, True, False ], [ True, False, False ] ]
            )
        , Test.test "the search results leave out hidden channels"
            (\_ ->
                let
                    visit : YouTube.Visit
                    visit =
                        YouTube.init.visit

                    model : YouTube.Model
                    model =
                        YouTube.init
                            |> (\init ->
                                    { init
                                        | visit =
                                            { visit
                                                | page = YouTube.ResultsPage "bunny"
                                                , items =
                                                    Json.Decode.decodeString YouTube.Api.decodePage searchAnswer
                                                        |> Result.map .items
                                                        |> Result.withDefault []
                                            }
                                    }
                               )

                    listed : YouTube.Model -> List Bool
                    listed shown =
                        List.map
                            (\index ->
                                YouTube.view (Coord.xy 1920 1080) Nothing (Duration.seconds 0) SoundVolume.init shown
                                    |> Ui.findInput Ui.init (UiId.YouTube (YouTube.Types.HideChannelButton index))
                                    |> (/=) Nothing
                            )
                            [ 0, 1 ]
                in
                ( listed model
                , listed { model | hiddenChannels = SeqDict.singleton uc1 "Bunnies" }
                )
                    |> Expect.equal ( [ True, True ], [ True, False ] )
            )
        , Test.test "a subscribed channel's results can have their pictures hidden instead, with the buttons level"
            (\_ ->
                let
                    visit : YouTube.Visit
                    visit =
                        YouTube.init.visit

                    model : YouTube.Model
                    model =
                        YouTube.init
                            |> (\init ->
                                    { init
                                        | subscriptions = [ { id = uc1, name = "Bunnies", about = "", avatar = "" } ]
                                        , visit =
                                            { visit
                                                | page = YouTube.ResultsPage "bunny"
                                                , items =
                                                    Json.Decode.decodeString YouTube.Api.decodePage searchAnswer
                                                        |> Result.map .items
                                                        |> Result.withDefault []
                                            }
                                    }
                               )

                    bottom : YouTube.Types.UiId -> Maybe Int
                    bottom id =
                        case
                            YouTube.view (Coord.xy 1920 1080) Nothing (Duration.seconds 0) SoundVolume.init model
                                |> Ui.findInput Ui.init (UiId.YouTube id)
                        of
                            Just (Ui.ButtonType button) ->
                                Just (Coord.yRaw button.position + Coord.yRaw button.size)

                            _ ->
                                Nothing
                in
                ( bottom (YouTube.Types.HideThumbnailsButton 0)
                , bottom (YouTube.Types.HideChannelButton 1)
                , bottom (YouTube.Types.HideChannelButton 0)
                    /= Nothing
                    && bottom (YouTube.Types.HideChannelButton 0)
                    == bottom (YouTube.Types.HideThumbnailsButton 1)
                )
                    |> Expect.equal ( Nothing, Nothing, True )
            )
        , Test.test "a Vimeo video plays: its page, its list of streams, then pieces at their own addresses"
            (\_ ->
                let
                    vimeo : Run
                    vimeo =
                        { playing
                            | player =
                                YouTube.Player.start
                                    { id = YouTube.Types.VimeoVideo "1", quality = 720, position = 0 }
                        }
                            |> run 4 vimeoServer
                in
                ( vimeo.asked |> List.take 2, YouTube.Player.qualities vimeo.player, YouTube.Player.error vimeo.player )
                    |> Expect.equal
                        ( [ "player", "https://cdn.example/x/v2/playlist/av/playlist.json" ]
                        , [ { lines = 360, framesPerSecond = 30 } ]
                        , Nothing
                        )
            )
        , Test.test "a copy protected Vimeo video says so"
            (\_ ->
                YouTube.Vimeo.parseConfig (String.replace "/v2/playlist/" "/v2/playlist/drm/" vimeoPage)
                    |> Expect.equal (Err "This video is copy protected, so it can't be played here.")
            )
        , Test.test "a Vimeo feed has its videos, with their keys and times"
            (\_ ->
                YouTube.Vimeo.decodeFeed "channels/staffpicks" vimeoFeed
                    |> Expect.equal
                        ( { id = YouTube.Types.VimeoChannel "channels/staffpicks"
                          , name = "Vimeo Staff Picks"
                          , about = ""
                          , avatar = ""
                          }
                        , [ { id = YouTube.Types.VimeoVideo "1231490967/057e5e1679"
                            , title = "Round & Round"
                            , channel = "Christopher"
                            , channelId = Nothing
                            , thumbnail = "https://i.vimeocdn.com/video/1-d_320?region=us"
                            , length = "3:29"
                            , views = ""
                            , age = YouTube.Api.At 1797516809
                            , isShort = False
                            }
                          ]
                        )
            )
        , Test.test "bilibili's search results are its videos, without the marks in their titles"
            (\_ ->
                Json.Decode.decodeString (YouTube.Bilibili.decodeSearch 1) bilibiliSearch
                    |> Expect.equal
                        (Ok
                            (Ok
                                { items =
                                    [ YouTube.Api.VideoItem
                                        { id = YouTube.Types.BilibiliVideo "BV1"
                                        , title = "A Cat"
                                        , channel = "Someone"
                                        , channelId = Nothing
                                        , thumbnail = "https://i2.hdslb.com/a.jpg@320w_180h_1c.jpg"
                                        , length = "26:06"
                                        , views = "4K views"
                                        , age = YouTube.Api.At 1797971265
                                        , isShort = False
                                        }
                                    ]
                                , more = Just "2"
                                }
                            )
                        )
            )
        , Test.test "a search for Chinese words asks with their UTF-8 bytes"
            (\_ ->
                (YouTube.Bilibili.searchRequest "猫 a" 1).url
                    |> Expect.equal
                        "https://api.bilibili.com/x/web-interface/search/all/v2?keyword=%E7%8C%AB%20a&page=1"
            )
        , Test.test "after the computer was off it goes on from where it was"
            (\_ ->
                let
                    before : Run
                    before =
                        run 15 works playing

                    at : Run -> Int
                    at now =
                        YouTube.Player.position (Just (Time.millisToPosix now.time)) now.player
                in
                (at (run 2 works { before | time = before.time + 3600000 }) - at before)
                    |> Expect.atMost 100
            )
        ]


uc1 : YouTube.Types.ChannelId
uc1 =
    YouTube.Types.YouTubeChannel "UC1"


blenderAvatar : String
blenderAvatar =
    "https://yt3.googleusercontent.com/blender=s88-c-k-c0x00ffffff-no-rj"


relatedAnswer : String
relatedAnswer =
    """{"contents":{"twoColumnWatchNextResults":{"results":{"results":{"contents":[{"videoPrimaryInfoRenderer":{}},
{"videoSecondaryInfoRenderer":{"owner":{"videoOwnerRenderer":{
"thumbnail":{"thumbnails":[{"url":"https://yt3.googleusercontent.com/blender=s48-c-k-c0x00ffffff-no-rj","width":48,"height":48}]},
"title":{"runs":[{"text":"Blender"}]},"navigationEndpoint":{"browseEndpoint":{"browseId":"UC1"}},
"subscriberCountText":{"simpleText":"5 subscribers"}}}}}]}},"secondaryResults":{}}}}"""


thumbnail : String
thumbnail =
    "https://i.ytimg.com/vi/aqz-KE-bpKQ/mqdefault.jpg"


youTubeVideo : YouTube.Api.Target
youTubeVideo =
    YouTube.Api.VideoTarget (YouTube.Types.YouTubeVideo "aqz-KE-bpKQ")


vimeoVideo : String -> Maybe YouTube.Api.Target
vimeoVideo id =
    Just (YouTube.Api.VideoTarget (YouTube.Types.VimeoVideo id))


vimeoChannel : String -> Maybe YouTube.Api.Target
vimeoChannel name =
    Just (YouTube.Api.ChannelTarget (YouTube.Types.VimeoChannel name))


vimeoPage : String
vimeoPage =
    """<script>window.playerConfig = {"video":{"title":"A film","duration":1,"owner":{"name":"Someone","url":"https://vimeo.com/someone"}},
"request":{"files":{"dash":{"default_cdn":"a","cdns":{"a":{"avc_url":"https://cdn.example/x/v2/playlist/av/playlist.json"}}}}}}</script>"""


vimeoStreams : String
vimeoStreams =
    """{"base_url":"../","video":[{"codecs":"avc1.640028","width":640,"height":360,"framerate":30,"bitrate":1,"base_url":"","init_segment":"AAAA",
"index_segment":"small?range=800-902","segments":[{"url":"small?range=903-2000"}]}],
"audio":[{"codecs":"mp4a.40.2","bitrate":1,"base_url":"","init_segment":"AAAA","index_segment":"sound?range=700-844","segments":[]}]}"""


{-| The page of the video, then the list of its streams.
-}
vimeoServer : Server
vimeoServer url _ =
    if url == "player" then
        Just ( 200, Bytes.Encode.encode (Bytes.Encode.string vimeoPage) )

    else if String.endsWith "playlist.json" url then
        Just ( 200, Bytes.Encode.encode (Bytes.Encode.string vimeoStreams) )

    else
        Nothing


vimeoFeed : String
vimeoFeed =
    """<rss><channel><title>Vimeo / Vimeo Staff Picks</title>
<item><title>Round &amp; Round</title><pubDate>Thu, 17 Dec 2026 09:13:29 -0500</pubDate><media:content medium="video" duration="209"><media:player url="https://player.vimeo.com/video/1231490967?h=057e5e1679"/><media:credit role="author" scheme="urn:ebu">Christopher</media:credit><media:thumbnail height="540" width="960" url="https://i.vimeocdn.com/video/1-d_960?region=us"/></media:content></item>
</channel></rss>"""


bilibiliSearch : String
bilibiliSearch =
    """{"code":0,"message":"OK","data":{"numPages":3,"result":[{"result_type":"tips","data":[]},{"result_type":"video","data":[
{"bvid":"BV1","title":"A <em class=\\"keyword\\">Cat</em>","author":"Someone","pic":"//i2.hdslb.com/a.jpg","duration":"26:6","play":4043,"pubdate":1797971265}]}]}}"""



-- A PLAYER WITH A SERVER


{-| What the server answers for an address, from this byte on: a status and a body, or nothing yet.
-}
type alias Server =
    String -> Int -> Maybe ( Int, Bytes )


type alias Run =
    { player : YouTube.Player.Player
    , time : Int
    , counter : Int
    , -- The requests without an answer, by their numbers.
      inFlight : List ( Int, YouTube.Api.Request )
    , asked : List String
    , -- Where the video was at each frame.
      positions : List Int
    }


playing : Run
playing =
    { player = YouTube.Player.start { id = YouTube.Types.YouTubeVideo "aqz-KE-bpKQ", quality = 720, position = 0 }
    , time = 1000000
    , counter = 1
    , inFlight = []
    , asked = []
    , positions = []
    }


{-| This many frames, 50 ms apart. The answers come a frame after the requests.
-}
run : Int -> Server -> Run -> Run
run frames server before =
    if frames <= 0 then
        before

    else
        run (frames - 1) server (frame server before)


frame : Server -> Run -> Run
frame server before =
    let
        time : Int
        time =
            before.time + 50

        now : Time.Posix
        now =
            Time.millisToPosix time

        ( answered, stillInFlight ) =
            List.foldl
                (\( number, request ) ( player2, left ) ->
                    let
                        ( url, from, to ) =
                            asRange request
                    in
                    case server url from of
                        Just ( status, bytes ) ->
                            ( YouTube.Player.gotAnswer (Just now)
                                number
                                (Ok { status = status, body = LargeData.set (part from to bytes) })
                                player2
                            , left
                            )

                        Nothing ->
                            ( player2, ( number, request ) :: left )
                )
                ( before.player, [] )
                before.inFlight

        ( player, requests ) =
            YouTube.Player.onFrame now answered |> YouTube.Player.fetch (Just now) before.counter
    in
    { player = player
    , time = time
    , counter = before.counter + List.length requests
    , inFlight = stillInFlight ++ requests
    , asked = before.asked ++ List.map (\( _, request ) -> asRange request |> (\( url, _, _ ) -> url)) requests
    , positions = before.positions ++ [ YouTube.Player.position (Just now) player ]
    }


{-| The address and the bytes asked for; "player" for the request for the video's streams.
-}
asRange : YouTube.Api.Request -> ( String, Int, Int )
asRange request =
    case List.filter (\( name, _ ) -> name == "Range") request.headers of
        ( _, range ) :: _ ->
            case String.dropLeft 6 range |> String.split "-" |> List.filterMap String.toInt of
                [ from, to ] ->
                    ( request.url, from, to )

                _ ->
                    ( "bad range " ++ range, 0, 0 )

        [] ->
            -- Vimeo's list of streams, and the parts of them.
            ( if String.endsWith "playlist.json" request.url || String.contains "range=" request.url then
                request.url

              else
                "player"
            , 0
            , 0
            )


works : Server
works url _ =
    Dict.get url
        (Dict.fromList
            [ ( "player", ( 200, playerAnswer ) )
            , ( "small", ( 206, ClipMp4.videoInPieces ) )
            , ( "sound", ( 206, ClipMp4.soundInPieces ) )
            ]
        )


noBytes : Bytes
noBytes =
    Effect.noBody


{-| From one byte to another, both included; all of them for 0 to 0.
-}
part : Int -> Int -> Bytes -> Bytes
part from to bytes =
    if to == 0 then
        bytes

    else
        Bytes.Decode.decode
            (Bytes.Decode.map2 (\_ found -> found) (Bytes.Decode.bytes from) (Bytes.Decode.bytes (to - from + 1)))
            bytes
            |> Maybe.withDefault noBytes



-- ANSWERS, AS YOUTUBE'S BUT FOR WHAT ISN'T READ


playerAnswer : Bytes
playerAnswer =
    """{"playabilityStatus":{"status":"OK"},
"videoDetails":{"title":"Big Buck Bunny","author":"Blender","channelId":"UC1","shortDescription":"A film","viewCount":"23","lengthSeconds":"1"},
"streamingData":{"adaptiveFormats":[
{"mimeType":"video/mp4; codecs=\\"avc1.4D401E\\"","width":640,"height":360,"fps":30,"url":"small","indexRange":{"start":"800","end":"902"}},
{"mimeType":"video/mp4; codecs=\\"avc1.640028\\"","width":1080,"height":1920,"fps":60,"url":"big","indexRange":{"start":"800","end":"902"}},
{"mimeType":"video/webm; codecs=\\"vp9\\"","width":1280,"height":720,"fps":30,"url":"vp9","indexRange":{"start":"800","end":"902"}},
{"mimeType":"audio/mp4; codecs=\\"mp4a.40.5\\"","url":"low","indexRange":{"start":"700","end":"844"}},
{"mimeType":"audio/mp4; codecs=\\"mp4a.40.2\\"","url":"sound","indexRange":{"start":"700","end":"844"}}]}}"""
        |> Bytes.Encode.string
        |> Bytes.Encode.encode


subtitlesAnswer : String
subtitlesAnswer =
    """{"content":{"engagementPanelSectionListRenderer":{"content":{"sectionListRenderer":{"contents":[
{"itemSectionRenderer":{"contents":[
{"macroMarkersPanelItemViewModel":{"item":{"timelineChapterViewModel":{"title":"Chapter 1"}},"onTap":{"innertubeCommand":{"watchEndpoint":{"startTimeSeconds":0}}}}},
{"macroMarkersPanelItemViewModel":{"item":{"timelineItemViewModel":{"contentItems":[{"transcriptSegmentViewModel":{"simpleText":"[music]"}}]}},"onTap":{"innertubeCommand":{"watchEndpoint":{"startTimeSeconds":195.192}}}}}]}},
{"itemSectionRenderer":{"contents":[
{"macroMarkersPanelItemViewModel":{"item":{"timelineItemViewModel":{"contentItems":[{"transcriptSegmentViewModel":{"simpleText":"Hello there."}}]}},"onTap":{"innertubeCommand":{"watchEndpoint":{"startTimeSeconds":239}}}}},
{"macroMarkersPanelItemViewModel":{"item":{"timelineItemViewModel":{"contentItems":[{"transcriptSegmentViewModel":{"simpleText":"Goodbye."}}]}},"onTap":{"innertubeCommand":{"watchEndpoint":{"startTimeSeconds":240.5}}}}}]}}
]}}}}}"""


searchAnswer : String
searchAnswer =
    """{"contents":{"twoColumnSearchResultsRenderer":{"primaryContents":{"sectionListRenderer":{"contents":[
{"itemSectionRenderer":{"contents":[
{"adSlotRenderer":{"contents":[{"videoRenderer":{"videoId":"ad","title":{"simpleText":"An ad"}}}]}},
{"videoRenderer":{"videoId":"aqz-KE-bpKQ","title":{"runs":[{"text":"Big Buck "},{"text":"Bunny"}]},
"ownerText":{"runs":[{"text":"Blender","navigationEndpoint":{"browseEndpoint":{"browseId":"UCSMOQeBJ2RAnuFungnQOxLg"}}}]},
"lengthText":{"simpleText":"10:35"},"viewCountText":{"simpleText":"23 views"},"publishedTimeText":{"simpleText":"12 years ago"}}},
{"videoRenderer":{"videoId":"no title"}},
{"channelRenderer":{"channelId":"UC1","title":{"simpleText":"Bunnies"},"videoCountText":{"simpleText":"5 subscribers"},
"thumbnail":{"thumbnails":[{"url":"//yt3.ggpht.com/bunnies=s88-c-k-c0x00ffffff-no-rj-mo","width":88,"height":88}]}}}]}},
{"continuationItemRenderer":{"continuationEndpoint":{"continuationCommand":{"token":"next page"}}}}]}}}}}"""


shortsAnswer : String
shortsAnswer =
    """{"contents":[{"gridShelfViewModel":{"contents":[{"shortsLockupViewModel":{
"onTap":{"innertubeCommand":{"reelWatchEndpoint":{"videoId":"aqz-KE-bpKQ","params":"CBS6ARhVQ1NNT1FlQkoyUkFudUZ1bmduUU94TGc%3D"}}},
"overlayMetadata":{"primaryText":{"content":"A short bunny"},"secondRow":{"metadataParts":[{"text":{"content":"45M views · 3y ago"}}]}}}}]}}]}"""


channelAnswer : String
channelAnswer =
    """{"metadata":{"channelMetadataRenderer":{"title":"Blender","description":"Films","externalId":"UC1",
"avatar":{"thumbnails":[{"url":"https://yt3.googleusercontent.com/blender=s900-c-k-c0x00ffffff-no-rj","width":900,"height":900}]}}},
"contents":{"twoColumnBrowseResultsRenderer":{"tabs":[{"tabRenderer":{"title":"Home"}},{"tabRenderer":{"content":{"richGridRenderer":{"contents":[
{"richItemRenderer":{"content":{"lockupViewModel":{"contentType":"LOCKUP_CONTENT_TYPE_PLAYLIST","contentId":"PL1"}}}},
{"richItemRenderer":{"content":{"lockupViewModel":{"contentType":"LOCKUP_CONTENT_TYPE_VIDEO","contentId":"aqz-KE-bpKQ",
"metadata":{"lockupMetadataViewModel":{"title":{"content":"Big Buck Bunny"},"metadata":{"contentMetadataViewModel":{"metadataRows":[
{"metadataParts":[{"text":{"content":"23K"},"accessibilityLabel":"23 thousand views"},{"text":{"content":"1 month ago"}}]}]}}}},
"contentImage":{"thumbnailViewModel":{"overlays":[{"thumbnailBottomOverlayViewModel":{"badges":[{"thumbnailBadgeViewModel":{"text":"10:35"}}]}}]}}}}}}
]}}}}]}}}"""


feedAnswer : String
feedAnswer =
    """<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns:yt="http://www.youtube.com/xml/schemas/2015"><title>Blender</title><author><name>Blender</name></author>
<entry><id>yt:video:aqz-KE-bpKQ</id><yt:videoId>aqz-KE-bpKQ</yt:videoId><yt:channelId>UC1</yt:channelId><title>Buck &amp; Bunny</title>
<published>2026-11-24T17:49:58+00:00</published><media:group><media:community><media:statistics views="1234"/></media:community></media:group></entry></feed>"""
