module Rules.ToSource exposing (print)

{-| Prints the code rules' tree (Rules.Ast) as elm-format would, by making eco's source tree
from it for eco's port of elm-format's printer (Common.Format).

That printer lays something out over several lines when its region is on several rows, so
the regions made here are only that: a node on one line ends on the row it starts on, and one
over several ends on the next.

-}

import Common.Format
import Compiler.Core.Annotation
import Compiler.Core.Snippet
import Compiler.IR.Source
import Compiler.IR.Source.Shader
import Compiler.Parse.Declaration
import Data.Map
import Rules.Ast


print : Rules.Ast.Module region info -> String
print module_ =
    let
        texts : List String
        texts =
            List.filterMap unparsedText module_.declarations
    in
    Common.Format.render
        { initialComments = module_.frame.initialComments
        , header = module_.frame.header
        , imports = ( module_.frame.headerComments, List.map fromImport module_.imports )
        , infixes = []
        , decls = List.map fromDeclaration module_.declarations
        }
        |> (\printed -> List.foldl (\text soFar -> replaceFirst unparsedPlace text soFar) printed texts)


{-| The text of a declaration that is only that.
-}
unparsedText : Rules.Ast.Declaration region info -> Maybe String
unparsedText declaration =
    case declaration of
        Rules.Ast.UnparsedDeclaration data ->
            Just data.text

        Rules.Ast.ValueDeclaration _ ->
            Nothing

        Rules.Ast.CustomTypeDeclaration _ ->
            Nothing

        Rules.Ast.AliasDeclaration _ ->
            Nothing

        Rules.Ast.PortDeclaration _ ->
            Nothing


{-| What is printed for each of those first, for its text to go in the place of, as the
formatter would lay the text out.
-}
unparsedPlace : String
unparsedPlace =
    unparsedPlaceName ++ " =\n    ()"


unparsedPlaceName : String
unparsedPlaceName =
    "declarationThatIsOnlyText"


replaceFirst : String -> String -> String -> String
replaceFirst old new text =
    case String.indexes old text of
        index :: _ ->
            String.left index text ++ new ++ String.dropLeft (index + String.length old) text

        [] ->
            text


at : a -> Compiler.Core.Annotation.Located a
at =
    Compiler.Core.Annotation.At Compiler.Core.Annotation.zero


regionAt : Int -> Rules.Ast.Layout -> Compiler.Core.Annotation.Region
regionAt row layout =
    Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position row 0)
        (Compiler.Core.Annotation.Position
            (case layout of
                Rules.Ast.OneLine ->
                    row

                Rules.Ast.MultiLine ->
                    row + 1
            )
            0
        )


fromImport : Rules.Ast.Import region -> Compiler.IR.Source.C1 Compiler.IR.Source.Import
fromImport import_ =
    ( import_.comments
    , Compiler.IR.Source.Import ( [], at import_.moduleName )
        (Maybe.map (\alias_ -> ( ( [], [] ), alias_ )) import_.alias_)
        ( ( [], [] )
        , case import_.exposing_ of
            Rules.Ast.ExposingAll ->
                Compiler.IR.Source.Open [] []

            Rules.Ast.ExposingOnly layout items ->
                Compiler.IR.Source.Explicit
                    (Compiler.Core.Annotation.At (regionAt 0 layout)
                        (List.map
                            (\item ->
                                ( ( [], [] )
                                , case item of
                                    Rules.Ast.ExposedValue name ->
                                        Compiler.IR.Source.Lower (at name)

                                    Rules.Ast.ExposedType name ->
                                        Compiler.IR.Source.Upper (at name) ( [], Compiler.IR.Source.Private )

                                    Rules.Ast.ExposedTypeWithVariants name ->
                                        Compiler.IR.Source.Upper
                                            (at name)
                                            ( [], Compiler.IR.Source.Public Compiler.Core.Annotation.zero )

                                    Rules.Ast.ExposedOperator name ->
                                        Compiler.IR.Source.Operator Compiler.Core.Annotation.zero name
                                )
                            )
                            items
                        )
                    )
        )
    )



-- COMMENTS


{-| The places for comments eco's tree has: before a node (`Src.C1`), or before and after it
(`Src.C2`, `Src.C2Eol`), or none, where parentheses hold them.
-}
comments1 : Rules.Ast.Comments -> Compiler.IR.Source.FComments
comments1 comments =
    comments.before ++ comments.after ++ endOfLine comments


