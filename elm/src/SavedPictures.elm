module SavedPictures exposing
    ( Effect(..)
    , Model
    , Save
    , SavedPicture
    , State(..)
    , add
    , addressOf
    , cancel
    , deleted
    , fullSizeAddress
    , gotHttpRequest
    , gotStudied
    , init
    , save
    , saveable
    , userAgent
    )

{-| Saving pictures shown in the web viewer and the other apps that show the web's. Each has a
Save button while the mouse is over it (`saveable`), which works the same in every app: Main has
the clicks and what is being saved (`Model`), and the pictures saved go in the Media viewer's list.

Saving fetches the picture's file again rather than keeping what the app shows, which is shrunk
and has lost what the file says about itself (PictureInfo.elm). Where the app shows a small copy
and it is known where the full-size one is (`fullSizeAddress`), that one is fetched, and the small
one only if that doesn't work out.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Coord exposing (Coord)
import Effect
import Hex
import LargeData exposing (LargeData)
import PictureInfo
import SeqDict exposing (SeqDict)
import Time
import Ui
import UiId exposing (UiId)
import Units
import WebViewer.Picture


{-| The pictures being saved, and those that have been, by the address the app showing them has
them from: what their buttons say.
-}
type alias Model =
    { saves : SeqDict String Save
    , count : Int
    }


{-| `number` is in the ids of its requests.
-}
type alias Save =
    { number : Int
    , description : String
    , state : State
    }


type State
    = -- The file at this address is on its way.
      Fetching String
    | -- It came from this address, and a worker is decoding it.
      Studying String (LargeData Bytes)
    | Saved
    | Failed


{-| A picture that was saved: its file as it came, and what a worker made of it (see
WebViewer.Picture.Studied). `shownAt` is the address the app showed it from, and `address` the
one the file is from.
-}
type alias SavedPicture =
    { shownAt : String
    , address : String
    , name : String
    , description : String
    , savedAt : Time.Posix
    , file : LargeData Bytes
    , fileSize : Int
    , picture : LargeData WebViewer.Picture.Picture
    , preview : LargeData WebViewer.Picture.Picture
    , info : PictureInfo.Info
    }


{-| What Main does for it, with the save's number: fetch an address, or have a worker decode a file.
-}
type Effect
    = Fetch Int String
    | Study Int (LargeData Bytes)


init : Model
init =
    { saves = SeqDict.empty, count = 0 }


{-| Wikimedia asks every program to say who it is and how to reach its authors.
-}
userAgent : String
userAgent =
    "ElmOS/0.1 (https://github.com/MartinSStewart/Elm-OS)"


{-| A press of a picture's Save button.
-}
save : { address : String, description : String } -> Model -> ( Model, List Effect )
save { address, description } model =
    let
        from : String
        from =
            fullSizeAddress address |> Maybe.withDefault address

        start : ( Model, List Effect )
        start =
            ( { saves = SeqDict.insert address { number = model.count, description = description, state = Fetching from } model.saves
              , count = model.count + 1
              }
            , [ Fetch model.count from ]
            )
    in
    case SeqDict.get address model.saves |> Maybe.map .state of
        Just (Fetching _) ->
            ( model, [] )

        Just (Studying _ _) ->
            ( model, [] )

        Just Saved ->
            ( model, [] )

        Just Failed ->
            start

        Nothing ->
            start


{-| Saves a picture's file that another app got (Syncthing). `address` tells it apart, and its last
part is the picture's name.
-}
add : String -> LargeData Bytes -> Model -> ( Model, List Effect )
add address file model =
    ( { saves =
            SeqDict.insert address
                { number = model.count, description = "", state = Studying address file }
                model.saves
      , count = model.count + 1
      }
    , [ Study model.count file ]
    )


{-| Whatever is being saved from this address isn't any more.
-}
cancel : String -> Model -> Model
cancel address model =
    { model | saves = SeqDict.remove address model.saves }


gotHttpRequest : Int -> Result Effect.HttpError Effect.HttpResponse -> Model -> ( Model, List Effect )
gotHttpRequest number result model =
    case find number model of
        Just ( shownAt, { state } ) ->
            case state of
                Fetching address ->
                    case result of
                        Ok response ->
                            if response.status >= 200 && response.status < 300 then
                                ( setState shownAt (Studying address response.body) model, [ Study number response.body ] )

                            else
                                failed number shownAt address model

                        Err _ ->
                            failed number shownAt address model

                Studying _ _ ->
                    ( model, [] )

                Saved ->
                    ( model, [] )

                Failed ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


{-| A worker's answer to a `Study`, with the time: the picture, if it is one.
-}
gotStudied : Time.Posix -> Int -> Result String WebViewer.Picture.Studied -> Model -> ( Model, List Effect, Maybe SavedPicture )
gotStudied now number result model =
    case find number model of
        Just ( shownAt, { state, description } ) ->
            case state of
                Studying address file ->
                    case result of
                        Ok studied ->
                            ( setState shownAt Saved model
                            , []
                            , Just
                                { shownAt = shownAt
                                , address = address
                                , name = fileName address
                                , description = description
                                , savedAt = now
                                , file = file
                                , fileSize = Bytes.width (LargeData.get file)
                                , picture = LargeData.set studied.picture
                                , preview = LargeData.set studied.preview
                                , info = studied.info
                                }
                            )

                        Err _ ->
                            let
                                ( model2, effects ) =
                                    failed number shownAt address model
                            in
                            ( model2, effects, Nothing )

                Fetching _ ->
                    ( model, [], Nothing )

                Saved ->
                    ( model, [], Nothing )

                Failed ->
                    ( model, [], Nothing )

        Nothing ->
            ( model, [], Nothing )


{-| What is at this address can't be saved: tries the picture the app shows, unless that was it.
-}
failed : Int -> String -> String -> Model -> ( Model, List Effect )
failed number shownAt address model =
    if address == shownAt then
        ( setState shownAt Failed model, [] )

    else
        ( setState shownAt (Fetching shownAt) model, [ Fetch number shownAt ] )


{-| The picture was deleted from the Media viewer, and can be saved again.
-}
deleted : SavedPicture -> Model -> Model
deleted picture model =
    { model | saves = SeqDict.remove picture.shownAt model.saves }


{-| What the save with this number is of, by the address it was shown from.
-}
addressOf : Int -> Model -> Maybe String
addressOf number model =
    find number model |> Maybe.map Tuple.first


find : Int -> Model -> Maybe ( String, Save )
find number model =
    SeqDict.toList model.saves |> List.filter (\( _, saving ) -> saving.number == number) |> List.head


setState : String -> State -> Model -> Model
setState shownAt state model =
    { model | saves = SeqDict.update shownAt (Maybe.map (\saving -> { saving | state = state })) model.saves }



-- ADDRESSES


{-| Where the full-size file of a picture shown small is, for the sites whose addresses say:
Wikimedia's thumbnails, Bluesky's and Reddit's smaller copies.
-}
fullSizeAddress : String -> Maybe String
fullSizeAddress address =
    let
        path : String
        path =
            withoutQuery address
    in
    case String.split "/" path of
        [ "https:", "", host, "wikipedia", project, "thumb", first, second, file, _ ] ->
            if List.member host [ "upload.wikimedia.org", "thumb.wikimedia.org" ] && isPictureName file then
                Just (String.join "/" [ "https://upload.wikimedia.org/wikipedia", project, first, second, file ])

            else
                Nothing

        [ "https:", "", "preview.redd.it", file ] ->
            if isPictureName file then
                -- A name may start with the post's title, as in some-title-v0-abc.jpg.
                Just ("https://i.redd.it/" ++ (String.split "-" file |> List.reverse |> List.head |> Maybe.withDefault file))

            else
                Nothing

        "https:" :: "" :: "cdn.bsky.app" :: "img" :: "feed_thumbnail" :: rest ->
            Just ("https://cdn.bsky.app/img/feed_fullsize/" ++ String.join "/" rest)

        _ ->
            Nothing


isPictureName : String -> Bool
isPictureName name =
    List.any (\ending -> String.endsWith ending (String.toLower name)) [ ".jpg", ".jpeg", ".png", ".webp" ]


withoutQuery : String -> String
withoutQuery address =
    String.split "?" address |> List.head |> Maybe.withDefault address


{-| The last part of an address, as in "Eiffel Tower.jpg".
-}
fileName : String -> String
fileName address =
    withoutQuery address
        |> String.split "/"
        |> List.filter (\part -> part /= "")
        |> List.reverse
        |> List.head
        |> Maybe.withDefault address
        |> decodePercent
        |> String.replace "_" " "


{-| Text from part of an address: each %XX is a byte of its UTF-8.
-}
decodePercent : String -> String
decodePercent text =
    let
        encoded : List Bytes.Encode.Encoder
        encoded =
            case String.split "%" text of
                first :: rest ->
                    Bytes.Encode.string first
                        :: List.map
                            (\part ->
                                case Hex.fromString (String.toLower (String.left 2 part)) of
                                    Ok byte ->
                                        Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 byte, Bytes.Encode.string (String.dropLeft 2 part) ]

                                    Err _ ->
                                        Bytes.Encode.string ("%" ++ part)
                            )
                            rest

                [] ->
                    []

        bytes : Bytes
        bytes =
            Bytes.Encode.encode (Bytes.Encode.sequence encoded)
    in
    Bytes.Decode.decode (Bytes.Decode.string (Bytes.width bytes)) bytes |> Maybe.withDefault text



