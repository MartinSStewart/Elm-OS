module PictureZoom exposing
    ( Effect(..)
    , Leaving
    , Model
    , Placement
    , State(..)
    , Zoom
    , closeIn
    , dragged
    , gotDecoded
    , gotHttpRequest
    , holding
    , init
    , maxSize
    , onFrame
    , open
    , press
    , release
    , scrolledBy
    , view
    , wheel
    , zoomedIn
    )

{-| A web picture over an app's window, the page behind it dimmed: opened by a click on the
picture (SavedPictures.saveable). One at a time, as a big
picture takes much of the texture atlas.

It is moved and zoomed as the Media viewer's pictures are (PanZoom.elm). A press beside it or
Escape closes it, and so does moving it off the window: when the edge it trails comes close to
the far side, it flies off and the dimming fades.

The app shows its pictures shrunk, so the file is fetched again (the full-size one, where it is
known where that is) and decoded bigger.

-}

import Bytes exposing (Bytes)
import Color
import Coord exposing (Coord)
import LargeData exposing (LargeData)
import PanZoom
import SavedPictures
import Sprite
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Picture


type alias Model =
    { zoom : Maybe Zoom

    -- How many have been opened, so that an answer for a closed one is told apart.
    , count : Int
    }


{-| `address` is the one the app shows the picture from.
-}
type alias Zoom =
    { app : UiId.App
    , number : Int
    , address : String
    , description : String
    , state : State

    -- Nothing while it has not been moved or zoomed: it fits the window, whatever its size.
    , placement : Maybe Placement
    , dragging : Bool
    , leaving : Maybe Leaving
    }


{-| Where the picture is in the window (PanZoom.View).
-}
type alias Placement =
    { zoom : Float, offset : ( Float, Float ) }


{-| Flying off the window: for how long, in milliseconds, and how far it goes.
-}
type alias Leaving =
    { elapsed : Float, by : ( Float, Float ) }


type State
    = -- The file at this address is on its way.
      Fetching String
    | -- It came from this address, and a worker is decoding it.
      Decoding String
    | Shown (LargeData WebViewer.Picture.Picture)
    | Failed


{-| What Main does for it, with the zoom's number: fetch an address, or have a worker decode a
file to at most `maxSize` pixels across and down.
-}
type Effect
    = Fetch Int String
    | Decode Int (LargeData Bytes)


init : Model
init =
    { zoom = Nothing, count = 0 }


{-| The most pixels across and down a picture is decoded to, so that the usual 1920 wide one is
whole. A square one then takes 3600 of the texture atlas's 4096 chunks (Image.elm), which leaves
few for the other windows' pictures while it is zoomed.
-}
maxSize : Int
maxSize =
    1920


{-| A click on a picture in an app's window.
-}
open : UiId.App -> { address : String, description : String } -> Model -> ( Model, List Effect )
open app { address, description } model =
    let
        from : String
        from =
            SavedPictures.fullSizeAddress address |> Maybe.withDefault address
    in
    ( { zoom =
            Just
                { app = app
                , number = model.count
                , address = address
                , description = description
                , state = Fetching from
                , placement = Nothing
                , dragging = False
                , leaving = Nothing
                }
      , count = model.count + 1
      }
    , [ Fetch model.count from ]
    )


{-| The zoomed picture over an app's window, flying off or not: what is drawn there.
-}
zoomedIn : UiId.App -> Model -> Maybe Zoom
zoomedIn app model =
    case model.zoom of
        Just zoom ->
            if zoom.app == app then
                Just zoom

            else
                Nothing

        Nothing ->
            Nothing


{-| Whether the mouse and the keys over an app's window are the picture's. Not once it is leaving.
-}
holding : UiId.App -> Model -> Bool
holding app model =
    case zoomedIn app model of
        Just zoom ->
            zoom.leaving == Nothing

        Nothing ->
            False


{-| Closes the zoomed picture if it is over this app's window.
-}
closeIn : UiId.App -> Model -> Model
closeIn app model =
    case zoomedIn app model of
        Just _ ->
            { model | zoom = Nothing }

        Nothing ->
            model


gotHttpRequest : Int -> Result x { a | status : Int, body : LargeData Bytes } -> Model -> ( Model, List Effect )
gotHttpRequest number result model =
    case current number model of
        Just zoom ->
            case zoom.state of
                Fetching address ->
                    case result of
                        Ok response ->
                            if response.status >= 200 && response.status < 300 then
                                ( setState zoom (Decoding address) model, [ Decode number response.body ] )

                            else
                                failed zoom address model

                        Err _ ->
                            failed zoom address model

                Decoding _ ->
                    ( model, [] )

                Shown _ ->
                    ( model, [] )

                Failed ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


