module WebViewer exposing
    ( ImageState(..)
    , Mode(..)
    , Model
    , Next(..)
    , OutMsg(..)
    , Page(..)
    , PageImage
    , Picture
    , RequestId(..)
    , Visit
    , go
    , gotHttpRequest
    , gotPicture
    , init
    , isShown
    , normaliseUrl
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onTextInput
    , requestIdToString
    , stringToRequestId
    , textBlock
    , urlStyle
    , view
    , viewImage
    )

{-| The website viewer: type an address, and it fetches the page and shows it as the
text in it with its links and pictures (WebViewer.Page), or as the raw HTML string. A
press on a link opens it here, and Back and Forward go through the pages opened.

It has no scripts or styles: it is a way to read a page and to look at what a server
sends. Pictures are PNG and JPEG (Png.elm, Jpeg.elm), fetched once the page is in (each
address once, however often the page shows it), decoded in a worker process
(Workers.elm), as that takes a while, and kept as LargeData.

-}

import App
import Array exposing (Array)
import Bytes exposing (Bytes)
import Color exposing (Color)
import Coord exposing (Coord)
import Effect
import Keyboard
import LargeData exposing (LargeData)
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Page
import WebViewer.Picture
import WebViewer.Types


type alias Model =
    { mode : Mode

    -- The page shown, and its number: how many pages had been asked for when it was,
    -- which its requests' ids have, so that the answers find it.
    , page : Page
    , number : Int

    -- The pages Back and Forward go to, the nearest first.
    , back : List Visit
    , forward : List Visit
    , requestCount : Int
    }


{-| A page opened before.
-}
type alias Visit =
    { number : Int, page : Page }


{-| The page's own content (all of it, if the page doesn't tell it from the rest), all the
text, or the HTML.
-}
type Mode
    = ArticleMode
    | TextMode
    | HtmlMode


type Page
    = NoPage
    | Loading String
    | Loaded { url : String, status : Int, html : String, blocks : List WebViewer.Types.Block, article : Maybe { first : Int, count : Int }, images : Array PageImage }
    | Failed { url : String, error : String }
      -- Opened before, but too long ago for its contents to be kept: it is loaded again.
    | Forgotten String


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


{-| How many pages' contents are kept each way for Back and Forward. Those further away
keep only their address.
-}
maxKeptPages : Int
maxKeptPages =
    5


init : Model
init =
    { mode = ArticleMode, page = NoPage, number = 0, back = [], forward = [], requestCount = 0 }



-- UPDATE


{-| What the website viewer asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- Get the page at this address, and put the address in the box.
      Load RequestId String
    | -- Put this address in the box.
      ShowAddress String


onAppOpen : App.Event -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


onAppClose : App.Event -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| A click on one of the app's elements. The Go button loads the address typed in the
box, which Ui keeps.
-}
onClick : App.Event -> WebViewer.Types.UiId -> Model -> ( Model, OutMsg )
onClick event uiId model =
    case uiId of
        WebViewer.Types.GoButton ->
            goTyped event model

        WebViewer.Types.BackButton ->
            goBack model

        WebViewer.Types.ForwardButton ->
            goForward model

        WebViewer.Types.ReloadButton ->
            reload model

        WebViewer.Types.ArticleModeButton ->
            ( { model | mode = ArticleMode }, NoOutMsg )

        WebViewer.Types.TextModeButton ->
            ( { model | mode = TextMode }, NoOutMsg )

        WebViewer.Types.HtmlModeButton ->
            ( { model | mode = HtmlMode }, NoOutMsg )

        WebViewer.Types.UrlInput ->
            ( model, NoOutMsg )

        WebViewer.Types.TextViewport _ ->
            ( model, NoOutMsg )

        WebViewer.Types.HtmlViewport _ ->
            ( model, NoOutMsg )

        WebViewer.Types.PageLink ->
            -- Main opens it (`go`).
            ( model, NoOutMsg )


