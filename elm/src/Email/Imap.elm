module Email.Imap exposing
    ( Body
    , BodyText(..)
    , Fetched
    , Piece(..)
    , Response(..)
    , Status(..)
    , bytesToString
    , decodeBody
    , displayAddress
    , displayDate
    , displayHeader
    , fetched
    , nextResponse
    , parseHeaders
    , quote
    )

{-| The parts of IMAP (RFC 3501) and of mail's formats (MIME, RFC 2047) the email app
reads, as plain functions on strings so they can be tested. The host only moves bytes
(Effect.TlsOpen); everything about what they mean is here.

Text from the server is kept as a "byte string" until it's decoded: one `Char` per byte
(Latin-1 style), so that the length of an IMAP literal, which counts bytes, is the
string's length however the text is encoded. `displayText` turns UTF-8 byte strings into
real text for the screen.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Char
import Email.Uid



-- READING A RESPONSE


{-| A response is lines, except that a line can end in `{n}` and then be followed by n
bytes of "literal" and the rest of the line. This is those, in order.
-}
type Piece
    = Text String
    | Literal String


type Status
    = StatusOk
    | StatusNo
    | StatusBad


type Response
    = Tagged String Status String
    | Untagged (List Piece)
    | Continuation
    | Unreadable


{-| The first complete response in what has come so far, and what's left after it.
Nothing while the end of it hasn't come.
-}
nextResponse : String -> Maybe ( Response, String )
nextResponse buffer =
    collect [] buffer
        |> Maybe.map (\( pieces, rest ) -> ( toResponse pieces, rest ))


collect : List Piece -> String -> Maybe ( List Piece, String )
collect before buffer =
    if String.isEmpty buffer then
        Nothing

    else
        case String.indexes "\u{000D}\n" buffer |> List.head of
            Nothing ->
                Nothing

            Just end ->
                let
                    line : String
                    line =
                        String.left end buffer

                    rest : String
                    rest =
                        String.dropLeft (max 2 (end + 2)) buffer
                in
                case literalSize line of
                    Just ( start, size ) ->
                        if String.length rest < size then
                            Nothing

                        else
                            collect
                                (Literal (String.left size rest) :: Text start :: before)
                                (String.dropLeft size rest)

                    Nothing ->
                        Just ( List.reverse (Text line :: before), rest )


{-| A line that ends in `{12}`: what comes before that, and the 12.
-}
literalSize : String -> Maybe ( String, Int )
literalSize line =
    if String.endsWith "}" line then
        case List.reverse (String.indexes "{" line) of
            start :: _ ->
                case String.toInt (String.slice (start + 1) (String.length line - 1) line) of
                    Just size ->
                        Just ( String.left start line, size )

                    Nothing ->
                        Nothing

            [] ->
                Nothing

    else
        Nothing


toResponse : List Piece -> Response
toResponse pieces =
    case pieces of
        (Text first) :: _ ->
            if String.startsWith "* " first then
                Untagged pieces

            else if String.startsWith "+" first then
                Continuation

            else
                case String.words first of
                    tag :: status :: _ ->
                        let
                            message : String
                            message =
                                String.dropLeft (String.length tag + String.length status + 2) first
                        in
                        case String.toUpper status of
                            "OK" ->
                                Tagged tag StatusOk message

                            "NO" ->
                                Tagged tag StatusNo message

                            "BAD" ->
                                Tagged tag StatusBad message

                            _ ->
                                Unreadable

                    _ ->
                        Unreadable

        _ ->
            Unreadable


{-| What a FETCH response (`* 3 FETCH (UID 7 FLAGS (\\Seen) BODY[HEADER.FIELDS (...)] {n}`
and so on) says.
-}
type alias Fetched =
    { uid : Email.Uid.Uid
    , seen : Bool
    , header : String
    , text : String
    }


fetched : List Piece -> Maybe Fetched
fetched pieces =
    case pieces of
        (Text first) :: _ ->
            case String.words first of
                "*" :: _ :: fetchWord :: _ ->
                    if String.toUpper fetchWord == "FETCH" then
                        case uidIn first of
                            Just uid ->
                                Just (fetchedHelp (Email.Uid.fromInt uid) pieces)

                            Nothing ->
                                Nothing

                    else
                        Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


fetchedHelp : Email.Uid.Uid -> List Piece -> Fetched
fetchedHelp uid pieces =
    let
        step : Piece -> ( Maybe String, Fetched ) -> ( Maybe String, Fetched )
        step piece ( label, acc ) =
            case piece of
                Text text ->
                    ( Just (String.toUpper text), { acc | seen = acc.seen || String.contains "\\Seen" text } )

                Literal literal ->
                    if String.contains "HEADER" (Maybe.withDefault "" label) then
                        ( Nothing, { acc | header = literal } )

                    else
                        ( Nothing, { acc | text = literal } )
    in
    List.foldl step ( Nothing, { uid = uid, seen = False, header = "", text = "" } ) pieces |> Tuple.second


uidIn : String -> Maybe Int
uidIn line =
    case String.indexes "UID " (String.toUpper line) |> List.head of
        Just at ->
            String.dropLeft (at + 4) line
                |> String.toList
                |> takeWhile Char.isDigit
                |> String.fromList
                |> String.toInt

        Nothing ->
            Nothing


takeWhile : (a -> Bool) -> List a -> List a
takeWhile isGood list =
    case list of
        first :: rest ->
            if isGood first then
                first :: takeWhile isGood rest

            else
                []

        [] ->
            []



-- WRITING A COMMAND


{-| A quoted string: the text in double quotes, with `\` and `"` escaped.
-}
quote : String -> String
quote text =
    "\"" ++ (String.replace "\\" "\\\\" text |> String.replace "\"" "\\\"") ++ "\""



-- BYTES


{-| One Char per byte.
-}
bytesToString : Bytes -> String
bytesToString bytes =
    let
        step : ( Int, List Char ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, List Char ) String)
        step ( left, chars ) =
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (String.fromList (List.reverse chars)))

            else
                Bytes.Decode.map
                    (\byte -> Bytes.Decode.Loop ( left - 1, Char.fromCode byte :: chars ))
                    Bytes.Decode.unsignedInt8
    in
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width bytes, [] ) step) bytes |> Maybe.withDefault ""


