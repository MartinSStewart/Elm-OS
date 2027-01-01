module WebViewer.Page exposing (Contents, linkedSpans, read, readWithout, resolveUrl, text)

{-| What the website viewer shows of an HTML page: its text, with headings, links, bold,
italics and code told apart, and where its pictures go. There are no scripts or
stylesheets: a page is laid out by its tags alone.
-}

import HtmlParser
import Links
import WebViewer.Types


{-| A page's blocks, and its pictures' addresses and alternative texts, in order.
`article` says which blocks are the page's own content, from the `first` and `count` of
them, if it tells that from the menus and such around it.
-}
type alias Contents =
    { blocks : List WebViewer.Types.Block
    , images : List ( String, String )
    , article : Maybe { first : Int, count : Int }
    }


{-| How many pictures of a page are shown at most.
-}
maxImages : Int
maxImages =
    40


{-| A page read from left to right: its text, in runs of one style, and where lines end.
-}
type Token
    = Text WebViewer.Types.Kind WebViewer.Types.Span
      -- Where a block starts or ends: a new line, or a blank line. Several in a row make
      -- just one of the larger.
    | LineBreak
    | BlankLine
      -- A <br>.
    | HardBreak
      -- What a list item starts with. Its text goes on the same line, whatever tags that
      -- is in.
    | ItemMarker String
    | Picture String String
      -- Around the page's own content.
    | ArticleStart
    | ArticleEnd


{-| What is the same all through a page.
-}
type alias PageInfo =
    { pageUrl : String, articleTag : Maybe String, skip : String -> HtmlParser.Attributes -> Bool }


{-| What the tags around a text say about it.
-}
type alias Context =
    { kind : WebViewer.Types.Kind
    , bold : Bool
    , italic : Bool
    , code : Bool
    , link : Maybe String
    }


{-| The text of a page, as `read` has it.
-}
text : String -> String
text html =
    (read "https://example.com" html).blocks
        |> List.filterMap
            (\block ->
                case block of
                    WebViewer.Types.TextBlock { spaceBefore, spans } ->
                        Just
                            ((if spaceBefore then
                                "\n\n"

                              else
                                "\n"
                             )
                                ++ String.concat (List.map .text spans)
                            )

                    WebViewer.Types.ImageBlock _ ->
                        Nothing
            )
        |> String.concat
        |> String.trim


{-| What is in the page at this address. A body that isn't HTML (a text file, say) is one
`Preformatted` block.
-}
read : String -> String -> Contents
read =
    readWithout (\_ _ -> False)


{-| `read`, leaving out the elements (by their tag and attributes) that `skip` says to, and
everything in them.
-}
readWithout : (String -> HtmlParser.Attributes -> Bool) -> String -> String -> Contents
readWithout skip pageUrl html =
    if String.contains "</" html || String.contains "<!" html then
        let
            nodes : List HtmlParser.Node
            nodes =
                HtmlParser.parse html
        in
        tokensIn
            { pageUrl = pageUrl, articleTag = articleTag nodes, skip = skip }
            { kind = WebViewer.Types.Paragraph, bold = False, italic = False, code = False, link = Nothing }
            []
            nodes
            |> toContents

    else
        { blocks =
            [ WebViewer.Types.TextBlock
                { kind = WebViewer.Types.Preformatted
                , spaceBefore = False
                , spans = linkedSpans html
                }
            ]
        , images = []
        , article = Nothing
        }


{-| Plain text, with the web addresses in it as links.
-}
linkedSpans : String -> List WebViewer.Types.Span
linkedSpans string =
    Links.inText string
        |> List.map (\piece -> { text = piece.text, style = WebViewer.Types.Plain, link = piece.link })


{-| The tag the page's own content is in: its one `<main>`, or its one `<article>` (a page
with several is a list of them).
-}
articleTag : List HtmlParser.Node -> Maybe String
articleTag nodes =
    let
        count : String -> Int
        count name =
            HtmlParser.findAll
                (\node ->
                    case node of
                        HtmlParser.Element tag _ _ ->
                            tag == name

                        HtmlParser.Text _ ->
                            False

                        HtmlParser.Comment _ ->
                            False
                )
                nodes
                |> List.length
    in
    if count "main" == 1 then
        Just "main"

    else if count "article" == 1 then
        Just "article"

    else
        Nothing



