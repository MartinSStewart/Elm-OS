module Rules.FromSource exposing (ExprKind(..), Infos, PatternKind(..), convert, parse, projectType)

{-| Makes the code rules' tree (Rules.Ast) from eco's source tree.
-}

import Array exposing (Array)
import Compiler.Core.Annotation
import Compiler.Core.Snippet
import Compiler.IR.Canonical
import Compiler.IR.Source
import Compiler.Lexer.Primitives
import Compiler.Parse.Declaration
import Compiler.Parse.Error
import Compiler.Parse.Module
import Dict
import Rules.Ast


{-| What gives a node its `info`: from its kind and region, or, for a type, from what
`resolve` makes of the whole annotation (its part of it, for the types inside).
-}
type alias Infos info =
    { expr : ExprKind -> Compiler.Core.Annotation.Region -> info
    , pattern : PatternKind -> Compiler.Core.Annotation.Region -> info
    , annotation : Maybe (Compiler.IR.Canonical.Type String) -> info
    , resolve : Compiler.IR.Source.Type -> Maybe (Compiler.IR.Canonical.Type String)
    }


{-| Two nodes can have the same region (`x` in `x`, a record's field and its name), but not two
of the same kind: an expression inside one of the same kind is smaller than it.
-}
type ExprKind
    = CharKind
    | StringKind
    | IntKind
    | FloatKind
    | NameKind
    | OperatorFunctionKind
    | NegateKind
    | OperatorsKind
    | LambdaKind
    | CallKind
    | IfKind
    | LetKind
    | CaseKind
    | AccessorKind
    | AccessKind
    | UpdateKind
    | RecordKind
    | ListKind
    | UnitKind
    | TupleKind
    | ShaderKind
    | UnparsedKind


type PatternKind
    = AnythingPatternKind
    | VariablePatternKind
    | RecordPatternKind
    | AsPatternKind
    | UnitPatternKind
    | TuplePatternKind
    | ConstructorPatternKind
    | ListPatternKind
    | ConsPatternKind
    | CharPatternKind
    | StringPatternKind
    | IntPatternKind
    | UnparsedPatternKind


type alias Context info =
    { infos : Infos info, inside : Array Int }


projectType : Compiler.Parse.Module.ProjectType
projectType =
    Compiler.Parse.Module.Application


{-| `text` (in one piece: Formatter.flat) as a tree without types.
-}
parse : String -> Result Compiler.Parse.Error.Module Rules.Ast.ParsedModule
parse text =
    Compiler.Lexer.Primitives.fromByteStringWithRows
        (Compiler.Parse.Module.chompModule projectType)
        Compiler.Parse.Error.ModuleBadEnd
        text
        |> Result.map
            (convert { expr = \_ _ -> (), pattern = \_ _ -> (), annotation = \_ -> (), resolve = \_ -> Nothing } text)


{-| The module parsed from `text`, with its regions on the text's own rows
(Compiler.Lexer.Primitives.fromByteStringWithRows).
-}
convert : Infos info -> String -> Compiler.Parse.Module.Module -> Rules.Ast.Module Rules.Ast.Region info
convert infos text module_ =
    let
        context : Context info
        context =
            { infos = infos, inside = breaksInsideTokens text }

        ( headerComments, imports ) =
            module_.imports
    in
    { name =
        case module_.header of
            Just header ->
                Compiler.Core.Annotation.toValue (Compiler.IR.Source.c2Value header.name)

            Nothing ->
                "Main"
    , frame = { initialComments = module_.initialComments, header = module_.header, headerComments = headerComments }
    , imports = List.filterMap (convertImport context) imports
    , declarations = List.map (convertDeclaration context) module_.decls
    }


{-| For each row (from 0), how many line breaks before it are inside a `"""` string or a block
comment. elm-format doesn't count those when it looks at whether something is on one line.
-}
breaksInsideTokens : String -> Array Int
breaksInsideTokens text =
    scan InCode (String.toList text) 0 [ 0, 0 ]
        |> List.reverse
        |> Array.fromList


type Scan
    = InCode
    | InString
    | InLongString
    | InChar
    | InLineComment
    | InBlockComment Int


scan : Scan -> List Char -> Int -> List Int -> List Int
scan state chars inside rows =
    case chars of
        [] ->
            rows

        '\n' :: rest ->
            case state of
                InLongString ->
                    scan state rest (inside + 1) ((inside + 1) :: rows)

                InBlockComment _ ->
                    scan state rest (inside + 1) ((inside + 1) :: rows)

                _ ->
                    scan InCode rest inside (inside :: rows)

        char :: rest ->
            case state of
                InCode ->
                    case chars of
                        '"' :: '"' :: '"' :: after ->
                            scan InLongString after inside rows

                        '"' :: after ->
                            scan InString after inside rows

                        '\'' :: '\\' :: _ :: after ->
                            scan InChar after inside rows

                        '\'' :: _ :: '\'' :: after ->
                            scan InCode after inside rows

                        '-' :: '-' :: after ->
                            scan InLineComment after inside rows

                        '{' :: '-' :: after ->
                            scan (InBlockComment 1) after inside rows

                        _ ->
                            scan InCode rest inside rows

                InString ->
                    case char of
                        '\\' ->
                            scan InString (List.drop 1 rest) inside rows

                        '"' ->
                            scan InCode rest inside rows

                        _ ->
                            scan InString rest inside rows

                InLongString ->
                    case chars of
                        '\\' :: '"' :: after ->
                            scan InLongString after inside rows

                        '\\' :: '\\' :: after ->
                            scan InLongString after inside rows

                        '"' :: '"' :: '"' :: after ->
                            scan InCode after inside rows

                        _ ->
                            scan InLongString rest inside rows

                InChar ->
                    -- after its escape
                    if char == '\'' then
                        scan InCode rest inside rows

                    else
                        scan InChar rest inside rows

                InLineComment ->
                    scan InLineComment rest inside rows

                InBlockComment depth ->
                    case chars of
                        '{' :: '-' :: after ->
                            scan (InBlockComment (depth + 1)) after inside rows

                        '-' :: '}' :: after ->
                            if depth == 1 then
                                scan InCode after inside rows

                            else
                                scan (InBlockComment (depth - 1)) after inside rows

                        _ ->
                            scan (InBlockComment depth) rest inside rows


layoutRow : Context info -> Compiler.Core.Annotation.Position -> Int
layoutRow context (Compiler.Core.Annotation.Position row _) =
    row - Maybe.withDefault 0 (Array.get row context.inside)


layout : Context info -> Compiler.Core.Annotation.Region -> Rules.Ast.Layout
layout context (Compiler.Core.Annotation.Region start end) =
    if layoutRow context start == layoutRow context end then
        Rules.Ast.OneLine

    else
        Rules.Ast.MultiLine


region_ : Compiler.Core.Annotation.Region -> Rules.Ast.Region
region_ (Compiler.Core.Annotation.Region (Compiler.Core.Annotation.Position startRow startColumn) (Compiler.Core.Annotation.Position endRow endColumn)) =
    { start = { row = startRow, column = startColumn }, end = { row = endRow, column = endColumn } }


convertImport :
    Context info
    -> Compiler.IR.Source.C1 Compiler.IR.Source.Import
    -> Maybe (Rules.Ast.Import Rules.Ast.Region)
convertImport context ( before, Compiler.IR.Source.Import ( nameComments, Compiler.Core.Annotation.At region name ) alias_ ( ( beforeExposing, afterExposing ), exposing_ ) ) =
    if region == Compiler.Core.Annotation.zero then
        -- One of the default imports, which the parser adds.
        Nothing

    else
        let
            ( aliasComments, aliasName ) =
                case alias_ of
                    Just ( ( beforeAlias, afterAlias ), written ) ->
                        ( beforeAlias ++ afterAlias, Just written )

                    Nothing ->
                        ( [], Nothing )

            ( exposingComments, exposed ) =
                convertExposing context exposing_
        in
        Just
            { region = region_ region
            , comments = before ++ nameComments ++ aliasComments ++ beforeExposing ++ afterExposing ++ exposingComments
            , moduleName = name
            , alias_ = aliasName
            , exposing_ = exposed
            }


convertExposing :
    Context info
    -> Compiler.IR.Source.Exposing
    -> ( List Compiler.IR.Source.FComment, Rules.Ast.Exposing )
convertExposing context exposing_ =
    case exposing_ of
        Compiler.IR.Source.Open before after ->
            ( before ++ after, Rules.Ast.ExposingAll )

        Compiler.IR.Source.Explicit (Compiler.Core.Annotation.At region items) ->
            ( List.concatMap
                (\( ( before, after ), item ) ->
                    before
                        ++ after
                        ++ (case item of
                                Compiler.IR.Source.Upper _ ( comments, _ ) ->
                                    comments

                                Compiler.IR.Source.Lower _ ->
                                    []

                                Compiler.IR.Source.Operator _ _ ->
                                    []
                           )
                )
                items
            , Rules.Ast.ExposingOnly (layout context region)
                (List.map
                    (\( _, item ) ->
                        case item of
                            Compiler.IR.Source.Lower (Compiler.Core.Annotation.At _ name) ->
                                Rules.Ast.ExposedValue name

                            Compiler.IR.Source.Upper (Compiler.Core.Annotation.At _ name) ( _, Compiler.IR.Source.Public _ ) ->
                                Rules.Ast.ExposedTypeWithVariants name

                            Compiler.IR.Source.Upper (Compiler.Core.Annotation.At _ name) ( _, Compiler.IR.Source.Private ) ->
                                Rules.Ast.ExposedType name

                            Compiler.IR.Source.Operator _ name ->
                                Rules.Ast.ExposedOperator name
                    )
                    items
                )
            )



-- DECLARATIONS


comments2 : ( Compiler.IR.Source.FComments, Compiler.IR.Source.FComments ) -> Rules.Ast.Comments
comments2 ( before, after ) =
    { before = before, after = after, endOfLine = Nothing }


commentsEol : ( Compiler.IR.Source.FComments, Compiler.IR.Source.FComments, Maybe String ) -> Rules.Ast.Comments
commentsEol ( before, after, eol ) =
    { before = before, after = after, endOfLine = eol }


commentsBefore : Compiler.IR.Source.FComments -> Rules.Ast.Comments
commentsBefore before =
    { before = before, after = [], endOfLine = Nothing }


convertDeclaration :
    Context info
    -> Compiler.IR.Source.C2 Compiler.Parse.Declaration.Decl
    -> Rules.Ast.Declaration Rules.Ast.Region info
convertDeclaration context ( declarationComments, declaration ) =
    let
        comments : Rules.Ast.Comments
        comments =
            comments2 declarationComments

        docsText : Maybe Compiler.IR.Source.Comment -> Maybe String
        docsText =
            Maybe.map
                (\(Compiler.IR.Source.Comment (Compiler.Core.Snippet.Snippet { fptr, offset, length })) ->
                    String.slice offset (offset + length) fptr
                )

        variables :
            List (Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String))
            -> List { comments : List Compiler.IR.Source.FComment, name : String }
        variables =
            List.map (\( before, Compiler.Core.Annotation.At _ name ) -> { comments = before, name = name })
    in
    case declaration of
        Compiler.Parse.Declaration.Value docs (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Value data)) ->
            let
                ( nameComments, Compiler.Core.Annotation.At nameRegion name ) =
                    data.name
            in
            Rules.Ast.ValueDeclaration
                { comments = comments
                , docs = docsText docs
                , docComments = data.comments
                , definition = convertDefinition context nameRegion name nameComments data.args data.body data.tipe
                }

        Compiler.Parse.Declaration.Union docs (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Union ( nameComments, Compiler.Core.Annotation.At nameRegion name ) parameters first rest)) ->
            Rules.Ast.CustomTypeDeclaration
                { region = region_ nameRegion
                , comments = comments
                , docs = docsText docs
                , name = name
                , nameComments = comments2 nameComments
                , variables = variables parameters
                , constructors =
                    List.map
                        (\( constructorComments, ( Compiler.Core.Annotation.At constructorRegion constructor, arguments ) ) ->
                            { region = region_ constructorRegion
                            , comments = commentsEol constructorComments
                            , name = constructor
                            , arguments = List.map (rootAnnotation1 context) arguments
                            }
                        )
                        (first :: rest)
                }

        Compiler.Parse.Declaration.Alias docs (Compiler.Core.Annotation.At _ (Compiler.IR.Source.Alias data)) ->
            let
                ( nameComments, Compiler.Core.Annotation.At nameRegion name ) =
                    data.name
            in
            Rules.Ast.AliasDeclaration
                { region = region_ nameRegion
                , comments = comments
                , docs = docsText docs
                , aliasComments = data.comments
                , name = name
                , nameComments = comments2 nameComments
                , variables = variables data.args
                , tipe = rootAnnotation1 context data.tipe
                }

        Compiler.Parse.Declaration.Port docs (Compiler.IR.Source.Port typeComments ( nameComments, Compiler.Core.Annotation.At nameRegion name ) tipe) ->
            Rules.Ast.PortDeclaration
                { region = region_ nameRegion
                , comments = comments
                , docs = docsText docs
                , name = name
                , nameComments = comments2 nameComments
                , typeComments = typeComments
                , tipe = rootAnnotation context Rules.Ast.noComments tipe
                }

        Compiler.Parse.Declaration.BadSyntax (Compiler.Core.Annotation.At badRegion text) ->
            Rules.Ast.UnparsedDeclaration { region = region_ badRegion, comments = comments, text = text }


