module Links exposing (inText)

{-| Finds the web addresses written in plain text, like an email's.
-}


{-| The text in pieces, each a web address (`link`) or what is between them. An address
goes from `http://` or `https://` to the next space, quote or angle bracket, without the
punctuation that ends the sentence it is in.
-}
inText : String -> List { text : String, link : Maybe String }
inText text =
    let
        starts : List Int
        starts =
            (String.indexes "http://" text ++ String.indexes "https://" text) |> List.sort
    in
    pieces 0 starts text |> List.filter (\piece -> not (String.isEmpty piece.text))


pieces : Int -> List Int -> String -> List { text : String, link : Maybe String }
pieces from starts text =
    case starts of
        [] ->
            [ { text = String.dropLeft from text, link = Nothing } ]

        start :: rest ->
            if start < from then
                -- An address inside another.
                pieces from rest text

            else
                let
                    url : String
                    url =
                        addressAt start text
                in
                if String.endsWith "://" url then
                    pieces from rest text

                else
                    { text = String.slice from start text, link = Nothing }
                        :: { text = url, link = Just url }
                        :: pieces (start + String.length url) rest text


{-| No address is longer than this many characters.
-}
maxLength : Int
maxLength =
    4000


addressAt : Int -> String -> String
addressAt start text =
    String.slice start (start + maxLength) text
        |> String.foldl
            (\char acc ->
                if acc.ended || isEnd char then
                    { acc | ended = True }

                else
                    { ended = False, length = acc.length + String.length (String.fromChar char) }
            )
            { ended = False, length = 0 }
        |> (\{ length } -> String.slice start (start + length) text)
        |> dropPunctuation


isEnd : Char -> Bool
isEnd char =
    Char.toCode char <= 32 || char == '<' || char == '>' || char == '"' || char == '\u{00A0}'


{-| Drops a full stop, comma and the like from the end, and a closing bracket that the
address has no opening one for.
-}
dropPunctuation : String -> String
dropPunctuation url =
    let
        last : String
        last =
            String.right 1 url

        count : String -> Int
        count string =
            String.indexes string url |> List.length
    in
    if String.isEmpty url then
        url

    else if
        List.member last [ ".", ",", ";", ":", "!", "?", "'", "*" ]
            || (last == ")" && count ")" > count "(")
            || (last == "]" && count "]" > count "[")
    then
        dropPunctuation (String.dropRight 1 url)

    else
        url
