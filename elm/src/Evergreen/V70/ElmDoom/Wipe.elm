module Evergreen.V70.ElmDoom.Wipe exposing (..)

{-| The screen melt between game states (f\_wipe.c's wipe\_Melt: wipe\_initMelt,
wipe\_doMelt, wipe\_exitMelt).

The screen is cut into 160 columns two pixels wide. Each column waits a few steps
(how many is random, but close to its neighbour's), then slides down, faster and
faster up to 8 rows a step, uncovering the new screen above it.

    ( melt, rng ) =
        Wipe.start world.rng oldScreen newScreen

    ( screen, melt2, done ) =
        Wipe.step 2 oldScreen melt

D\_Display starts with the old screen on display and calls `step` once per frame;
the first frame's step is 2 tics long, the others 1 (see `ElmDoom.Shell`).

@docs Melt, start, step

-}

import Array exposing (Array)
import Evergreen.V70.ElmDoom.Random as Random exposing (Rng)
import Evergreen.V70.ElmDoom.Video as Video exposing (Framebuffer)
import Evergreen.V70.ElmDoom.Video.Internal as VI


{-| A melt under way: the screens it goes from and to, and how far down each column
is (below 0: not moving yet).
-}
type Melt
    = Melt
        { from : Framebuffer
        , to : Framebuffer
        , ys : Array Int
        }
