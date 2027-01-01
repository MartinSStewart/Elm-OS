module News exposing
    ( OutMsg(..)
    , audio
    , decoder
    , lastDays
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , parseWikitext
    , request
    , view
    , windowSizes
    )

{-| Wikipedia's "Portal:Current events": what happened in the world, day by day.

The portal page itself is only a frame that pulls in one subpage per day,
"Portal:Current events/2026 November 8". So we ask the MediaWiki API for the wikitext
of those subpages, several days in one request:

    https://en.wikipedia.org/w/api.php?action=query&prop=revisions&rvprop=content...

Why wikitext and not the HTML the site shows: the day pages are written to a strict
house format (a bold line per topic, then nested `*` bullets, `[[article|label]]`
links and `[url (Source)]` citations), which is a few lines of String handling to read,
whereas the HTML needs an HTML parser and is full of layout markup. The REST "feed"
API has no current events, only "In the news", which is a different, shorter list.

Main asks the host for it with `request`, and `decoder` reads the answer's body.

-}

import App
import Color exposing (Color)
import Coord
import Date exposing (Date)
import Duration
import Effect exposing (Effect)
import Json.Decode
import Layout
import News.Types
import Nonempty exposing (Nonempty(..))
import Quantity exposing (Quantity)
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen, Layout.EighthScreen ]


{-| The window, this tall (UI pixels): the days scroll inside it.
-}
view :
    Ui.LazyCache UiId
    -> Quantity Int Units.UiPixels
    -> Quantity Int Units.UiPixels
    -> News.Types.NewsState
    -> Ui.Element UiId
view lazyCache windowWidth height news =
    let
        -- Inside the window's border.
        width : Quantity Int Units.UiPixels
        width =
            windowWidth |> Quantity.minus (Units.ui 2)

        viewportHeight : Quantity Int Units.UiPixels
        viewportHeight =
            height |> Quantity.minus (Quantity.plus (Units.ui (10 + 4 + 1)) (Sprite.lineHeight Sprite.Small))
    in
    Ui.el
        { pad = { top = 10, bottom = 1, left = 1, right = 1 }, style = Ui.NoBorderOrFill }
        (Ui.column
            4
            [ Ui.customText
                Sprite.Small
                [ { text = "Wikipedia: Current events"
                  , color = Color.textColor
                  , font = Sprite.Sans Sprite.Bold
                  , decorations = []
                  , link = Nothing
                  }
                ]
                |> Ui.el { pad = Ui.padXY 12 0, style = Ui.NoBorderOrFill }
            , case news of
                News.Types.NewsNotRequested ->
                    message width viewportHeight ""

                News.Types.LoadingNews maybeDays ->
                    case maybeDays of
                        Just days ->
                            Ui.lazy2 lazyCache daysView width days
                                |> Ui.viewport { id = UiId.News News.Types.Viewport, viewportHeight = viewportHeight }

                        Nothing ->
                            message width viewportHeight "Loading..."

                News.Types.LoadedNews days ->
                    Ui.lazy2 lazyCache daysView width days
                        |> Ui.viewport
                            { id = UiId.News News.Types.Viewport
                            , viewportHeight = viewportHeight
                            }

                News.Types.NewsFailed string ->
                    message width viewportHeight (Effect.httpErrorToString string)
            ]
        )


{-| Text shown where the days will be, as big as they are, so it fills the window.
-}
message : Quantity Int Units.UiPixels -> Quantity Int Units.UiPixels -> String -> Ui.Element UiId
message width height text =
    Ui.el2
        { pad = Ui.padXY 12 0, style = Ui.NoBorderOrFill }
        (Ui.customText2
            Sprite.Small
            [ { text = text
              , color = Color.textColor
              , font = Sprite.Sans Sprite.Italic
              , decorations = []
              , link = Nothing
              }
            ]
        )
        { width = Just (Quantity.unwrap width), height = Just (Quantity.unwrap height) }


