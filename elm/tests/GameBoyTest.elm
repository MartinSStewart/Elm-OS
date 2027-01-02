module GameBoyTest exposing (suite)

import Array exposing (Array)
import Bitwise
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict exposing (Dict)
import Duration
import Elmboy
import Expect
import GameBoy
import GameBoy.Catalogue
import GameBoy.Types
import Json.Decode
import Keyboard
import LargeData
import SeqDict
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


slide : GameBoy.Types.Slider -> Float -> GameBoy.Model -> GameBoy.Model
slide slider level model =
    GameBoy.onSlide TestEvent.event (GameBoy.Types.Slider slider) level model |> Tuple.first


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


{-| A game that puts the window layer (what games draw a status bar with) at `windowX` - 7, its
first tile black and everything else white, with the background scrolled 5 pixels.
-}
windowRom : Int -> Bytes
windowRom windowX =
    romWith
        (List.indexedMap
            (\i byte -> ( 0x0150 + i, byte ))
            (List.concat
                [ -- ld a,n; ldh (register),a for SCX, WX, WY, BGP and LCDC
                  List.concatMap
                    (\( register, value ) -> [ 0x3E, value, 0xE0, register ])
                    [ ( 0x43, 5 ), ( 0x4B, windowX ), ( 0x4A, 0 ), ( 0x47, 0xE4 ), ( 0x40, 0xF1 ) ]
                , -- ld a,0xFF; ld hl,0x8010; ld b,16
                  [ 0x3E, 0xFF, 0x21, 0x10, 0x80, 0x06, 0x10 ]
                , -- ldi (hl),a; dec b; jr nz,-4
                  [ 0x22, 0x05, 0x20, 0xFC ]
                , -- ld a,1; ld (0x9C00),a; jr -2
                  [ 0x3E, 0x01, 0xEA, 0x00, 0x9C, 0x18, 0xFE ]
                ]
            )
        )


{-| A game that shows one sprite 16 pixels high, its top left in the screen's, with this tile
number. Tiles 2, 3 and 4 have their leftmost 2, 4 and 6 pixels black.
-}
tallSpriteRom : Int -> Bytes
tallSpriteRom tileNumber =
    let
        -- ld a,value; ld (address),a
        write : ( Int, Int ) -> List Int
        write ( address, value ) =
            [ 0x3E, value, 0xEA, modBy 256 address, address // 256 ]

        tile : Int -> Int -> List ( Int, Int )
        tile number pixels =
            List.map (\offset -> ( 0x8000 + number * 16 + offset, pixels )) (List.range 0 15)
    in
    romWith
        (List.indexedMap
            (\i byte -> ( 0x0150 + i, byte ))
            (List.concatMap write
                (List.concat
                    [ tile 2 0xC0
                    , tile 3 0xF0
                    , tile 4 0xFC

                    -- The sprite, copied from work RAM into OAM, as games do.
                    , [ ( 0xC100, 16 ), ( 0xC101, 8 ), ( 0xC102, tileNumber ), ( 0xC103, 0 ), ( 0xFF46, 0xC1 ) ]

                    -- BGP, OBP0, then LCDC: sprites on, 16 high
                    , [ ( 0xFF47, 0xE4 ), ( 0xFF48, 0xE4 ), ( 0xFF40, 0x97 ) ]
                    ]
                )
                -- jr -2
                ++ [ 0x18, 0xFE ]
            )
        )


{-| The screen after a few frames of a game, 16 pixels to an Int.
-}
screenOfGame : Bytes -> List Int
screenOfGame game =
    case Elmboy.cartridgeFromBytes (toArray game) of
        Just cartridge ->
            -- elmboy draws every other frame.
            List.foldl
                (\_ ( machine, before ) ->
                    let
                        ( next, _, screen ) =
                            Elmboy.emulateCycles 70224 machine |> Elmboy.drainBuffers
                    in
                    ( next
                    , if screen == Nothing then
                        before

                      else
                        screen
                    )
                )
                ( Elmboy.gameBoyInit cartridge False, Nothing )
                (List.range 1 6)
                |> Tuple.second
                |> Maybe.map Elmboy.serializePixelBatches
                |> Maybe.withDefault []

        Nothing ->
            []


{-| Where a line of the screen is black.
-}
blackIn : List Int -> Int -> List Int
blackIn batches y =
    List.drop (y * 10) batches
        |> List.take 10
        |> List.indexedMap
            (\i batch ->
                List.range 0 15
                    |> List.filter (\x -> Bitwise.and 3 (Bitwise.shiftRightZfBy (30 - 2 * x) batch) == 3)
                    |> List.map (\x -> 16 * i + x)
            )
        |> List.concat


toArray : Bytes -> Array Int
toArray bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop
            ( Bytes.width bytes, [] )
            (\( left, before ) ->
                if left == 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done before)

                else
                    Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: before )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []
        |> List.reverse
        |> Array.fromList