{-| The end of line comment, for a place that has no room for one.
-}
endOfLine : Rules.Ast.Comments -> Compiler.IR.Source.FComments
endOfLine comments =
    case comments.endOfLine of
        Just text ->
            [ Compiler.IR.Source.LineComment text ]

        Nothing ->
            []


comments2 : Rules.Ast.Comments -> ( Compiler.IR.Source.FComments, Compiler.IR.Source.FComments )
comments2 comments =
    ( comments.before, comments.after ++ endOfLine comments )


commentsEol : Rules.Ast.Comments -> ( Compiler.IR.Source.FComments, Compiler.IR.Source.FComments, Maybe String )
commentsEol comments =
    ( comments.before, comments.after, comments.endOfLine )



-- DECLARATIONS


fromDeclaration : Rules.Ast.Declaration region info -> Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl
fromDeclaration declaration =
    let
        docs : Maybe String -> Maybe Compiler.IR.Source.Comment
        docs =
            Maybe.map
                (\text ->
                    Compiler.IR.Source.Comment
                        (Compiler.Core.Snippet.Snippet
                            { fptr = text, offset = 0, length = String.length text, offRow = 1, offCol = 1 }
                        )
                )

        variables :
            List { comments : List Compiler.IR.Source.FComment, name : String }
            -> List (Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String))
        variables =
            List.map (\variable -> ( variable.comments, at variable.name ))
    in
    case declaration of
        Rules.Ast.ValueDeclaration data ->
            ( comments2 data.comments
            , Compiler.Parse.Declaration.Value (docs data.docs)
                (at
                    (Compiler.IR.Source.Value
                        { comments = data.docComments
                        , name = ( data.definition.nameComments, at data.definition.name )
                        , args = List.map pattern1 data.definition.arguments
                        , body = expr1 0 data.definition.body
                        , tipe = fromDefinitionAnnotation data.definition
                        }
                    )
                )
            )

        Rules.Ast.CustomTypeDeclaration data ->
            let
                constructors :
                    List
                        (Compiler.IR.Source.C2Eol
                            ( Compiler.Core.Annotation.Located String
                            , List (Compiler.IR.Source.C1 Compiler.IR.Source.Type)
                            )
                        )
                constructors =
                    List.map
                        (\constructor ->
                            ( commentsEol constructor.comments
                            , ( at constructor.name, List.map (annotation1 0) constructor.arguments )
                            )
                        )
                        data.constructors
            in
            ( comments2 data.comments
            , case constructors of
                first :: rest ->
                    Compiler.Parse.Declaration.Union (docs data.docs)
                        (at
                            (Compiler.IR.Source.Union
                                ( comments2 data.nameComments, at data.name )
                                (variables data.variables)
                                first
                                rest
                            )
                        )

                [] ->
                    -- Elm has no such type, so this prints something that doesn't parse, and
                    -- the fix that made it is reported (Rules.Run).
                    Compiler.Parse.Declaration.BadSyntax (at ("type " ++ data.name))
            )

        Rules.Ast.AliasDeclaration data ->
            ( comments2 data.comments
            , Compiler.Parse.Declaration.Alias (docs data.docs)
                (at
                    (Compiler.IR.Source.Alias
                        { comments = data.aliasComments
                        , name = ( comments2 data.nameComments, at data.name )
                        , args = variables data.variables
                        , tipe = annotation1 0 data.tipe
                        }
                    )
                )
            )

        Rules.Ast.PortDeclaration data ->
            ( comments2 data.comments
            , Compiler.Parse.Declaration.Port (docs data.docs)
                (Compiler.IR.Source.Port
                    data.typeComments
                    ( comments2 data.nameComments, at data.name )
                    (annotation0 0 data.tipe)
                )
            )

        Rules.Ast.UnparsedDeclaration data ->
            ( comments2 data.comments
            , Compiler.Parse.Declaration.Value Nothing
                (at
                    (Compiler.IR.Source.Value
                        { comments = []
                        , name = ( [], at unparsedPlaceName )
                        , args = []
                        , body = ( [], at Compiler.IR.Source.Unit )
                        , tipe = Nothing
                        }
                    )
                )
            )


fromDefinitionAnnotation :
    Rules.Ast.Definition region info
    -> Maybe (Compiler.IR.Source.C1 (Compiler.IR.Source.C2 Compiler.IR.Source.Type))