{-| The days, in a column. The viewport is put around it outside the `Ui.lazy`, so that
its key doesn't have the height: Main also builds this view, 300 high, just to measure its
width, and with the height in the key the two would never share the element.
-}
daysView : Quantity Int Units.UiPixels -> List News.Types.Day -> Ui.Element UiId
daysView width days =
    List.map
        (\{ date, topics } ->
            let
                body : Ui.Element id
                body =
                    List.map
                        (\topic ->
                            Ui.column
                                8
                                [ Ui.customText
                                    Sprite.Small
                                    [ { text = topic.heading
                                      , color = Color.textColor
                                      , font = Sprite.Sans Sprite.Bold
                                      , decorations = []
                                      , link = Nothing
                                      }
                                    ]
                                , Ui.column
                                    itemSpacing
                                    (List.map
                                        (itemView
                                            (width
                                                |> Quantity.minus
                                                    (Units.ui
                                                        (viewportPadding * 2 + headerPaddingX)
                                                    )
                                            )
                                        )
                                        topic.items
                                    )
                                ]
                        )
                        topics
                        |> Ui.column 8
                        |> Ui.el
                            { pad = { top = 8, bottom = 0, left = headerPaddingX, right = 0 }
                            , style = Ui.NoBorderOrFill
                            }

                headerPaddingX =
                    12
            in
            Ui.column
                0
                [ monthName (Date.month date)
                    ++ " "
                    ++ String.fromInt (Date.day date)
                    ++ ", "
                    ++ String.fromInt (Date.year date)
                    ++ (case Date.weekday date of
                            Time.Mon ->
                                " (Monday)"

                            Time.Tue ->
                                " (Tuesday)"

                            Time.Wed ->
                                " (Wednesday)"

                            Time.Thu ->
                                " (Thursday)"

                            Time.Fri ->
                                " (Friday)"

                            Time.Sat ->
                                " (Saturday)"

                            Time.Sun ->
                                " (Sunday)"
                       )
                    |> Ui.text
                    |> Ui.left (Coord.x (Ui.size body) |> Quantity.minus (Units.ui (headerPaddingX * 2)))
                    |> Ui.el { pad = Ui.padXY headerPaddingX 4, style = Ui.FillOnly dateColor }
                , body
                ]
                |> Ui.el { pad = Ui.padXY viewportPadding viewportPadding, style = Ui.NoBorderOrFill }
        )
        days
        |> Ui.column 16


viewportPadding : Int
viewportPadding =
    4


dateColor : Color
dateColor =
    Color.rgb255 45 62 42


itemSpacing : number
itemSpacing =
    6


itemView : Quantity Int Units.UiPixels -> News.Types.Item -> Ui.Element id
itemView width (News.Types.Item item) =
    let
        indentation =
            12

        gap =
            6

        bullet : Ui.Element id
        bullet =
            Ui.text "•"
    in
    Ui.column
        itemSpacing
        [ Ui.rowTop
            gap
            [ bullet
            , Ui.customTextWrapped
                Sprite.Small
                (width |> Quantity.minus (Quantity.plus (Units.ui gap) (Coord.x (Ui.size bullet))))
                (inlineSegments item.content)
            ]
        , Ui.column
            itemSpacing
            (List.map (itemView (width |> Quantity.minus (Units.ui indentation))) item.children)
            |> Ui.el { pad = { top = 0, bottom = 0, left = indentation, right = 0 }, style = Ui.NoBorderOrFill }
        ]


{-| Text in the page's bold and italics, links in the link color and underlined.
-}
inlineSegments : List News.Types.Inline -> List Sprite.Segment
inlineSegments inlines2 =
    inlineSegmentsHelp False False inlines2 []
        |> List.reverse


