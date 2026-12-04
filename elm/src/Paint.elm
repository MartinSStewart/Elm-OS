module Paint exposing
    ( Canvas
    , Model
    , Saved
    , Stroke
    , appSize
    , endPan
    , endStroke
    , init
    , onClick
    , panBy
    , pixelAt
    , redo
    , scrolledBy
    , startPan
    , startStroke
    , strokeBy
    , undo
    , undoOrRedo
    , view
    , wheel
    )

{-| A paint program: pick a colour, a brush and a tool, and draw on the canvas with the mouse.

The fill tool fills the pixels of the colour under the mouse that are joined to it, but only
those within `fillRadiusFactor` times the brush's radius from the mouse by walking distance. Dragging fills again from
wherever the mouse is, but only the colour that was under the mouse when it went down, and the
pixels the stroke has already filled count as that colour.

The canvas is 32 x 32 pixel chunks (as in an Image), one of the `sizes` (a pixel per UI pixel
at a zoom of 1). It, and each canvas that can be undone or redone, is a grid of the chunks'
hashes, with their pixels kept once in `pixels`, so that a snapshot (and memory) holds each
different chunk once: changing a few chunks of a 9 MB canvas costs the history only those.
A stroke rebuilds the chunks it touches; Sprite.image draws the canvas (`canvasImage`). The window
shows the canvas through a box of a fixed size, `boxWidth` x `boxHeight`, zoomed by `zoom`
with its top left corner at `offset` in the box (UI pixels). The mouse positions that come
in are in the box. Choosing another size keeps the canvas' top left part.

-}

import App
import Array exposing (Array)
import Bytes exposing (Bytes)
import Color exposing (Color)
import Coord exposing (Coord)
import Dict exposing (Dict)
import Hex
import Image exposing (Image)
import Paint.Types
import Set exposing (Set)
import Sprite
import SpritePictures
import Sprites
import Ui exposing (Element)
import UiId exposing (UiId(..))
import Units exposing (UiPixels)


type alias Model =
    { isOpen : Bool
    , canvas : Canvas
    , color : Color
    , brush : Int -- the brush's radius, in canvas pixels
    , tool : Paint.Types.Tool

    -- The canvases before the latest changes (newest first), and the ones undone.
    , undoable : List Canvas
    , redoable : List Canvas

    -- The pictures kept with Save (newest first), which the Load view opens.
    , saved : List Saved

    -- Whether the window shows the pictures to open instead of the canvas.
    , picking : Bool

    -- The pixels of each chunk the canvases (the saved ones too) have, by its hash (Image.Chunk). A chunk
    -- is here once however many canvases (and places in them) have it, so a snapshot holds
    -- it once: most chunks of a canvas are the same as in the canvas before it, and a big
    -- blank canvas is one chunk. Chunks no canvas has any more are dropped (`prune`).
    , pixels : Dict ( Int, Int ) Bytes

    -- While the mouse is down on the canvas.
    , stroke : Maybe Stroke

    -- Pixels of the box for each pixel of the canvas.
    , zoom : Float

    -- Where the canvas' top left corner is in the box, in UI pixels.
    , offset : ( Float, Float )

    -- The middle button is down, and moving the mouse moves the canvas.
    , panning : Bool
    }


{-| A picture kept with Save: the canvas as it was, under a name.
-}
type alias Saved =
    { name : String
    , canvas : Canvas
    }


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
    { isOpen = False
    , canvas = blank initialChunksAcross initialChunksDown
    , color = Color.black
    , brush = 3
    , tool = Paint.Types.Pen
    , undoable = []
    , redoable = []
    , saved = []
    , picking = False
    , pixels = Dict.singleton blankChunk.hash blankChunk.pixels
    , stroke = Nothing
    , zoom = 1
    , offset = ( 0, 0 )
    , panning = False
    }


chunkSize : Int
chunkSize =
    Image.chunkSize


{-| The size of the box the canvas is seen through, which is also the window's.
-}
boxWidth : Int
boxWidth =
    640