fromDefinitionAnnotation definition =
    Maybe.map
        (\annotation ->
            let
                (Rules.Ast.Annotation data) =
                    annotation.tipe
            in
            ( annotation.comments, ( comments2 data.comments, fromAnnotation 0 0 annotation.tipe ) )
        )
        definition.annotation



-- EXPRESSIONS


expr0 : Int -> Rules.Ast.Expr region info -> Compiler.IR.Source.Expr
expr0 row ((Rules.Ast.Expr data) as expr) =
    if data.comments == Rules.Ast.noComments then
        fromExpr row expr

    else
        let
            ((Compiler.Core.Annotation.At region _) as inner) =
                fromExpr row expr
        in
        Compiler.Core.Annotation.At region (Compiler.IR.Source.Parens ( comments2 data.comments, inner ))


expr1 : Int -> Rules.Ast.Expr region info -> Compiler.IR.Source.C1 Compiler.IR.Source.Expr
expr1 row ((Rules.Ast.Expr data) as expr) =
    ( comments1 data.comments, fromExpr row expr )


expr2 : Int -> Rules.Ast.Expr region info -> Compiler.IR.Source.C2 Compiler.IR.Source.Expr
expr2 row ((Rules.Ast.Expr data) as expr) =
    ( comments2 data.comments, fromExpr row expr )


exprEol : Int -> Rules.Ast.Expr region info -> Compiler.IR.Source.C2Eol Compiler.IR.Source.Expr
exprEol row ((Rules.Ast.Expr data) as expr) =
    ( commentsEol data.comments, fromExpr row expr )


{-| A record field's value starts on the row below its name when they are on separate lines.
-}
fieldRow : Rules.Ast.Layout -> Int
fieldRow layout =
    case layout of
        Rules.Ast.OneLine ->
            0

        Rules.Ast.MultiLine ->
            1


field :
    Rules.Ast.Field region info
    ->
        Compiler.IR.Source.C2Eol
            ( Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String)
            , Compiler.IR.Source.C1 Compiler.IR.Source.Expr
            )
field data =
    ( commentsEol data.comments
    , ( ( data.nameComments, Compiler.Core.Annotation.At (regionAt 0 Rules.Ast.OneLine) data.name )
      , expr1 (fieldRow data.layout) data.value
      )
    )


{-| Whether a name starts with a capital letter: a constructor's.
-}
varType : String -> Compiler.IR.Source.VarType
varType name =
    case String.uncons name of
        Just ( first, _ ) ->
            if Char.toUpper first == first && Char.toLower first /= first then
                Compiler.IR.Source.CapVar

            else
                Compiler.IR.Source.LowVar

        Nothing ->
            Compiler.IR.Source.LowVar