-- HTML TO TOKENS


{-| The tokens of these nodes, in front of `after`.
-}
tokensIn : PageInfo -> Context -> List Token -> List HtmlParser.Node -> List Token
tokensIn page context after nodes =
    List.foldr (tokensOf page context) after nodes


tokensOf : PageInfo -> Context -> HtmlParser.Node -> List Token -> List Token
tokensOf page context node after =
    case node of
        HtmlParser.Text string ->
            Text context.kind { text = string, style = styleOf context, link = context.link } :: after

        HtmlParser.Comment _ ->
            after

        HtmlParser.Element name attributes children ->
            let
                inside : Context -> List Token -> List Token
                inside context2 after2 =
                    tokensIn page context2 after2 children

                heading : WebViewer.Types.Kind -> List Token
                heading kind =
                    BlankLine :: inside { context | kind = kind } (BlankLine :: after)
            in
            if List.member name hiddenTags || isHidden attributes || page.skip name attributes then
                after

            else
                case name of
                    "br" ->
                        HardBreak :: after

                    "img" ->
                        picture page.pageUrl attributes after

                    "a" ->
                        inside
                            { context
                                | link =
                                    HtmlParser.getAttribute "href" attributes |> Maybe.andThen (linkTo page.pageUrl)
                            }
                            after

                    "b" ->
                        inside { context | bold = True } after

                    "strong" ->
                        inside { context | bold = True } after

                    "th" ->
                        inside { context | bold = True } (space context :: after)

                    "td" ->
                        inside context (space context :: after)

                    "i" ->
                        inside { context | italic = True } after

                    "em" ->
                        inside { context | italic = True } after

                    "code" ->
                        inside { context | code = True } after

                    "tt" ->
                        inside { context | code = True } after

                    "kbd" ->
                        inside { context | code = True } after

                    "samp" ->
                        inside { context | code = True } after

                    "title" ->
                        heading WebViewer.Types.Heading

                    "h1" ->
                        heading WebViewer.Types.BigHeading

                    "h2" ->
                        heading WebViewer.Types.Heading

                    "h3" ->
                        heading WebViewer.Types.Heading

                    "h4" ->
                        heading WebViewer.Types.Heading

                    "h5" ->
                        heading WebViewer.Types.Heading

                    "h6" ->
                        heading WebViewer.Types.Heading

                    "pre" ->
                        heading WebViewer.Types.Preformatted

                    "ol" ->
                        BlankLine :: numbered page context 1 children (BlankLine :: after)

                    "li" ->
                        listItem "• " (inside context) after

                    _ ->
                        if Just name == page.articleTag then
                            ArticleStart :: inside context (ArticleEnd :: after)

                        else if List.member name paragraphTags then
                            BlankLine :: inside context (BlankLine :: after)

                        else if List.member name lineTags then
                            LineBreak :: inside context (LineBreak :: after)

                        else
                            inside context after


{-| The items of an `<ol>`, numbered.
-}
numbered : PageInfo -> Context -> Int -> List HtmlParser.Node -> List Token -> List Token
numbered page context number nodes after =
    case nodes of
        [] ->
            after

        ((HtmlParser.Element "li" _ children) as node) :: rest ->
            let
                others : List Token
                others =
                    numbered page context (number + 1) rest after
            in
            if isHiddenNode node then
                others

            else
                listItem
                    (String.fromInt number ++ ". ")
                    (\after2 -> tokensIn page context after2 children)
                    others

        node :: rest ->
            tokensOf page context node (numbered page context number rest after)


listItem : String -> (List Token -> List Token) -> List Token -> List Token
listItem marker children after =
    LineBreak
        :: ItemMarker marker
        :: children (LineBreak :: after)


space : Context -> Token
space context =
    Text context.kind { text = " ", style = WebViewer.Types.Plain, link = Nothing }


styleOf : Context -> WebViewer.Types.Style
styleOf context =
    if context.code then
        WebViewer.Types.Code

    else if context.bold && context.italic then
        WebViewer.Types.BoldItalic

    else if context.bold then
        WebViewer.Types.Bold

    else if context.italic then
        WebViewer.Types.Italic

    else
        WebViewer.Types.Plain