{-| Runs a game that writes these values to these registers (0xFF00 and up) and then does nothing,
for this many frames. Gives the machine and the sound on the left, oldest first.
-}
afterWrites : Int -> List ( Int, Int ) -> Maybe ( Elmboy.GameBoy, List Float )
afterWrites frameCount writes =
    -- ld a,value; ldh (register),a for each, then jr -2
    List.concatMap (\( register, value ) -> [ 0x3E, value, 0xE0, register ]) writes
        ++ [ 0x18, 0xFE ]
        |> List.indexedMap (\i byte -> ( 0x0150 + i, byte ))
        |> romWith
        |> toArray
        |> Elmboy.cartridgeFromBytes
        |> Maybe.map
            (\cartridge ->
                let
                    ( machine, samples, _ ) =
                        Elmboy.gameBoyInit cartridge True
                            |> Elmboy.emulateCycles (70224 * frameCount)
                            |> Elmboy.drainBuffers
                in
                ( machine, List.reverse samples |> List.map Tuple.first )
            )


soundAfterWrites : Int -> List ( Int, Int ) -> List Float
soundAfterWrites frameCount writes =
    -- The sound on, as loud as it can be, with every channel on both sides.
    ( 0x26, 0x80 )
        :: ( 0x24, 0x77 )
        :: ( 0x25, 0xFF )
        :: writes
        |> afterWrites frameCount
        |> Maybe.map Tuple.second
        |> Maybe.withDefault []


{-| How loud a channel is at the end, from 0 to 15.
-}
loudness : List Float -> Int
loudness samples =
    List.drop (List.length samples - 700) samples
        |> List.map abs
        |> List.maximum
        |> Maybe.withDefault 0
        |> (*) (4 * 15)
        |> round


drawsWindow : String -> Int -> List Int -> Test
drawsWindow name windowX expected =
    Test.test name
        (\() ->
            let
                batches : List Int
                batches =
                    screenOfGame (windowRom windowX)
            in
            Expect.equal
                ( 1440, [ expected, expected, [], [] ] )
                ( List.length batches, List.map (blackIn batches) [ 0, 7, 8, 143 ] )
        )


