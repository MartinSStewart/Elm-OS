module WorldMap exposing
    ( Effect(..)
    , Marker
    , Model
    , OutMsg(..)
    , RequestId(..)
    , Search(..)
    , Tile
    , TileId
    , TileState(..)
    , audio
    , dragBy
    , endDrag
    , fetchTiles
    , gotHttpRequest
    , gotTile
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , requestIdToString
    , scrolledBy
    , showPicture
    , startDrag
    , stringToRequestId
    , textInputStyle
    , view
    , wheel
    , windowSizes
    )

{-| The World map app: OpenStreetMap's map, which drags and zooms, and a search for places
(Map/Api.elm has the servers and what they ask of those who use them).

The place looked at is kept as `x` and `y`, fractions of the way across the world's Web
Mercator square. At a zoom level the square is `256 * 2 ^ zoom` pixels wide, cut into
tiles of 256, a pixel of which is drawn as a UI pixel.

`fetchTiles` runs after every message while the window is open (Main.update), so whatever
moved the map, the tiles in sight that aren't there get asked for, two at a time.

-}

import App
import Array
import Bytes exposing (Bytes)
import Color
import Coord exposing (Coord)
import Effect
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import SeqDict exposing (SeqDict)
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Picture
import WorldMap.Api
import WorldMap.Types


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { x : Float
    , y : Float
    , zoom : Int

    -- Scrolling on the touchpad that hasn't added up to a zoom level yet.
    , zoomScrolled : Float
    , dragging : Bool
    , tiles : SeqDict TileId Tile

    -- When OpenStreetMap last refused a tile (status 403 or 429).
    , refused : Maybe Int
    , typed : String
    , search : Search
    , searches : Int

    -- What the map was last asked to show, marked on it.
    , marker : Maybe Marker
    }


{-| A place picked from a search, or where a picture from the Media viewer was taken, with a small
copy of it to show there.
-}
type alias Marker =
    { place : WorldMap.Api.Place
    , picture : Maybe (LargeData WebViewer.Picture.Picture)
    }


type alias TileId =
    { zoom : Int, x : Int, y : Int }


{-| A map tile: its picture if it has arrived, when it was last asked for (ms), and how
that request is doing. An old picture stays while it is asked for again.
-}
type alias Tile =
    { picture : Maybe (LargeData WebViewer.Picture.Picture)
    , asked : Int
    , state : TileState
    }


type TileState
    = Pending
    | Done
    | Failed


type Search
    = NoSearch
    | Searching Int String
    | Found String (List WorldMap.Api.Place)
    | SearchFailed String


type RequestId
    = TileRequest Int Int Int
    | SearchRequest Int


{-| What Main does for the app: fetch an address (saying who asks, `WorldMap.Api.userAgent`), or
decode a tile in a worker.
-}
type Effect
    = Fetch RequestId String
    | Decode RequestId (LargeData Bytes)


type OutMsg
    = NoOutMsg
    | Requests (List Effect)


init : Model
init =
    -- Europe, roughly.
    { x = 0.52
    , y = 0.34
    , zoom = 4
    , zoomScrolled = 0
    , dragging = False
    , tiles = SeqDict.empty
    , refused = Nothing
    , typed = ""
    , search = NoSearch
    , searches = 0
    , marker = Nothing
    }


tileSize : Int
tileSize =
    256


maxZoom : Int
maxZoom =
    19


{-| How many tiles are asked for at once.
-}
maxPending : Int
maxPending =
    2


{-| How many tiles are kept (each is 256 KiB of pixels, on the disk).
-}
maxTiles : Int
maxTiles =
    300


weekMs : Int
weekMs =
    7 * 24 * 60 * 60 * 1000


requestIdToString : RequestId -> String
requestIdToString requestId =
    case requestId of
        TileRequest zoom x y ->
            "tile_" ++ String.fromInt zoom ++ "_" ++ String.fromInt x ++ "_" ++ String.fromInt y

        SearchRequest number ->
            "search_" ++ String.fromInt number


stringToRequestId : List String -> Maybe RequestId
stringToRequestId parts =
    case parts of
        [ "tile", zoom, x, y ] ->
            Maybe.map3 TileRequest (String.toInt zoom) (String.toInt x) (String.toInt y)

        [ "search", number ] ->
            Maybe.map SearchRequest (String.toInt number)

        _ ->
            Nothing