boxHeight : Int
boxHeight =
    384


{-| The canvas sizes to pick from, in chunks across and down. The canvas takes 4 bytes a
pixel, in memory and in each snapshot, for the chunks that aren't the same as another
(`pixels`), so the biggest is about 9 MB when every chunk has been drawn on.
-}
sizes : List ( Int, Int )
sizes =
    [ ( 10, 6 ), ( 20, 12 ), ( 40, 24 ), ( 60, 36 ) ]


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


{-| The radii of the brushes to pick from.
-}
brushes : List Int
brushes =
    [ 1, 3, 6, 12 ]


{-| A white canvas: every chunk is `blankChunk`, which `pixels` always has.
-}
blank : Int -> Int -> Canvas
blank across down =
    { across = across, chunks = Array.repeat (across * down) blankChunk.hash }


blankChunk : Image.Chunk
blankChunk =
    Image.chunkFromPixels (Array.repeat (chunkSize * chunkSize) (Color.toInt Color.white))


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
        |> Maybe.andThen (\hash -> Dict.get hash model.pixels |> Maybe.map (\pixels -> { hash = hash, pixels = pixels }))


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
                (model.canvas :: model.undoable ++ model.redoable ++ List.map .canvas model.saved)
    in
    { model | pixels = Dict.filter (\hash _ -> Set.member hash used) model.pixels }



-- DRAWING


{-| The mouse went down on the canvas, at this pixel of it.
-}
startStroke : Coord UiPixels -> Model -> Model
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
            paint [ at ] { model | stroke = Just stroke }

        Paint.Types.Fill ->
            fill [ at ] { model | stroke = Just stroke }


{-| How many changes can be undone. Each takes only the chunks it changed (`pixels`).
-}
historySize : Int
historySize =
    10


