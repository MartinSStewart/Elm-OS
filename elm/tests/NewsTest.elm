module NewsTest exposing (suite)

import Bytes
import Coord
import Date exposing (Date)
import Duration
import Effect
import Expect
import Json.Decode
import News
import News.Types
import Test exposing (Test)
import Time
import Ui
import Units


{-| Shortened from Portal:Current events/2026 November 7.
-}
day : String
day =
    """{{Current events|year=2026|month=11|day=7|top=yes}}

<!-- All news items below this line -->
'''Armed conflicts and attacks'''
*[[Sudanese civil war (2023–present)|Sudanese civil war]]
**[[Kordofan campaign (2023–present)|Kordofan campaign]]
***[[Sudan]]'s [[Sudanese Armed Forces|armed forces]] (SAF) say they have recaptured Iyal Bakhit. [https://sudantribune.com/article/320981 (''Sudan Tribune'')]
*[[Israel]]i [[Isaac Herzog]] selects '''Gadi Eisenkot'''. [https://apnews.com/a (AP)] [https://www.reuters.com/b (Reuters)]

'''Disasters and accidents'''
* A {{convert|5796|km2|sqmi|abbr=on}} fire near {{ill|João Paulo Capobianco|pt}}<small>, in Brazil</small>&nbsp;spreads.
<!-- All news items above this line -->

{{Current events|year=2026|month=11|day=7|bottom=yes}}"""


item : List News.Types.Inline -> List News.Types.Item -> News.Types.Item
item content children =
    News.Types.Item { content = content, children = children }


link : String -> String -> News.Types.Inline
link article label =
    News.Types.WikiLink { article = article, label = label }


suite : Test
suite =
    Test.describe "News"
        [ Test.test "a day's wikitext"
            (\_ ->
                News.parseWikitext day
                    |> Expect.equal
                        [ { heading = "Armed conflicts and attacks"
                          , items =
                                [ item [ link "Sudanese civil war (2023–present)" "Sudanese civil war" ]
                                    [ item [ link "Kordofan campaign (2023–present)" "Kordofan campaign" ]
                                        [ item
                                            [ link "Sudan" "Sudan"
                                            , News.Types.Text "'s "
                                            , link "Sudanese Armed Forces" "armed forces"
                                            , News.Types.Text " (SAF) say they have recaptured Iyal Bakhit. "
                                            , News.Types.ExternalLink
                                                { url = "https://sudantribune.com/article/320981"
                                                , label = "(Sudan Tribune)"
                                                }
                                            ]
                                            []
                                        ]
                                    ]
                                , item
                                    [ link "Israel" "Israeli"
                                    , News.Types.Text " "
                                    , link "Isaac Herzog" "Isaac Herzog"
                                    , News.Types.Text " selects "
                                    , News.Types.Toggle News.Types.ToggleBold
                                    , News.Types.Text "Gadi Eisenkot"
                                    , News.Types.Toggle News.Types.ToggleBold
                                    , News.Types.Text ". "
                                    , News.Types.ExternalLink { url = "https://apnews.com/a", label = "(AP)" }
                                    , News.Types.Text " "
                                    , News.Types.ExternalLink { url = "https://www.reuters.com/b", label = "(Reuters)" }
                                    ]
                                    []
                                ]
                          }
                        , { heading = "Disasters and accidents"
                          , items =
                                [ item
                                    [ News.Types.Text "A 5796 km2 fire near "
                                    , link "João Paulo Capobianco" "João Paulo Capobianco"
                                    , News.Types.Text ", in Brazil spreads."
                                    ]
                                    []
                                ]
                          }
                        ]
            )
        , Test.test "the API's answer, newest first, without missing or empty days"
            (\_ ->
                Json.Decode.decodeString News.decoder
                    """{"batchcomplete":true,"query":{"pages":[
                    {"ns":100,"title":"Portal:Current events/2026 November 9","missing":true},
                    {"pageid":2,"ns":100,"title":"Portal:Current events/2026 October 31","revisions":[{"slots":{"main":{"content":"'''Sports'''\\n*Someone wins."}}}]},
                    {"pageid":1,"ns":100,"title":"Portal:Current events/2026 November 8","revisions":[{"slots":{"main":{"content":"{{Current events|top=yes}}\\n*\\n"}}}]}
                    ]}}"""
                    |> Expect.equal
                        (Ok
                            [ { date = date 2026 11 8, topics = [] }
                            , { date = date 2026 10 31
                              , topics =
                                    [ { heading = "Sports"
                                      , items = [ item [ News.Types.Text "Someone wins." ] [] ]
                                      }
                                    ]
                              }
                            ]
                        )
            )
        , Test.test "the last days, across a month's end"
            (\_ ->
                -- 2026-11-01T12:00:00Z
                News.lastDays 3 (Time.millisToPosix 1793534400000)
                    |> Expect.equal
                        [ date 2026 11 1
                        , date 2026 10 31
                        , date 2026 10 30
                        ]
            )
        , Test.test "the request"
            (\_ ->
                -- Bytes can't be compared with ==, so the body is compared as its width.
                case News.request "news" [ date 2026 11 8, date 2026 11 7 ] of
                    Effect.Http request ->
                        { id = request.id
                        , method = request.method
                        , url = request.url
                        , headers = request.headers
                        , bodyWidth = Bytes.width request.body
                        , timeoutMs = request.timeoutMs
                        , maxBytes = request.maxBytes
                        }
                            |> Expect.equal
                                { id = "news"
                                , method = "GET"
                                , url = "https://en.wikipedia.org/w/api.php?action=query&format=json&formatversion=2&prop=revisions&rvprop=content&rvslots=main&titles=Portal:Current_events/2026_November_8%7CPortal:Current_events/2026_November_7"
                                , headers = [ ( "User-Agent", "ElmOS/0.1 (https://github.com/MartinSStewart/Elm-OS)" ) ]
                                , bodyWidth = 0
                                , timeoutMs = Just (Duration.seconds 30)
                                , maxBytes = Nothing
                                }

                    _ ->
                        Expect.fail "not an HTTP request"
            )
        , Test.test "the view is no wider than its window"
            (\_ ->
                -- The bullet before each item used to be left out of the items' width,
                -- so wrapped items stuck out of the window by its width.
                News.view
                    Ui.noLazyCache
                    (Units.ui 300)
                    (Units.ui 400)
                    (News.Types.LoadedNews [ { date = date 2026 11 7, topics = News.parseWikitext day } ])
                    |> Ui.size
                    |> Coord.xRaw
                    |> Expect.atMost 300
            )
        ]


date : Int -> Int -> Int -> Date
date year month dayOfMonth =
    Date.fromCalendarDate year (Date.numberToMonth month) dayOfMonth
