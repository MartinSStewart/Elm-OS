module Wikipedia.Api exposing
    ( SearchResult
    , articleContents
    , articlePath
    , articleUrl
    , decodeArticle
    , decodeRandom
    , decodeResults
    , encode
    , linkedArticle
    , randomUrl
    , searchUrl
    )

{-| Wikipedia's MediaWiki API: the addresses asked for, reading the answers, and leaving
out of an article what is only of use to someone editing it or on the website.

An article is named here by its `path`: the last part of its address, percent-encoded, as
in "Elm\_(programming\_language)".

-}

import Bitwise
import HtmlParser
import Json.Decode
import WebViewer.Page
import WebViewer.Types


type alias SearchResult =
    { title : String, description : String }


apiUrl : String
apiUrl =
    "https://en.wikipedia.org/w/api.php?format=json&formatversion=2"


articlePrefix : String
articlePrefix =
    "https://en.wikipedia.org/wiki/"


pageUrl : String -> String
pageUrl path =
    articlePrefix ++ path


searchUrl : String -> String
searchUrl query =
    apiUrl ++ "&action=query&generator=search&gsrlimit=20&prop=description&gsrsearch=" ++ encode query


randomUrl : String
randomUrl =
    apiUrl ++ "&action=query&list=random&rnnamespace=0&rnlimit=1"


articleUrl : String -> String
articleUrl path =
    apiUrl ++ "&action=parse&prop=text&redirects=1&disableeditsection=1&disabletoc=1&page=" ++ path


{-| An article's path, from its title.
-}
articlePath : String -> String
articlePath title =
    encode (String.replace " " "_" title)


{-| The article a link goes to, if it goes to one. Files and special pages aren't
articles.
-}
linkedArticle : String -> Maybe String
linkedArticle url =
    if String.startsWith articlePrefix url then
        let
            path : String
            path =
                String.dropLeft (String.length articlePrefix) url
        in
        if String.isEmpty path || String.startsWith "File:" path || String.startsWith "Special:" path then
            Nothing

        else
            -- These two would change the request's query.
            Just (path |> String.replace "&" "%26" |> String.replace "+" "%2B")

    else
        Nothing


{-| Percent-encodes everything but letters, digits and `-_.~`, as UTF-8.
-}
encode : String -> String
encode string =
    String.foldr (\char rest -> encodeChar char ++ rest) "" string


encodeChar : Char -> String
encodeChar char =
    let
        code : Int
        code =
            Char.toCode char
    in
    if (code < 128 && Char.isAlphaNum char) || char == '-' || char == '_' || char == '.' || char == '~' then
        String.fromChar char

    else if code < 0x80 then
        percent code

    else if code < 0x0800 then
        percent (0xC0 + Bitwise.shiftRightBy 6 code) ++ continuation 0 code

    else if code < 0x00010000 then
        percent (0xE0 + Bitwise.shiftRightBy 12 code) ++ continuation 6 code ++ continuation 0 code

    else
        percent (0xF0 + Bitwise.shiftRightBy 18 code)
            ++ continuation 12 code
            ++ continuation 6 code
            ++ continuation 0 code


continuation : Int -> Int -> String
continuation shift code =
    percent (0x80 + Bitwise.and 0x3F (Bitwise.shiftRightBy shift code))


