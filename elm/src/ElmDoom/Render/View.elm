module ElmDoom.Render.View exposing (Options, render, window, drawBorder, backScreen, drawBorderFrom, statusBarSides, skyTexture)

{-| The 3D view (r\_main.c's R\_RenderPlayerView with r\_bsp.c, r\_segs.c, r\_plane.c,
r\_things.c, r\_draw.c, r\_sky.c), drawn into the framebuffer exactly as the original
draws it, and the view window and its border (R\_SetViewSize, R\_FillBackScreen,
R\_DrawViewBorder).

The original writes straight into the screen as it walks the BSP tree. Here the walk
(`ElmDoom.Render.Walk`) collects, for every screen column, what is written to it, in the
order the original writes it; the columns are then put together and the framebuffer
gets them in one go. Pixels the view doesn't cover keep what the framebuffer had,
as they would in the original's `screens[0]` (the "hall of mirrors").

@docs Options, render, window, drawBorder, backScreen, drawBorderFrom, statusBarSides, skyTexture

-}

import Array exposing (Array)
import ElmDoom.Data exposing (Data)
import ElmDoom.Defs exposing (GameMode(..))
import ElmDoom.Level exposing (LineId)
import ElmDoom.Play.Env exposing (Env)
import ElmDoom.Render.Compose as Compose
import ElmDoom.Render.Data exposing (RenderData)
import ElmDoom.Render.Internal as Internal exposing (RenderData(..))
import ElmDoom.Render.Walk as Walk
import ElmDoom.Video as Video exposing (Framebuffer)
import ElmDoom.Video.Internal as VI
import ElmDoom.World exposing (World)


