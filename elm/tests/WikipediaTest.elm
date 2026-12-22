module WikipediaTest exposing (suite)

import Expect
import Json.Decode
import Test exposing (Test)
import WebViewer.Types
import Wikipedia.Api


suite : Test
suite =
    Test.describe "Wikipedia"
        [ Test.test "Titles are percent-encoded as UTF-8"
            (\_ ->
                Wikipedia.Api.articlePath "Ölm & co+ 1€"
                    |> Expect.equal "%C3%96lm_%26_co%2B_1%E2%82%AC"
            )
        , Test.test "Links to articles, and not to files or other sites"
            (\_ ->
                List.map Wikipedia.Api.linkedArticle
                    [ "https://en.wikipedia.org/wiki/AT&T"
                    , "https://en.wikipedia.org/wiki/File:Cat.jpg"
                    , "https://example.com/wiki/Cat"
                    ]
                    |> Expect.equal [ Just "AT%26T", Nothing, Nothing ]
            )
        , Test.test "An article leaves out reference numbers, and ends at the references"
            (\_ ->
                (Wikipedia.Api.articleContents
                    "Cat"
                    """<div><p>A cat<sup class="reference"><a href="#n1">[1]</a></sup> purrs.</p><h2>References</h2><p>A book</p></div>"""
                ).blocks
                    |> List.map
                        (\block ->
                            case block of
                                WebViewer.Types.TextBlock { spans } ->
                                    String.concat (List.map .text spans)

                                WebViewer.Types.ImageBlock _ ->
                                    "picture"
                        )
                    |> Expect.equal [ "A cat purrs." ]
            )
        , Test.test "Search results come best first, and none is no results"
            (\_ ->
                ( Json.Decode.decodeString Wikipedia.Api.decodeResults
                    """{"batchcomplete":true,"query":{"pages":[{"index":2,"title":"B"},{"index":1,"title":"A","description":"first"}]}}"""
                , Json.Decode.decodeString Wikipedia.Api.decodeResults """{"batchcomplete":true}"""
                )
                    |> Expect.equal
                        ( Ok [ { title = "A", description = "first" }, { title = "B", description = "" } ]
                        , Ok []
                        )
            )
        ]
