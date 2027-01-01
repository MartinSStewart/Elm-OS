module Wikipedia exposing
    ( Address(..)
    , Effect(..)
    , Model
    , OutMsg(..)
    , Page
    , PageState(..)
    , RequestId(..)
    , audio
    , gotHttpRequest
    , gotPicture
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , openLink
    , requestIdToString
    , stringToRequestId
    , textInputStyle
    , view
    , windowSizes
    )

{-| The Wikipedia app: search, read articles with their pictures, follow their links, go
back and forward, and open a random one.

Articles are read as the web viewer reads a page (WebViewer.Page), from the HTML the API
gives, which has the article without the website around it (Wikipedia.Api).

-}

import App
import Array exposing (Array)
import Bytes exposing (Bytes)
import Color exposing (Color)
import Coord exposing (Coord)
import Effect
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import SavedPictures
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import WebViewer
import WebViewer.Picture
import WebViewer.Types
import Wikipedia.Api
import Wikipedia.Types


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { page : Page

    -- The pages Back and Forward go to, the nearest first.
    , back : List Page
    , forward : List Page

    -- Counts the pages asked for, so that an answer finds its page.
    , requestCount : Int
    }


type alias Page =
    { number : Int, address : Address, state : PageState }


{-| What a page is of. `ArticleAt` has the article's path (Wikipedia.Api).
-}
type Address
    = Home
    | SearchFor String
    | ArticleAt String
    | RandomArticle


type PageState
    = Loading
    | Results (List Wikipedia.Api.SearchResult)
    | Article { title : String, blocks : List WebViewer.Types.Block, images : Array WebViewer.PageImage }
    | Failed String
      -- Opened too long ago for its contents to be kept: it is loaded again.
    | Forgotten


{-| A request the app makes, by the number of the page it is for.
-}
type RequestId
    = PageRequest Int
    | ImageRequest Int Int


{-| What the app asks Main to do: fetch, or decode a fetched picture in a worker.
-}
type Effect
    = Get RequestId String
    | Decode RequestId (LargeData Bytes)


type OutMsg
    = NoOutMsg
    | Requests (List Effect)
      -- Put the cursor in the search box, so a search can be typed straight away.
    | FocusSearch


{-| How many pages' contents are kept each way for Back and Forward.
-}
maxKeptPages : Int
maxKeptPages =
    5


init : Model
init =
    { page = { number = 0, address = Home, state = Loading }, back = [], forward = [], requestCount = 0 }


requestIdToString : RequestId -> String
requestIdToString requestId =
    case requestId of
        PageRequest number ->
            "page_" ++ String.fromInt number

        ImageRequest number index ->
            "image_" ++ String.fromInt number ++ "_" ++ String.fromInt index


stringToRequestId : List String -> Maybe RequestId
stringToRequestId parts =
    case parts of
        [ "page", number ] ->
            String.toInt number |> Maybe.map PageRequest

        [ "image", number, index ] ->
            Maybe.map2 ImageRequest (String.toInt number) (String.toInt index)

        _ ->
            Nothing


toOutMsg : ( Model, List Effect ) -> ( Model, OutMsg )
toOutMsg ( model, effects ) =
    ( model, Requests effects )



-- EVENTS (see App.Handlers)


onAppOpen : App.Event Wikipedia.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    case model.page.address of
        Home ->
            ( model, FocusSearch )

        SearchFor _ ->
            ( model, NoOutMsg )

        ArticleAt _ ->
            ( model, NoOutMsg )

        RandomArticle ->
            ( model, NoOutMsg )