picture : String -> HtmlParser.Attributes -> List Token -> List Token
picture pageUrl attributes after =
    case HtmlParser.getAttribute "src" attributes |> Maybe.map String.trim of
        Just src ->
            if String.isEmpty src || String.startsWith "data:" src then
                after

            else
                Picture
                    (resolveUrl pageUrl src)
                    (HtmlParser.getAttribute "alt" attributes
                        |> Maybe.withDefault ""
                        |> String.words
                        |> String.join " "
                    )
                    :: after

        Nothing ->
            after


{-| Where a link goes, if it is to another page.
-}
linkTo : String -> String -> Maybe String
linkTo pageUrl href0 =
    let
        href : String
        href =
            String.trim href0

        url : String
        url =
            resolveUrl pageUrl href
    in
    if String.isEmpty href || String.startsWith "#" href then
        Nothing

    else if String.startsWith "https://" url || String.startsWith "http://" url then
        Just url

    else
        Nothing


isHiddenNode : HtmlParser.Node -> Bool
isHiddenNode node =
    case node of
        HtmlParser.Element _ attributes _ ->
            isHidden attributes

        HtmlParser.Text _ ->
            False

        HtmlParser.Comment _ ->
            False


isHidden : HtmlParser.Attributes -> Bool
isHidden attributes =
    (HtmlParser.getAttribute "hidden" attributes /= Nothing)
        || (case HtmlParser.getAttribute "style" attributes of
                Just style ->
                    String.contains "display:none" (String.replace " " "" style)

                Nothing ->
                    False
           )


{-| Tags whose contents aren't text on the page, or are for using it.
-}
hiddenTags : List String
hiddenTags =
    [ "script"
    , "style"
    , "noscript"
    , "template"
    , "svg"
    , "iframe"
    , "object"
    , "canvas"
    , "meta"
    , "link"
    , "button"
    , "select"
    , "textarea"
    ]


{-| Tags with a blank line before and after.
-}
paragraphTags : List String
paragraphTags =
    [ "p", "blockquote", "table", "ul", "dl", "hr", "figure" ]


{-| Tags with a line break before and after.
-}
lineTags : List String
lineTags =
    [ "div"
    , "section"
    , "article"
    , "header"
    , "footer"
    , "nav"
    , "main"
    , "aside"
    , "form"
    , "fieldset"
    , "tr"
    , "dt"
    , "dd"
    , "details"
    , "summary"
    , "address"
    , "figcaption"
    , "caption"
    , "center"
    ]



-- TOKENS TO BLOCKS


type alias Reading =
    { done : List WebViewer.Types.Block
    , images : List ( String, String )
    , imageCount : Int
    , blockCount : Int
    , articleFirst : Maybe Int
    , article : Maybe { first : Int, count : Int }

    -- The block being read, its spans last first, and how many characters it has.
    , kind : WebViewer.Types.Kind
    , spaceBefore : Bool
    , spans : List WebViewer.Types.Span
    , length : Int

    -- Whether nothing came after an `ItemMarker` yet.
    , afterMarker : Bool

    -- The line breaks (two for a blank line) to put before the next text.
    , pending : Int
    }


{-| A block this long (characters) ends at the next line break: the view draws a page a
block at a time, and only the ones that changed are laid out again.
-}
longBlock : Int
longBlock =
    1000


toContents : List Token -> Contents
toContents tokens =
    let
        end : Reading
        end =
            List.foldl
                step
                { done = []
                , images = []
                , imageCount = 0
                , blockCount = 0
                , articleFirst = Nothing
                , article = Nothing
                , kind = WebViewer.Types.Paragraph
                , spaceBefore = False
                , spans = []
                , length = 0
                , afterMarker = False
                , pending = 0
                }
                tokens
                |> endBlock False
    in
    { blocks = List.reverse end.done, images = List.reverse end.images, article = end.article }


