module WebViewer exposing
    ( Block(..)
    , ImageState(..)
    , Mode(..)
    , Model
    , Next(..)
    , Page(..)
    , PageImage
    , Picture
    , RequestId(..)
    , go
    , gotHttpRequest
    , gotPicture
    , init
    , normaliseUrl
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , pageText
    , requestIdToString
    , stringToRequestId
    , urlStyle
    , view
    )

{-| The website viewer: type an address, and it fetches the page and shows it as the
text in it with its pictures (`pageBlocks`), or as the raw HTML string.

It shows one page at a time and has no links, scripts or styles: it is a way to look at
what a server sends. Pictures are PNG and JPEG (Png.elm, Jpeg.elm), fetched once the
page is in (each address once, however often the page shows it), decoded in a worker
process (Workers.elm), as that takes a while, and kept as LargeData.

-}

import App
import Array exposing (Array)
import Bytes exposing (Bytes)
import Color exposing (Color)
import Coord exposing (Coord)
import Effect
import HtmlParser
import Keyboard
import LargeData exposing (LargeData)
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Picture
import WebViewer.Types


type alias Model =
    { mode : Mode
    , page : Page

    -- How many pages have been asked for. A reply for an earlier one is ignored.
    , requestCount : Int
    }


type Mode
    = TextMode
    | HtmlMode


type Page
    = NoPage
    | Loading String
    | Loaded { url : String, status : Int, html : String, blocks : List Block, images : Array PageImage }
    | Failed { url : String, error : String }