{-| Keeps the canvas as it is, to go back to, and forgets what was undone.
-}
remember : Model -> Model
remember model =
    prune { model | undoable = List.take historySize (model.canvas :: model.undoable), redoable = [] }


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
strokeBy : Coord UiPixels -> Model -> Model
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
                    { model | stroke = Just { stroke | at = to, exact = exact } }
            in
            if to == ( x, y ) then
                model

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
panBy : ( Float, Float ) -> Model -> Model
panBy ( dx, dy ) model =
    let
        ( x, y ) =
            model.offset

        keep =
            32

        limit size boxSize =
            clamp (keep - size * model.zoom) (boxSize - keep)
    in
    { model
        | offset =
            ( limit (toFloat (canvasWidth model.canvas)) (toFloat boxWidth) (x + dx)
            , limit (toFloat (canvasHeight model.canvas)) (toFloat boxHeight) (y + dy)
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
zoomBy : Coord UiPixels -> Float -> Model -> Model
zoomBy mouse factor model =
    let
        ( mx, my ) =
            Coord.toTuple mouse |> Tuple.mapBoth toFloat toFloat

        ( cx, cy ) =
            canvasPoint model ( mx, my )

        zoom =
            clamp minZoom maxZoom (model.zoom * factor)
    in
    panBy ( 0, 0 ) { model | zoom = zoom, offset = ( mx - cx * zoom, my - cy * zoom ) }


{-| The wheel turned over the canvas: zooms (up is in) with Ctrl, else moves it down for
clicks up (across with shift).
-}
wheel : Coord UiPixels -> Bool -> Bool -> Int -> Model -> Model
wheel mouse ctrl across clicks model =
    if ctrl then
        zoomBy mouse (zoomStep ^ toFloat clicks) model

    else if across then
        panBy ( toFloat clicks * wheelPan, 0 ) model

    else
        panBy ( 0, toFloat clicks * wheelPan ) model


{-| Two fingers on the touchpad moved over the canvas (see HostMessage.Scroll): it follows
them, or with Ctrl, they zoom (down is in), or they pinched by this factor.
-}
scrolledBy : Coord UiPixels -> Bool -> ( Float, Float ) -> Float -> Model -> Model
scrolledBy mouse ctrl ( dx, dy ) pinch model =
    if pinch /= 1 then
        zoomBy mouse pinch model

    else if ctrl then
        zoomBy mouse (e ^ (dy / 100)) model

    else
        panBy ( dx, dy ) model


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
    model.brush * fillRadiusFactor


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
                (\chunkY -> List.map (\chunkX -> chunkY * across + chunkX) (List.range (max 0 (cx - r) // chunkSize) (min (canvasWidth_ - 1) (cx + r) // chunkSize)))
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
        spread : Queue -> Work -> Work
        spread queue w =
            case queue of
                Queue [] [] ->
                    w

                Queue [] back ->
                    spread (Queue (List.reverse back) []) w

                Queue (( x, y, distance ) :: front) back ->
                    if distance > (Dict.get (y * canvasWidth_ + x) w.distances |> Maybe.withDefault distance) then
                        spread (Queue front back) w

                    else
                        let
                            ( queue2, w2 ) =
                                List.foldl (step x y distance) ( Queue front back, w ) neighbours
                        in
                        spread queue2 w2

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
            if nx < 0 || ny < 0 || nx >= canvasWidth_ || ny >= canvasHeight_ || nextDistance > limit || alreadyReached || not (isWalkable w ( nx, ny )) then
                ( queue, w )

            else
                ( push ( nx, ny, nextDistance ) queue
                , setDistance nextDistance key (setPixel across canvasWidth_ color ( nx, ny ) w)
                )
    in
    if isWalkable start ( cx, cy ) then
        spread (Queue [ ( cx, cy, 0 ) ] []) (setDistance 0 (cy * canvasWidth_ + cx) (setPixel across canvasWidth_ color ( cx, cy ) start))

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
            if Set.member ("Picture " ++ String.fromInt n) taken then
                find (n + 1)

            else
                "Picture " ++ String.fromInt n
    in
    find 1


{-| Keeps the canvas as a picture. Only the chunks no other canvas has add to the Model's size.
-}
save : Model -> Model
save model =
    { model
        | saved = { name = nextName model.saved, canvas = model.canvas } :: model.saved
        , picking = True
        , stroke = Nothing
        , panning = False
    }


{-| Makes a saved picture the canvas, which can be undone.
-}
openSaved : String -> Model -> Model
openSaved name model =
    case List.filter (\saved -> saved.name == name) model.saved of
        saved :: _ ->
            let
                remembered =
                    remember model
            in
            panBy ( 0, 0 ) { remembered | canvas = saved.canvas, picking = False, stroke = Nothing, panning = False }
                |> prune

        [] ->
            model


{-| Opens a sprite of the texture atlas, at a UI scale (1 or 2), as the canvas.
-}
openSprite : Int -> Sprites.Name -> Model -> Model
openSprite scale name model =
    let
        picture =
            SpritePictures.get scale name
    in
    openPicture picture.width
        picture.height
        (Array.initialize (picture.width * picture.height)
            (\i -> String.slice (i * 8) (i * 8 + 8) picture.rgba |> Hex.fromString |> Result.withDefault 0)
        )
        model


{-| Opens a picture (`pixels` are 0xRRGGBBAA, row by row) as the canvas, which can be undone,
at its top left corner. The canvas keeps its size if the picture fits, and else is the
smallest of the `sizes` it fits (or the biggest, which cuts the picture). Around the picture
it is white; the picture's own transparent pixels stay transparent.
-}
openPicture : Int -> Int -> Array Int -> Model -> Model
openPicture width height pixels model =
    let
        needAcross =
            (width + chunkSize - 1) // chunkSize

        needDown =
            (height + chunkSize - 1) // chunkSize

        ( across, down ) =
            if needAcross <= model.canvas.across && needDown <= chunksDown model.canvas then
                ( model.canvas.across, chunksDown model.canvas )

            else
                List.filter (\( a, d ) -> needAcross <= a && needDown <= d) sizes
                    |> List.head
                    |> Maybe.withDefault ( model.canvas.across, chunksDown model.canvas )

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
    panBy ( 0, 0 )
        { remembered
            | canvas = { across = across, chunks = Array.map .hash chunks }
            , pixels = Array.foldl (\chunk dict -> Dict.insert chunk.hash chunk.pixels dict) remembered.pixels chunks
            , picking = False
            , stroke = Nothing
            , panning = False
        }
        |> prune



-- CLICKS


onClick : Paint.Types.UiId -> Model -> Model
onClick id model =
    case id of
        Paint.Types.OpenButton ->
            { model | isOpen = not model.isOpen, stroke = Nothing, panning = False }

        Paint.Types.CloseButton ->
            { model | isOpen = False, stroke = Nothing, panning = False }

        Paint.Types.SaveButton ->
            save model

        Paint.Types.LoadButton ->
            { model | picking = not model.picking, stroke = Nothing, panning = False }

        Paint.Types.PicturesViewport ->
            model

        Paint.Types.SavedButton name ->
            openSaved name model

        Paint.Types.DeleteButton name ->
            prune { model | saved = List.filter (\saved -> saved.name /= name) model.saved }

        Paint.Types.SpriteButton name scale ->
            openSprite scale name model

        Paint.Types.UndoButton ->
            undo model

        Paint.Types.RedoButton ->
            redo model

        Paint.Types.ClearButton ->
            let
                remembered =
                    remember model
            in
            prune { remembered | canvas = blank model.canvas.across (chunksDown model.canvas) }

        Paint.Types.SizeButton across down ->
            let
                remembered =
                    remember model
            in
            panBy ( 0, 0 )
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
                    { model | color = color }

                [] ->
                    model

        Paint.Types.BrushButton radius ->
            { model | brush = radius }

        Paint.Types.ToolButton tool ->
            { model | tool = tool }



-- VIEW


view : Model -> Element UiId
view model =
    let
        width =
            Units.ui boxWidth

        title =
            Ui.leftAndRight width
                (Ui.text "Paint")
                (Ui.row 4
                    [ Ui.button { id = Paint Paint.Types.SaveButton, pad = Ui.paddingXY 8 0 } (Ui.text "Save")
                    , Ui.selectableButton { id = Paint Paint.Types.LoadButton, pad = Ui.paddingXY 8 0 } model.picking (Ui.text "Load")
                    , Ui.button { id = Paint Paint.Types.UndoButton, pad = Ui.paddingXY 8 0 } (Ui.text "Undo")
                    , Ui.button { id = Paint Paint.Types.RedoButton, pad = Ui.paddingXY 8 0 } (Ui.text "Redo")
                    , Ui.button { id = Paint Paint.Types.ClearButton, pad = Ui.paddingXY 8 0 } (Ui.text "Clear")
                    , Ui.button { id = Paint Paint.Types.CloseButton, pad = Ui.paddingXY 6 0 } (Ui.text "×")
                    ]
                )

        tools =
            Ui.leftAndRight width
                (Ui.row 4 (List.indexedMap (colorButton model) Color.paintPalette))
                (Ui.row 4 (List.map (toolButton model) [ ( Paint.Types.Pen, "Pen" ), ( Paint.Types.Fill, "Fill" ) ] ++ List.map (brushButton model) brushes))

        sizeRow =
            Ui.row 4
                (Ui.text "Canvas size"
                    :: List.map (sizeButton model) sizes
                )

        canvas =
            Ui.elWithId (Paint Paint.Types.Canvas)
                { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
                (Ui.quads
                    { size = Coord.xy boxWidth boxHeight
                    , triangles =
                        Sprite.rectangle Color.fillColor3 { topLeft = Coord.origin, bottomRight = Coord.xy boxWidth boxHeight } Coord.origin (Coord.xy boxWidth boxHeight)
                            ++ (Sprite.image (canvasImage model)
                                    |> Sprite.scaleAndMove model.zoom model.offset
                                    |> Sprite.clipTo { left = 0, top = 0, right = toFloat boxWidth, bottom = toFloat boxHeight }
                                    |> Sprite.sampled
                                        (if model.zoom >= 2 then
                                            Sprite.Nearest

                                         else
                                            Sprite.Linear
                                        )
                               )
                    }
                )
    in
    Ui.el
        { pad = Ui.paddingXY 8 8, style = Ui.windowBorderAndFill }
        (Ui.column 6
            [ title
            , tools
            , sizeRow
            , if model.picking then
                picker model

              else
                canvas
            ]
        )


{-| What Load shows in the canvas' place, as big: the saved pictures and the sprites.
-}
picker : Model -> Element UiId
picker model =
    let
        width =
            Units.ui boxWidth

        saved =
            if List.isEmpty model.saved then
                [ Ui.text "None yet: Save keeps the canvas here" ]

            else
                List.map
                    (\picture ->
                        Ui.leftAndRight width
                            (Ui.button { id = Paint (Paint.Types.SavedButton picture.name), pad = Ui.paddingXY 8 3 } (Ui.text picture.name))
                            (Ui.button { id = Paint (Paint.Types.DeleteButton picture.name), pad = Ui.paddingXY 8 3 } (Ui.text "Delete"))
                    )
                    model.saved

        sprite ( name, title ) =
            Ui.leftAndRight width
                (Ui.text title)
                (Ui.row 4
                    [ Ui.button { id = Paint (Paint.Types.SpriteButton name 1), pad = Ui.paddingXY 8 3 } (Ui.text "1x")
                    , Ui.button { id = Paint (Paint.Types.SpriteButton name 2), pad = Ui.paddingXY 8 3 } (Ui.text "2x")
                    ]
                )
    in
    Ui.viewport
        { id = Paint Paint.Types.PicturesViewport, viewportHeight = Units.ui boxHeight }
        (Ui.column 4
            (Ui.text "Saved pictures"
                :: saved
                ++ Ui.text "Sprites of the texture atlas"
                :: List.map sprite SpritePictures.all
            )
        )


sizeButton : Model -> ( Int, Int ) -> Element UiId
sizeButton model ( across, down ) =
    Ui.selectableButton { id = Paint (Paint.Types.SizeButton across down), pad = Ui.paddingXY 6 3 }
        (across == model.canvas.across && down == chunksDown model.canvas)
        (Ui.text (String.fromInt (across * chunkSize) ++ " × " ++ String.fromInt (down * chunkSize)))


toolButton : Model -> ( Paint.Types.Tool, String ) -> Element UiId
toolButton model ( tool, name ) =
    Ui.selectableButton { id = Paint (Paint.Types.ToolButton tool), pad = Ui.paddingXY 6 3 }
        (tool == model.tool)
        (Ui.text name)


swatchSize : Int
swatchSize =
    20


colorButton : Model -> Int -> Color -> Element UiId
colorButton model index color =
    let
        s =
            toFloat swatchSize
    in
    Ui.selectableButton { id = Paint (Paint.Types.ColorButton index), pad = Ui.paddingXY 3 3 }
        (color == model.color)
        (Ui.quads
            { size = Coord.xy swatchSize swatchSize
            , triangles =
                [ Sprite.triangle color ( 0, 0 ) ( s, 0 ) ( s, s )
                , Sprite.triangle color ( 0, 0 ) ( s, s ) ( 0, s )
                ]
            }
        )


{-| A brush, shown as a dot its size (up to what fits).
-}
brushButton : Model -> Int -> Element UiId
brushButton model radius =
    let
        s =
            toFloat swatchSize
    in
    Ui.selectableButton { id = Paint (Paint.Types.BrushButton radius), pad = Ui.paddingXY 3 3 }
        (radius == model.brush)
        (Ui.quads
            { size = Coord.xy swatchSize swatchSize
            , triangles = Sprite.circle Color.textColor 1 ( s / 2, s / 2 ) (min (s / 2) (toFloat radius + 0.5))
            }
        )


{-| The window's size, worked out once.
-}
appSize : App.Limits
appSize =
    App.fixed (Ui.size (view init))