{-| Enter in the address box loads the page. Alt with the left and right arrows goes back
and forward, and Ctrl+R loads the page again.
-}
onKey : App.Event -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    if event.alt && press.key == Keyboard.ArrowLeft then
        goBack model

    else if event.alt && press.key == Keyboard.ArrowRight then
        goForward model

    else if event.ctrl && press.key == Keyboard.Character "r" && not press.repeat then
        reload model

    else if event.uiState.focus == Just urlInputId && press.key == Keyboard.Enter && not event.ctrl then
        goTyped event model

    else
        ( model, NoOutMsg )


onTextInput : App.Event -> WebViewer.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


{-| Loads the page whose address is in the box.
-}
goTyped : App.Event -> Model -> ( Model, OutMsg )
goTyped event model =
    go (Ui.getTextInput urlInputId event.uiState |> .current |> .text) model


urlInputId : UiId
urlInputId =
    UiId.WebViewer WebViewer.Types.UrlInput


goBack : Model -> ( Model, OutMsg )
goBack model =
    case model.back of
        visit :: back ->
            { model | back = back, forward = remember model model.forward } |> show visit

        [] ->
            ( model, NoOutMsg )


goForward : Model -> ( Model, OutMsg )
goForward model =
    case model.forward of
        visit :: forward ->
            { model | back = remember model model.back, forward = forward } |> show visit

        [] ->
            ( model, NoOutMsg )


{-| The page shown, added to the ones to go back (or forward) to.
-}
remember : Model -> List Visit -> List Visit
remember model visits =
    case model.page of
        NoPage ->
            visits

        _ ->
            { number = model.number, page = model.page }
                :: List.indexedMap
                    (\index visit ->
                        if index < maxKeptPages - 1 then
                            visit

                        else
                            { visit
                                | page =
                                    case pageUrl visit.page of
                                        Just url ->
                                            Forgotten url

                                        Nothing ->
                                            NoPage
                            }
                    )
                    visits


{-| Shows a page opened before.
-}
show : Visit -> Model -> ( Model, OutMsg )
show visit model =
    case visit.page of
        Forgotten url ->
            load url model

        _ ->
            ( { model | page = visit.page, number = visit.number }
            , case pageUrl visit.page of
                Just url ->
                    ShowAddress url

                Nothing ->
                    NoOutMsg
            )


reload : Model -> ( Model, OutMsg )
reload model =
    case pageUrl model.page of
        Just url ->
            load url model

        Nothing ->
            ( model, NoOutMsg )


{-| Loads an address in place of the page shown.
-}
load : String -> Model -> ( Model, OutMsg )
load url model =
    let
        number : Int
        number =
            model.requestCount + 1
    in
    ( { model | page = Loading url, number = number, requestCount = number }
    , Load (PageRequest number) url
    )


pageUrl : Page -> Maybe String
pageUrl page =
    case page of
        NoPage ->
            Nothing

        Loading url ->
            Just url

        Loaded { url } ->
            Just url

        Failed { url } ->
            Just url

        Forgotten url ->
            Just url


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


{-| Opens what was typed in the address box, or the address of a link, after the page
shown.
-}
go : String -> Model -> ( Model, OutMsg )
go typed model =
    case normaliseUrl typed of
        Just url ->
            load url { model | back = remember model model.back, forward = [] }

        Nothing ->
            ( model, NoOutMsg )


{-| Changes the page with this number, whether it is shown or was opened before.
-}
updatePage : Int -> (Page -> Page) -> Model -> Model
updatePage number change model =
    let
        changeVisit : Visit -> Visit
        changeVisit visit =
            if visit.number == number then
                { visit | page = change visit.page }

            else
                visit
    in
    if number == model.number then
        { model | page = change model.page }

    else
        { model | back = List.map changeVisit model.back, forward = List.map changeVisit model.forward }


{-| An answer to one of the viewer's requests: the new model, and what to do next (fetch
a page's pictures, or decode one).
-}
gotHttpRequest : RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Next )
gotHttpRequest requestId result model =
    case requestId of
        PageRequest count ->
            case { number = model.number, page = model.page } :: model.back ++ model.forward |> List.filter (\visit -> visit.number == count) of
                visit :: _ ->
                    case visit.page of
                        Loading url ->
                            let
                                ( page, next ) =
                                    gotPage count url result
                            in
                            ( updatePage count (\_ -> page) model, next )

                        _ ->
                            ( model, [] )

                [] ->
                    ( model, [] )

        ImageRequest count index ->
            case fetchedImage result of
                Ok body ->
                    ( model, [ Decode requestId body ] )

                Err error ->
                    ( updatePage count (setImage index (ImageFailed error)) model, [] )