suite : Test
suite =
    Test.describe "Game Boy"
        [ Test.test "a game downloaded from an address is in the list"
            (\() ->
                downloaded rom
                    |> (\model ->
                            ( List.map (\game -> ( game.title, game.address )) model.games
                            , model.notice
                            , model.address
                            )
                       )
                    |> Expect.equal
                        ( [ ( "my-game", "https://example.com/my-game.gb" ) ]
                        , GameBoy.Downloaded "my-game"
                        , "example.com/my-game.gb"
                        )
            )
        , refuses
            "a web page isn't a game"
            (Bytes.Encode.encode (Bytes.Encode.string "<html></html>"))
            "it isn't a Game Boy game."
        , Test.test "Browse Archive opens the built-in collection without typing"
            (\() ->
                GameBoy.init
                    |> click GameBoy.Types.DownloadAddressButton
                    |> .download
                    |> Maybe.map .address
                    |> Expect.equal
                        (Just "https://archive.org/download/game-boy-and-game-boy-color-complete-collection")
            )
        , Test.test "an Archive item lists public .gb files and downloads the selected game"
            (\() ->
                let
                    metadata =
                        """{"files":[{"name":"A.gbc"},{"name":"Hidden.gb","private":"true"},{"name":"Demo #1.gb"},{"name":"../Bad.gb"}]}"""

                    archiveList =
                        GameBoy.init
                            |> GameBoy.onTextInput
                                TestEvent.event
                                GameBoy.Types.AddressInput
                                "https://archive.org/download/demo/"
                            |> Tuple.first
                            |> click GameBoy.Types.DownloadAddressButton
                            |> GameBoy.gotHttpRequest
                                (GameBoy.RomRequest 0)
                                (Ok
                                    { status = 200
                                    , body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string metadata))
                                    }
                                )
                            |> Tuple.first
                in
                archiveList
                    |> click (GameBoy.Types.DownloadButton 0)
                    |> GameBoy.gotHttpRequest (GameBoy.RomRequest 1) (Ok { status = 200, body = LargeData.set rom })
                    |> Tuple.first
                    |> .games
                    |> List.map .address
                    |> Expect.equal [ "https://archive.org/download/demo/Demo%20%231.gb" ]
            )
        , refuses
            "a zip file"
            (Bytes.Encode.encode (Bytes.Encode.string "PK zipped"))
            "it is a zip file. The address has to be of the game itself (a .gb file)."
        , refuses "a game for the Color only" (romWith [ ( 0x0143, 0xC0 ) ]) "it only works on a Game Boy Color."
        , refuses
            "a cartridge elmboy doesn't know"
            (romWith [ ( 0x0147, 0xFC ) ])
            "The emulator can't play this kind of cartridge."
        , Test.test "a cartridge that can rumble works"
            (\() ->
                downloaded (romWith [ ( 0x0147, 0x1E ) ])
                    |> .notice
                    |> Expect.equal (GameBoy.Downloaded "my-game")
            )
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
                            [ \() ->
                                Maybe.map (\{ image } -> Array.length image.chunks) playing.screen
                                    |> Expect.equal (Just 25)
                            , \() -> List.length starts |> Expect.atLeast 5
                            , \() ->
                                List.map2 (-) starts (List.drop 1 starts) |> List.filter ((/=) 20) |> Expect.equal []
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
                        downloaded rom
                            |> click (GameBoy.Types.PlayButton 0)
                            |> frames 5
                            |> click GameBoy.Types.GamesButton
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
        , Test.test "brightness and contrast change the picture, also of a paused game, and the middle puts it back"
            (\() ->
                let
                    paused =
                        downloaded rom
                            |> click (GameBoy.Types.PlayButton 0)
                            |> frames 30
                            |> click GameBoy.Types.PauseButton

                    screenOf model =
                        Maybe.andThen .screen model.playing

                    brighter =
                        slide GameBoy.Types.Brightness 0.2 paused

                    lessContrast =
                        slide GameBoy.Types.Contrast 0.2 paused
                in
                Expect.all
                    [ \() -> screenOf paused |> Expect.notEqual Nothing
                    , \() -> screenOf brighter |> Expect.notEqual (screenOf paused)
                    , \() -> screenOf lessContrast |> Expect.notEqual (screenOf paused)
                    , \() -> slide GameBoy.Types.Brightness 0.52 brighter |> screenOf |> Expect.equal (screenOf paused)
                    , \() ->
                        slide GameBoy.Types.Contrast 0.52 lessContrast |> screenOf |> Expect.equal (screenOf paused)
                    ]
                    ()
            )
        , drawsWindow "the window layer starts with its own first column" 107 (List.range 100 107)
        , drawsWindow "a window left of the screen's edge is cut off there" 3 (List.range 0 3)
        , drawsWindow "a window right of the screen is out of sight" 200 []
        , Test.test "a tall sprite ignores the lowest bit of its tile number"
            (\() ->
                let
                    linesOf : Int -> List (List Int)
                    linesOf tileNumber =
                        List.map (blackIn (screenOfGame (tallSpriteRom tileNumber))) [ 0, 7, 8, 15, 16 ]

                    -- Tile 2's pixels on the top half, tile 3's on the bottom one.
                    tiles2And3 : List (List Int)
                    tiles2And3 =
                        [ [ 0, 1 ], [ 0, 1 ], [ 0, 1, 2, 3 ], [ 0, 1, 2, 3 ], [] ]
                in
                Expect.equal ( tiles2And3, tiles2And3 ) ( linesOf 2, linesOf 3 )
            )
        , Test.test "a cartridge ignores the bank bits it has no banks or RAM for"
            (\() ->
                let
                    -- ld a,value; ld (address),a
                    write : Int -> Int -> List Int
                    write value address =
                        [ 0x3E, value, 0xEA, Bitwise.and 0xFF address, Bitwise.shiftRightZfBy 8 address ]

                    -- Bank 3 of 4, then 1 as the high bits, which these 64 KiB don't have.
                    -- What is read from the bank and from the 8 KiB of RAM goes to 0xC000.
                    program : List Int
                    program =
                        write 0x03 0x2000
                            ++ write 0x01 0x4000
                            ++ write 0x42 0xA000
                            ++ [ 0xFA, 0x00, 0x40, 0xEA, 0x00, 0xC0, 0xFA, 0x00, 0xA0, 0xEA, 0x01, 0xC0, 0x18, 0xFE ]

                    banks : Array Int
                    banks =
                        Array.append
                            (List.indexedMap (\i byte -> ( 0x0150 + i, byte )) program
                                |> (::) ( 0x0147, 0x03 )
                                |> romWith
                                |> toArray
                            )
                            (Array.repeat 0x8000 0 |> Array.set 0x4000 0x33)
                in
                Elmboy.cartridgeFromBytes banks
                    |> Maybe.map
                        (\cartridge ->
                            let
                                machine =
                                    Elmboy.gameBoyInit cartridge False |> Elmboy.emulateCycles 70224
                            in
                            ( Elmboy.mmuReadWord8 machine 0xC000, Elmboy.mmuReadWord8 machine 0xC001 )
                        )
                    |> Expect.equal (Just ( 0x33, 0x42 ))
            )
        , Test.test "a game that runs into empty memory stops where it did, and says so"
            (\() ->
                -- ld a,0x42; then a jump to 0x2000, where nothing is.
                romWith
                    (List.indexedMap (\i byte -> ( 0x0150 + i, byte )) [ 0x3E, 0x42, 0xC3, 0x00, 0x20 ]
                        ++ List.map (\address -> ( address, 0xFF )) (List.range 0x2000 0x2010)
                    )
                    |> toArray
                    |> Elmboy.cartridgeFromBytes
                    |> Maybe.map
                        (\cartridge ->
                            Elmboy.gameBoyInit cartridge False
                                |> Elmboy.emulateCycles 70224
                                |> Elmboy.crashReport
                                |> Maybe.andThen List.head
                        )
                    |> Expect.equal (Just (Just "PC 2000  SP FFFE  AF 42B0  BC 0013  DE 00D8  HL 014D"))
            )
        , Test.test "a running game has not crashed"
            (\() ->
                afterWrites 2 []
                    |> Maybe.map (\( machine, _ ) -> Elmboy.crashReport machine)
                    |> Expect.equal (Just Nothing)
            )
        , Test.test "the timer starts over from the value in TMA"
            (\() ->
                afterWrites 2 [ ( 0x06, 0xF0 ), ( 0x07, 0x05 ) ]
                    |> Maybe.map (\( machine, _ ) -> Elmboy.mmuReadWord8 machine 0xFF05)
                    |> Maybe.withDefault 0
                    |> Expect.atLeast 0xF0
            )
        , Test.test "the wave channel plays its samples in order, at the right pitch"
            (\() ->
                let
                    -- Two rising ramps, played 64 times a second.
                    samples : List Float
                    samples =
                        List.map2 Tuple.pair
                            (List.range 0x30 0x3F)
                            [ 0x01
                            , 0x23
                            , 0x45
                            , 0x67
                            , 0x89
                            , 0xAB
                            , 0xCD
                            , 0xEF
                            , 0x01
                            , 0x23
                            , 0x45
                            , 0x67
                            , 0x89
                            , 0xAB
                            , 0xCD
                            , 0xEF
                            ]
                            ++ [ ( 0x1A, 0x80 ), ( 0x1C, 0x20 ), ( 0x1D, 0x00 ), ( 0x1E, 0x84 ) ]
                            |> soundAfterWrites 10
                in
                List.map2 (\sample next -> next < sample) samples (List.drop 1 samples)
                    |> List.filter identity
                    |> List.length
                    -- 21 ramps end in 10 frames, and the first starts below silence.
                    |> Expect.equal 22
            )
        , Test.test "noise can get louder"
            (\() ->
                soundAfterWrites 20 [ ( 0x21, 0x09 ), ( 0x22, 0x40 ), ( 0x23, 0x80 ) ]
                    |> loudness
                    |> Expect.equal 15
            )
        , Test.test "turning the sound on while it is on changes nothing"
            (\() ->
                soundAfterWrites 2 [ ( 0x12, 0x80 ), ( 0x14, 0x84 ), ( 0x26, 0x80 ) ]
                    |> loudness
                    |> Expect.equal 8
            )
        , Test.test "a note gets louder when a game writes to its envelope"
            (\() ->
                soundAfterWrites 2 [ ( 0x12, 0x88 ), ( 0x14, 0x84 ), ( 0x12, 0x88 ) ]
                    |> loudness
                    |> Expect.equal 9
            )
        , Test.test "a saved state is gone back to"
            (\() ->
                let
                    saved =
                        downloaded rom
                            |> click (GameBoy.Types.PlayButton 0)
                            |> frames 5
                            |> click GameBoy.Types.SaveStateButton

                    machine model =
                        Maybe.map .machine model.playing

                    later =
                        saved |> frames 5

                    loadedAgain =
                        later
                            |> click GameBoy.Types.GamesButton
                            |> click (GameBoy.Types.PlayButton 0)
                            |> key (Keyboard.Character "l")
                in
                Expect.all
                    [ \() -> machine later |> Expect.notEqual (machine saved)
                    , \() -> machine loadedAgain |> Expect.equal (machine saved)
                    , \() ->
                        Maybe.map .stateNotice loadedAgain.playing
                            |> Expect.equal (Just (GameBoy.StateLoaded GameBoy.Types.Slot1))
                    ]
                    ()
            )
        , Test.test "each slot is on its own, and an empty one changes nothing"
            (\() ->
                let
                    playing =
                        downloaded rom |> click (GameBoy.Types.PlayButton 0) |> frames 5 |> key (Keyboard.Character "s")

                    other =
                        playing |> frames 5 |> key (Keyboard.Character "2")

                    pressed =
                        other |> key (Keyboard.Character "l")
                in
                ( Maybe.map .machine pressed.playing == Maybe.map .machine other.playing
                , Maybe.map .stateNotice pressed.playing
                )
                    |> Expect.equal ( True, Just (GameBoy.SlotEmpty GameBoy.Types.Slot2) )
            )
        , Test.test "a game with a save state isn't taken out when its file is deleted"
            (\() ->
                downloaded rom
                    |> click (GameBoy.Types.PlayButton 0)
                    |> click GameBoy.Types.SaveStateButton
                    |> GameBoy.removeFile "https://example.com/my-game.gb"
                    |> .games
                    |> List.length
                    |> Expect.equal 1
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
        , Test.test "the games with a file to play are listed, with or without a license"
            (\() ->
                Json.Decode.decodeString GameBoy.Catalogue.decode catalogue
                    |> Expect.equal
                        (Ok
                            { pages = 1
                            , games =
                                [ { title = "Pocket Dragster"
                                  , authors = [ "Jaensche" ]
                                  , license = Just "GPL-3.0-only"
                                  , address = "https://hh3.gbdev.io/static/database-gb/entries/pocket-dragster/PocketDragster.gb"
                                  , picture =
                                        Just
                                            "https://hh3.gbdev.io/static/database-gb/entries/pocket-dragster/shots/title%231.png"
                                  }
                                , { title = "Max Pirate"
                                  , authors = [ "Lemmy Hawkins" ]
                                  , license = Just "MIT"
                                  , address = "https://hh3.gbdev.io/static/database-gb/entries/maxpirate/max%20pirate.gb"
                                  , picture = Nothing
                                  }
                                , { title = "No license"
                                  , authors = [ "Ann", "Jaensche" ]
                                  , license = Nothing
                                  , address = "https://hh3.gbdev.io/static/database-gb/entries/no-license/a.gb"
                                  , picture = Just "https://hh3.gbdev.io/static/database-gb/entries/no-license/a.png"
                                  }
                                , { title = "Blank license"
                                  , authors = []
                                  , license = Nothing
                                  , address = "https://hh3.gbdev.io/static/database-gb/entries/blank-license/a.gb"
                                  , picture = Nothing
                                  }
                                ]
                            }
                        )
            )
        , Test.test "searches by title and by author"
            (\() ->
                let
                    found search =
                        case Json.Decode.decodeString GameBoy.Catalogue.decode catalogue of
                            Ok { games } ->
                                GameBoy.Catalogue.search search games |> List.map .title

                            Err _ ->
                                [ "didn't decode" ]
                in
                List.map found
                    [ { title = " pirate ", author = "" }
                    , { title = "", author = "jaen" }
                    , { title = "license", author = "jaen" }
                    , { title = "pirate", author = "jaen" }
                    ]
                    |> Expect.equal [ [ "Max Pirate" ], [ "Pocket Dragster", "No license" ], [ "No license" ], [] ]
            )
        , Test.test "a click on an author shows their games, and the boxes say so"
            (\() ->
                GameBoy.searchAuthor "Ann" { listed | search = { title = "pirate", author = "" } }
                    |> Tuple.mapFirst .search
                    |> Expect.equal
                        ( { title = "", author = "Ann" }
                        , GameBoy.ShowSearch { title = "", author = "Ann" } []
                        )
            )
        , Test.test "the pictures of the games shown are fetched, a few at a time"
            (\() ->
                let
                    addresses number =
                        "https://hh3.gbdev.io/static/database-gb/entries/game-" ++ String.fromInt number ++ "/a.png"

                    answer number ( model, _ ) =
                        GameBoy.gotPicture (GameBoy.PictureRequest number) (Err "broken") model

                    start =
                        GameBoy.gotHttpRequest
                            (GameBoy.CatalogueRequest 1)
                            (Ok
                                { status = 200
                                , body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string manyGames))
                                }
                            )
                            { init | catalogue = GameBoy.LoadingPage 1 [] }

                    init =
                        GameBoy.init

                    asked ( _, effects ) =
                        List.filterMap
                            (\effect ->
                                case effect of
                                    GameBoy.HttpGet _ address ->
                                        Just address

                                    GameBoy.Decode _ _ _ ->
                                        Nothing
                            )
                            effects

                    everyAnswer =
                        List.foldl answer start (List.range 0 100)
                in
                Expect.all
                    [ \() -> asked start |> Expect.equal (List.map addresses [ 10, 11, 12, 13 ])
                    , \() -> asked (answer 0 start) |> Expect.equal [ addresses 14 ]
                    , \() -> SeqDict.size (Tuple.first everyAnswer).pictures |> Expect.equal 20
                    ]
                    ()
            )
        , Test.test "request ids"
            (\() ->
                [ GameBoy.CatalogueRequest 2, GameBoy.RomRequest 7, GameBoy.PictureRequest 9 ]
                    |> List.map (\id -> GameBoy.stringToRequestId (String.split "_" (GameBoy.requestIdToString id)))
                    |> Expect.equal
                        [ Just (GameBoy.CatalogueRequest 2)
                        , Just (GameBoy.RomRequest 7)
                        , Just (GameBoy.PictureRequest 9)
                        ]
            )
        , Test.test "addresses"
            (\() ->
                List.map GameBoy.fullAddress [ " example.com/a.gb ", "http://a.b/c", "tetris", "a b.c" ]
                    |> Expect.equal [ Just "https://example.com/a.gb", Just "http://a.b/c", Nothing, Nothing ]
            )
        ]