{-| A piece of a page's text view: a paragraph's text, or a picture (by its place in the
page's `images`).
-}
type Block
    = TextBlock String
    | ImageBlock Int


{-| A picture on a page: where it is from, its alternative text, and how fetching it went.
-}
type alias PageImage =
    { url : String
    , alt : String
    , state : ImageState
    }


type ImageState
    = ImageLoading
    | ImageLoaded (LargeData Picture)
    | ImageFailed String


{-| A decoded picture (WebViewer.Picture).
-}
type alias Picture =
    WebViewer.Picture.Picture


{-| A request the viewer makes: a page (by the count of pages asked for), or a picture
on it (the page's count, and the picture's place in its `images`).
-}
type RequestId
    = PageRequest Int
    | ImageRequest Int Int


{-| What the viewer asks Main to do next: fetch a page or picture, or decode a fetched
picture in a worker (`WebViewer.Picture.decode`, answered with `gotPicture`).
-}
type Next
    = Fetch RequestId String
    | Decode RequestId (LargeData Bytes)


{-| How many pictures of a page are fetched at most.
-}
maxImages : Int
maxImages =
    40


init : Model
init =
    { mode = TextMode, page = NoPage, requestCount = 0 }



-- UPDATE


{-| The window opened.
-}
onAppOpen : App.Event -> Model -> App.Update Model Next
onAppOpen =
    App.unchanged


{-| The window closed.
-}
onAppClose : App.Event -> Model -> App.Update Model Next
onAppClose =
    App.unchanged


{-| A click on one of the app's elements. The Go button loads the address typed in the
box, which Ui keeps.
-}
onClick : App.Event -> WebViewer.Types.UiId -> Model -> App.Update Model Next
onClick event uiId model =
    case uiId of
        WebViewer.Types.UrlInput ->
            App.unchanged event model |> App.focus (Just urlInputId)

        WebViewer.Types.GoButton ->
            goTyped event model

        _ ->
            App.unchanged event (click uiId model)


{-| A key typed in the address box: Enter loads the page.
-}
onKey : App.Event -> App.KeyPress -> Model -> App.Update Model Next
onKey event press model =
    if event.uiState.focus /= Just urlInputId then
        App.unchanged event model

    else if press.key == Keyboard.Enter && not event.ctrl then
        goTyped event model

    else
        App.singleLineKey { secret = False } urlInputId event press model


{-| Loads the page whose address is in the box.
-}
goTyped : App.Event -> Model -> App.Update Model Next
goTyped event model =
    let
        ( model2, request ) =
            go (Ui.getTextInput urlInputId event.uiState |> .current |> .text) model
    in
    App.unchanged event model2
        |> App.withEffects
            (case request of
                Just ( request2, url ) ->
                    [ Fetch request2 url ]

                Nothing ->
                    []
            )


urlInputId : UiId
urlInputId =
    UiId.WebViewer WebViewer.Types.UrlInput


click : WebViewer.Types.UiId -> Model -> Model
click uiId model =
    case uiId of
        WebViewer.Types.TextModeButton ->
            { model | mode = TextMode }

        WebViewer.Types.HtmlModeButton ->
            { model | mode = HtmlMode }

        WebViewer.Types.UrlInput ->
            model

        WebViewer.Types.GoButton ->
            model

        WebViewer.Types.TextViewport ->
            model

        WebViewer.Types.HtmlViewport ->
            model


{-| What was typed as a URL: trimmed, with <https://> in front when it has no scheme.
Nothing if nothing was typed.
-}
normaliseUrl : String -> Maybe String
normaliseUrl typed =
    case String.trim typed of
        "" ->
            Nothing

        url ->
            if String.contains "://" url then
                Just url

            else
                Just ("https://" ++ url)


{-| A request's id in the HTTP effect: the count of pages asked for so far, and for a
picture its place on the page.
-}
requestIdToString : RequestId -> String
requestIdToString requestId =
    case requestId of
        PageRequest count ->
            String.fromInt count

        ImageRequest count index ->
            String.fromInt count ++ "_" ++ String.fromInt index


stringToRequestId : List String -> Maybe RequestId
stringToRequestId parts =
    case parts of
        [ count ] ->
            String.toInt count |> Maybe.map PageRequest

        [ count, index ] ->
            Maybe.map2 ImageRequest (String.toInt count) (String.toInt index)

        _ ->
            Nothing


{-| Starts loading what was typed in the address box: the new model, and the id and URL
of the request to make (Nothing if nothing was typed).
-}
go : String -> Model -> ( Model, Maybe ( RequestId, String ) )
go typed model =
    case normaliseUrl typed of
        Just url ->
            ( { model | page = Loading url, requestCount = model.requestCount + 1 }
            , Just ( PageRequest (model.requestCount + 1), url )
            )

        Nothing ->
            ( model, Nothing )


{-| An answer to one of the viewer's requests: the new model, and what to do next (fetch
a page's pictures, or decode one).
-}
gotHttpRequest : RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Next )
gotHttpRequest requestId result model =
    case requestId of
        PageRequest count ->
            case model.page of
                Loading url ->
                    if count == model.requestCount then
                        gotPage count url result model

                    else
                        ( model, [] )

                NoPage ->
                    ( model, [] )

                Loaded _ ->
                    ( model, [] )

                Failed _ ->
                    ( model, [] )

        ImageRequest count index ->
            case model.page of
                Loaded page ->
                    if count == model.requestCount then
                        case fetchedImage result of
                            Ok body ->
                                ( model, [ Decode requestId body ] )

                            Err error ->
                                ( { model | page = Loaded (setImage index (ImageFailed error) page) }, [] )

                    else
                        ( model, [] )

                NoPage ->
                    ( model, [] )

                Loading _ ->
                    ( model, [] )

                Failed _ ->
                    ( model, [] )