onAppClose : App.Event Wikipedia.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event Wikipedia.Types.UiId -> Wikipedia.Types.UiId -> Model -> ( Model, OutMsg )
onClick event uiId model =
    case uiId of
        Wikipedia.Types.SearchInput ->
            ( model, NoOutMsg )

        Wikipedia.Types.SearchButton ->
            searchTyped event model

        Wikipedia.Types.BackButton ->
            goBack model |> toOutMsg

        Wikipedia.Types.ForwardButton ->
            goForward model |> toOutMsg

        Wikipedia.Types.RandomButton ->
            open RandomArticle model |> toOutMsg

        Wikipedia.Types.ResultButton index ->
            case model.page.state of
                Results results ->
                    case List.drop index results of
                        result :: _ ->
                            open (ArticleAt (Wikipedia.Api.articlePath result.title)) model |> toOutMsg

                        [] ->
                            ( model, NoOutMsg )

                Loading ->
                    ( model, NoOutMsg )

                Article _ ->
                    ( model, NoOutMsg )

                Failed _ ->
                    ( model, NoOutMsg )

                Forgotten ->
                    ( model, NoOutMsg )

        Wikipedia.Types.Link ->
            -- Main opens it (`openLink`, or else the Web viewer).
            ( model, NoOutMsg )

        Wikipedia.Types.PageViewport _ ->
            ( model, NoOutMsg )


{-| Enter in the search box searches. Escape, or Alt with the left arrow, goes back, Alt
with the right arrow goes forward, and Ctrl+R loads the page again.
-}
onKey : App.Event Wikipedia.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    let
        inSearchBox : Bool
        inSearchBox =
            event.focus == Just Wikipedia.Types.SearchInput
    in
    if inSearchBox && press.key == Keyboard.Enter && not event.ctrl then
        searchTyped event model

    else if (event.alt && press.key == Keyboard.ArrowLeft) || (press.key == Keyboard.Escape && not inSearchBox) then
        goBack model |> toOutMsg

    else if event.alt && press.key == Keyboard.ArrowRight then
        goForward model |> toOutMsg

    else if event.ctrl && press.key == Keyboard.Character "r" && not press.repeat then
        load model.page.address model |> toOutMsg

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Wikipedia.Types.UiId -> Wikipedia.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Wikipedia.Types.UiId -> Wikipedia.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


{-| A link in an article was pressed. Nothing if it isn't to another article, so that the
web viewer opens it.
-}
openLink : String -> Model -> Maybe ( Model, OutMsg )
openLink url model =
    Wikipedia.Api.linkedArticle url
        |> Maybe.map (\path -> open (ArticleAt path) model |> toOutMsg)


searchInputId : UiId
searchInputId =
    UiId.Wikipedia Wikipedia.Types.SearchInput


searchTyped : App.Event Wikipedia.Types.UiId -> Model -> ( Model, OutMsg )
searchTyped event model =
    case Ui.getTextInput searchInputId event |> .current |> .text |> String.trim of
        "" ->
            ( model, NoOutMsg )

        query ->
            open (SearchFor query) model |> toOutMsg



-- PAGES


{-| Opens a page after the one shown.
-}
open : Address -> Model -> ( Model, List Effect )
open address model =
    load address { model | back = remember model.page model.back, forward = [] }


{-| Loads a page in place of the one shown.
-}
load : Address -> Model -> ( Model, List Effect )
load address model =
    let
        number : Int
        number =
            model.requestCount + 1

        effects : List Effect
        effects =
            case address of
                Home ->
                    []

                SearchFor query ->
                    [ Get (PageRequest number) (Wikipedia.Api.searchUrl query) ]

                ArticleAt path ->
                    [ Get (PageRequest number) (Wikipedia.Api.articleUrl path) ]

                RandomArticle ->
                    [ Get (PageRequest number) Wikipedia.Api.randomUrl ]
    in
    ( { model | page = { number = number, address = address, state = Loading }, requestCount = number }
    , effects
    )


remember : Page -> List Page -> List Page
remember page pages =
    page
        :: List.indexedMap
            (\index other ->
                if index < maxKeptPages - 1 then
                    other

                else
                    { other | state = Forgotten }
            )
            pages


goBack : Model -> ( Model, List Effect )
goBack model =
    case model.back of
        page :: back ->
            show page { model | back = back, forward = remember model.page model.forward }

        [] ->
            ( model, [] )