-- THE MAP'S PLACE


{-| The world's width (and height) at a zoom level, in pixels.
-}
worldSize : Int -> Float
worldSize zoom =
    toFloat (tileSize * 2 ^ zoom)


project : { lat : Float, lon : Float } -> ( Float, Float )
project { lat, lon } =
    let
        sine =
            sin (degrees (clamp -85.05 85.05 lat))
    in
    ( (lon + 180) / 360, 0.5 - logBase e ((1 + sine) / (1 - sine)) / (4 * pi) )


unproject : Float -> Float -> { lat : Float, lon : Float }
unproject x y =
    let
        bend =
            pi * (1 - 2 * y)
    in
    { lat = atan ((e ^ bend - e ^ -bend) / 2) * 180 / pi
    , lon = x * 360 - 180
    }


{-| Keeps the middle of the view in the world: it goes round east to west, but stops at the
top and bottom.
-}
moveTo : Float -> Float -> Model -> Model
moveTo x y model =
    { model | x = x - toFloat (floor x), y = clamp 0 1 y }


{-| The world pixel at the top left of a canvas this big.
-}
topLeft : Coord Units.UiPixels -> Model -> ( Int, Int )
topLeft canvas model =
    ( round (model.x * worldSize model.zoom - toFloat (Coord.xRaw canvas) / 2)
    , round (model.y * worldSize model.zoom - toFloat (Coord.yRaw canvas) / 2)
    )


{-| Moves the map by this many pixels: it follows the mouse or fingers.
-}
panBy : Float -> Float -> Model -> Model
panBy dx dy model =
    moveTo (model.x - dx / worldSize model.zoom) (model.y - dy / worldSize model.zoom) model


{-| Zooms some levels in (or out, if negative), the point `at` of the canvas staying put.
-}
zoomAt : Coord Units.UiPixels -> Coord Units.UiPixels -> Int -> Model -> Model
zoomAt canvas at levels model =
    let
        zoom =
            clamp 0 maxZoom (model.zoom + levels)

        offsetX =
            toFloat (Coord.xRaw at) - toFloat (Coord.xRaw canvas) / 2

        offsetY =
            toFloat (Coord.yRaw at) - toFloat (Coord.yRaw canvas) / 2

        change =
            1 / worldSize model.zoom - 1 / worldSize zoom
    in
    moveTo (model.x + offsetX * change) (model.y + offsetY * change) { model | zoom = zoom }


zoomByCentre : Int -> Model -> Model
zoomByCentre levels model =
    zoomAt (Coord.xy 0 0) (Coord.xy 0 0) levels model


startDrag : Model -> Model
startDrag model =
    { model | dragging = True }


endDrag : Model -> Model
endDrag model =
    if model.dragging then
        { model | dragging = False }

    else
        model


{-| The mouse moved by this much while the map was being dragged.
-}
dragBy : Coord Units.UiPixels -> Model -> Model
dragBy by model =
    if model.dragging then
        panBy (toFloat (Coord.xRaw by)) (toFloat (Coord.yRaw by)) model

    else
        model


{-| The mouse wheel turned over the map (positive is up): zoom in or out there.
-}
wheel : Coord Units.UiPixels -> Coord Units.UiPixels -> Int -> Model -> Model
wheel windowSize mouse clicks model =
    zoomAt (canvasSize windowSize) mouse clicks model


{-| Two fingers on the touchpad moved over the map: it follows them, or with Ctrl or a
pinch, they zoom.
-}
scrolledBy : Coord Units.UiPixels -> Coord Units.UiPixels -> Bool -> ( Float, Float ) -> Float -> Model -> Model
scrolledBy windowSize mouse ctrl ( dx, dy ) pinch model =
    if pinch /= 1 || ctrl then
        let
            scrolled =
                model.zoomScrolled
                    + (if pinch /= 1 then
                        logBase 2 pinch

                       else
                        dy / 100
                      )

            levels =
                truncate (scrolled / 0.5)
        in
        zoomAt (canvasSize windowSize) mouse levels { model | zoomScrolled = scrolled - toFloat levels * 0.5 }

    else
        panBy dx dy model



-- EVENTS (see App.Handlers)


onAppOpen : App.Event WorldMap.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( { model
        | dragging = False
        , tiles = SeqDict.filter (\_ tile -> tile.state /= Failed) model.tiles
        , refused = Nothing
      }
    , NoOutMsg
    )


