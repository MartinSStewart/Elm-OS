module FilePicker exposing
    ( Chosen
    , Model
    , Sources
    , click
    , closeIn
    , init
    , open
    , openIn
    , view
    )

{-| Picking one of the files Elm OS has, for an app to send somewhere (at-chat's attachments).
Elm OS has no folders of files, so the picker lists what the apps keep: pictures saved in the Media
viewer (those from Syncthing too), Paint and Vector editor pictures, songs in Music, videos, and
the text files saved in the Text editor or brought by Syncthing. Pictures and drawings show a
small preview, and a Vector editor drawing can go as a WebP picture or as SVG.

It goes over the window of the app that asked, and only the file picked goes to that app: the
app never sees the others.

-}

import App
import AudioFile
import Bytes exposing (Bytes)
import Bytes.Encode
import Color
import Coord exposing (Coord)
import Drawing
import Editor.Types
import FilePicker.Types
import Image
import LargeData exposing (LargeData)
import MediaViewer
import MediaViewer.Videos
import Music
import Music.SongId
import Paint
import PictureInfo
import Syncthing
import Ui
import UiId exposing (UiId)
import Units
import VectorEditor.Shape
import VideoFile
import WebPEncode
import WebViewer.Picture


{-| Which app it picks a file for, and the kind of file it lists; Nothing when it isn't open.
-}
type alias Model =
    Maybe { for : UiId.App, tab : FilePicker.Types.Tab }


{-| Where the files are: the apps' own Models, as Main has them.
-}
type alias Sources =
    { media : List MediaViewer.Item
    , paintings : List Drawing.Saved
    , vectorDrawings : List Drawing.Saved
    , songs : List Music.Song
    , textFiles : List Editor.Types.TextFile
    , syncthing : Syncthing.Model
    }


{-| A file the picker lists. `id` tells it apart from the others of its tab.
-}
type alias File =
    { id : String, name : String, detail : String, preview : Preview, contents : Contents }


{-| The small picture beside a file in the list. Each kind is made from something else.
-}
type Preview
    = NoPreview
      -- The Media viewer's own small copy of a saved picture.
    | SavedPreview (LargeData WebViewer.Picture.Picture)
      -- Paint's WebP file.
    | PaintPreview (LargeData Bytes)
      -- The Vector editor's file.
    | VectorPreview (LargeData Bytes)


type Contents
    = Ready { mimeType : String, bytes : LargeData Bytes, imageSize : Maybe ( Int, Int ) }
      -- A Vector editor drawing (its file, VectorEditor.Shape's text): drawn into a WebP picture
      -- when it is picked.
    | VectorDrawing (LargeData Bytes)
      -- A text saved in the Text editor: made into a file when it is picked.
    | TypedText String


type VectorFormat
    = AsWebP
    | AsSvg


{-| The file picked: its name, its MIME type, the file itself and, for a picture, its size in
pixels.
-}
type alias Chosen =
    { name : String, mimeType : String, bytes : LargeData Bytes, imageSize : Maybe ( Int, Int ) }


init : Model
init =
    Nothing


open : UiId.App -> Model -> Model
open app _ =
    Just { for = app, tab = FilePicker.Types.Pictures }


{-| Closes it if it is over this app's window (the app closed).
-}
closeIn : UiId.App -> Model -> Model
closeIn app model =
    case model of
        Just picking ->
            if picking.for == app then
                Nothing

            else
                model

        Nothing ->
            model


{-| What it shows over this app's window, if it is open there.
-}
openIn : UiId.App -> Model -> Maybe { for : UiId.App, tab : FilePicker.Types.Tab }
openIn app model =
    case model of
        Just picking ->
            if picking.for == app then
                Just picking

            else
                Nothing

        Nothing ->
            Nothing


{-| A click on one of its elements: with the file picked, and the app it is for, when it was
a file.
-}
click : FilePicker.Types.UiId -> Sources -> Model -> ( Model, Maybe ( UiId.App, Chosen ) )
click id sources model =
    case model of
        Just picking ->
            case id of
                FilePicker.Types.TabButton tab ->
                    ( Just { picking | tab = tab }, Nothing )

                FilePicker.Types.ChooseButton fileId ->
                    choose AsWebP fileId sources picking

                FilePicker.Types.ChooseSvgButton fileId ->
                    choose AsSvg fileId sources picking

                FilePicker.Types.CancelButton ->
                    ( Nothing, Nothing )

                FilePicker.Types.Viewport ->
                    ( model, Nothing )

                FilePicker.Types.Overlay ->
                    ( model, Nothing )

        Nothing ->
            ( model, Nothing )


choose :
    VectorFormat
    -> String
    -> Sources
    -> { for : UiId.App, tab : FilePicker.Types.Tab }
    -> ( Model, Maybe ( UiId.App, Chosen ) )
choose format fileId sources picking =
    case List.filter (\file -> file.id == fileId) (files picking.tab sources) of
        file :: _ ->
            ( Nothing, Maybe.map (Tuple.pair picking.for) (chosen format file) )

        [] ->
            ( Just picking, Nothing )


{-| `format` only matters for a Vector editor drawing: every other file goes as it is.
-}
chosen : VectorFormat -> File -> Maybe Chosen
chosen format file =
    case file.contents of
        Ready ready ->
            Just { name = file.name, mimeType = ready.mimeType, bytes = ready.bytes, imageSize = ready.imageSize }

        TypedText text ->
            Just
                { name = file.name
                , mimeType = textMimeType file.name
                , bytes = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string text))
                , imageSize = Nothing
                }

        VectorDrawing text ->
            Drawing.vectorLayers text
                |> Maybe.map
                    (\layers ->
                        case format of
                            AsWebP ->
                                { name = file.name ++ ".webp"
                                , mimeType = "image/webp"
                                , bytes =
                                    LargeData.set
                                        (WebPEncode.encode
                                            (Image.fromArray
                                                vectorPixels
                                                vectorPixels
                                                (VectorEditor.Shape.pixels vectorPixels layers)
                                            )
                                        )
                                , imageSize = Just ( vectorPixels, vectorPixels )
                                }

                            AsSvg ->
                                { name = file.name ++ ".svg"
                                , mimeType = "image/svg+xml"
                                , bytes =
                                    LargeData.set
                                        (Bytes.Encode.encode
                                            (Bytes.Encode.string (VectorEditor.Shape.svg vectorPixels layers))
                                        )
                                , imageSize = Just ( vectorPixels, vectorPixels )
                                }
                    )


