module MusicTest exposing (tests)

import AudioFile
import Coord
import Duration
import Expect
import Json.Decode
import LargeData
import Music
import Music.Archive
import Music.Types
import Test exposing (Test)
import TestEvent
import Time
import ToneMp3


at : Int -> Maybe Time.Posix
at ms =
    Just (Time.millisToPosix (1000000 + ms))


click : Int -> Music.Types.UiId -> Music.Model -> Music.Model
click ms id model =
    let
        event =
            TestEvent.sized (Coord.xy 460 520)
    in
    Music.onClick { event | time = at ms } id model |> Tuple.first


{-| The library with this many songs added by their addresses, each the test tone.
-}
library : Int -> Music.Model
library count =
    List.foldl
        (\number model ->
            let
                typed =
                    Music.onTextInput TestEvent.event Music.Types.AddressInput ("example.com/song" ++ String.fromInt number ++ ".mp3") model
                        |> Tuple.first
            in
            case Music.onClick TestEvent.event Music.Types.AddButton typed of
                ( downloading, Music.HttpGet request _ ) ->
                    Music.gotHttpRequest (at 0) request (Ok { status = 200, body = LargeData.set ToneMp3.bytes }) downloading

                ( downloading, Music.HttpGetAll _ ) ->
                    downloading

                ( downloading, Music.NoOutMsg ) ->
                    downloading
        )
        Music.init
        (List.range 1 count)


toneMs : Int
toneMs =
    AudioFile.fromBytes (LargeData.set ToneMp3.bytes)
        |> Result.map (\file -> floor (Duration.inMilliseconds (AudioFile.duration file)))
        |> Result.withDefault 0


playingId : Music.Model -> Maybe Int
playingId model =
    Maybe.map .from model.playback


tests : Test
tests =
    Test.describe "Music"
        [ Test.test "the seek bar moves the song, and at its end doesn't go on to the next one"
            (\() ->
                let
                    slide level model =
                        Music.onSlide { slideEvent | time = at 100 } Music.Types.SeekBar level model |> Tuple.first

                    slideEvent =
                        TestEvent.event

                    playing =
                        library 2 |> click 0 (Music.Types.SongButton 1)
                in
                [ playing, slide 1 playing, slide 1 playing |> slide 1 ]
                    |> List.map playingId
                    |> Expect.equal [ playingId playing, playingId playing, playingId playing ]
            )
        , Test.test "songs added by address are named after their files"
            (\() ->
                List.map .title (library 2).songs |> Expect.equal [ "song1", "song2" ]
            )
        , Test.test "removing an earlier song while a later one plays by itself leaves that one playing"
            (\() ->
                library 3
                    |> click 0 (Music.Types.SongButton 1)
                    -- Now well into the second song.
                    |> click (toneMs + 100) (Music.Types.RemoveButton 1)
                    |> click (toneMs + 100) (Music.Types.RemoveButton 1)
                    |> playingId
                    |> Expect.equal (Just 2)
            )
        , Test.test "next goes to the song after the one heard"
            (\() ->
                library 3
                    |> click 0 (Music.Types.SongButton 1)
                    |> click (toneMs + 100) Music.Types.NextButton
                    |> playingId
                    |> Expect.equal (Just 3)
            )
        , Test.test "licence addresses are named"
            (\() ->
                List.map Music.Archive.licenceName
                    [ "http://creativecommons.org/licenses/by-nc-sa/4.0/"
                    , "http://creativecommons.org/publicdomain/zero/1.0/"
                    ]
                    |> Expect.equal [ "CC BY-NC-SA 4.0", "CC0" ]
            )
        , Test.test "one MP3 for each song, the biggest that fits"
            (\() ->
                Json.Decode.decodeString
                    (Music.Archive.decodeTracks { identifier = "a b", title = "Album", artist = "Artist", licence = "CC0" })
                    """{"files":[{"name":"01 one.mp3","size":"20000000","title":"One"},{"name":"01 one_64kb.mp3","size":"1000","title":"One"},{"name":"01 one_vbr.mp3","size":"2000","title":"One"},{"name":"cover.jpg","size":"5"}]}"""
                    |> Result.map (List.map (\track -> ( track.artist, track.url )))
                    |> Expect.equal (Ok [ ( "Artist", "https://archive.org/download/a%20b/01%20one_vbr.mp3" ) ])
            )
        ]