goForward : Model -> ( Model, List Effect )
goForward model =
    case model.forward of
        page :: forward ->
            show page { model | back = remember model.page model.back, forward = forward }

        [] ->
            ( model, [] )


show : Page -> Model -> ( Model, List Effect )
show page model =
    case page.state of
        Forgotten ->
            load page.address model

        Loading ->
            ( { model | page = page }, [] )

        Results _ ->
            ( { model | page = page }, [] )

        Article _ ->
            ( { model | page = page }, [] )

        Failed _ ->
            ( { model | page = page }, [] )


{-| The page with this number, whether it is shown or was opened before.
-}
findPage : Int -> Model -> Maybe Page
findPage number model =
    model.page :: model.back ++ model.forward |> List.filter (\page -> page.number == number) |> List.head


updatePage : Int -> (Page -> Page) -> Model -> Model
updatePage number change model =
    let
        changeIt : Page -> Page
        changeIt page =
            if page.number == number then
                change page

            else
                page
    in
    { model
        | page = changeIt model.page
        , back = List.map changeIt model.back
        , forward = List.map changeIt model.forward
    }



-- ANSWERS


gotHttpRequest : RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotHttpRequest requestId result model =
    case requestId of
        PageRequest number ->
            case findPage number model of
                Just page ->
                    if page.state == Loading then
                        let
                            ( loaded, effects ) =
                                gotPage result page
                        in
                        ( updatePage number (\_ -> loaded) model, effects )

                    else
                        ( model, [] )

                Nothing ->
                    ( model, [] )

        ImageRequest number index ->
            case result of
                Ok data ->
                    if data.status >= 200 && data.status < 300 then
                        ( model, [ Decode requestId data.body ] )

                    else
                        ( updatePage
                            number
                            (setImage index (WebViewer.ImageFailed ("status " ++ String.fromInt data.status)))
                            model
                        , []
                        )

                Err error ->
                    ( updatePage number (setImage index (WebViewer.ImageFailed (Effect.httpErrorToString error))) model
                    , []
                    )


gotPage : Result Effect.HttpError Effect.HttpResponse -> Page -> ( Page, List Effect )
gotPage result page =
    let
        failed : String -> ( Page, List Effect )
        failed error =
            ( { page | state = Failed error }, [] )

        json : Json.Decode.Decoder a -> (a -> ( Page, List Effect )) -> ( Page, List Effect )
        json decoder use =
            case result of
                Ok response ->
                    if response.status == 429 then
                        failed
                            "Wikipedia is getting too many requests from this network. Try again in a minute (Ctrl+R)."

                    else
                        case Effect.bodyToString response.body |> Maybe.map (Json.Decode.decodeString decoder) of
                            Just (Ok value) ->
                                use value

                            _ ->
                                failed
                                    ("Wikipedia's answer couldn't be read (" ++ String.fromInt response.status ++ ").")

                Err error ->
                    failed (Effect.httpErrorToString error)
    in
    case page.address of
        Home ->
            ( page, [] )

        SearchFor _ ->
            json Wikipedia.Api.decodeResults (\results -> ( { page | state = Results results }, [] ))

        RandomArticle ->
            -- The answer is only a title: the page becomes that article's, which is
            -- then asked for.
            json Wikipedia.Api.decodeRandom
                (\title ->
                    let
                        path : String
                        path =
                            Wikipedia.Api.articlePath title
                    in
                    ( { page | address = ArticleAt path }
                    , [ Get (PageRequest page.number) (Wikipedia.Api.articleUrl path) ]
                    )
                )

        ArticleAt path ->
            json Wikipedia.Api.decodeArticle
                (\answer ->
                    case answer of
                        Ok article ->
                            gotArticle path article page

                        Err error ->
                            failed error
                )


