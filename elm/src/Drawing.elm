module Drawing exposing
    ( Drawing
    , Entry
    , Kind(..)
    , Saved
    , assetPath
    , drawingsModule
    , entriesOf
    , entryOf
    , identifier
    , name
    , painted
    , save
    , size
    , smooth
    , usagesList
    , vector
    , view
    , withSaved
    , without
    )

{-| Pictures saved in Paint and the Vector editor, for code to draw: each saved picture is
a function of the generated module Drawings (`drawingsModule`), named after it, such as
`Drawings.sprite_My_cat`, which `view` draws.

A saved picture is a file: a lossless WebP from Paint (WebPEncode), a JSON file from the Vector editor
(VectorEditor.Shape). The Model keeps it as `LargeData Bytes`, which a snapshot writes to
the program's own files under the SHA-256 of its bytes as Wire writes them (its length,
then itself). tools/assets/gen.js names each file of elm/assets the same way, so the key
in Drawings (`key`) finds the file either way: in the program's own files while the
picture is only saved here, and in the build's assets once a commit has put it in
elm/assets/Drawings (`assetPath`). So the same Drawings works before and after a commit.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code.Index
import Color exposing (Color)
import Coord exposing (Coord)
import Image exposing (Image)
import LargeData exposing (LargeData)
import Sha256
import Sprite
import Ui
import Units
import VectorEditor.Shape
import WebP
import Wire


{-| A picture to draw, made by the functions of Drawings.
-}
type Drawing
    = Drawing Entry


type Kind
    = Painted
    | Vector


{-| A saved picture, as Drawings has it: what it is, its name (as typed when it was saved),
its key, and its size in pixels (a vector picture is Shape.frame's size).
-}
type alias Entry =
    { kind : Kind
    , name : String
    , key : String
    , width : Int
    , height : Int
    }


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


{-| What Drawings has for a saved picture.
-}
entryOf : Kind -> Saved -> Entry
entryOf kind saved =
    { kind = kind, name = saved.name, key = saved.key, width = saved.width, height = saved.height }


{-| A picture from Paint, `width` x `height` pixels. Drawings calls this.
-}
painted : Int -> Int -> String -> String -> Drawing
painted width height key name_ =
    Drawing { kind = Painted, name = name_, key = key, width = width, height = height }


{-| A picture from the Vector editor. Drawings calls this.
-}
vector : String -> String -> Drawing
vector key name_ =
    Drawing { kind = Vector, name = name_, key = key, width = round VectorEditor.Shape.frame.size, height = round VectorEditor.Shape.frame.size }


{-| The name the picture was saved under.
-}
name : Drawing -> String
name (Drawing entry) =
    entry.name


{-| Its size in pixels at a scale of 1.
-}
size : Drawing -> Coord Units.UiPixels
size (Drawing entry) =
    Coord.xy entry.width entry.height


{-| The picture, `scale` UI pixels to a pixel of it (a vector picture is sharp at any
scale). Its file is read the first time it is drawn.
-}
view : Float -> Drawing -> Ui.Element id
view scale (Drawing entry) =
    let
        shown : Coord Units.UiPixels
        shown =
            Coord.xy (round (toFloat entry.width * scale)) (round (toFloat entry.height * scale))
    in
    case entry.kind of
        Painted ->
            Ui.image
                { size = shown
                , scale = scale
                , image = LargeData.get (Wire.asset "Drawing.Painted" webpImage entry.key)
                , sampling = Sprite.Nearest
                }

        Vector ->
            Ui.triangles
                { size = shown
                , triangles =
                    LargeData.get (Wire.asset "Drawing.Vector" vectorLayers entry.key)
                        |> VectorEditor.Shape.triangles scale
                        |> List.map (\( color, ( a, b, c ) ) -> Sprite.triangle color ( a.x, a.y ) ( b.x, b.y ) ( c.x, c.y ))
                }


{-| A vector picture, `width` UI pixels across, with smooth edges on a display of this scale,
which `view` doesn't have. `tint` multiplies its colours: its white parts are drawn in
`tint`, its black ones stay black. It is quick to draw, but slow to make (a few
milliseconds), so use it inside a `Ui.lazy`. (A picture from Paint is drawn as `view` does.)
-}
smooth : { width : Int, tint : Color, uiScale : Units.UiScale } -> Drawing -> Ui.Element id
smooth { width, tint, uiScale } (Drawing entry) =
    case entry.kind of
        Painted ->
            view (toFloat width / toFloat entry.width) (Drawing entry)

        Vector ->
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
                            LargeData.get (Wire.asset "Drawing.Vector" vectorLayers entry.key)
                                |> List.map (\layer -> { layer | color = Color.multiply tint layer.color })
                                |> VectorEditor.Shape.pixels pixels
                        }
                , sampling = Sprite.Nearest
                }


webpImage : Wire.Decoder Image
webpImage =
    Wire.decodeBytes
        |> Bytes.Decode.andThen
            (\bytes ->
                case WebP.decode bytes of
                    Just picture ->
                        Bytes.Decode.succeed (Image.fromPixels (WebP.toPixels picture))

                    Nothing ->
                        Wire.fail
            )


vectorLayers : Wire.Decoder (List VectorEditor.Shape.Layer)
vectorLayers =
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



-- THE DRAWINGS MODULE


{-| The name of a picture's function in Drawings: spaces become underscores, anything
but ASCII letters, digits and underscores is left out, and "sprite\_" goes first, so it
starts with a lowercase letter. Two names can give the same function (then Drawings
keeps one of them: `withSaved`).
-}
identifier : String -> String
identifier name_ =
    "sprite_"
        ++ String.filter
            (\char -> (Char.isAlphaNum char && Char.toCode char < 128) || char == '_')
            (String.replace " " "_" name_)


