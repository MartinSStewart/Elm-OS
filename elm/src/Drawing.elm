module Drawing exposing
    ( Entry
    , Kind(..)
    , Painting
    , Saved
    , assetPath
    , drawingsModule
    , entriesOf
    , entryOf
    , identifier
    , painted
    , painting
    , save
    , smooth
    , usagesList
    , vector
    , vectorFile
    , withSaved
    , without
    )

{-| Pictures saved in Paint and the Vector editor, for code to draw. Each is a file of
elm/assets/Drawings: a lossless WebP from Paint (WebPEncode), JSON from the Vector editor
(VectorEditor.Shape). Like every other asset it is a function of a generated module,
`Assets.Drawings.sprite_My_cat`, but its value is already read: `painting` draws a
`LargeData Painting`, and `vector` or `smooth` a `LargeData (List VectorEditor.Shape.Layer)`.

A picture that is only saved here has its function too: Paint and the Vector editor write
the module (`drawingsModule`) as tools/assets/gen.js does from the files. The Model keeps
the file as `LargeData Bytes`, which a snapshot writes to the program's own files under
the SHA-256 of its bytes as Wire writes them (its length, then itself). gen.js names each
file of elm/assets the same way, so the same key finds a picture before a commit puts its
file in elm/assets (`assetPath`), and after. Build and run gives the new build its files.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code.Index
import Color exposing (Color)
import Coord
import Image exposing (Image)
import LargeData exposing (LargeData)
import Sha256
import Sprite
import Ui
import Units
import VectorEditor.Shape
import WebP
import Wire


type Kind
    = Painted
    | Vector


{-| A picture as Assets.Drawings has it: what it is, its function's name, and its file's key.
-}
type alias Entry =
    { kind : Kind, function : String, key : String }


{-| A picture from Paint, read from its file, and its size in pixels.
-}
type alias Painting =
    { width : Int, height : Int, image : Image }


{-| A picture kept with Save: its file and the file's key (`save`), with its size.
-}
type alias Saved =
    { name : String
    , file : LargeData Bytes
    , key : String
    , width : Int
    , height : Int
    }


{-| Keeps a picture's file under a name.
-}
save : String -> { width : Int, height : Int } -> Bytes -> Saved
save name_ { width, height } file =
    { name = name_
    , file = LargeData.set file
    , key = Sha256.hex (Bytes.Encode.encode (Wire.encodeBytes file)) ++ "-u-0"
    , width = width
    , height = height
    }


{-| What Assets.Drawings has for a saved picture.
-}
entryOf : Kind -> { a | name : String, key : String } -> Entry
entryOf kind saved =
    { kind = kind, function = identifier saved.name, key = saved.key }


{-| The picture in the file with this key, from Paint, read the first time it is drawn.
Assets.Drawings calls this. (Two kinds of value read from the same file need different names here.)
-}
painted : String -> LargeData Painting
painted =
    Wire.asset "Drawing.Painting" decodePainting


{-| The same, from the Vector editor.
-}
vectorFile : String -> LargeData (List VectorEditor.Shape.Layer)
vectorFile =
    Wire.asset "List VectorEditor.Shape.Layer" decodeLayers


{-| A picture from Paint, `scale` UI pixels to a pixel of it.
-}
painting : Float -> LargeData Painting -> Ui.Element id
painting scale file =
    let
        { width, height, image } =
            LargeData.get file
    in
    Ui.image
        { size = Coord.xy (round (toFloat width * scale)) (round (toFloat height * scale))
        , scale = scale
        , image = image
        , sampling = Sprite.Nearest
        }


{-| A picture from the Vector editor, `width` UI pixels across. Its edges are jagged, as the
renderer has no smoothing for triangles: see `smooth`.
-}
vector : Int -> LargeData (List VectorEditor.Shape.Layer) -> Ui.Element id
vector width file =
    Ui.triangles
        { size = Coord.xy width width
        , triangles =
            LargeData.get file
                |> VectorEditor.Shape.triangles (toFloat width / VectorEditor.Shape.frame.size)
                |> List.map (\( color, ( a, b, c ) ) -> Sprite.triangle color ( a.x, a.y ) ( b.x, b.y ) ( c.x, c.y ))
        }


{-| `vector` with smooth edges on a display of this scale. `tint` multiplies the picture's
colours: its white parts are drawn in `tint`, its black ones stay black. It is quick to
draw, but slow to make (a few milliseconds), so use it inside a `Ui.lazy`.
-}
smooth : { width : Int, tint : Color, uiScale : Units.UiScale } -> LargeData (List VectorEditor.Shape.Layer) -> Ui.Element id
smooth { width, tint, uiScale } file =
    let
        pixels =
            width * Units.scaleInt uiScale
    in
    Ui.image
        { size = Coord.xy width width
        , scale = 1 / toFloat (Units.scaleInt uiScale)
        , image =
            Image.fromPixels
                { width = pixels
                , height = pixels
                , pixels =
                    LargeData.get file
                        |> List.map (\layer -> { layer | color = Color.multiply tint layer.color })
                        |> VectorEditor.Shape.pixels pixels
                }
        , sampling = Sprite.Nearest
        }


decodePainting : Wire.Decoder Painting
decodePainting =
    Wire.decodeBytes
        |> Bytes.Decode.andThen
            (\bytes ->
                case WebP.decode bytes of
                    Just picture ->
                        let
                            pixels =
                                WebP.toPixels picture
                        in
                        Bytes.Decode.succeed { width = pixels.width, height = pixels.height, image = Image.fromPixels pixels }

                    Nothing ->
                        Wire.fail
            )


decodeLayers : Wire.Decoder (List VectorEditor.Shape.Layer)
decodeLayers =
    Wire.decodeBytes
        |> Bytes.Decode.andThen
            (\bytes ->
                case Bytes.Decode.decode (Bytes.Decode.string (Bytes.width bytes)) bytes |> Maybe.andThen VectorEditor.Shape.decode of
                    Just layers ->
                        Bytes.Decode.succeed layers

                    Nothing ->
                        Wire.fail
            )


{-| Where code uses a picture (`Code.drawingUsages`), one use to a line: a button that
goes there, in a viewport `height` tall and `width` wide. Both editors show it.
-}
usagesList :
    { viewport : id, button : Int -> id, width : Int, height : Int, found : List Code.Index.Usage }
    -> Ui.Element id
usagesList config =
    Ui.viewport
        { id = config.viewport, viewportHeight = Units.ui config.height }
        (Ui.column 4
            (if List.isEmpty config.found then
                [ Ui.colorText Color.dimTextColor "Not used in code" ]

             else
                List.indexedMap
                    (\index usage ->
                        Ui.button { id = config.button index, pad = Ui.padXY 8 3 }
                            (Ui.text
                                (Sprite.ellipsis
                                    Sprite.Small
                                    (Sprite.Sans Sprite.Regular)
                                    (Units.ui (config.width - 24))
                                    (usage.module_ ++ ":" ++ String.fromInt (usage.line + 1) ++ "  " ++ usage.text)
                                )
                            )
                    )
                    config.found
            )
        )



-- THE MODULE ASSETS.DRAWINGS


{-| The name of a picture's function: spaces become underscores, anything
but ASCII letters, digits and underscores is left out, and "sprite\\_" goes first, so it
starts with a lowercase letter. Two names can give the same function (then Assets.Drawings
keeps one of them: `withSaved`).
-}
identifier : String -> String
identifier name =
    "sprite_"
        ++ String.filter
            (\char -> (Char.isAlphaNum char && Char.toCode char < 128) || char == '_')
            (String.replace " " "_" name)


{-| Where a commit puts the picture's file.
-}
assetPath : Entry -> String
assetPath entry =
    "elm/assets/Drawings/" ++ entry.function ++ extension entry.kind


extension : Kind -> String
extension kind =
    case kind of
        Painted ->
            ".webp"

        Vector ->
            ".json"


{-| The entries with a picture just saved: it takes the place of the one with its
function name, if any.
-}
withSaved : Entry -> List Entry -> List Entry
withSaved entry entries =
    entry :: List.filter (\other -> other.function /= entry.function) entries


{-| The entries without the picture's: the one with its function name and key.
-}
without : { a | name : String, key : String } -> List Entry -> List Entry
without picture entries =
    List.filter (\other -> other.function /= identifier picture.name || other.key /= picture.key) entries


{-| The text of the module Assets.Drawings with these pictures, one function each, in order
of their names. tools/assets/gen.js writes the same text once their files are in
elm/assets/Drawings, so change both together.
-}
drawingsModule : List Entry -> String
drawingsModule entries =
    let
        sorted : List Entry
        sorted =
            List.sortBy .function entries

        function : Entry -> String
        function entry =
            let
                ( type_, reader ) =
                    case entry.kind of
                        Painted ->
                            ( "Drawing.Painting", "painted" )

                        Vector ->
                            ( "(List VectorEditor.Shape.Layer)", "vectorFile" )
            in
            "\n\n{-| "
                ++ assetPath entry
                ++ "\n-}\n"
                ++ entry.function
                ++ " : LargeData "
                ++ type_
                ++ "\n"
                ++ entry.function
                ++ " =\n    Drawing."
                ++ reader
                ++ " \""
                ++ entry.key
                ++ "\"\n"
    in
    "module Assets.Drawings exposing ("
        ++ (if List.isEmpty sorted then
                ".."

            else
                String.join ", " (List.map .function sorted)
           )
        ++ ")\n\n{-| The pictures saved in Paint and the Vector editor, each read from disk the first time it is used.\nGENERATED by `make` (tools/assets/gen.js), and by Elm OS when a picture is saved (Drawing.elm): don't edit this.\n-}\n\nimport Drawing\nimport LargeData exposing (LargeData)\nimport VectorEditor.Shape\n"
        ++ String.concat (List.map function sorted)


{-| The pictures a text of Assets.Drawings has (`drawingsModule`'s): one for each function's
two last lines.
-}
entriesOf : String -> List Entry
entriesOf text =
    let
        lines : List String
        lines =
            String.lines text

        entry : String -> String -> Maybe Entry
        entry heading body =
            case ( String.split " =" heading, String.split "\"" body ) of
                ( [ function, "" ], [ "    Drawing.painted ", key, "" ] ) ->
                    Just { kind = Painted, function = function, key = key }

                ( [ function, "" ], [ "    Drawing.vectorFile ", key, "" ] ) ->
                    Just { kind = Vector, function = function, key = key }

                _ ->
                    Nothing
    in
    List.map2 entry lines (List.drop 1 lines)
        |> List.filterMap identity