gotArticle : String -> { title : String, html : String } -> Page -> ( Page, List Effect )
gotArticle path { title, html } page =
    let
        contents =
            Wikipedia.Api.articleContents path html

        images : List WebViewer.PageImage
        images =
            List.map (\( src, alt ) -> { url = src, alt = alt, state = WebViewer.ImageLoading }) contents.images

        -- A picture shown more than once is fetched once (`setImage` gives it to each).
        fetches : List Effect
        fetches =
            List.indexedMap (\index image -> ( index, image.url )) images
                |> List.foldl
                    (\( index, url ) ( seen, effects ) ->
                        if List.member url seen then
                            ( seen, effects )

                        else
                            ( url :: seen, Get (ImageRequest page.number index) url :: effects )
                    )
                    ( [], [] )
                |> Tuple.second
                |> List.reverse
    in
    ( { page | state = Article { title = title, blocks = contents.blocks, images = Array.fromList images } }
    , fetches
    )


gotPicture : RequestId -> Result String WebViewer.Picture.Picture -> Model -> Model
gotPicture requestId result model =
    case requestId of
        ImageRequest number index ->
            updatePage
                number
                (setImage
                    index
                    (case result of
                        Ok picture ->
                            WebViewer.ImageLoaded (WebViewer.Picture.store picture)

                        Err error ->
                            WebViewer.ImageFailed error
                    )
                )
                model

        PageRequest _ ->
            model


setImage : Int -> WebViewer.ImageState -> Page -> Page
setImage index state page =
    case page.state of
        Article article ->
            case Array.get index article.images of
                Just image ->
                    { page
                        | state =
                            Article
                                { article
                                    | images =
                                        Array.map
                                            (\other ->
                                                if other.url == image.url then
                                                    { other | state = state }

                                                else
                                                    other
                                            )
                                            article.images
                                }
                    }

                Nothing ->
                    page

        Loading ->
            page

        Results _ ->
            page

        Failed _ ->
            page

        Forgotten ->
            page



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen, Layout.EighthScreen ]


{-| Only room for the window's border: what is in it goes to the screen's edge.
-}
windowPadding : Int
windowPadding =
    1


gap : Int
gap =
    8


searchButtonWidth : Int
searchButtonWidth =
    70


textInputStyle : Coord Units.UiPixels -> TextInput.Style
textInputStyle windowSize =
    { font = Sprite.Sans Sprite.Regular
    , fontSize = Sprite.Small
    , width = Units.ui (max 100 (Coord.xRaw windowSize - 2 * windowPadding - searchButtonWidth - gap - 8))
    , masked = False
    }


