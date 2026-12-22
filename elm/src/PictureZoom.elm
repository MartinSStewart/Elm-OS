module PictureZoom exposing
    ( Effect(..)
    , Model
    , State(..)
    , Zoom
    , closeIn
    , gotDecoded
    , gotHttpRequest
    , init
    , maxSize
    , open
    , view
    , zoomedIn
    )

{-| A web picture filling an app's window, over what the app shows: opened with the Zoom button
that a large one has while the mouse is over it (SavedPictures.saveable), and closed with the
Close button or Escape. One at a time, as a big picture takes much of the image texture.

The app shows its pictures shrunk, so the file is fetched again (the full-size one, where it is
known where that is) and decoded bigger.

-}

import Bytes exposing (Bytes)
import Color
import Coord
import LargeData exposing (LargeData)
import SavedPictures
import Sprite
import Ui
import UiId exposing (UiId)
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
    }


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
whole. A square one then takes 3600 of the image texture's 4096 chunks (Image.elm), which leaves
few for the other windows' pictures while it is zoomed.
-}
maxSize : Int
maxSize =
    1920


{-| A press of a picture's Zoom button, in an app's window.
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
                }
      , count = model.count + 1
      }
    , [ Fetch model.count from ]
    )


{-| Whether an app's window has a zoomed picture over it.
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


{-| The app's window while the picture is over it: what it is a picture of and a Close button,
then the picture, as large as fits. `uiScale` is device pixels to a UI pixel.
-}
view : Float -> Zoom -> Ui.TargetSize -> Ui.Element UiId
view uiScale zoom =
    Ui.el2
        { pad = { left = 6, right = 6, bottom = 6, top = 6 }, style = Ui.windowBorderAndFill }
        (Ui.columnFromTop
            6
            [ Ui.rowFromRight
                6
                [ Ui.ellipsisText2 { color = Color.textColor, font = Sprite.Sans Sprite.Regular } zoom.description
                , Ui.button2 { id = UiId.ClosePictureZoom, pad = Ui.padXY 6 3 } (Ui.text2 "Close")
                ]
            , \target -> pictureArea uiScale zoom.state target
            ]
        )


pictureArea : Float -> State -> Ui.TargetSize -> Ui.Element UiId
pictureArea uiScale state target =
    let
        width : Int
        width =
            Maybe.withDefault 0 target.width

        height : Int
        height =
            Maybe.withDefault 0 target.height

        content : Ui.Element UiId
        content =
            case state of
                Fetching _ ->
                    Ui.text "Loading picture..."

                Decoding _ ->
                    Ui.text "Loading picture..."

                Failed ->
                    Ui.text "This picture couldn't be loaded."

                Shown data ->
                    let
                        picture : WebViewer.Picture.Picture
                        picture =
                            LargeData.get data

                        scale : Float
                        scale =
                            min
                                (toFloat width / toFloat (max 1 picture.width))
                                (toFloat height / toFloat (max 1 picture.height))
                    in
                    Ui.image
                        { size =
                            Coord.xy
                                (max 1 (floor (toFloat picture.width * scale)))
                                (max 1 (floor (toFloat picture.height * scale)))
                        , scale = scale
                        , image = picture.image
                        , sampling =
                            if scale * uiScale == 1 then
                                Sprite.Nearest

                            else
                                Sprite.Linear
                        }
    in
    Ui.center2 content target
