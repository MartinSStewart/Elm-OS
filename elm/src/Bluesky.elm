module Bluesky exposing
    ( Effect(..)
    , Model
    , OutMsg(..)
    , PictureEntry
    , PictureState
    , RequestId(..)
    , Visit
    , Waiting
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

{-| The Bluesky app: reads Bluesky without an account. It starts on the popular posts; a
post's author opens their profile, its counts its thread, and a handle typed in the box
goes to that profile.
-}

import App
import Array
import Bluesky.Api
import Bluesky.Did
import Bluesky.PostUri
import Bluesky.Types
import Bytes exposing (Bytes)
import Clock
import Color exposing (Color)
import Coord exposing (Coord)
import Effect
import Json.Decode
import Keyboard
import LargeData exposing (LargeData)
import Layout
import Nonempty exposing (Nonempty(..))
import SavedPictures
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Sprite
import TextInput
import Time
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Picture


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { visit : Visit

    -- The screens Back goes to, the nearest first.
    , back : List Visit

    -- The screens Forward goes to again after Back, the nearest first.
    , forward : List Visit

    -- The pictures of these screens, by their addresses.
    , pictures : SeqDict String PictureEntry

    -- Counts the screens, requests and pictures, which tells them apart.
    , counter : Int

    -- Accounts (DID to handle) whose adult or graphic pictures are shown, and those
    -- shown though they ask not to be to people who aren't signed in.
    , adultAllowed : SeqDict Bluesky.Did.Did String
    , signedOutShown : SeqDict Bluesky.Did.Did String

    -- Whether the lists of those accounts are shown in place of the screen.
    , showOptions : Bool

    -- Whether posts an account passed on, rather than wrote, are left out of feeds.
    , hideReposts : Bool
    }


{-| A screen and what has arrived for it.
-}
type alias Visit =
    { number : Int
    , screen : Bluesky.Api.Screen
    , profile : Maybe Bluesky.Api.Profile
    , entries : List Bluesky.Api.Entry
    , cursor : Maybe String
    , waiting : Waiting
    , profileWaiting : Maybe Int
    , error : Maybe String
    }


type Waiting
    = NotWaiting
      -- For the screen's posts, to show in place of any there.
    | WaitingForPosts Int
      -- For the next page, to add.
    | WaitingForMore Int


type alias PictureEntry =
    { number : Int, state : PictureState }


type PictureState
    = PictureLoading
    | PictureLoaded WebViewer.Picture.Stored
    | PictureFailed


type RequestId
    = PostsRequest Int
    | ProfileRequest Int
    | PictureRequest Int


{-| What Main does for the app: fetch an address, or decode a picture in a worker, shrunk
to at most this many pixels across and down.
-}
type Effect
    = Fetch RequestId String
    | Decode RequestId Int (LargeData Bytes)


type OutMsg
    = NoOutMsg
    | Requests (List Effect)


init : Model
init =
    { visit = newVisit 0 Bluesky.Api.PopularScreen
    , back = []
    , forward = []
    , pictures = SeqDict.empty
    , counter = 1
    , adultAllowed = SeqDict.empty
    , signedOutShown = SeqDict.empty
    , showOptions = False
    , hideReposts = False
    }


newVisit : Int -> Bluesky.Api.Screen -> Visit
newVisit number screen =
    { number = number
    , screen = screen
    , profile = Nothing
    , entries = []
    , cursor = Nothing
    , waiting = NotWaiting
    , profileWaiting = Nothing
    , error = Nothing
    }


{-| How many screens Back can go to.
-}
maxBack : Int
maxBack =
    8


avatarSize : Int
avatarSize =
    32


{-| The most pixels an avatar is decoded at (two for each UI pixel, for a 2x screen).
-}
avatarPixels : Int
avatarPixels =
    64


picturePixels : Int
picturePixels =
    600


requestIdToString : RequestId -> String
requestIdToString requestId =
    case requestId of
        PostsRequest number ->
            "posts_" ++ String.fromInt number

        ProfileRequest number ->
            "profile_" ++ String.fromInt number

        PictureRequest number ->
            "picture_" ++ String.fromInt number


stringToRequestId : List String -> Maybe RequestId
stringToRequestId parts =
    case parts of
        [ "posts", number ] ->
            String.toInt number |> Maybe.map PostsRequest

        [ "profile", number ] ->
            String.toInt number |> Maybe.map ProfileRequest

        [ "picture", number ] ->
            String.toInt number |> Maybe.map PictureRequest

        _ ->
            Nothing



-- EVENTS (see App.Handlers)


onAppOpen : App.Event Bluesky.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    refresh model |> toOutMsg


onAppClose : App.Event Bluesky.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


onClick : App.Event Bluesky.Types.UiId -> Bluesky.Types.UiId -> Model -> ( Model, OutMsg )
onClick event uiId model =
    click event uiId model |> toOutMsg


click : App.Event Bluesky.Types.UiId -> Bluesky.Types.UiId -> Model -> ( Model, List Effect )
click event uiId model =
    case uiId of
        Bluesky.Types.HandleInput ->
            ( model, [] )

        Bluesky.Types.GoButton ->
            goTyped event model

        Bluesky.Types.BackButton ->
            goBack model

        Bluesky.Types.ForwardButton ->
            goForward model

        Bluesky.Types.HideRepostsButton ->
            ( { model | hideReposts = not model.hideReposts }, [] )

        Bluesky.Types.PopularButton ->
            open Bluesky.Api.PopularScreen model

        Bluesky.Types.RefreshButton ->
            refresh model

        Bluesky.Types.MoreButton ->
            loadMore model

        Bluesky.Types.PostsViewport _ ->
            ( model, [] )

        Bluesky.Types.AuthorButton index ->
            withEntry
                index
                model
                (\entry -> open (Bluesky.Api.ProfileScreen (Bluesky.Did.toString entry.post.author.did)) model)

        Bluesky.Types.ThreadButton index ->
            withEntry index model (\entry -> open (Bluesky.Api.ThreadScreen entry.post.uri) model)

        Bluesky.Types.QuoteButton index ->
            withEntry index
                model
                (\entry ->
                    case entry.post.quote of
                        Just (Bluesky.Api.Quoted quote) ->
                            open (Bluesky.Api.ThreadScreen quote.uri) model

                        Just Bluesky.Api.QuoteUnavailable ->
                            ( model, [] )

                        Nothing ->
                            ( model, [] )
                )

        Bluesky.Types.OptionsButton ->
            ( { model | showOptions = not model.showOptions }, [] )

        Bluesky.Types.OptionsViewport ->
            ( model, [] )

        Bluesky.Types.AllowAdultButton index ->
            withEntry index model (\entry -> allowAdult entry.post.author model)

        Bluesky.Types.ShowAccountButton index ->
            withEntry index model (\entry -> showAccount entry.post.author model)

        Bluesky.Types.ShowQuotedButton index ->
            withEntry index
                model
                (\entry ->
                    case entry.post.quote of
                        Just (Bluesky.Api.Quoted quote) ->
                            showAccount quote.author model

                        Just Bluesky.Api.QuoteUnavailable ->
                            ( model, [] )

                        Nothing ->
                            ( model, [] )
                )

        Bluesky.Types.ProfileAllowAdultButton ->
            withProfile model (\profile -> allowAdult profile.author model)

        Bluesky.Types.ProfileShowButton ->
            withProfile model (\profile -> showAccount profile.author model)

        Bluesky.Types.RemoveAdultButton did ->
            fetchPictures { model | adultAllowed = SeqDict.remove did model.adultAllowed }

        Bluesky.Types.RemoveShownButton did ->
            fetchPictures { model | signedOutShown = SeqDict.remove did model.signedOutShown }

        Bluesky.Types.PostLink ->
            -- Main finds the link under the mouse and gives it to `openLink`.
            ( model, [] )


withEntry : Int -> Model -> (Bluesky.Api.Entry -> ( Model, List Effect )) -> ( Model, List Effect )
withEntry index model change =
    case Array.get index (Array.fromList model.visit.entries) of
        Just entry ->
            change entry

        Nothing ->
            ( model, [] )


withProfile : Model -> (Bluesky.Api.Profile -> ( Model, List Effect )) -> ( Model, List Effect )
withProfile model change =
    case model.visit.profile of
        Just profile ->
            change profile

        Nothing ->
            ( model, [] )


allowAdult : Bluesky.Api.Author -> Model -> ( Model, List Effect )
allowAdult author model =
    fetchPictures { model | adultAllowed = SeqDict.insert author.did author.handle model.adultAllowed }


showAccount : Bluesky.Api.Author -> Model -> ( Model, List Effect )
showAccount author model =
    fetchPictures { model | signedOutShown = SeqDict.insert author.did author.handle model.signedOutShown }


{-| Whether nothing this account wrote is shown.
-}
accountHidden : Model -> Bluesky.Api.Author -> Bool
accountHidden model author =
    author.signedInOnly && not (SeqDict.member author.did model.signedOutShown)


{-| Whether pictures labelled as adult or graphic are left out: `labelled` says whether
these are.
-}
adultHidden : Model -> Bluesky.Api.Author -> Bool -> Bool
adultHidden model author labelled =
    (labelled || author.sensitive) && not (SeqDict.member author.did model.adultAllowed)


{-| The avatar to show for an account, if any.
-}
avatarUrl : Model -> Bluesky.Api.Author -> Maybe String
avatarUrl model author =
    if accountHidden model author || adultHidden model author False then
        Nothing

    else
        author.avatar


{-| A link in a post to a profile or a post, opened here; Nothing for any other.
-}
openLink : String -> Model -> Maybe ( Model, OutMsg )
openLink url model =
    Bluesky.Api.linkedScreen url |> Maybe.map (\screen -> open screen model |> toOutMsg)


onKey : App.Event Bluesky.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    let
        typing : Bool
        typing =
            event.focus == Just Bluesky.Types.HandleInput
    in
    if (event.alt && press.key == Keyboard.ArrowLeft) || (press.key == Keyboard.Escape && not typing) then
        goBack model |> toOutMsg

    else if event.alt && press.key == Keyboard.ArrowRight then
        goForward model |> toOutMsg

    else if event.ctrl && press.key == Keyboard.Character "r" && not press.repeat then
        refresh model |> toOutMsg

    else if typing && press.key == Keyboard.Enter && not event.ctrl then
        goTyped event model |> toOutMsg

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Bluesky.Types.UiId -> Bluesky.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Bluesky.Types.UiId -> Bluesky.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


toOutMsg : ( Model, List Effect ) -> ( Model, OutMsg )
toOutMsg ( model, effects ) =
    ( model
    , if List.isEmpty effects then
        NoOutMsg

      else
        Requests effects
    )



-- MOVING BETWEEN SCREENS


goTyped : App.Event Bluesky.Types.UiId -> Model -> ( Model, List Effect )
goTyped event model =
    case
        Ui.getTextInput (UiId.Bluesky Bluesky.Types.HandleInput) event
            |> .current
            |> .text
            |> Bluesky.Api.screenFromTyped
    of
        Just screen ->
            open screen model

        Nothing ->
            ( model, [] )


{-| Shows a new screen, after the one shown.
-}
open : Bluesky.Api.Screen -> Model -> ( Model, List Effect )
open screen model =
    if screen == model.visit.screen then
        refresh { model | showOptions = False }

    else
        load
            { model
                | showOptions = False
                , visit = newVisit model.counter screen
                , back = List.take maxBack (model.visit :: model.back)
                , forward = []
                , counter = model.counter + 1
            }


goBack : Model -> ( Model, List Effect )
goBack model =
    if model.showOptions then
        ( { model | showOptions = False }, [] )

    else
        goBackAScreen model


goBackAScreen : Model -> ( Model, List Effect )
goBackAScreen model =
    case model.back of
        visit :: back ->
            show { model | visit = visit, back = back, forward = model.visit :: model.forward }

        [] ->
            ( model, [] )


goForward : Model -> ( Model, List Effect )
goForward model =
    case model.forward of
        visit :: forward ->
            show { model | showOptions = False, visit = visit, back = model.visit :: model.back, forward = forward }

        [] ->
            ( model, [] )


{-| Gets what a screen gone back or forward to is missing.
-}
show : Model -> ( Model, List Effect )
show model =
    if List.isEmpty model.visit.entries && model.visit.waiting == NotWaiting then
        load model

    else
        fetchPictures model


{-| Loads the screen shown again, and the pictures that failed.
-}
refresh : Model -> ( Model, List Effect )
refresh model =
    load { model | pictures = SeqDict.filter (\_ picture -> picture.state /= PictureFailed) model.pictures }


load : Model -> ( Model, List Effect )
load model =
    let
        visit : Visit
        visit =
            model.visit

        postsNumber : Int
        postsNumber =
            model.counter

        profileNumber : Int
        profileNumber =
            model.counter + 1

        ( profileWaiting, profileFetch ) =
            case visit.screen of
                Bluesky.Api.ProfileScreen actor ->
                    ( Just profileNumber, [ Fetch (ProfileRequest profileNumber) (Bluesky.Api.profileUrl actor) ] )

                Bluesky.Api.PopularScreen ->
                    ( Nothing, [] )

                Bluesky.Api.ThreadScreen _ ->
                    ( Nothing, [] )

        ( withPictures, pictureFetches ) =
            fetchPictures
                { model
                    | visit =
                        { visit
                            | waiting = WaitingForPosts postsNumber
                            , profileWaiting = profileWaiting
                            , error = Nothing
                        }
                    , counter = model.counter + 2
                }
    in
    ( withPictures
    , Fetch (PostsRequest postsNumber) (Bluesky.Api.feedUrl visit.screen Nothing) :: profileFetch ++ pictureFetches
    )


loadMore : Model -> ( Model, List Effect )
loadMore model =
    let
        visit : Visit
        visit =
            model.visit
    in
    case ( visit.waiting == NotWaiting, visit.cursor ) of
        ( True, Just cursor ) ->
            ( { model
                | visit = { visit | waiting = WaitingForMore model.counter, error = Nothing }
                , counter = model.counter + 1
              }
            , [ Fetch (PostsRequest model.counter) (Bluesky.Api.feedUrl visit.screen (Just cursor)) ]
            )

        _ ->
            ( model, [] )



-- ANSWERS


{-| An answer to one of the app's requests: the new model, and what to do next.
-}
gotHttpRequest : RequestId -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotHttpRequest requestId result model =
    case requestId of
        PostsRequest number ->
            fetchPictures (updateVisits (gotPosts number result) model)

        ProfileRequest number ->
            fetchPictures (updateVisits (gotProfile number result) model)

        PictureRequest number ->
            case pictureAt number model of
                Just ( url, _ ) ->
                    case result of
                        Ok response ->
                            if response.status >= 200 && response.status < 300 then
                                ( model, [ Decode requestId (pixelsFor url model) response.body ] )

                            else
                                ( setPicture number PictureFailed model, [] )

                        Err _ ->
                            ( setPicture number PictureFailed model, [] )

                Nothing ->
                    ( model, [] )


{-| A worker's answer to a `Decode`.
-}
gotPicture : RequestId -> Result String WebViewer.Picture.Picture -> Model -> Model
gotPicture requestId result model =
    case requestId of
        PictureRequest number ->
            setPicture number
                (case result of
                    Ok picture ->
                        PictureLoaded (WebViewer.Picture.store picture)

                    Err _ ->
                        PictureFailed
                )
                model

        PostsRequest _ ->
            model

        ProfileRequest _ ->
            model


updateVisits : (Visit -> Visit) -> Model -> Model
updateVisits change model =
    { model | visit = change model.visit, back = List.map change model.back, forward = List.map change model.forward }


decodeBody : Json.Decode.Decoder a -> Effect.HttpResponse -> Result Effect.HttpError a
decodeBody decoder response =
    if response.status >= 200 && response.status < 300 then
        case Json.Decode.decodeString decoder (Effect.bodyToString response.body |> Maybe.withDefault "") of
            Ok value ->
                Ok value

            Err _ ->
                Err (Effect.BadBody { status = response.status, body = "" })

    else
        Err (Effect.badBody response)


{-| Why a request failed, with what Bluesky says about it if it says.
-}
errorText : Effect.HttpError -> String
errorText error =
    case error of
        Effect.BadBody { body } ->
            case Json.Decode.decodeString (Json.Decode.field "message" Json.Decode.string) body of
                Ok message ->
                    message

                Err _ ->
                    Effect.httpErrorToString error

        _ ->
            Effect.httpErrorToString error


gotPosts : Int -> Result Effect.HttpError Effect.HttpResponse -> Visit -> Visit
gotPosts number result visit =
    let
        page : Result Effect.HttpError { entries : List Bluesky.Api.Entry, cursor : Maybe String }
        page =
            Result.andThen
                (decodeBody
                    (case visit.screen of
                        Bluesky.Api.ThreadScreen _ ->
                            Json.Decode.map
                                (\entries -> { entries = entries, cursor = Nothing })
                                Bluesky.Api.decodeThread

                        Bluesky.Api.PopularScreen ->
                            Bluesky.Api.decodeFeed

                        Bluesky.Api.ProfileScreen _ ->
                            Bluesky.Api.decodeFeed
                    )
                )
                result

        finish : (List Bluesky.Api.Entry -> List Bluesky.Api.Entry) -> Visit
        finish combine =
            case page of
                Ok { entries, cursor } ->
                    { visit | entries = combine entries, cursor = cursor, waiting = NotWaiting }

                Err error ->
                    { visit | waiting = NotWaiting, error = Just (errorText error) }
    in
    if visit.waiting == WaitingForPosts number then
        finish identity

    else if visit.waiting == WaitingForMore number then
        finish
            (\entries ->
                let
                    have : SeqSet Bluesky.PostUri.PostUri
                    have =
                        SeqSet.fromList (List.map (\entry -> entry.post.uri) visit.entries)
                in
                visit.entries ++ List.filter (\entry -> not (SeqSet.member entry.post.uri have)) entries
            )

    else
        visit


gotProfile : Int -> Result Effect.HttpError Effect.HttpResponse -> Visit -> Visit
gotProfile number result visit =
    if visit.profileWaiting == Just number then
        case Result.andThen (decodeBody Bluesky.Api.decodeProfile) result of
            Ok profile ->
                { visit | profile = Just profile, profileWaiting = Nothing }

            Err error ->
                { visit | profileWaiting = Nothing, error = Just (errorText error) }

    else
        visit



-- PICTURES


{-| The addresses of the pictures a screen shows, the avatars first.
-}
visitPictures : Model -> Visit -> { avatars : List String, others : List String }
visitPictures model visit =
    let
        shownPosts : List Bluesky.Api.Post
        shownPosts =
            List.map .post visit.entries |> List.filter (\post -> not (accountHidden model post.author))

        postPictures : Bluesky.Api.Post -> List String
        postPictures post =
            if adultHidden model post.author post.sensitive then
                []

            else
                List.map .url post.pictures
                    ++ List.filterMap identity [ Maybe.andThen .thumb post.card ]
    in
    { avatars =
        List.filterMap identity
            (Maybe.andThen (\profile -> avatarUrl model profile.author) visit.profile
                :: List.map (\post -> avatarUrl model post.author) shownPosts
            )
    , others = List.concatMap postPictures shownPosts
    }


{-| Asks for the pictures of the screen shown that aren't there, and drops those no screen
shows any more.
-}
fetchPictures : Model -> ( Model, List Effect )
fetchPictures model =
    let
        allWanted : SeqSet String
        allWanted =
            List.concatMap
                (\visit ->
                    let
                        pictures =
                            visitPictures model visit
                    in
                    pictures.avatars ++ pictures.others
                )
                (model.visit :: model.back ++ model.forward)
                |> SeqSet.fromList

        shown =
            visitPictures model model.visit

        kept : SeqDict String PictureEntry
        kept =
            SeqDict.filter (\url _ -> SeqSet.member url allWanted) model.pictures

        add url ( model2, fetches ) =
            if SeqDict.member url model2.pictures then
                ( model2, fetches )

            else
                ( { model2
                    | pictures = SeqDict.insert url { number = model2.counter, state = PictureLoading } model2.pictures
                    , counter = model2.counter + 1
                  }
                , Fetch (PictureRequest model2.counter) url :: fetches
                )

        ( added, reversed ) =
            List.foldl add ( { model | pictures = kept }, [] ) (shown.avatars ++ shown.others)
    in
    ( added, List.reverse reversed )


pictureAt : Int -> Model -> Maybe ( String, PictureEntry )
pictureAt number model =
    SeqDict.toList model.pictures
        |> List.filter (\( _, picture ) -> picture.number == number)
        |> List.head


setPicture : Int -> PictureState -> Model -> Model
setPicture number state model =
    case pictureAt number model of
        Just ( url, _ ) ->
            { model | pictures = SeqDict.insert url { number = number, state = state } model.pictures }

        Nothing ->
            model


{-| How big to decode the picture at this address.
-}
pixelsFor : String -> Model -> Int
pixelsFor url model =
    if
        List.any
            (\visit -> List.member url (visitPictures model visit).avatars)
            (model.visit :: model.back ++ model.forward)
    then
        avatarPixels

    else
        picturePixels



-- VIEW


{-| Only room for the window's border: what is in it goes to the screen's edge.
-}
windowPadding : Int
windowPadding =
    1


gap : Int
gap =
    8


postSpacing : Int
postSpacing =
    16


replyIndent : Int
replyIndent =
    16


maxIndent : Int
maxIndent =
    5


{-| The box a post's picture fits in (UI pixels), if it has only the one.
-}
pictureBox : ( Int, Int )
pictureBox =
    ( 400, 300 )


{-| The box each of several pictures fits in, so that two go side by side.
-}
severalPictureBox : ( Int, Int )
severalPictureBox =
    ( 260, 260 )


textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 250, masked = False }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen, Layout.EighthScreen ]