gotPage : Int -> String -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Next )
gotPage count url result model =
    case result of
        Ok data ->
            case Effect.bodyToString data.body of
                Just html ->
                    let
                        ( blocks, sources ) =
                            pageBlocks html

                        images : List PageImage
                        images =
                            List.take maxImages sources
                                |> List.map
                                    (\( src, alt ) ->
                                        { url = resolveUrl url src
                                        , alt = alt
                                        , state = ImageLoading
                                        }
                                    )
                    in
                    ( { model
                        | page =
                            Loaded
                                { url = url
                                , status = data.status
                                , html = html
                                , blocks = List.filter (isShown (List.length images)) blocks
                                , images = Array.fromList images
                                }
                      }
                    , List.indexedMap (\index image -> ( index, image.url )) images
                        |> List.foldl
                            (\( index, imageUrl ) ( seen, fetches ) ->
                                if List.member imageUrl seen then
                                    ( seen, fetches )

                                else
                                    ( imageUrl :: seen, Fetch (ImageRequest count index) imageUrl :: fetches )
                            )
                            ( [], [] )
                        |> Tuple.second
                        |> List.reverse
                    )

                Nothing ->
                    ( { model | page = Failed { url = url, error = "The page isn't text (" ++ String.fromInt data.status ++ ")." } }
                    , []
                    )

        Err error ->
            ( { model | page = Failed { url = url, error = Effect.httpErrorToString error } }, [] )


isShown : Int -> Block -> Bool
isShown imageCount block =
    case block of
        TextBlock _ ->
            True

        ImageBlock index ->
            index < imageCount


{-| A worker's answer to a `Decode`: the picture, or why it couldn't be decoded. A page
showing a picture more than once gets it for each place.
-}
gotPicture : RequestId -> Result String Picture -> Model -> Model
gotPicture requestId result model =
    case requestId of
        ImageRequest count index ->
            case model.page of
                Loaded page ->
                    if count == model.requestCount then
                        { model
                            | page =
                                Loaded
                                    (setImage
                                        index
                                        (case result of
                                            Ok picture ->
                                                ImageLoaded (LargeData.set picture)

                                            Err error ->
                                                ImageFailed error
                                        )
                                        page
                                    )
                        }

                    else
                        model

                NoPage ->
                    model

                Loading _ ->
                    model

                Failed _ ->
                    model

        PageRequest _ ->
            model


{-| Sets the state of the picture at `index`, and of every other one on the page from the
same address (which was fetched once).
-}
setImage : Int -> ImageState -> { a | images : Array PageImage } -> { a | images : Array PageImage }
setImage index state page =
    case Array.get index page.images of
        Just image ->
            { page
                | images =
                    Array.map
                        (\other ->
                            if other.url == image.url then
                                { other | state = state }

                            else
                                other
                        )
                        page.images
            }

        Nothing ->
            page


{-| A fetched picture's bytes, or why there are none.
-}
fetchedImage : Result Effect.HttpError Effect.HttpResponse -> Result String (LargeData Bytes)
fetchedImage result =
    case result of
        Ok data ->
            if data.status < 200 || data.status >= 300 then
                Err ("status " ++ String.fromInt data.status)

            else
                Ok data.body

        Err error ->
            Err (Effect.httpErrorToString error)


{-| A picture's address on a page at `pageUrl`: as it is if it is a whole URL, else
relative to the page.
-}
resolveUrl : String -> String -> String
resolveUrl pageUrl src0 =
    let
        src =
            String.replace "&amp;" "&" (String.trim src0)

        scheme =
            case String.split "://" pageUrl of
                first :: _ ->
                    first

                [] ->
                    "https"

        afterScheme =
            String.dropLeft (String.length scheme + 3) pageUrl

        origin =
            scheme ++ "://" ++ (String.split "/" afterScheme |> List.head |> Maybe.withDefault "")

        withoutQuery =
            String.split "?" pageUrl |> List.head |> Maybe.withDefault pageUrl

        directory =
            if String.contains "/" afterScheme then
                String.split "/" withoutQuery |> List.reverse |> List.drop 1 |> List.reverse |> String.join "/"

            else
                withoutQuery
    in
    if String.contains "://" src then
        src

    else if String.startsWith "//" src then
        scheme ++ ":" ++ src

    else if String.startsWith "/" src then
        origin ++ src

    else
        directory ++ "/" ++ src



-- THE TEXT OF A PAGE


