module GameBoyTest exposing (suite)

import Array
import Bytes exposing (Bytes)
import Bytes.Encode
import Dict exposing (Dict)
import Duration
import Elmboy
import Expect
import GameBoy
import GameBoy.Types
import Json.Decode
import Keyboard
import LargeData
import SoundVolume
import Test exposing (Test)
import TestEvent
import Time


{-| A game with a header the Game Boy accepts. It copies the joypad's direction keys to work RAM
at 0xC000, over and over.
-}
rom : Bytes
rom =
    romWith []


romWith : List ( Int, Int ) -> Bytes
romWith changes =
    let
        program : Dict Int Int
        program =
            Dict.fromList
                (List.indexedMap
                    (\i byte -> ( 0x0150 + i, byte ))
                    -- ld a,0x20; ldh (0),a; ldh a,(0); ld (0xC000),a; jr -11
                    [ 0x3E, 0x20, 0xE0, 0x00, 0xF0, 0x00, 0xEA, 0x00, 0xC0, 0x18, 0xF5 ]
                    -- jp 0x150
                    ++ [ ( 0x0100, 0xC3 ), ( 0x0101, 0x50 ), ( 0x0102, 0x01 ) ]
                    ++ changes
                )

        at : Int -> Int
        at i =
            Dict.get i program |> Maybe.withDefault 0

        checksum : Int
        checksum =
            List.foldl (\i sum -> modBy 256 (sum - at i - 1)) 0 (List.range 0x0134 0x014C)
    in
    List.range 0 32767
        |> List.map
            (\i ->
                Bytes.Encode.unsignedInt8
                    (if i == 0x014D then
                        checksum

                     else
                        at i
                    )
            )
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode


click : GameBoy.Types.UiId -> GameBoy.Model -> GameBoy.Model
click id model =
    GameBoy.onClick TestEvent.event id model |> Tuple.first


{-| The model after typing an address, and what the website answers.
-}
downloaded : Bytes -> GameBoy.Model
downloaded body =
    GameBoy.init
        |> GameBoy.onTextInput TestEvent.event GameBoy.Types.AddressInput "example.com/my-game.gb"
        |> Tuple.first
        |> click GameBoy.Types.DownloadAddressButton
        |> GameBoy.gotHttpRequest (GameBoy.RomRequest 0) (Ok { status = 200, body = LargeData.set body })
        |> Tuple.first


key : Keyboard.Key -> GameBoy.Model -> GameBoy.Model
key pressed model =
    GameBoy.onKey TestEvent.event { key = pressed, repeat = False } model |> Tuple.first


{-| `count` frames, 60 a second.
-}
frames : Int -> GameBoy.Model -> GameBoy.Model
frames count model =
    List.foldl
        (\i -> GameBoy.onFrame (Duration.milliseconds 16) (Time.millisToPosix (1000000 + 16 * i)))
        model
        (List.range 1 count)


{-| The directions the test's game sees as pressed (a bit is 0 for a pressed one).
-}
directions : GameBoy.Model -> Maybe Int
directions model =
    Maybe.map (\playing -> modBy 16 (Elmboy.mmuReadWord8 playing.machine 0xC000)) model.playing


refuses : String -> Bytes -> String -> Test
refuses name body message =
    Test.test name
        (\() ->
            downloaded body
                |> (\model -> ( model.notice, List.length model.games ))
                |> Expect.equal ( GameBoy.Problem ("Couldn't download my-game: " ++ message), 0 )
        )