inlineSegmentsHelp : Bool -> Bool -> List News.Types.Inline -> List Sprite.Segment -> List Sprite.Segment
inlineSegmentsHelp isBold isItalic remaining done =
    let
        font : Sprite.Font
        font =
            Sprite.Sans
                (if isBold && isItalic then
                    Sprite.BoldItalic

                 else if isBold then
                    Sprite.Bold

                 else if isItalic then
                    Sprite.Italic

                 else
                    Sprite.Regular
                )

        plain : String -> Sprite.Segment
        plain text =
            { text = text, color = Color.textColor, font = font, decorations = [], link = Nothing }

        link : String -> Sprite.Segment
        link text =
            { text = text, color = Color.linkColor, font = font, decorations = [ Sprite.Underline ], link = Nothing }
    in
    case remaining of
        [] ->
            done

        (News.Types.Text text) :: rest ->
            inlineSegmentsHelp isBold isItalic rest (plain text :: done)

        (News.Types.WikiLink wikiLink2) :: rest ->
            inlineSegmentsHelp isBold isItalic rest (link wikiLink2.label :: done)

        (News.Types.ExternalLink externalLink2) :: rest ->
            inlineSegmentsHelp isBold isItalic rest (link externalLink2.label :: done)

        (News.Types.Toggle News.Types.ToggleItalic) :: rest ->
            inlineSegmentsHelp isBold (not isItalic) rest done

        (News.Types.Toggle News.Types.ToggleBold) :: rest ->
            inlineSegmentsHelp (not isBold) isItalic rest done

        (News.Types.Toggle News.Types.ToggleBoldItalic) :: rest ->
            -- Both flip, which is what `'''''` does to the usual case of neither or both being on.
            inlineSegmentsHelp (not isBold) (not isItalic) rest done


url : String
url =
    "https://en.wikipedia.org/w/api.php"


{-| The API answers at most this many pages at once.
-}
maxDays : Int
maxDays =
    50


{-| Asks for these days' pages, at most 50 (the most the API answers at once; the rest
are left out). The answer is an Effect.HttpResponse with this id, whose body `decoder`
reads. The days come back newest first, and a day with no page yet (today, just after
midnight UTC) is left out.
-}
request : String -> List Date -> Effect
request id dates =
    Effect.Http
        { id = id
        , method = "GET"
        , url =
            url
                ++ "?action=query&format=json&formatversion=2&prop=revisions&rvprop=content&rvslots=main&titles="
                ++ (List.take maxDays dates |> List.map pageTitle |> String.join "%7C")
        , headers =
            -- Wikimedia asks every program to say who it is and how to reach its authors,
            -- and may refuse ones that don't.
            [ ( "User-Agent", "ElmOS/0.1 (https://github.com/MartinSStewart/Elm-OS)" ) ]
        , body = Effect.noBody
        , timeoutMs = Just (Duration.seconds 30)
        , maxBytes = Nothing
        }


{-| "Portal:Current\_events/2026\_November\_8", ready to go in a URL.
-}
pageTitle : Date -> String
pageTitle date =
    "Portal:Current_events/"
        ++ String.fromInt (Date.year date)
        ++ "_"
        ++ monthName (Date.month date)
        ++ "_"
        ++ String.fromInt (Date.day date)


{-| The `count` days up to and including the one `now` is in (UTC), newest first.
-}
lastDays : Int -> Time.Posix -> List Date
lastDays count now =
    let
        date =
            Date.fromPosix Time.utc now
    in
    List.range 0 (count - 1)
        |> List.map
            (\daysAgo ->
                Date.add Date.Days -daysAgo date
            )


monthName : Time.Month -> String
monthName month =
    case month of
        Time.Jan ->
            "January"

        Time.Feb ->
            "February"

        Time.Mar ->
            "March"

        Time.Apr ->
            "April"

        Time.May ->
            "May"

        Time.Jun ->
            "June"

        Time.Jul ->
            "July"

        Time.Aug ->
            "August"

        Time.Sep ->
            "September"

        Time.Oct ->
            "October"

        Time.Nov ->
            "November"

        Time.Dec ->
            "December"



-- THE API'S ANSWER