step : Token -> Reading -> Reading
step token reading =
    case token of
        LineBreak ->
            if reading.afterMarker then
                reading

            else
                { reading | pending = max 1 reading.pending }

        BlankLine ->
            if reading.afterMarker then
                reading

            else
                { reading | pending = 2 }

        ItemMarker marker ->
            let
                marked : Reading
                marked =
                    breakLine WebViewer.Types.Paragraph reading
                        |> addSpan { text = marker, style = WebViewer.Types.Plain, link = Nothing }
            in
            { marked | afterMarker = True }

        HardBreak ->
            if reading.pending > 0 || List.isEmpty reading.spans then
                reading

            else
                addSpan { text = "\n", style = WebViewer.Types.Plain, link = Nothing } (trimEnd reading)

        Picture url alt ->
            if reading.imageCount >= maxImages then
                reading

            else
                let
                    ended : Reading
                    ended =
                        endBlock True
                            (if reading.afterMarker && List.length reading.spans == 1 then
                                { reading | spans = [] }

                             else
                                reading
                            )
                in
                { ended
                    | done = WebViewer.Types.ImageBlock ended.imageCount :: ended.done
                    , images = ( url, alt ) :: ended.images
                    , imageCount = ended.imageCount + 1
                    , blockCount = ended.blockCount + 1
                    , pending = 2
                }

        ArticleStart ->
            let
                ended : Reading
                ended =
                    endBlock True reading
            in
            { ended | articleFirst = Just ended.blockCount }

        ArticleEnd ->
            let
                ended : Reading
                ended =
                    endBlock True reading
            in
            { ended
                | article =
                    Maybe.andThen
                        (\first ->
                            if ended.blockCount > first then
                                Just { first = first, count = ended.blockCount - first }

                            else
                                Nothing
                        )
                        ended.articleFirst
            }

        Text kind span ->
            if kind == WebViewer.Types.Preformatted then
                if String.isEmpty span.text then
                    reading

                else
                    breakLine kind reading |> addSpan span

            else
                addText kind span reading


{-| Text that isn't preformatted: any run of spaces and line breaks in it is one space, and
there is none at the start of a line.
-}
addText : WebViewer.Types.Kind -> WebViewer.Types.Span -> Reading -> Reading
addText kind span reading =
    let
        words : String
        words =
            String.words span.text |> String.join " "

        startsLine : Bool
        startsLine =
            reading.pending > 0 || atLineStart reading
    in
    if String.isEmpty words then
        if String.isEmpty span.text || startsLine || endsInSpace reading then
            reading

        else
            addSpan { text = " ", style = span.style, link = span.link } reading

    else
        let
            before : String
            before =
                if startsWithSpace span.text && not startsLine && not (endsInSpace reading) then
                    " "

                else
                    ""

            after : String
            after =
                if startsWithSpace (String.right 1 span.text) then
                    " "

                else
                    ""
        in
        breakLine kind reading
            |> addSpan { text = before ++ words ++ after, style = span.style, link = span.link }


{-| Makes the line breaks that are due before a text of this kind: a blank line, and any
break between two kinds, starts a new block.
-}
breakLine : WebViewer.Types.Kind -> Reading -> Reading
breakLine kind reading =
    if reading.pending == 0 && (kind == reading.kind || List.isEmpty reading.spans) then
        { reading | kind = kind }

    else if
        reading.pending
            == 1
            && kind
            == reading.kind
            && reading.length
            < longBlock
            && not (List.isEmpty reading.spans)
    then
        let
            broken : Reading
            broken =
                addSpan { text = "\n", style = WebViewer.Types.Plain, link = Nothing } (trimEnd reading)
        in
        { broken | pending = 0 }

    else
        let
            ended : Reading
            ended =
                endBlock (reading.pending /= 1) reading
        in
        { ended | kind = kind }


{-| Puts the block being read with the ones done, if there is anything in it.
-}
endBlock : Bool -> Reading -> Reading
endBlock spaceAfter reading =
    let
        trimmed : Reading
        trimmed =
            trimEnd reading
    in
    if List.isEmpty trimmed.spans then
        { reading
            | spans = []
            , length = 0
            , afterMarker = False
            , pending = 0
            , spaceBefore = reading.spaceBefore || spaceAfter
        }

    else
        { reading
            | done =
                WebViewer.Types.TextBlock
                    { kind = reading.kind
                    , spaceBefore = reading.spaceBefore && not (List.isEmpty reading.done)
                    , spans = List.reverse trimmed.spans
                    }
                    :: reading.done
            , blockCount = reading.blockCount + 1
            , spans = []
            , length = 0
            , afterMarker = False
            , pending = 0
            , spaceBefore = spaceAfter
        }