{-| The expression, starting on `row`, without its comments.
-}
fromExpr : Int -> Rules.Ast.Expr region info -> Compiler.IR.Source.Expr
fromExpr row (Rules.Ast.Expr data) =
    let
        node : Rules.Ast.Layout -> Compiler.IR.Source.Expr_ -> Compiler.IR.Source.Expr
        node layout expr =
            Compiler.Core.Annotation.At (regionAt row layout) expr
    in
    case data.node of
        Rules.Ast.CharLiteral text ->
            node Rules.Ast.OneLine (Compiler.IR.Source.Chr text)

        Rules.Ast.StringLiteral { text, tripleQuoted } ->
            node Rules.Ast.OneLine (Compiler.IR.Source.Str text tripleQuoted)

        Rules.Ast.IntLiteral number text ->
            node Rules.Ast.OneLine (Compiler.IR.Source.Int number text)

        Rules.Ast.FloatLiteral number text ->
            node Rules.Ast.OneLine (Compiler.IR.Source.Float number text)

        Rules.Ast.Name { qualifier, name } ->
            node Rules.Ast.OneLine
                (if qualifier == "" then
                    Compiler.IR.Source.Var (varType name) name

                 else
                    Compiler.IR.Source.VarQual (varType name) qualifier name
                )

        Rules.Ast.OperatorFunction operator ->
            node Rules.Ast.OneLine (Compiler.IR.Source.Op operator)

        Rules.Ast.Negate inner ->
            node Rules.Ast.OneLine (Compiler.IR.Source.Negate (expr0 row inner))

        Rules.Ast.Operators layout first rest ->
            case operands (expr0 row first) rest of
                ( firstPart :: parts, last ) ->
                    node layout (Compiler.IR.Source.Binops firstPart parts last)

                ( [], only ) ->
                    only

        Rules.Ast.Lambda layout arguments body ->
            node layout (Compiler.IR.Source.Lambda ( [], List.map pattern1 arguments ) (expr1 row body))

        Rules.Ast.Call layout function arguments ->
            let
                ( ownLayout, argumentRow ) =
                    case layout of
                        Rules.Ast.AllOnOneLine ->
                            ( Rules.Ast.OneLine, row )

                        Rules.Ast.FirstOnFunctionLine ->
                            ( Rules.Ast.MultiLine, row )

                        Rules.Ast.AllBelow ->
                            ( Rules.Ast.MultiLine, row + 1 )
            in
            case List.map (expr1 argumentRow) arguments of
                first :: rest ->
                    node ownLayout (Compiler.IR.Source.Call (expr0 row function) first rest)

                [] ->
                    expr0 row function

        Rules.Ast.If first elseIfs else_ ->
            node Rules.Ast.MultiLine
                (Compiler.IR.Source.If ( [], ( expr2 row first.condition, expr2 row first.then_ ) )
                    (List.map
                        (\elseIf -> ( elseIf.comments, ( expr2 row elseIf.condition, expr2 row elseIf.then_ ) ))
                        elseIfs
                    )
                    (expr1 row else_)
                )

        Rules.Ast.Let definitions body ->
            let
                ( bodyComments, bodyExpr ) =
                    expr1 row body
            in
            node Rules.Ast.MultiLine (Compiler.IR.Source.Let (List.map fromLet definitions) bodyComments bodyExpr)

        Rules.Ast.Case layout subject branches ->
            node Rules.Ast.MultiLine
                (Compiler.IR.Source.Case (Compiler.IR.Source.ForceMultiline (layout == Rules.Ast.MultiLine))
                    (expr2 row subject)
                    (List.map (\branch -> ( pattern2 branch.pattern, expr1 row branch.body )) branches)
                )

        Rules.Ast.Accessor name ->
            node Rules.Ast.OneLine (Compiler.IR.Source.Accessor name)

        Rules.Ast.Access record { name } ->
            node Rules.Ast.OneLine (Compiler.IR.Source.Access (expr0 row record) (at name))

        Rules.Ast.RecordUpdate layout record fields after ->
            case List.map field fields of
                first :: rest ->
                    node layout (Compiler.IR.Source.Update (expr2 row record) ( after, ( first, rest ) ))

                [] ->
                    expr0 row record

        Rules.Ast.RecordLiteral layout fields after ->
            node layout (Compiler.IR.Source.Record ( after, List.map field fields ))

        Rules.Ast.ListLiteral layout items after ->
            node layout (Compiler.IR.Source.List (List.map (exprEol row) items) after)

        Rules.Ast.Unit ->
            node Rules.Ast.OneLine Compiler.IR.Source.Unit

        Rules.Ast.Tuple layout first second rest ->
            node layout (Compiler.IR.Source.Tuple (expr2 row first) (expr2 row second) (List.map (expr2 row) rest))

        Rules.Ast.Shader source ->
            node
                Rules.Ast.OneLine
                (Compiler.IR.Source.Shader
                    source
                    (Compiler.IR.Source.Shader.Types Data.Map.empty Data.Map.empty Data.Map.empty)
                )

        Rules.Ast.UnparsedExpr text ->
            node Rules.Ast.OneLine (Compiler.IR.Source.BadSyntax text)


{-| Each operand but the last with the operator after it, as eco's tree has them.
-}
operands :
    Compiler.IR.Source.Expr
    -> List { region : region, operator : String, right : Rules.Ast.Expr region info }
    ->
        ( List ( Compiler.IR.Source.Expr, Compiler.IR.Source.C2 (Compiler.Core.Annotation.Located String) )
        , Compiler.IR.Source.Expr
        )
operands first rest =
    case rest of
        [] ->
            ( [], first )

        { operator, right } :: after ->
            let
                (Rules.Ast.Expr rightData) =
                    right
            in
            operands (fromExpr 0 right) after
                |> Tuple.mapFirst (\parts -> ( first, ( comments2 rightData.comments, at operator ) ) :: parts)


fromLet :
    Rules.Ast.LetDefinition region info
    -> Compiler.IR.Source.C2 (Compiler.Core.Annotation.Located Compiler.IR.Source.Def)
