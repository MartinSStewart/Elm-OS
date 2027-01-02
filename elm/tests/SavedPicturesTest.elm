module SavedPicturesTest exposing (suite)

import Array
import Bytes exposing (Bytes)
import Bytes.Encode
import Coord exposing (Coord)
import Duration
import Effect
import Expect
import Hex
import Image
import LargeData exposing (LargeData)
import Length
import PictureInfo
import PictureZoom
import SavedPictures
import Test exposing (Test)
import Time
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Picture
import WorldMap


suite : Test
suite =
    Test.describe "Saving pictures"
        [ Test.test "reads what a camera wrote in a JPEG"
            (\_ ->
                case PictureInfo.read (bytes cameraJpeg) of
                    Just info ->
                        Expect.all
                            [ \_ -> Expect.equal ( PictureInfo.Jpeg, 32, 48 ) ( info.format, info.width, info.height )
                            , \_ ->
                                Expect.equal
                                    ( Just "NIKON D40", Just "2008-10-22 16:28:39" )
                                    ( info.camera, info.taken )
                            , \_ -> Expect.equal ( Just "Café", Just "Ada" ) ( info.description, info.author )
                            , \_ -> Expect.equal ( Just 5.6, Just 200 ) ( info.fNumber, info.iso )
                            , \_ ->
                                Expect.equal
                                    (Just 24)
                                    (Maybe.map (\length -> round (Length.inMillimeters length)) info.focalLength)
                            , \_ ->
                                Expect.equal
                                    (Just 75)
                                    (Maybe.map (\time -> round (1 / Duration.inSeconds time)) info.exposure)
                            , \_ ->
                                -- The Sydney Opera House, in the south and the east.
                                Expect.equal
                                    (Just ( -338568, 1512153, Just 4 ))
                                    (Maybe.map roundedLocation info.location)
                            ]
                            ()

                    Nothing ->
                        Expect.fail "not a picture"
            )
        , Test.test "reads a PNG's texts and its Exif"
            (\_ ->
                case PictureInfo.read (bytes textPng) of
                    Just info ->
                        Expect.all
                            [ \_ -> Expect.equal ( PictureInfo.Png, 3, 2 ) ( info.format, info.width, info.height )
                            , \_ ->
                                Expect.equal
                                    ( Just "A title", Just "Zürich", Just "Bob" )
                                    ( info.title, info.description, info.author )
                            , \_ ->
                                Expect.equal
                                    (Just ( 473750, -85000, Just 400 ))
                                    (Maybe.map roundedLocation info.location)
                            ]
                            ()

                    Nothing ->
                        Expect.fail "not a picture"
            )
        , Test.test "reads a WebP's size and its Exif"
            (\_ ->
                case PictureInfo.read (bytes exifWebP) of
                    Just info ->
                        Expect.all
                            [ \_ -> Expect.equal ( PictureInfo.WebP, 48, 32 ) ( info.format, info.width, info.height )
                            , \_ -> Expect.equal ( Just "Pixel 9", Just "A tram" ) ( info.camera, info.description )
                            , \_ -> Expect.equal PictureInfo.RightTop (PictureInfo.orientation (bytes exifWebP))
                            , \_ ->
                                -- The sizes of the ones that say nothing else are in the pixels' own headers.
                                Expect.equal [ Just ( 32, 48 ), Just ( 32, 48 ) ]
                                    (List.map
                                        (\file ->
                                            PictureInfo.read (bytes file)
                                                |> Maybe.map (\{ width, height } -> ( width, height ))
                                        )
                                        [ plainWebP, losslessWebP ]
                                    )
                            , \_ ->
                                Expect.equal
                                    (Ok ( 48, 32 ))
                                    (WebViewer.Picture.decode 100 (bytes exifWebP)
                                        |> Result.map (\{ width, height } -> ( width, height ))
                                    )
                            ]
                            ()

                    Nothing ->
                        Expect.fail "not a picture"
            )
        , Test.test "a file cut short anywhere does no harm"
            (\_ ->
                -- All but the first two, which don't even say it's a JPEG.
                List.range 0 (String.length cameraJpeg // 2)
                    |> List.filterMap (\length -> PictureInfo.read (bytes (String.left (length * 2) cameraJpeg)))
                    |> List.length
                    |> Expect.equal (String.length cameraJpeg // 2 - 1)
            )
        , Test.test "a picture whose first row goes down the right is turned upright"
            (\_ ->
                -- 1 2 3      4 1
                -- 4 5 6  ->  5 2
                --            6 3
                Image.turn PictureInfo.RightTop (Image.fromArray 3 2 (Array.fromList [ 1, 2, 3, 4, 5, 6 ]))
                    |> Expect.equal (Image.fromArray 2 3 (Array.fromList [ 4, 1, 5, 2, 6, 3 ]))
            )
        , Test.test "and one whose first row goes up the left"
            (\_ ->
                Image.turn PictureInfo.LeftBottom (Image.fromArray 3 2 (Array.fromList [ 1, 2, 3, 4, 5, 6 ]))
                    |> Expect.equal (Image.fromArray 2 3 (Array.fromList [ 3, 6, 2, 5, 1, 4 ]))
            )
        , Test.test "shrinks to fit, averaging"
            (\_ ->
                Image.shrink
                    2
                    (Image.fromArray
                        4
                        2
                        (Array.fromList [ 0xFF, 0xFF, 0x040404FF, 0x040404FF, 0xFF, 0xFF, 0x080808FF, 0x080808FF ])
                    )
                    |> Expect.equal (Image.fromArray 2 1 (Array.fromList [ 0xFF, 0x060606FF ]))
            )
        , Test.test "the full-size file of small copies"
            (\_ ->
                List.map SavedPictures.fullSizeAddress
                    [ "https://thumb.wikimedia.org/wikipedia/commons/thumb/8/85/Tour_Eiffel.jpg/250px-Tour_Eiffel.jpg?utm_source=x"
                    , "https://upload.wikimedia.org/wikipedia/en/thumb/1/1b/Shackle.svg/20px-Shackle.svg.png"
                    , "https://cdn.bsky.app/img/feed_thumbnail/plain/did:plc:abc/xyz@jpeg"
                    , "https://preview.redd.it/some-title-v0-abc123.jpeg?width=640&s=1"
                    , "https://example.com/picture.jpg"
                    ]
                    |> Expect.equal
                        [ Just "https://upload.wikimedia.org/wikipedia/commons/8/85/Tour_Eiffel.jpg"
                        , Nothing
                        , Just "https://cdn.bsky.app/img/feed_fullsize/plain/did:plc:abc/xyz@jpeg"
                        , Just "https://i.redd.it/abc123.jpeg"
                        , Nothing
                        ]
            )
        , Test.test "saves the full-size file, or the one shown if that fails, once until it is deleted"
            (\_ ->
                let
                    shown : String
                    shown =
                        "https://upload.wikimedia.org/wikipedia/commons/thumb/8/85/Tour_Eiffel.jpg/250px-Tour%20Eiffel_1.jpg"

                    ( asked, askedEffects ) =
                        SavedPictures.save { address = shown, description = "A tower" } SavedPictures.init

                    ( refused, refusedEffects ) =
                        SavedPictures.gotHttpRequest 0 (Err Effect.Timeout) asked

                    file : LargeData Bytes
                    file =
                        LargeData.set (bytes cameraJpeg)

                    ( came, cameEffects ) =
                        SavedPictures.gotHttpRequest 0 (Ok { status = 200, body = file }) refused

                    ( done, _, saved ) =
                        SavedPictures.gotStudied
                            (Time.millisToPosix 5)
                            0
                            (WebViewer.Picture.study (bytes cameraJpeg))
                            came

                    again : SavedPictures.Model -> Int
                    again model =
                        SavedPictures.save { address = shown, description = "" } model |> Tuple.second |> List.length
                in
                Expect.all
                    [ \_ ->
                        Expect.equal
                            [ SavedPictures.Fetch
                                0
                                "https://upload.wikimedia.org/wikipedia/commons/8/85/Tour_Eiffel.jpg"
                            ]
                            askedEffects
                    , \_ -> Expect.equal [ SavedPictures.Fetch 0 shown ] refusedEffects
                    , \_ -> Expect.equal [ SavedPictures.Study 0 file ] cameEffects
                    , \_ ->
                        Expect.equal (Just ( shown, "250px-Tour Eiffel 1.jpg", ( 32, 48 ) ))
                            (Maybe.map
                                (\picture ->
                                    ( picture.address
                                    , picture.name
                                    , ( (LargeData.get picture.picture).width, (LargeData.get picture.picture).height )
                                    )
                                )
                                saved
                            )
                    , \_ ->
                        Expect.equal
                            ( 0, Just 1 )
                            ( again done, Maybe.map (\picture -> again (SavedPictures.deleted picture done)) saved )
                    ]
                    ()
            )
        , Test.test "a picture can be clicked to zoom it, and has a Save button unless it is too small"
            (\_ ->
                let
                    hovered : Int -> List UiId
                    hovered size =
                        Ui.triangles { size = Coord.xy size size, triangles = [] }
                            |> SavedPictures.saveable SavedPictures.init source
                            |> Ui.hoverIdOnly Ui.init (Coord.xy (size - 10) 10)
                            |> List.map Tuple.first

                    source : { address : String, description : String }
                    source =
                        { address = "https://example.com/a.png", description = "" }
                in
                Expect.equal
                    ( [ UiId.SavePictureButton source, UiId.SaveablePicture source ], [ UiId.SaveablePicture source ] )
                    ( hovered 200, hovered 20 )
            )
        , Test.test "zooming fetches the full-size picture, or else the one shown"
            (\_ ->
                let
                    shown : String
                    shown =
                        "https://upload.wikimedia.org/wikipedia/commons/thumb/8/85/Tour_Eiffel.jpg/250px-Tour_Eiffel.jpg"

                    ( opened, fetch ) =
                        PictureZoom.open UiId.WikipediaApp { address = shown, description = "Tower" } PictureZoom.init

                    missing : Result () { status : Int, body : LargeData Bytes }
                    missing =
                        Ok { status = 404, body = LargeData.set (bytes "") }

                    ( second, fetchShown ) =
                        PictureZoom.gotHttpRequest 0 missing opened

                    ( givenUp, nothing ) =
                        PictureZoom.gotHttpRequest 0 missing second
                in
                Expect.equal
                    ( [ PictureZoom.Fetch 0 "https://upload.wikimedia.org/wikipedia/commons/8/85/Tour_Eiffel.jpg" ]
                    , [ PictureZoom.Fetch 0 shown ]
                    , ( Just PictureZoom.Failed, [] )
                    )
                    ( fetch, fetchShown, ( Maybe.map .state givenUp.zoom, nothing ) )
            )
        , Test.test "a press beside a zoomed picture closes it, and one on it holds it"
            (\_ ->
                Expect.equal ( Just True, Nothing )
                    ( (PictureZoom.press window (Coord.xy 500 300) (zoomedPicture ())).zoom |> Maybe.map .dragging
                    , (PictureZoom.press window (Coord.xy 10 300) (zoomedPicture ())).zoom
                    )
            )
        , Test.test "a zoomed picture dragged nearly off the window flies off, and is gone"
            (\_ ->
                let
                    drag : Int -> PictureZoom.Model
                    drag across =
                        zoomedPicture ()
                            |> PictureZoom.press window (Coord.xy 500 300)
                            |> PictureZoom.dragged window (Coord.xy across 0)

                    leaving : PictureZoom.Model -> Maybe Bool
                    leaving model =
                        Maybe.map (\zoom -> zoom.leaving /= Nothing) model.zoom
                in
                Expect.equal
                    ( ( Just False, Just True ), ( Just True, Nothing ) )
                    ( ( leaving (drag 300), leaving (drag 800) )
                    , ( leaving (PictureZoom.onFrame 100 (drag 800)), (PictureZoom.onFrame 300 (drag -800)).zoom )
                    )
            )
        , Test.test "the map goes to where a picture was taken"
            (\_ ->
                case WebViewer.Picture.study (bytes cameraJpeg) of
                    Ok studied ->
                        let
                            map : WorldMap.Model
                            map =
                                WorldMap.showPicture
                                    { name = "a", lat = 0, lon = 90, picture = studied.preview }
                                    WorldMap.init
                        in
                        Expect.equal
                            ( ( 0.75, 0.5 ), 16, Just "a" )
                            ( ( map.x, map.y ), map.zoom, Maybe.map (\marker -> marker.place.name) map.marker )

                    Err error ->
                        Expect.fail error
            )
        ]


{-| A 1000 x 600 window, which a zoomed 32 x 48 picture fills from 312 to 688 across.
-}
window : Coord Units.UiPixels
window =
    Coord.xy 1000 600


{-| A function, so that its LargeData is made in the test that uses it.
-}
zoomedPicture : () -> PictureZoom.Model
zoomedPicture () =
    let
        opened : PictureZoom.Model
        opened =
            PictureZoom.open
                UiId.WebViewerApp
                { address = "https://example.com/a.jpg", description = "" }
                PictureZoom.init
                |> Tuple.first

        fetched : PictureZoom.Model
        fetched =
            PictureZoom.gotHttpRequest 0 (Ok { status = 200, body = LargeData.set (bytes "") }) opened
                |> Tuple.first
    in
    PictureZoom.gotDecoded
        0
        (Result.map (\studied -> LargeData.get studied.picture) (WebViewer.Picture.study (bytes cameraJpeg)))
        fetched
        |> Tuple.first


{-| In ten-thousandths of a degree, and metres.
-}
roundedLocation : PictureInfo.Location -> ( Int, Int, Maybe Int )
roundedLocation { lat, lon, altitude } =
    ( round (lat * 10000), round (lon * 10000), Maybe.map (\height -> round (Length.inMeters height)) altitude )


bytes : String -> Bytes
bytes hex =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 (hexBytes hex [])))