{-| The app with the test's list loaded, whose pictures have all failed.
-}
listed : GameBoy.Model
listed =
    let
        init =
            GameBoy.init
    in
    List.foldl
        (\number model -> GameBoy.gotPicture (GameBoy.PictureRequest number) (Err "broken") model |> Tuple.first)
        (GameBoy.gotHttpRequest
            (GameBoy.CatalogueRequest 1)
            (Ok { status = 200, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string catalogue)) })
            { init | catalogue = GameBoy.LoadingPage 1 [] }
            |> Tuple.first
        )
        (List.range 0 10)


{-| 30 games with a picture each, numbered from 10.
-}
manyGames : String
manyGames =
    List.range 10 39
        |> List.map
            (\number ->
                "{\"slug\":\"game-NN\",\"title\":\"Game NN\",\"typetag\":\"game\",\"files\":[{\"filename\":\"a.gb\",\"playable\":true}],\"screenshots\":[\"a.png\"]}"
                    |> String.replace "NN" (String.fromInt number)
            )
        |> String.join ","
        |> (\entries -> "{\"page_total\":1,\"entries\":[" ++ entries ++ "]}")


catalogue : String
catalogue =
    """{"results":5,"page_total":1,"entries":[
{"slug":"pocket-dragster","title":"Pocket Dragster","developer":{"name":"Jaensche"},"typetag":"game","gameLicense":"GPL-3.0-only","files":[{"filename":"notes.txt","playable":false},{"filename":"PocketDragster.gb","playable":true,"default":true}],"basepath":"database-gb","screenshots":["old.gif","shots/title#1.png"]},
{"slug":"maxpirate","title":"Max Pirate","developer":"Lemmy Hawkins","typetag":"game","license":"MIT","files":[{"filename":"max pirate.gb","playable":true}],"basepath":"database-gb","screenshots":["old.gif"]},
{"slug":"no-license","title":"No license","developer":[{"name":"Ann"},"Jaensche"],"typetag":"game","files":[{"filename":"a.gb","playable":true}],"basepath":"database-gb","screenshots":["a.png"]},
{"slug":"blank-license","title":"Blank license","developer":null,"typetag":"game","license":"","files":[{"filename":"a.gb","playable":true}],"basepath":"database-gb"},
{"slug":"no-files","title":"No files","typetag":"game","license":"MIT","files":null,"basepath":"database-gb"}]}"""