fromLet letDefinition =
    case letDefinition of
        Rules.Ast.LetDefinition { comments, definition } ->
            ( comments2 comments
            , at
                (Compiler.IR.Source.Define (at definition.name)
                    (List.map pattern1 definition.arguments)
                    -- Not `let ( bodyComments, body ) = expr1 0 definition.body`: eco 8a6c82a compiles this
                    -- group of functions wrongly with it, and the program crashes (natively only).
                    (expr1 0 definition.body
                        |> Tuple.mapFirst (\bodyComments -> definition.nameComments ++ bodyComments)
                    )
                    (fromDefinitionAnnotation definition)
                )
            )

        Rules.Ast.LetDestructuring { comments, pattern, body } ->
            ( comments2 comments, at (Compiler.IR.Source.Destruct (pattern0 pattern) (expr1 0 body)) )

        Rules.Ast.UnparsedLet { comments, text } ->
            ( comments2 comments, at (Compiler.IR.Source.BadDefinition text) )



-- PATTERNS


pattern0 : Rules.Ast.Pattern region info -> Compiler.IR.Source.Pattern
pattern0 ((Rules.Ast.Pattern data) as pattern) =
    if data.comments == Rules.Ast.noComments then
        fromPattern pattern

    else
        at (Compiler.IR.Source.PParens ( comments2 data.comments, fromPattern pattern ))


pattern1 : Rules.Ast.Pattern region info -> Compiler.IR.Source.C1 Compiler.IR.Source.Pattern
pattern1 ((Rules.Ast.Pattern data) as pattern) =
    ( comments1 data.comments, fromPattern pattern )


pattern2 : Rules.Ast.Pattern region info -> Compiler.IR.Source.C2 Compiler.IR.Source.Pattern
pattern2 ((Rules.Ast.Pattern data) as pattern) =
    ( comments2 data.comments, fromPattern pattern )


fromPattern : Rules.Ast.Pattern region info -> Compiler.IR.Source.Pattern
fromPattern (Rules.Ast.Pattern data) =
    at
        (case data.node of
            Rules.Ast.AnythingPattern ->
                Compiler.IR.Source.PAnything ""

            Rules.Ast.VariablePattern name ->
                Compiler.IR.Source.PVar name

            Rules.Ast.RecordPattern fields after ->
                Compiler.IR.Source.PRecord
                    ( after, List.map (\{ comments, name } -> ( comments2 comments, at name )) fields )

            Rules.Ast.AsPattern inner { comments, name } ->
                Compiler.IR.Source.PAlias (pattern1 inner) ( comments1 comments, at name )

            Rules.Ast.UnitPattern inside ->
                Compiler.IR.Source.PUnit inside

            Rules.Ast.TuplePattern first second rest ->
                Compiler.IR.Source.PTuple (pattern2 first) (pattern2 second) (List.map pattern2 rest)

            Rules.Ast.ConstructorPattern { qualifier, name } arguments ->
                if qualifier == "" then
                    Compiler.IR.Source.PCtor Compiler.Core.Annotation.zero name (List.map pattern1 arguments)

                else
                    Compiler.IR.Source.PCtorQual
                        Compiler.Core.Annotation.zero
                        qualifier
                        name
                        (List.map pattern1 arguments)

            Rules.Ast.ListPattern items after ->
                Compiler.IR.Source.PList ( after, List.map pattern2 items )

            Rules.Ast.ConsPattern first ((Rules.Ast.Pattern restData) as rest) ->
                Compiler.IR.Source.PCons ( Nothing, pattern0 first ) ( commentsEol restData.comments, fromPattern rest )

            Rules.Ast.CharPattern text ->
                Compiler.IR.Source.PChr text

            Rules.Ast.StringPattern { text, tripleQuoted } ->
                Compiler.IR.Source.PStr text tripleQuoted

            Rules.Ast.IntPattern number text ->
                Compiler.IR.Source.PInt number text

            Rules.Ast.UnparsedPattern text ->
                Compiler.IR.Source.PBadSyntax text
        )



-- TYPES


annotation0 : Int -> Rules.Ast.Annotation region info -> Compiler.IR.Source.Type
annotation0 row ((Rules.Ast.Annotation data) as annotation) =
    if data.comments == Rules.Ast.noComments then
        fromAnnotation row 0 annotation

    else
        at (Compiler.IR.Source.TParens ( comments2 data.comments, fromAnnotation row 0 annotation ))


annotation1 : Int -> Rules.Ast.Annotation region info -> Compiler.IR.Source.C1 Compiler.IR.Source.Type
annotation1 row ((Rules.Ast.Annotation data) as annotation) =
    ( comments1 data.comments, fromAnnotation row 0 annotation )