{-| Adds a span, joined with the last one if they look the same.
-}
addSpan : WebViewer.Types.Span -> Reading -> Reading
addSpan span reading =
    { reading
        | spans =
            case reading.spans of
                last :: rest ->
                    if last.style == span.style && last.link == span.link then
                        { text = last.text ++ span.text, style = span.style, link = span.link } :: rest

                    else
                        span :: reading.spans

                [] ->
                    [ span ]
        , length = reading.length + String.length span.text
        , afterMarker = False
    }


{-| Drops the spaces at the end of what was read so far.
-}
trimEnd : Reading -> Reading
trimEnd reading =
    case reading.spans of
        last :: rest ->
            let
                trimmed : String
                trimmed =
                    String.trimRight last.text
            in
            if String.isEmpty trimmed then
                trimEnd { reading | spans = rest }

            else if trimmed == last.text then
                reading

            else
                { reading | spans = { text = trimmed, style = last.style, link = last.link } :: rest }

        [] ->
            reading


atLineStart : Reading -> Bool
atLineStart reading =
    case reading.spans of
        last :: _ ->
            String.endsWith "\n" last.text

        [] ->
            True


endsInSpace : Reading -> Bool
endsInSpace reading =
    case reading.spans of
        last :: _ ->
            String.endsWith " " last.text

        [] ->
            False


startsWithSpace : String -> Bool
startsWithSpace string =
    case String.uncons string of
        Just ( first, _ ) ->
            first == ' ' || first == '\n' || first == '\t' || first == '\u{000D}'

        Nothing ->
            False



-- ADDRESSES


{-| An address written on the page at `pageUrl`, as a whole URL without its `#fragment`.
-}
resolveUrl : String -> String -> String
resolveUrl pageUrl src0 =
    let
        src : String
        src =
            String.trim src0
                |> String.replace "&amp;" "&"
                |> String.replace " " "%20"
                |> beforeFirst "#"

        scheme : String
        scheme =
            beforeFirst "://" pageUrl

        withoutQuery : String
        withoutQuery =
            beforeFirst "#" pageUrl |> beforeFirst "?" |> String.dropLeft (String.length scheme + 3)

        origin : String
        origin =
            scheme ++ "://" ++ beforeFirst "/" withoutQuery

        folders : List String
        folders =
            String.split "/" withoutQuery |> List.drop 1 |> List.reverse |> List.drop 1 |> List.reverse
    in
    if hasScheme src then
        src

    else if String.startsWith "//" src then
        scheme ++ ":" ++ src

    else if String.isEmpty src then
        beforeFirst "#" pageUrl

    else if String.startsWith "?" src then
        scheme ++ "://" ++ withoutQuery ++ src

    else if String.startsWith "/" src then
        origin ++ removeDots src

    else
        origin ++ removeDots (String.concat (List.map (\folder -> "/" ++ folder) folders) ++ "/" ++ src)


{-| A path from the root without its `.` and `..` parts. What follows a `?` stays.
-}
removeDots : String -> String
removeDots path =
    let
        folders : String
        folders =
            beforeFirst "?" path

        query : String
        query =
            String.dropLeft (String.length folders) path

        parts : List String
        parts =
            String.split "/" folders |> List.drop 1

        kept : List String
        kept =
            List.foldl
                (\part acc ->
                    case part of
                        "." ->
                            acc

                        ".." ->
                            List.drop 1 acc

                        _ ->
                            part :: acc
                )
                []
                parts
                |> List.reverse

        -- `a/..` is the folder itself, so it ends in a slash.
        ending : String
        ending =
            case List.reverse parts of
                last :: _ ->
                    if (last == "." || last == "..") && not (List.isEmpty kept) then
                        "/"

                    else
                        ""

                [] ->
                    ""
    in
    "/" ++ String.join "/" kept ++ ending ++ query


{-| Whether an address starts with a scheme, like `https:` or `mailto:`.
-}
hasScheme : String -> Bool
hasScheme url =
    case String.split ":" url of
        first :: _ :: _ ->
            not (String.isEmpty first)
                && String.all (\char -> Char.isAlphaNum char || char == '+' || char == '-' || char == '.') first

        _ ->
            False


{-| The text before the first `separator`, or all of it.
-}
beforeFirst : String -> String -> String
beforeFirst separator string =
    String.split separator string |> List.head |> Maybe.withDefault string
