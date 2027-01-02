module AtChatInputTest exposing (suite)

import AtChat
import AtChat.CustomEmoji
import AtChat.Id
import AtChat.PersonName
import Color
import Expect
import Fuzz
import SeqDict exposing (SeqDict)
import Sprite
import Test exposing (Test)
import TextInputMultiline


segments : String -> List TextInputMultiline.Segment
segments =
    AtChat.inputSegments users (SeqDict.fromList [ ( ( AtChat.Id.fromInt 3, Nothing ), { name = "general" } ) ])


users : SeqDict (AtChat.Id.Id AtChat.Id.UserId) { name : AtChat.PersonName.PersonName }
users =
    case AtChat.PersonName.fromString "Alice" of
        Ok name ->
            SeqDict.fromList [ ( AtChat.Id.fromInt 1, { name = name } ) ]

        Err _ ->
            SeqDict.empty


{-| The part of the text that is `text`.
-}
look : String -> String -> Maybe TextInputMultiline.Segment
look text whole =
    segments whole |> List.filter (\segment -> segment.text == text) |> List.head


sameText : String -> Expect.Expectation
sameText text =
    segments text |> List.map .text |> String.concat |> Expect.equal text


smile : String
smile =
    AtChat.CustomEmoji.idToString (AtChat.Id.fromInt 27)


suite : Test
suite =
    Test.describe "at-chat's message box"
        [ Test.describe "keeps every character"
            (List.map
                (\text -> Test.test (String.left 60 text) (\_ -> sameText text))
                [ "plain"
                , "a *bold _both_* __under__ ~~gone~~ ||secret||"
                , "hi @Alice, see #general"
                , "`code` and ```elm\nx = 1\n``` after"
                , "# Title\ntext\n## Smaller\n-# tiny"
                , "> quoted *bold\n> still* quoted\n> `x`\nnot"
                , "* one\n* two *b*\nend"
                , "a \\* b \\_ [link](https://elm-lang.org/) https://elm-lang.org/a?b=c#d"
                , "😀 *👩\u{200D}💻*" ++ smile ++ "x"
                , "[!1] unfinished *bold"
                ]
            )
        , Test.fuzz
            (Fuzz.listOfLengthBetween
                0
                12
                (Fuzz.oneOfValues
                    [ "*"
                    , "_"
                    , "__"
                    , "~~"
                    , "||"
                    , "`"
                    , "```"
                    , "\n"
                    , "> "
                    , "# "
                    , "* "
                    , " "
                    , "a"
                    , "word"
                    , "@Alice"
                    , "#general"
                    , "\\"
                    , "😀"
                    ]
                )
            )
            "whatever is typed"
            (\parts -> sameText (String.concat parts))
        , Test.fuzz
            (Fuzz.listOfLengthBetween
                0
                16
                (Fuzz.oneOfValues [ "*", "_", "`", "```", "\n", "> ", "# ", "* ", " ", "word", "@Alice", "\\" ])
            )
            "whatever is typed in the Text editor"
            (\parts ->
                AtChat.documentSegments (String.concat parts)
                    |> List.map .text
                    |> String.concat
                    |> Expect.equal (String.concat parts)
            )
        , Test.fuzz Fuzz.string
            "a line the Text editor doesn't parse has no markup"
            (\text ->
                let
                    line : String
                    line =
                        "a " ++ String.replace "\n" "" text
                in
                AtChat.documentSegments line
                    |> List.filter (\segment -> segment.text /= "")
                    |> Expect.equal (AtChat.inputSegments SeqDict.empty SeqDict.empty line)
            )
        , Test.test "in the Text editor only a ``` block goes past the end of a line, and nobody is mentioned"
            (\_ ->
                AtChat.documentSegments "*a\nb* @Alice\n```\n*c*\n\nd\n```\n*e*\n```"
                    |> List.filter
                        (\segment -> segment.background /= Nothing || segment.font == Sprite.Sans Sprite.Bold)
                    |> List.map (\segment -> String.trim segment.text)
                    |> Expect.equal [ "*c*\n\nd", "e" ]
            )
        , Test.test "the Text editor's preview has no markup"
            (\_ ->
                AtChat.documentPreview
                    "# Title\n*a* and `b`\n\n* one\n* two @Alice\nhttps://elm-lang.org\n```\n*x*\n```\nend"
                    |> List.map (\block -> String.concat (List.map .text block.segments))
                    |> String.join "\n"
                    |> Expect.equal "Title\na and b\n\n• one\n• two @Alice\nhttps://elm-lang.org\n\n*x*\n\nend"
            )
        , Test.test "in the Text editor's preview a # heading is very big and a ## heading big"
            (\_ ->
                AtChat.documentPreview "# a\nb\nc\n## d\n### e"
                    |> List.map .fontSize
                    |> Expect.equal [ Sprite.VeryBig, Sprite.Small, Sprite.Big, Sprite.Small ]
            )
        , Test.test "bold is bold, and its stars are dimmed"
            (\_ ->
                ( look "hi" "say *hi*" |> Maybe.map .font, look "*" "say *hi*" |> Maybe.map .color )
                    |> Expect.equal ( Just (Sprite.Sans Sprite.Bold), Just Color.dimTextColor )
            )
        , Test.test
            "code is in the pixel font"
            (\_ -> look "x" "a `x`" |> Maybe.map .font |> Expect.equal (Just Sprite.Mono))
        , Test.test "a mention has a background, an unknown name hasn't"
            (\_ ->
                ( look "@Alice" "@Alice" |> Maybe.andThen .background, look "@Bob" "@Bob" |> Maybe.andThen .background )
                    |> Expect.equal ( Just Color.inputMentionColor, Nothing )
            )
        , Test.test "a custom emoji's code is drawn as something else"
            (\_ -> look smile ("a" ++ smile) |> Maybe.andThen .shown |> Expect.equal (Just "❓"))
        ]