{-| The answer to `request`, newest day first.
-}
decoder : Json.Decode.Decoder (List News.Types.Day)
decoder =
    Json.Decode.at [ "query", "pages" ] (Json.Decode.list page)
        |> Json.Decode.map
            (\days -> List.filterMap identity days |> List.sortWith (\dayA dayB -> Date.compare dayB.date dayA.date))


{-| Nothing for a day with no page.
-}
page : Json.Decode.Decoder (Maybe News.Types.Day)
page =
    Json.Decode.map2
        (\title content ->
            Maybe.map2 (\date wikitext -> { date = date, topics = parseWikitext wikitext })
                (parseTitle title)
                content
        )
        (Json.Decode.field "title" Json.Decode.string)
        (Json.Decode.maybe
            (Json.Decode.at
                [ "revisions" ]
                (Json.Decode.index 0 (Json.Decode.at [ "slots", "main", "content" ] Json.Decode.string))
            )
        )


{-| "Portal:Current events/2026 November 8"
-}
parseTitle : String -> Maybe Date
parseTitle title =
    case String.split "/" title |> List.drop 1 |> List.head |> Maybe.map String.words of
        Just [ year, month, day ] ->
            let
                month2 =
                    case month of
                        "January" ->
                            Just Time.Jan

                        "February" ->
                            Just Time.Feb

                        "March" ->
                            Just Time.Mar

                        "April" ->
                            Just Time.Apr

                        "May" ->
                            Just Time.May

                        "June" ->
                            Just Time.Jun

                        "July" ->
                            Just Time.Jul

                        "August" ->
                            Just Time.Aug

                        "September" ->
                            Just Time.Sep

                        "October" ->
                            Just Time.Oct

                        "November" ->
                            Just Time.Nov

                        "December" ->
                            Just Time.Dec

                        _ ->
                            Nothing
            in
            Maybe.map3 Date.fromCalendarDate (String.toInt year) month2 (String.toInt day)

        _ ->
            Nothing



-- A DAY'S WIKITEXT


{-| A day page's wikitext, like

    {{Current events|year=2026|month=11|day=8|top=yes}}
    <!-- All news items below this line -->
    '''Armed conflicts and attacks'''
    *[[Kivu conflict]]
    **[[North Kivu]]'s... killing 33. [https://www.aa.com.tr/... (AA)]

    '''Sports'''
    ...

Bullets before the first heading go under a heading "". Formatting (bold, italics,
small text) is dropped, and the few templates the pages use inline, like
`{{convert|200|kg|lb}}`, become their text; other templates are left out.

-}
parseWikitext : String -> List News.Types.Topic
parseWikitext wikitext =
    removeComments wikitext
        |> String.lines
        |> List.foldl addLine { topics = [], heading = Nothing, bullets = [] }
        |> endTopic
        |> .topics
        |> List.reverse


type alias Lines =
    { topics : List News.Types.Topic
    , heading : Maybe String

    -- This topic's bullets so far, last first, with how many `*`s each had.
    , bullets : List ( Int, List News.Types.Inline )
    }


addLine : String -> Lines -> Lines
addLine rawLine state =
    let
        line =
            String.trim rawLine
    in
    if String.startsWith "*" line then
        let
            stars =
                String.length line - String.length (dropStars line)

            content =
                parseInlines (String.length line) (String.trim (dropStars line))
        in
        if List.isEmpty content then
            -- The empty `*` a new day's page starts with.
            state

        else
            { state | bullets = ( stars, content ) :: state.bullets }

    else if String.startsWith "'''" line && String.endsWith "'''" line && String.length line > 6 then
        let
            ended =
                endTopic state
        in
        { ended | heading = Just (String.slice 3 -3 line |> String.trim) }

    else
        -- Blank lines, the {{Current events}} frame around the day, and anything else.
        state


dropStars : String -> String
dropStars line =
    if String.startsWith "*" line then
        dropStars (String.dropLeft 1 line)

    else
        line


endTopic : Lines -> Lines
endTopic state =
    if List.isEmpty state.bullets then
        state

    else
        { topics =
            { heading = Maybe.withDefault "" state.heading
            , items = toTree (List.length state.bullets) (List.reverse state.bullets)
            }
                :: state.topics
        , heading = Nothing
        , bullets = []
        }