{-| Where a commit puts the picture's file.
-}
assetPath : Entry -> String
assetPath entry =
    "elm/assets/Drawings/"
        ++ identifier entry.name
        ++ (case entry.kind of
                Painted ->
                    ".webp"

                Vector ->
                    ".json"
           )


{-| The entries with a picture just saved: it takes the place of the one with its
function name, if any.
-}
withSaved : Entry -> List Entry -> List Entry
withSaved entry entries =
    entry :: List.filter (\other -> identifier other.name /= identifier entry.name) entries


{-| The entries without the picture's: the one with its function name and key.
-}
without : { a | name : String, key : String } -> List Entry -> List Entry
without picture entries =
    List.filter (\other -> identifier other.name /= identifier picture.name || other.key /= picture.key) entries


{-| The text of the module Drawings with these pictures, one function each (the first
picture of those that would have the same function name), in order of their names.
-}
drawingsModule : List Entry -> String
drawingsModule entries =
    let
        unique : List Entry
        unique =
            List.foldl
                (\entry kept ->
                    if List.any (\other -> identifier other.name == identifier entry.name) kept then
                        kept

                    else
                        entry :: kept
                )
                []
                entries
                |> List.sortBy (\entry -> identifier entry.name)

        all : String
        all =
            case unique of
                [] ->
                    "    []\n"

                _ ->
                    "    [ "
                        ++ String.join "\n    , " (List.map (\entry -> "( " ++ literal entry.name ++ ", " ++ identifier entry.name ++ " )") unique)
                        ++ "\n    ]\n"

        function : Entry -> String
        function entry =
            let
                id : String
                id =
                    identifier entry.name
            in
            "\n\n{-| "
                ++ (case entry.kind of
                        Painted ->
                            "Drawn in Paint"

                        Vector ->
                            "Drawn in the Vector editor"
                   )
                ++ ": "
                ++ assetPath entry
                ++ " once committed.\n-}\n"
                ++ id
                ++ " : Drawing\n"
                ++ id
                ++ " =\n    "
                ++ (case entry.kind of
                        Painted ->
                            "Drawing.painted " ++ String.fromInt entry.width ++ " " ++ String.fromInt entry.height ++ " "

                        Vector ->
                            "Drawing.vector "
                   )
                ++ literal entry.key
                ++ " "
                ++ literal entry.name
                ++ "\n"
    in
    "module Drawings exposing ("
        ++ String.join ", " ("all" :: List.map (\entry -> identifier entry.name) unique)
        ++ ")\n\n{-| The pictures saved in Paint and the Vector editor, to draw with Drawing.view.\nGENERATED by Elm OS when a picture is saved (Drawing.drawingsModule): don't edit this.\n-}\n\nimport Drawing exposing (Drawing)\n\n\n{-| Every picture here, by its name.\n-}\nall : List ( String, Drawing )\nall =\n"
        ++ all
        ++ String.concat (List.map function unique)


{-| An Elm string literal.
-}
literal : String -> String
literal text =
    "\""
        ++ String.concat
            (List.map
                (\char ->
                    case char of
                        '"' ->
                            "\\\""

                        '\\' ->
                            "\\\\"

                        '\n' ->
                            "\\n"

                        '\t' ->
                            "\\t"

                        '\u{000D}' ->
                            "\\r"

                        _ ->
                            String.fromChar char
                )
                (String.toList text)
            )
        ++ "\""


{-| The pictures a text of Drawings has (`drawingsModule`'s): one for each line that
calls Drawing.painted or Drawing.vector.
-}
entriesOf : String -> List Entry
entriesOf text =
    String.lines text
        |> List.filterMap
            (\line ->
                if String.startsWith "    Drawing.painted " line then
                    case String.words (String.dropLeft 20 line) of
                        width :: height :: key :: _ ->
                            Maybe.map3
                                (\w h name_ -> { kind = Painted, name = name_, key = unquote key, width = w, height = h })
                                (String.toInt width)
                                (String.toInt height)
                                (afterWords 3 (String.dropLeft 20 line) |> Maybe.map unquote)

                        _ ->
                            Nothing

                else if String.startsWith "    Drawing.vector " line then
                    case String.words (String.dropLeft 19 line) of
                        key :: _ ->
                            afterWords 1 (String.dropLeft 19 line)
                                |> Maybe.map
                                    (\name_ ->
                                        { kind = Vector
                                        , name = unquote name_
                                        , key = unquote key
                                        , width = round VectorEditor.Shape.frame.size
                                        , height = round VectorEditor.Shape.frame.size
                                        }
                                    )

                        _ ->
                            Nothing

                else
                    Nothing
            )


{-| What follows the first `n` words (each followed by one space).
-}
afterWords : Int -> String -> Maybe String
afterWords n text =
    if n <= 0 then
        Just text

    else
        case String.indexes " " text of
            first :: _ ->
                afterWords (n - 1) (String.dropLeft (first + 1) text)

            [] ->
                Nothing


{-| The text of an Elm string literal (as `literal` writes them).
-}
unquote : String -> String
unquote quoted =
    let
        go : List Char -> List Char -> String
        go chars out =
            case chars of
                '\\' :: escaped :: rest ->
                    go rest
                        ((case escaped of
                            'n' ->
                                '\n'

                            't' ->
                                '\t'

                            'r' ->
                                '\u{000D}'

                            other ->
                                other
                         )
                            :: out
                        )

                char :: rest ->
                    go rest (char :: out)

                [] ->
                    String.fromList (List.reverse out)
    in
    go (String.toList (String.slice 1 -1 (String.trim quoted))) []