gotDecoded : Int -> Result String WebViewer.Picture.Picture -> Model -> ( Model, List Effect )
gotDecoded number result model =
    case current number model of
        Just zoom ->
            case zoom.state of
                Decoding address ->
                    case result of
                        Ok picture ->
                            ( setState zoom (Shown (LargeData.set picture)) model, [] )

                        Err _ ->
                            failed zoom address model

                Fetching _ ->
                    ( model, [] )

                Shown _ ->
                    ( model, [] )

                Failed ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


{-| What is at this address can't be shown: tries the picture the app shows, unless that was it.
-}
failed : Zoom -> String -> Model -> ( Model, List Effect )
failed zoom address model =
    if address == zoom.address then
        ( setState zoom Failed model, [] )

    else
        ( setState zoom (Fetching zoom.address) model, [ Fetch zoom.number zoom.address ] )


current : Int -> Model -> Maybe Zoom
current number model =
    case model.zoom of
        Just zoom ->
            if zoom.number == number then
                Just zoom

            else
                Nothing

        Nothing ->
            Nothing


setState : Zoom -> State -> Model -> Model
setState zoom state model =
    { model | zoom = Just { zoom | state = state } }



-- MOVING AND ZOOMING. `window` is the size of the app's window, and points are from its top left.


{-| The left button went down: holds the picture, or closes it if that was beside it.
-}
press : Coord units -> Coord units -> Model -> Model
press window mouse model =
    case model.zoom of
        Just zoom ->
            let
                ( x, y ) =
                    toFloats mouse

                onPicture : Bool
                onPicture =
                    case shown window zoom of
                        Just ( picture, placement ) ->
                            let
                                ( left, top ) =
                                    placement.offset
                            in
                            (x >= left)
                                && (x < left + toFloat picture.width * placement.zoom)
                                && (y >= top)
                                && (y < top + toFloat picture.height * placement.zoom)

                        Nothing ->
                            False
            in
            if onPicture then
                { model | zoom = Just { zoom | dragging = True } }

            else
                { model | zoom = Nothing }

        Nothing ->
            model


release : Model -> Model
release model =
    { model | zoom = Maybe.map (\zoom -> { zoom | dragging = False }) model.zoom }


{-| The mouse moved by this much: the picture goes with it, if it is held.
-}
dragged : Coord units -> Coord units -> Model -> Model
dragged window by model =
    case model.zoom of
        Just zoom ->
            if zoom.dragging then
                { model | zoom = Just (pan window (toFloats by) zoom) }

            else
                model

        Nothing ->
            model


wheel : Coord units -> Coord units -> Int -> Model -> Model
wheel window mouse clicks model =
    place window (\limits placement -> PanZoom.wheel limits (toFloats mouse) clicks placement) model


{-| Two fingers on the touchpad moved by this much, or pinched by this factor (PanZoom.scrolled).
-}
scrolledBy : Coord units -> Coord units -> ( Float, Float ) -> Float -> Model -> Model
scrolledBy window mouse ( dx, dy ) pinch model =
    case model.zoom of
        Just zoom ->
            if pinch /= 1 then
                place window (\limits placement -> PanZoom.zoomAbout limits (toFloats mouse) pinch placement) model

            else
                { model | zoom = Just (pan window ( -dx, -dy ) zoom) }

        Nothing ->
            model


place : Coord units -> (PanZoom.Limits -> Placement -> Placement) -> Model -> Model
place window change model =
    case model.zoom of
        Just zoom ->
            case shown window zoom of
                Just ( picture, placement ) ->
                    let
                        limits : PanZoom.Limits
                        limits =
                            { min = (fitted window picture).zoom / 4, max = 16 }
                    in
                    { model | zoom = Just { zoom | placement = Just (change limits placement) } }

                Nothing ->
                    model

        Nothing ->
            model


{-| Moves the picture, and sends it off if that took the edge it trails close to the far side of
the window.
-}
pan : Coord units -> ( Float, Float ) -> Zoom -> Zoom
pan window ( dx, dy ) zoom =
    case shown window zoom of
        Just ( picture, placement ) ->
            let
                next : Placement
                next =
                    PanZoom.moved ( dx, dy ) placement

                ( width, height ) =
                    toFloats window

                ( left, top ) =
                    next.offset

                right : Float
                right =
                    left + toFloat picture.width * next.zoom

                bottom : Float
                bottom =
                    top + toFloat picture.height * next.zoom

                leave : Maybe ( Float, Float )
                leave =
                    if dx > 0 && left > width * (1 - nearEdge) then
                        Just ( width - left, 0 )

                    else if dx < 0 && right < width * nearEdge then
                        Just ( -right, 0 )

                    else if dy > 0 && top > height * (1 - nearEdge) then
                        Just ( 0, height - top )

                    else if dy < 0 && bottom < height * nearEdge then
                        Just ( 0, -bottom )

                    else
                        Nothing
            in
            case leave of
                Just by ->
                    { zoom | placement = Just next, dragging = False, leaving = Just { elapsed = 0, by = by } }

                Nothing ->
                    { zoom | placement = Just next }

        Nothing ->
            zoom


