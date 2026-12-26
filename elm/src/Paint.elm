module Paint exposing
    ( Canvas
    , Model
    , OutMsg(..)
    , Pictures
    , Saved
    , Stroke
    , audio
    , chooseColor
    , endPan
    , endStroke
    , init
    , lineTo
    , nameStyle
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , panBy
    , pickAt
    , pixelAt
    , redo
    , save
    , scrolledBy
    , sidebarWidth
    , startPan
    , startStroke
    , strokeBy
    , thumbnail
    , undo
    , view
    , wheel
    , windowSizes
    )

{-| A paint program: pick a colour, a brush and a tool, and draw on the canvas with the mouse.

The fill tool fills the pixels of the colour under the mouse that are joined to it, but only
those within `fillRadiusFactor` times the brush's radius (at least a pixel) from the mouse by walking distance. Dragging fills again from
wherever the mouse is, but only the colour that was under the mouse when it went down, and the
pixels the stroke has already filled count as that colour.

The canvas is 32 x 32 pixel chunks (as in an Image), one of the `sizes` (a pixel per UI pixel
at a zoom of 1). It, and each canvas that can be undone or redone, is a grid of the chunks'
hashes, with their pixels kept once in `pixels`, so that a snapshot (and memory) holds each
different chunk once: changing a few chunks of a 9 MB canvas costs the history only those.
Pixels can be transparent, which the canvas shows as grey squares (`checkerboard`): the
transparent colour, beside the palette, rubs out with either tool, and Clear with it chosen
clears to transparent rather than white.
A stroke rebuilds the chunks it touches; Sprite.image draws the canvas (`canvasImage`). The window
shows the canvas through a box that takes what's left of the window (`boxSize`), zoomed by `zoom`
with its top left corner at `offset` in the box (UI pixels). The mouse positions that come
in are in the box. Choosing another size keeps the canvas' top left part, and that or opening a
picture zooms to show all of the canvas (`fit`).

-}

import App
import Array exposing (Array)
import Bytes exposing (Bytes)
import Color exposing (Color)
import Coord exposing (Coord)
import Dict exposing (Dict)
import Drawing
import FlatArray
import Hex
import Image exposing (Image)
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import OneOrGreater
import Paint.ColorSpace
import Paint.Types
import Set exposing (Set)
import Sprite
import SpritePictures
import Sprites
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import WebP
import WebPEncode


type alias Model =
    { canvas : Canvas
    , color : Color

    -- The colour's channels in the space the sliders show (Paint.ColorSpace), 0 to 1. They
    -- are kept apart from the colour so that a grey doesn't lose its hue as you drag.
    , space : Paint.Types.Space
    , channels : ( Float, Float, Float )

    -- The next click, anywhere, chooses the colour under the mouse (Main does it).
    , pickingColor : Bool
    , brush : Int -- the brush's radius, in canvas pixels
    , tool : Paint.Types.Tool

    -- The canvases before the latest changes (newest first), and the ones undone.
    , undoable : List Canvas
    , redoable : List Canvas

    -- The pictures kept with Save (newest first), which the Load view opens.
    , saved : List Saved

    -- Whether the window shows the pictures to open instead of the canvas.
    , picking : Bool

    -- The saved picture whose Delete button was pressed once: pressing it again deletes it.
    , deleting : Maybe String

    -- The pixels of each chunk the canvases (not the saved ones) have, by its hash (Image.Chunk). A chunk
    -- is here once however many canvases (and places in them) have it, so a snapshot holds
    -- it once: most chunks of a canvas are the same as in the canvas before it, and a big
    -- blank canvas is one chunk. Chunks no canvas has any more are dropped (`prune`).
    , pixels : Dict ( Int, Int ) Bytes

    -- While the mouse is down on the canvas.
    , stroke : Maybe Stroke

    -- The canvas pixel drawn at last, which a shift click draws a line from.
    , lastPoint : Maybe ( Int, Int )

    -- Pixels of the box for each pixel of the canvas.
    , zoom : Float

    -- Where the canvas' top left corner is in the box, in UI pixels.
    , offset : ( Float, Float )

    -- The middle button is down, and moving the mouse moves the canvas.
    , panning : Bool
    }


{-| A picture kept with Save: the canvas as it was, as a lossless WebP file, under a name. The file
is LargeData, so it needn't stay in memory, and code can draw it (Drawing.elm).
-}
type alias Saved =
    Drawing.Saved


{-| `across` chunks to a row, row by row, each as its hash: its pixels are in the Model's
`pixels`.
-}
type alias Canvas =
    { across : Int
    , chunks : Array ( Int, Int )
    }


type alias Stroke =
    { -- The canvas pixel the mouse was last at.
      at : ( Int, Int )

    -- Exactly where, as a pixel is more than one mouse step when zoomed out.
    , exact : ( Float, Float )

    -- The colour under the mouse when it went down (0xRRGGBBAA), which the fill tool replaces.
    , target : Int

    -- The pixels the fill tool has filled so far in this stroke, as y * the canvas width + x. The
    -- fill treats them as still being the target colour.
    , filled : Set Int
    }


init : Model
init =
    { canvas = blank initialChunksAcross initialChunksDown
    , color = Color.black
    , space = Paint.Types.Rgb
    , channels = Paint.ColorSpace.toChannels Paint.Types.Rgb Color.black
    , pickingColor = False
    , brush = 3
    , tool = Paint.Types.Pen
    , undoable = []
    , redoable = []
    , saved = []
    , picking = False
    , deleting = Nothing
    , pixels = Dict.singleton blankChunk.hash blankChunk.pixels
    , stroke = Nothing
    , lastPoint = Nothing
    , zoom = 1
    , offset = ( 0, 0 )
    , panning = False
    }


chunkSize : Int
chunkSize =
    Image.chunkSize


{-| The width of the column of colours and tools beside the canvas.
-}
sidebarWidth : Int
sidebarWidth =
    270


{-| The gap between the window's parts.
-}
gap : Int
gap =
    6


{-| The size of the box the canvas is seen through, from the window's size: what's left of
the window beside the sidebar and under the title.
-}
boxSize : Coord Units.UiPixels -> Coord Units.UiPixels
boxSize windowSize =
    Coord.xy
        (max 1 (Coord.xRaw windowSize - 16 - sidebarWidth - gap))
        (max 1 (Coord.yRaw windowSize - 16 - Coord.yRaw (Ui.size (title init 1000)) - gap))


{-| Where the box the canvas is seen through is in the window (see `boxSize`).
-}
boxTopLeft : Coord Units.UiPixels
boxTopLeft =
    Coord.xy (8 + sidebarWidth + gap) (8 + Coord.yRaw (Ui.size (title init 1000)) + gap)


{-| The canvas sizes to pick from, in chunks across and down. The canvas takes 4 bytes a
pixel, in memory and in each snapshot, for the chunks that aren't the same as another
(`pixels`), so the biggest is about 9 MB when every chunk has been drawn on.
-}
sizes : List ( Int, Int )
sizes =
    List.concat sizeRows


{-| The rows of choices for the `sizes`, smallest first. The small ones are for sprites.
-}
sizeRows : List (List ( Int, Int ))
sizeRows =
    [ [ ( 1, 1 ), ( 2, 2 ), ( 4, 4 ) ]
    , [ ( 10, 6 ), ( 20, 12 ) ]
    , [ ( 40, 24 ), ( 60, 36 ) ]
    ]


initialChunksAcross : Int
initialChunksAcross =
    20


initialChunksDown : Int
initialChunksDown =
    12


canvasWidth : Canvas -> Int
canvasWidth canvas =
    chunkSize * canvas.across


canvasHeight : Canvas -> Int
canvasHeight canvas =
    chunkSize * chunksDown canvas


{-| How many chunks tall.
-}
chunksDown : Canvas -> Int
chunksDown canvas =
    Array.length canvas.chunks // canvas.across


{-| The radii of the brushes to pick from. The first is a single pixel.
-}
brushes : List Int
brushes =
    [ 0, 1, 3, 6, 12 ]


{-| A white canvas: every chunk is `blankChunk`, which `pixels` always has.
-}
blank : Int -> Int -> Canvas
blank across down =
    { across = across, chunks = Array.repeat (across * down) blankChunk.hash }


blankChunk : Image.Chunk
blankChunk =
    Image.chunkFromPixels (Array.repeat (chunkSize * chunkSize) (Color.toInt Color.white))


