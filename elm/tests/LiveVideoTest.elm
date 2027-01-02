module LiveVideoTest exposing (suite)

import Bytes exposing (Bytes)
import Bytes.Encode
import Expect
import Hex
import LiveVideo exposing (LiveVideo)
import Test exposing (Test)


fromHex : String -> Bytes
fromHex hex =
    List.range 0 (String.length hex // 2 - 1)
        |> List.map
            (\index ->
                String.slice (2 * index) (2 * index + 2) hex
                    |> Hex.fromString
                    |> Result.withDefault 0
                    |> Bytes.Encode.unsignedInt8
            )
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode


{-| The first bytes of a VP8 frame of a call that can be decoded on its own, 640 x 480.
-}
vp8Key : Bytes
vp8Key =
    fromHex "1005009d012a8002e00102c7088585889984880f"


vp8Other : Bytes
vp8Other =
    fromHex "d10300051010001420110d0000fe"


after : List Bytes -> LiveVideo
after pictures =
    List.foldl LiveVideo.addPicture (LiveVideo.init 7) pictures


numbersFrom : Int -> LiveVideo -> List Int
numbersFrom first video =
    LiveVideo.picturesFrom first video |> List.map .number


suite : Test
suite =
    Test.describe "LiveVideo"
        [ Test.test "a VP8 frame's size"
            (\_ -> after [ vp8Key ] |> LiveVideo.size |> Expect.equal (Just { width = 640, height = 480 }))
        , Test.test "H.264 sizes, as x264 writes them"
            (\_ ->
                List.map (\sps -> after [ fromHex sps ] |> LiveVideo.size) h264
                    |> Expect.equal
                        [ Just { width = 640, height = 480 }
                        , Just { width = 1280, height = 720 }
                        , Just { width = 1920, height = 1080 }
                        ]
            )
        , Test.test "nothing shows before a picture that can be decoded on its own"
            (\_ ->
                after [ vp8Other, vp8Other ]
                    |> Expect.all
                        [ \video -> LiveVideo.size video |> Expect.equal Nothing
                        , \video -> numbersFrom 0 video |> Expect.equal []
                        ]
            )
        , Test.test "keeps the pictures from the last one that can be decoded on its own"
            (\_ ->
                after [ vp8Other, vp8Key, vp8Other, vp8Key, vp8Other, vp8Other ]
                    |> Expect.all
                        [ \video -> numbersFrom 0 video |> Expect.equal [ 2, 3, 4 ]
                        , \video -> numbersFrom 4 video |> Expect.equal [ 4 ]
                        , \video -> LiveVideo.start video |> Expect.equal 2
                        , \video -> LiveVideo.latest video |> Expect.equal 4
                        ]
            )
        , Test.test "an empty packet does nothing"
            (\_ -> after [ fromHex "" ] |> LiveVideo.size |> Expect.equal Nothing)
        ]


h264 : List String
h264 =
    [ "000000016742c01ed900a03db011000003000100000300320f162e480000000168cb83cb20000001"
    , "000000016742c01fd9005005bb011000000300100000030320f18324800000000168cb83cb200000"
    , "000000016742c028d900780227e5c044000003000400000300c83c60c9200000000168cb83cb2000"
    ]
