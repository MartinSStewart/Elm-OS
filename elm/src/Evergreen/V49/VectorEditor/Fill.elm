module Evergreen.V49.VectorEditor.Fill exposing (..)

{-| Filling closed shapes with flat triangles, which is all the renderer draws.

A point is inside the shape if a line from it to infinity crosses the outline an odd number
of times (even-odd), so where the outline overlaps itself an even number of times (or
loops round a hole) it's left empty.

The method: cut the plane into horizontal slabs at every y where the outline has a corner.
Inside one slab no two edges can cross (unless the outline crosses itself there, which
only misplaces some pixels of that slab), so the edges that span it, sorted from left to
right, alternate between entering and leaving the shape, and each entering and leaving
pair bounds a trapezoid of two triangles.

-}


type alias Point =
    { x : Float, y : Float }