annotationEol : Int -> Int -> Rules.Ast.Annotation region info -> Compiler.IR.Source.C2Eol Compiler.IR.Source.Type
annotationEol row column ((Rules.Ast.Annotation data) as annotation) =
    ( commentsEol data.comments, fromAnnotation row column annotation )


{-| The type, starting on `row`, without its comments. eco's printer takes a function type that
ends where the one it is the result of ends as part of it, and gives any other parentheses, so
one that needs them is given another `column` to end at.
-}
fromAnnotation : Int -> Int -> Rules.Ast.Annotation region info -> Compiler.IR.Source.Type
fromAnnotation row column (Rules.Ast.Annotation data) =
    let
        region : Rules.Ast.Layout -> Compiler.Core.Annotation.Region
        region layout =
            let
                (Compiler.Core.Annotation.Region start (Compiler.Core.Annotation.Position endRow _)) =
                    regionAt row layout
            in
            Compiler.Core.Annotation.Region start (Compiler.Core.Annotation.Position endRow column)

        typeField :
            Rules.Ast.TypeField region info
            ->
                Compiler.IR.Source.C2Eol
                    ( Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String)
                    , Compiler.IR.Source.C1 Compiler.IR.Source.Type
                    )
        typeField typeFieldData =
            ( commentsEol typeFieldData.comments
            , ( ( typeFieldData.nameComments
                , Compiler.Core.Annotation.At (regionAt 0 Rules.Ast.OneLine) typeFieldData.name
                )
              , annotation1 (fieldRow typeFieldData.layout) typeFieldData.tipe
              )
            )
    in
    case data.node of
        Rules.Ast.FunctionType layout first rest ->
            fromFunction (region layout) (column + 1) first rest

        Rules.Ast.TypeVariable name ->
            Compiler.Core.Annotation.At (region Rules.Ast.OneLine) (Compiler.IR.Source.TVar name)

        Rules.Ast.NamedType layout { qualifier, name } arguments ->
            Compiler.Core.Annotation.At (region layout)
                (if qualifier == "" then
                    Compiler.IR.Source.TType Compiler.Core.Annotation.zero name (List.map (annotation1 row) arguments)

                 else
                    Compiler.IR.Source.TTypeQual
                        Compiler.Core.Annotation.zero
                        qualifier
                        name
                        (List.map (annotation1 row) arguments)
                )

        Rules.Ast.RecordType layout fields after ->
            Compiler.Core.Annotation.At (region layout) (Compiler.IR.Source.TRecord (List.map typeField fields) after)

        Rules.Ast.ExtensibleRecordType layout extended fields after ->
            case List.map typeField fields of
                first :: rest ->
                    Compiler.Core.Annotation.At
                        (region layout)
                        (Compiler.IR.Source.TRecordExt
                            ( comments2 extended.comments, at extended.name )
                            first
                            rest
                            after
                        )

                [] ->
                    Compiler.Core.Annotation.At (region layout) (Compiler.IR.Source.TVar extended.name)

        Rules.Ast.UnitType ->
            Compiler.Core.Annotation.At (region Rules.Ast.OneLine) Compiler.IR.Source.TUnit

        Rules.Ast.TupleType layout first second rest ->
            Compiler.Core.Annotation.At (region layout)
                (Compiler.IR.Source.TTuple
                    (annotationEol row 0 first)
                    (annotationEol row 0 second)
                    (List.map (annotationEol row 0) rest)
                )


fromFunction :
    Compiler.Core.Annotation.Region
    -> Int
    -> Rules.Ast.Annotation region info
    -> List (Rules.Ast.Annotation region info)
    -> Compiler.IR.Source.Type
fromFunction region innerColumn first rest =
    case rest of
        [] ->
            annotation0 0 first

        [ result ] ->
            Compiler.Core.Annotation.At
                region
                (Compiler.IR.Source.TLambda ( Nothing, annotation0 0 first ) (annotationEol 0 innerColumn result))

        ((Rules.Ast.Annotation nextData) as next) :: after ->
            Compiler.Core.Annotation.At region
                (Compiler.IR.Source.TLambda ( Nothing, annotation0 0 first )
                    ( commentsEol nextData.comments
                    , fromFunction region innerColumn (withoutComments next) after
                    )
                )


withoutComments : Rules.Ast.Annotation region info -> Rules.Ast.Annotation region info
withoutComments (Rules.Ast.Annotation data) =
    Rules.Ast.Annotation { data | comments = Rules.Ast.noComments }