{-| The page a response has, and what to fetch or decode for it.
-}
gotPage : Int -> String -> Result Effect.HttpError Effect.HttpResponse -> ( Page, List Next )
gotPage count url result =
    case result of
        Ok data ->
            if WebViewer.Picture.isPicture (LargeData.get data.body) then
                -- A link to a picture itself.
                ( Loaded
                    { url = url
                    , status = data.status
                    , html = ""
                    , blocks = [ WebViewer.Types.ImageBlock 0 ]
                    , article = Nothing
                    , images = Array.fromList [ { url = url, alt = "", state = ImageLoading } ]
                    }
                , [ Decode (ImageRequest count 0) data.body ]
                )

            else
                case Effect.bodyToString data.body of
                    Just html ->
                        let
                            contents : WebViewer.Page.Contents
                            contents =
                                WebViewer.Page.read url html

                            images : List PageImage
                            images =
                                List.map (\( src, alt ) -> { url = src, alt = alt, state = ImageLoading }) contents.images
                        in
                        ( Loaded
                            { url = url
                            , status = data.status
                            , html = html
                            , blocks = contents.blocks
                            , article = contents.article
                            , images = Array.fromList images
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
                        ( Failed { url = url, error = "The page isn't text (" ++ String.fromInt data.status ++ ")." }
                        , []
                        )

        Err error ->
            ( Failed { url = url, error = Effect.httpErrorToString error }, [] )


{-| A worker's answer to a `Decode`: the picture, or why it couldn't be decoded. A page
showing a picture more than once gets it for each place.
-}
gotPicture : RequestId -> Result String Picture -> Model -> Model
gotPicture requestId result model =
    case requestId of
        ImageRequest count index ->
            updatePage
                count
                (setImage
                    index
                    (case result of
                        Ok picture ->
                            ImageLoaded (LargeData.set picture)

                        Err error ->
                            ImageFailed error
                    )
                )
                model

        PageRequest _ ->
            model


{-| Sets the state of the picture at `index`, and of every other one on the page from the
same address (which was fetched once).
-}
setImage : Int -> ImageState -> Page -> Page
setImage index state page =
    case page of
        Loaded loaded ->
            case Array.get index loaded.images of
                Just image ->
                    Loaded
                        { loaded
                            | images =
                                Array.map
                                    (\other ->
                                        if other.url == image.url then
                                            { other | state = state }

                                        else
                                            other
                                    )
                                    loaded.images
                        }

                Nothing ->
                    page

        NoPage ->
            page

        Loading _ ->
            page

        Failed _ ->
            page

        Forgotten _ ->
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



-- VIEW


windowPadding : Int
windowPadding =
    4


gap : Int
gap =
    8


{-| The gap above a paragraph, heading or picture.
-}
blockSpacing : Int
blockSpacing =
    12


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


view : UiId -> Ui.LazyCache UiId -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view closeApp lazyCache windowSize model =
    let
        modeButton : WebViewer.Types.UiId -> Mode -> String -> Ui.TargetSize -> Ui.Element UiId
        modeButton id mode label =
            Ui.selectableButton2
                { id = UiId.WebViewer id, pad = Ui.padXY 6 0 }
                (model.mode == mode)
                (Ui.text2 label)
    in
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.windowBorderAndFill }
        (Ui.columnFromTop
            gap
            [ Ui.rowFromRight
                gap
                [ Ui.customText2 Sprite.Small [ { text = "Web viewer", color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing } ]
                , Ui.button2 { id = closeApp, pad = Ui.padXY 6 0 } (Ui.text2 "Close")
                ]
            , Ui.rowFromLeft
                gap
                [ Ui.fixed2 (Ui.textInput { id = UiId.WebViewer WebViewer.Types.UrlInput, style = urlStyle windowSize, isValid = True })
                , \_ -> Ui.button { id = UiId.WebViewer WebViewer.Types.GoButton, pad = Ui.padXY 6 0 } (Ui.text "Go")
                ]
            , Ui.rowFromLeft
                gap
                [ stepButton WebViewer.Types.BackButton "< Back" model.back
                , stepButton WebViewer.Types.ForwardButton "Forward >" model.forward
                , Ui.button2 { id = UiId.WebViewer WebViewer.Types.ReloadButton, pad = Ui.padXY 6 0 } (Ui.text2 "Reload")
                , modeButton WebViewer.Types.ArticleModeButton ArticleMode "Article"
                , modeButton WebViewer.Types.TextModeButton TextMode "Whole page"
                , modeButton WebViewer.Types.HtmlModeButton HtmlMode "HTML"
                , statusText model.page
                ]
            , content lazyCache model
            ]
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


{-| The Back or Forward button, dim when there is nowhere to go.
-}
stepButton : WebViewer.Types.UiId -> String -> List Visit -> Ui.TargetSize -> Ui.Element UiId
stepButton id label visits =
    Ui.button2
        { id = UiId.WebViewer id, pad = Ui.padXY 6 0 }
        (Ui.colorText2
            (if List.isEmpty visits then
                Color.dimTextColor

             else
                Color.textColor
            )
            label
        )


{-| How loading the page went, unless it went well.
-}
statusText : Page -> Ui.TargetSize -> Ui.Element UiId
statusText page =
    let
        dim : String -> Ui.TargetSize -> Ui.Element UiId
        dim =
            Ui.ellipsisText2 { color = Color.dimTextColor, font = Sprite.Sans Sprite.Regular }
    in
    case page of
        Loaded { status } ->
            if status >= 200 && status < 300 then
                Ui.fixed2 Ui.empty

            else
                dim ("The server answered " ++ String.fromInt status)

        Loading _ ->
            dim "Loading..."

        Failed _ ->
            Ui.fixed2 Ui.empty

        NoPage ->
            Ui.fixed2 Ui.empty

        Forgotten _ ->
            Ui.fixed2 Ui.empty


{-| The page, in a viewport of its own for each page and mode.
-}
content : Ui.LazyCache UiId -> Model -> Ui.TargetSize -> Ui.Element UiId
content lazyCache model =
    Ui.viewport2
        (UiId.WebViewer
            (case model.mode of
                ArticleMode ->
                    WebViewer.Types.TextViewport model.number

                TextMode ->
                    WebViewer.Types.TextViewport model.number

                HtmlMode ->
                    WebViewer.Types.HtmlViewport model.number
            )
        )
        (case model.page of
            NoPage ->
                Ui.colorText2 Color.dimTextColor "Type a web address above."

            Loading url ->
                Ui.colorText2 Color.dimTextColor ("Loading " ++ url)

            Forgotten _ ->
                Ui.fixed2 Ui.empty

            Failed { error } ->
                Ui.colorText2 Color.errorColor error

            Loaded page ->
                let
                    viewBlocks : List WebViewer.Types.Block -> Ui.TargetSize -> Ui.Element UiId
                    viewBlocks blocks =
                        Ui.column2
                            0
                            (List.map (viewBlock lazyCache page.images) blocks
                                ++ (if needsScripts page then
                                        [ spaceAbove (Ui.colorText2 Color.dimTextColor "This page has no text of its own: scripts make it, which the web viewer doesn't run.") ]

                                    else
                                        []
                                   )
                            )
                in
                case model.mode of
                    ArticleMode ->
                        case page.article of
                            Just { first, count } ->
                                List.drop first page.blocks |> List.take count |> viewBlocks

                            Nothing ->
                                viewBlocks page.blocks

                    TextMode ->
                        viewBlocks page.blocks

                    HtmlMode ->
                        Ui.customText2
                            Sprite.Small
                            [ { text = page.html, color = Color.textColor, font = Sprite.Mono, decorations = [], link = Nothing } ]
        )


wrapped : Int -> Color -> Sprite.Font -> String -> Ui.Element id
wrapped width color font text =
    Ui.customTextWrapped
        Sprite.Small
        (Units.ui width)
        [ { text = text, color = color, font = font, decorations = [], link = Nothing } ]


{-| Whether a page has scripts and nothing to show but its title.
-}
needsScripts : { a | html : String, blocks : List WebViewer.Types.Block, images : Array PageImage } -> Bool
needsScripts page =
    (List.length page.blocks <= 1)
        && Array.isEmpty page.images
        && String.contains "<script" page.html


viewBlock : Ui.LazyCache UiId -> Array PageImage -> WebViewer.Types.Block -> Ui.TargetSize -> Ui.Element UiId
viewBlock lazyCache images block =
    case block of
        WebViewer.Types.TextBlock text ->
            Ui.lazy2 lazyCache viewText text

        WebViewer.Types.ImageBlock index ->
            case Array.get index images of
                Just image ->
                    if isShown image then
                        \target ->
                            spaceAbove (\inside -> viewImage (Maybe.withDefault 0 inside.width) image) target

                    else
                        Ui.fixed2 Ui.empty

                Nothing ->
                    Ui.fixed2 Ui.empty


{-| Whether there is anything to show for a picture: one that failed (most are SVG icons,
which this can't draw) and has no alternative text is left out.
-}
isShown : PageImage -> Bool
isShown image =
    case image.state of
        ImageFailed _ ->
            not (String.isEmpty image.alt)

        ImageLoading ->
            True

        ImageLoaded _ ->
            True


spaceAbove : (Ui.TargetSize -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
spaceAbove =
    Ui.el2 { pad = { left = 0, right = 0, top = blockSpacing, bottom = 0 }, style = Ui.NoBorderOrFill }


viewText : { kind : WebViewer.Types.Kind, spaceBefore : Bool, spans : List WebViewer.Types.Span } -> Ui.TargetSize -> Ui.Element UiId
viewText text =
    textBlock (UiId.WebViewer WebViewer.Types.PageLink) text


{-| A run of a page's lines, its links with this id (the email app's messages have them too).
-}
textBlock : UiId -> { kind : WebViewer.Types.Kind, spaceBefore : Bool, spans : List WebViewer.Types.Span } -> Ui.TargetSize -> Ui.Element UiId
textBlock linkId { kind, spaceBefore, spans } =
    let
        text : Ui.TargetSize -> Ui.Element UiId
        text target =
            Ui.customText2
                (case kind of
                    WebViewer.Types.BigHeading ->
                        Sprite.Big

                    WebViewer.Types.Heading ->
                        Sprite.Small

                    WebViewer.Types.Paragraph ->
                        Sprite.Small

                    WebViewer.Types.Preformatted ->
                        Sprite.Small
                )
                (List.map (segment kind) spans)
                target
                |> Ui.links linkId
    in
    if spaceBefore then
        spaceAbove text

    else
        text


segment : WebViewer.Types.Kind -> WebViewer.Types.Span -> Sprite.Segment
segment kind span =
    let
        style : Sprite.Font
        style =
            case span.style of
                WebViewer.Types.Plain ->
                    Sprite.Sans Sprite.Regular

                WebViewer.Types.Bold ->
                    Sprite.Sans Sprite.Bold

                WebViewer.Types.Italic ->
                    Sprite.Sans Sprite.Italic

                WebViewer.Types.BoldItalic ->
                    Sprite.Sans Sprite.BoldItalic

                WebViewer.Types.Code ->
                    Sprite.Mono
    in
    { text = span.text
    , color =
        case span.link of
            Just _ ->
                Color.linkColor

            Nothing ->
                Color.textColor
    , font =
        case kind of
            WebViewer.Types.Paragraph ->
                style

            WebViewer.Types.BigHeading ->
                style

            WebViewer.Types.Heading ->
                Sprite.Sans Sprite.Bold

            WebViewer.Types.Preformatted ->
                Sprite.Mono
    , decorations = []
    , link = span.link
    }


{-| A picture, a pixel of it for each UI pixel, shrunk to the width if it is wider.
Until it is in, or if it can't be shown, its alternative text.
-}
viewImage : Int -> PageImage -> Ui.Element UiId
viewImage width image =
    let
        placeholder : Ui.Element UiId
        placeholder =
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
                    ++ "]"
                )
    in
    case image.state of
        ImageLoading ->
            placeholder

        ImageFailed _ ->
            placeholder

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