convertDefinition :
    Context info
    -> Compiler.Core.Annotation.Region
    -> String
    -> List Compiler.IR.Source.FComment
    -> List (Compiler.IR.Source.C1 Compiler.IR.Source.Pattern)
    -> Compiler.IR.Source.C1 Compiler.IR.Source.Expr
    -> Maybe (Compiler.IR.Source.C1 (Compiler.IR.Source.C2 Compiler.IR.Source.Type))
    -> Rules.Ast.Definition Rules.Ast.Region info
convertDefinition context nameRegion name nameComments arguments body annotation =
    { region = region_ nameRegion
    , name = name
    , nameComments = nameComments
    , annotation =
        Maybe.map
            (\( comments, ( typeComments, tipe ) ) ->
                { tipe = rootAnnotation context (comments2 typeComments) tipe, comments = comments }
            )
            annotation
    , arguments = List.map (pattern1 context) arguments
    , body = expr1 context body
    }



-- EXPRESSIONS


{-| The comments beside a node, with those inside the parentheses it is in added.
-}
around : Rules.Ast.Comments -> Rules.Ast.Comments -> Rules.Ast.Comments
around outer inner =
    { before = outer.before ++ inner.before
    , after = inner.after ++ outer.after
    , endOfLine =
        case outer.endOfLine of
            Just text ->
                Just text

            Nothing ->
                inner.endOfLine
    }