{-| Bullets, in order with their depth, as a tree. A bullet deeper than the one before
it is its child, even if it skips a level.
-}
toTree : Int -> List ( Int, List News.Types.Inline ) -> List News.Types.Item
toTree stepsLeft bullets =
    if stepsLeft <= 0 then
        []

    else
        case bullets of
            [] ->
                []

            ( depth, content ) :: rest ->
                let
                    children =
                        takeWhile (\( d, _ ) -> d > depth) rest
                in
                News.Types.Item { content = content, children = toTree (stepsLeft - 1) children }
                    :: toTree (stepsLeft - 1) (List.drop (List.length children) rest)


takeWhile : (a -> Bool) -> List a -> List a
takeWhile keep list =
    case list of
        [] ->
            []

        first :: rest ->
            if keep first then
                first :: takeWhile keep rest

            else
                []


removeComments : String -> String
removeComments text =
    case String.split "<!--" text of
        [] ->
            text

        first :: rest ->
            first
                :: List.map
                    (\afterOpen ->
                        case String.indexes "-->" afterOpen of
                            close :: _ ->
                                String.dropLeft (close + 3) afterOpen

                            [] ->
                                ""
                    )
                    rest
                |> String.concat



-- INLINE MARKUP


parseInlines : Int -> String -> List News.Types.Inline
parseInlines stepsLeft text =
    inlines stepsLeft (String.toList text) [] []
        |> mergeText


{-| Reads `chars`. `text` is plain text so far, reversed; `done` is what's been read
before it, reversed.
-}
inlines : Int -> List Char -> List Char -> List News.Types.Inline -> List News.Types.Inline
inlines stepsLeft chars text done =
    if stepsLeft <= 0 then
        List.reverse done

    else
        let
            flush =
                if List.isEmpty text then
                    done

                else
                    News.Types.Text (String.fromList (List.reverse text)) :: done

            continue rest new =
                inlines (stepsLeft - 1) rest [] (List.reverse new ++ flush)
        in
        case chars of
            [] ->
                List.reverse flush

            '[' :: '[' :: rest ->
                case splitAtClose [ ']', ']' ] rest of
                    Just ( inside, after ) ->
                        let
                            ( trail, afterTrail ) =
                                span Char.isAlpha after
                        in
                        continue afterTrail (wikiLink (stepsLeft - 1) (String.fromList inside) (String.fromList trail))

                    Nothing ->
                        inlines (stepsLeft - 1) rest ('[' :: '[' :: text) done

            '[' :: rest ->
                case splitAtClose [ ']' ] rest of
                    Just ( inside, after ) ->
                        if startsWith [ 'h', 't', 't', 'p' ] inside || startsWith [ '/', '/' ] inside then
                            continue after [ externalLink (stepsLeft - 1) (String.fromList inside) ]

                        else
                            inlines (stepsLeft - 1) rest ('[' :: text) done

                    Nothing ->
                        inlines (stepsLeft - 1) rest ('[' :: text) done

            '{' :: '{' :: rest ->
                case templateEnd rest 0 [] of
                    Just ( inside, after ) ->
                        continue after (template (stepsLeft - 1) (String.fromList inside))

                    Nothing ->
                        inlines (stepsLeft - 1) rest ('{' :: '{' :: text) done

            '\'' :: '\'' :: rest ->
                -- Italics, bold or both: '' ''' or '''''. Four are a bold with an apostrophe before it.
                let
                    ( more, afterQuotes ) =
                        span (\char -> char == '\'') rest
                in
                case List.length more of
                    0 ->
                        continue afterQuotes [ News.Types.Toggle News.Types.ToggleItalic ]

                    1 ->
                        continue afterQuotes [ News.Types.Toggle News.Types.ToggleBold ]

                    2 ->
                        inlines
                            (stepsLeft - 1)
                            afterQuotes
                            []
                            (News.Types.Toggle News.Types.ToggleBold :: News.Types.Text "'" :: flush)

                    _ ->
                        continue afterQuotes [ News.Types.Toggle News.Types.ToggleBoldItalic ]

            '<' :: rest ->
                case splitAtClose [ '>' ] rest of
                    Just ( tag, after ) ->
                        if startsWith [ 'r', 'e', 'f' ] tag then
                            -- A footnote, which these pages don't use: leave it out.
                            continue (skipRef tag after) []

                        else
                            -- <small>, <sup> and the like: keep what's inside.
                            continue after []

                    Nothing ->
                        inlines (stepsLeft - 1) rest ('<' :: text) done

            '&' :: rest ->
                case entity rest of
                    Just ( char, after ) ->
                        inlines (stepsLeft - 1) after (char :: text) done

                    Nothing ->
                        inlines (stepsLeft - 1) rest ('&' :: text) done

            char :: rest ->
                inlines (stepsLeft - 1) rest (char :: text) done