onAppClose : App.Event WorldMap.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( { model | dragging = False }, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event WorldMap.Types.UiId -> WorldMap.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id model =
    case id of
        WorldMap.Types.SearchInput ->
            ( model, NoOutMsg )

        WorldMap.Types.SearchButton ->
            search model

        WorldMap.Types.ZoomInButton ->
            ( zoomByCentre 1 model, NoOutMsg )

        WorldMap.Types.ZoomOutButton ->
            ( zoomByCentre -1 model, NoOutMsg )

        WorldMap.Types.Canvas ->
            -- Main starts a drag (`startDrag`) on the mouse button going down.
            ( model, NoOutMsg )

        WorldMap.Types.ResultButton index ->
            case model.search of
                Found _ places ->
                    case Array.get index (Array.fromList places) of
                        Just place ->
                            ( showPlace place model, NoOutMsg )

                        Nothing ->
                            ( model, NoOutMsg )

                NoSearch ->
                    ( model, NoOutMsg )

                Searching _ _ ->
                    ( model, NoOutMsg )

                SearchFailed _ ->
                    ( model, NoOutMsg )

        WorldMap.Types.ResultsCloseButton ->
            ( { model | search = NoSearch }, NoOutMsg )


onKey : App.Event WorldMap.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    let
        typing : Bool
        typing =
            event.focus == Just WorldMap.Types.SearchInput

        pan : Float -> Float -> ( Model, OutMsg )
        pan dx dy =
            ( panBy dx dy model, NoOutMsg )
    in
    if press.key == Keyboard.Escape && model.search /= NoSearch then
        ( { model | search = NoSearch }, NoOutMsg )

    else if typing then
        if press.key == Keyboard.Enter && not press.repeat then
            search model

        else
            ( model, NoOutMsg )

    else
        case press.key of
            Keyboard.ArrowLeft ->
                pan 100 0

            Keyboard.ArrowRight ->
                pan -100 0

            Keyboard.ArrowUp ->
                pan 0 100

            Keyboard.ArrowDown ->
                pan 0 -100

            Keyboard.Character "+" ->
                ( zoomByCentre 1 model, NoOutMsg )

            Keyboard.Character "=" ->
                ( zoomByCentre 1 model, NoOutMsg )

            Keyboard.Character "-" ->
                ( zoomByCentre -1 model, NoOutMsg )

            _ ->
                ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event WorldMap.Types.UiId -> WorldMap.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event WorldMap.Types.UiId -> WorldMap.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    case id of
        WorldMap.Types.SearchInput ->
            ( { model | typed = text }, NoOutMsg )

        WorldMap.Types.SearchButton ->
            ( model, NoOutMsg )

        WorldMap.Types.ZoomInButton ->
            ( model, NoOutMsg )

        WorldMap.Types.ZoomOutButton ->
            ( model, NoOutMsg )

        WorldMap.Types.Canvas ->
            ( model, NoOutMsg )

        WorldMap.Types.ResultButton _ ->
            ( model, NoOutMsg )

        WorldMap.Types.ResultsCloseButton ->
            ( model, NoOutMsg )



-- SEARCH


search : Model -> ( Model, OutMsg )
search model =
    let
        query : String
        query =
            String.trim model.typed

        ask : ( Model, OutMsg )
        ask =
            ( { model | search = Searching model.searches query, searches = model.searches + 1 }
            , Requests
                [ Fetch (SearchRequest model.searches) (WorldMap.Api.searchUrl (unproject model.x model.y) query) ]
            )
    in
    if query == "" then
        ( model, NoOutMsg )

    else
        case model.search of
            -- The same search again shows what it found, without asking again.
            Found found _ ->
                if found == query then
                    ( model, NoOutMsg )

                else
                    ask

            Searching _ searching ->
                if searching == query then
                    ( model, NoOutMsg )

                else
                    ask

            NoSearch ->
                ask

            SearchFailed _ ->
                ask


{-| Goes to a place, zoomed so its area fits (in a window of a middling size).
-}
showPlace : WorldMap.Api.Place -> Model -> Model
showPlace place model =
    let
        ( x, y ) =
            project { lat = place.lat, lon = place.lon }

        zoom : Int
        zoom =
            case place.area of
                Just { west, north, east, south } ->
                    let
                        ( left, top ) =
                            project { lat = north, lon = west }

                        ( right, bottom ) =
                            project { lat = south, lon = east }

                        span =
                            max (1.0e-9 + abs (right - left)) (abs (bottom - top))
                    in
                    clamp 2 17 (floor (logBase 2 (500 / (span * toFloat tileSize))))

                Nothing ->
                    16
    in
    moveTo x y { model | zoom = zoom, marker = Just { place = place, picture = Nothing }, search = NoSearch }


{-| Goes to where a picture was taken, and shows it there.
-}
showPicture :
    { name : String, lat : Float, lon : Float, picture : LargeData WebViewer.Picture.Picture }
    -> Model
    -> Model
showPicture { name, lat, lon, picture } model =
    let
        place : WorldMap.Api.Place
        place =
            { name = name, detail = "", lat = lat, lon = lon, area = Nothing }

        shown : Model
        shown =
            showPlace place model
    in
    { shown | marker = Just { place = place, picture = Just picture } }



-- ANSWERS


gotHttpRequest : Int -> RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotHttpRequest now requestId result model =
    case requestId of
        TileRequest zoom x y ->
            let
                id : TileId
                id =
                    { zoom = zoom, x = x, y = y }
            in
            case result of
                Ok response ->
                    if response.status >= 200 && response.status < 300 then
                        ( model, [ Decode requestId response.body ] )

                    else if response.status == 403 || response.status == 429 then
                        ( tileFailed id { model | refused = Just now }, [] )

                    else
                        ( tileFailed id model, [] )

                Err _ ->
                    ( tileFailed id model, [] )

        SearchRequest number ->
            case model.search of
                Searching waiting query ->
                    if waiting == number then
                        ( { model | search = searchAnswer query result }, [] )

                    else
                        ( model, [] )

                NoSearch ->
                    ( model, [] )

                Found _ _ ->
                    ( model, [] )

                SearchFailed _ ->
                    ( model, [] )


searchAnswer : String -> Result Effect.HttpError Effect.HttpResponse -> Search
searchAnswer query result =
    case result of
        Ok response ->
            if response.status >= 200 && response.status < 300 then
                case
                    Json.Decode.decodeString
                        WorldMap.Api.decodePlaces
                        (Effect.bodyToString response.body |> Maybe.withDefault "")
                of
                    Ok places ->
                        Found query places

                    Err _ ->
                        SearchFailed "Couldn't read the search's answer"

            else
                SearchFailed ("The search server said " ++ String.fromInt response.status)

        Err error ->
            SearchFailed (Effect.httpErrorToString error)


{-| A worker's answer to a `Decode`.
-}
gotTile : RequestId -> Result String WebViewer.Picture.Picture -> Model -> Model
gotTile requestId result model =
    case requestId of
        TileRequest zoom x y ->
            let
                id : TileId
                id =
                    { zoom = zoom, x = x, y = y }
            in
            case result of
                Ok picture ->
                    updateTile id (\tile -> { tile | picture = Just (LargeData.set picture), state = Done }) model

                Err _ ->
                    tileFailed id model

        SearchRequest _ ->
            model


tileFailed : TileId -> Model -> Model
tileFailed id model =
    updateTile id (\tile -> { tile | state = Failed }) model


updateTile : TileId -> (Tile -> Tile) -> Model -> Model
updateTile id change model =
    { model | tiles = SeqDict.update id (Maybe.map change) model.tiles }



-- TILES


{-| The tiles that reach into a canvas this big, the ones nearest its middle first. Columns
may be off either side of the world (`wrap`).
-}
visibleTiles : Coord Units.UiPixels -> Model -> List ( Int, Int )
visibleTiles canvas model =
    let
        ( left, top ) =
            topLeft canvas model

        right =
            left + Coord.xRaw canvas

        bottom =
            top + Coord.yRaw canvas

        rows =
            2 ^ model.zoom

        firstColumn =
            floorDivide left tileSize

        lastColumn =
            floorDivide (right - 1) tileSize

        middleColumn =
            toFloat (left + right) / 2 / toFloat tileSize - 0.5

        middleRow =
            toFloat (top + bottom) / 2 / toFloat tileSize - 0.5
    in
    List.range (max 0 (floorDivide top tileSize)) (min (rows - 1) (floorDivide (bottom - 1) tileSize))
        |> List.concatMap (\row -> List.range firstColumn lastColumn |> List.map (\column -> ( column, row )))
        |> List.sortBy (\( column, row ) -> (toFloat column - middleColumn) ^ 2 + (toFloat row - middleRow) ^ 2)


floorDivide : Int -> Int -> Int
floorDivide a b =
    floor (toFloat a / toFloat b)


wrap : Int -> Int -> Int
wrap zoom column =
    modBy (2 ^ zoom) column


{-| Asks for tiles in sight that aren't there (or are over a week old), at most
`maxPending` at once. The model is unchanged if there is nothing to ask for.
-}
fetchTiles : Int -> Coord Units.UiPixels -> Model -> ( Model, List Effect )
fetchTiles now windowSize model =
    let
        refused : Bool
        refused =
            case model.refused of
                Just when ->
                    now - when < 10 * 60 * 1000

                Nothing ->
                    False

        -- A request unanswered after a minute (one a restart lost, say) is given up on.
        isPending : Tile -> Bool
        isPending tile =
            tile.state == Pending && now - tile.asked < 60 * 1000

        free : Int
        free =
            maxPending - List.length (List.filter isPending (SeqDict.values model.tiles))

        wanted : TileId -> Bool
        wanted id =
            case SeqDict.get id model.tiles of
                Just tile ->
                    case tile.state of
                        Pending ->
                            not (isPending tile)

                        Done ->
                            now - tile.asked > weekMs

                        Failed ->
                            now - tile.asked > 5 * 60 * 1000

                Nothing ->
                    True
    in
    if refused || free <= 0 then
        ( model, [] )

    else
        let
            visible : List TileId
            visible =
                visibleTiles (canvasSize windowSize) model
                    |> List.map (\( column, row ) -> { zoom = model.zoom, x = wrap model.zoom column, y = row })

            ask : List TileId
            ask =
                List.filter wanted visible |> unique |> List.take free
        in
        if List.isEmpty ask then
            ( model, [] )

        else
            ( { model
                | tiles =
                    List.foldl
                        (\id tiles ->
                            SeqDict.insert id
                                { picture = SeqDict.get id tiles |> Maybe.andThen .picture
                                , asked = now
                                , state = Pending
                                }
                                tiles
                        )
                        model.tiles
                        ask
                        |> dropOldTiles visible
              }
            , List.map (\id -> Fetch (TileRequest id.zoom id.x id.y) (WorldMap.Api.tileUrl id.zoom id.x id.y)) ask
            )


unique : List TileId -> List TileId
unique ids =
    List.foldr
        (\id rest ->
            if List.member id rest then
                rest

            else
                id :: rest
        )
        []
        ids


{-| Forgets the tiles asked for longest ago, if there are more than `maxTiles`.
-}
dropOldTiles : List TileId -> SeqDict TileId Tile -> SeqDict TileId Tile
dropOldTiles visible tiles =
    let
        over =
            SeqDict.size tiles - maxTiles
    in
    if over <= 0 then
        tiles

    else
        SeqDict.toList tiles
            |> List.filter (\( id, _ ) -> not (List.member id visible))
            |> List.sortBy (\( _, tile ) -> tile.asked)
            |> List.take (over + 20)
            |> List.foldl (\( id, _ ) -> SeqDict.remove id) tiles



-- VIEW


{-| Only room for the window's border: what is in it goes to the screen's edge.
-}
windowPadding : Int
windowPadding =
    1


gap : Int
gap =
    4


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen ]


textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 200, masked = False }


header : Ui.Element UiId
header =
    let
        button : WorldMap.Types.UiId -> String -> Ui.Element UiId
        button id label =
            Ui.button { id = UiId.WorldMap id, pad = Ui.padXY 6 2 } (Ui.text label)
    in
    Ui.row
        6
        [ Ui.textInput { id = UiId.WorldMap WorldMap.Types.SearchInput, style = textInputStyle, isValid = True }
        , button WorldMap.Types.SearchButton "Search"
        , button WorldMap.Types.ZoomInButton "+"
        , button WorldMap.Types.ZoomOutButton "-"
        ]


{-| The credit OpenStreetMap asks for, under the map's right edge.
-}
credit : Ui.Element UiId
credit =
    Ui.colorText Color.dimTextColor "© OpenStreetMap contributors (openstreetmap.org/copyright)"


{-| How big the map is drawn in a window this big.
-}
canvasSize : Coord Units.UiPixels -> Coord Units.UiPixels
canvasSize windowSize =
    Coord.xy
        (max 1 (Coord.xRaw windowSize - 2 * windowPadding - 2))
        (max 1
            (Coord.yRaw windowSize
                - 2
                * windowPadding
                - 2
                - Coord.yRaw (Ui.size header)
                - Coord.yRaw (Ui.size credit)
                - 2
                * gap
            )
        )