expr0 : Context info -> Compiler.IR.Source.Expr -> Rules.Ast.Expr Rules.Ast.Region info
expr0 context expr =
    convertExpr context Rules.Ast.noComments expr


expr1 : Context info -> Compiler.IR.Source.C1 Compiler.IR.Source.Expr -> Rules.Ast.Expr Rules.Ast.Region info
expr1 context ( before, expr ) =
    convertExpr context (commentsBefore before) expr


expr2 : Context info -> Compiler.IR.Source.C2 Compiler.IR.Source.Expr -> Rules.Ast.Expr Rules.Ast.Region info
expr2 context ( comments, expr ) =
    convertExpr context (comments2 comments) expr


exprEol : Context info -> Compiler.IR.Source.C2Eol Compiler.IR.Source.Expr -> Rules.Ast.Expr Rules.Ast.Region info
exprEol context ( comments, expr ) =
    convertExpr context (commentsEol comments) expr


{-| Where the type checker has an expression: without its parentheses, and an operator chain from
its first operand to its last without theirs.
-}
checkedRegion : Compiler.IR.Source.Expr -> Compiler.Core.Annotation.Region
checkedRegion (Compiler.Core.Annotation.At region expr) =
    case expr of
        Compiler.IR.Source.Parens ( _, inner ) ->
            checkedRegion inner

        Compiler.IR.Source.Binops ( first, _ ) _ last ->
            Compiler.Core.Annotation.mergeRegions (checkedRegion first) (checkedRegion last)

        _ ->
            region


