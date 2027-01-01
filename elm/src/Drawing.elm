module Drawing exposing
    ( Entry
    , Kind(..)
    , Listed
    , Painting
    , Saved
    , Status(..)
    , assetFile
    , assetName
    , assetPath
    , builtIn
    , drawingsModule
    , entriesOf
    , entryOf
    , fileNamed
    , firstByName
    , identifier
    , keepCommitted
    , listed
    , painted
    , painting
    , save
    , smooth
    , smoothLayers
    , statusText
    , uncommitted
    , unsavedAssets
    , usagesList
    , vector
    , vectorFile
    , vectorLayers
    , vectorThumbnail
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
import Coord exposing (Coord)
import Image exposing (Image)
import LargeData exposing (LargeData)
import SeqDict
import Sha256
import SourceCode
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



-- THE PICTURES IN ELM/ASSETS


{-| The pictures built into the running program: those of the Assets.Drawings it was made from.
-}
builtIn : List Entry
builtIn =
    SeqDict.get "Assets.Drawings" SourceCode.sourceCode
        |> Maybe.map entriesOf
        |> Maybe.withDefault []


{-| Those of `builtIn` (`assets`) that an editor of this kind lists beside its saved pictures:
Assets.Drawings has one function for a name, so a picture saved in either editor under the same
one takes its place.
-}
unsavedAssets : Kind -> List Entry -> List Entry -> List Entry
unsavedAssets kind saved assets =
    List.filter
        (\asset -> asset.kind == kind && not (List.any (\other -> other.function == asset.function) saved))
        assets


{-| The name an editor shows for a picture of elm/assets: saving under it gives the same function.
-}
assetName : Entry -> String
assetName entry =
    String.replace "_" " " (String.dropLeft 7 entry.function)


{-| The file of a picture of elm/assets.
-}
assetFile : Entry -> LargeData Bytes
assetFile entry =
    Wire.asset "Bytes.Bytes" Wire.decodeBytes entry.key


{-| The file of the picture an editor of this kind lists under this name: the saved one, or
else the one in elm/assets.
-}
fileNamed : Kind -> String -> List Saved -> Maybe (LargeData Bytes)
fileNamed kind name saved =
    case List.filter (\picture -> picture.name == name) saved of
        picture :: _ ->
            Just picture.file

        [] ->
            List.filter (\asset -> asset.kind == kind && asset.function == identifier name) builtIn
                |> List.head
                |> Maybe.map assetFile



-- WHAT THE EDITORS LIST


{-| How a picture an editor lists differs from the one in the last commit.
-}
type Status
    = Unchanged
      -- No commit has it.
    | New
      -- Saved again since. `canRevert` when the committed file is still at hand.
    | Changed { canRevert : Bool }


{-| A picture as an editor lists it: saved on this computer or in elm/assets, or both, which
is one picture. `size` is only known for saved ones.
-}
type alias Listed =
    { name : String, file : LargeData Bytes, size : Maybe ( Int, Int ), status : Status }


{-| The pictures an editor of this kind lists: its saved ones, then those of elm/assets that
neither editor has saved. `elsewhere` are the other editor's, `assets` is `builtIn`, and
`current` and `head` are the pictures of Assets.Drawings in the Code app and in its commit.
A picture deleted and not yet committed isn't in `current`.
-}
listed :
    Kind
    -> { saved : List Saved, elsewhere : List Saved, assets : List Entry, current : List Entry, head : List Entry }
    -> List Listed
listed kind pictures =
    let
        everySaved : List Saved
        everySaved =
            pictures.saved ++ pictures.elsewhere

        status : String -> String -> Status
        status function key =
            case List.filter (\entry -> entry.function == function) pictures.head of
                committed :: _ ->
                    if committed.key == key then
                        Unchanged

                    else
                        Changed
                            { canRevert =
                                List.any (\other -> other.key == committed.key) everySaved
                                    || List.any (\other -> other.key == committed.key) pictures.assets
                            }

                [] ->
                    New

        savedRows : List Listed
        savedRows =
            List.map
                (\picture ->
                    { name = picture.name
                    , file = picture.file
                    , size = Just ( picture.width, picture.height )
                    , status = status (identifier picture.name) picture.key
                    }
                )
                (firstByName pictures.saved)

        assetRows : List Listed
        assetRows =
            unsavedAssets kind (List.map (entryOf kind) everySaved) pictures.assets
                |> List.filter (\asset -> List.any (\entry -> entry.function == asset.function) pictures.current)
                |> List.map
                    (\asset ->
                        { name = assetName asset, file = assetFile asset, size = Nothing, status = Unchanged }
                    )
    in
    savedRows ++ assetRows


{-| What an editor says about a picture that isn't as committed.
-}
statusText : Status -> String
statusText status =
    case status of
        Unchanged ->
            ""

        New ->
            "not committed"

        Changed _ ->
            "changed"


{-| Each name's first picture: the others are copies the last commit has, kept behind a newer
save (`keepCommitted`).
-}
firstByName : List { a | name : String } -> List { a | name : String }
firstByName pictures =
    case pictures of
        first :: rest ->
            first :: firstByName (List.filter (\other -> other.name /= first.name) rest)

        [] ->
            []


{-| After an editor's saved pictures went from `before` to `after`: a picture the last commit
(`head`) has, saved over since, is kept behind the new one, to go back to.
-}
keepCommitted : Kind -> List Entry -> List Saved -> List Saved -> List Saved
keepCommitted kind head before after =
    after
        ++ List.filter
            (\old ->
                List.member (entryOf kind old) head
                    && not (List.any (\new -> new.key == old.key && new.name == old.name) after)
                    && List.any (\new -> new.name == old.name) after
            )
            before


{-| The saved pictures a program that starts keeps: not those that are both committed
(`head`) and built into it (`assets`), which elm/assets has now. A build made here with
pictures no commit has keeps them.
-}
uncommitted : Kind -> List Entry -> List Entry -> List Saved -> List Saved
uncommitted kind assets head saved =
    List.filter
        (\picture ->
            not (List.member (entryOf kind picture) assets && List.member (entryOf kind picture) head)
        )
        saved



-- DRAWING THEM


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
smooth :
    { width : Int, tint : Color, uiScale : Units.UiScale }
    -> LargeData (List VectorEditor.Shape.Layer)
    -> Ui.Element id
smooth config file =
    smoothLayers config (LargeData.get file)


{-| `smooth` for a drawing that isn't in a file, such as the one being edited.
-}
smoothLayers : { width : Int, tint : Color, uiScale : Units.UiScale } -> List VectorEditor.Shape.Layer -> Ui.Element id
smoothLayers { width, tint, uiScale } layers =
    let
        pixels =
            width * Units.scaleInt uiScale
    in
    Ui.image
        { size = Coord.xy width width
        , scale = 1 / toFloat (Units.scaleInt uiScale)
        , image =
            List.map (\layer -> { layer | color = Color.multiply tint layer.color }) layers
                |> VectorEditor.Shape.pixels pixels
                |> Image.fromArray pixels pixels
                |> Image.fromPixels
        , sampling = Sprite.Nearest
        }


{-| A square drawing as tall as the box, over the grey that shows what is see-through. Made
at twice the size it is shown at, so that its edges are smooth on either scale of screen.
Slow to make, so it goes through a `Ui.lazy`.
-}
vectorThumbnail : Coord Units.UiPixels -> LargeData Bytes -> Ui.Element id
vectorThumbnail box text =
    case vectorLayers text of
        Just layers ->
            let
                side : Int
                side =
                    Coord.yRaw box

                square : Coord Units.UiPixels
                square =
                    Coord.xy side side
            in
            Ui.center { size = box }
                (Ui.inFront
                    [ ( Coord.origin
                      , Ui.triangles
                            { size = square
                            , triangles =
                                Sprite.rectangle
                                    (Color.checkerColor True)
                                    { topLeft = Coord.origin, bottomRight = square }
                                    Coord.origin
                                    square
                            }
                      )
                    , ( Coord.origin
                      , Ui.image
                            { size = square
                            , scale = 0.5
                            , image =
                                Image.fromPixels
                                    (Image.fromArray
                                        (2 * side)
                                        (2 * side)
                                        (VectorEditor.Shape.pixels (2 * side) layers)
                                    )
                            , sampling = Sprite.Linear
                            }
                      )
                    ]
                )

        Nothing ->
            Ui.center { size = box } (Ui.text "?")


{-| What a Vector editor file holds.
-}
vectorLayers : LargeData Bytes -> Maybe (List VectorEditor.Shape.Layer)
vectorLayers text =
    LargeData.decodeBytes (Bytes.Decode.string (LargeData.width text)) text
        |> Maybe.andThen VectorEditor.Shape.decode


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
                        Bytes.Decode.succeed
                            { width = pixels.width, height = pixels.height, image = Image.fromPixels pixels }

                    Nothing ->
                        Wire.fail
            )


decodeLayers : Wire.Decoder (List VectorEditor.Shape.Layer)
decodeLayers =
    Wire.decodeBytes
        |> Bytes.Decode.andThen
            (\bytes ->
                case
                    Bytes.Decode.decode (Bytes.Decode.string (Bytes.width bytes)) bytes
                        |> Maybe.andThen VectorEditor.Shape.decode
                of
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
