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
import SoundVolume
import Test exposing (Test)
import Time
import Ui
import UiId
import YouTube
import YouTube.Api
import YouTube.ChannelId
import YouTube.Player
import YouTube.Subtitles
import YouTube.Types
import YouTube.VideoId


suite : Test
suite =
    Test.describe "YouTube"
        [ Test.describe "addresses"
            (List.map
                (\( address, expected ) -> Test.test address (\_ -> YouTube.Api.target address |> Expect.equal expected))
                [ ( "https://www.youtube.com/watch?v=aqz-KE-bpKQ", Just (YouTube.Api.VideoTarget (YouTube.VideoId.fromString "aqz-KE-bpKQ")) )
                , ( "https://m.youtube.com/watch?list=abc&v=aqz-KE-bpKQ&t=30#here", Just (YouTube.Api.VideoTarget (YouTube.VideoId.fromString "aqz-KE-bpKQ")) )
                , ( "youtu.be/aqz-KE-bpKQ?si=abc", Just (YouTube.Api.VideoTarget (YouTube.VideoId.fromString "aqz-KE-bpKQ")) )
                , ( "https://www.youtube.com/shorts/aqz-KE-bpKQ", Just (YouTube.Api.VideoTarget (YouTube.VideoId.fromString "aqz-KE-bpKQ")) )
                , ( "https://www.youtube.com/channel/UCSMOQeBJ2RAnuFungnQOxLg/videos", Just (YouTube.Api.ChannelTarget (YouTube.ChannelId.fromString "UCSMOQeBJ2RAnuFungnQOxLg")) )
                , ( "https://www.youtube.com/watch?v=short", Nothing )
                , ( "https://www.youtube.com/feed/trending", Nothing )
                , ( "https://example.com/watch?v=aqz-KE-bpKQ", Nothing )
                , ( "big buck bunny", Nothing )
                ]
            )
        , Test.test "search results are videos and channels, without what isn't known"
            (\_ ->
                Json.Decode.decodeString YouTube.Api.decodePage searchAnswer
                    |> Expect.equal
                        (Ok
                            { items =
                                [ YouTube.Api.VideoItem
                                    { id = YouTube.VideoId.fromString "aqz-KE-bpKQ"
                                    , title = "Big Buck Bunny"
                                    , channel = "Blender"
                                    , channelId = Just (YouTube.ChannelId.fromString "UCSMOQeBJ2RAnuFungnQOxLg")
                                    , length = "10:35"
                                    , views = "23 views"
                                    , age = YouTube.Api.Ago "12 years ago"
                                    }
                                , YouTube.Api.ChannelItem { id = YouTube.ChannelId.fromString "UC1", name = "Bunnies", about = "5 subscribers" }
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
                            ( { id = YouTube.ChannelId.fromString "UC1", name = "Blender", about = "Films" }
                            , { items =
                                    [ YouTube.Api.VideoItem
                                        { id = YouTube.VideoId.fromString "aqz-KE-bpKQ"
                                        , title = "Big Buck Bunny"
                                        , channel = "Blender"
                                        , channelId = Just (YouTube.ChannelId.fromString "UC1")
                                        , length = "10:35"
                                        , views = "23K views"
                                        , age = YouTube.Api.Ago "1 month ago"
                                        }
                                    ]
                              , more = Nothing
                              }
                            )
                        )
            )
        , Test.test "a feed has the times of its videos"
            (\_ ->
                YouTube.Api.parseFeed feedAnswer
                    |> Expect.equal
                        [ { id = YouTube.VideoId.fromString "aqz-KE-bpKQ"
                          , title = "Buck & Bunny"
                          , channel = "Blender"
                          , channelId = Just (YouTube.ChannelId.fromString "UC1")
                          , length = ""
                          , views = "1.2K views"
                          , age = YouTube.Api.At 1795542598
                          }
                        ]
            )
        , Test.test "a video that can't be played says why"
            (\_ ->
                Json.Decode.decodeString YouTube.Api.decodeInfo """{"playabilityStatus":{"status":"LOGIN_REQUIRED","reason":"Sign in to confirm your age"}}"""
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
                    |> (\{ positions, asked } -> ( List.maximum positions, List.length (List.filter ((==) "player") asked) ))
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
                (YouTube.Subtitles.request (YouTube.VideoId.fromString "aqz-KE-bpKQ")).body
                    |> Maybe.andThen (\body -> Bytes.Decode.decode (Bytes.Decode.string (Bytes.width body)) body)
                    |> Maybe.andThen (\body -> Json.Decode.decodeString (Json.Decode.field "params" Json.Decode.string) body |> Result.toMaybe)
                    |> Expect.equal (Just "qgkPCgthcXotS0UtYnBLURgB")
            )
        , Test.test "subtitles last until the next one, or as long as it takes to say them, and chapters' names aren't any"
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
            (\_ -> Json.Decode.decodeString YouTube.Subtitles.decode """{"trackingParams":"a"}""" |> Expect.equal (Ok []))
        , Test.test "a long paragraph is shown in parts, one after another"
            (\_ ->
                let
                    text : String
                    text =
                        List.repeat 40 "word" |> String.join " "

                    subtitles : List YouTube.Subtitles.Subtitle
                    subtitles =
                        Json.Decode.decodeString YouTube.Subtitles.decode (String.replace "Hello there." text subtitlesAnswer)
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
                                        | player = Just (YouTube.Player.start { id = YouTube.VideoId.fromString "aqz-KE-bpKQ", quality = 720, position = 0 })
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
    { player = YouTube.Player.start { id = YouTube.VideoId.fromString "aqz-KE-bpKQ", quality = 720, position = 0 }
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
            ( "player", 0, 0 )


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
        Bytes.Decode.decode (Bytes.Decode.map2 (\_ found -> found) (Bytes.Decode.bytes from) (Bytes.Decode.bytes (to - from + 1))) bytes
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
{"channelRenderer":{"channelId":"UC1","title":{"simpleText":"Bunnies"},"videoCountText":{"simpleText":"5 subscribers"}}}]}},
{"continuationItemRenderer":{"continuationEndpoint":{"continuationCommand":{"token":"next page"}}}}]}}}}}"""


channelAnswer : String
channelAnswer =
    """{"metadata":{"channelMetadataRenderer":{"title":"Blender","description":"Films","externalId":"UC1"}},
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