convertExpr : Context info -> Rules.Ast.Comments -> Compiler.IR.Source.Expr -> Rules.Ast.Expr Rules.Ast.Region info
convertExpr context comments ((Compiler.Core.Annotation.At region expr) as whole) =
    let
        node : ExprKind -> Rules.Ast.ExprNode Rules.Ast.Region info -> Rules.Ast.Expr Rules.Ast.Region info
        node kind converted =
            Rules.Ast.Expr
                { region = region_ region
                , info = context.infos.expr kind (checkedRegion whole)
                , comments = comments
                , node = converted
                }

        ownLayout : Rules.Ast.Layout
        ownLayout =
            layout context region

        field :
            Compiler.IR.Source.C2Eol
                ( Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String)
                , Compiler.IR.Source.C1 Compiler.IR.Source.Expr
                )
            -> Rules.Ast.Field Rules.Ast.Region info
        field ( fieldComments, ( ( nameComments, Compiler.Core.Annotation.At nameRegion name ), ( valueComments, (Compiler.Core.Annotation.At valueRegion _) as value ) ) ) =
            { region = region_ nameRegion
            , comments = commentsEol fieldComments
            , layout = layout context (Compiler.Core.Annotation.mergeRegions nameRegion valueRegion)
            , name = name
            , nameComments = nameComments
            , value = expr1 context ( valueComments, value )
            }
    in
    case expr of
        Compiler.IR.Source.Chr text ->
            node CharKind (Rules.Ast.CharLiteral text)

        Compiler.IR.Source.Str text tripleQuoted ->
            node StringKind (Rules.Ast.StringLiteral { text = text, tripleQuoted = tripleQuoted })

        Compiler.IR.Source.Int number text ->
            node IntKind (Rules.Ast.IntLiteral number text)

        Compiler.IR.Source.Float number text ->
            node FloatKind (Rules.Ast.FloatLiteral number text)

        Compiler.IR.Source.Var _ name ->
            node NameKind (Rules.Ast.Name { qualifier = "", name = name })

        Compiler.IR.Source.VarQual _ qualifier name ->
            node NameKind (Rules.Ast.Name { qualifier = qualifier, name = name })

        Compiler.IR.Source.List items after ->
            node ListKind (Rules.Ast.ListLiteral ownLayout (List.map (exprEol context) items) after)

        Compiler.IR.Source.Op operator ->
            node OperatorFunctionKind (Rules.Ast.OperatorFunction operator)

        Compiler.IR.Source.Negate inner ->
            node NegateKind (Rules.Ast.Negate (expr0 context inner))

        Compiler.IR.Source.Binops ( first, firstOperator ) rest last ->
            node OperatorsKind
                (Rules.Ast.Operators ownLayout
                    (expr0 context first)
                    (List.map2
                        (\( operatorComments, Compiler.Core.Annotation.At operatorRegion operator ) right ->
                            { region = region_ operatorRegion
                            , operator = operator
                            , right = convertExpr context (comments2 operatorComments) right
                            }
                        )
                        (firstOperator :: List.map Tuple.second rest)
                        (List.map Tuple.first rest ++ [ last ])
                    )
                )

        Compiler.IR.Source.Lambda ( beforeArrow, arguments ) ( afterArrow, body ) ->
            node LambdaKind
                (Rules.Ast.Lambda ownLayout
                    (List.map (pattern1 context) arguments)
                    (expr1 context ( beforeArrow ++ afterArrow, body ))
                )

        Compiler.IR.Source.Call function ( firstComments, (Compiler.Core.Annotation.At firstRegion _) as firstArgument ) rest ->
            let
                (Compiler.Core.Annotation.Region start _) =
                    region

                (Compiler.Core.Annotation.Region firstStart _) =
                    firstRegion

                callLayout : Rules.Ast.CallLayout
                callLayout =
                    if layoutRow context firstStart > layoutRow context start then
                        Rules.Ast.AllBelow

                    else
                        case ownLayout of
                            Rules.Ast.OneLine ->
                                Rules.Ast.AllOnOneLine

                            Rules.Ast.MultiLine ->
                                Rules.Ast.FirstOnFunctionLine
            in
            node CallKind
                (Rules.Ast.Call callLayout
                    (expr0 context function)
                    (List.map (expr1 context) (( firstComments, firstArgument ) :: rest))
                )

        Compiler.IR.Source.If ( _, ( condition, then_ ) ) elseIfs else_ ->
            node IfKind
                (Rules.Ast.If { condition = expr2 context condition, then_ = expr2 context then_ }
                    (List.map
                        (\( elseIfComments, ( elseIfCondition, elseIfThen ) ) ->
                            { comments = elseIfComments
                            , condition = expr2 context elseIfCondition
                            , then_ = expr2 context elseIfThen
                            }
                        )
                        elseIfs
                    )
                    (expr1 context else_)
                )

        Compiler.IR.Source.Let definitions bodyComments body ->
            node LetKind
                (Rules.Ast.Let (List.map (convertLet context) definitions) (expr1 context ( bodyComments, body )))

        Compiler.IR.Source.Case (Compiler.IR.Source.ForceMultiline multiline) subject branches ->
            node CaseKind
                (Rules.Ast.Case
                    (if multiline then
                        Rules.Ast.MultiLine

                     else
                        Rules.Ast.OneLine
                    )
                    (expr2 context subject)
                    (List.map
                        (\( ( patternComments, pattern ), body ) ->
                            { pattern = convertPattern context (comments2 patternComments) pattern
                            , body = expr1 context body
                            }
                        )
                        branches
                    )
                )

        Compiler.IR.Source.Accessor name ->
            node AccessorKind (Rules.Ast.Accessor name)

        Compiler.IR.Source.Access record (Compiler.Core.Annotation.At nameRegion name) ->
            node AccessKind (Rules.Ast.Access (expr0 context record) { region = region_ nameRegion, name = name })

        Compiler.IR.Source.Update record ( after, ( first, rest ) ) ->
            node
                UpdateKind
                (Rules.Ast.RecordUpdate ownLayout (expr2 context record) (List.map field (first :: rest)) after)

        Compiler.IR.Source.Record ( after, fields ) ->
            node RecordKind (Rules.Ast.RecordLiteral ownLayout (List.map field fields) after)

        Compiler.IR.Source.Unit ->
            node UnitKind Rules.Ast.Unit

        Compiler.IR.Source.Tuple first second rest ->
            node TupleKind
                (Rules.Ast.Tuple ownLayout (expr2 context first) (expr2 context second) (List.map (expr2 context) rest))

        Compiler.IR.Source.Shader source _ ->
            node ShaderKind (Rules.Ast.Shader source)

        Compiler.IR.Source.Parens ( innerComments, inner ) ->
            convertExpr context (around comments (comments2 innerComments)) inner

        Compiler.IR.Source.BadSyntax text ->
            node UnparsedKind (Rules.Ast.UnparsedExpr text)


