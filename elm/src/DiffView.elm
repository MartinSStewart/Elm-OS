module DiffView exposing (changeCounts, countSegments, file, fileHeading, plain, row)

{-| How a file's changes (a unified diff, History.Diff) look: in the History app, and in the
Code app before a commit.
-}

import App
import Color exposing (Color)
import Sprite
import Ui


{-| A file's name on a band of its own colour, how many lines it adds and removes, and then
those.
-}
file : String -> String -> String -> List (Ui.TargetSize -> Ui.Element id)
file name note patch =
    let
        lines : List String
        lines =
            String.lines patch
    in
    fileHeading name note patch
        :: List.map (\text -> row ( diffColor text, text )) (List.take maxDiffLines lines)
        ++ (if List.length lines > maxDiffLines then
                [ row
                    ( Color.dimTextColor
                    , "… " ++ String.fromInt (List.length lines - maxDiffLines) ++ " more lines"
                    )
                ]

            else
                []
           )


{-| A line of code, or a note among them.
-}
row : ( Color, String ) -> Ui.TargetSize -> Ui.Element id
row ( color, text ) =
    Ui.ellipsisText2 { color = color, font = Sprite.Mono } (String.replace "\t" "    " text)


plain : Color -> String -> Sprite.Segment
plain color text =
    { text = text, color = color, font = App.sans, decorations = [], link = Nothing }


{-| How many lines a patch adds and removes.
-}
changeCounts : String -> ( Int, Int )
changeCounts patch =
    List.foldl
        (\line ( added, removed ) ->
            if String.startsWith "+" line then
                ( added + 1, removed )

            else if String.startsWith "-" line then
                ( added, removed + 1 )

            else
                ( added, removed )
        )
        ( 0, 0 )
        (String.lines patch)


countSegments : Int -> Int -> List Sprite.Segment
countSegments added removed =
    [ plain Color.successColor ("+" ++ String.fromInt added)
    , plain Color.errorColor (" -" ++ String.fromInt removed)
    ]


{-| A changed file's name on a band of colour, with what happened to it (`note`) and how many
lines were added and removed.
-}
fileHeading : String -> String -> String -> Ui.TargetSize -> Ui.Element id
fileHeading name note patch =
    let
        ( added, removed ) =
            changeCounts patch
    in
    Ui.el2
        { pad = Ui.padXY 6 2, style = Ui.FillOnly Color.fillColor2 }
        (Ui.rowFromRight 8
            [ Ui.ellipsisText2 { color = Color.textColor, font = Sprite.Sans Sprite.Bold } name
            , Ui.customText2 Sprite.Small
                (plain Color.dimTextColor (note ++ "  ")
                    :: (if patch == "" then
                            []

                        else
                            countSegments added removed
                       )
                )
            ]
        )


{-| How many lines of a file's changes show.
-}
maxDiffLines : Int
maxDiffLines =
    400


diffColor : String -> Color
diffColor text =
    if String.startsWith "+" text then
        Color.successColor

    else if String.startsWith "-" text then
        Color.errorColor

    else if String.startsWith "@@" text then
        Color.linkColor

    else
        Color.textColor