transparentChunk : Image.Chunk
transparentChunk =
    Image.chunkFromPixels (Array.repeat (chunkSize * chunkSize) (Color.toInt Color.transparent))


{-| What Clear fills the canvas with: white, or nothing while the transparent colour is chosen.
-}
clearedChunk : Model -> Image.Chunk
clearedChunk model =
    if model.color == Color.transparent then
        transparentChunk

    else
        blankChunk


{-| The canvas made `across` x `down` chunks big: the chunks it has stay where they are
(the ones that no longer fit are dropped) and the new ones are blank.
-}
resized : Int -> Int -> Canvas -> Canvas
resized across down canvas =
    { across = across
    , chunks =
        Array.initialize (across * down)
            (\index ->
                let
                    x =
                        modBy across index

                    y =
                        index // across
                in
                if x < canvas.across && y < chunksDown canvas then
                    Array.get (y * canvas.across + x) canvas.chunks |> Maybe.withDefault blankChunk.hash

                else
                    blankChunk.hash
            )
    }


{-| Chunk number `index` of the canvas, with its pixels.
-}
chunkAt : Model -> Int -> Maybe Image.Chunk
chunkAt model index =
    Array.get index model.canvas.chunks
        |> Maybe.andThen
            (\hash -> Dict.get hash model.pixels |> Maybe.map (\pixels -> { hash = hash, pixels = pixels }))


{-| Puts the chunk at number `index` of the canvas.
-}
setChunk : Int -> Image.Chunk -> Model -> Model
setChunk index chunk model =
    let
        canvas =
            model.canvas
    in
    { model
        | canvas = { canvas | chunks = Array.set index chunk.hash canvas.chunks }
        , pixels = Dict.insert chunk.hash chunk.pixels model.pixels
    }


{-| The canvas as an Image, to draw.
-}
canvasImage : Model -> Image
canvasImage model =
    { across = model.canvas.across
    , chunks =
        Array.map
            (\hash ->
                case Dict.get hash model.pixels of
                    Just pixels ->
                        { hash = hash, pixels = pixels }

                    Nothing ->
                        blankChunk
            )
            model.canvas.chunks
    }


{-| Drops the pixels of the chunks no canvas has any more: ones the undo history let go
of, and ones a stroke painted over again.
-}
prune : Model -> Model
prune model =
    let
        used : Set ( Int, Int )
        used =
            List.foldl (\canvas set -> Array.foldl Set.insert set canvas.chunks)
                (Set.singleton blankChunk.hash)
                (model.canvas :: model.undoable ++ model.redoable)
    in
    { model | pixels = Dict.filter (\hash _ -> Set.member hash used) model.pixels }



-- DRAWING


{-| The mouse went down on the canvas, at this pixel of it.
-}
startStroke : Coord Units.UiPixels -> Model -> Model
startStroke point model0 =
    let
        model =
            remember model0

        exact =
            canvasPoint model0 (Coord.toTuple point |> Tuple.mapBoth toFloat toFloat)

        at =
            ( floor (Tuple.first exact), floor (Tuple.second exact) )

        stroke =
            { at = at, exact = exact, filled = Set.empty, target = pixelAt at model |> Maybe.withDefault 0 }
    in
    case model.tool of
        Paint.Types.Pen ->
            paint [ at ] { model | stroke = Just stroke, lastPoint = Just at }

        Paint.Types.Fill ->
            fill [ at ] { model | stroke = Just stroke, lastPoint = Just at }


{-| The mouse went down on the canvas with shift held: the pen draws a straight line there
from where it last drew, as the start of a stroke (one thing to undo). The fill tool, and
a pen that hasn't drawn yet, start a stroke as without shift.
-}
lineTo : Coord Units.UiPixels -> Model -> Model
lineTo point model =
    let
        started =
            startStroke point model
    in
    case model.tool of
        Paint.Types.Pen ->
            case model.lastPoint of
                Just from ->
                    case started.stroke of
                        Just stroke ->
                            paint (from :: line from stroke.at model.brush) started

                        Nothing ->
                            started

                Nothing ->
                    started

        Paint.Types.Fill ->
            started