{-| The view settings: `screenblocks` 3 to 11 (10: full width above the status bar,
11: the whole screen), `detailshift` 0 (high) or 1 (low detail), and the player whose
eyes it is, and `skytexture`, the sky G\_InitNew chose (`skyTexture`) when the
game was started or loaded: the DOS v1.9 executables keep it for every level after
(Doom II's sky "never changes"). `screenWidth` is the framebuffer's: 320, or more to
show more at the sides.
-}
type alias Options =
    { screenblocks : Int
    , detailshift : Int
    , player : Int
    , skytexture : Int
    , screenWidth : Int
    }


{-| G\_InitNew's `skytexture` for a game started at an episode and map: SKY1 to SKY4
by episode, or in Doom II SKY1 below MAP12, SKY2 below MAP21, else SKY3 (texture
numbers, 0 if the WAD lacks the texture).
-}
skyTexture : Data -> Int -> Int -> Int
skyTexture data episode map =
    let
        name =
            if data.gameMode == Commercial then
                if map < 12 then
                    "SKY1"

                else if map < 21 then
                    "SKY2"

                else
                    "SKY3"

            else
                "SKY" ++ String.fromInt (clamp 1 4 episode)
    in
    ElmDoom.Data.textureNumForName name data


{-| R\_RenderPlayerView: draw the view into its window. Also gives the lines it drew
walls for (R\_StoreWallRange sets their ML\_MAPPED, for the automap), and the
`RenderData` to draw the next frame with: it has the lumps this frame read, the
view-size tables, and what the original keeps between frames (`fuzzpos`, the plane
row caches).

Draws nothing if the player has no body.

-}
render : RenderData -> Env -> World -> Options -> Framebuffer -> ( Framebuffer, List LineId, RenderData )
render renderData env world options fb =
    case Walk.walk renderData env world options of
        Nothing ->
            ( fb, [], renderData )

        Just frame ->
            ( Compose.apply frame.fuzzmap frame.columns fb, frame.mapped, frame.renderData )


{-| The view window for a screenblocks setting (R\_ExecuteSetViewSize and
R\_InitBuffer) on a screen `screenWidth` wide: where it is and how big. x counts from
the left edge of the 320 columns in the middle, as 2D drawing does, so it is under 0
for a window that is wider than those. Low detail doesn't change it.
-}
window : Int -> Int -> { x : Int, y : Int, width : Int, height : Int }
window screenWidth blocks =
    let
        ( originalWidth, h ) =
            if blocks >= 11 then
                ( 320, 200 )

            else
                ( blocks * 32, (blocks * 168 // 10) // 8 * 8 )

        -- As `Internal.viewSize` has it.
        w =
            if originalWidth == 320 then
                screenWidth

            else
                originalWidth
    in
    { x = (320 - w) // 2
    , y =
        if originalWidth == 320 then
            0

        else
            (200 - 32 - h) // 2
    , width = w
    , height = h
    }


{-| R\_FillBackScreen and R\_DrawViewBorder for a reduced view: the flat and bevel
patches around the window (`drawBorderFrom` with `backScreen`).
-}
drawBorder : RenderData -> Int -> Framebuffer -> Framebuffer
drawBorder renderData blocks fb =
    case backScreen renderData (Video.screenWidth fb) blocks of
        Just back ->
            drawBorderFrom blocks back fb

        Nothing ->
            fb


{-| R\_FillBackScreen: `screens[1]` for a view size, the flat (FLOOR7\_2, GRNROCK in
Doom II) tiled over the 168 rows above the status bar with the bevel around the
window; Nothing for a full-width view (which has no border). On a screen wider than
320 the flat covers all 200 rows, as it also shows beside the status bar
(`statusBarSides`), and there is one for every view size. It only depends on the WAD,
the view size and the screen's width, so a host of frames can keep it.
-}
backScreen : RenderData -> Int -> Int -> Maybe Framebuffer
backScreen (RenderData static _) screenWidth blocks =
    let
        win =
            window screenWidth blocks
    in
    if win.width == screenWidth && screenWidth == 320 then
        Nothing

    else
        let
            lump name =
                static.borderPatches
                    |> List.filter (\( n, _ ) -> n == name)
                    |> List.head
                    |> Maybe.andThen Tuple.second
                    |> Maybe.andThen (\l -> Internal.lumpBytes static l)

            patch name =
                lump name |> Maybe.andThen Video.patch

            flat =
                static.backFlat
                    |> Maybe.andThen (Internal.lumpBytes static)

            black =
                Video.resize screenWidth (Video.blank 0)

            back0 =
                case flat of
                    Just f ->
                        Video.tileFlat
                            ((320 - screenWidth) // 2)
                            0
                            screenWidth
                            (if screenWidth == 320 then
                                168

                             else
                                200
                            )
                            f
                            black

                    Nothing ->
                        black

            draw name xs ys b =
                case patch name of
                    Just p ->
                        List.foldl
                            (\( x, y ) acc -> Video.drawPatch x y p acc)
                            b
                            (List.concatMap (\x -> List.map (\y -> ( x, y )) ys) xs)

                    Nothing ->
                        b

            steps from to =
                List.range 0 ((to - from - 1) // 8) |> List.map (\i -> from + 8 * i)

            bevel back =
                back
                    |> draw "BRDR_T" (steps 0 win.width |> List.map ((+) win.x)) [ win.y - 8 ]
                    |> draw "BRDR_B" (steps 0 win.width |> List.map ((+) win.x)) [ win.y + win.height ]
                    |> draw "BRDR_L" [ win.x - 8 ] (steps 0 win.height |> List.map ((+) win.y))
                    |> draw "BRDR_R" [ win.x + win.width ] (steps 0 win.height |> List.map ((+) win.y))
                    |> draw "BRDR_TL" [ win.x - 8 ] [ win.y - 8 ]
                    |> draw "BRDR_TR" [ win.x + win.width ] [ win.y - 8 ]
                    |> draw "BRDR_BL" [ win.x - 8 ] [ win.y + win.height ]
                    |> draw "BRDR_BR" [ win.x + win.width ] [ win.y + win.height ]
        in
        Just
            (if win.width == screenWidth then
                back0

             else
                bevel back0
            )


{-| The flat of `backScreen` beside the status bar, on a screen wider than it.
-}
statusBarSides : Framebuffer -> Framebuffer -> Framebuffer
statusBarSides back fb =
    let
        side =
            Video.margin fb
    in
    if side == 0 then
        fb

    else
        fb
            |> Video.copyRect -side 168 side 32 back -side 168
            |> Video.copyRect 320 168 side 32 back 320 168


{-| R\_DrawViewBorder: copy every pixel of the back screen (`backScreen`) in the 168
rows above the status bar outside the view window onto the screen (its R\_VideoErase
calls cover exactly those), a column at a time.
-}
drawBorderFrom : Int -> Framebuffer -> Framebuffer -> Framebuffer
drawBorderFrom blocks (VI.Framebuffer backCols) (VI.Framebuffer cols) =
    let
        screenWidth =
            Array.length cols

        win =
            window screenWidth blocks

        -- The window's columns of the screen.
        left =
            win.x + VI.margin cols

        below =
            win.y + win.height
    in
    if win.width == screenWidth then
        VI.Framebuffer cols

    else
        VI.Framebuffer
            (Array.indexedMap
                (\x col ->
                    case Array.get x backCols of
                        Just backCol ->
                            if x < left || x >= left + win.width then
                                VI.splice 0 168 (Array.slice 0 168 backCol) col

                            else
                                col
                                    |> VI.splice 0 win.y (Array.slice 0 win.y backCol)
                                    |> VI.splice below 168 (Array.slice below 168 backCol)

                        Nothing ->
                            col
                )
                cols
            )