percent : Int -> String
percent byte =
    "%" ++ hexDigit (byte // 16) ++ hexDigit (modBy 16 byte)


hexDigit : Int -> String
hexDigit value =
    String.slice value (value + 1) "0123456789ABCDEF"



-- ANSWERS


{-| The title and HTML of an article, or why there is none ("The page you specified doesn't
exist.").
-}
decodeArticle : Json.Decode.Decoder (Result String { title : String, html : String })
decodeArticle =
    Json.Decode.oneOf
        [ Json.Decode.map2 (\title html -> Ok { title = title, html = html })
            (Json.Decode.at [ "parse", "title" ] Json.Decode.string)
            (Json.Decode.at [ "parse", "text" ] Json.Decode.string)
        , Json.Decode.map Err (Json.Decode.at [ "error", "info" ] Json.Decode.string)
        ]


{-| What a search found, best first. When it finds nothing the answer has no "query".
-}
decodeResults : Json.Decode.Decoder (List SearchResult)
decodeResults =
    Json.Decode.maybe (Json.Decode.field "query" Json.Decode.value)
        |> Json.Decode.andThen
            (\query ->
                case query of
                    Nothing ->
                        Json.Decode.map (\_ -> []) (Json.Decode.field "batchcomplete" Json.Decode.value)

                    Just _ ->
                        Json.Decode.at [ "query", "pages" ]
                            (Json.Decode.list
                                (Json.Decode.map3
                                    (\index title description ->
                                        ( index, { title = title, description = description } )
                                    )
                                    (Json.Decode.field "index" Json.Decode.int)
                                    (Json.Decode.field "title" Json.Decode.string)
                                    (Json.Decode.maybe (Json.Decode.field "description" Json.Decode.string)
                                        |> Json.Decode.map (Maybe.withDefault "")
                                    )
                                )
                            )
                            |> Json.Decode.map (\pages -> List.sortBy Tuple.first pages |> List.map Tuple.second)
            )


{-| A random article's title.
-}
decodeRandom : Json.Decode.Decoder String
decodeRandom =
    Json.Decode.at [ "query", "random" ] (Json.Decode.index 0 (Json.Decode.field "title" Json.Decode.string))



-- ARTICLES


{-| An article's blocks and pictures. Its first paragraph is at the top, and it ends before
its notes and references.
-}
articleContents : String -> String -> WebViewer.Page.Contents
articleContents path html =
    let
        contents : WebViewer.Page.Contents
        contents =
            WebViewer.Page.readWithout isLeftOut (pageUrl path) html
    in
    { contents | blocks = leadFirst (beforeReferences contents.blocks) }


{-| The first paragraph moved above what comes before it, which is mostly the infobox: a long
table and pictures, to scroll past to find out what the article is about.
-}
leadFirst : List WebViewer.Types.Block -> List WebViewer.Types.Block
leadFirst blocks =
    moveLead [] blocks


moveLead : List WebViewer.Types.Block -> List WebViewer.Types.Block -> List WebViewer.Types.Block
moveLead before blocks =
    case blocks of
        [] ->
            List.reverse before

        block :: rest ->
            case block of
                WebViewer.Types.TextBlock textBlock ->
                    if isParagraph textBlock then
                        WebViewer.Types.TextBlock { textBlock | spaceBefore = True } :: List.reverse before ++ rest

                    else
                        moveLead (block :: before) rest

                WebViewer.Types.ImageBlock _ ->
                    moveLead (block :: before) rest


{-| A paragraph of prose: long, and on one line, which a table's rows aren't.
-}
isParagraph : { kind : WebViewer.Types.Kind, spaceBefore : Bool, spans : List WebViewer.Types.Span } -> Bool
isParagraph textBlock =
    case textBlock.kind of
        WebViewer.Types.Paragraph ->
            let
                string : String
                string =
                    String.concat (List.map .text textBlock.spans)
            in
            String.length string >= 150 && not (String.contains "\n" string)

        WebViewer.Types.BigHeading ->
            False

        WebViewer.Types.Heading ->
            False

        WebViewer.Types.Preformatted ->
            False


beforeReferences : List WebViewer.Types.Block -> List WebViewer.Types.Block
beforeReferences blocks =
    case blocks of
        [] ->
            []

        block :: rest ->
            if isReferencesHeading block then
                []

            else
                block :: beforeReferences rest


isReferencesHeading : WebViewer.Types.Block -> Bool
isReferencesHeading block =
    case block of
        WebViewer.Types.TextBlock { kind, spans } ->
            case kind of
                WebViewer.Types.Heading ->
                    List.member (String.trim (String.concat (List.map .text spans)))
                        [ "Notes", "References", "Footnotes", "Citations", "External links", "Further reading" ]

                WebViewer.Types.BigHeading ->
                    False

                WebViewer.Types.Paragraph ->
                    False

                WebViewer.Types.Preformatted ->
                    False

        WebViewer.Types.ImageBlock _ ->
            False


{-| Reference numbers, edit links, the boxes of links at the bottom, notices to editors,
and icons (pictures are each on a line of their own here, so small ones break up the text).
-}
isLeftOut : String -> HtmlParser.Attributes -> Bool
isLeftOut name attributes =
    if name == "img" then
        case HtmlParser.getAttribute "width" attributes |> Maybe.andThen String.toInt of
            Just width ->
                width < 60

            Nothing ->
                False

    else
        case HtmlParser.getAttribute "class" attributes of
            Just classes ->
                List.any (\class -> List.member class leftOutClasses) (String.words classes)

            Nothing ->
                False


leftOutClasses : List String
leftOutClasses =
    [ "reference"
    , "mw-editsection"
    , "navbox"
    , "ambox"
    , "metadata"
    , "sistersitebox"
    , "side-box"
    , "reflist"
    , "mw-references-wrap"
    , "noprint"
    , "navigation-not-searchable"
    , "shortdescription"
    , "toc"
    ]