{-| How big a Vector editor drawing is made, across and down.
-}
vectorPixels : Int
vectorPixels =
    512


files : FilePicker.Types.Tab -> Sources -> List File
files tab sources =
    case tab of
        FilePicker.Types.Pictures ->
            List.filterMap
                (\item ->
                    case item of
                        MediaViewer.SavedPicture saved ->
                            let
                                ( mimeType, extension ) =
                                    case saved.info.format of
                                        PictureInfo.Jpeg ->
                                            ( "image/jpeg", ".jpg" )

                                        PictureInfo.Png ->
                                            ( "image/png", ".png" )

                                        PictureInfo.WebP ->
                                            ( "image/webp", ".webp" )
                            in
                            Just
                                { id = saved.shownAt
                                , name = withExtension extension saved.name
                                , detail =
                                    String.fromInt saved.info.width
                                        ++ " x "
                                        ++ String.fromInt saved.info.height
                                        ++ ", "
                                        ++ size saved.fileSize
                                , preview = SavedPreview saved.preview
                                , contents =
                                    Ready
                                        { mimeType = mimeType
                                        , bytes = saved.file
                                        , imageSize = Just ( saved.info.width, saved.info.height )
                                        }
                                }

                        MediaViewer.Recording _ ->
                            Nothing

                        MediaViewer.Video _ ->
                            Nothing
                )
                sources.media

        FilePicker.Types.Drawings ->
            List.map
                (\saved ->
                    { id = "paint/" ++ saved.name
                    , name = saved.name ++ ".webp"
                    , detail = "Paint, " ++ String.fromInt saved.width ++ " x " ++ String.fromInt saved.height
                    , preview = PaintPreview saved.file
                    , contents =
                        Ready
                            { mimeType = "image/webp"
                            , bytes = saved.file
                            , imageSize = Just ( saved.width, saved.height )
                            }
                    }
                )
                sources.paintings
                ++ List.map
                    (\saved ->
                        { id = "vector/" ++ saved.name
                        , name = saved.name
                        , detail =
                            "Vector editor, made "
                                ++ String.fromInt vectorPixels
                                ++ " x "
                                ++ String.fromInt vectorPixels
                        , preview = VectorPreview saved.file
                        , contents = VectorDrawing saved.file
                        }
                    )
                    sources.vectorDrawings

        FilePicker.Types.Songs ->
            List.map
                (\song ->
                    let
                        file : { bytes : LargeData Bytes, mimeType : String }
                        file =
                            AudioFile.contents song.file

                        extension : String
                        extension =
                            case file.mimeType of
                                "audio/mpeg" ->
                                    ".mp3"

                                "audio/ogg" ->
                                    ".ogg"

                                "audio/xm" ->
                                    ".xm"

                                _ ->
                                    ".m4a"
                    in
                    { id = String.fromInt (Music.SongId.toInt song.id)
                    , name =
                        withExtension
                            extension
                            (if String.isEmpty song.artist then
                                song.title

                             else
                                song.artist ++ " - " ++ song.title
                            )
                    , detail = size (LargeData.width file.bytes)
                    , preview = NoPreview
                    , contents = Ready { mimeType = file.mimeType, bytes = file.bytes, imageSize = Nothing }
                    }
                )
                sources.songs

        FilePicker.Types.Videos ->
            List.filterMap
                (\item ->
                    case item of
                        MediaViewer.Video video ->
                            videoFile video

                        MediaViewer.SavedPicture _ ->
                            Nothing

                        MediaViewer.Recording _ ->
                            Nothing
                )
                sources.media

        FilePicker.Types.TextFiles ->
            List.map
                (\file ->
                    let
                        (Editor.Types.FileName name) =
                            file.name
                    in
                    { id = "editor/" ++ name
                    , name =
                        if String.contains "." name then
                            name

                        else
                            name ++ ".txt"
                    , detail = "From the Text editor, " ++ size (Bytes.Encode.getStringWidth file.text)
                    , preview = NoPreview
                    , contents = TypedText file.text
                    }
                )
                sources.textFiles
                ++ List.map
                    (\text ->
                        { id = text.file.address
                        , name = text.file.name
                        , detail = "From Syncthing, " ++ size text.size
                        , preview = NoPreview
                        , contents =
                            Ready
                                { mimeType = textMimeType text.file.name, bytes = text.bytes, imageSize = Nothing }
                        }
                    )
                    (Syncthing.textFiles sources.syncthing)


