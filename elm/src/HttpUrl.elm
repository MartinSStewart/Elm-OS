module HttpUrl exposing (HttpUrl, Typed, anywhere, encode, fromTyped, on, toString, typed, typedToString)

{-| The address of a request (Effect.Http and Effect.WebSocketOpen). It is opaque, so that an app
can't send what it knows to just any server: a new place to send something shows up in a review.

Each app that makes requests has a module for them, named after it: Calendar.Url, WorldMap.Url. It has
a type with a variant for everything the app asks for, holding what is sent along, and turns
it into an HttpUrl:

  - `on` is for the servers the app names there.
  - `fromTyped` is for an address the person typed. Only Ui.typedUrl makes a `Typed`, from
    what is in a text box, so an app can't pass off an address of its own as one.
  - `anywhere` is for any address at all, so only the few modules that can't do without it have it.

tools/wire refuses to build a program that uses these elsewhere (`restricted` in
WireGen/Generate.elm).

What this doesn't stop: an app can hide something in what it sends a server it is allowed to ask,
that server can send the request on to another one, and a link that is clicked can go anywhere.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Hex


type HttpUrl
    = HttpUrl String


{-| An address the person typed. WireGen.Generate knows this type by its name, so that a type that
looks the same can't be saved in its place and read back as one.
-}
type Typed
    = Typed String


toString : HttpUrl -> String
toString (HttpUrl url) =
    url


{-| This address, if it is on one of these servers. A name is one server's, or with "\*." in front that
of any under it: "\*.redd.it" is for "i.redd.it", but not for "redd.it". An address on another
server gives one that no request can be sent to, so it fails as a bad URL.
-}
on : List String -> String -> HttpUrl
on servers url =
    case serverOf url of
        Just server ->
            if List.any (isServer server) servers then
                HttpUrl url

            else
                notAllowed url

        Nothing ->
            notAllowed url


{-| The host refuses it before it asks any server, as it has spaces and no scheme.
-}
notAllowed : String -> HttpUrl
notAllowed url =
    HttpUrl ("(not one of the app's servers) " ++ url)


isServer : String -> String -> Bool
isServer server allowed =
    if String.startsWith "*." allowed then
        String.endsWith (String.dropLeft 1 allowed) server

    else
        server == allowed


{-| The name of the server an address is on. Nothing for one that the host could read in another way
than this does: with a user name (`https://a@b`), a backslash or anything else odd before the path.
-}
serverOf : String -> Maybe String
serverOf url =
    case String.split "://" url of
        scheme :: rest :: _ ->
            if List.member scheme [ "https", "http", "wss", "ws" ] then
                case String.split ":" (untilPath rest) of
                    [ name ] ->
                        serverName name

                    [ name, portNumber ] ->
                        if String.all Char.isDigit portNumber then
                            serverName name

                        else
                            Nothing

                    _ ->
                        Nothing

            else
                Nothing

        _ ->
            Nothing


untilPath : String -> String
untilPath rest =
    [ "/", "?", "#" ]
        |> List.foldl (\end text -> String.split end text |> List.head |> Maybe.withDefault "") rest


serverName : String -> Maybe String
serverName name =
    if name /= "" && String.all (\char -> Char.isAlphaNum char || char == '-' || char == '.') name then
        Just (String.toLower name)

    else
        Nothing


anywhere : String -> HttpUrl
anywhere =
    HttpUrl


{-| What was typed, as an address: with <https://> in front if it had no scheme, and in place of the
webcal:// of calendars. Nothing if nothing was typed.
-}
typed : String -> Maybe Typed
typed text =
    let
        trimmed : String
        trimmed =
            String.trim text
    in
    if trimmed == "" then
        Nothing

    else if String.startsWith "webcal://" trimmed then
        Just (Typed ("https://" ++ String.dropLeft 9 trimmed))

    else if String.contains "://" trimmed then
        Just (Typed trimmed)

    else
        Just (Typed ("https://" ++ trimmed))


typedToString : Typed -> String
typedToString (Typed url) =
    url


fromTyped : Typed -> HttpUrl
fromTyped (Typed url) =
    HttpUrl url


{-| Text as part of an address: all but letters, digits and `-_.~` as %XX of its UTF-8.
-}
encode : String -> String
encode text =
    let
        bytes : Bytes
        bytes =
            Bytes.Encode.encode (Bytes.Encode.string text)

        encodeByte : Int -> String
        encodeByte byte =
            let
                char =
                    Char.fromCode byte
            in
            if byte < 128 && (Char.isAlphaNum char || String.contains (String.fromChar char) "-_.~") then
                String.fromChar char

            else
                "%" ++ String.toUpper (String.padLeft 2 '0' (Hex.toString byte))
    in
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, encoded ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (String.concat (List.reverse encoded)))

                else
                    Bytes.Decode.map
                        (\byte -> Bytes.Decode.Loop ( left - 1, encodeByte byte :: encoded ))
                        Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault ""