view : SavedPictures.Model -> Coord Units.UiPixels -> Maybe Time.Posix -> Model -> Ui.Element UiId
view savedPictures windowSize time model =
    let
        visit : Visit
        visit =
            model.visit

        status : Ui.TargetSize -> Ui.Element UiId
        status =
            case visit.error of
                Just error ->
                    Ui.ellipsisText2 { color = Color.errorColor, font = Sprite.Sans Sprite.Regular } error

                Nothing ->
                    if visit.waiting == NotWaiting then
                        Ui.fixed2 Ui.empty

                    else
                        Ui.ellipsisText2 { color = Color.dimTextColor, font = Sprite.Sans Sprite.Regular } "Loading..."

        button : Bluesky.Types.UiId -> String -> Color -> Ui.TargetSize -> Ui.Element UiId
        button id label color =
            Ui.button2 { id = UiId.Bluesky id, pad = Ui.padXY 6 0 } (Ui.colorText2 color label)
    in
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        (Ui.columnFromTop
            gap
            [ Ui.customText2
                Sprite.Small
                [ { text = "Bluesky"
                  , color = Color.textColor
                  , font = Sprite.Sans Sprite.Bold
                  , decorations = []
                  , link = Nothing
                  }
                ]
            , Ui.rowFromLeft
                gap
                [ Ui.fixed2
                    (Ui.textInput
                        { id = UiId.Bluesky Bluesky.Types.HandleInput, style = textInputStyle, isValid = True }
                    )
                , \_ ->
                    Ui.button { id = UiId.Bluesky Bluesky.Types.GoButton, pad = Ui.padXY 6 0 } (Ui.text "Go to profile")
                ]
            , Ui.rowFromLeft
                gap
                [ button Bluesky.Types.BackButton
                    "< Back"
                    (if List.isEmpty model.back then
                        Color.dimTextColor

                     else
                        Color.textColor
                    )
                , button Bluesky.Types.ForwardButton
                    "Forward >"
                    (if List.isEmpty model.forward then
                        Color.dimTextColor

                     else
                        Color.textColor
                    )
                , button Bluesky.Types.PopularButton "Popular" Color.textColor
                , button Bluesky.Types.RefreshButton "Refresh" Color.textColor
                , Ui.checkbox
                    { id = UiId.Bluesky Bluesky.Types.OptionsButton, pad = Ui.padXY 6 0, isChecked = model.showOptions }
                    (Ui.text "Options")
                    |> Ui.fixed2
                , status
                ]
            , if model.showOptions then
                Ui.viewport2
                    (UiId.Bluesky Bluesky.Types.OptionsViewport)
                    (optionsView model)

              else
                Ui.viewport2
                    (UiId.Bluesky (Bluesky.Types.PostsViewport visit.number))
                    (Ui.column2
                        postSpacing
                        ((case visit.profile of
                            Just profile ->
                                [ profileView model profile ]

                            Nothing ->
                                []
                         )
                            ++ entriesView savedPictures time model
                            ++ footer visit
                        )
                    )
            ]
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


{-| The screen's posts. The ids of their buttons count every post, also those left out.
-}
entriesView : SavedPictures.Model -> Maybe Time.Posix -> Model -> List (Ui.TargetSize -> Ui.Element UiId)
entriesView savedPictures time model =
    List.indexedMap Tuple.pair model.visit.entries
        |> List.filter (\( _, entry ) -> not model.hideReposts || entry.repostedBy == Nothing)
        |> List.map (\( index, entry ) -> entryView savedPictures time model index entry)


{-| The settings, and the two lists of accounts, each account with a button that takes it
off.
-}
optionsView : Model -> Ui.TargetSize -> Ui.Element UiId
optionsView model =
    Ui.column2
        postSpacing
        [ Ui.checkbox
            { id = UiId.Bluesky Bluesky.Types.HideRepostsButton, pad = Ui.padXY 6 0, isChecked = model.hideReposts }
            (Ui.text "Hide reposts")
            |> Ui.fixed2
        , accountList
            "Adult and graphic pictures are shown for"
            Bluesky.Types.RemoveAdultButton
            model.adultAllowed
        , accountList
            "Shown though they ask to be hidden from people who aren't signed in"
            Bluesky.Types.RemoveShownButton
            model.signedOutShown
        ]


accountList :
    String
    -> (Bluesky.Did.Did -> Bluesky.Types.UiId)
    -> SeqDict Bluesky.Did.Did String
    -> Ui.TargetSize
    -> Ui.Element UiId
accountList title remove accounts =
    Ui.column2
        4
        (Ui.customText2 Sprite.Small [ segment Color.textColor (Sprite.Sans Sprite.Bold) title ]
            :: (if SeqDict.isEmpty accounts then
                    [ dimText "No accounts." ]

                else
                    SeqDict.toList accounts
                        |> List.sortBy Tuple.second
                        |> List.map
                            (\( did, handle ) ->
                                Ui.rowFromLeft
                                    gap
                                    [ smallButton (remove did) "Remove"
                                    , Ui.text2 ("@" ++ handle)
                                    ]
                            )
               )
        )


{-| A button as wide as its label, on a line of its own or first in a row.
-}
smallButton : Bluesky.Types.UiId -> String -> Ui.TargetSize -> Ui.Element UiId
smallButton id label =
    Ui.fixed2 (Ui.button { id = UiId.Bluesky id, pad = Ui.padXY 6 0 } (Ui.text label))


{-| Under the last post: a button that adds the next page of them.
-}
footer : Visit -> List (Ui.TargetSize -> Ui.Element UiId)
footer visit =
    if visit.waiting /= NotWaiting then
        []

    else if List.isEmpty visit.entries then
        case visit.error of
            Just _ ->
                []

            Nothing ->
                [ Ui.colorText2 Color.dimTextColor "No posts." ]

    else
        case visit.cursor of
            Just _ ->
                [ Ui.rowFromLeft
                    0
                    [ Ui.button2
                        { id = UiId.Bluesky Bluesky.Types.MoreButton, pad = Ui.padXY 6 0 }
                        (Ui.text2 "More posts")
                    , Ui.fixed2 Ui.empty
                    ]
                ]

            Nothing ->
                []


segment : Color -> Sprite.Font -> String -> Sprite.Segment
segment color font text =
    { text = text, color = color, font = font, decorations = [], link = Nothing }


spanSegment : Bluesky.Api.Span -> Sprite.Segment
spanSegment span =
    case span.link of
        Just _ ->
            { text = span.text
            , color = Color.linkColor
            , font = Sprite.Sans Sprite.Regular
            , decorations = [ Sprite.Underline ]
            , link = span.link
            }

        Nothing ->
            segment Color.textColor (Sprite.Sans Sprite.Regular) span.text


linkedText : List Sprite.Segment -> Ui.TargetSize -> Ui.Element UiId
linkedText segments target =
    Ui.customText2 Sprite.Small segments target
        |> Ui.links (UiId.Bluesky Bluesky.Types.PostLink)


dimText : String -> Ui.TargetSize -> Ui.Element UiId
dimText =
    Ui.colorText2 Color.dimTextColor


{-| A button that looks like the text in it, and is only as big.
-}
textButton : Bluesky.Types.UiId -> (Ui.TargetSize -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
textButton id child target =
    Ui.customButton
        { id = UiId.Bluesky id
        , pad = Ui.noPadding
        , inFront = []
        , style = Ui.NoBorderOrFill
        , borderAndFillFocus = Ui.BorderOnly { borderWidth = 1, borderColor = Color.highlightColor }
        }
        (child target)


{-| An avatar, or the same room left empty while it isn't there.
-}
avatarView : SeqDict String PictureEntry -> Maybe String -> Ui.TargetSize -> Ui.Element UiId
avatarView pictures url =
    let
        picture : Ui.Element UiId
        picture =
            case Maybe.andThen (\address -> SeqDict.get address pictures) url |> Maybe.map .state of
                Just (PictureLoaded data) ->
                    Ui.shrunkPicture ( avatarSize, avatarSize ) data

                Just PictureLoading ->
                    Ui.empty

                Just PictureFailed ->
                    Ui.empty

                Nothing ->
                    Ui.empty
    in
    Ui.fixed2 (Ui.left (Units.ui avatarSize) picture)


pictureView :
    SavedPictures.Model
    -> SeqDict String PictureEntry
    -> ( Int, Int )
    -> Bluesky.Api.Picture
    -> Ui.TargetSize
    -> Ui.Element UiId
pictureView savedPictures pictures ( boxWidth, boxHeight ) picture target =
    let
        width : Int
        width =
            min boxWidth (Maybe.withDefault boxWidth target.width)

        described : String
        described =
            if String.isEmpty picture.alt then
                "[picture]"

            else
                "[picture: " ++ picture.alt ++ "]"
    in
    case SeqDict.get picture.url pictures |> Maybe.map .state of
        Just (PictureLoaded data) ->
            Ui.fixed2
                (Ui.shrunkPicture ( width, boxHeight ) data
                    |> SavedPictures.saveable savedPictures { address = picture.url, description = picture.alt }
                )
                target

        Just PictureLoading ->
            dimText "[loading picture]" { target | width = Just width }

        Just PictureFailed ->
            dimText described { target | width = Just width }

        Nothing ->
            dimText described { target | width = Just width }


picturesView : SavedPictures.Model -> Model -> Int -> Bluesky.Api.Post -> List (Ui.TargetSize -> Ui.Element UiId)
picturesView savedPictures model index post =
    let
        labelled : Bool
        labelled =
            not (List.isEmpty post.pictures) || Maybe.andThen .thumb post.card /= Nothing
    in
    if labelled && adultHidden model post.author post.sensitive then
        [ dimText "[pictures hidden: labelled as adult or graphic]"
        , smallButton (Bluesky.Types.AllowAdultButton index) ("Show adult pictures from @" ++ post.author.handle)
        ]

    else
        case post.pictures of
            [] ->
                []

            [ picture ] ->
                [ pictureView savedPictures model.pictures pictureBox picture ]

            pictures ->
                [ picturesRow savedPictures model.pictures pictures ]


{-| Pictures side by side, going on in another row under them where they don't fit.
-}
picturesRow :
    SavedPictures.Model
    -> SeqDict String PictureEntry
    -> List Bluesky.Api.Picture
    -> Ui.TargetSize
    -> Ui.Element UiId
picturesRow savedPictures pictures shown target =
    let
        ( boxWidth, boxHeight ) =
            severalPictureBox

        width : Int
        width =
            Maybe.withDefault boxWidth target.width

        add : Ui.Element UiId -> List (List (Ui.Element UiId)) -> List (List (Ui.Element UiId))
        add element rows =
            case rows of
                row :: rest ->
                    if Coord.xRaw (Ui.size (Ui.row pictureGap (List.reverse (element :: row)))) > width then
                        [ element ] :: rows

                    else
                        (element :: row) :: rest

                [] ->
                    [ [ element ] ]
    in
    List.map
        (\picture ->
            pictureView savedPictures
                pictures
                ( min width boxWidth, boxHeight )
                picture
                { width = Nothing, height = Nothing }
        )
        shown
        |> List.foldl add []
        |> List.reverse
        |> List.map (\row -> Ui.rowTop pictureGap (List.reverse row))
        |> Ui.column pictureGap
        |> (\column -> Ui.fixed2 column target)


pictureGap : Int
pictureGap =
    4


cardView :
    SavedPictures.Model
    -> SeqDict String PictureEntry
    -> Bool
    -> Bluesky.Api.Card
    -> Ui.TargetSize
    -> Ui.Element UiId
cardView savedPictures pictures sensitive card =
    let
        title : String
        title =
            if String.isEmpty card.title then
                card.url

            else
                card.title
    in
    boxed
        (Ui.column2
            4
            ((case card.thumb of
                Just url ->
                    if sensitive then
                        []

                    else
                        [ pictureView
                            savedPictures
                            pictures
                            ( 300, 160 )
                            { url = url, alt = card.title, size = Nothing }
                        ]

                Nothing ->
                    []
             )
                ++ linkedText
                    [ { text = title
                      , color = Color.linkColor
                      , font = Sprite.Sans Sprite.Bold
                      , decorations = [ Sprite.Underline ]
                      , link = Just card.url
                      }
                    ]
                :: (if String.isEmpty card.description then
                        []

                    else
                        [ dimText card.description ]
                   )
            )
        )


boxed : (Ui.TargetSize -> Ui.Element UiId) -> Ui.TargetSize -> Ui.Element UiId
boxed =
    Ui.el2 { pad = Ui.padXY 6 4, style = Ui.BorderOnly { borderWidth = 1, borderColor = Color.dimTextColor } }


nameLine : Bluesky.Api.Author -> String -> Ui.TargetSize -> Ui.Element UiId
nameLine author age target =
    let
        segments : List Sprite.Segment
        segments =
            [ segment Color.textColor (Sprite.Sans Sprite.Bold) author.name
            , segment Color.dimTextColor (Sprite.Sans Sprite.Regular) ("  @" ++ author.handle ++ "  " ++ age)
            ]
    in
    -- Wrapped to the width but no wider than its words, unlike `Ui.customText2`.
    case target.width of
        Just width ->
            Ui.customTextWrapped Sprite.Small (Units.ui width) segments

        Nothing ->
            Ui.customText Sprite.Small segments


{-| How long ago a post was made, if it says when.
-}
postAge : Maybe Time.Posix -> Maybe Int -> String
postAge time created =
    case created of
        Just seconds ->
            Clock.age time seconds

        Nothing ->
            ""


signedInOnlyText : Bluesky.Api.Author -> String
signedInOnlyText author =
    "@" ++ author.handle ++ " asks for its posts only to be shown to people who are signed in."


quoteView : Maybe Time.Posix -> Model -> Int -> Bluesky.Api.Quote -> Ui.TargetSize -> Ui.Element UiId
quoteView time model index quote =
    case quote of
        Bluesky.Api.Quoted data ->
            boxed
                (Ui.column2
                    4
                    (if accountHidden model data.author then
                        [ dimText (signedInOnlyText data.author)
                        , smallButton (Bluesky.Types.ShowQuotedButton index) "Show this account anyway"
                        ]

                     else
                        [ textButton (Bluesky.Types.QuoteButton index) (nameLine data.author (postAge time data.date))
                        , linkedText (List.map spanSegment data.text)
                        ]
                            ++ (if data.hasMore then
                                    [ dimText "[open the quoted post to see what is attached]" ]

                                else
                                    []
                               )
                    )
                )

        Bluesky.Api.QuoteUnavailable ->
            boxed (dimText "The quoted post isn't available.")


plural : Int -> String -> String -> String
plural number one many =
    String.fromInt number
        ++ " "
        ++ (if number == 1 then
                one

            else
                many
           )


entryView :
    SavedPictures.Model
    -> Maybe Time.Posix
    -> Model
    -> Int
    -> Bluesky.Api.Entry
    -> Ui.TargetSize
    -> Ui.Element UiId
entryView savedPictures time model index entry =
    let
        post : Bluesky.Api.Post
        post =
            entry.post

        context : List (Ui.TargetSize -> Ui.Element UiId)
        context =
            (case entry.repostedBy of
                Just name ->
                    [ dimText ("Reposted by " ++ name) ]

                Nothing ->
                    []
            )
                ++ (case entry.replyingTo of
                        Just handle ->
                            [ dimText ("Replying to @" ++ handle) ]

                        Nothing ->
                            []
                   )

        counts : Ui.TargetSize -> Ui.Element UiId
        counts =
            Ui.rowFromLeft
                0
                [ textButton
                    (Bluesky.Types.ThreadButton index)
                    (Ui.fixed2
                        (Ui.colorText Color.dimTextColor
                            (String.join "   "
                                [ plural post.replies "reply" "replies"
                                , plural post.reposts "repost" "reposts"
                                , plural post.likes "like" "likes"
                                ]
                            )
                        )
                    )
                , Ui.fixed2 Ui.empty
                ]

        body : List (Ui.TargetSize -> Ui.Element UiId)
        body =
            if accountHidden model post.author then
                [ dimText (signedInOnlyText post.author)
                , smallButton (Bluesky.Types.ShowAccountButton index) "Show this account anyway"
                ]

            else
                List.concat
                    [ context
                    , [ textButton (Bluesky.Types.AuthorButton index) (nameLine post.author (postAge time post.date)) ]
                    , if List.isEmpty post.text then
                        []

                      else
                        [ linkedText (List.map spanSegment post.text) ]
                    , picturesView savedPictures model index post
                    , if post.hasVideo then
                        [ dimText "[video: not played here]" ]

                      else
                        []
                    , case post.card of
                        Just card ->
                            [ cardView
                                savedPictures
                                model.pictures
                                (adultHidden model post.author post.sensitive)
                                card
                            ]

                        Nothing ->
                            []
                    , case post.quote of
                        Just quote ->
                            [ quoteView time model index quote ]

                        Nothing ->
                            []
                    , [ counts ]
                    ]

        row : Ui.TargetSize -> Ui.Element UiId
        row =
            Ui.rowFromLeftTop
                gap
                [ avatarView model.pictures (avatarUrl model post.author)
                , Ui.column2 4 body
                ]

        focusedRow : Ui.TargetSize -> Ui.Element UiId
        focusedRow =
            if entry.focused then
                Ui.el2
                    { pad = Ui.padXY 4 4
                    , style = Ui.BorderOnly { borderWidth = 1, borderColor = Color.highlightColor }
                    }
                    row

            else
                row
    in
    if entry.depth == 0 then
        focusedRow

    else
        Ui.rowFromLeft
            0
            [ Ui.fixed2 (Ui.left (Units.ui (replyIndent * min maxIndent entry.depth)) Ui.empty)
            , focusedRow
            ]


profileView : Model -> Bluesky.Api.Profile -> Ui.TargetSize -> Ui.Element UiId
profileView model profile =
    let
        about : List (Ui.TargetSize -> Ui.Element UiId)
        about =
            if accountHidden model profile.author then
                [ dimText (signedInOnlyText profile.author)
                , smallButton Bluesky.Types.ProfileShowButton "Show this account anyway"
                ]

            else
                [ Ui.text2 profile.description
                , dimText
                    (String.join "   "
                        [ plural profile.followers "follower" "followers"
                        , String.fromInt profile.follows ++ " following"
                        , plural profile.posts "post" "posts"
                        ]
                    )
                ]

        adult : List (Ui.TargetSize -> Ui.Element UiId)
        adult =
            if adultHidden model profile.author False then
                [ dimText "This account is labelled as adult or graphic."
                , smallButton Bluesky.Types.ProfileAllowAdultButton "Show its adult pictures"
                ]

            else
                []
    in
    boxed
        (Ui.rowFromLeftTop
            gap
            [ avatarView model.pictures (avatarUrl model profile.author)
            , Ui.column2
                4
                (Ui.customText2 Sprite.Small [ segment Color.textColor (Sprite.Sans Sprite.Bold) profile.author.name ]
                    :: dimText ("@" ++ profile.author.handle)
                    :: about
                    ++ adult
                )
            ]
        )