convertLet :
    Context info
    -> Compiler.IR.Source.C2 (Compiler.Core.Annotation.Located Compiler.IR.Source.Def)
    -> Rules.Ast.LetDefinition Rules.Ast.Region info
convertLet context ( comments, Compiler.Core.Annotation.At _ definition ) =
    case definition of
        Compiler.IR.Source.Define (Compiler.Core.Annotation.At nameRegion name) arguments body annotation ->
            Rules.Ast.LetDefinition
                { comments = comments2 comments
                , definition = convertDefinition context nameRegion name [] arguments body annotation
                }

        Compiler.IR.Source.Destruct pattern body ->
            Rules.Ast.LetDestructuring
                { comments = comments2 comments
                , pattern = convertPattern context Rules.Ast.noComments pattern
                , body = expr1 context body
                }

        Compiler.IR.Source.BadDefinition text ->
            Rules.Ast.UnparsedLet { comments = comments2 comments, text = text }



-- PATTERNS


pattern1 : Context info -> Compiler.IR.Source.C1 Compiler.IR.Source.Pattern -> Rules.Ast.Pattern Rules.Ast.Region info
pattern1 context ( before, pattern ) =
    convertPattern context (commentsBefore before) pattern


pattern2 : Context info -> Compiler.IR.Source.C2 Compiler.IR.Source.Pattern -> Rules.Ast.Pattern Rules.Ast.Region info
pattern2 context ( comments, pattern ) =
    convertPattern context (comments2 comments) pattern