{-| How close to the far side, as a part of the window, the trailing edge is when it goes.
-}
nearEdge : Float
nearEdge =
    1 / 6


{-| How long the picture takes to fly off, in milliseconds.
-}
leaveDuration : Float
leaveDuration =
    200


{-| A frame, this many milliseconds after the last.
-}
onFrame : Float -> Model -> Model
onFrame elapsed model =
    case model.zoom of
        Just zoom ->
            case zoom.leaving of
                Just leaving ->
                    if leaving.elapsed + elapsed >= leaveDuration then
                        { model | zoom = Nothing }

                    else
                        { model
                            | zoom = Just { zoom | leaving = Just { leaving | elapsed = leaving.elapsed + elapsed } }
                        }

                Nothing ->
                    model

        Nothing ->
            model


{-| The decoded picture and where it is, not counting its flying off.
-}
shown : Coord units -> Zoom -> Maybe ( WebViewer.Picture.Picture, Placement )
shown window zoom =
    case zoom.state of
        Shown data ->
            let
                picture : WebViewer.Picture.Picture
                picture =
                    LargeData.get data
            in
            Just
                ( picture
                , case zoom.placement of
                    Just placement ->
                        placement

                    Nothing ->
                        fitted window picture
                )

        Fetching _ ->
            Nothing

        Decoding _ ->
            Nothing

        Failed ->
            Nothing


{-| The whole picture in the middle of the window, with room around it to press beside it.
-}
fitted : Coord units -> WebViewer.Picture.Picture -> Placement
fitted window picture =
    let
        margin : Float
        margin =
            32

        ( width, height ) =
            toFloats window

        inside : Placement
        inside =
            PanZoom.fit
                { min = 0, max = 16 }
                ( width - 2 * margin, height - 2 * margin )
                ( toFloat picture.width, toFloat picture.height )
                { zoom = 1, offset = ( 0, 0 ) }
    in
    PanZoom.moved ( margin, margin ) inside


toFloats : Coord units -> ( Float, Float )
toFloats coord =
    Coord.toTuple coord |> Tuple.mapBoth toFloat toFloat



-- VIEW


{-| What goes over the app's window, which it covers: the dimming, and the picture on it.
`uiScale` is device pixels to a UI pixel.
-}
view : Float -> Coord Units.UiPixels -> Zoom -> Ui.Element UiId
view uiScale window zoom =
    let
        -- From 0 to 1 as it flies off.
        gone : Float
        gone =
            case zoom.leaving of
                Just leaving ->
                    clamp 0 1 (leaving.elapsed / leaveDuration)

                Nothing ->
                    0

        content : Ui.Element UiId
        content =
            case shown window zoom of
                Just ( picture, placement ) ->
                    let
                        by : ( Float, Float )
                        by =
                            case zoom.leaving of
                                Just leaving ->
                                    leaving.by

                                Nothing ->
                                    ( 0, 0 )
                    in
                    pictureElement
                        uiScale
                        window
                        picture
                        (PanZoom.moved (Tuple.mapBoth (\x -> x * gone * gone) (\y -> y * gone * gone) by) placement)

                Nothing ->
                    Ui.center { size = window }
                        (Ui.text
                            (case zoom.state of
                                Failed ->
                                    "This picture couldn't be loaded."

                                Fetching _ ->
                                    "Loading picture..."

                                Decoding _ ->
                                    "Loading picture..."

                                Shown _ ->
                                    ""
                            )
                        )
    in
    Ui.el
        { pad = Ui.padXY 0 0, style = Ui.FillOnly (Color.rgba255 0 0 0 (round (180 * (1 - gone)))) }
        content
        |> Ui.elWithId UiId.PictureZoomOverlay { pad = Ui.padXY 0 0, style = Ui.NoBorderOrFill }


{-| The part of the picture in the window.
-}
pictureElement : Float -> Coord Units.UiPixels -> WebViewer.Picture.Picture -> Placement -> Ui.Element UiId
pictureElement uiScale window picture { zoom, offset } =
    let
        ( width, height ) =
            toFloats window

        ( left, top ) =
            offset
    in
    Ui.triangles
        { size = window
        , triangles =
            Sprite.imagePart
                { left = -left / zoom
                , top = -top / zoom
                , right = (width - left) / zoom
                , bottom = (height - top) / zoom
                }
                picture.image
                |> Sprite.scaleAndMove zoom offset
                |> Sprite.clipTo
                    { left = max 0 left
                    , top = max 0 top
                    , right = min width (left + toFloat picture.width * zoom)
                    , bottom = min height (top + toFloat picture.height * zoom)
                    }
                |> Sprite.sampled
                    -- As the Media viewer: sharp squares from twice the picture's own size.
                    (if zoom * uiScale >= 2 || zoom * uiScale == 1 then
                        Sprite.Nearest

                     else
                        Sprite.Linear
                    )
        }