hexBytes : String -> List Int -> List Int
hexBytes hex done =
    if hex == "" then
        List.reverse done

    else
        hexBytes (String.dropLeft 2 hex) (Result.withDefault 0 (Hex.fromString (String.left 2 hex)) :: done)


{-| 48 x 32 pixels, made by Pillow, with tags written by exiftool: Orientation 6 and so on.
-}
cameraJpeg : String
cameraJpeg =
    "ffd8ffe101f04578696600004d4d002a00000008000b010e00020000000600000092010f00020000000600000098011000020000000a0000009e011200030000000100060000011a000500000001000000a8011b000500000001000000b0012800030000000100020000013b000200000004416461000213000300000001000100008769000400000001000000b888250004000000010000015600000000436166c3a9004e494b4f4e004e494b4f4e2044343000000000480000000100000048000000010009829a0005000000010000012a829d00050000000100000132882700030000000100c8000090000007000000043032333290030002000000140000013a910100070000000401020300920a0005000000010000014ea00000070000000430313030a001000300000001ffff000000000000000014d500061a680000001c00000005323030383a31303a32322031363a32383a333900000000180000000100070000000100000004020300000001000200000002530000000002000500000003000001b00003000200000002450000000004000500000003000001c80005000100000001000000000006000500000001000001e00000000000000021000000010000003300000001000002640000001900000097000000010000000c0000000100000561000000190000000400000001ffdb0043000d090a0b0a080d0b0a0b0e0e0d0f13201513121213271c1e17202e2931302e292d2c333a4a3e333646372c2d405741464c4e525352323e5a615a50604a51524fffdb0043010e0e0e131113261515264f352d354f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4fffc00011080020003003012200021101031101ffc4001f0000010501010101010100000000000000000102030405060708090a0bffc400b5100002010303020403050504040000017d01020300041105122131410613516107227114328191a1082342b1c11552d1f02433627282090a161718191a25262728292a3435363738393a434445464748494a535455565758595a636465666768696a737475767778797a838485868788898a92939495969798999aa2a3a4a5a6a7a8a9aab2b3b4b5b6b7b8b9bac2c3c4c5c6c7c8c9cad2d3d4d5d6d7d8d9dae1e2e3e4e5e6e7e8e9eaf1f2f3f4f5f6f7f8f9faffc4001f0100030101010101010101010000000000000102030405060708090a0bffc400b51100020102040403040705040400010277000102031104052131061241510761711322328108144291a1b1c109233352f0156272d10a162434e125f11718191a262728292a35363738393a434445464748494a535455565758595a636465666768696a737475767778797a82838485868788898a92939495969798999aa2a3a4a5a6a7a8a9aab2b3b4b5b6b7b8b9bac2c3c4c5c6c7c8c9cad2d3d4d5d6d7d8d9dae2e3e4e5e6e7e8e9eaf2f3f4f5f6f7f8f9faffda000c03010002110311003f00e7e8a28af18fd24eba8a28af20fe793cd28a28afde4fb13368a28afcd8ec3d3e8a28a00f4ea28a2803ffd9"