videoFile : MediaViewer.Videos.Video -> Maybe File
videoFile video =
    let
        { width, height } =
            VideoFile.size video.file
    in
    VideoFile.contents video.file
        |> Maybe.map
            (\bytes ->
                { id = video.url
                , name = withExtension ".mp4" video.title
                , detail =
                    String.fromInt width
                        ++ " x "
                        ++ String.fromInt height
                        ++ ", "
                        ++ size (LargeData.width bytes)
                , preview = NoPreview
                , contents = Ready { mimeType = "video/mp4", bytes = bytes, imageSize = Nothing }
                }
            )


textMimeType : String -> String
textMimeType name =
    if String.endsWith ".md" (String.toLower name) then
        "text/markdown"

    else if String.endsWith ".csv" (String.toLower name) then
        "text/csv"

    else if String.endsWith ".json" (String.toLower name) then
        "application/json"

    else
        "text/plain"


withExtension : String -> String -> String
withExtension extension name =
    if
        String.endsWith extension (String.toLower name)
            || (extension == ".jpg" && String.endsWith ".jpeg" (String.toLower name))
    then
        name

    else
        name ++ extension


size : Int -> String
size bytes =
    if bytes < 1024 then
        String.fromInt bytes ++ " B"

    else if bytes < 1024 * 1024 then
        String.fromInt (bytes // 1024) ++ " KB"

    else
        String.fromFloat (toFloat (round (toFloat bytes / (1024 * 1024) * 10)) / 10) ++ " MB"



-- VIEW


gap : Int
gap =
    6


view :
    Ui.LazyCache UiId
    -> Coord Units.UiPixels
    -> Sources
    -> { for : UiId.App, tab : FilePicker.Types.Tab }
    -> Ui.Element UiId
view lazyCache window sources picking =
    let
        listed : List File
        listed =
            files picking.tab sources
    in
    App.smallWindow2
        "Attach a file"
        (Ui.columnFromTop
            0
            [ Ui.rowFromRight gap
                [ Ui.tabRow (Ui.padXY 8 5)
                    (List.map
                        (\tab ->
                            { id = UiId.FilePicker (FilePicker.Types.TabButton tab)
                            , isSelected = tab == picking.tab
                            , label = Ui.text (tabName tab)
                            }
                        )
                        [ FilePicker.Types.Pictures
                        , FilePicker.Types.Drawings
                        , FilePicker.Types.Songs
                        , FilePicker.Types.Videos
                        , FilePicker.Types.TextFiles
                        ]
                    )
                    |> Ui.fixed2
                , button FilePicker.Types.CancelButton "Cancel"
                ]
            , Ui.tabViewport
                (Ui.padXY 6 6)
                (UiId.FilePicker FilePicker.Types.Viewport)
                (Ui.column2
                    gap
                    (if List.isEmpty listed then
                        [ Ui.colorText2 Color.dimTextColor (emptyText picking.tab) ]

                     else
                        List.map (fileView lazyCache) listed
                    )
                )
            ]
        )
        { width = Just (Coord.xRaw window), height = Just (Coord.yRaw window) }
        |> Ui.elWithId (UiId.FilePicker FilePicker.Types.Overlay) { pad = Ui.noPadding, style = Ui.windowBorderAndFill }


tabName : FilePicker.Types.Tab -> String
tabName tab =
    case tab of
        FilePicker.Types.Pictures ->
            "Pictures"

        FilePicker.Types.Drawings ->
            "Drawings"

        FilePicker.Types.Songs ->
            "Music"

        FilePicker.Types.Videos ->
            "Videos"

        FilePicker.Types.TextFiles ->
            "Text"


emptyText : FilePicker.Types.Tab -> String
emptyText tab =
    case tab of
        FilePicker.Types.Pictures ->
            "No pictures yet. Save one with the Save button on a picture in an app, or get some with Syncthing."

        FilePicker.Types.Drawings ->
            "No drawings yet. Save one in Paint or the Vector editor."

        FilePicker.Types.Songs ->
            "No songs yet. Add some in Music, or get some with Syncthing."

        FilePicker.Types.Videos ->
            "No videos yet. Add some in the Media viewer, or get some with Syncthing."

        FilePicker.Types.TextFiles ->
            "No text files yet. Save one in the Text editor, or get some with Syncthing."


fileView : Ui.LazyCache UiId -> File -> Ui.TargetSize -> Ui.Element UiId
fileView lazyCache file =
    let
        nameAndDetail : Ui.TargetSize -> Ui.Element UiId
        nameAndDetail =
            Ui.column2 0 [ Ui.text2 file.name, Ui.colorText2 Color.dimTextColor file.detail ]

        attach : List (Ui.TargetSize -> Ui.Element UiId)
        attach =
            case file.contents of
                Ready _ ->
                    [ button (FilePicker.Types.ChooseButton file.id) "Attach" ]

                TypedText _ ->
                    [ button (FilePicker.Types.ChooseButton file.id) "Attach" ]

                VectorDrawing _ ->
                    [ button (FilePicker.Types.ChooseButton file.id) "Attach WebP"
                    , button (FilePicker.Types.ChooseSvgButton file.id) "Attach SVG"
                    ]

        withPreview : Ui.Element UiId -> Ui.TargetSize -> Ui.Element UiId
        withPreview small =
            Ui.rowFromLeft gap [ Ui.fixed2 small, nameAndDetail ]

        left : Ui.TargetSize -> Ui.Element UiId
        left =
            case file.preview of
                NoPreview ->
                    nameAndDetail

                SavedPreview picture ->
                    withPreview (Ui.picture { size = thumbnailSize, picture = picture })

                PaintPreview bytes ->
                    withPreview (Ui.lazy2 lazyCache paintThumbnail thumbnailSize bytes)

                VectorPreview text ->
                    withPreview (Ui.lazy2 lazyCache vectorThumbnail thumbnailSize text)
    in
    Ui.rowFromRight gap (left :: attach)


{-| How big the biggest preview is, in UI pixels.
-}
thumbnailSize : Coord Units.UiPixels
thumbnailSize =
    Coord.xy 96 60


paintThumbnail : Coord Units.UiPixels -> LargeData Bytes -> Ui.Element UiId
paintThumbnail box file =
    Paint.thumbnail box file


vectorThumbnail : Coord Units.UiPixels -> LargeData Bytes -> Ui.Element UiId
vectorThumbnail box text =
    Drawing.vectorThumbnail box text


button : FilePicker.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
button id label =
    Ui.fixed2 (Ui.button { id = UiId.FilePicker id, pad = Ui.padXY 8 2 } (Ui.text label))
