module Sprites exposing (Name(..), Sprite, all, atlasWrites, file, get)

{-| Every picture in the texture atlas that isn't a glyph: the solid block for flat colours,
the dot grid over app windows, the mouse cursors, the chess pieces. Their pictures are files in
elm/assets/Sprites, two for each, NAME.1x.webp and NAME.2x.webp: the picture drawn at UI
scale 1 and at UI scale 2, the second exactly twice the size of the first. Save them as
**lossless** WebP (GIMP: export with "Lossless"; Pillow: `save(..., lossless=True, exact=True)`);
lossy WebP smudges the edges, and WebP.elm only reads lossless ones.

  - **Alpha** is how much of each pixel is covered.
  - **White** parts are the sprite's fill, drawn in whatever colour the code picks.
  - **Black** parts are its outline, drawn black (the cursors' outlines). Greys in between
    are a bit of each, for soft edges between the two.

Each sprite's 1x size, hot spot and whether it has an outline are written down here (`all`),
so where everything goes in the atlas is known without reading the files: `get` is what the
drawing code asks, every frame. A file that doesn't match what's written here is cut or
padded to it (the tests check they match). `atlasWrites` reads the files, as a program
starts (Atlas.elm).

-}

import Array exposing (Array)
import Assets.Sprites
import Bytes exposing (Bytes)
import Bytes.Encode
import LargeData exposing (LargeData)
import WebP


{-| One sprite: the files NAME.1x.webp and NAME.2x.webp in elm/assets/Sprites.
-}
type Name
    = CursorArrow
    | CursorCrosshair
    | CursorMove
    | CursorNotAllowed
    | CursorPointer
    | CursorResizeEastWest
    | CursorResizeNorthSouth
    | CursorResizeNortheastSouthwest
    | CursorResizeNorthwestSoutheast
    | CursorText
    | CursorWait
    | DotGrid
    | Solid
    | ChessPawnFill
    | ChessPawnLine
    | ChessKnightFill
    | ChessKnightLine
    | ChessBishopFill
    | ChessBishopLine
    | ChessRookFill
    | ChessRookLine
    | ChessQueenFill
    | ChessQueenLine
    | ChessKingFill
    | ChessKingLine


{-| A sprite at one UI scale, in device pixels: its size, its hot spot (the pixel that is
its position), and where in the atlas its fill (its white parts, drawn in any colour) and
its outline (its black parts, if it has any) are: the top left corner of a rectangle its
size.
-}
type alias Sprite =
    { width : Int, height : Int, hotSpot : ( Int, Int ), fill : ( Int, Int ), outline : Maybe ( Int, Int ) }


{-| What a sprite's files are: the 1x picture's size, its hot spot (the pixel that is its
position, a cursor's point; 0, 0 for none) in the 1x picture's pixels, and whether it has
black parts. Packed into the atlas in this order (Rust's sprites.rs packed them by file
name, and this keeps its places).
-}
all : List ( Name, { width : Int, height : Int, hotSpot : ( Int, Int ), outline : Bool } )
all =
    [ ( CursorArrow, { width = 12, height = 19, hotSpot = ( 0, 0 ), outline = True } )
    , ( CursorCrosshair, { width = 16, height = 15, hotSpot = ( 7, 7 ), outline = True } )
    , ( CursorMove, { width = 19, height = 19, hotSpot = ( 9, 9 ), outline = True } )
    , ( CursorNotAllowed, { width = 20, height = 18, hotSpot = ( 10, 9 ), outline = True } )
    , ( CursorPointer, { width = 19, height = 20, hotSpot = ( 6, 0 ), outline = True } )
    , ( CursorResizeEastWest, { width = 19, height = 11, hotSpot = ( 9, 5 ), outline = True } )
    , ( CursorResizeNorthSouth, { width = 11, height = 19, hotSpot = ( 5, 9 ), outline = True } )
    , ( CursorResizeNortheastSouthwest, { width = 16, height = 16, hotSpot = ( 8, 7 ), outline = True } )
    , ( CursorResizeNorthwestSoutheast, { width = 16, height = 16, hotSpot = ( 7, 7 ), outline = True } )
    , ( CursorText, { width = 9, height = 18, hotSpot = ( 4, 9 ), outline = True } )
    , ( CursorWait, { width = 15, height = 18, hotSpot = ( 7, 9 ), outline = True } )
    , ( DotGrid, { width = 16, height = 16, hotSpot = ( 0, 0 ), outline = False } )
    , ( Solid, { width = 8, height = 8, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessPawnFill, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessPawnLine, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessKnightFill, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessKnightLine, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessBishopFill, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessBishopLine, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessRookFill, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessRookLine, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessQueenFill, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessQueenLine, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessKingFill, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    , ( ChessKingLine, { width = 96, height = 96, hotSpot = ( 0, 0 ), outline = False } )
    ]


{-| A sprite's picture at UI scale 1 or 2.
-}
file : Int -> Name -> LargeData Bytes
file scale name =
    let
        ( small, large ) =
            case name of
                CursorArrow ->
                    ( Assets.Sprites.cursor_arrow_1x_webp, Assets.Sprites.cursor_arrow_2x_webp )

                CursorCrosshair ->
                    ( Assets.Sprites.cursor_crosshair_1x_webp, Assets.Sprites.cursor_crosshair_2x_webp )

                CursorMove ->
                    ( Assets.Sprites.cursor_move_1x_webp, Assets.Sprites.cursor_move_2x_webp )

                CursorNotAllowed ->
                    ( Assets.Sprites.cursor_not_allowed_1x_webp, Assets.Sprites.cursor_not_allowed_2x_webp )

                CursorPointer ->
                    ( Assets.Sprites.cursor_pointer_1x_webp, Assets.Sprites.cursor_pointer_2x_webp )

                CursorResizeEastWest ->
                    ( Assets.Sprites.cursor_resize_east_west_1x_webp, Assets.Sprites.cursor_resize_east_west_2x_webp )

                CursorResizeNorthSouth ->
                    ( Assets.Sprites.cursor_resize_north_south_1x_webp, Assets.Sprites.cursor_resize_north_south_2x_webp )

                CursorResizeNortheastSouthwest ->
                    ( Assets.Sprites.cursor_resize_northeast_southwest_1x_webp, Assets.Sprites.cursor_resize_northeast_southwest_2x_webp )

                CursorResizeNorthwestSoutheast ->
                    ( Assets.Sprites.cursor_resize_northwest_southeast_1x_webp, Assets.Sprites.cursor_resize_northwest_southeast_2x_webp )

                CursorText ->
                    ( Assets.Sprites.cursor_text_1x_webp, Assets.Sprites.cursor_text_2x_webp )

                CursorWait ->
                    ( Assets.Sprites.cursor_wait_1x_webp, Assets.Sprites.cursor_wait_2x_webp )

                DotGrid ->
                    ( Assets.Sprites.dot_grid_1x_webp, Assets.Sprites.dot_grid_2x_webp )

                Solid ->
                    ( Assets.Sprites.solid_1x_webp, Assets.Sprites.solid_2x_webp )

                ChessPawnFill ->
                    ( Assets.Sprites.chess_pawn_fill_1x_webp, Assets.Sprites.chess_pawn_fill_2x_webp )

                ChessPawnLine ->
                    ( Assets.Sprites.chess_pawn_line_1x_webp, Assets.Sprites.chess_pawn_line_2x_webp )

                ChessKnightFill ->
                    ( Assets.Sprites.chess_knight_fill_1x_webp, Assets.Sprites.chess_knight_fill_2x_webp )

                ChessKnightLine ->
                    ( Assets.Sprites.chess_knight_line_1x_webp, Assets.Sprites.chess_knight_line_2x_webp )

                ChessBishopFill ->
                    ( Assets.Sprites.chess_bishop_fill_1x_webp, Assets.Sprites.chess_bishop_fill_2x_webp )

                ChessBishopLine ->
                    ( Assets.Sprites.chess_bishop_line_1x_webp, Assets.Sprites.chess_bishop_line_2x_webp )

                ChessRookFill ->
                    ( Assets.Sprites.chess_rook_fill_1x_webp, Assets.Sprites.chess_rook_fill_2x_webp )

                ChessRookLine ->
                    ( Assets.Sprites.chess_rook_line_1x_webp, Assets.Sprites.chess_rook_line_2x_webp )

                ChessQueenFill ->
                    ( Assets.Sprites.chess_queen_fill_1x_webp, Assets.Sprites.chess_queen_fill_2x_webp )

                ChessQueenLine ->
                    ( Assets.Sprites.chess_queen_line_1x_webp, Assets.Sprites.chess_queen_line_2x_webp )

                ChessKingFill ->
                    ( Assets.Sprites.chess_king_fill_1x_webp, Assets.Sprites.chess_king_fill_2x_webp )

                ChessKingLine ->
                    ( Assets.Sprites.chess_king_line_1x_webp, Assets.Sprites.chess_king_line_2x_webp )
    in
    if scale >= 2 then
        large

    else
        small


{-| The first atlas row for sprites: Noto Sans's glyphs (elm/assets/Fonts) keep above it.
-}
top : Int
top =
    3584


atlasWidth : Int
atlasWidth =
    2048


{-| A sprite for a UI scale: the 2x picture from scale 2 up.
-}
get : Int -> Name -> Sprite
get scale name =
    Array.get
        (2
            * index name
            + (if scale >= 2 then
                1

               else
                0
              )
        )
        placed
        |> Maybe.withDefault { width = 0, height = 0, hotSpot = ( 0, 0 ), fill = ( 0, 0 ), outline = Nothing }


index : Name -> Int
index name =
    case name of
        CursorArrow ->
            0

        CursorCrosshair ->
            1

        CursorMove ->
            2

        CursorNotAllowed ->
            3

        CursorPointer ->
            4

        CursorResizeEastWest ->
            5

        CursorResizeNorthSouth ->
            6

        CursorResizeNortheastSouthwest ->
            7

        CursorResizeNorthwestSoutheast ->
            8

        CursorText ->
            9

        CursorWait ->
            10

        DotGrid ->
            11

        Solid ->
            12

        ChessPawnFill ->
            13

        ChessPawnLine ->
            14

        ChessKnightFill ->
            15

        ChessKnightLine ->
            16

        ChessBishopFill ->
            17

        ChessBishopLine ->
            18

        ChessRookFill ->
            19

        ChessRookLine ->
            20

        ChessQueenFill ->
            21

        ChessQueenLine ->
            22

        ChessKingFill ->
            23

        ChessKingLine ->
            24


{-| A layer as the packing places it: sprite `sprite` (its place in `all`, times 2, plus 1
for the 2x picture), its fill or its outline.
-}
type alias Layer =
    { sprite : Int, isFill : Bool, width : Int, height : Int }


layers : List Layer
layers =
    List.indexedMap
        (\i ( _, s ) ->
            List.concatMap
                (\scale ->
                    let
                        layer isFill =
                            { sprite = 2 * i + scale - 1, isFill = isFill, width = scale * s.width, height = scale * s.height }
                    in
                    if s.outline then
                        [ layer True, layer False ]

                    else
                        [ layer True ]
                )
                [ 1, 2 ]
        )
        all
        |> List.concat


{-| Shelf packing, tallest first (then in `all`'s order, fill before outline), with two
pixels between layers and one round the edge: each layer's edge pixels are repeated once
around it, for bilinear sampling. Each layer with its top left corner.
-}
packed : List ( Layer, ( Int, Int ) )
packed =
    let
        order =
            List.sortBy
                (\l ->
                    ( -l.height
                    , l.sprite
                    , if l.isFill then
                        0

                      else
                        1
                    )
                )
                layers

        place l ( x, y, shelf ) =
            if x + l.width + 1 > atlasWidth then
                ( 1, y + shelf + 2, 0 )

            else
                ( x, y, shelf )
    in
    List.foldl
        (\l ( done, at ) ->
            let
                ( x, y, shelf ) =
                    place l at
            in
            ( ( l, ( x, y ) ) :: done, ( x + l.width + 2, y, max shelf l.height ) )
        )
        ( [], ( 1, top + 1, 0 ) )
        order
        |> Tuple.first
        |> List.reverse


{-| Every sprite at both scales (2 \* `index` + 0 for 1x, + 1 for 2x), placed.
-}
placed : Array Sprite
placed =
    List.indexedMap
        (\i ( _, s ) ->
            List.map
                (\scale ->
                    let
                        spot isFill =
                            List.filter (\( l, _ ) -> l.sprite == 2 * i + scale - 1 && l.isFill == isFill) packed
                                |> List.head
                                |> Maybe.map Tuple.second
                    in
                    { width = scale * s.width
                    , height = scale * s.height
                    , hotSpot = ( scale * Tuple.first s.hotSpot, scale * Tuple.second s.hotSpot )
                    , fill = spot True |> Maybe.withDefault ( 0, 0 )
                    , outline = spot False
                    }
                )
                [ 1, 2 ]
        )
        all
        |> List.concat
        |> Array.fromList


{-| Every sprite's layers, read from their files, as writes into the atlas, each with its
edge pixels repeated once around it: coverage, one byte a pixel, `width` to a row.
-}
atlasWrites : () -> List { left : Int, top : Int, width : Int, pixels : Bytes }
atlasWrites () =
    let
        pictures =
            Array.fromList
                (List.concatMap
                    (\( name, _ ) -> [ WebP.decode (LargeData.get (file 1 name)), WebP.decode (LargeData.get (file 2 name)) ])
                    all
                )
    in
    List.map
        (\( l, ( x, y ) ) ->
            let
                picture =
                    Array.get l.sprite pictures |> Maybe.andThen identity

                cover px py =
                    case picture of
                        Just image ->
                            let
                                p =
                                    WebP.pixel px py image

                                light =
                                    (p.red * 299 + p.green * 587 + p.blue * 114) // 1000
                            in
                            if l.isFill then
                                p.alpha * light // 255

                            else
                                p.alpha * (255 - light) // 255

                        Nothing ->
                            0

                w =
                    l.width + 2

                h =
                    l.height + 2
            in
            { left = x - 1
            , top = y - 1
            , width = w
            , pixels =
                Bytes.Encode.encode
                    (Bytes.Encode.sequence
                        (List.concatMap
                            (\row ->
                                List.map
                                    (\column -> Bytes.Encode.unsignedInt8 (cover (clamp 0 (l.width - 1) (column - 1)) (clamp 0 (l.height - 1) (row - 1))))
                                    (List.range 0 (w - 1))
                            )
                            (List.range 0 (h - 1))
                        )
                    )
            }
        )
        packed
