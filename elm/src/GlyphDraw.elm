module GlyphDraw exposing (Box, Fit, Zone, box, draw, fitLetters, fitStrokes, whitePixel)

{-| Turns a glyph's outline (TrueType.elm) into pixels: how much of each one it covers.

Covering is worked out exactly, by adding up the area to the right of every edge, rather than by
sampling. A small glyph drawn just like that is blurry, though: the top of an "x" ends partway
through a row of pixels, as do the bar of an "e" and the foot of an "o", which all come out
grey. So first `fit` moves the outline up and down a little until its flat edges are where the
rows are, as browsers on Linux do (FreeType's "light" hinting). Sideways nothing moves, so the
shapes and the space between letters stay the font's own.

-}

import Bytes exposing (Bytes)
import Bytes.Encode
import TrueType


{-| How to fit the glyphs of a font to the pixels at a size: the heights that many of its letters end at,
lowest first, each with how far round letters go past it, and how many pixels a font unit is, down and across.
-}
type alias Fit =
    { zones : List Zone, down : Float, across : Float }


{-| `flat` is where flat letters end (such as the top of an "x"), `round` where round ones do (an "o"), and
`pixels` the row that both are moved to.
-}
type alias Zone =
    { flat : Float, round : Float, pixels : Float }


{-| The pixels a glyph is drawn in: the top left one is `left` right of the pen and `top` below the
baseline (so usually negative).
-}
type alias Box =
    { left : Int, top : Int, width : Int, height : Int }


{-| Enough room for what's within `bounds` drawn anywhere from 0 to `maxShift` of a pixel to the right, with
a row more above and below as fitting moves things.
-}
box : Fit -> Float -> TrueType.Bounds -> Box
box fit maxShift bounds =
    let
        left : Int
        left =
            floor (toFloat bounds.left * fit.across)

        top : Int
        top =
            floor (toFloat -bounds.top * fit.down) - 1
    in
    { left = left
    , top = top
    , width = ceiling (toFloat bounds.right * fit.across + maxShift) - left
    , height = ceiling (toFloat -bounds.bottom * fit.down) + 1 - top
    }



-- FITTING


{-| For scripts without letters of a few heights, such as Chinese: only moves the strokes.
-}
fitStrokes : Int -> TrueType.Font -> Fit
fitStrokes size font =
    let
        scale : Float
        scale =
            toFloat size / toFloat font.unitsPerEm
    in
    { zones = [], down = scale, across = scale }


{-| For letters: `size` is how many pixels an em is.
-}
fitLetters : Int -> TrueType.Font -> Fit
fitLetters size font =
    let
        scale : Float
        scale =
            toFloat size / toFloat font.unitsPerEm

        end : (TrueType.Bounds -> Int) -> Char -> Maybe Float
        end side char =
            TrueType.glyphOf char font
                |> Maybe.andThen (\glyph -> TrueType.bounds glyph font)
                |> Maybe.map (\bounds -> toFloat (side bounds))

        -- The small letters are what most text is made of, so everything is made as much taller or
        -- shorter as makes them a whole number of pixels, rather taller than shorter.
        down : Float
        down =
            case end .top 'x' of
                Just height ->
                    toFloat (max 1 (floor (height * scale + 0.625))) / height

                Nothing ->
                    scale

        zone : (TrueType.Bounds -> Int) -> Char -> Char -> Maybe Zone
        zone side flatChar roundChar =
            Maybe.map2
                (\flat round_ -> { flat = flat, round = round_, pixels = toFloat (round (flat * down)) })
                (end side flatChar)
                (end side roundChar)
    in
    { zones =
        List.filterMap identity
            [ zone .bottom 'p' 'p'
            , zone .bottom 'x' 'o'
            , zone .top 'x' 'o'
            , zone .top 'H' 'O'
            , zone .top 'd' 'f'
            ]
    , down = down
    , across = scale
    }


{-| A flat part of an outline, or the end of a round one: its height in pixels, whether the inside is above
it, and from where to where across it is.
-}
type alias Edge =
    { y : Float, inkAbove : Bool, left : Float, right : Float }


{-| The horizontal edges of an outline whose points are already in pixels: wherever two points next to each
other are about as high, on the curve or off it (a curve's end has points off the curve beside it, as high).
Outlines go clockwise around what's inside, so the way an edge goes says which side that is.
-}
edges : TrueType.Outline -> List Edge
edges outline =
    List.concatMap
        (\points ->
            List.map2
                (\a b ->
                    if abs (b.x - a.x) > 0.3 && abs (b.y - a.y) * 14 <= abs (b.x - a.x) then
                        Just { y = (a.y + b.y) / 2, inkAbove = b.x < a.x, left = min a.x b.x, right = max a.x b.x }

                    else
                        Nothing
                )
                points
                (List.drop 1 points ++ List.take 1 points)
                |> List.filterMap identity
        )
        outline


{-| Where an edge is moved: `from` and `to` are heights in pixels.
-}
type alias Anchor =
    { from : Float, to : Float }


{-| The strokes of a glyph that go across: a bottom edge and the nearest top edge above it.
-}
strokes : List Edge -> List { bottom : Float, top : Float }
strokes all =
    let
        ( bottoms, tops ) =
            List.partition .inkAbove all

        nearest : Edge -> List Edge -> Maybe Edge
        nearest edge others =
            List.foldl
                (\other best ->
                    if min edge.right other.right - max edge.left other.left <= 0 then
                        best

                    else
                        case best of
                            Just found ->
                                if abs (other.y - edge.y) < abs (found.y - edge.y) then
                                    Just other

                                else
                                    best

                            Nothing ->
                                Just other
                )
                Nothing
                others
    in
    List.filterMap
        (\bottom ->
            nearest bottom (List.filter (\top -> top.y > bottom.y) tops)
                |> Maybe.andThen
                    (\top ->
                        -- Unless something else ends in between, nearer to the top.
                        case nearest top (List.filter (\other -> other.y < top.y) bottoms) of
                            Just back ->
                                if abs (back.y - bottom.y) < 0.1 then
                                    Just { bottom = bottom.y, top = top.y }

                                else
                                    Nothing

                            Nothing ->
                                Nothing
                    )
        )
        bottoms


{-| Where the glyph's edges go, lowest first.
-}
anchors : Fit -> TrueType.Outline -> List Anchor
anchors fit outline =
    let
        all : List Edge
        all =
            edges outline

        zoneOf : Float -> Maybe Float
        zoneOf y =
            List.filter
                (\zone ->
                    y
                        > min zone.flat zone.round
                        * fit.down
                        - 0.15
                        && y
                        < max zone.flat zone.round
                        * fit.down
                        + 0.15
                )
                fit.zones
                |> List.head
                |> Maybe.map .pixels

        inZones : List Anchor
        inZones =
            List.filterMap (\edge -> Maybe.map (Anchor edge.y) (zoneOf edge.y)) all
                |> List.foldl add []

        ( zoned, loose ) =
            strokes all
                |> List.partition (\stroke -> zoneOf stroke.bottom /= Nothing || zoneOf stroke.top /= Nothing)

        -- A stroke at the end of a letter keeps its thickness.
        zonedAnchors : List Anchor
        zonedAnchors =
            List.foldl
                (\stroke done ->
                    let
                        thickness : Float
                        thickness =
                            max 0.75 (stroke.top - stroke.bottom)
                    in
                    case ( zoneOf stroke.bottom, zoneOf stroke.top ) of
                        ( Just bottom, Nothing ) ->
                            add { from = stroke.top, to = bottom + thickness } done

                        ( Nothing, Just top ) ->
                            add { from = stroke.bottom, to = top - thickness } done

                        ( Just _, Just _ ) ->
                            done

                        ( Nothing, Nothing ) ->
                            done
                )
                inZones
                zoned
    in
    List.foldl
        (\stroke done ->
            let
                thickness : Float
                thickness =
                    max 0.75 (stroke.top - stroke.bottom)

                -- Where the rest of the glyph's moves put its middle.
                middle : Float
                middle =
                    moved done ((stroke.bottom + stroke.top) / 2)

                bottom : Float
                bottom =
                    if thickness <= 1 then
                        toFloat (floor middle) + 0.5 - thickness / 2

                    else
                        let
                            byBottom : Float
                            byBottom =
                                toFloat (round (middle - thickness / 2))

                            byTop : Float
                            byTop =
                                toFloat (round (middle + thickness / 2)) - thickness
                        in
                        if abs (byBottom - middle + thickness / 2) <= abs (byTop - middle + thickness / 2) then
                            byBottom

                        else
                            byTop
            in
            done
                |> add { from = stroke.bottom, to = bottom }
                |> add { from = stroke.top, to = bottom + thickness }
        )
        zonedAnchors
        (List.sortBy .bottom loose)


{-| Adds an anchor between those there are, unless one is there already or it would go past its
neighbours.
-}
add : Anchor -> List Anchor -> List Anchor
add new done =
    let
        ( below, above ) =
            List.partition (\anchor -> anchor.from < new.from) done

        clear : Bool
        clear =
            List.all (\anchor -> new.from - anchor.from > 0.1 && new.to - anchor.to > 0.1) below
                && List.all (\anchor -> anchor.from - new.from > 0.1 && anchor.to - new.to > 0.1) above
    in
    if clear then
        below ++ (new :: above)

    else
        done


{-| Where a height goes: in between two anchors in proportion, and beyond them as far as the last one.
-}
moved : List Anchor -> Float -> Float
moved all y =
    case all of
        [] ->
            y

        first :: rest ->
            if y <= first.from then
                y + first.to - first.from

            else
                movedAbove first rest y


movedAbove : Anchor -> List Anchor -> Float -> Float
movedAbove below rest y =
    case rest of
        above :: more ->
            if y <= above.from then
                below.to + (y - below.from) * (above.to - below.to) / (above.from - below.from)

            else
                movedAbove above more y

        [] ->
            y + below.to - below.from



-- FILLING


{-| The pixels of a box a glyph is in, as the atlas has them (Effect.WriteTexture), row by row, with an
empty pixel more all around it: white, with how much of the pixel the glyph covers as the alpha. The glyph is `shift` of a pixel right of where it would be. What there is
outside the box is squashed into its edge.
-}
draw : Fit -> Box -> Float -> TrueType.Outline -> Bytes
draw fit area shift outline =
    let
        scaled : TrueType.Outline
        scaled =
            List.map
                (List.map (\p -> { x = p.x * fit.across + shift, y = p.y * fit.down, onCurve = p.onCurve }))
                outline

        moves : List Anchor
        moves =
            anchors fit scaled

        -- Down from the top left, past the empty pixels.
        placed : List (List TrueType.Point)
        placed =
            List.map
                (List.map
                    (\p ->
                        { x = clamp 0 (toFloat area.width) (p.x - toFloat area.left) + 1
                        , y = clamp 0 (toFloat area.height) (negate (moved moves p.y) - toFloat area.top) + 1
                        , onCurve = p.onCurve
                        }
                    )
                )
                scaled

        stride : Int
        stride =
            area.width + 2
    in
    List.foldl (curve stride) [] placed
        |> List.sort
        |> (\cells -> fill (stride * (area.height + 2)) 0 0 cells [])
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode


{-| How much is added to a pixel and all those right of it in its row: which pixel, and 2^16 for all of
one, in one number (`packed`), so that sorting them is quick.
-}
packed : Int -> Float -> Int
packed cell amount =
    cell * 1048576 + round (amount * 65536) + 524288


{-| The pixels from `cell` on: `sum` is what has been added so far. It's 0 again at the end of each row, as
what a glyph's curves add up to is.
-}
fill : Int -> Int -> Int -> List Int -> List Bytes.Encode.Encoder -> List Bytes.Encode.Encoder
fill end cell sum cells done =
    if cell >= end then
        List.reverse done

    else
        let
            ( after, rest ) =
                taken ((cell + 1) * 1048576) sum cells
        in
        fill end (cell + 1) after rest (whitePixel (min 255 ((abs after * 255 + 32768) // 65536)) :: done)


{-| A pixel of the texture atlas: white with this alpha (0 to 255), so that it shows in a triangle's colour.
-}
whitePixel : Int -> Bytes.Encode.Encoder
whitePixel alpha =
    Bytes.Encode.unsignedInt32 Bytes.BE (0xFFFFFF00 + alpha)


taken : Int -> Int -> List Int -> ( Int, List Int )
taken end sum cells =
    case cells of
        first :: rest ->
            if first < end then
                taken end (sum + modBy 1048576 first - 524288) rest

            else
                ( sum, cells )

        [] ->
            ( sum, cells )


{-| What a closed curve adds.
-}
curve : Int -> List TrueType.Point -> List Int -> List Int
curve stride points done =
    let
        -- With the points on the curve that are left out put in.
        whole : List TrueType.Point
        whole =
            List.map2
                (\a b ->
                    if a.onCurve || b.onCurve then
                        [ a ]

                    else
                        [ a, middleOf a b ]
                )
                points
                (List.drop 1 points ++ List.take 1 points)
                |> List.concat

        -- Starting from one on the curve.
        ( before, from ) =
            case whole of
                first :: rest ->
                    if first.onCurve then
                        ( [], whole )

                    else
                        ( [ first ], rest )

                [] ->
                    ( [], [] )
    in
    case from of
        start :: rest ->
            curveHelper stride start (rest ++ before ++ [ start ]) done

        [] ->
            done


middleOf : TrueType.Point -> TrueType.Point -> TrueType.Point
middleOf a b =
    { x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, onCurve = True }


curveHelper : Int -> TrueType.Point -> List TrueType.Point -> List Int -> List Int
curveHelper stride from points done =
    case points of
        [] ->
            done

        next :: rest ->
            if next.onCurve then
                curveHelper stride next rest (line stride from.x from.y next.x next.y done)

            else
                case rest of
                    end :: more ->
                        let
                            -- Enough straight lines to stay within 1/20 of a pixel of the curve.
                            count : Int
                            count =
                                clamp
                                    1
                                    16
                                    (ceiling
                                        (sqrt
                                            (5
                                                * (abs (from.x - 2 * next.x + end.x)
                                                    + abs (from.y - 2 * next.y + end.y)
                                                  )
                                            )
                                        )
                                    )
                        in
                        curveHelper stride end more (bend stride from next end count 1 from.x from.y done)

                    [] ->
                        done


{-| A curve as `count` straight lines, from the one numbered `i`, which starts at x, y.
-}
bend : Int -> TrueType.Point -> TrueType.Point -> TrueType.Point -> Int -> Int -> Float -> Float -> List Int -> List Int
bend stride a b c count i x y done =
    if i > count then
        done

    else
        let
            t : Float
            t =
                toFloat i / toFloat count

            s : Float
            s =
                1 - t

            nextX : Float
            nextX =
                s * s * a.x + 2 * s * t * b.x + t * t * c.x

            nextY : Float
            nextY =
                s * s * a.y + 2 * s * t * b.y + t * t * c.y
        in
        bend stride a b c count (i + 1) nextX nextY (line stride x y nextX nextY done)


{-| What a straight line adds.
-}
line : Int -> Float -> Float -> Float -> Float -> List Int -> List Int
line stride fromX fromY toX toY done =
    if fromY == toY then
        done

    else if fromY < toY then
        lineRows stride 1 ((toX - fromX) / (toY - fromY)) (ceiling toY - floor fromY) (floor fromY) fromX fromY toY done

    else
        lineRows stride -1 ((fromX - toX) / (fromY - toY)) (ceiling fromY - floor toY) (floor toY) toX toY fromY done


{-| A line going down from x, y to `end`, a row at a time: `slope` is how far across it goes for each pixel
down.
-}
lineRows : Int -> Float -> Float -> Int -> Int -> Float -> Float -> Float -> List Int -> List Int
lineRows stride direction slope rowsLeft row x y end done =
    if rowsLeft <= 0 then
        done

    else
        let
            nextY : Float
            nextY =
                min end (toFloat (row + 1))

            nextX : Float
            nextX =
                x + slope * (nextY - y)

            amount : Float
            amount =
                direction * (nextY - y)

            low : Float
            low =
                min x nextX

            high : Float
            high =
                max x nextX

            first : Int
            first =
                floor low
        in
        lineRows stride
            direction
            slope
            (rowsLeft - 1)
            (row + 1)
            nextX
            nextY
            end
            (if high <= toFloat (first + 1) then
                let
                    -- How much of the pixel is left of the line.
                    before : Float
                    before =
                        (low + high) / 2 - toFloat first
                in
                packed (row * stride + first) (amount * (1 - before))
                    :: packed (row * stride + first + 1) (amount * before)
                    :: done

             else
                lineAcross (row * stride) (amount / (high - low)) high (ceiling high - first) first low 0 done
            )


{-| The part of a line in one row, that goes across several pixels, one at a time: `perPixel` is how much of
the row's height it goes down for each one, `added` what the pixels before have had added.
-}
lineAcross : Int -> Float -> Float -> Int -> Int -> Float -> Float -> List Int -> List Int
lineAcross rowAt perPixel high pixelsLeft pixel from owed done =
    if pixelsLeft <= 0 then
        packed (rowAt + pixel) owed :: done

    else
        let
            to : Float
            to =
                min high (toFloat (pixel + 1))

            height : Float
            height =
                perPixel * (to - from)

            before : Float
            before =
                (from + to) / 2 - toFloat pixel
        in
        lineAcross rowAt
            perPixel
            high
            (pixelsLeft - 1)
            (pixel + 1)
            to
            (height * before)
            (packed (rowAt + pixel) (owed + height * (1 - before)) :: done)
