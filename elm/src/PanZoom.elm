module PanZoom exposing (Limits, View, fit, moved, scrolled, step, wheel, zoomAbout)

{-| A picture that can be moved around and zoomed in an area, as the Media viewer and a zoomed
web picture (PictureZoom.elm) do: `offset` is where its top left corner is from the area's, in
UI pixels, and `zoom` how many of them its own unit (a pixel of it) takes.
-}


type alias View a =
    { a | zoom : Float, offset : ( Float, Float ) }


{-| How far out and in `zoom` can go.
-}
type alias Limits =
    { min : Float, max : Float }


{-| How much each wheel click, or press of a zoom button, zooms.
-}
step : Float
step =
    1.25


{-| Zooms by a factor with the given point of the area staying where it is on the picture.
-}
zoomAbout : Limits -> ( Float, Float ) -> Float -> View a -> View a
zoomAbout limits ( x, y ) factor view =
    let
        zoom : Float
        zoom =
            clamp limits.min limits.max (view.zoom * factor)

        k : Float
        k =
            zoom / view.zoom

        ( offsetX, offsetY ) =
            view.offset
    in
    { view
        | zoom = zoom
        , offset = ( toFloat (round (x - (x - offsetX) * k)), toFloat (round (y - (y - offsetY) * k)) )
    }


{-| The picture moved by this much.
-}
moved : ( Float, Float ) -> View a -> View a
moved ( dx, dy ) view =
    { view | offset = Tuple.mapBoth (\x -> x + dx) (\y -> y + dy) view.offset }


{-| The wheel turned with the mouse at a point of the area: zooms in for clicks up (positive).
-}
wheel : Limits -> ( Float, Float ) -> Int -> View a -> View a
wheel limits mouse clicks view =
    zoomAbout limits mouse (step ^ toFloat clicks) view


{-| Two fingers on the touchpad moved by this many UI pixels across and down, or they pinched by
this factor (see HostMessage.Gesture): moves the picture the other way, as a viewport's content
goes, or zooms it about the mouse.
-}
scrolled : Limits -> ( Float, Float ) -> ( Float, Float ) -> Float -> View a -> View a
scrolled limits mouse ( dx, dy ) pinch view =
    if pinch /= 1 then
        zoomAbout limits mouse pinch view

    else
        moved ( -dx, -dy ) view


{-| Zooms to the whole of a picture of this size, in the middle of an area of this size.
-}
fit : Limits -> ( Float, Float ) -> ( Float, Float ) -> View a -> View a
fit limits ( areaWidth, areaHeight ) ( width, height ) view =
    let
        zoom : Float
        zoom =
            clamp limits.min limits.max (min (areaWidth / max 1 width) (areaHeight / max 1 height))
    in
    { view
        | zoom = zoom
        , offset =
            ( toFloat (round ((areaWidth - width * zoom) / 2))
            , toFloat (round ((areaHeight - height * zoom) / 2))
            )
    }