convertPattern :
    Context info
    -> Rules.Ast.Comments
    -> Compiler.IR.Source.Pattern
    -> Rules.Ast.Pattern Rules.Ast.Region info
convertPattern context comments (Compiler.Core.Annotation.At region pattern) =
    let
        node : PatternKind -> Rules.Ast.PatternNode Rules.Ast.Region info -> Rules.Ast.Pattern Rules.Ast.Region info
        node kind converted =
            Rules.Ast.Pattern
                { region = region_ region
                , info = context.infos.pattern kind region
                , comments = comments
                , node = converted
                }
    in
    case pattern of
        Compiler.IR.Source.PAnything _ ->
            node AnythingPatternKind Rules.Ast.AnythingPattern

        Compiler.IR.Source.PVar name ->
            node VariablePatternKind (Rules.Ast.VariablePattern name)

        Compiler.IR.Source.PRecord ( after, fields ) ->
            node RecordPatternKind
                (Rules.Ast.RecordPattern
                    (List.map
                        (\( fieldComments, Compiler.Core.Annotation.At fieldRegion name ) ->
                            { region = region_ fieldRegion, comments = comments2 fieldComments, name = name }
                        )
                        fields
                    )
                    after
                )

        Compiler.IR.Source.PAlias inner ( nameComments, Compiler.Core.Annotation.At nameRegion name ) ->
            node AsPatternKind
                (Rules.Ast.AsPattern (pattern1 context inner)
                    { region = region_ nameRegion, comments = commentsBefore nameComments, name = name }
                )

        Compiler.IR.Source.PUnit inside ->
            node UnitPatternKind (Rules.Ast.UnitPattern inside)

        Compiler.IR.Source.PTuple first second rest ->
            node TuplePatternKind
                (Rules.Ast.TuplePattern
                    (pattern2 context first)
                    (pattern2 context second)
                    (List.map (pattern2 context) rest)
                )

        Compiler.IR.Source.PCtor _ name arguments ->
            node ConstructorPatternKind
                (Rules.Ast.ConstructorPattern { qualifier = "", name = name } (List.map (pattern1 context) arguments))

        Compiler.IR.Source.PCtorQual _ qualifier name arguments ->
            node ConstructorPatternKind
                (Rules.Ast.ConstructorPattern
                    { qualifier = qualifier, name = name }
                    (List.map (pattern1 context) arguments)
                )

        Compiler.IR.Source.PList ( after, items ) ->
            node ListPatternKind (Rules.Ast.ListPattern (List.map (pattern2 context) items) after)

        Compiler.IR.Source.PCons ( eol, first ) ( restComments, rest ) ->
            node ConsPatternKind
                (Rules.Ast.ConsPattern
                    (convertPattern context (commentsEol ( [], [], eol )) first)
                    (convertPattern context (commentsEol restComments) rest)
                )

        Compiler.IR.Source.PChr text ->
            node CharPatternKind (Rules.Ast.CharPattern text)

        Compiler.IR.Source.PStr text tripleQuoted ->
            node StringPatternKind (Rules.Ast.StringPattern { text = text, tripleQuoted = tripleQuoted })

        Compiler.IR.Source.PInt number text ->
            node IntPatternKind (Rules.Ast.IntPattern number text)

        Compiler.IR.Source.PParens ( innerComments, inner ) ->
            convertPattern context (around comments (comments2 innerComments)) inner

        Compiler.IR.Source.PBadSyntax text ->
            node UnparsedPatternKind (Rules.Ast.UnparsedPattern text)