-- VIEW


{-| A picture from this address, with a Save button in its top right corner while the mouse is
over it. Not on one too small to hold the button, such as an icon. A large one, with more to see
than the app shows, has a Zoom button beside it (PictureZoom.elm). `decoded` is the size of the
picture the app has, which `picture` may show shrunk.
-}
saveable : Model -> { address : String, description : String } -> { a | width : Int, height : Int } -> Ui.Element UiId -> Ui.Element UiId
saveable model source decoded picture =
    let
        saveButton : Ui.Element UiId
        saveButton =
            Ui.button
                { id = UiId.SavePictureButton source, pad = Ui.padXY 6 2 }
                (Ui.text (label (SeqDict.get source.address model.saves |> Maybe.map .state)))

        ( shownWidth, shownHeight ) =
            Coord.toTuple (Ui.size picture)

        -- The app shows it smaller than it has it, it may have been shrunk as it was decoded,
        -- or there is a bigger copy of it. (Shrinking is by a whole factor, so a shrunk picture
        -- is more than half of the limit across or down.)
        large : Bool
        large =
            max shownWidth shownHeight
                >= 100
                && (decoded.width
                        > shownWidth
                        || max decoded.width decoded.height
                        > WebViewer.Picture.maxSize
                        // 2
                        || fullSizeAddress source.address
                        /= Nothing
                   )

        margin : Int
        margin =
            4

        fits : Ui.Element UiId -> Bool
        fits buttons =
            let
                space : Coord Units.UiPixels
                space =
                    Coord.minus (Ui.size buttons) (Ui.size picture)
            in
            Coord.xRaw space >= 2 * margin && Coord.yRaw space >= 2 * margin

        withButtons : Ui.Element UiId -> Ui.Element UiId
        withButtons buttons =
            Ui.showOnHover
                (UiId.SaveablePicture source.address)
                ( Coord.xy (shownWidth - Coord.xRaw (Ui.size buttons) - margin) margin, buttons )
                picture

        zoomAndSave : Ui.Element UiId
        zoomAndSave =
            Ui.row
                margin
                [ Ui.button { id = UiId.ZoomPictureButton source, pad = Ui.padXY 6 2 } (Ui.text "Zoom")
                , saveButton
                ]
    in
    if large && fits zoomAndSave then
        withButtons zoomAndSave

    else if fits saveButton then
        withButtons saveButton

    else
        picture


label : Maybe State -> String
label state =
    case state of
        Nothing ->
            "Save"

        Just (Fetching _) ->
            "Saving..."

        Just (Studying _ _) ->
            "Saving..."

        Just Saved ->
            "View saved"

        Just Failed ->
            "Retry save"
