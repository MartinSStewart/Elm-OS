module HtmlParserTest exposing (suite)

import Expect
import HtmlParser
import Test exposing (Test)


{-| A node with its attributes read, so trees can be compared.
-}
type Plain
    = E String (List ( String, String )) (List Plain)
    | T String
    | C String


plain : HtmlParser.Node -> Plain
plain node =
    case node of
        HtmlParser.Element name attributes children ->
            E name (HtmlParser.attributeList attributes) (List.map plain children)

        HtmlParser.Text text ->
            T text

        HtmlParser.Comment text ->
            C text


parsesTo : List Plain -> String -> Expect.Expectation
parsesTo expected html =
    HtmlParser.parse html |> List.map plain |> Expect.equal expected


suite : Test
suite =
    Test.describe "Html.Parser"
        [ Test.test "text" (\_ -> "hello" |> parsesTo [ T "hello" ])
        , Test.test "nested tags"
            (\_ -> "<div><b>a</b>c</div>" |> parsesTo [ E "div" [] [ E "b" [] [ T "a" ], T "c" ] ])
        , Test.test "attributes: double, single, unquoted, none; names lower-cased"
            (\_ ->
                "<a HREF=\"x y\" id='z' n=3 hidden>t</a>"
                    |> parsesTo [ E "a" [ ( "href", "x y" ), ( "id", "z" ), ( "n", "3" ), ( "hidden", "" ) ] [ T "t" ] ]
            )
        , Test.test "spaces around = and newlines in a tag"
            (\_ ->
                "<td\nclass = \"ind\"\tindent=\"2\"></td>"
                    |> parsesTo [ E "td" [ ( "class", "ind" ), ( "indent", "2" ) ] [] ]
            )
        , Test.test "> and < in a quoted value"
            (\_ -> "<a title=\"1 > 0 < 2\">x</a>" |> parsesTo [ E "a" [ ( "title", "1 > 0 < 2" ) ] [ T "x" ] ])
        , Test.test "an apostrophe in a double-quoted value"
            (\_ -> "<a title=\"don't\">x</a>y" |> parsesTo [ E "a" [ ( "title", "don't" ) ] [ T "x" ], T "y" ])
        , Test.test "void and self-closing tags have no children"
            (\_ ->
                "a<br>b<img src=\"s.gif\"><x/>c"
                    |> parsesTo [ T "a", E "br" [] [], T "b", E "img" [ ( "src", "s.gif" ) ] [], E "x" [] [], T "c" ]
            )
        , Test.test "character references, in text and attribute values"
            (\_ ->
                "<a href=\"?a=1&amp;b=2\">&lt;&#x2F;&#39;&quot;&nbsp;&bogus; & x</a>"
                    |> parsesTo [ E "a" [ ( "href", "?a=1&b=2" ) ] [ T "</'\"\u{00A0}&bogus; & x" ] ]
            )
        , Test.test "comments and doctype"
            (\_ -> "<!DOCTYPE html><!-- a <b> c -->d" |> parsesTo [ C " a <b> c ", T "d" ])
        , Test.test "a < that doesn't start a tag is text"
            (\_ -> "<p>1 < 2 <3</p>" |> parsesTo [ E "p" [] [ T "1 ", T "< 2 ", T "<3" ] ])
        , Test.test "script text is kept as it is"
            (\_ -> "<script>if (a<b) {}</script>x" |> parsesTo [ E "script" [] [ T "if (a<b) {}" ], T "x" ])
        , Test.test "a closing tag closes the tags opened inside it"
            (\_ -> "<div><span>a</div>b" |> parsesTo [ E "div" [] [ E "span" [] [ T "a" ] ], T "b" ])
        , Test.test "a closing tag with nothing to close is dropped"
            (\_ -> "a</span>b" |> parsesTo [ T "a", T "b" ])
        , Test.test "tags left open are closed at the end"
            (\_ -> "<div><p>a" |> parsesTo [ E "div" [] [ E "p" [] [ T "a" ] ] ])
        , Test.test "a <p> closes an open <p> (Hacker News comments)"
            (\_ ->
                "<div>one<p>two<p>three</div>"
                    |> parsesTo [ E "div" [] [ T "one", E "p" [] [ T "two" ], E "p" [] [ T "three" ] ] ]
            )
        , Test.test "a <tr> closes an open <td> and <tr>"
            (\_ ->
                "<table><tr><td>a<tr><td>b</table>"
                    |> parsesTo
                        [ E "table" [] [ E "tr" [] [ E "td" [] [ T "a" ] ], E "tr" [] [ E "td" [] [ T "b" ] ] ] ]
            )
        , Test.test "findAll (matches and what's in them) and getAttribute"
            (\_ ->
                HtmlParser.parse "<div class=\"a b\"><i class=\"b\">x</i><i>y</i></div>"
                    |> HtmlParser.findAll hasClassB
                    |> List.map (\node -> HtmlParser.textContent [ node ])
                    |> Expect.equal [ "xy", "x" ]
            )
        ]


hasClassB : HtmlParser.Node -> Bool
hasClassB node =
    case node of
        HtmlParser.Element _ attributes _ ->
            HtmlParser.getAttribute "class" attributes |> Maybe.withDefault "" |> String.words |> List.member "b"

        HtmlParser.Text _ ->
            False

        HtmlParser.Comment _ ->
            False