-- TYPES


rootAnnotation :
    Context info
    -> Rules.Ast.Comments
    -> Compiler.IR.Source.Type
    -> Rules.Ast.Annotation Rules.Ast.Region info
rootAnnotation context comments tipe =
    convertAnnotation context comments (context.infos.resolve tipe) tipe


rootAnnotation1 :
    Context info
    -> Compiler.IR.Source.C1 Compiler.IR.Source.Type
    -> Rules.Ast.Annotation Rules.Ast.Region info
rootAnnotation1 context ( before, tipe ) =
    rootAnnotation context (commentsBefore before) tipe


{-| `resolved` is what the type checker makes of `tipe`, so it has the same shape.
-}
convertAnnotation :
    Context info
    -> Rules.Ast.Comments
    -> Maybe (Compiler.IR.Canonical.Type String)
    -> Compiler.IR.Source.Type
    -> Rules.Ast.Annotation Rules.Ast.Region info
convertAnnotation context comments resolved (Compiler.Core.Annotation.At region tipe) =
    let
        node : Rules.Ast.AnnotationNode Rules.Ast.Region info -> Rules.Ast.Annotation Rules.Ast.Region info
        node converted =
            Rules.Ast.Annotation
                { region = region_ region
                , info = context.infos.annotation resolved
                , comments = comments
                , node = converted
                }

        ownLayout : Rules.Ast.Layout
        ownLayout =
            layout context region

        named :
            Rules.Ast.Reference
            -> List (Compiler.IR.Source.C1 Compiler.IR.Source.Type)
            -> Rules.Ast.Annotation Rules.Ast.Region info
        named reference arguments =
            node
                (Rules.Ast.NamedType ownLayout
                    reference
                    (List.indexedMap
                        (\index ( before, argument ) ->
                            convertAnnotation context
                                (commentsBefore before)
                                (Maybe.andThen (resolvedArgument index) resolved)
                                argument
                        )
                        arguments
                    )
                )

        field :
            Compiler.IR.Source.C2Eol
                ( Compiler.IR.Source.C1 (Compiler.Core.Annotation.Located String)
                , Compiler.IR.Source.C1 Compiler.IR.Source.Type
                )
            -> Rules.Ast.TypeField Rules.Ast.Region info
        field ( fieldComments, ( ( nameComments, Compiler.Core.Annotation.At nameRegion name ), ( typeComments, (Compiler.Core.Annotation.At typeRegion _) as fieldType ) ) ) =
            { region = region_ nameRegion
            , comments = commentsEol fieldComments
            , layout = layout context (Compiler.Core.Annotation.mergeRegions nameRegion typeRegion)
            , name = name
            , nameComments = nameComments
            , tipe =
                convertAnnotation context
                    (commentsBefore typeComments)
                    (Maybe.andThen (resolvedField name) resolved)
                    fieldType
            }
    in
    case tipe of
        Compiler.IR.Source.TLambda ( eol, first ) rest ->
            let
                (Compiler.Core.Annotation.Region _ end) =
                    region

                ( resolvedFirst, resolvedRest ) =
                    case resolved of
                        Just (Compiler.IR.Canonical.TLambda _ from to) ->
                            ( Just from, Just to )

                        _ ->
                            ( Nothing, Nothing )
            in
            node
                (Rules.Ast.FunctionType ownLayout
                    (convertAnnotation context (commentsEol ( [], [], eol )) resolvedFirst first)
                    (restOfFunction context end resolvedRest rest)
                )

        Compiler.IR.Source.TVar name ->
            node (Rules.Ast.TypeVariable name)

        Compiler.IR.Source.TType _ name arguments ->
            named { qualifier = "", name = name } arguments

        Compiler.IR.Source.TTypeQual _ qualifier name arguments ->
            named { qualifier = qualifier, name = name } arguments

        Compiler.IR.Source.TRecord fields after ->
            node (Rules.Ast.RecordType ownLayout (List.map field fields) after)

        Compiler.IR.Source.TRecordExt ( extendedComments, Compiler.Core.Annotation.At _ extended ) first rest after ->
            node
                (Rules.Ast.ExtensibleRecordType ownLayout
                    { comments = comments2 extendedComments, name = extended }
                    (List.map field (first :: rest))
                    after
                )

        Compiler.IR.Source.TUnit ->
            node Rules.Ast.UnitType

        Compiler.IR.Source.TTuple first second rest ->
            let
                item :
                    Int
                    -> Compiler.IR.Source.C2Eol Compiler.IR.Source.Type
                    -> Rules.Ast.Annotation Rules.Ast.Region info
                item index ( itemComments, itemType ) =
                    convertAnnotation context
                        (commentsEol itemComments)
                        (Maybe.andThen (resolvedItem index) resolved)
                        itemType
            in
            node (Rules.Ast.TupleType ownLayout (item 0 first) (item 1 second) (List.map (item 2) rest))

        Compiler.IR.Source.TParens ( innerComments, inner ) ->
            convertAnnotation context (around comments (comments2 innerComments)) resolved inner