view : Ui.LazyCache UiId -> SavedPictures.Model -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view lazyCache savedPictures windowSize model =
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (Ui.columnFromTop
            gap
            [ Ui.ellipsisText2 { color = Color.textColor, font = Sprite.Sans Sprite.Bold } (headerText model.page)
            , Ui.rowFromLeft
                gap
                [ Ui.fixed2 (Ui.textInput { id = searchInputId, style = textInputStyle windowSize, isValid = True })
                , \_ ->
                    Ui.button
                        { id = UiId.Wikipedia Wikipedia.Types.SearchButton, pad = Ui.padXY 6 0 }
                        (Ui.text "Search")
                ]
            , Ui.rowFromLeft
                gap
                [ stepButton Wikipedia.Types.BackButton "< Back" model.back
                , stepButton Wikipedia.Types.ForwardButton "Forward >" model.forward
                , button Wikipedia.Types.RandomButton "Random article"

                -- The last in a row takes the rest of its width.
                , Ui.fixed2 Ui.empty
                ]
            , Ui.viewport2
                (UiId.Wikipedia (Wikipedia.Types.PageViewport model.page.number))
                (content lazyCache savedPictures model.page)
            ]
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


headerText : Page -> String
headerText page =
    case page.state of
        Article article ->
            "Wikipedia: " ++ article.title

        Loading ->
            "Wikipedia"

        Results _ ->
            "Wikipedia"

        Failed _ ->
            "Wikipedia"

        Forgotten ->
            "Wikipedia"


button : Wikipedia.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
button id label =
    Ui.button2 { id = UiId.Wikipedia id, pad = Ui.padXY 6 0 } (Ui.text2 label)


{-| The Back or Forward button, dim when there is nowhere to go.
-}
stepButton : Wikipedia.Types.UiId -> String -> List Page -> Ui.TargetSize -> Ui.Element UiId
stepButton id label pages =
    Ui.button2
        { id = UiId.Wikipedia id, pad = Ui.padXY 6 0 }
        (Ui.colorText2
            (if List.isEmpty pages then
                Color.dimTextColor

             else
                Color.textColor
            )
            label
        )


text : Color -> Sprite.Style -> String -> Ui.TargetSize -> Ui.Element UiId
text color style string =
    Ui.customText2
        Sprite.Small
        [ { text = string, color = color, font = Sprite.Sans style, decorations = [], link = Nothing } ]


content : Ui.LazyCache UiId -> SavedPictures.Model -> Page -> Ui.TargetSize -> Ui.Element UiId
content lazyCache savedPictures page =
    case page.address of
        Home ->
            text Color.dimTextColor Sprite.Regular "Search Wikipedia above, or open a random article."

        SearchFor _ ->
            pageContent lazyCache savedPictures page.state

        ArticleAt _ ->
            pageContent lazyCache savedPictures page.state

        RandomArticle ->
            pageContent lazyCache savedPictures page.state


pageContent : Ui.LazyCache UiId -> SavedPictures.Model -> PageState -> Ui.TargetSize -> Ui.Element UiId
pageContent lazyCache savedPictures state =
    case state of
        Loading ->
            text Color.dimTextColor Sprite.Regular "Loading..."

        Forgotten ->
            Ui.fixed2 Ui.empty

        Failed error ->
            text Color.errorColor Sprite.Regular error

        Results [] ->
            text Color.dimTextColor Sprite.Regular "Nothing found."

        Results results ->
            Ui.column2 gap (List.indexedMap viewResult results)

        Article article ->
            Ui.column2
                0
                (Ui.customText2
                    Sprite.Big
                    [ { text = article.title
                      , color = Color.textColor
                      , font = Sprite.Sans Sprite.Bold
                      , decorations = []
                      , link = Nothing
                      }
                    ]
                    :: List.map (viewBlock lazyCache savedPictures article.images) article.blocks
                )


viewResult : Int -> Wikipedia.Api.SearchResult -> Ui.TargetSize -> Ui.Element UiId
viewResult index result =
    Ui.column2
        0
        [ Ui.rowFromLeft gap [ button (Wikipedia.Types.ResultButton index) result.title ]
        , text Color.dimTextColor Sprite.Regular result.description
        ]


viewBlock :
    Ui.LazyCache UiId
    -> SavedPictures.Model
    -> Array WebViewer.PageImage
    -> WebViewer.Types.Block
    -> Ui.TargetSize
    -> Ui.Element UiId
viewBlock lazyCache savedPictures images block =
    case block of
        WebViewer.Types.TextBlock textBlock ->
            Ui.lazy2 lazyCache blockText textBlock

        WebViewer.Types.ImageBlock index ->
            case Array.get index images of
                Just image ->
                    if WebViewer.isShown image then
                        \target ->
                            Ui.el2
                                { pad = { left = 0, right = 0, top = gap, bottom = 0 }, style = Ui.NoBorderOrFill }
                                (\inside -> WebViewer.viewImage savedPictures (Maybe.withDefault 0 inside.width) image)
                                target

                    else
                        Ui.fixed2 Ui.empty

                Nothing ->
                    Ui.fixed2 Ui.empty


blockText :
    { kind : WebViewer.Types.Kind, spaceBefore : Bool, spans : List WebViewer.Types.Span }
    -> Ui.TargetSize
    -> Ui.Element UiId
blockText textBlock =
    WebViewer.textBlock (UiId.Wikipedia Wikipedia.Types.Link) textBlock