{-| 3 x 2 pixels, made by Pillow, with an iTXt chunk, tEXt chunks and an eXIf one.
-}
textPng : String
textPng =
    "89504e470d0a1a0a0000000d49484452000000030000000208020000001216f14d0000000d744558745469746c650041207469746c65df7fd99100000017695458744465736372697074696f6e00000000005ac3bc726963681ae236330000000a74455874417574686f7200426f62e52e3ddc000000ec655849664d4d002a000000080005011a0005000000010000004a011b0005000000010000005201280003000000010002000002130003000000010001000088250004000000010000005a0000000000000048000000010000004800000001000700000001000000040203000000010002000000024e0000000002000500000003000000b40003000200000002570000000004000500000003000000cc0005000100000001000000000006000500000001000000e4000000000000002f0000000100000016000000010000001e0000000100000008000000010000001e0000000100000000000000010000019000000001be886a210000001a49444154789c05c18101002008c020ec72bd7c81107ac3de960f39840680c0a710710000000049454e44ae426082"


{-| A lossy WebP file, 32 x 48 pixels, whose Exif says it has to be turned a quarter.
-}
exifWebP : String
exifWebP =
    "52494646a200000057454250565038580a000000080000001f00002f0000565038203a0000003003009d012a200030003ed166ac50a825a422a56801001a096700cb2c0f0a9a080000fee969111868d7ffe378fee53fc53e3fc79b3aba15640045584946420000004d4d002a000000080003010e0002000000070000003201100002000000080000003a0112000300000001000600000000000041207472616d0000506978656c203900"


{-| A lossy WebP file without anything else in it, 32 x 48 pixels.
-}
plainWebP : String
plainWebP =
    "524946464600000057454250565038203a0000003003009d012a200030003ed166ac50a825a422a56801001a096700cb2c0f0a9a080000fee969111868d7ffe378fee53fc53e3fc79b3aba156400"


{-| A lossless WebP file, 32 x 48 pixels.
-}
losslessWebP : String
losslessWebP =
    "524946461e000000574542505650384c110000002f1fc00b0007508f2297a7ff8188e87f0000"
