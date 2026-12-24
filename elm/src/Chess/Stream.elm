module Chess.Stream exposing
    ( Stream
    , feed
    , finish
    , init
    , request
    )

{-| An HTTP response that goes on and on, read from the bytes of a TLS connection
(Effect.TlsOpen), for the answers Lichess streams: a line of JSON for each thing that
happens, and an empty line every few seconds. Effect.Http only gives a response once it
has ended, so these are read here instead.

The bytes are kept as a string of one `Char` per byte (Email.Imap.bytesToString), so a
chunk's length, which counts bytes, is the string's length. The JSON Lichess streams to
this app is ASCII.

-}


type alias Stream =
    { -- Received and not read yet: the head, or a part of a chunk.
      buffer : String
    , -- The response's status, once its head has been read.
      status : Maybe Int
    , chunked : Bool
    , -- The body received since its last line break.
      line : String
    }


init : Stream
init =
    { buffer = "", status = Nothing, chunked = False, line = "" }


{-| The request to send once the connection is open. `body` is a form's fields, encoded
(application/x-www-form-urlencoded), for a POST.
-}
request : { method : String, path : String, token : String, body : Maybe String } -> String
request { method, path, token, body } =
    String.join "\u{000D}\n"
        ([ method ++ " " ++ path ++ " HTTP/1.1"
         , "Host: lichess.org"
         , "Authorization: Bearer " ++ token
         , "Accept: application/x-ndjson"
         , "User-Agent: ElmOS"
         , "Connection: close"
         ]
            ++ (case body of
                    Just form ->
                        [ "Content-Type: application/x-www-form-urlencoded"
                        , "Content-Length: " ++ String.fromInt (String.length form)
                        ]

                    Nothing ->
                        []
               )
            ++ [ "", Maybe.withDefault "" body ]
        )


{-| The bytes that came next: the stream after them, and the lines of the body they
finished, leaving out empty ones.
-}
feed : String -> Stream -> ( Stream, List String )
feed bytes stream =
    let
        stream2 =
            { stream | buffer = stream.buffer ++ bytes }
    in
    case stream2.status of
        Just _ ->
            readBody stream2

        Nothing ->
            case String.indexes "\u{000D}\n\u{000D}\n" stream2.buffer of
                end :: _ ->
                    let
                        head =
                            String.lines (String.left end stream2.buffer)
                    in
                    readBody
                        { stream2
                            | buffer = String.dropLeft (end + 4) stream2.buffer
                            , status =
                                head
                                    |> List.head
                                    |> Maybe.andThen (\first -> List.head (List.drop 1 (String.words first)))
                                    |> Maybe.andThen String.toInt
                                    |> Maybe.withDefault 0
                                    |> Just
                            , chunked =
                                List.any
                                    (\header ->
                                        let
                                            lower =
                                                String.toLower header
                                        in
                                        String.startsWith "transfer-encoding:" lower && String.contains "chunked" lower
                                    )
                                    head
                        }

                [] ->
                    ( stream2, [] )


readBody : Stream -> ( Stream, List String )
readBody stream =
    let
        ( decoded, rest ) =
            if stream.chunked then
                dechunk stream.buffer []

            else
                ( stream.buffer, "" )

        parts =
            String.split "\n" (stream.line ++ decoded)

        ( complete, last ) =
            case List.reverse parts of
                final :: earlier ->
                    ( List.reverse earlier, final )

                [] ->
                    ( [], "" )
    in
    ( { stream | buffer = rest, line = last }
    , List.filterMap nonEmpty complete
    )


nonEmpty : String -> Maybe String
nonEmpty line =
    let
        trimmed =
            String.trim line
    in
    if trimmed == "" then
        Nothing

    else
        Just trimmed


{-| Takes the whole chunks off the front of a chunked body: what they hold, and what is
left.
-}
dechunk : String -> List String -> ( String, String )
dechunk buffer done =
    case String.indexes "\u{000D}\n" (String.left 20 buffer) of
        end :: _ ->
            let
                size =
                    hex (String.left end buffer)

                after =
                    max 1 (end + 2 + size + 2)
            in
            if size > 0 && String.length buffer >= after then
                dechunk (String.dropLeft after buffer) (String.slice (end + 2) (end + 2 + size) buffer :: done)

            else
                -- Size 0 is the last chunk.
                ( String.concat (List.reverse done), buffer )

        [] ->
            ( String.concat (List.reverse done), buffer )


hex : String -> Int
hex text =
    String.foldl
        (\char total ->
            let
                code =
                    Char.toCode (Char.toLower char)
            in
            if Char.isDigit char then
                total * 16 + code - Char.toCode '0'

            else if code >= Char.toCode 'a' && code <= Char.toCode 'f' then
                total * 16 + code - Char.toCode 'a' + 10

            else
                total
        )
        0
        text


{-| The last line, when the connection has closed without a line break after it (an
error's JSON, say).
-}
finish : Stream -> Maybe String
finish stream =
    nonEmpty stream.line