view : Coord Units.UiPixels -> Model -> Ui.Element UiId
view windowSize model =
    let
        canvas : Coord Units.UiPixels
        canvas =
            canvasSize windowSize

        status : Ui.TargetSize -> Ui.Element UiId
        status =
            Ui.ellipsisText2 { color = Color.textColor, font = App.sans } (statusText model)
    in
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (Ui.columnFromTop
            gap
            [ Ui.fixed2 header
            , \_ ->
                case model.search of
                    Found _ places ->
                        results canvas places

                    NoSearch ->
                        mapView canvas model

                    Searching _ _ ->
                        mapView canvas model

                    SearchFailed _ ->
                        mapView canvas model
            , Ui.rowFromRight gap [ status, Ui.fixed2 credit ]
            ]
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


statusText : Model -> String
statusText model =
    case model.search of
        Searching _ _ ->
            "Searching..."

        SearchFailed error ->
            error

        Found _ places ->
            if List.isEmpty places then
                "Nothing found"

            else
                "Search by Photon (komoot)"

        NoSearch ->
            case model.refused of
                Just _ ->
                    "OpenStreetMap is refusing map requests, try again later"

                Nothing ->
                    case model.marker of
                        Just { place } ->
                            WorldMap.Api.placeName place

                        Nothing ->
                            ""


results : Coord Units.UiPixels -> List WorldMap.Api.Place -> Ui.Element UiId
results canvas places =
    Ui.column2
        4
        (List.indexedMap
            (\index place ->
                Ui.button2 { id = UiId.WorldMap (WorldMap.Types.ResultButton index), pad = Ui.padXY 6 3 }
                    (Ui.ellipsisText2 { color = Color.textColor, font = App.sans } (WorldMap.Api.placeName place))
            )
            places
            ++ [ Ui.button2
                    { id = UiId.WorldMap WorldMap.Types.ResultsCloseButton, pad = Ui.padXY 6 3 }
                    (Ui.text2 "Back to the map")
               ]
        )
        { width = Just (Coord.xRaw canvas), height = Just (Coord.yRaw canvas) }


mapView : Coord Units.UiPixels -> Model -> Ui.Element UiId
mapView canvas model =
    let
        width =
            toFloat (Coord.xRaw canvas)

        height =
            toFloat (Coord.yRaw canvas)

        ( left, top ) =
            topLeft canvas model

        tiles : List (Sprite.Triangle Units.UiPixels)
        tiles =
            visibleTiles canvas model
                |> List.concatMap
                    (\( column, row ) ->
                        tileTriangles
                            { width = width, height = height }
                            ( column * tileSize - left, row * tileSize - top )
                            { zoom = model.zoom, x = wrap model.zoom column, y = row }
                            model
                    )

        marker : List (Sprite.Triangle Units.UiPixels)
        marker =
            case model.marker of
                Just { place, picture } ->
                    let
                        ( x, y ) =
                            project { lat = place.lat, lon = place.lon }

                        world =
                            worldSize model.zoom

                        -- The copy of the world nearest the middle of the view.
                        across =
                            x + toFloat (round (model.x - x))

                        tipX =
                            across * world - toFloat left

                        tipY =
                            y * world - toFloat top
                    in
                    [ Sprite.triangle Color.black ( tipX - 10, tipY - 22 ) ( tipX + 10, tipY - 22 ) ( tipX, tipY + 2 )
                    , Sprite.triangle
                        Color.errorColor
                        ( tipX - 7, tipY - 20 )
                        ( tipX + 7, tipY - 20 )
                        ( tipX, tipY - 2 )
                    ]
                        ++ (case picture of
                                Just data ->
                                    pictureAbove ( tipX, tipY - 22 ) (LargeData.get data)

                                Nothing ->
                                    []
                           )
                        |> Sprite.clipTo { left = 0, top = 0, right = width, bottom = height }

                Nothing ->
                    []
    in
    Ui.elWithId (UiId.WorldMap WorldMap.Types.Canvas)
        { pad = Ui.noPadding, style = Ui.NoBorderOrFill }
        (Ui.triangles
            { size = canvas
            , triangles =
                Sprite.rectangle Color.fillColor3 { topLeft = Coord.origin, bottomRight = canvas } Coord.origin canvas
                    ++ tiles
                    ++ marker
            }
        )


{-| A small picture in a white frame, standing on this point.
-}
pictureAbove : ( Float, Float ) -> WebViewer.Picture.Picture -> List (Sprite.Triangle Units.UiPixels)
pictureAbove ( x, y ) picture =
    let
        scale : Float
        scale =
            min 1 (120 / toFloat (max 1 (max picture.width picture.height)))

        width : Float
        width =
            toFloat picture.width * scale

        height : Float
        height =
            toFloat picture.height * scale

        frame : Float
        frame =
            3

        left : Float
        left =
            x - width / 2

        top : Float
        top =
            y - frame - height

        right : Float
        right =
            left + width

        bottom : Float
        bottom =
            top + height
    in
    [ Sprite.triangle
        Color.white
        ( left - frame, top - frame )
        ( right + frame, top - frame )
        ( left - frame, bottom + frame )
    , Sprite.triangle
        Color.white
        ( right + frame, top - frame )
        ( right + frame, bottom + frame )
        ( left - frame, bottom + frame )
    ]
        ++ (Sprite.image picture.image
                |> Sprite.scaleAndMove scale ( left, top )
                |> Sprite.clipTo { left = left, top = top, right = right, bottom = bottom }
                |> Sprite.sampled Sprite.Linear
           )


{-| One tile with its top left corner at `left`, `top` of the canvas. While it is on its way,
the part of a zoomed out tile that covers it stands in,
or zoomed in ones.
-}
tileTriangles :
    { width : Float, height : Float }
    -> ( Int, Int )
    -> TileId
    -> Model
    -> List (Sprite.Triangle Units.UiPixels)
tileTriangles canvas ( left, top ) id model =
    let
        find : Int -> Maybe ( Int, WebViewer.Picture.Picture )
        find levels =
            if levels > 4 || levels > id.zoom then
                Nothing

            else
                case
                    SeqDict.get { zoom = id.zoom - levels, x = id.x // 2 ^ levels, y = id.y // 2 ^ levels } model.tiles
                        |> Maybe.andThen .picture
                of
                    Just picture ->
                        Just ( levels, LargeData.get picture )

                    Nothing ->
                        find (levels + 1)
    in
    case find 0 of
        Just ( levels, picture ) ->
            let
                scale =
                    2 ^ levels

                part =
                    tileSize // scale

                partLeft =
                    modBy scale id.x * part

                partTop =
                    modBy scale id.y * part
            in
            Sprite.imagePart
                { left = toFloat partLeft
                , top = toFloat partTop
                , right = toFloat (partLeft + part)
                , bottom = toFloat (partTop + part)
                }
                picture.image
                |> Sprite.scaleAndMove
                    (toFloat scale)
                    ( toFloat (left - partLeft * scale), toFloat (top - partTop * scale) )
                |> Sprite.clipTo
                    { left = toFloat (max 0 left)
                    , top = toFloat (max 0 top)
                    , right = min canvas.width (toFloat (left + tileSize))
                    , bottom = min canvas.height (toFloat (top + tileSize))
                    }
                |> Sprite.sampled Sprite.Linear

        Nothing ->
            -- Just after zooming out: the tiles that were shown, at half size.
            List.concatMap
                (\( column, row ) ->
                    case
                        SeqDict.get { zoom = id.zoom + 1, x = id.x * 2 + column, y = id.y * 2 + row } model.tiles
                            |> Maybe.andThen .picture
                    of
                        Just picture ->
                            Sprite.image (LargeData.get picture).image
                                |> Sprite.scaleAndMove 0.5
                                    ( toFloat (left + column * tileSize // 2), toFloat (top + row * tileSize // 2) )
                                |> Sprite.clipTo
                                    { left = 0, top = 0, right = canvas.width, bottom = canvas.height }
                                |> Sprite.sampled Sprite.Linear

                        Nothing ->
                            []
                )
                [ ( 0, 0 ), ( 1, 0 ), ( 0, 1 ), ( 1, 1 ) ]
