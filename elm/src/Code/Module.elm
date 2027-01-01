module Code.Module exposing (Module, Shipped, fromText, fromTexts, isRead, read, restored, sameTexts, shipped, text, toTree)

{-| A module of the Code app, kept as its syntax tree: the text the editor, the builds and
everything else read is made from it.

What a tree doesn't print back exactly is kept as text: such a declaration as text inside
the tree (`Rules.Ast.UnparsedDeclaration`), and a module where that isn't enough as its whole
text. So `text (fromText x) == x` for every text, code or not.

A module starts as its text, and the Code app reads it into a tree soon after (`read`), as
reading every module of a commit at once would take seconds. The text made from a tree is
kept too, but never saved with the Model: `restored` makes it again when a program starts, before the log is
replayed.

-}

import Formatter
import LargeData exposing (LargeData)
import Rules.Ast
import Rules.FromSource
import Rules.ToSource
import SeqDict exposing (SeqDict)


type Module
    = Module Stored Text


type Stored
    = -- Not read into a tree yet.
      NotRead String
      -- `hash` is that of the text the tree prints (`hashOf`).
    | Tree { hash : Int, tree : LargeData Rules.Ast.NewModule }
      -- Text that a tree wouldn't give back.
    | OnlyText String


{-| The text a tree prints. It is never saved with the Model (WireGen.Generate.unsavedCache).
-}
type Text
    = Made String
    | NotMade


fromText : String -> Module
fromText text_ =
    Module (NotRead text_) NotMade


{-| Modules with these texts, those `before` has already as they are there.
-}
fromTexts : SeqDict String Module -> SeqDict String String -> SeqDict String Module
fromTexts before texts =
    SeqDict.map
        (\name text_ ->
            case SeqDict.get name before of
                Just module_ ->
                    if text module_ == text_ then
                        module_

                    else
                        fromText text_

                Nothing ->
                    fromText text_
        )
        texts


text : Module -> String
text (Module stored made) =
    case stored of
        NotRead text_ ->
            text_

        OnlyText text_ ->
            text_

        Tree { tree } ->
            case made of
                Made text_ ->
                    text_

                NotMade ->
                    Rules.ToSource.print (LargeData.get tree)


{-| Whether `read` has nothing left to do.
-}
isRead : Module -> Bool
isRead (Module stored _) =
    case stored of
        NotRead _ ->
            False

        OnlyText _ ->
            True

        Tree _ ->
            True


{-| The module as a tree, as far as it can be one.
-}
read : Module -> Module
read ((Module stored _) as module_) =
    case stored of
        NotRead text_ ->
            case toTree (Formatter.flat text_) of
                Just tree ->
                    Module (Tree { hash = hashOf text_, tree = LargeData.set tree }) (Made text_)

                Nothing ->
                    Module (OnlyText text_) NotMade

        OnlyText _ ->
            module_

        Tree _ ->
            module_


{-| The texts the program has in itself, for `restored`.
-}
type alias Shipped =
    SeqDict String { hash : Int, text : String }


shipped : SeqDict String String -> Shipped
shipped texts =
    SeqDict.map (\_ text_ -> { hash = hashOf text_, text = text_ }) texts


{-| Modules with their texts made again, after the program started. Most modules are as the
program has them in itself, and finding that is far quicker than printing them. A module kept as
its text takes the program's String too, so there is one copy of it in memory.
-}
restored : Shipped -> SeqDict String Module -> SeqDict String Module
restored inProgram modules =
    SeqDict.map
        (\name ((Module stored made) as module_) ->
            case stored of
                NotRead text_ ->
                    case SeqDict.get name inProgram of
                        Just found ->
                            if found.text == text_ then
                                Module (NotRead found.text) made

                            else
                                module_

                        Nothing ->
                            module_

                OnlyText _ ->
                    module_

                Tree { hash } ->
                    case made of
                        NotMade ->
                            case SeqDict.get name inProgram of
                                Just found ->
                                    if found.hash == hash then
                                        Module stored (Made found.text)

                                    else
                                        Module stored (Made (text module_))

                                Nothing ->
                                    Module stored (Made (text module_))

                        Made _ ->
                            module_
        )
        modules