{-| The text in an HTML page: no tags, no scripts or styles, character references
decoded, spaces collapsed. A paragraph, heading, list item, table row and the like
start a new line (a blank line between paragraphs), a `<br>` ends one.
-}
pageText : String -> String
pageText html =
    pageLines html
        |> List.filter (\line -> not (String.startsWith imageMark line))
        |> dropExtraBlankLines
        |> String.join "\n"


pageLines : String -> List String
pageLines html =
    HtmlParser.parse html
        |> List.foldr textOf []
        |> resolveBreaks
        |> String.split "\n"
        |> List.map (\line -> String.words line |> String.join " ")


{-| The page as `pageText` has it, with each picture (`<img>`) as a block of its own, and
the pictures' addresses (as written in the page) and alternative texts, in order.
-}
pageBlocks : String -> ( List Block, List ( String, String ) )
pageBlocks html =
    let
        step : String -> { blocks : List Block, text : List String, images : List ( String, String ) } -> { blocks : List Block, text : List String, images : List ( String, String ) }
        step line acc =
            if String.startsWith imageMark line then
                case String.split imageMark line of
                    [ _, src, alt ] ->
                        { blocks = ImageBlock (List.length acc.images) :: textBlock acc.text acc.blocks
                        , text = []
                        , images = ( src, alt ) :: acc.images
                        }

                    _ ->
                        acc

            else
                { acc | text = line :: acc.text }

        textBlock : List String -> List Block -> List Block
        textBlock reversedLines blocks =
            case dropExtraBlankLines (List.reverse reversedLines) of
                [] ->
                    blocks

                lines ->
                    TextBlock (String.join "\n" lines) :: blocks

        done =
            List.foldl step { blocks = [], text = [], images = [] } (pageLines html)
    in
    ( List.reverse (textBlock done.text done.blocks), List.reverse done.images )


{-| Marks in the text for where a block starts or ends: a line break, or a blank line.
Several in a row make just one of the larger (`resolveBreaks`).
-}
lineBreak : String
lineBreak =
    "\u{0001}"


blankLine : String
blankLine =
    "\u{0002}"


{-| Starts a line that is a picture: the mark, its address, the mark, its alternative text.
-}
imageMark : String
imageMark =
    "\u{0003}"


textOf : HtmlParser.Node -> List String -> List String
textOf node acc =
    case node of
        HtmlParser.Text text ->
            collapseSpaces text :: acc

        HtmlParser.Comment _ ->
            acc

        HtmlParser.Element name attributes children ->
            if List.member name hiddenTags then
                acc

            else if name == "br" then
                "\n" :: acc

            else if name == "img" then
                case HtmlParser.getAttribute "src" attributes of
                    Just src ->
                        if String.isEmpty (String.trim src) || String.startsWith "data:" (String.trim src) then
                            acc

                        else
                            "\n"
                                :: imageMark
                                :: String.replace " " "%20" (String.trim src)
                                :: imageMark
                                :: (HtmlParser.getAttribute "alt" attributes |> Maybe.withDefault "" |> collapseSpaces)
                                :: "\n"
                                :: acc

                    Nothing ->
                        acc

            else if name == "li" then
                lineBreak :: "• " :: List.foldr textOf (lineBreak :: acc) children

            else if name == "td" || name == "th" then
                List.foldr textOf (" " :: acc) children

            else if List.member name paragraphTags then
                blankLine :: List.foldr textOf (blankLine :: acc) children

            else if List.member name lineTags then
                lineBreak :: List.foldr textOf (lineBreak :: acc) children

            else
                List.foldr textOf acc children


{-| The text with each run of breaks (and the spaces between them) as the newlines of
the largest, and none at the start or the end.
-}
resolveBreaks : List String -> String
resolveBreaks tokens =
    let
        step : String -> ( List String, Int ) -> ( List String, Int )
        step token ( out, pending ) =
            if token == lineBreak then
                ( out, max pending 1 )

            else if token == blankLine then
                ( out, 2 )

            else if pending > 0 && token == " " then
                ( out, pending )

            else if pending > 0 && not (List.isEmpty out) then
                ( token :: String.repeat pending "\n" :: out, 0 )

            else
                ( token :: out, 0 )
    in
    List.foldl step ( [], 0 ) tokens |> Tuple.first |> List.reverse |> String.concat