suite : Test
suite =
    Test.describe "Game Boy"
        [ Test.test "a game downloaded from an address is in the list"
            (\() ->
                downloaded rom
                    |> (\model -> ( List.map (\game -> ( game.title, game.address )) model.games, model.notice, model.address ))
                    |> Expect.equal ( [ ( "my-game", "https://example.com/my-game.gb" ) ], GameBoy.Downloaded "my-game", "" )
            )
        , refuses "a web page isn't a game" (Bytes.Encode.encode (Bytes.Encode.string "<html></html>")) "it isn't a Game Boy game."
        , refuses "a zip file" (Bytes.Encode.encode (Bytes.Encode.string "PK zipped")) "it is a zip file. The address has to be of the game itself (a .gb file)."
        , refuses "a game for the Color only" (romWith [ ( 0x0143, 0xC0 ) ]) "it only works on a Game Boy Color."
        , refuses "a cartridge elmboy doesn't know" (romWith [ ( 0x0147, 0xFC ) ]) "The emulator can't play this kind of cartridge."
        , Test.test "an error page isn't a game"
            (\() ->
                GameBoy.init
                    |> GameBoy.onTextInput TestEvent.event GameBoy.Types.AddressInput "example.com/my-game.gb"
                    |> Tuple.first
                    |> click GameBoy.Types.DownloadAddressButton
                    |> GameBoy.gotHttpRequest (GameBoy.RomRequest 0) (Ok { status = 404, body = LargeData.set rom })
                    |> Tuple.first
                    |> .notice
                    |> Expect.equal (GameBoy.Problem "Couldn't download my-game: the website answered with error 404")
            )
        , Test.test "the game sees keys pressed and let go of"
            (\() ->
                let
                    pressed =
                        downloaded rom |> click (GameBoy.Types.PlayButton 0) |> key Keyboard.ArrowLeft |> frames 3
                in
                ( directions pressed, directions (GameBoy.onKeyUp Keyboard.ArrowLeft pressed |> frames 3) )
                    |> Expect.equal ( Just 0x0D, Just 0x0F )
            )
        , Test.test "it draws, and makes sound in pieces that follow each other"
            (\() ->
                case downloaded rom |> click (GameBoy.Types.PlayButton 0) |> frames 30 |> .playing of
                    Just playing ->
                        let
                            starts =
                                List.map (\sound -> Time.posixToMillis sound.startAt) playing.sounds
                        in
                        Expect.all
                            [ \() -> Maybe.map (\image -> Array.length image.chunks) playing.screen |> Expect.equal (Just 25)
                            , \() -> List.length starts |> Expect.atLeast 5
                            , \() -> List.map2 (-) starts (List.drop 1 starts) |> List.filter ((/=) 20) |> Expect.equal []
                            ]
                            ()

                    Nothing ->
                        Expect.fail "not playing"
            )
        , Test.test "the ROM isn't saved with the Game Boy"
            (\() ->
                downloaded rom
                    |> click (GameBoy.Types.PlayButton 0)
                    |> frames 2
                    |> .playing
                    |> Maybe.map (\playing -> Array.length playing.machine.cartridge.bytes)
                    |> Expect.equal (Just 0)
            )
        , Test.test "a game goes on where it was left"
            (\() ->
                let
                    left =
                        downloaded rom |> click (GameBoy.Types.PlayButton 0) |> frames 5 |> click GameBoy.Types.GamesButton
                in
                Expect.all
                    [ \() -> GameBoy.isRunning left |> Expect.equal False
                    , \() ->
                        click (GameBoy.Types.PlayButton 0) left
                            |> .playing
                            |> Maybe.map .machine
                            |> Expect.equal (List.head left.games |> Maybe.andThen .machine)
                    ]
                    ()
            )
        , Test.test "the volume slider follows the mouse, also from past its end"
            (\() ->
                let
                    volume model =
                        ( SoundVolume.percentText model.volume, model.volumeDrag /= Nothing )

                    now =
                        Just (Time.millisToPosix 1000000)

                    atRightEnd =
                        GameBoy.startVolumeDrag now 155 GameBoy.init

                    pastIt =
                        GameBoy.slideVolumeBy now 75 atRightEnd
                in
                [ atRightEnd
                , pastIt
                , GameBoy.slideVolumeBy now -75 pastIt
                , GameBoy.slideVolumeBy now -150 pastIt
                , GameBoy.slideVolumeBy now -150 pastIt |> GameBoy.endVolumeDrag |> GameBoy.slideVolumeBy now 75
                ]
                    |> List.map volume
                    |> Expect.equal [ ( "100%", True ), ( "100%", True ), ( "100%", True ), ( "50%", True ), ( "50%", False ) ]
            )
        , Test.test "closing the window pauses"
            (\() ->
                downloaded rom
                    |> click (GameBoy.Types.PlayButton 0)
                    |> GameBoy.onAppClose TestEvent.event
                    |> Tuple.first
                    |> GameBoy.isRunning
                    |> Expect.equal False
            )
        , Test.test "only games with a license and a file to play are offered"
            (\() ->
                Json.Decode.decodeString GameBoy.decodeCatalogue catalogue
                    |> Expect.equal
                        (Ok
                            { pages = 3
                            , games =
                                [ { title = "Pocket Dragster"
                                  , author = "Jaensche"
                                  , license = "GPL-3.0-only"
                                  , address = "https://hh3.gbdev.io/static/database-gb/entries/pocket-dragster/PocketDragster.gb"
                                  }
                                , { title = "Max Pirate"
                                  , author = "Lemmy Hawkins"
                                  , license = "MIT"
                                  , address = "https://hh3.gbdev.io/static/database-gb/entries/maxpirate/max%20pirate.gb"
                                  }
                                ]
                            }
                        )
            )
        , Test.test "request ids"
            (\() ->
                [ GameBoy.CatalogueRequest 2, GameBoy.RomRequest 7 ]
                    |> List.map (\id -> GameBoy.stringToRequestId (String.split "_" (GameBoy.requestIdToString id)))
                    |> Expect.equal [ Just (GameBoy.CatalogueRequest 2), Just (GameBoy.RomRequest 7) ]
            )
        , Test.test "addresses"
            (\() ->
                List.map GameBoy.fullAddress [ " example.com/a.gb ", "http://a.b/c", "tetris", "a b.c" ]
                    |> Expect.equal [ Just "https://example.com/a.gb", Just "http://a.b/c", Nothing, Nothing ]
            )
        ]


catalogue : String
catalogue =
    """{"results":5,"page_total":3,"entries":[
{"slug":"pocket-dragster","title":"Pocket Dragster","developer":{"name":"Jaensche"},"typetag":"game","gameLicense":"GPL-3.0-only","files":[{"filename":"notes.txt","playable":false},{"filename":"PocketDragster.gb","playable":true,"default":true}],"basepath":"database-gb"},
{"slug":"maxpirate","title":"Max Pirate","developer":"Lemmy Hawkins","typetag":"game","license":"MIT","files":[{"filename":"max pirate.gb","playable":true}],"basepath":"database-gb"},
{"slug":"no-license","title":"No license","developer":"A","typetag":"game","files":[{"filename":"a.gb","playable":true}],"basepath":"database-gb"},
{"slug":"blank-license","title":"Blank license","developer":"A","typetag":"game","license":"","files":[{"filename":"a.gb","playable":true}],"basepath":"database-gb"},
{"slug":"no-files","title":"No files","typetag":"game","license":"MIT","files":null,"basepath":"database-gb"}]}"""