{-| The types after the first `->` of a function type that ends at `end`. One that ends before
it was in parentheses, so it isn't part of the chain (as eco's printer tells them apart).
-}
restOfFunction :
    Context info
    -> Compiler.Core.Annotation.Position
    -> Maybe (Compiler.IR.Canonical.Type String)
    -> Compiler.IR.Source.C2Eol Compiler.IR.Source.Type
    -> List (Rules.Ast.Annotation Rules.Ast.Region info)
restOfFunction context end resolved ( comments, tipe ) =
    case tipe of
        Compiler.Core.Annotation.At (Compiler.Core.Annotation.Region _ innerEnd) (Compiler.IR.Source.TLambda ( eol, first ) rest) ->
            if innerEnd == end then
                let
                    ( resolvedFirst, resolvedRest ) =
                        case resolved of
                            Just (Compiler.IR.Canonical.TLambda _ from to) ->
                                ( Just from, Just to )

                            _ ->
                                ( Nothing, Nothing )
                in
                convertAnnotation
                    context
                    (around (commentsEol comments) (commentsEol ( [], [], eol )))
                    resolvedFirst
                    first
                    :: restOfFunction context end resolvedRest rest

            else
                [ convertAnnotation context (commentsEol comments) resolved tipe ]

        _ ->
            [ convertAnnotation context (commentsEol comments) resolved tipe ]


resolvedArgument : Int -> Compiler.IR.Canonical.Type String -> Maybe (Compiler.IR.Canonical.Type String)
resolvedArgument index tipe =
    case tipe of
        Compiler.IR.Canonical.TType _ _ arguments ->
            List.head (List.drop index arguments)

        Compiler.IR.Canonical.TAlias _ _ arguments _ ->
            List.head (List.drop index arguments) |> Maybe.map Tuple.second

        _ ->
            Nothing


resolvedField : String -> Compiler.IR.Canonical.Type String -> Maybe (Compiler.IR.Canonical.Type String)
resolvedField name tipe =
    case tipe of
        Compiler.IR.Canonical.TRecord fields _ ->
            Dict.get name fields |> Maybe.map (\(Compiler.IR.Canonical.FieldType _ fieldType) -> fieldType)

        _ ->
            Nothing


resolvedItem : Int -> Compiler.IR.Canonical.Type String -> Maybe (Compiler.IR.Canonical.Type String)
resolvedItem index tipe =
    case tipe of
        Compiler.IR.Canonical.TTuple first second third ->
            case index of
                0 ->
                    Just first

                1 ->
                    Just second

                _ ->
                    third

        _ ->
            Nothing