{-| Tags whose contents aren't text on the page.
-}
hiddenTags : List String
hiddenTags =
    [ "script", "style", "noscript", "template", "svg", "iframe", "object", "canvas", "meta", "link" ]


{-| Tags with a blank line before and after.
-}
paragraphTags : List String
paragraphTags =
    [ "p", "h1", "h2", "h3", "h4", "h5", "h6", "blockquote", "pre", "table", "ul", "ol", "dl", "title", "hr", "figure" ]


{-| Tags with a line break before and after.
-}
lineTags : List String
lineTags =
    [ "div", "section", "article", "header", "footer", "nav", "main", "aside", "form", "fieldset", "tr", "dt", "dd", "details", "summary", "address", "figcaption", "caption", "center" ]


{-| Every run of spaces, tabs and line breaks becomes one space.
-}
collapseSpaces : String -> String
collapseSpaces text =
    let
        words : List String
        words =
            String.words text

        isSpace : Char -> Bool
        isSpace char =
            char == ' ' || char == '\n' || char == '\t' || char == '\u{000D}'
    in
    case words of
        [] ->
            if String.isEmpty text then
                ""

            else
                " "

        _ ->
            (if String.left 1 text |> String.all isSpace then
                " "

             else
                ""
            )
                ++ String.join " " words
                ++ (if String.right 1 text |> String.all isSpace then
                        " "

                    else
                        ""
                   )


{-| No blank line at the start or the end, and never two in a row.
-}
dropExtraBlankLines : List String -> List String
dropExtraBlankLines lines =
    List.foldl
        (\line acc ->
            case acc of
                [] ->
                    if line == "" then
                        acc

                    else
                        [ line ]

                previous :: _ ->
                    if line == "" && previous == "" then
                        acc

                    else
                        line :: acc
        )
        []
        lines
        |> dropLeadingBlank
        |> List.reverse


dropLeadingBlank : List String -> List String
dropLeadingBlank reversed =
    case reversed of
        "" :: rest ->
            dropLeadingBlank rest

        _ ->
            reversed



-- VIEW


windowPadding : Int
windowPadding =
    4


gap : Int
gap =
    8


goButtonWidth : Int
goButtonWidth =
    50


{-| The address box's style (Main reads it to handle typing and the mouse). It is as
wide as the window allows.
-}
urlStyle : Coord Units.UiPixels -> TextInput.Style
urlStyle windowSize =
    { font = Sprite.Sans Sprite.Regular
    , fontSize = Sprite.Small
    , width = Units.ui (max 100 (Coord.xRaw windowSize - 2 * windowPadding - goButtonWidth - gap - 8))
    , masked = False
    }