{-| How many changes to this canvas can be undone. Each takes only the chunks it changed
(`pixels`) and the canvas' grid of hashes, so smaller canvases have more of them.
-}
historySize : Canvas -> Int
historySize canvas =
    clamp 10 100 (24000 // max 1 (Array.length canvas.chunks))


{-| Keeps the canvas as it is, to go back to, and forgets what was undone.
-}
remember : Model -> Model
remember model =
    prune { model | undoable = List.take (historySize model.canvas) (model.canvas :: model.undoable), redoable = [] }


undo : Model -> Model
undo model =
    case model.undoable of
        image :: older ->
            { model | canvas = image, undoable = older, redoable = model.canvas :: model.redoable, stroke = Nothing }

        [] ->
            model


redo : Model -> Model
redo model =
    case model.redoable of
        image :: newer ->
            { model | canvas = image, redoable = newer, undoable = model.canvas :: model.undoable, stroke = Nothing }

        [] ->
            model


{-| Ctrl+Z, or with shift Ctrl+Shift+Z.
-}
undoOrRedo : Bool -> Model -> Model
undoOrRedo shift model =
    if shift then
        redo model

    else
        undo model


{-| The mouse moved by this much while drawing: paints along the way.
-}
strokeBy : Coord Units.UiPixels -> Model -> Model
strokeBy ( dx, dy ) model =
    case model.stroke of
        Just stroke ->
            let
                ( x, y ) =
                    stroke.at

                exact =
                    ( Tuple.first stroke.exact + toFloat (Units.inUi dx) / model.zoom
                    , Tuple.second stroke.exact + toFloat (Units.inUi dy) / model.zoom
                    )

                to =
                    ( floor (Tuple.first exact), floor (Tuple.second exact) )

                moved =
                    { model | stroke = Just { stroke | at = to, exact = exact }, lastPoint = Just to }
            in
            if to == ( x, y ) then
                -- Still in the same pixel, but `exact` moves on: when zoomed in, each mouse
                -- step is less than a pixel, and dropping them left the stroke behind the mouse.
                moved

            else
                case model.tool of
                    Paint.Types.Pen ->
                        paint (line ( x, y ) to model.brush) moved

                    Paint.Types.Fill ->
                        fill (line ( x, y ) to (fillRadius model)) moved

        Nothing ->
            model


endStroke : Model -> Model
endStroke model =
    prune { model | stroke = Nothing }



-- ZOOM AND PAN


minZoom : Float
minZoom =
    1 / 4


maxZoom : Float
maxZoom =
    32


{-| How much each wheel click zooms.
-}
zoomStep : Float
zoomStep =
    1.25


{-| How far each wheel click moves the canvas, in UI pixels.
-}
wheelPan : Float
wheelPan =
    40


{-| The point of the canvas under a point of the box.
-}
canvasPoint : Model -> ( Float, Float ) -> ( Float, Float )
canvasPoint model ( x, y ) =
    ( (x - Tuple.first model.offset) / model.zoom, (y - Tuple.second model.offset) / model.zoom )


{-| Moves the canvas by this much (UI pixels), keeping some of it in the box.
-}
panBy : Coord Units.UiPixels -> ( Float, Float ) -> Model -> Model
panBy windowSize ( dx, dy ) model =
    let
        box =
            boxSize windowSize

        ( x, y ) =
            model.offset

        keep =
            32

        limit size boxLength =
            clamp (keep - size * model.zoom) (boxLength - keep)
    in
    { model
        | offset =
            ( limit (toFloat (canvasWidth model.canvas)) (toFloat (Coord.xRaw box)) (x + dx)
            , limit (toFloat (canvasHeight model.canvas)) (toFloat (Coord.yRaw box)) (y + dy)
            )
    }


startPan : Model -> Model
startPan model =
    { model | panning = True, stroke = Nothing }


endPan : Model -> Model
endPan model =
    { model | panning = False }


{-| Zooms by this factor, keeping the point of the box under the mouse where it is.
-}
zoomBy : Coord Units.UiPixels -> Coord Units.UiPixels -> Float -> Model -> Model
zoomBy windowSize mouse factor model =
    let
        ( mx, my ) =
            Coord.toTuple mouse |> Tuple.mapBoth toFloat toFloat

        ( cx, cy ) =
            canvasPoint model ( mx, my )

        zoom =
            clamp minZoom maxZoom (model.zoom * factor)
    in
    panBy windowSize ( 0, 0 ) { model | zoom = zoom, offset = ( mx - cx * zoom, my - cy * zoom ) }


{-| Zooms by this factor, keeping what's in the middle of the box where it is.
-}
zoomMiddle : Coord Units.UiPixels -> Float -> Model -> Model
zoomMiddle windowSize factor model =
    let
        ( width, height ) =
            Coord.toTuple (boxSize windowSize)
    in
    zoomBy windowSize (Coord.xy (width // 2) (height // 2)) factor model


{-| Shows the whole canvas, in the middle of the box: as big as fits, but by a whole number when
that makes it bigger, so that its pixels are all the same size.
-}
fit : Coord Units.UiPixels -> Model -> Model
fit windowSize model =
    let
        ( boxWidth, boxHeight ) =
            Coord.toTuple (boxSize windowSize) |> Tuple.mapBoth toFloat toFloat

        ( width, height ) =
            ( toFloat (canvasWidth model.canvas), toFloat (canvasHeight model.canvas) )

        most =
            min (boxWidth / width) (boxHeight / height)

        zoom =
            clamp minZoom
                maxZoom
                (if most >= 1 then
                    toFloat (floor most)

                 else
                    most
                )

        middle boxLength length =
            toFloat (round ((boxLength - length * zoom) / 2))
    in
    { model | zoom = zoom, offset = ( middle boxWidth width, middle boxHeight height ) }


{-| The wheel turned over the canvas: zooms (up is in) with Ctrl, else moves it down for
clicks up (across with shift).
-}
wheel : Coord Units.UiPixels -> Coord Units.UiPixels -> Bool -> Bool -> Int -> Model -> Model
wheel windowSize mouse ctrl across clicks model =
    if ctrl then
        zoomBy windowSize mouse (zoomStep ^ toFloat clicks) model

    else if across then
        panBy windowSize ( toFloat clicks * wheelPan, 0 ) model

    else
        panBy windowSize ( 0, toFloat clicks * wheelPan ) model


{-| Two fingers on the touchpad moved over the canvas (see HostMessage.Scroll): it follows
them, or with Ctrl, they zoom (down is in), or they pinched by this factor.
-}
scrolledBy : Coord Units.UiPixels -> Coord Units.UiPixels -> Bool -> ( Float, Float ) -> Float -> Model -> Model
scrolledBy windowSize mouse ctrl ( dx, dy ) pinch model =
    if pinch /= 1 then
        zoomBy windowSize mouse pinch model

    else if ctrl then
        zoomBy windowSize mouse (e ^ (dy / 100)) model

    else
        panBy windowSize ( dx, dy ) model


{-| The points from one to the other (leaving out the first), close enough together
that the brush's dabs make a smooth line.
-}
line : ( Int, Int ) -> ( Int, Int ) -> Int -> List ( Int, Int )
line ( fromX, fromY ) ( toX, toY ) radius =
    let
        distance =
            max (abs (toX - fromX)) (abs (toY - fromY))

        steps =
            max 1 (ceiling (toFloat distance / toFloat (max 1 (radius // 2))))

        along i a b =
            a + round (toFloat (i * (b - a)) / toFloat steps)
    in
    List.map (\i -> ( along i fromX toX, along i fromY toY )) (List.range 1 steps)


{-| A dab of the brush at each point, in the brush's colour. Each chunk they touch is
rebuilt once.
-}
paint : List ( Int, Int ) -> Model -> Model
paint dabs model =
    let
        r =
            model.brush

        across =
            model.canvas.across

        width =
            canvasWidth model.canvas

        height =
            canvasHeight model.canvas

        onCanvas =
            List.filter
                (\( x, y ) -> x + r >= 0 && y + r >= 0 && x - r < width && y - r < height)
                dabs

        touched : Set Int
        touched =
            List.foldl
                (\( x, y ) set ->
                    List.foldl
                        (\cy set2 ->
                            List.foldl (\cx -> Set.insert (cy * across + cx))
                                set2
                                (List.range (max 0 (x - r) // chunkSize) (min (width - 1) (x + r) // chunkSize))
                        )
                        set
                        (List.range (max 0 (y - r) // chunkSize) (min (height - 1) (y + r) // chunkSize))
                )
                Set.empty
                onCanvas

        color =
            Color.toInt model.color
    in
    Set.foldl
        (\index painted ->
            case chunkAt painted index of
                Just chunk ->
                    setChunk index (paintChunk across index r color onCanvas chunk) painted

                Nothing ->
                    painted
        )
        model
        touched


{-| The chunk with the dabs that reach it painted on.
-}
paintChunk : Int -> Int -> Int -> Int -> List ( Int, Int ) -> Image.Chunk -> Image.Chunk
paintChunk across index r color dabs chunk =
    let
        left =
            modBy across index * chunkSize

        top =
            index // across * chunkSize

        dab ( x, y ) pixels =
            List.foldl
                (\py pixels2 ->
                    List.foldl
                        (\px pixels3 ->
                            if (px - x) * (px - x) + (py - y) * (py - y) <= r * r + r then
                                Array.set ((py - top) * chunkSize + (px - left)) color pixels3

                            else
                                pixels3
                        )
                        pixels2
                        (List.range (max left (x - r)) (min (left + chunkSize - 1) (x + r)))
                )
                pixels
                (List.range (max top (y - r)) (min (top + chunkSize - 1) (y + r)))
    in
    List.foldl dab (Image.chunkPixels chunk) dabs |> Image.chunkFromPixels


{-| The colour of a canvas pixel (0xRRGGBBAA).
-}
pixelAt : ( Int, Int ) -> Model -> Maybe Int
pixelAt ( x, y ) model =
    if x < 0 || y < 0 || x >= canvasWidth model.canvas || y >= canvasHeight model.canvas then
        Nothing

    else
        chunkAt model (chunkIndexOf model.canvas.across x y)
            |> Maybe.andThen (\chunk -> Array.get (inChunk x y) (Image.chunkPixels chunk))


chunkIndexOf : Int -> Int -> Int -> Int
chunkIndexOf across x y =
    y // chunkSize * across + x // chunkSize


inChunk : Int -> Int -> Int
inChunk x y =
    modBy chunkSize y * chunkSize + modBy chunkSize x


{-| How many times the brush's radius the fill tool's radius is.
-}
fillRadiusFactor : Int
fillRadiusFactor =
    5


fillRadius : Model -> Int
fillRadius model =
    max 1 model.brush * fillRadiusFactor


{-| The chunks being filled, as pixels, which of them changed, the pixels filled in the stroke
so far, and how far each pixel the current dab has reached is from its centre.
-}
type alias Work =
    { chunks : Dict Int (Array Int)
    , changed : Set Int
    , filled : Set Int
    , distances : Dict Int Int
    }


{-| Fill around each point, in the brush's colour: the pixels of the stroke's target colour
that are within the fill radius of the point by walking (over pixels that are the target
colour, a step to any of the 8 pixels around one, diagonals costing the square root of 2).
-}
fill : List ( Int, Int ) -> Model -> Model
fill points model =
    case model.stroke of
        Just stroke ->
            let
                color =
                    Color.toInt model.color

                start : Work
                start =
                    { chunks = Dict.empty, changed = Set.empty, filled = stroke.filled, distances = Dict.empty }
            in
            if color == stroke.target then
                -- Nothing to do, and the fill would never stop: it would find its own pixels.
                model

            else
                let
                    work =
                        List.foldl (fillAround model (fillRadius model) color stroke.target) start points
                in
                Set.foldl
                    (\index filled ->
                        case Dict.get index work.chunks of
                            Just pixels ->
                                setChunk index (Image.chunkFromPixels pixels) filled

                            Nothing ->
                                filled
                    )
                    { model | stroke = Just { stroke | filled = work.filled } }
                    work.changed

        Nothing ->
            model


{-| How many steps a fill can take, with a brush of this radius: some for each pixel it reaches, as it
can come back to one by a shorter way.
-}
maxVisits : Int -> Int
maxVisits r =
    100 + 50 * (2 * r + 1) * (2 * r + 1)


fillAround : Model -> Int -> Int -> Int -> ( Int, Int ) -> Work -> Work
fillAround model r color target ( cx, cy ) previous =
    let
        canvas =
            model.canvas

        across =
            canvas.across

        canvasWidth_ =
            canvasWidth canvas

        canvasHeight_ =
            canvasHeight canvas

        chunksReached =
            List.concatMap
                (\chunkY ->
                    List.map
                        (\chunkX -> chunkY * across + chunkX)
                        (List.range (max 0 (cx - r) // chunkSize) (min (canvasWidth_ - 1) (cx + r) // chunkSize))
                )
                (List.range (max 0 (cy - r) // chunkSize) (min (canvasHeight_ - 1) (cy + r) // chunkSize))

        start =
            List.foldl
                (\index w -> { w | chunks = Dict.update index (loadChunk model index) w.chunks })
                { previous | distances = Dict.empty }
                chunksReached

        -- The pixels the fill walks over: ones of the target colour, and ones filled already in
        -- this stroke.
        isWalkable w ( x, y ) =
            Set.member (y * canvasWidth_ + x) w.filled
                || (Dict.get (chunkIndexOf across x y) w.chunks
                        |> Maybe.andThen (Array.get (inChunk x y))
                        |> (==) (Just target)
                   )

        -- Distances are in thousandths of a pixel.
        limit =
            r * straightCost

        -- Walks out from the mouse, a pixel at a time (the 8 pixels around it), to every
        -- walkable pixel that is within the limit, by the shortest walk. A pixel's distance
        -- can fall when a shorter way to it is found, and then it is walked on from again.
        spread : Int -> Queue -> Work -> Work
        spread stepsLeft queue w =
            if stepsLeft <= 0 then
                w

            else
                case queue of
                    Queue [] [] ->
                        w

                    Queue [] back ->
                        spread (stepsLeft - 1) (Queue (List.reverse back) []) w

                    Queue (( x, y, distance ) :: front) back ->
                        if distance > (Dict.get (y * canvasWidth_ + x) w.distances |> Maybe.withDefault distance) then
                            spread (stepsLeft - 1) (Queue front back) w

                        else
                            let
                                ( queue2, w2 ) =
                                    List.foldl (step x y distance) ( Queue front back, w ) neighbours
                            in
                            spread (stepsLeft - 1) queue2 w2

        step x y distance ( dx, dy, cost ) ( queue, w ) =
            let
                nx =
                    x + dx

                ny =
                    y + dy

                key =
                    ny * canvasWidth_ + nx

                nextDistance =
                    distance + cost

                -- Whether it was reached already, as quickly.
                alreadyReached =
                    nextDistance >= (Dict.get key w.distances |> Maybe.withDefault (nextDistance + 1))
            in
            if
                nx
                    < 0
                    || ny
                    < 0
                    || nx
                    >= canvasWidth_
                    || ny
                    >= canvasHeight_
                    || nextDistance
                    > limit
                    || alreadyReached
                    || not (isWalkable w ( nx, ny ))
            then
                ( queue, w )

            else
                ( push ( nx, ny, nextDistance ) queue
                , setDistance nextDistance key (setPixel across canvasWidth_ color ( nx, ny ) w)
                )
    in
    if isWalkable start ( cx, cy ) then
        spread (maxVisits r)
            (Queue [ ( cx, cy, 0 ) ] [])
            (setDistance 0 (cy * canvasWidth_ + cx) (setPixel across canvasWidth_ color ( cx, cy ) start))

    else
        start


{-| A first in, first out queue: what to take next, and what was added since (newest first).
-}
type Queue
    = Queue (List ( Int, Int, Int )) (List ( Int, Int, Int ))


push : ( Int, Int, Int ) -> Queue -> Queue
push item (Queue front back) =
    Queue front (item :: back)


{-| What it costs to step to each of the 8 pixels around one, in thousandths of a pixel
(a diagonal step is the square root of 2 times as far).
-}
neighbours : List ( Int, Int, Int )
neighbours =
    [ ( -1, 0, straightCost )
    , ( 1, 0, straightCost )
    , ( 0, -1, straightCost )
    , ( 0, 1, straightCost )
    , ( -1, -1, diagonalCost )
    , ( 1, -1, diagonalCost )
    , ( -1, 1, diagonalCost )
    , ( 1, 1, diagonalCost )
    ]


straightCost : Int
straightCost =
    1000


diagonalCost : Int
diagonalCost =
    1414


setDistance : Int -> Int -> Work -> Work
setDistance distance key work =
    { work | distances = Dict.insert key distance work.distances }


loadChunk : Model -> Int -> Maybe (Array Int) -> Maybe (Array Int)
loadChunk model index loaded =
    case loaded of
        Just _ ->
            loaded

        Nothing ->
            chunkAt model index |> Maybe.map Image.chunkPixels


{-| Paints the pixel and notes it as filled, unless it was filled already.
-}
setPixel : Int -> Int -> Int -> ( Int, Int ) -> Work -> Work
setPixel across width color ( x, y ) work =
    let
        index =
            chunkIndexOf across x y

        key =
            y * width + x
    in
    if Set.member key work.filled then
        work

    else
        { work
            | chunks = Dict.update index (Maybe.map (Array.set (inChunk x y) color)) work.chunks
            , changed = Set.insert index work.changed
            , filled = Set.insert key work.filled
        }



-- SAVED PICTURES


{-| The name for the next saved picture: "Picture 1", or the first number not taken.
-}
nextName : List Saved -> String
nextName saved =
    let
        taken : Set String
        taken =
            Set.fromList (List.map .name saved)

        find n =
            if n <= Set.size taken && Set.member ("Picture " ++ String.fromInt n) taken then
                find (n + 1)

            else
                "Picture " ++ String.fromInt n
    in
    find 1


{-| Keeps the canvas as a picture under a name (or "Picture 1" and so on with none),
in place of the picture with that name if there is one.
-}
save : String -> Model -> Model
save typedName model =
    let
        name : String
        name =
            if String.isEmpty (String.trim typedName) then
                nextName model.saved

            else
                String.trim typedName

        pixels : Image.Pixels
        pixels =
            canvasPixels model

        saved : Saved
        saved =
            Drawing.save name { width = pixels.width, height = pixels.height } (WebPEncode.encode pixels)
    in
    { model
        | saved = saved :: List.filter (\other -> other.name /= name) model.saved
        , picking = True
        , stroke = Nothing
        , panning = False
    }


{-| The canvas' pixels, row by row.
-}
canvasPixels : Model -> Image.Pixels
canvasPixels model =
    let
        across : Int
        across =
            model.canvas.across

        width : Int
        width =
            across * chunkSize

        chunks : Array (Array Int)
        chunks =
            Array.map
                (\hash ->
                    case Dict.get hash model.pixels of
                        Just pixels ->
                            Image.chunkPixels { hash = hash, pixels = pixels }

                        Nothing ->
                            Image.chunkPixels blankChunk
                )
                model.canvas.chunks
    in
    Image.fromArray width
        (chunksDown model.canvas * chunkSize)
        (Array.initialize (width * chunksDown model.canvas * chunkSize)
            (\i ->
                let
                    x =
                        modBy width i

                    y =
                        i // width
                in
                Array.get (chunkIndexOf across x y) chunks
                    |> Maybe.andThen (Array.get (inChunk x y))
                    |> Maybe.withDefault 0
            )
        )


{-| Makes a saved picture, or one of elm/assets, the canvas, which can be undone.
-}
openSaved : Coord Units.UiPixels -> String -> Model -> Model
openSaved windowSize name model =
    case Drawing.fileNamed Drawing.Painted name model.saved |> Maybe.andThen (\file -> WebP.decode (LargeData.get file)) of
        Just picture ->
            let
                pixels =
                    WebP.toPixels picture
            in
            -- A canvas the picture's own size, so that saving it again doesn't
            -- change its size.
            openPicture windowSize (chunksFor pixels.width pixels.height) pixels.width pixels.height (Image.toArray pixels) model

        Nothing ->
            model


{-| How many chunks across and down a picture of this many pixels takes.
-}
chunksFor : Int -> Int -> ( Int, Int )
chunksFor width height =
    ( (width + chunkSize - 1) // chunkSize, (height + chunkSize - 1) // chunkSize )


{-| Opens a sprite of the texture atlas, at a UI scale (1 or 2), as the canvas. The canvas
keeps its size if the sprite fits, and else is the smallest of the `sizes` it fits.
-}
openSprite : Coord Units.UiPixels -> Int -> Sprites.Name -> Model -> Model
openSprite windowSize scale name model =
    let
        picture =
            SpritePictures.get scale name

        ( needAcross, needDown ) =
            chunksFor picture.width picture.height
    in
    openPicture windowSize
        (if needAcross <= model.canvas.across && needDown <= chunksDown model.canvas then
            ( model.canvas.across, chunksDown model.canvas )

         else
            List.filter (\( across, down ) -> needAcross <= across && needDown <= down) sizes
                |> List.head
                |> Maybe.withDefault ( model.canvas.across, chunksDown model.canvas )
        )
        picture.width
        picture.height
        (Array.initialize (picture.width * picture.height)
            (\i -> String.slice (i * 8) (i * 8 + 8) picture.rgba |> Hex.fromString |> Result.withDefault 0)
        )
        model


{-| Opens a picture (`pixels` are 0xRRGGBBAA, row by row) as the canvas, which can be undone,
at its top left corner, `across` x `down` chunks big. Around the picture it is white; the
picture's own transparent pixels stay transparent.
-}
openPicture : Coord Units.UiPixels -> ( Int, Int ) -> Int -> Int -> Array Int -> Model -> Model
openPicture windowSize ( across, down ) width height pixels model =
    let
        chunkAtIndex : Int -> Image.Chunk
        chunkAtIndex index =
            let
                left =
                    modBy across index * chunkSize

                top =
                    index // across * chunkSize
            in
            if left >= width || top >= height then
                blankChunk

            else
                Image.chunkFromPixels
                    (Array.initialize (chunkSize * chunkSize)
                        (\i ->
                            let
                                x =
                                    left + modBy chunkSize i

                                y =
                                    top + i // chunkSize
                            in
                            if x < width && y < height then
                                Array.get (y * width + x) pixels |> Maybe.withDefault (Color.toInt Color.white)

                            else
                                Color.toInt Color.white
                        )
                    )

        chunks : Array Image.Chunk
        chunks =
            Array.initialize (across * down) chunkAtIndex

        remembered =
            remember model
    in
    fit windowSize
        { remembered
            | canvas = { across = across, chunks = Array.map .hash chunks }
            , pixels = Array.foldl (\chunk dict -> Dict.insert chunk.hash chunk.pixels dict) remembered.pixels chunks
            , picking = False
            , stroke = Nothing
            , lastPoint = Nothing
            , panning = False
        }
        |> prune



-- CLICKS


{-| What Paint asks of the OS.
-}
type OutMsg
    = NoOutMsg
      -- Delete was confirmed for the picture with this name.
    | Deleted String
      -- Back to the last commit's version of the picture with this name.
    | Revert String
    | -- Show the place the open picture is used at (in its list of them) in the Code app.
      OpenUsage Int
    | -- The name box says this name (of the picture just opened).
      ShowName String
    | -- The name box lets go of the keys.
      LeaveName


onAppOpen : App.Event Paint.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( { model | stroke = Nothing, panning = False }, NoOutMsg )


onAppClose : App.Event Paint.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | stroke = Nothing, panning = False }, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| A click on one of the app's elements. Save saves the picture with the name typed in
the name box, which Ui keeps.
-}
onClick : App.Event Paint.Types.UiId -> Paint.Types.UiId -> Model -> ( Model, OutMsg )
onClick event id modelBefore =
    let
        -- A click on anything else takes back the first press of a Delete button.
        model =
            if Maybe.map Paint.Types.DeleteButton modelBefore.deleting == Just id then
                modelBefore

            else
                { modelBefore | deleting = Nothing }
    in
    case id of
        Paint.Types.SaveButton ->
            ( save (Ui.getTextInput nameId event |> .current |> .text) model, NoOutMsg )

        Paint.Types.SavedButton name ->
            ( click event.size id model, ShowName name )

        Paint.Types.DeleteButton name ->
            ( click event.size id model
            , if model.deleting == Just name then
                Deleted name

              else
                NoOutMsg
            )

        Paint.Types.RevertButton name ->
            ( model, Revert name )

        Paint.Types.UsageButton index ->
            ( model, OpenUsage index )

        _ ->
            ( click event.size id model, NoOutMsg )


{-| A key: in the name box, Enter saves, and the rest type in it; otherwise Ctrl+Z undoes,
Ctrl+Y (or Ctrl+Shift+Z) redoes, and the others are `hotkey`s.
-}
onKey : App.Event Paint.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if event.focus == Just Paint.Types.NameInput then
        if press.key == Keyboard.Enter && not event.ctrl then
            ( Tuple.first (onClick event Paint.Types.SaveButton model), LeaveName )

        else
            ( model, NoOutMsg )

    else if event.ctrl && (press.key == Keyboard.Character "z" || press.key == Keyboard.Character "Z") then
        ( undoOrRedo event.shift model, NoOutMsg )

    else if event.ctrl && (press.key == Keyboard.Character "y" || press.key == Keyboard.Character "Y") then
        ( redo model, NoOutMsg )

    else if event.ctrl || event.alt || (press.repeat && (press.key == Keyboard.Character "k" || press.key == Keyboard.Character "l")) then
        -- (Held down, K and L would switch back and forth.)
        ( model, NoOutMsg )

    else
        case hotkey press.key model of
            Just id ->
                onClick event id model

            Nothing ->
                ( model, NoOutMsg )


{-| The button a key presses: the underlined letters, + and - to zoom, 1 for 100%, 0 to fit
the canvas in the window, [ and ] for a smaller and a bigger brush, and Escape to go back to the canvas
from the saved pictures.
-}
hotkey : Keyboard.Key -> Model -> Maybe Paint.Types.UiId
hotkey key model =
    case key of
        Keyboard.Character "p" ->
            Just (Paint.Types.ToolButton Paint.Types.Pen)

        Keyboard.Character "f" ->
            Just (Paint.Types.ToolButton Paint.Types.Fill)

        Keyboard.Character "k" ->
            Just Paint.Types.PickButton

        Keyboard.Character "t" ->
            Just Paint.Types.TransparentButton

        Keyboard.Character "l" ->
            Just Paint.Types.LoadButton

        Keyboard.Character "-" ->
            Just Paint.Types.ZoomOutButton

        Keyboard.Character "+" ->
            Just Paint.Types.ZoomInButton

        Keyboard.Character "=" ->
            -- + without shift.
            Just Paint.Types.ZoomInButton

        Keyboard.Character "1" ->
            Just Paint.Types.ActualSizeButton

        Keyboard.Character "0" ->
            Just Paint.Types.FitButton

        Keyboard.Character "[" ->
            List.filter (\radius -> radius < model.brush) brushes |> List.maximum |> Maybe.map Paint.Types.BrushButton

        Keyboard.Character "]" ->
            List.filter (\radius -> radius > model.brush) brushes |> List.minimum |> Maybe.map Paint.Types.BrushButton

        Keyboard.Escape ->
            if model.picking then
                Just Paint.Types.LoadButton

            else
                Nothing

        _ ->
            Nothing


{-| A colour slider was moved: its channel takes that value.
-}
onSlide : App.Event Paint.Types.UiId -> Paint.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ id level model =
    case id of
        Paint.Types.ColorSlider channel ->
            ( setChannel channel level model, NoOutMsg )

        Paint.Types.ClearButton ->
            ( model, NoOutMsg )

        Paint.Types.UndoButton ->
            ( model, NoOutMsg )

        Paint.Types.RedoButton ->
            ( model, NoOutMsg )

        Paint.Types.Canvas ->
            ( model, NoOutMsg )

        Paint.Types.ColorButton _ ->
            ( model, NoOutMsg )

        Paint.Types.TransparentButton ->
            ( model, NoOutMsg )

        Paint.Types.BrushButton _ ->
            ( model, NoOutMsg )

        Paint.Types.ToolButton _ ->
            ( model, NoOutMsg )

        Paint.Types.SizeButton _ _ ->
            ( model, NoOutMsg )

        Paint.Types.SaveButton ->
            ( model, NoOutMsg )

        Paint.Types.NameInput ->
            ( model, NoOutMsg )

        Paint.Types.LoadButton ->
            ( model, NoOutMsg )

        Paint.Types.PicturesViewport ->
            ( model, NoOutMsg )

        Paint.Types.SavedButton _ ->
            ( model, NoOutMsg )

        Paint.Types.DeleteButton _ ->
            ( model, NoOutMsg )

        Paint.Types.RevertButton _ ->
            ( model, NoOutMsg )

        Paint.Types.UsagesViewport ->
            ( model, NoOutMsg )

        Paint.Types.UsageButton _ ->
            ( model, NoOutMsg )

        Paint.Types.SpriteButton _ _ ->
            ( model, NoOutMsg )

        Paint.Types.SpaceButton _ ->
            ( model, NoOutMsg )

        Paint.Types.PickButton ->
            ( model, NoOutMsg )

        Paint.Types.ZoomOutButton ->
            ( model, NoOutMsg )

        Paint.Types.ZoomInButton ->
            ( model, NoOutMsg )

        Paint.Types.ActualSizeButton ->
            ( model, NoOutMsg )

        Paint.Types.FitButton ->
            ( model, NoOutMsg )

        Paint.Types.AppFrame ->
            ( model, NoOutMsg )


onTextInput : App.Event Paint.Types.UiId -> Paint.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


nameId : UiId
nameId =
    UiId.Paint Paint.Types.NameInput


click : Coord Units.UiPixels -> Paint.Types.UiId -> Model -> Model
click windowSize id model =
    case id of
        Paint.Types.SaveButton ->
            -- Main saves, with the name typed in NameInput.
            model

        Paint.Types.NameInput ->
            model

        Paint.Types.LoadButton ->
            { model | picking = not model.picking, stroke = Nothing, panning = False }

        Paint.Types.PicturesViewport ->
            model

        Paint.Types.UsagesViewport ->
            model

        Paint.Types.UsageButton _ ->
            -- Main shows the place in Code.
            model

        Paint.Types.SavedButton name ->
            openSaved windowSize name model

        Paint.Types.DeleteButton name ->
            if model.deleting == Just name then
                { model | saved = List.filter (\saved -> saved.name /= name) model.saved, deleting = Nothing }

            else
                { model | deleting = Just name }

        Paint.Types.RevertButton _ ->
            -- Main goes back.
            model

        Paint.Types.SpriteButton name scale ->
            openSprite windowSize scale name model

        Paint.Types.UndoButton ->
            undo model

        Paint.Types.RedoButton ->
            redo model

        Paint.Types.ClearButton ->
            let
                remembered =
                    remember model

                chunk =
                    clearedChunk model
            in
            prune
                { remembered
                    | canvas = { across = model.canvas.across, chunks = Array.map (\_ -> chunk.hash) model.canvas.chunks }
                    , pixels = Dict.insert chunk.hash chunk.pixels remembered.pixels
                    , lastPoint = Nothing
                }

        Paint.Types.SizeButton across down ->
            let
                remembered =
                    remember model
            in
            fit windowSize
                { remembered
                    | canvas = resized across down model.canvas
                    , stroke = Nothing
                }
                |> prune

        Paint.Types.Canvas ->
            model

        Paint.Types.ColorButton index ->
            case List.drop index Color.paintPalette of
                color :: _ ->
                    chooseColor color model

                [] ->
                    model

        Paint.Types.TransparentButton ->
            chooseColor Color.transparent model

        Paint.Types.BrushButton radius ->
            { model | brush = radius }

        Paint.Types.ToolButton tool ->
            { model | tool = tool }

        Paint.Types.ColorSlider _ ->
            model

        Paint.Types.SpaceButton space ->
            { model | space = space, channels = Paint.ColorSpace.toChannels space model.color }

        Paint.Types.PickButton ->
            { model | pickingColor = not model.pickingColor }

        Paint.Types.ZoomOutButton ->
            zoomMiddle windowSize (1 / zoomStep) model

        Paint.Types.ZoomInButton ->
            zoomMiddle windowSize zoomStep model

        Paint.Types.ActualSizeButton ->
            zoomMiddle windowSize (1 / model.zoom) model

        Paint.Types.FitButton ->
            fit windowSize model

        Paint.Types.AppFrame ->
            model


{-| Makes this the brush's colour (and what the sliders show), and ends the colour picking.
Moving a slider makes it opaque again.
-}
chooseColor : Color -> Model -> Model
chooseColor color model =
    { model | color = color, channels = Paint.ColorSpace.toChannels model.space color, pickingColor = False }


{-| Chooses the colour of the canvas pixel at this point of the box, transparent ones too, if
there is one.
-}
pickAt : Coord Units.UiPixels -> Model -> Maybe Model
pickAt mouse model =
    let
        at =
            canvasPoint model (Coord.toTuple mouse |> Tuple.mapBoth toFloat toFloat) |> Tuple.mapBoth floor floor
    in
    pixelAt at model |> Maybe.map (\pixel -> chooseColor (Color.fromInt pixel) model)


setChannel : Int -> Float -> Model -> Model
setChannel channel value model =
    let
        ( a, b, c ) =
            model.channels

        channels =
            case channel of
                0 ->
                    ( value, b, c )

                1 ->
                    ( a, value, c )

                _ ->
                    ( a, b, value )
    in
    { model | channels = channels, color = Paint.ColorSpace.fromChannels model.space 255 channels }



-- VIEW


{-| The box for the name to Save under (Main reads it to handle typing and the mouse).
-}
nameStyle : TextInput.Style
nameStyle =
    { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = Units.ui 160, masked = False }


title : Model -> Int -> Ui.Element UiId
title model width =
    Ui.leftAndRight (Units.ui width)
        (Ui.text "Paint")
        (Ui.row 4
            [ Ui.textInput { id = UiId.Paint Paint.Types.NameInput, style = nameStyle, isValid = True }
            , Ui.button { id = UiId.Paint Paint.Types.SaveButton, pad = Ui.padXY 8 0 } (Ui.text "Save")
            , Ui.checkbox { id = UiId.Paint Paint.Types.LoadButton, pad = Ui.padXY 8 0, isChecked = model.picking }
                (App.hotkeyLabel "" "L" "oad")
            , Ui.button { id = UiId.Paint Paint.Types.UndoButton, pad = Ui.padXY 8 0 } (Ui.text "Undo")
            , Ui.button { id = UiId.Paint Paint.Types.RedoButton, pad = Ui.padXY 8 0 } (Ui.text "Redo")
            , Ui.button { id = UiId.Paint Paint.Types.ClearButton, pad = Ui.padXY 8 0 } (Ui.text "Clear")
            ]
        )


{-| The window: the title, and under it the sidebar and the canvas, which has all the
space that's left. `mouse` is where the mouse is in the window, if it is over it: the canvas
shows what the brush would paint there.
-}
view : Ui.LazyCache UiId -> Coord Units.UiPixels -> Maybe (Coord Units.UiPixels) -> Maybe (Ui.Element UiId) -> Pictures -> Model -> Ui.Element UiId
view lazyCache windowSize mouse usages pictures model =
    let
        box =
            boxSize windowSize
    in
    Ui.elWithId
        (UiId.Paint Paint.Types.AppFrame)
        { pad = Ui.padXY 8 8, style = Ui.windowBorderAndFill }
        (Ui.column gap
            [ title model (Coord.xRaw windowSize - 16)
            , Ui.rowTop gap
                [ sidebar usages model
                , if model.picking then
                    picker lazyCache box pictures model

                  else
                    canvasView box (Maybe.map (Coord.minus boxTopLeft) mouse) model
                ]
            ]
        )


canvasView : Coord Units.UiPixels -> Maybe (Coord Units.UiPixels) -> Model -> Ui.Element UiId
canvasView box mouse model =
    let
        width =
            Coord.xRaw box

        height =
            Coord.yRaw box
    in
    Ui.elWithId (UiId.Paint Paint.Types.Canvas)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles
            { size = box
            , triangles =
                Sprite.rectangle Color.fillColor3 { topLeft = Coord.origin, bottomRight = box } Coord.origin box
                    ++ checkerboard box model
                    ++ (Sprite.image (canvasImage model)
                            |> Sprite.scaleAndMove model.zoom model.offset
                            |> Sprite.clipTo { left = 0, top = 0, right = toFloat width, bottom = toFloat height }
                            |> Sprite.sampled
                                (if model.zoom >= 2 then
                                    Sprite.Nearest

                                 else
                                    Sprite.Linear
                                )
                       )
                    ++ (case mouse of
                            Just at ->
                                if model.pickingColor || model.panning then
                                    []

                                else
                                    brushOutline at model
                                        |> Sprite.clipTo { left = 0, top = 0, right = toFloat width, bottom = toFloat height }

                            Nothing ->
                                []
                       )
            }
        )


{-| A line around the pixels the brush paints with the mouse at this point of the box (for the fill
tool, around how far it reaches), white between black so that it shows on any colour. Nothing
when that is so small that the line would hide it.
-}
brushOutline : Coord Units.UiPixels -> Model -> List (Sprite.Triangle Units.UiPixels)
brushOutline mouse model =
    let
        -- The radius, and the square of how far a pixel in reach can be (as `paintChunk` and
        -- `fillAround` have it).
        ( r, limit ) =
            case model.tool of
                Paint.Types.Pen ->
                    ( model.brush, model.brush * model.brush + model.brush )

                Paint.Types.Fill ->
                    ( fillRadius model, fillRadius model * fillRadius model )

        ( cx, cy ) =
            canvasPoint model (Coord.toTuple mouse |> Tuple.mapBoth toFloat toFloat)
                |> Tuple.mapBoth floor floor

        -- How far the brush reaches to each side in the row this far from its middle, or -1
        -- above and below it.
        reach dy =
            if abs dy > r then
                -1

            else
                floor (sqrt (toFloat (limit - dy * dy)))

        toBoxX x =
            toFloat (round (Tuple.first model.offset + toFloat x * model.zoom))

        toBoxY y =
            toFloat (round (Tuple.second model.offset + toFloat y * model.zoom))

        -- Lines along the edges of pixels, from one corner of a pixel to another.
        edge x1 y1 x2 y2 =
            { left = toBoxX x1, top = toBoxY y1, right = toBoxX x2, bottom = toBoxY y2 }

        -- The sides of a row, and where it or the row above it reaches further than the other.
        rowEdges dy =
            let
                here =
                    reach dy

                above =
                    reach (dy - 1)

                y =
                    cy + dy

                sides =
                    if here < 0 then
                        []

                    else
                        [ edge (cx - here) y (cx - here) (y + 1), edge (cx + here + 1) y (cx + here + 1) (y + 1) ]
            in
            if here == above then
                sides

            else
                edge (cx - max here above) y (cx - min here above) y
                    :: edge (cx + min here above + 1) y (cx + max here above + 1) y
                    :: sides

        edges =
            List.concatMap rowEdges (List.range -r (r + 1))

        thick n color { left, top, right, bottom } =
            [ Sprite.triangle color ( left - n, top - n ) ( right + n + 1, top - n ) ( right + n + 1, bottom + n + 1 )
            , Sprite.triangle color ( left - n, top - n ) ( right + n + 1, bottom + n + 1 ) ( left - n, bottom + n + 1 )
            ]
    in
    if toFloat (2 * r + 1) * model.zoom < 6 then
        []

    else
        List.concatMap (thick 1 Color.black) edges ++ List.concatMap (thick 0 Color.white) edges


{-| Grey squares, the same size at every zoom, where the canvas is in the box: they show
through its transparent pixels. They move with the canvas.
-}
checkerboard : Coord Units.UiPixels -> Model -> List (Sprite.Triangle Units.UiPixels)
checkerboard box model =
    let
        ( x, y ) =
            model.offset

        scale =
            2

        tile =
            toFloat chunkSize * scale

        -- Where the first tile in the box starts.
        start offset =
            offset + tile * toFloat (max 0 (floor (-offset / tile)))

        area =
            { left = max 0 x
            , top = max 0 y
            , right = min (toFloat (Coord.xRaw box)) (x + toFloat (canvasWidth model.canvas) * model.zoom)
            , bottom = min (toFloat (Coord.yRaw box)) (y + toFloat (canvasHeight model.canvas) * model.zoom)
            }

        across =
            max 1 (ceiling ((area.right - start x) / tile))

        down =
            max 1 (ceiling ((area.bottom - start y) / tile))
    in
    Sprite.image { across = across, chunks = Array.repeat (across * down) checkerChunk }
        |> Sprite.scaleAndMove scale ( start x, start y )
        |> Sprite.clipTo area


{-| Squares of `checkerSize` pixels.
-}
checkerChunk : Image.Chunk
checkerChunk =
    Image.chunkFromPixels
        (Array.initialize (chunkSize * chunkSize)
            (\i ->
                Color.toInt
                    (Color.checkerColor
                        (modBy 2 (modBy chunkSize i // checkerSize + i // chunkSize // checkerSize) == 0)
                    )
            )
        )


checkerSize : Int
checkerSize =
    4


{-| The colours and tools, one under the other.
-}
sidebar : Maybe (Ui.Element UiId) -> Model -> Ui.Element UiId
sidebar usages model =
    let
        row3 =
            List.range 0 2 |> List.map (colorSlider model)
    in
    Ui.left (Units.ui sidebarWidth)
        (Ui.column gap
            ([ preview model
             , Ui.row 4
                [ Ui.radioRow (Ui.padXY 6 3)
                    (List.map (spaceOption model) [ ( Paint.Types.Rgb, "RGB" ), ( Paint.Types.Hsl, "HSL" ), ( Paint.Types.Hsv, "HSV" ), ( Paint.Types.Lab, "Lab" ) ])
                , Ui.checkbox { id = UiId.Paint Paint.Types.PickButton, pad = Ui.padXY 6 3, isChecked = model.pickingColor }
                    (App.hotkeyLabel "Pic" "k" "")
                ]
             ]
                ++ row3
                ++ List.map (Ui.row 4)
                    (OneOrGreater.chunksOf (OneOrGreater.atLeastOne 8) (List.indexedMap (colorButton model) Color.paintPalette ++ [ transparentButton model ]))
                ++ [ Ui.row
                        4
                        [ Ui.radioRow (Ui.padXY 6 3)
                            (List.map (toolOption model) [ ( Paint.Types.Pen, App.hotkeyLabel "" "P" "en" ), ( Paint.Types.Fill, App.hotkeyLabel "" "F" "ill" ) ])
                        , Ui.radioRow (Ui.padXY 3 3) (List.map (brushOption model) brushes)
                        ]
                   , Ui.row 4
                        [ zoomButton Paint.Types.ZoomOutButton "-"
                        , zoomButton Paint.Types.ZoomInButton "+"
                        , zoomButton Paint.Types.ActualSizeButton "100% (1)"
                        , zoomButton Paint.Types.FitButton "Fit (0)"
                        , Ui.el { pad = Ui.padXY 6 3, style = Ui.NoBorderOrFill }
                            (Ui.text (String.fromInt (round (model.zoom * 100)) ++ "%"))
                        ]
                   , Ui.text "Canvas size"
                   , Ui.radioRows (Ui.padXY 6 3) (List.map (List.map (sizeOption model)) sizeRows)
                   ]
                ++ (case usages of
                        Just box ->
                            [ Ui.text "Used in code", box ]

                        Nothing ->
                            []
                   )
            )
        )


{-| The colour that's chosen, as a swatch and its hex code.
-}
preview : Model -> Ui.Element UiId
preview model =
    let
        n =
            Color.toInt model.color // 256

        hex =
            "#" ++ String.padLeft 6 '0' (Hex.toString n)
    in
    Ui.row 8
        [ Ui.triangles
            { size = Coord.xy 56 28
            , triangles =
                if model.color == Color.transparent then
                    checkeredRectangle 56 28

                else
                    rectangle model.color 56 28
            }
        , Ui.text
            (if model.pickingColor then
                "Click a colour anywhere"

             else if model.color == Color.transparent then
                "Transparent"

             else
                hex
            )
        ]


rectangle : Color -> Float -> Float -> List (Sprite.Triangle units)
rectangle color w h =
    [ Sprite.triangle color ( 0, 0 ) ( w, 0 ) ( w, h )
    , Sprite.triangle color ( 0, 0 ) ( w, h ) ( 0, h )
    ]


{-| Two rows of grey squares, for a transparent colour.
-}
checkeredRectangle : Int -> Int -> List (Sprite.Triangle units)
checkeredRectangle w h =
    let
        s =
            h // 2
    in
    List.concatMap
        (\i ->
            let
                topLeft =
                    Coord.xy (modBy (w // s) i * s) (i // (w // s) * s)
            in
            Sprite.rectangle
                (Color.checkerColor (modBy 2 (modBy (w // s) i + i // (w // s)) == 0))
                { topLeft = Coord.origin, bottomRight = Coord.xy w h }
                topLeft
                (Coord.xy s s)
        )
        (List.range 0 (2 * (w // s) - 1))


spaceOption : Model -> ( Paint.Types.Space, String ) -> Ui.RadioOption UiId
spaceOption model ( space, name ) =
    { id = UiId.Paint (Paint.Types.SpaceButton space), isSelected = space == model.space, label = Ui.text name }


{-| A slider for one channel: its name, a track showing the colours the channel runs
through (the others as they are), a mark where it is, and its number.
-}
colorSlider : Model -> Int -> Ui.Element UiId
colorSlider model channel =
    let
        ( nameA, nameB, nameC ) =
            Paint.ColorSpace.channelNames model.space

        ( a, b, c ) =
            model.channels

        value =
            case channel of
                0 ->
                    a

                1 ->
                    b

                _ ->
                    c

        at v =
            case channel of
                0 ->
                    ( v, b, c )

                1 ->
                    ( a, v, c )

                _ ->
                    ( a, b, v )
    in
    Ui.row 6
        [ Ui.left (Units.ui 14)
            (Ui.text
                (case channel of
                    0 ->
                        nameA

                    1 ->
                        nameB

                    _ ->
                        nameC
                )
            )
        , Ui.colorSlider
            { id = UiId.Paint (Paint.Types.ColorSlider channel)
            , width = Units.ui 150
            , level = value
            , colorAt = \level -> Paint.ColorSpace.fromChannels model.space 255 (at level)
            }
        , Ui.text (Paint.ColorSpace.channelText model.space channel value)
        ]


{-| The pictures to list (Drawing.listed), and whether code uses the one whose Delete button
was pressed once.
-}
type alias Pictures =
    { listed : List Drawing.Listed, deletingUsed : Bool }


{-| What Load shows in the canvas' place, as big: the saved pictures and the sprites.
-}
picker : Ui.LazyCache UiId -> Coord Units.UiPixels -> Pictures -> Model -> Ui.Element UiId
picker lazyCache box pictures model =
    let
        width =
            Units.ui (Coord.xRaw box)

        saved =
            if List.isEmpty pictures.listed then
                [ Ui.text "None yet: Save keeps the canvas here, and code can draw it (Assets.Drawings)" ]

            else
                List.map row pictures.listed

        row : Drawing.Listed -> Ui.Element UiId
        row picture =
            Ui.leftAndRight width
                (Ui.button
                    { id = UiId.Paint (Paint.Types.SavedButton picture.name), pad = Ui.padXY 8 3 }
                    (Ui.row 8
                        [ Ui.lazy2 lazyCache thumbnail thumbnailSize picture.file
                        , Ui.column 0
                            [ Ui.text picture.name
                            , Ui.colorText Color.dimTextColor
                                (List.filter (\part -> part /= "")
                                    [ case picture.size of
                                        Just ( pictureWidth, pictureHeight ) ->
                                            String.fromInt pictureWidth ++ " × " ++ String.fromInt pictureHeight

                                        Nothing ->
                                            ""
                                    , Drawing.statusText picture.status
                                    ]
                                    |> String.join ", "
                                )
                            ]
                        ]
                    )
                )
                (Ui.row 8
                    [ case picture.status of
                        Drawing.Changed { canRevert } ->
                            if canRevert then
                                Ui.button
                                    { id = UiId.Paint (Paint.Types.RevertButton picture.name), pad = Ui.padXY 8 3 }
                                    (Ui.text "Revert")

                            else
                                Ui.empty

                        Drawing.Unchanged ->
                            Ui.empty

                        Drawing.New ->
                            Ui.empty
                    , Ui.button
                        { id = UiId.Paint (Paint.Types.DeleteButton picture.name), pad = Ui.padXY 8 3 }
                        (if model.deleting == Just picture.name then
                            Ui.colorText Color.errorColor
                                (if pictures.deletingUsed then
                                    "Used in code: click again to delete"

                                 else
                                    "Click again to delete"
                                )

                         else
                            Ui.text "Delete"
                        )
                    ]
                )

        sprite ( name, spriteTitle ) =
            Ui.leftAndRight width
                (Ui.text spriteTitle)
                (Ui.row 4
                    [ Ui.button { id = UiId.Paint (Paint.Types.SpriteButton name 1), pad = Ui.padXY 8 3 } (Ui.text "1x")
                    , Ui.button { id = UiId.Paint (Paint.Types.SpriteButton name 2), pad = Ui.padXY 8 3 } (Ui.text "2x")
                    ]
                )
    in
    Ui.viewport
        { id = UiId.Paint Paint.Types.PicturesViewport, viewportHeight = Units.ui (Coord.yRaw box) }
        (Ui.column 4
            (Ui.text "Saved pictures"
                :: saved
                ++ Ui.text "Sprites of the texture atlas"
                :: List.map sprite SpritePictures.all
            )
        )


{-| How big the biggest thumbnail is, in UI pixels.
-}
thumbnailSize : Coord Units.UiPixels
thumbnailSize =
    Coord.xy 96 60


{-| A small saved picture in this file, in the middle of a box this big. Slow to
make, as the whole file is decoded, so it goes through Ui.lazy2.
-}
thumbnail : Coord Units.UiPixels -> LargeData Bytes -> Ui.Element UiId
thumbnail box file =
    case WebP.decode (LargeData.get file) of
        Just picture ->
            let
                pixels =
                    WebP.toPixels picture

                { width, height } =
                    pixels

                ( maxWidth, maxHeight ) =
                    Coord.toTuple box

                -- Every `step`th pixel, so that the picture is at most twice as big as its thumbnail.
                step =
                    max 1 (max (width // (2 * maxWidth)) (height // (2 * maxHeight)))

                small =
                    { width = (width + step - 1) // step, height = (height + step - 1) // step }

                scale =
                    min (toFloat maxWidth / toFloat small.width) (toFloat maxHeight / toFloat small.height)

                size =
                    Coord.xy (round (toFloat small.width * scale)) (round (toFloat small.height * scale))

                image =
                    Image.fromPixels
                        { width = small.width
                        , height = small.height
                        , rows =
                            FlatArray.initialize small.height
                                (\y -> FlatArray.initialize small.width (\x -> Image.pixelAt pixels (x * step) (y * step)))
                        }
            in
            Ui.center { size = box }
                (Ui.inFront
                    [ ( Coord.origin
                      , Ui.triangles { size = size, triangles = Sprite.rectangle (Color.checkerColor True) { topLeft = Coord.origin, bottomRight = size } Coord.origin size }
                      )
                    , ( Coord.origin
                      , Ui.image
                            { size = size
                            , scale = scale
                            , image = image
                            , sampling =
                                if scale > 1 then
                                    Sprite.Nearest

                                else
                                    Sprite.Linear
                            }
                      )
                    ]
                )

        Nothing ->
            Ui.center { size = box } (Ui.text "?")


sizeOption : Model -> ( Int, Int ) -> Ui.RadioOption UiId
sizeOption model ( across, down ) =
    { id = UiId.Paint (Paint.Types.SizeButton across down)
    , isSelected = across == model.canvas.across && down == chunksDown model.canvas
    , label = Ui.text (String.fromInt (across * chunkSize) ++ " × " ++ String.fromInt (down * chunkSize))
    }


zoomButton : Paint.Types.UiId -> String -> Ui.Element UiId
zoomButton id label =
    Ui.button { id = UiId.Paint id, pad = Ui.padXY 6 3 } (Ui.text label)


toolOption : Model -> ( Paint.Types.Tool, Ui.Element UiId ) -> Ui.RadioOption UiId
toolOption model ( tool, label ) =
    { id = UiId.Paint (Paint.Types.ToolButton tool), isSelected = tool == model.tool, label = label }


swatchSize : Int
swatchSize =
    20


colorButton : Model -> Int -> Color -> Ui.Element UiId
colorButton model index color =
    Ui.selectableButton { id = UiId.Paint (Paint.Types.ColorButton index), pad = Ui.padXY 3 3 }
        (color == model.color)
        (Ui.triangles
            { size = Coord.xy swatchSize swatchSize
            , triangles = rectangle color (toFloat swatchSize) (toFloat swatchSize)
            }
        )


transparentButton : Model -> Ui.Element UiId
transparentButton model =
    Ui.selectableButton { id = UiId.Paint Paint.Types.TransparentButton, pad = Ui.padXY 3 3 }
        (model.color == Color.transparent)
        (Ui.triangles
            { size = Coord.xy swatchSize swatchSize
            , triangles = checkeredRectangle swatchSize swatchSize
            }
        )


{-| A brush, shown as a dot its size (up to what fits).
-}
brushOption : Model -> Int -> Ui.RadioOption UiId
brushOption model radius =
    let
        s =
            toFloat swatchSize
    in
    { id = UiId.Paint (Paint.Types.BrushButton radius)
    , isSelected = radius == model.brush
    , label =
        Ui.triangles
            { size = Coord.xy swatchSize swatchSize
            , triangles = Sprite.circle Color.textColor 1 ( s / 2, s / 2 ) (min (s / 2) (toFloat radius + 1))
            }
    }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen ]
