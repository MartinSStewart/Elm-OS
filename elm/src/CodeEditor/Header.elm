module CodeEditor.Header exposing (Exposing(..), exposing_, length, moduleDeclaration, moduleLines, withExposing)

{-| The header of an Elm module, which the Code app hides and writes itself: the `module`
line, the module's doc comment, the imports and the blank lines the formatter puts after
them. Any more blank lines are the code's, so that Enter at the top of the code shows.

These go by the text alone (no parser), a line at a time, so the code editor can ask
every frame. `line n` gives line `n` (from 0), or `Nothing` past the last.

-}


{-| How many lines at the top are the header: none if the text doesn't start with a
`module` line. A block comment before the imports is the module's; after them, the first
declaration's. With no imports, only the first one is the module's, and not even that if a
declaration comes right after it, on the next line.
-}
length : (Int -> Maybe String) -> Int
length line =
    case line 0 of
        Just first ->
            if isModuleLine first then
                lengthHelper maxLines line { noComment = True, imports = False } 1 1

            else
                0

        Nothing ->
            0


{-| No header has more.
-}
maxLines : Int
maxLines =
    100000


isModuleLine : String -> Bool
isModuleLine text =
    String.startsWith "module " text || String.startsWith "port module " text || String.startsWith "effect module " text


{-| `end` is the line after the last one that isn't blank, and `n` the line to look at.
`noComment` is whether no block comment came yet, and `imports` whether an import did.
-}
lengthHelper : Int -> (Int -> Maybe String) -> { noComment : Bool, imports : Bool } -> Int -> Int -> Int
lengthHelper stepsLeft line before end n =
    if stepsLeft <= 0 then
        min n (end + 2)

    else
        case line n of
            Just text ->
                if String.trim text == "" then
                    lengthHelper (stepsLeft - 1) line before end (n + 1)

                else if String.startsWith " " text && n == end then
                    lengthHelper (stepsLeft - 1) line before (n + 1) (n + 1)

                else if String.startsWith "import " text then
                    lengthHelper (stepsLeft - 1) line { before | imports = True } (n + 1) (n + 1)

                else if String.startsWith "{-" text && not before.imports then
                    let
                        after : Int
                        after =
                            commentEnd stepsLeft line n (String.dropLeft 2 text)
                    in
                    if (before.noComment && isBlank (line after)) || importFollows stepsLeft line after then
                        lengthHelper (stepsLeft - 1) line { before | noComment = False } after after

                    else
                        min n (end + 2)

                else if String.startsWith "--" text then
                    -- The formatter puts three blank lines before a comment.
                    min n (end + 3)

                else
                    min n (end + 2)

            Nothing ->
                min n (end + 2)


{-| The line after the block comment that `text`, in line `n`, is in.
-}
commentEnd : Int -> (Int -> Maybe String) -> Int -> String -> Int
commentEnd stepsLeft line n text =
    if stepsLeft <= 0 then
        n + 1

    else if String.contains "-}" text then
        n + 1

    else
        case line (n + 1) of
            Just next ->
                commentEnd (stepsLeft - 1) line (n + 1) next

            Nothing ->
                n + 1


{-| Whether a line is blank, or past the last.
-}
isBlank : Maybe String -> Bool
isBlank line =
    String.trim (Maybe.withDefault "" line) == ""


{-| Whether an import is next from line `n` on, after blank lines and other block comments.
-}
importFollows : Int -> (Int -> Maybe String) -> Int -> Bool
importFollows stepsLeft line n =
    if stepsLeft <= 0 then
        False

    else
        case line n of
            Just text ->
                if String.trim text == "" then
                    importFollows (stepsLeft - 1) line (n + 1)

                else if String.startsWith "{-" text then
                    importFollows (stepsLeft - 1) line (commentEnd stepsLeft line n (String.dropLeft 2 text))

                else
                    String.startsWith "import " text

            Nothing ->
                False


{-| How many lines the `module` line takes (it goes on over the indented lines after it),
or 0 if there is none.
-}
moduleLines : (Int -> Maybe String) -> Int
moduleLines line =
    case line 0 of
        Just first ->
            if isModuleLine first then
                moduleLinesHelper maxLines line 1

            else
                0

        Nothing ->
            0


moduleLinesHelper : Int -> (Int -> Maybe String) -> Int -> Int
moduleLinesHelper stepsLeft line n =
    if stepsLeft <= 0 then
        n

    else
        case line n of
            Just text ->
                if String.startsWith " " text then
                    moduleLinesHelper (stepsLeft - 1) line (n + 1)

                else
                    n

            Nothing ->
                n


{-| What the module exposes: everything, or these names, each with whether it is a custom
type exposed with its variants (`Type(..)`).
-}
type Exposing
    = ExposingAll
    | ExposingNames (List ( String, Bool ))


exposing_ : (Int -> Maybe String) -> Exposing
exposing_ line =
    let
        declaration : String
        declaration =
            List.range 0 (moduleLines line - 1)
                |> List.filterMap line
                |> String.join " "

        list : String
        list =
            case String.indexes "exposing" declaration of
                at :: _ ->
                    -- 8: the length of "exposing"
                    String.dropLeft (at + 8) declaration |> String.trim

                [] ->
                    ""

        inside : String
        inside =
            if String.startsWith "(" list && String.endsWith ")" list then
                String.slice 1 -1 list |> String.trim

            else
                ""
    in
    if inside == ".." then
        ExposingAll

    else
        String.split "," inside
            |> List.map String.trim
            |> List.filter (\item -> item /= "")
            |> List.map
                (\item ->
                    if String.endsWith "(..)" item then
                        ( String.dropRight 4 item |> String.trim, True )

                    else
                        ( item, False )
                )
            |> ExposingNames


{-| The `module` line again, exposing `items`.
-}
moduleDeclaration : List String -> List ( String, Bool ) -> String
moduleDeclaration declarationLines items =
    let
        joined : String
        joined =
            String.join " " (List.map String.trim declarationLines)

        start : String
        start =
            case String.indexes " exposing" joined of
                at :: _ ->
                    String.left at joined

                [] ->
                    joined
    in
    start
        ++ " exposing ("
        ++ String.join ", "
            (List.map
                (\( n, withVariants ) ->
                    if withVariants then
                        n ++ "(..)"

                    else
                        n
                )
                items
            )
        ++ ")"


{-| The text with its `module` line exposing `items` instead.
-}
withExposing : List ( String, Bool ) -> String -> String
withExposing items text =
    let
        lines : List String
        lines =
            String.lines text

        count : Int
        count =
            moduleLines (\n -> List.head (List.drop n lines))
    in
    if count == 0 then
        text

    else
        String.join "\n" (moduleDeclaration (List.take count lines) items :: List.drop count lines)
