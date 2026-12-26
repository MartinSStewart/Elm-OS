module MediaViewer.Videos exposing
    ( Download
    , Model
    , Video
    , filmAt
    , fromFile
    , gotHttpRequest
    , init
    , startDownload
    , textInputStyle
    , typedAddress
    , view
    )

{-| The Media viewer's panel for adding videos: a box for the address of one, those being downloaded, and a few
films to start with.
-}

import App
import Bytes exposing (Bytes)
import Color
import Effect
import LargeData exposing (LargeData)
import MediaViewer.Types
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import VideoFile exposing (VideoFile)


type alias Model =
    { -- The panel is there, in place of the picture.
      isOpen : Bool
    , address : String
    , downloads : List Download
    , -- How many downloads there have been, to number them by.
      requests : Int
    , error : String
    }


type alias Download =
    { number : Int, title : String, url : String }


{-| A video in the Media viewer's list. `url` tells it apart from the others.
-}
type alias Video =
    { title : String, url : String, file : VideoFile }


init : Model
init =
    { isOpen = False, address = "", downloads = [], requests = 0, error = "" }


{-| Films to start with: the Blender Foundation's, which it makes to be shared (CC BY).
-}
films : List { title : String, url : String, size : String }
films =
    [ { title = "Big Buck Bunny"
      , url = "https://archive.org/download/BigBuckBunny_124/Content/big_buck_bunny_720p_surround.mp4"
      , size = "10 minutes, 62 MB"
      }
    , { title = "Tears of Steel"
      , url = "https://archive.org/download/Tears-of-Steel/tears_of_steel_720p.mp4"
      , size = "12 minutes, 76 MB"
      }
    , { title = "Sintel"
      , url = "https://archive.org/download/Sintel/sintel-2048-stereo.mp4"
      , size = "15 minutes in 2048 x 872, 283 MB"
      }
    ]


{-| The address of the film with this place in the list.
-}
filmAt : Int -> Maybe String
filmAt index =
    List.drop index films |> List.head |> Maybe.map .url


{-| The address in the box, if there is one.
-}
typedAddress : Model -> Maybe String
typedAddress model =
    case String.trim model.address of
        "" ->
            Nothing

        typed ->
            if String.contains "://" typed then
                Just typed

            else
                Just ("https://" ++ typed)


{-| The number of the download to start, unless this video is being downloaded already.
-}
startDownload : String -> Model -> ( Model, Maybe Int )
startDownload url model =
    if List.any (\item -> item.url == url) model.downloads then
        ( model, Nothing )

    else
        let
            number : Int
            number =
                model.requests + 1

            title : String
            title =
                case List.filter (\film -> film.url == url) films of
                    film :: _ ->
                        film.title

                    [] ->
                        titleOf url
        in
        ( { model
            | downloads = model.downloads ++ [ { number = number, title = title, url = url } ]
            , requests = number
            , error = ""
          }
        , Just number
        )


{-| The file name at the end of an address, without its ending.
-}
titleOf : String -> String
titleOf url =
    String.split "?" url
        |> List.head
        |> Maybe.withDefault url
        |> String.split "/"
        |> List.filter (\part -> part /= "")
        |> List.reverse
        |> List.head
        |> Maybe.withDefault url
        |> String.replace "%20" " "
        |> withoutEnding


withoutEnding : String -> String
withoutEnding name =
    case List.reverse (String.split "." name) of
        _ :: first :: others ->
            String.join "." (List.reverse (first :: others))

        _ ->
            name


{-| A download ended: with the video, if it worked.
-}
gotHttpRequest : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, Maybe Video )
gotHttpRequest number result model =
    case List.partition (\item -> item.number == number) model.downloads of
        ( item :: _, others ) ->
            let
                rest : Model
                rest =
                    { model | downloads = others }

                file : Result String VideoFile
                file =
                    Result.mapError Effect.httpErrorToString result
                        |> Result.andThen
                            (\response ->
                                if response.status >= 200 && response.status < 300 then
                                    VideoFile.fromBytes response.body

                                else
                                    Err ("the server answered " ++ String.fromInt response.status)
                            )
            in
            case file of
                Ok video ->
                    ( rest, Just { title = item.title, url = item.url, file = video } )

                Err error ->
                    ( { rest | error = item.title ++ " couldn't be added: " ++ error }, Nothing )

        ( [], _ ) ->
            ( model, Nothing )


{-| A video that another app got (Syncthing).
-}
fromFile : { url : String, name : String } -> LargeData Bytes -> Result String Video
fromFile { url, name } bytes =
    VideoFile.fromBytes bytes |> Result.map (\file -> { title = withoutEnding name, url = url, file = file })



-- VIEW


{-| How the box for the address looks (Main reads it to select text with the mouse).
-}
textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 270, masked = False }


{-| The panel. `have` are the addresses of the videos in the list.
-}
view : List String -> Model -> Ui.TargetSize -> Ui.Element UiId
view have model =
    let
        button : MediaViewer.Types.UiId -> String -> Ui.Element UiId
        button id label =
            Ui.button { id = UiId.MediaViewer id, pad = Ui.padXY 6 3 } (Ui.text label)

        filmRow : ( Int, { title : String, url : String, size : String } ) -> Ui.TargetSize -> Ui.Element UiId
        filmRow ( index, film ) =
            Ui.rowFromLeft
                6
                [ Ui.fixed2 (button (MediaViewer.Types.FilmButton index) "Download")
                , Ui.text2 (film.title ++ " (" ++ film.size ++ ")")
                ]

        filmRows : List (Ui.TargetSize -> Ui.Element UiId)
        filmRows =
            List.indexedMap Tuple.pair films
                |> List.filter (\( _, film ) -> not (List.member film.url (have ++ List.map .url model.downloads)))
                |> List.map filmRow
    in
    Ui.column2
        6
        (Ui.text2 "The address of an MP4 file with H.264 video, up to 1 GB:"
            :: Ui.fixed2
                (Ui.row
                    6
                    [ Ui.textInput { id = UiId.MediaViewer MediaViewer.Types.AddressInput, style = textInputStyle, isValid = True }
                    , button MediaViewer.Types.AddButton "Add"
                    ]
                )
            :: (if String.isEmpty model.error then
                    []

                else
                    [ Ui.colorText2 Color.errorColor model.error ]
               )
            ++ List.map (\item -> Ui.text2 ("Downloading " ++ item.title ++ "...")) model.downloads
            ++ (if List.isEmpty filmRows then
                    []

                else
                    Ui.colorText2 Color.dimTextColor "Films by the Blender Foundation (CC BY), from the Internet Archive:" :: filmRows
               )
        )