{-| [[Article]], [[Article|label]], and a "trail" of letters straight after it
([[Israel]]i), which the label takes in.
-}
wikiLink : Int -> String -> String -> List News.Types.Inline
wikiLink stepsLeft inside trail =
    let
        ( target, label ) =
            case String.split "|" inside of
                [ only ] ->
                    ( only, only )

                first :: rest ->
                    ( first, String.join "|" rest )

                [] ->
                    ( inside, inside )

        article =
            String.trim target |> dropPrefix ":"

        namespace =
            String.split ":" article |> List.head |> Maybe.map (\prefix -> String.trim prefix |> String.toLower)
    in
    if List.member namespace [ Just "file", Just "image", Just "category" ] && String.contains ":" article then
        []

    else
        [ News.Types.WikiLink
            { article = article
            , label = plainText (parseInlines stepsLeft (String.trim label)) ++ trail
            }
        ]


{-| [<https://example.com/story> (Source)][https://example.com/story (Source)], where the label is optional.
-}
externalLink : Int -> String -> News.Types.Inline
externalLink stepsLeft inside =
    case String.indexes " " inside of
        space :: _ ->
            News.Types.ExternalLink
                { url = String.left space inside
                , label = plainText (parseInlines stepsLeft (String.dropLeft (space + 1) inside)) |> String.trim
                }

        [] ->
            News.Types.ExternalLink { url = inside, label = inside }


{-| What a `{{template|...}}` stands for, for the ones these pages use inline.
-}
template : Int -> String -> List News.Types.Inline
template stepsLeft inside =
    let
        parts =
            splitTopLevel (String.toList inside) 0 [] []

        name =
            List.head parts |> Maybe.withDefault "" |> String.trim |> String.toLower

        positional =
            List.drop 1 parts |> List.filter (\part -> not (String.contains "=" part)) |> List.map String.trim

        arg n =
            List.drop (n - 1) positional |> List.head |> Maybe.withDefault ""
    in
    case name of
        "convert" ->
            convert positional

        "cvt" ->
            convert positional

        "small" ->
            parseInlines stepsLeft (arg 1)

        "sub" ->
            parseInlines stepsLeft (arg 1)

        "sup" ->
            parseInlines stepsLeft (arg 1)

        "nowrap" ->
            parseInlines stepsLeft (arg 1)

        "noitalic" ->
            parseInlines stepsLeft (arg 1)

        "lang" ->
            parseInlines stepsLeft (arg 2)

        "circa" ->
            [ News.Types.Text (String.trim ("c. " ++ arg 1)) ]

        -- An "interlanguage link": an article English Wikipedia doesn't have yet.
        "ill" ->
            [ News.Types.WikiLink { article = arg 1, label = arg 1 } ]

        "uss" ->
            ship "USS" positional

        "hms" ->
            ship "HMS" positional

        _ ->
            []


{-| {{convert|200|kg|lb}} is "200 kg", and {{convert|1|to|2|km}} is "1 to 2 km".
-}
convert : List String -> List News.Types.Inline
convert args =
    case args of
        from :: separator :: to :: unit :: _ ->
            if List.member separator [ "-", "–", "to", "and", "or", "by", "x", "×" ] then
                [ News.Types.Text (from ++ " " ++ dash separator ++ " " ++ to ++ " " ++ unit) ]

            else
                [ News.Types.Text (from ++ " " ++ separator) ]

        from :: unit :: _ ->
            [ News.Types.Text (from ++ " " ++ unit) ]

        _ ->
            []


dash : String -> String
dash separator =
    if separator == "-" then
        "–"

    else
        separator


{-| {{USS|Abraham Lincoln|CVN-72}}: "USS Abraham Lincoln", linking to
"USS Abraham Lincoln (CVN-72)".
-}
ship : String -> List String -> List News.Types.Inline
ship prefix args =
    case args of
        name :: id :: _ ->
            [ News.Types.WikiLink
                { article = prefix ++ " " ++ name ++ " (" ++ id ++ ")", label = prefix ++ " " ++ name }
            ]

        [ name ] ->
            [ News.Types.WikiLink { article = prefix ++ " " ++ name, label = prefix ++ " " ++ name } ]

        [] ->
            []


{-| Splits a template's inside on the `|`s that aren't in a link or another template.
-}
splitTopLevel : List Char -> Int -> List Char -> List String -> List String
splitTopLevel chars depth current parts =
    let
        part =
            String.fromList (List.reverse current)
    in
    case chars of
        [] ->
            List.reverse (part :: parts)

        '|' :: rest ->
            if depth == 0 then
                splitTopLevel rest depth [] (part :: parts)

            else
                splitTopLevel rest depth ('|' :: current) parts

        '{' :: '{' :: rest ->
            splitTopLevel rest (depth + 1) ('{' :: '{' :: current) parts

        '[' :: '[' :: rest ->
            splitTopLevel rest (depth + 1) ('[' :: '[' :: current) parts

        '}' :: '}' :: rest ->
            splitTopLevel rest (depth - 1) ('}' :: '}' :: current) parts

        ']' :: ']' :: rest ->
            splitTopLevel rest (depth - 1) (']' :: ']' :: current) parts

        char :: rest ->
            splitTopLevel rest depth (char :: current) parts


{-| The inside of a template up to its own `}}`, past any templates nested in it.
-}
templateEnd : List Char -> Int -> List Char -> Maybe ( List Char, List Char )
templateEnd chars depth inside =
    case chars of
        [] ->
            Nothing

        '}' :: '}' :: rest ->
            if depth == 0 then
                Just ( List.reverse inside, rest )

            else
                templateEnd rest (depth - 1) ('}' :: '}' :: inside)

        '{' :: '{' :: rest ->
            templateEnd rest (depth + 1) ('{' :: '{' :: inside)

        char :: rest ->
            templateEnd rest depth (char :: inside)


{-| After `<ref ...>`: skips to the end of `</ref>`, unless the tag closed itself.
-}
skipRef : List Char -> List Char -> List Char
skipRef tag after =
    if List.reverse tag |> List.head |> (==) (Just '/') then
        after

    else
        case splitAtClose (String.toList "</ref>") after of
            Just ( _, rest ) ->
                rest

            Nothing ->
                []


entity : List Char -> Maybe ( Char, List Char )
entity chars =
    case splitAtClose [ ';' ] chars of
        Just ( name, rest ) ->
            case String.fromList name of
                "nbsp" ->
                    Just ( ' ', rest )

                "amp" ->
                    Just ( '&', rest )

                "lt" ->
                    Just ( '<', rest )

                "gt" ->
                    Just ( '>', rest )

                "quot" ->
                    Just ( '"', rest )

                "ndash" ->
                    Just ( '–', rest )

                "mdash" ->
                    Just ( '—', rest )

                "minus" ->
                    Just ( '−', rest )

                _ ->
                    Nothing

        Nothing ->
            Nothing


{-| What's before the first `close` in `chars`, and what's after it.
-}
splitAtClose : List Char -> List Char -> Maybe ( List Char, List Char )
splitAtClose close chars =
    splitAtCloseHelp close chars []


splitAtCloseHelp : List Char -> List Char -> List Char -> Maybe ( List Char, List Char )
splitAtCloseHelp close chars before =
    if startsWith close chars then
        Just ( List.reverse before, List.drop (List.length close) chars )

    else
        case chars of
            [] ->
                Nothing

            char :: rest ->
                splitAtCloseHelp close rest (char :: before)


startsWith : List Char -> List Char -> Bool
startsWith prefix chars =
    case ( prefix, chars ) of
        ( [], _ ) ->
            True

        ( p :: prefixRest, c :: charsRest ) ->
            p == c && startsWith prefixRest charsRest

        ( _ :: _, [] ) ->
            False


span : (a -> Bool) -> List a -> ( List a, List a )
span keep list =
    let
        taken =
            takeWhile keep list
    in
    ( taken, List.drop (List.length taken) list )


dropPrefix : String -> String -> String
dropPrefix prefix text =
    if String.startsWith prefix text then
        String.dropLeft (String.length prefix) text

    else
        text


plainText : List News.Types.Inline -> String
plainText parts =
    parts
        |> List.map
            (\part ->
                case part of
                    News.Types.Text text ->
                        text

                    News.Types.WikiLink link ->
                        link.label

                    News.Types.ExternalLink link ->
                        link.label

                    News.Types.Toggle _ ->
                        ""
            )
        |> String.concat


{-| Joins neighbouring Texts, which formatting and templates leave behind.
-}
mergeText : List News.Types.Inline -> List News.Types.Inline
mergeText parts =
    case parts of
        (News.Types.Text a) :: (News.Types.Text b) :: rest ->
            mergeText (News.Types.Text (a ++ b) :: rest)

        first :: rest ->
            first :: mergeText rest

        [] ->
            []


{-| What the News app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- Fetch a day's pages (`request`).
      Fetch Effect


{-| The window opened: asks for the last two days' news, as the request `requestId`,
showing the ones there are until they come.
-}
onAppOpen : String -> App.Event News.Types.UiId -> News.Types.NewsState -> ( News.Types.NewsState, OutMsg )
onAppOpen requestId event model =
    case model of
        News.Types.LoadingNews _ ->
            ( model, NoOutMsg )

        News.Types.LoadedNews days ->
            load requestId (Just days) event

        News.Types.NewsNotRequested ->
            load requestId Nothing event

        News.Types.NewsFailed _ ->
            load requestId Nothing event


load : String -> Maybe (List News.Types.Day) -> App.Event News.Types.UiId -> ( News.Types.NewsState, OutMsg )
load requestId old event =
    ( News.Types.LoadingNews old
    , case event.time of
        Just time ->
            Fetch
                (request
                    requestId
                    [ Date.fromPosix Time.utc time
                    , Date.fromPosix Time.utc time |> Date.add Date.Days -1
                    ]
                )

        Nothing ->
            NoOutMsg
    )


onAppClose : App.Event News.Types.UiId -> News.Types.NewsState -> ( News.Types.NewsState, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio News.Types.NewsState
audio =
    App.NoAppAudio


onClick : App.Event News.Types.UiId -> News.Types.UiId -> News.Types.NewsState -> ( News.Types.NewsState, OutMsg )
onClick _ _ model =
    ( model, NoOutMsg )


onKey : App.Event News.Types.UiId -> App.KeyPress -> News.Types.NewsState -> ( News.Types.NewsState, OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide :
    App.Event News.Types.UiId
    -> News.Types.UiId
    -> Float
    -> News.Types.NewsState
    -> ( News.Types.NewsState, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput :
    App.Event News.Types.UiId
    -> News.Types.UiId
    -> String
    -> News.Types.NewsState
    -> ( News.Types.NewsState, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )
