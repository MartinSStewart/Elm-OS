module DrawingTest exposing (editorList, suite)

import Array
import Assets.Drawings
import Bytes
import Bytes.Encode
import Color
import Drawing
import Expect
import Image
import LargeData
import OneOrGreater
import Sha256
import Test exposing (Test)
import VectorEditor.Shape
import WebP
import WebPEncode


suite : Test
suite =
    Test.describe "Pictures for code"
        [ Test.test "a vector file from before the frame moved to the origin is moved with it"
            (\_ ->
                VectorEditor.Shape.decode """{"layers":[{"color":"ff8000ff","paths":[[[0,0,1,2,3,4]]]}]}"""
                    |> Expect.equal
                        (Just
                            [ { color = Color.rgb255 255 128 0
                              , paths =
                                    [ [ { position = { x = 28, y = 128 }
                                        , handlePrevious = { x = 1, y = 2 }
                                        , handleNext = { x = 3, y = 4 }
                                        }
                                      ]
                                    ]
                              , modifiers = []
                              }
                            ]
                        )
            )
        , Test.test "SHA-256 gives the standard answers"
            (\_ ->
                Expect.equal
                    (List.map (\text -> Sha256.hex (Bytes.Encode.encode (Bytes.Encode.string text)))
                        [ ""
                        , "abc"
                        , "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
                        , String.repeat 1000 "a"
                        ]
                    )
                    [ "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
                    , "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
                    , "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
                    , "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3"
                    ]
            )
        , Test.test "a key is the SHA-256 of the file as Wire writes Bytes, as tools/assets/gen.js names it"
            (\_ ->
                -- printf '\006abcdef' | sha256sum (gen.js puts the length, 3 * 2 = 6, first)
                (Drawing.save "x" { width = 1, height = 1 } (Bytes.Encode.encode (Bytes.Encode.string "abc"))).key
                    |> Expect.equal
                        (Sha256.hex
                            (Bytes.Encode.encode
                                (Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 6, Bytes.Encode.string "abc" ])
                            )
                            ++ "-u-0"
                        )
            )
        , Test.describe "WebP files read back as they were written"
            (List.map
                (\( name, picture ) ->
                    Test.test name
                        (\_ ->
                            WebP.decode (WebPEncode.encode picture)
                                |> Maybe.map WebP.toPixels
                                |> Expect.equal (Just picture)
                        )
                )
                [ ( "flat", Image.fromArray 70 5 (Array.repeat 350 0xFFFFFFFF) )
                , ( "one clear pixel", Image.fromArray 1 1 (Array.repeat 1 0) )
                , ( "one pixel", Image.fromArray 1 1 (Array.repeat 1 0x336699FF) )
                , ( "two colours", Image.fromArray 9 1 (Array.initialize 9 (\i -> 0xFF0000FF + modBy 2 i)) )
                , ( "every pixel different, big"
                  , Image.fromArray 300 200 (Array.initialize 60000 (\i -> i * 2654435761 |> modBy 4294967296))
                  )
                , ( "every pixel different"
                  , Image.fromArray 13 11 (Array.initialize 143 (\i -> i * 2654435 |> modBy 4294967296))
                  )
                , ( "stripes down", Image.fromArray 40 30 (Array.initialize 1200 (\i -> modBy 40 i * 99991 + 255)) )
                , ( "a drawing"
                  , Image.fromArray 100
                        80
                        (Array.initialize 8000
                            (\i ->
                                if (modBy 100 i - 50) ^ 2 + (i // 100 - 40) ^ 2 < 600 then
                                    0xFF0000FF

                                else if modBy 7 (i // 100) == 0 then
                                    0x80

                                else
                                    0
                            )
                        )
                  )
                ]
            )
        , Test.test "a drawing's WebP file is small"
            (\_ ->
                let
                    pixels =
                        Array.initialize (640 * 384)
                            (\i ->
                                if modBy 640 i < 100 && i // 640 < 100 then
                                    0xFF

                                else
                                    0xFFFFFFFF
                            )
                in
                WebPEncode.encode (Image.fromArray 640 384 pixels)
                    |> Bytes.width
                    -- 983,040 bytes of pixels, nearly all in copies of 4096 pixels.
                    |> Expect.atMost 300
            )
        , Test.test "function names: spaces become underscores, other characters go, sprite_ goes first"
            (\_ ->
                Expect.equal
                    (List.map Drawing.identifier [ "My cat", "9 lives!", "Ünïcode ok", "" ])
                    [ "sprite_My_cat", "sprite_9_lives", "sprite_ncode_ok", "sprite_" ]
            )
        , Test.test "the text of Assets.Drawings, as tools/assets/gen.js writes it"
            (\_ ->
                Drawing.drawingsModule entries |> Expect.equal drawingsText
            )
        , Test.test "that text gives back its pictures"
            (\_ ->
                Drawing.entriesOf drawingsText |> Expect.equal entries
            )
        , Test.test "a picture saved again replaces its function; deleting one only takes it away if it's that picture"
            (\_ ->
                let
                    saved key =
                        { name = "my cat", key = key }

                    old =
                        Drawing.entryOf Drawing.Painted (saved "old")

                    new =
                        Drawing.entryOf Drawing.Vector (saved "new")
                in
                Expect.equal
                    ( [ new ], [ new ], [] )
                    ( Drawing.withSaved new [ old ]
                    , Drawing.without (saved "old") [ new ]
                    , Drawing.without (saved "new") [ new ]
                    )
            )
        , Test.test "a vector drawing's pixels: solid inside, half covered ones half see-through, holes empty"
            (\_ ->
                let
                    corner x y =
                        { position = { x = x, y = y }
                        , handlePrevious = { x = 0, y = 0 }
                        , handleNext = { x = 0, y = 0 }
                        }

                    rectangle left top right bottom =
                        [ corner left top, corner right top, corner right bottom, corner left bottom ]
                in
                -- 4 x 4 pixels of 64 units.
                VectorEditor.Shape.pixels 4
                    [ { color = Color.rgb255 255 0 0
                      , paths = [ rectangle 0 0 224 192, rectangle 64 64 128 128 ]
                      , modifiers = []
                      }
                    , { color = Color.rgb255 0 0 255, paths = [ rectangle 0 0 32 64 ], modifiers = [] }
                    ]
                    |> Array.toList
                    |> Expect.equal
                        [ 0x800080FF
                        , 0xFF0000FF
                        , 0xFF0000FF
                        , 0xFF000080
                        , 0xFF0000FF
                        , 0
                        , 0xFF0000FF
                        , 0xFF000080
                        , 0xFF0000FF
                        , 0xFF0000FF
                        , 0xFF0000FF
                        , 0xFF000080
                        , 0
                        , 0
                        , 0
                        , 0
                        ]
            )
        , Test.test "a committed picture is read from the build's assets"
            (\_ ->
                LargeData.get Assets.Drawings.sprite_Chess_pawn |> List.length |> Expect.equal 3
            )
        , Test.test "a vector drawing's file reads back"
            (\_ ->
                let
                    layers =
                        [ { paths =
                                [ [ { position = { x = 1.5, y = -2 }
                                    , handlePrevious = { x = 0, y = 3 }
                                    , handleNext = { x = -4.25, y = 0 }
                                    }
                                  , { position = { x = 10, y = 20 }
                                    , handlePrevious = { x = 1, y = 1 }
                                    , handleNext = { x = 2, y = 2 }
                                    }
                                  ]
                                ]
                          , color = Color.rgba255 255 128 0 200
                          , modifiers =
                                [ { enabled = True
                                  , kind = VectorEditor.Shape.Mirror { point = { x = 1, y = 2 }, degrees = 45 }
                                  }
                                , { enabled = False
                                  , kind =
                                        VectorEditor.Shape.Copy
                                            { copies = OneOrGreater.atLeastOne 3, offset = { x = -4.5, y = 8 } }
                                  }
                                ]
                          }
                        ]
                in
                VectorEditor.Shape.decode (VectorEditor.Shape.encode layers) |> Expect.equal (Just layers)
            )
        ]


entries : List Drawing.Entry
entries =
    [ { kind = Drawing.Vector, function = "sprite_a_tree", key = "bb-u-0" }
    , { kind = Drawing.Painted, function = "sprite_cat", key = "aa-u-0" }
    ]


drawingsText : String
drawingsText =
    """module Assets.Drawings exposing (sprite_a_tree, sprite_cat)

{-| The pictures saved in Paint and the Vector editor, each read from disk the first time it is used.
GENERATED by `make` (tools/assets/gen.js), and by Elm OS when a picture is saved (Drawing.elm): don't edit this.
-}

import Drawing
import LargeData exposing (LargeData)
import VectorEditor.Shape


{-| elm/assets/Drawings/sprite_a_tree.json
-}
sprite_a_tree : LargeData (List VectorEditor.Shape.Layer)
sprite_a_tree =
    Drawing.vectorFile "bb-u-0"


{-| elm/assets/Drawings/sprite_cat.webp
-}
sprite_cat : LargeData Drawing.Painting
sprite_cat =
    Drawing.painted "aa-u-0"
"""


{-| What the editors list, one picture to a name.
-}
editorList : Test
editorList =
    let
        saved : String -> String -> Drawing.Saved
        saved name file =
            Drawing.save name { width = 1, height = 1 } (Bytes.Encode.encode (Bytes.Encode.string file))

        entry =
            Drawing.entryOf Drawing.Vector

        old =
            saved "My cat" "old"

        new =
            saved "My cat" "new"

        statuses pictures head =
            Drawing.listed Drawing.Vector { saved = pictures, elsewhere = [], assets = [], current = head, head = head }
                |> List.map (\picture -> ( picture.name, picture.status ))
    in
    Test.describe "Editors' pictures"
        [ Test.test "one no commit has is new"
            (\_ -> statuses [ new ] [] |> Expect.equal [ ( "My cat", Drawing.New ) ])
        , Test.test "one as committed isn't marked"
            (\_ -> statuses [ old ] [ entry old ] |> Expect.equal [ ( "My cat", Drawing.Unchanged ) ])
        , Test.test "saved over, it is changed, and listed once, with the committed copy kept to go back to"
            (\_ ->
                statuses (Drawing.keepCommitted Drawing.Vector [ entry old ] [ old ] [ new ]) [ entry old ]
                    |> Expect.equal [ ( "My cat", Drawing.Changed { canRevert = True } ) ]
            )
        , Test.test "a picture no commit has isn't kept when saved over"
            (\_ -> Drawing.keepCommitted Drawing.Vector [] [ old ] [ new ] |> List.map .key |> Expect.equal [ new.key ])
        , Test.test "a deleted picture's copy isn't kept"
            (\_ -> Drawing.keepCommitted Drawing.Vector [ entry old ] [ old ] [] |> List.map .key |> Expect.equal [])
        , Test.test "a program that has a committed picture built in drops the saved copy, but not an uncommitted one"
            (\_ ->
                ( Drawing.uncommitted Drawing.Vector [ entry old ] [ entry old ] [ old ] |> List.map .key
                , Drawing.uncommitted Drawing.Vector [ entry old ] [] [ old ] |> List.map .key
                )
                    |> Expect.equal ( [], [ old.key ] )
            )
        , Test.test "an asset is listed unless one is saved under its function name"
            (\_ ->
                Drawing.unsavedAssets
                    Drawing.Vector
                    [ entry old ]
                    [ entry old, { kind = Drawing.Vector, function = "sprite_Chess_king", key = "k-u-0" } ]
                    |> List.map Drawing.assetName
                    |> Expect.equal [ "Chess king" ]
            )
        ]