sameTexts : SeqDict String Module -> SeqDict String Module -> Bool
sameTexts a b =
    (a == b)
        || (SeqDict.size a == SeqDict.size b)
        && List.all
            (\( name, module_ ) -> Maybe.map text (SeqDict.get name b) == Just (text module_))
            (SeqDict.toList a)


{-| A tree that prints exactly `text_`, if there is one.
-}
toTree : String -> Maybe Rules.Ast.NewModule
toTree text_ =
    case parse text_ of
        Just tree ->
            if Rules.ToSource.print tree == text_ then
                Just tree

            else
                withTextDeclarations text_

        Nothing ->
            withTextDeclarations text_


{-| The tree of a text of which some declarations don't print back exactly, or aren't code yet:
those are text in it. Each is read by itself to find them, and has another in its place while the
rest is read.
-}
withTextDeclarations : String -> Maybe Rules.Ast.NewModule
withTextDeclarations text_ =
    case String.split betweenDeclarations (withoutLastBreak text_) |> withComments of
        header :: parts ->
            let
                marked : List { name : String, code : String, asText : Bool }
                marked =
                    List.indexedMap
                        (\index code ->
                            { name = "placeOf" ++ String.fromInt index
                            , code = code
                            , asText = not (printsBack (aHeader ++ betweenDeclarations ++ code ++ "\n"))
                            }
                        )
                        parts

                texts : SeqDict String String
                texts =
                    List.filter .asText marked |> List.map (\part -> ( part.name, part.code )) |> SeqDict.fromList

                placed : String
                placed =
                    header
                        :: List.map
                            (\part ->
                                if part.asText then
                                    part.name ++ " =\n    ()"

                                else
                                    part.code
                            )
                            marked
                        |> String.join betweenDeclarations
            in
            case parse (placed ++ "\n") of
                Just tree ->
                    let
                        withTexts : Rules.Ast.NewModule
                        withTexts =
                            { tree | declarations = List.map (textInPlace texts) tree.declarations }
                    in
                    if Rules.ToSource.print withTexts == text_ then
                        Just withTexts

                    else
                        Nothing

                Nothing ->
                    Nothing

        [] ->
            Nothing


textInPlace : SeqDict String String -> Rules.Ast.Declaration () () -> Rules.Ast.Declaration () ()
textInPlace texts declaration =
    case declaration of
        Rules.Ast.ValueDeclaration data ->
            case SeqDict.get data.definition.name texts of
                Just code ->
                    Rules.Ast.UnparsedDeclaration { region = (), comments = data.comments, text = code }

                Nothing ->
                    declaration

        Rules.Ast.CustomTypeDeclaration _ ->
            declaration

        Rules.Ast.AliasDeclaration _ ->
            declaration

        Rules.Ast.PortDeclaration _ ->
            declaration

        Rules.Ast.UnparsedDeclaration _ ->
            declaration


{-| The comments between declarations (after one more empty line) with the declaration after them.
-}
withComments : List String -> List String
withComments parts =
    case parts of
        first :: second :: rest ->
            if String.startsWith "\n" first then
                withComments ((first ++ betweenDeclarations ++ second) :: rest)

            else
                first :: withComments (second :: rest)

        _ ->
            parts


{-| elm-format's two empty lines.
-}
betweenDeclarations : String
betweenDeclarations =
    "\n\n\n"


aHeader : String
aHeader =
    "module A exposing (..)\n\nimport B"


withoutLastBreak : String -> String
withoutLastBreak text_ =
    if String.endsWith "\n" text_ then
        String.dropRight 1 text_

    else
        text_


printsBack : String -> Bool
printsBack text_ =
    Maybe.map Rules.ToSource.print (parse text_) == Just text_


parse : String -> Maybe Rules.Ast.NewModule
parse text_ =
    Rules.FromSource.parse text_ |> Result.toMaybe |> Maybe.map Rules.Ast.uncheckModule


{-| Tells a module's texts apart (not against someone who wants them mistaken).
-}
hashOf : String -> Int
hashOf text_ =
    -- Below 2^53 at every step, so it is the same number in JavaScript.
    String.foldl (\char hash -> modBy 68719476731 (hash * 131 + Char.toCode char)) 7 text_