{-| A byte string as the text it holds, if that is valid UTF-8, or else as it is
(Latin-1 text, which is what most mail that isn't UTF-8 is).
-}
displayText : String -> String
displayText byteString =
    if String.all (\c -> Char.toCode c < 128) byteString then
        byteString

    else
        let
            bytes : Bytes
            bytes =
                String.toList byteString
                    |> List.map (\c -> Bytes.Encode.unsignedInt8 (Char.toCode c))
                    |> Bytes.Encode.sequence
                    |> Bytes.Encode.encode
        in
        Bytes.Decode.decode (Bytes.Decode.string (Bytes.width bytes)) bytes |> Maybe.withDefault byteString



-- HEADERS


{-| The header lines as (lower-case name, value), with folded lines joined. Encoded
words in the values (`=?UTF-8?B?...?=`) are not decoded yet.
-}
parseHeaders : String -> List ( String, String )
parseHeaders header =
    let
        unfolded : List String
        unfolded =
            String.lines (String.replace "\u{000D}\n" "\n" header)
                |> List.foldl
                    (\line acc ->
                        if (String.startsWith " " line || String.startsWith "\t" line) && not (List.isEmpty acc) then
                            case acc of
                                last :: before ->
                                    (last ++ " " ++ String.trim line) :: before

                                [] ->
                                    acc

                        else
                            line :: acc
                    )
                    []
                |> List.reverse
    in
    List.filterMap
        (\line ->
            case String.indexes ":" line |> List.head of
                Just at ->
                    Just ( String.toLower (String.left at line), String.trim (String.dropLeft (at + 1) line) )

                Nothing ->
                    Nothing
        )
        unfolded


headerValue : String -> List ( String, String ) -> String
headerValue name headers =
    List.filter (\( n, _ ) -> n == name) headers
        |> List.head
        |> Maybe.map Tuple.second
        |> Maybe.withDefault ""


{-| A header's value for the screen: encoded words decoded.
-}
decodeWords : String -> String
decodeWords value =
    decodeWordsHelp (String.split " " value) False []
        |> String.concat
        |> displayText


{-| Words that are encoded words next to each other are joined with nothing between
them (RFC 2047); all else keeps its space.
-}
decodeWordsHelp : List String -> Bool -> List String -> List String
decodeWordsHelp words afterEncoded acc =
    case words of
        [] ->
            List.reverse acc

        word :: rest ->
            case encodedWord word of
                Just decoded ->
                    decodeWordsHelp rest
                        True
                        (decoded
                            :: (if afterEncoded || List.isEmpty acc then
                                    acc

                                else
                                    " " :: acc
                               )
                        )

                Nothing ->
                    decodeWordsHelp rest
                        False
                        (word
                            :: (if List.isEmpty acc then
                                    acc

                                else
                                    " " :: acc
                               )
                        )


{-| `=?charset?B?base64?=` or `=?charset?Q?text?=`, as a byte string. Only UTF-8 and
Latin-1 are told apart: other charsets come out as bytes.
-}
encodedWord : String -> Maybe String
encodedWord word =
    if String.startsWith "=?" word && String.endsWith "?=" word then
        case String.split "?" (String.slice 2 (String.length word - 2) word) of
            [ _, encoding, payload ] ->
                case String.toUpper encoding of
                    "B" ->
                        Just (base64 payload)

                    "Q" ->
                        Just (quotedPrintable True payload)

                    _ ->
                        Nothing

            _ ->
                Nothing

    else
        Nothing


{-| A header's value for the screen: encoded words decoded.
-}
displayHeader : String -> String
displayHeader =
    decodeWords


{-| A "From" header as a name for the list: the person's name, or the address if there is
no name.
-}
displayAddress : String -> String
displayAddress from =
    let
        decoded : String
        decoded =
            decodeWords from
    in
    case String.indexes "<" decoded |> List.head of
        Just at ->
            let
                name : String
                name =
                    String.left at decoded |> String.trim |> unquote
            in
            if String.isEmpty name then
                String.dropLeft (at + 1) decoded |> String.replace ">" "" |> String.trim

            else
                name

        Nothing ->
            String.trim decoded


unquote : String -> String
unquote text =
    if String.length text >= 2 && String.startsWith "\"" text && String.endsWith "\"" text then
        String.slice 1 (String.length text - 1) text

    else
        text


{-| "Wed, 19 Nov 2026 10:03:00 +0000" as "19 Nov 2026".
-}
displayDate : String -> String
displayDate date =
    let
        withoutDay : String
        withoutDay =
            case String.indexes ", " date |> List.head of
                Just at ->
                    String.dropLeft (at + 2) date

                Nothing ->
                    date
    in
    case String.words withoutDay of
        day :: month :: year :: _ ->
            String.join " " [ day, month, year ]

        _ ->
            date



-- MESSAGE TEXT


{-| What there is to show of a message: its text, and the names of the files with it.
-}
type alias Body =
    { text : BodyText, attachments : List String }


type BodyText
    = PlainText String
    | Html String
    | NoText


{-| The text of a message: its headers (Content-Type and Content-Transfer-Encoding are
what matter) and its body, as byte strings. For a message in parts, the first plain
text part with anything in it, or else the first HTML part.
-}
decodeBody : List ( String, String ) -> String -> Body
decodeBody headers body =
    let
        parts : List Part
        parts =
            leaves maxDepth headers body

        first : (Part -> Maybe String) -> Maybe String
        first get =
            List.filterMap get parts
                |> List.map String.trim
                |> List.filter (\text -> not (String.isEmpty text))
                |> List.head
    in
    { text =
        case first plainPart of
            Just text ->
                PlainText text

            Nothing ->
                case first htmlPart of
                    Just html ->
                        Html html

                    Nothing ->
                        NoText
    , attachments =
        List.filterMap
            (\part ->
                case part of
                    Attachment name ->
                        Just name

                    PlainPart _ ->
                        Nothing

                    HtmlPart _ ->
                        Nothing
            )
            parts
    }


{-| A part of a message with no parts of its own.
-}
type Part
    = PlainPart String
    | HtmlPart String
    | Attachment String


plainPart : Part -> Maybe String
plainPart part =
    case part of
        PlainPart text ->
            Just text

        HtmlPart _ ->
            Nothing

        Attachment _ ->
            Nothing


htmlPart : Part -> Maybe String
htmlPart part =
    case part of
        HtmlPart html ->
            Just html

        PlainPart _ ->
            Nothing

        Attachment _ ->
            Nothing


{-| How many parts can be inside each other. Real emails have about three.
-}
maxDepth : Int
maxDepth =
    50


{-| The parts that have no parts of their own, in order: text, and files with a name.
-}
leaves : Int -> List ( String, String ) -> String -> List Part
leaves stepsLeft headers body =
    if stepsLeft <= 0 then
        []

    else
        let
            contentType : String
            contentType =
                case headerValue "content-type" headers of
                    "" ->
                        "text/plain"

                    value ->
                        value

            disposition : String
            disposition =
                headerValue "content-disposition" headers

            kind : String
            kind =
                String.split ";" contentType |> List.head |> Maybe.withDefault "" |> String.trim |> String.toLower
        in
        if String.startsWith "multipart/" kind then
            case parameter "boundary" contentType of
                Just boundary ->
                    List.concatMap
                        (\part ->
                            let
                                ( partHeader, partBody ) =
                                    splitHeaderAndBody part
                            in
                            leaves (stepsLeft - 1) (parseHeaders partHeader) partBody
                        )
                        (splitParts boundary body)

                Nothing ->
                    []

        else if String.startsWith "text/" kind && not (String.contains "attachment" (String.toLower disposition)) then
            let
                decoded : String
                decoded =
                    case String.toLower (headerValue "content-transfer-encoding" headers) of
                        "base64" ->
                            base64 body

                        "quoted-printable" ->
                            quotedPrintable False body

                        _ ->
                            body
            in
            [ displayText (String.replace "\u{000D}\n" "\n" decoded)
                |> (if kind == "text/html" then
                        HtmlPart

                    else
                        PlainPart
                   )
            ]

        else
            case ( parameter "filename" disposition, parameter "name" contentType ) of
                ( Just name, _ ) ->
                    [ Attachment (displayHeader name) ]

                ( Nothing, Just name ) ->
                    [ Attachment (displayHeader name) ]

                ( Nothing, Nothing ) ->
                    []


{-| The value of a `name=value` or `name="value"` parameter of a header.
-}
parameter : String -> String -> Maybe String
parameter name header =
    String.split ";" header
        |> List.drop 1
        |> List.filterMap
            (\part ->
                case String.indexes "=" part |> List.head of
                    Just at ->
                        if String.toLower (String.trim (String.left at part)) == name then
                            Just (String.dropLeft (at + 1) part |> String.trim |> unquote)

                        else
                            Nothing

                    Nothing ->
                        Nothing
            )
        |> List.head


splitHeaderAndBody : String -> ( String, String )
splitHeaderAndBody part =
    let
        normal : String
        normal =
            String.replace "\u{000D}\n" "\n" part
    in
    if String.startsWith "\n" normal then
        ( "", String.dropLeft 1 normal )

    else
        case String.indexes "\n\n" normal |> List.head of
            Just at ->
                ( String.left at normal, String.dropLeft (at + 2) normal )

            Nothing ->
                ( normal, "" )


{-| What is between the lines `--boundary`, not counting what is before the first or
after `--boundary--`.
-}
splitParts : String -> String -> List String
splitParts boundary body =
    String.replace "\u{000D}\n" "\n" body
        |> String.split ("--" ++ boundary)
        |> List.drop 1
        |> List.filter (\part -> not (String.startsWith "--" part))
        |> List.map dropLineEnd


{-| A part starts after the boundary's line end.
-}
dropLineEnd : String -> String
dropLineEnd part =
    case String.indexes "\n" part |> List.head of
        Just at ->
            String.dropLeft (at + 1) part

        Nothing ->
            part



-- TRANSFER ENCODINGS


{-| Base64 as a byte string. Whitespace is ignored and an unfinished end (a message
that was cut short) is read as far as it goes.
-}
base64 : String -> String
base64 text =
    let
        values : List Int
        values =
            String.toList text |> List.filterMap base64Value

        go : List Int -> List Char -> List Char
        go list acc =
            case list of
                a :: b :: c :: d :: rest ->
                    go rest
                        (Char.fromCode (modBy 4 c * 64 + d)
                            :: Char.fromCode (modBy 16 b * 16 + c // 4)
                            :: Char.fromCode (a * 4 + b // 16)
                            :: acc
                        )

                a :: b :: c :: [] ->
                    Char.fromCode (modBy 16 b * 16 + c // 4) :: Char.fromCode (a * 4 + b // 16) :: acc

                a :: b :: [] ->
                    Char.fromCode (a * 4 + b // 16) :: acc

                _ ->
                    acc
    in
    go values [] |> List.reverse |> String.fromList


base64Value : Char -> Maybe Int
base64Value c =
    let
        code : Int
        code =
            Char.toCode c
    in
    if c >= 'A' && c <= 'Z' then
        Just (code - 65)

    else if c >= 'a' && c <= 'z' then
        Just (code - 97 + 26)

    else if c >= '0' && c <= '9' then
        Just (code - 48 + 52)

    else if c == '+' then
        Just 62

    else if c == '/' then
        Just 63

    else
        Nothing


{-| Quoted-printable as a byte string: `=41` is the byte 0x41, an `=` at the end of a
line joins it to the next, and in a header (`isHeader`) `_` is a space.
-}
quotedPrintable : Bool -> String -> String
quotedPrintable isHeader text =
    let
        go : List Char -> List Char -> List Char
        go chars acc =
            case chars of
                '=' :: '\u{000D}' :: '\n' :: rest ->
                    go rest acc

                '=' :: '\n' :: rest ->
                    go rest acc

                '=' :: a :: b :: rest ->
                    case hexValue a of
                        Just high ->
                            case hexValue b of
                                Just low ->
                                    go rest (Char.fromCode (high * 16 + low) :: acc)

                                Nothing ->
                                    go (a :: b :: rest) ('=' :: acc)

                        Nothing ->
                            go (a :: b :: rest) ('=' :: acc)

                '_' :: rest ->
                    go rest
                        ((if isHeader then
                            ' '

                          else
                            '_'
                         )
                            :: acc
                        )

                c :: rest ->
                    go rest (c :: acc)

                [] ->
                    List.reverse acc
    in
    go (String.toList text) [] |> String.fromList


hexValue : Char -> Maybe Int
hexValue c =
    let
        code : Int
        code =
            Char.toCode c
    in
    if c >= '0' && c <= '9' then
        Just (code - 48)

    else if c >= 'A' && c <= 'F' then
        Just (code - 55)

    else if c >= 'a' && c <= 'f' then
        Just (code - 87)

    else
        Nothing