view : UiId -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view closeApp windowSize model =
    let
        width : Int
        width =
            Coord.xRaw windowSize - 2 * windowPadding

        close : Ui.Element UiId
        close =
            Ui.button { id = closeApp, pad = Ui.padXY 6 0 } (Ui.text "Close")

        modeButton : WebViewer.Types.UiId -> Mode -> String -> Ui.Element UiId
        modeButton id mode label =
            Ui.selectableButton
                { id = UiId.WebViewer id, pad = Ui.padXY 6 0 }
                (model.mode == mode)
                (Ui.text label)

        header : Ui.Element UiId
        header =
            Ui.column
                gap
                [ Ui.leftAndRight
                    (Units.ui width)
                    (Ui.customText Sprite.Small [ { text = "Web viewer", color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing } ])
                    (Ui.right { width = Coord.x (Ui.size close) } close)
                , Ui.row
                    gap
                    [ Ui.textInput { id = UiId.WebViewer WebViewer.Types.UrlInput, style = urlStyle windowSize, isValid = True }
                    , Ui.button { id = UiId.WebViewer WebViewer.Types.GoButton, pad = Ui.padXY 6 0 } (Ui.text "Go")
                    ]
                , Ui.row
                    gap
                    [ modeButton WebViewer.Types.TextModeButton TextMode "Text"
                    , modeButton WebViewer.Types.HtmlModeButton HtmlMode "HTML"
                    , statusText model
                    ]
                ]

        content : Ui.Element UiId
        content =
            case model.page of
                NoPage ->
                    Ui.colorText Color.dimTextColor "Type a web address above."

                Loading _ ->
                    Ui.colorText Color.dimTextColor "Loading..."

                Failed { error } ->
                    wrapped width Color.errorColor (Sprite.Sans Sprite.Regular) error

                Loaded page ->
                    case model.mode of
                        TextMode ->
                            Ui.column gap (List.map (viewBlock width page.images) page.blocks)

                        HtmlMode ->
                            wrapped width Color.textColor Sprite.Mono page.html
    in
    Ui.el
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.windowBorderAndFill }
        (Ui.column
            gap
            [ header
            , Ui.left (Units.ui width) content
                |> Ui.viewport
                    { id =
                        UiId.WebViewer
                            (case model.mode of
                                TextMode ->
                                    WebViewer.Types.TextViewport

                                HtmlMode ->
                                    WebViewer.Types.HtmlViewport
                            )
                    , viewportHeight =
                        Units.ui
                            (Coord.yRaw windowSize - 2 * windowPadding - Coord.yRaw (Ui.size header) - gap)
                    }
            ]
        )


statusText : Model -> Ui.Element UiId
statusText model =
    case model.page of
        Loaded page ->
            Ui.colorText Color.dimTextColor (page.url ++ " (" ++ String.fromInt page.status ++ ")")

        Loading url ->
            Ui.colorText Color.dimTextColor url

        Failed { url } ->
            Ui.colorText Color.dimTextColor url

        NoPage ->
            Ui.empty


wrapped : Int -> Color -> Sprite.Font -> String -> Ui.Element id
wrapped width color font text =
    Ui.customTextWrapped
        Sprite.Small
        (Units.ui width)
        [ { text = text, color = color, font = font, decorations = [], link = Nothing } ]


viewBlock : Int -> Array PageImage -> Block -> Ui.Element UiId
viewBlock width images block =
    case block of
        TextBlock text ->
            wrapped width Color.textColor (Sprite.Sans Sprite.Regular) text

        ImageBlock index ->
            case Array.get index images of
                Just image ->
                    viewImage width image

                Nothing ->
                    Ui.empty


{-| A picture, a pixel of it for each UI pixel, shrunk to the width if it is wider.
Until it is in, or if it can't be shown, its alternative text.
-}
viewImage : Int -> PageImage -> Ui.Element UiId
viewImage width image =
    let
        placeholder why =
            wrapped
                width
                Color.dimTextColor
                (Sprite.Sans Sprite.Regular)
                ("["
                    ++ (if String.isEmpty image.alt then
                            "picture"

                        else
                            image.alt
                       )
                    ++ why
                    ++ "]"
                )
    in
    case image.state of
        ImageLoading ->
            placeholder ""

        ImageFailed error ->
            placeholder (": " ++ error)

        ImageLoaded data ->
            let
                picture : Picture
                picture =
                    LargeData.get data

                scale =
                    min 1 (toFloat width / toFloat (max 1 picture.width))

                size =
                    Coord.xy
                        (max 1 (floor (toFloat picture.width * scale)))
                        (max 1 (floor (toFloat picture.height * scale)))
            in
            Ui.image
                { size = size
                , scale = scale
                , image = picture.image
                , sampling =
                    if scale < 1 then
                        Sprite.Linear

                    else
                        Sprite.Nearest
                }
