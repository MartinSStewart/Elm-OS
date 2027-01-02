module Rules.Halts.Term exposing
    ( Atom
    , Constant(..)
    , Facts
    , Known(..)
    , Linear
    , Part(..)
    , Scheme
    , Term
    , alternatives
    , applied
    , argumentTypes
    , assume
    , choice
    , collectionLength
    , constant
    , constructed
    , impossible
    , isZero
    , items
    , known
    , levelsBelow
    , linear
    , linearName
    , linearNames
    , member
    , minus
    , noFacts
    , part
    , paths
    , placeOf
    , plusConstant
    , prove
    , provesSmaller
    , record
    , returned
    , rootPath
    , substitute
    , substituteLinear
    , topLevelNumbers
    , tuple
    , typeVariable
    , typeVariables
    , unknown
    , variable
    , wholeNumber
    , withFact
    , withMember
    , withPositive
    )

{-| What Rules.Halts knows about the values in a function: what each is made of, and which
numbers are at most which others.

A `Term` is a value written in terms of the function's arguments: `List.drop 1 list`. As Elm has no
side effects, two terms that are written the same are the same value.

-}

import Compiler.Elm.ModuleName
import Compiler.IR.Canonical
import Dict exposing (Dict)
import Set exposing (Set)


{-| Its text, the same for the same value, how many terms it is made of, the last number of an
`unknown` or a `member` in it (0 if there is none), and what it is.
-}
type Term
    = Term String { size : Int, newest : Int } Node


type Node
    = -- An argument, or something nothing is known about, which has a name of its own.
      Variable
    | Unknown
    | Constant Constant
      -- A function's result: `List.drop 1 list`.
    | Applied String (Maybe Scheme) (List Term)
    | Constructed String (List Term)
    | PartOf Part Term
      -- What is in one of these, any number of parts down.
    | Member Int (List ( Term, Int ))
      -- One of these, as an `if` or a `case` gives.
    | Choice (List Term)
      -- The record it updates, if it does, and its fields.
    | Record (Maybe Term) (Dict String Term)
    | Tuple (List Term)
    | Items (List Term)
      -- What a function that is passed as an argument gives.
    | Returned Term
      -- What a branch that can't be reached has.
    | Impossible


type Constant
    = Number Int
    | Decimal Float
    | Text String
    | Truth Bool


type Part
    = Field String
    | Item Int
    | Argument String Int
    | First
    | Rest


{-| A function's type, with its type variables as in its annotation.
-}
type alias Scheme =
    Compiler.IR.Canonical.Type String


{-| Longer names are replaced by a number made from them.
-}
longestName : Int
longestName =
    150


{-| Bigger terms are taken for unknown ones. A value used twice in each of twenty `let`s has a
million parts.
-}
biggestTerm : Int
biggestTerm =
    3000



-- MAKING TERMS


leaf : { size : Int, newest : Int }
leaf =
    { size = 1, newest = 0 }


variable : String -> Term
variable name =
    Term name leaf Variable


{-| Something nothing is known about. `number` has to be one that no other `unknown` or `member` has,
and higher than those made before.
-}
unknown : Int -> Term
unknown number =
    Term ("?" ++ String.fromInt number) { size = 1, newest = number } Unknown


impossible : Term
impossible =
    Term "!" leaf Impossible


make : String -> List Term -> Node -> Term
make start inside node =
    let
        name : String
        name =
            start ++ "(" ++ String.join "," (List.map nameOf inside) ++ ")"

        size : Int
        size =
            List.foldl (\(Term _ one _) sum -> sum + one.size) 1 inside

        newest : Int
        newest =
            List.foldl (\(Term _ one _) highest -> max highest one.newest) 0 inside

        shortName : String
        shortName =
            if String.length name > longestName then
                "#" ++ String.fromInt (hash name)

            else
                name
    in
    if size > biggestTerm then
        Term ("?" ++ shortName) { size = 1, newest = newest } Unknown

    else
        Term shortName { size = size, newest = newest } node


{-| Small enough to be exact in JavaScript too.
-}
hash : String -> Int
hash text =
    String.foldl (\char soFar -> modBy 549755813881 (soFar * 8191 + Char.toCode char)) 7 text


nameOf : Term -> String
nameOf (Term name _ _) =
    name


constant : Constant -> Term
constant value =
    case value of
        Number number ->
            Term (String.fromInt number) leaf (Constant value)

        Decimal number ->
            Term (String.fromFloat number ++ "f") leaf (Constant value)

        Text text ->
            make ("\"" ++ text) [] (Constant value)

        Truth True ->
            Term "True" leaf (Constant value)

        Truth False ->
            Term "False" leaf (Constant value)


applied : String -> Maybe Scheme -> List Term -> Term
applied function scheme arguments =
    case ( function, arguments ) of
        ( "Maybe.withDefault", [ default, maybe ] ) ->
            choice [ default, part (Argument "Just" 0) maybe ]

        ( "Tuple.first", [ pair ] ) ->
            part (Item 0) pair

        ( "Tuple.second", [ pair ] ) ->
            part (Item 1) pair

        ( "Tuple.pair", _ ) ->
            tuple arguments

        ( "Basics.identity", [ same ] ) ->
            same

        _ ->
            make function arguments (Applied function scheme arguments)


constructed : String -> List Term -> Term
constructed name arguments =
    make name arguments (Constructed name arguments)


tuple : List Term -> Term
tuple parts =
    make "" parts (Tuple parts)


items : List Term -> Term
items list =
    make "list" list (Items list)


returned : Term -> Term
returned term =
    make "returned" [ term ] (Returned term)


record : Maybe Term -> Dict String Term -> Term
record updated fields =
    make
        ("{" ++ (Maybe.map nameOf updated |> Maybe.withDefault "") ++ "|" ++ String.join "," (Dict.keys fields))
        (Dict.values fields)
        (Record updated fields)


{-| Something in these, each with which of its type's arguments that is: 1 for a value in a
`Dict key value`. `number` is as for `unknown`: two parts of a list aren't the same value.
-}
member : Int -> List ( Term, Int ) -> Term
member number collections =
    case make ("in" ++ String.fromInt number) (List.map Tuple.first collections) (Member number collections) of
        Term name { size, newest } node ->
            Term name { size = size, newest = max number newest } node


choice : List Term -> Term
choice terms =
    let
        flat : List Term
        flat =
            List.concatMap
                (\((Term _ _ node) as term) ->
                    case node of
                        Choice inside ->
                            inside

                        Impossible ->
                            []

                        _ ->
                            [ term ]
                )
                terms
                |> List.foldl
                    (\term found ->
                        if List.any (isSame term) found then
                            found

                        else
                            term :: found
                    )
                    []
                |> List.reverse
    in
    case flat of
        [] ->
            impossible

        [ only ] ->
            only

        _ ->
            make "either" flat (Choice flat)


isSame : Term -> Term -> Bool
isSame (Term first _ _) (Term second _ _) =
    first == second


part : Part -> Term -> Term
part which ((Term _ _ node) as term) =
    let
        inside : Term
        inside =
            make (partName which) [ term ] (PartOf which term)
    in
    case ( node, which ) of
        ( Choice terms, _ ) ->
            choice (List.map (part which) terms)

        ( Impossible, _ ) ->
            impossible

        ( Record updated fields, Field name ) ->
            case ( Dict.get name fields, updated ) of
                ( Just value, _ ) ->
                    value

                ( Nothing, Just before ) ->
                    part which before

                ( Nothing, Nothing ) ->
                    inside

        ( Tuple parts, Item index ) ->
            List.drop index parts |> List.head |> Maybe.withDefault inside

        ( Constructed name arguments, Argument expected index ) ->
            if name == expected then
                List.drop index arguments |> List.head |> Maybe.withDefault inside

            else
                impossible

        ( Items list, First ) ->
            List.head list |> Maybe.withDefault impossible

        ( Items list, Rest ) ->
            List.tail list |> Maybe.map items |> Maybe.withDefault impossible

        ( Applied "::" _ [ first, _ ], First ) ->
            first

        ( Applied "::" _ [ _, rest ], Rest ) ->
            rest

        ( Applied "List.tail" _ [ list ], Argument "Just" 0 ) ->
            part Rest list

        ( Applied "Maybe.map" _ [ Term _ _ (Returned result), _ ], Argument "Just" 0 ) ->
            result

        ( Applied "Maybe.andThen" _ [ Term _ _ (Returned result), _ ], Argument "Just" 0 ) ->
            part which result

        _ ->
            inside


partName : Part -> String
partName which =
    case which of
        Field name ->
            "." ++ name

        Item index ->
            "#" ++ String.fromInt index

        Argument constructor index ->
            "." ++ constructor ++ String.fromInt index

        First ->
            "first"

        Rest ->
            "rest"


{-| The argument (a variable) a value is a field of, or itself is: its name, and the fields and
places in tuples that lead from it to the value.
-}
rootPath : Term -> Maybe ( String, List Part )
rootPath term =
    rootPathHelper term []


rootPathHelper : Term -> List Part -> Maybe ( String, List Part )
rootPathHelper (Term name _ node) after =
    case node of
        Variable ->
            Just ( name, after )

        PartOf which inside ->
            case which of
                Field _ ->
                    rootPathHelper inside (which :: after)

                Item _ ->
                    rootPathHelper inside (which :: after)

                Argument _ _ ->
                    Nothing

                First ->
                    Nothing

                Rest ->
                    Nothing

        _ ->
            Nothing


{-| The arguments, and the fields and places in tuples of them, that a value is made from, with what
those are in.
-}
paths : Term -> List Term
paths term =
    allIn term
        |> List.filter (\one -> rootPath one /= Nothing)
        |> List.map (\one -> ( nameOf one, one ))
        |> Dict.fromList
        |> Dict.values


{-| The top level numbers that a sum is made from.
-}
topLevelNumbers : Linear -> Set String -> Set String
topLevelNumbers sum found =
    Dict.foldl (\_ { atom } -> numbersIn (atomTerm atom)) found sum.times


numbersIn : Term -> Set String -> Set String
numbersIn term found =
    List.foldl
        (\(Term _ _ node) soFar ->
            case node of
                Applied function (Just scheme) [] ->
                    if isNumber scheme then
                        Set.insert function soFar

                    else
                        soFar

                _ ->
                    soFar
        )
        found
        (allIn term)


isNumber : Scheme -> Bool
isNumber tipe =
    case tipe of
        Compiler.IR.Canonical.TType _ name _ ->
            List.member name [ "Int", "Float", "Quantity" ]

        Compiler.IR.Canonical.TVar name ->
            String.startsWith "number" name

        _ ->
            False


{-| The number it is, if that is known.
-}
wholeNumber : Term -> Maybe Int
wholeNumber term =
    let
        sum : Linear
        sum =
            linear term
    in
    if Dict.isEmpty sum.times then
        Just (round sum.constant)

    else
        Nothing


{-| What a value is, as far as it can be seen.
-}
type Known
    = KnownRecord (Maybe Term) (List ( String, Term ))
    | KnownTuple (List Term)
    | KnownCall String (List Term)
    | KnownOther


known : Term -> Known
known (Term _ _ node) =
    case node of
        Record updated fields ->
            KnownRecord updated (Dict.toList fields)

        Tuple parts ->
            KnownTuple parts

        Applied function _ arguments ->
            KnownCall function arguments

        _ ->
            KnownOther


{-| A term and all those it is made of.
-}
allIn : Term -> List Term
allIn term =
    allInHelper term []


allInHelper : Term -> List Term -> List Term
allInHelper ((Term _ _ node) as term) found =
    term :: allOf node found


allOf : Node -> List Term -> List Term
allOf node found =
    case node of
        Variable ->
            found

        Unknown ->
            found

        Constant _ ->
            found

        Applied _ _ arguments ->
            List.foldr allInHelper found arguments

        Constructed _ arguments ->
            List.foldr allInHelper found arguments

        PartOf _ whole ->
            allInHelper whole found

        Member _ collections ->
            List.foldr (\( collection, _ ) -> allInHelper collection) found collections

        Choice terms ->
            List.foldr allInHelper found terms

        Record updated fields ->
            Dict.foldr (\_ -> allInHelper)
                (case updated of
                    Just before ->
                        allInHelper before found

                    Nothing ->
                        found
                )
                fields

        Tuple parts ->
            List.foldr allInHelper found parts

        Items list ->
            List.foldr allInHelper found list

        Returned term ->
            allInHelper term found

        Impossible ->
            found


{-| The variables a term is written with.
-}
variables : Term -> Set String -> Set String
variables term found =
    List.foldl
        (\(Term name _ node) soFar ->
            case node of
                Variable ->
                    Set.insert name soFar

                _ ->
                    soFar
        )
        found
        (allIn term)


{-| The term with its variables replaced.
-}
substitute : Dict String Term -> Term -> Term
substitute values ((Term name _ node) as term) =
    let
        inside : List Term -> List Term
        inside =
            List.map (substitute values)
    in
    case node of
        Variable ->
            Dict.get name values |> Maybe.withDefault term

        Unknown ->
            term

        Constant _ ->
            term

        Applied function scheme arguments ->
            applied function scheme (inside arguments)

        Constructed constructor arguments ->
            constructed constructor (inside arguments)

        PartOf which whole ->
            part which (substitute values whole)

        Member own collections ->
            member own (List.map (\( collection, index ) -> ( substitute values collection, index )) collections)

        Choice terms ->
            choice (inside terms)

        Record updated fields ->
            record (Maybe.map (substitute values) updated) (Dict.map (\_ -> substitute values) fields)

        Tuple parts ->
            tuple (inside parts)

        Items list ->
            items (inside list)

        Returned result ->
            returned (substitute values result)

        Impossible ->
            term



-- TYPES


{-| The type variable a type is, if it is one.
-}
typeVariable : Scheme -> Maybe String
typeVariable tipe =
    case tipe of
        Compiler.IR.Canonical.TVar name ->
            Just name

        _ ->
            Nothing


{-| Which argument of a type such as `Dict key value` a type variable is. The values of that type are
all inside such a value, so have fewer levels.
-}
placeOf : String -> Scheme -> Maybe Int
placeOf wanted tipe =
    case tipe of
        Compiler.IR.Canonical.TType _ _ arguments ->
            List.indexedMap Tuple.pair arguments
                |> List.filter (\( _, argument ) -> argument == Compiler.IR.Canonical.TVar wanted)
                |> List.head
                |> Maybe.map Tuple.first

        _ ->
            Nothing


argumentTypes : Scheme -> ( List Scheme, Scheme )
argumentTypes tipe =
    case tipe of
        Compiler.IR.Canonical.TLambda _ first rest ->
            Tuple.mapFirst (\others -> first :: others) (argumentTypes rest)

        Compiler.IR.Canonical.TAlias _ _ _ (Compiler.IR.Canonical.Holey inside) ->
            throughAlias inside tipe

        Compiler.IR.Canonical.TAlias _ _ _ (Compiler.IR.Canonical.Filled inside) ->
            throughAlias inside tipe

        _ ->
            ( [], tipe )


throughAlias : Scheme -> Scheme -> ( List Scheme, Scheme )
throughAlias inside whole =
    case inside of
        Compiler.IR.Canonical.TLambda _ _ _ ->
            argumentTypes inside

        _ ->
            ( [], whole )


{-| The type variables of the values in a type, without those of functions in it.
-}
typeVariables : Scheme -> Set String
typeVariables tipe =
    case tipe of
        Compiler.IR.Canonical.TVar name ->
            Set.singleton name

        Compiler.IR.Canonical.TLambda _ _ _ ->
            Set.empty

        Compiler.IR.Canonical.TType _ _ arguments ->
            List.foldl (\argument -> Set.union (typeVariables argument)) Set.empty arguments

        Compiler.IR.Canonical.TRecord fields _ ->
            Dict.foldl
                (\_ (Compiler.IR.Canonical.FieldType _ field) -> Set.union (typeVariables field))
                Set.empty
                fields

        Compiler.IR.Canonical.TUnit ->
            Set.empty

        Compiler.IR.Canonical.TTuple first second third ->
            List.foldl (\inside -> Set.union (typeVariables inside))
                (Maybe.map typeVariables third |> Maybe.withDefault Set.empty)
                [ first, second ]

        Compiler.IR.Canonical.TAlias _ _ arguments _ ->
            List.foldl (\( _, argument ) -> Set.union (typeVariables argument)) Set.empty arguments



-- PARTS OF A VALUE


{-| SkipHaltCheck: the terms it looks at next are inside this one, or a part of one that is.

How many levels a value has fewer than `whole`, at least, or nothing if it could have more.

The levels are those of constructors and lists inside each other: `Just [ 1 ]` has two. Tuples and
records add none: a type can only have itself inside it by way of a constructor.

-}
levelsBelow : Term -> Term -> Maybe Int
levelsBelow whole term =
    if isSame whole term then
        Just 0

    else
        case typeOf term of
            Just ( Compiler.IR.Canonical.TVar name, types, arguments ) ->
                sources whole (Set.singleton name) types arguments

            _ ->
                case partOfSource term of
                    Just parts ->
                        leastOf (levelsBelow whole) parts

                    Nothing ->
                        levelsOfNode whole term


{-| For a part of something whose type is a type variable, that part of what it can be: `List.map`
gives a list of what its function gives.
-}
partOfSource : Term -> Maybe (List Term)
partOfSource (Term _ _ node) =
    case node of
        PartOf which whole ->
            case typeOf whole of
                Just ( (Compiler.IR.Canonical.TVar name) as tipe, types, arguments ) ->
                    let
                        from : List ( Scheme, Term )
                        from =
                            List.map2
                                (\argumentType argument -> ( argumentTypes argumentType |> Tuple.second, argument ))
                                types
                                arguments
                                |> List.filter (\( given, _ ) -> Set.member name (typeVariables given))
                    in
                    if List.all (\( given, _ ) -> given == tipe) from then
                        Just (List.map (\( _, argument ) -> part which (withoutReturned argument)) from)

                    else
                        Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


withoutReturned : Term -> Term
withoutReturned ((Term _ _ node) as term) =
    case node of
        Returned result ->
            result

        _ ->
            term


{-| The type of what a function gave, or of a part of that, as its scheme has it, with the types of the
function's arguments, and those.
-}
typeOf : Term -> Maybe ( Scheme, List Scheme, List Term )
typeOf (Term _ _ node) =
    let
        inside : Term -> (Scheme -> Maybe Scheme) -> Maybe ( Scheme, List Scheme, List Term )
        inside whole change =
            typeOf whole
                |> Maybe.andThen
                    (\( tipe, types, arguments ) -> Maybe.map (\own -> ( own, types, arguments )) (change tipe))

        typeArgument : Int -> Scheme -> Maybe Scheme
        typeArgument index tipe =
            case tipe of
                Compiler.IR.Canonical.TType _ _ arguments ->
                    List.drop index arguments |> List.head

                _ ->
                    Nothing
    in
    case node of
        Applied _ (Just scheme) arguments ->
            let
                ( types, result ) =
                    argumentTypes scheme
            in
            Just ( result, types, arguments )

        PartOf which whole ->
            case which of
                First ->
                    inside whole (typeArgument 0)

                Rest ->
                    inside whole Just

                Argument "Just" _ ->
                    inside whole (typeArgument 0)

                Argument _ _ ->
                    Nothing

                Item index ->
                    inside whole
                        (\tipe ->
                            case tipe of
                                Compiler.IR.Canonical.TTuple first second third ->
                                    first
                                        :: second
                                        :: (Maybe.map List.singleton third |> Maybe.withDefault [])
                                        |> List.drop index
                                        |> List.head

                                _ ->
                                    Nothing
                        )

                Field name ->
                    inside whole
                        (\tipe ->
                            case tipe of
                                Compiler.IR.Canonical.TRecord fields _ ->
                                    Dict.get name fields
                                        |> Maybe.map (\(Compiler.IR.Canonical.FieldType _ field) -> field)

                                _ ->
                                    Nothing
                        )

        Member _ [ ( whole, index ) ] ->
            inside whole (typeArgument index)

        _ ->
            Nothing


levelsOfNode : Term -> Term -> Maybe Int
levelsOfNode whole ((Term _ _ node) as term) =
    case node of
        Impossible ->
            Just anyLevels

        Constant _ ->
            Just 0

        Choice terms ->
            leastOf (levelsBelow whole) terms

        Tuple parts ->
            leastOf (levelsBelow whole) parts

        Record updated fields ->
            leastOf (levelsBelow whole)
                (case updated of
                    Just before ->
                        before :: Dict.values fields

                    Nothing ->
                        Dict.values fields
                )

        PartOf which inside ->
            case which of
                Rest ->
                    levelsBelow whole inside

                Field _ ->
                    levelsBelow whole inside

                Item _ ->
                    levelsBelow whole inside

                Argument _ _ ->
                    levelsInside whole inside

                First ->
                    levelsInside whole inside

        Member _ collections_ ->
            leastOf (\( collection, _ ) -> levelsInside whole collection) collections_

        Items _ ->
            addLevel (levelsInside whole term)

        Constructed _ _ ->
            addLevel (levelsInside whole term)

        Applied _ _ _ ->
            addLevel (levelsInside whole term)

        _ ->
            Nothing


{-| The same for what is in a list, or in a constructor.
-}
levelsInside : Term -> Term -> Maybe Int
levelsInside whole ((Term _ _ node) as term) =
    let
        ofItself : () -> Maybe Int
        ofItself () =
            levelsBelow whole term |> Maybe.map (\levels -> levels + 1)
    in
    if isSame whole term then
        Just 1

    else
        case node of
            Impossible ->
                Just anyLevels

            Choice terms ->
                leastOf (levelsInside whole) terms

            Items list ->
                leastOf (levelsBelow whole) list

            Constructed _ arguments ->
                leastOf (levelsBelow whole) arguments

            PartOf Rest inside ->
                levelsInside whole inside

            PartOf _ _ ->
                ofItself ()

            Member _ _ ->
                ofItself ()

            Applied "++" _ arguments ->
                leastOf (levelsInside whole) arguments

            Applied "::" _ [ first, rest ] ->
                Maybe.map2 min (levelsBelow whole first) (levelsInside whole rest)

            Applied _ (Just scheme) arguments ->
                case argumentTypes scheme of
                    ( types, (Compiler.IR.Canonical.TType _ _ inside) as result ) ->
                        if List.all addsNoLevel inside then
                            sources whole (typeVariables result) types arguments

                        else
                            Nothing

                    ( _, Compiler.IR.Canonical.TVar _ ) ->
                        ofItself ()

                    _ ->
                        Nothing

            _ ->
                Nothing


{-| More than anything has.
-}
anyLevels : Int
anyLevels =
    1000000


addLevel : Maybe Int -> Maybe Int
addLevel levels =
    Maybe.map (\inside -> min anyLevels inside - 1) levels


leastOf : (a -> Maybe Int) -> List a -> Maybe Int
leastOf levelsOf list =
    List.foldl (\one least -> Maybe.map2 min least (levelsOf one)) (Just anyLevels) list


{-| Whether values of this type have no more levels than what is in place of its type variables.
-}
addsNoLevel : Scheme -> Bool
addsNoLevel tipe =
    case tipe of
        Compiler.IR.Canonical.TVar _ ->
            True

        Compiler.IR.Canonical.TUnit ->
            True

        Compiler.IR.Canonical.TTuple first second third ->
            addsNoLevel first && addsNoLevel second && (Maybe.map addsNoLevel third |> Maybe.withDefault True)

        Compiler.IR.Canonical.TType (Compiler.Elm.ModuleName.Canonical _ home) _ arguments ->
            List.isEmpty arguments && List.member home [ "Basics", "String", "Char" ]

        _ ->
            False


{-| SkipHaltCheck: the terms it looks at next are inside this one, or a part of one that is.

The levels of the values a result has in place of these type variables. A function can only
get such values from its arguments with those variables.
-}
sources : Term -> Set String -> List Scheme -> List Term -> Maybe Int
sources whole wanted types arguments =
    if Set.isEmpty wanted then
        Nothing

    else
        List.map2
            (\tipe argument ->
                let
                    given : Scheme
                    given =
                        argumentTypes tipe |> Tuple.second
                in
                if Set.isEmpty (Set.intersect wanted (typeVariables given)) then
                    Just anyLevels

                else
                    case given of
                        Compiler.IR.Canonical.TType _ _ _ ->
                            levelsInside whole (withoutReturned argument)

                        _ ->
                            levelsBelow whole (withoutReturned argument)
            )
            types
            arguments
            |> List.foldl (Maybe.map2 min) (Just anyLevels)



-- NUMBERS


{-| A number: a constant and so many times each of some values that aren't written as numbers.
-}
type alias Linear =
    { constant : Float, times : Dict String { count : Float, atom : Atom } }


type Atom
    = Value Term
    | Length Term


exactly : Float -> Linear
exactly value =
    { constant = value, times = Dict.empty }


single : Atom -> Linear
single atom =
    { constant = 0, times = Dict.singleton (atomName atom) { count = 1, atom = atom } }


atomName : Atom -> String
atomName atom =
    case atom of
        Value (Term name _ _) ->
            name

        Length (Term name _ _) ->
            "length " ++ name


{-| `first + times * second`
-}
plus : Float -> Linear -> Linear -> Linear
plus times second first =
    { constant = first.constant + times * second.constant
    , times =
        Dict.foldl
            (\name { count, atom } soFar ->
                let
                    total : Float
                    total =
                        (Dict.get name soFar |> Maybe.map .count |> Maybe.withDefault 0) + times * count
                in
                if total == 0 then
                    Dict.remove name soFar

                else
                    Dict.insert name { count = total, atom = atom } soFar
            )
            first.times
            second.times
    }


linearName : Linear -> String
linearName sum =
    String.fromFloat sum.constant
        ++ String.concat
            (List.map
                (\( name, { count } ) -> " + " ++ String.fromFloat count ++ " * " ++ name)
                (Dict.toList sum.times)
            )


minus : Linear -> Linear -> Linear
minus second first =
    plus -1 second first


plusConstant : Float -> Linear -> Linear
plusConstant value sum =
    { sum | constant = sum.constant + value }


{-| A whole number as a sum.
-}
linear : Term -> Linear
linear ((Term _ _ node) as term) =
    case node of
        Constant (Number value) ->
            exactly (toFloat value)

        Applied function _ arguments ->
            case ( function, arguments ) of
                ( "+", [ first, second ] ) ->
                    plus 1 (linear second) (linear first)

                ( "-", [ first, second ] ) ->
                    minus (linear second) (linear first)

                ( "Quantity.plus", [ first, second ] ) ->
                    plus 1 (linear second) (linear first)

                ( "Quantity.minus", [ second, first ] ) ->
                    minus (linear second) (linear first)

                ( "Basics.negate", [ inside ] ) ->
                    minus (linear inside) (exactly 0)

                ( "*", [ first, second ] ) ->
                    let
                        ( left, right ) =
                            ( linear first, linear second )
                    in
                    if Dict.isEmpty left.times then
                        plus left.constant right (exactly 0)

                    else if Dict.isEmpty right.times then
                        plus right.constant left (exactly 0)

                    else
                        single (Value term)

                ( _, [ inside ] ) ->
                    if Set.member function lengths then
                        collectionLength inside

                    else
                        single (Value term)

                _ ->
                    single (Value term)

        _ ->
            single (Value term)


lengths : Set String
lengths =
    Set.fromList
        [ "List.length"
        , "String.length"
        , "Dict.size"
        , "Set.size"
        , "Array.length"
        , "Bytes.width"
        , "SeqDict.size"
        , "SeqSet.size"
        , "FlatArray.length"
        ]


{-| How many are in a list, a string, a `Dict` or so.
-}
collectionLength : Term -> Linear
collectionLength ((Term _ _ node) as term) =
    case node of
        Items list ->
            exactly (toFloat (List.length list))

        Constant (Text text) ->
            if String.contains "\\" text then
                -- Escapes count as one character.
                single (Length term)

            else
                exactly (toFloat (String.length text))

        PartOf Rest inside ->
            collectionLength inside |> plusConstant -1

        PartOf (Item 1) (Term _ _ (PartOf (Argument "Just" 0) (Term _ _ (Applied "String.uncons" _ [ inside ])))) ->
            collectionLength inside |> plusConstant -1

        Applied function _ arguments ->
            case ( function, arguments ) of
                ( "::", [ _, rest ] ) ->
                    collectionLength rest |> plusConstant 1

                ( "String.cons", [ _, rest ] ) ->
                    collectionLength rest |> plusConstant 1

                ( "Array.push", [ _, before ] ) ->
                    collectionLength before |> plusConstant 1

                ( "++", [ first, second ] ) ->
                    plus 1 (collectionLength second) (collectionLength first)

                _ ->
                    if Set.member function sameLength then
                        case List.reverse arguments of
                            last :: _ ->
                                collectionLength last

                            [] ->
                                single (Length term)

                    else
                        single (Length term)

        _ ->
            single (Length term)


{-| Functions whose result is as long as their last argument.
-}
sameLength : Set String
sameLength =
    Set.fromList
        [ "List.reverse"
        , "List.map"
        , "List.indexedMap"
        , "List.sort"
        , "List.sortBy"
        , "List.sortWith"
        , "String.toList"
        , "String.fromList"
        , "String.reverse"
        , "Array.toList"
        , "Array.fromList"
        , "Array.map"
        , "Array.indexedMap"
        , "Array.toIndexedList"
        , "Dict.toList"
        , "Dict.keys"
        , "Dict.values"
        , "Dict.map"
        , "Set.toList"
        , "SeqDict.toList"
        , "SeqDict.keys"
        , "SeqDict.values"
        , "SeqDict.map"
        , "SeqSet.toList"
        ]


{-| Those whose result is at most as long as their last argument.
-}
shorter : Set String
shorter =
    Set.fromList
        [ "List.filter"
        , "List.filterMap"
        , "List.drop"
        , "List.take"
        , "String.filter"
        , "String.trim"
        , "String.trimLeft"
        , "String.trimRight"
        , "String.dropLeft"
        , "String.dropRight"
        , "String.left"
        , "String.right"
        , "String.slice"
        , "Array.filter"
        , "Array.slice"
        , "Dict.remove"
        , "Dict.filter"
        , "Dict.fromList"
        , "Dict.diff"
        , "Dict.intersect"
        , "Set.remove"
        , "Set.filter"
        , "Set.fromList"
        , "Set.diff"
        , "Set.intersect"
        , "SeqDict.remove"
        , "SeqDict.filter"
        , "SeqDict.fromList"
        , "SeqDict.diff"
        , "SeqSet.remove"
        , "SeqSet.filter"
        , "SeqSet.fromList"
        , "SeqSet.diff"
        , "FlatArray.slice"
        ]


substituteLinear : Dict String Term -> Linear -> Linear
substituteLinear values sum =
    Dict.foldl
        (\_ { count, atom } soFar ->
            plus count
                (case atom of
                    Value term ->
                        linear (substitute values term)

                    Length term ->
                        collectionLength (substitute values term)
                )
                soFar
        )
        (exactly sum.constant)
        sum.times


{-| The variables it is written with, and the last number of an `unknown` in it. An inner function
with a higher number is always called with the same ones.
-}
linearNames : Linear -> { names : Set String, newest : Int }
linearNames sum =
    Dict.foldl
        (\_ { atom } { names, newest } ->
            let
                ((Term _ about _) as term) =
                    atomTerm atom
            in
            { names = variables term names, newest = max newest about.newest }
        )
        { names = Set.empty, newest = 0 }
        sum.times


atomTerm : Atom -> Term
atomTerm atom =
    case atom of
        Value term ->
            term

        Length term ->
            term


{-| A sum with a value that is one of a few, as one sum for each.
-}
alternatives : Int -> Linear -> List Linear
alternatives stepsLeft sum =
    if stepsLeft <= 0 then
        [ sum ]

    else
        case
            Dict.values sum.times
                |> List.filterMap
                    (\{ count, atom } ->
                        case atom of
                            Value (Term _ _ (Choice terms)) ->
                                Just ( count, atom, List.map linear terms )

                            Length (Term _ _ (Choice terms)) ->
                                Just ( count, atom, List.map collectionLength terms )

                            _ ->
                                Nothing
                    )
        of
            ( count, atom, options ) :: _ ->
                let
                    without : Linear
                    without =
                        plus -count (single atom) sum
                in
                List.concatMap (\option -> alternatives (stepsLeft - 1) (plus count option without)) options

            [] ->
                [ sum ]



-- FACTS


{-| Sums that are 0 or more and that aren't 0, and pairs of a key and the collection that has it.
-}
type alias Facts =
    { atLeastZero : List Linear
    , notZero : List Linear
    , members : Set ( String, String )

    -- Top level numbers that are taken to be 1 or more.
    , positive : Set String
    }


noFacts : Facts
noFacts =
    { atLeastZero = [], notZero = [], members = Set.empty, positive = Set.empty }


withFact : Linear -> Facts -> Facts
withFact sum facts =
    { facts | atLeastZero = sum :: facts.atLeastZero }


isZero : Linear -> Facts -> Facts
isZero sum facts =
    facts |> withFact sum |> withFact (minus sum (exactly 0))


{-| What is known where a condition holds, or where it doesn't.
-}
assume : Term -> Bool -> Facts -> Facts
assume (Term _ _ node) holds facts =
    let
        -- `high - low + extra` is 0 or more, or else less.
        compared : Term -> Term -> Float -> Facts
        compared low high extra =
            let
                difference : Linear
                difference =
                    minus (linear low) (linear high) |> plusConstant extra
            in
            if holds then
                withFact difference facts

            else
                withFact (minus difference (exactly -1)) facts

        equal : Term -> Term -> Bool -> Facts
        equal first second are =
            let
                difference : Linear
                difference =
                    if isEmpty first then
                        collectionLength second

                    else if isEmpty second then
                        collectionLength first

                    else
                        minus (linear second) (linear first)
            in
            if are then
                isZero difference facts

            else
                { facts | notZero = difference :: facts.notZero }
    in
    case node of
        Applied function _ arguments ->
            case ( function, arguments ) of
                ( "Basics.not", [ inside ] ) ->
                    assume inside (not holds) facts

                ( "&&", [ first, second ] ) ->
                    if holds then
                        facts |> assume first True |> assume second True

                    else
                        facts

                ( "||", [ first, second ] ) ->
                    if holds then
                        facts

                    else
                        facts |> assume first False |> assume second False

                ( "<", [ first, second ] ) ->
                    compared first second -1

                ( ">", [ first, second ] ) ->
                    compared second first -1

                ( "<=", [ first, second ] ) ->
                    compared first second 0

                ( ">=", [ first, second ] ) ->
                    compared second first 0

                ( "Quantity.lessThan", [ second, first ] ) ->
                    compared first second -1

                ( "Quantity.greaterThan", [ second, first ] ) ->
                    compared second first -1

                ( "Quantity.lessThanOrEqualTo", [ second, first ] ) ->
                    compared first second 0

                ( "Quantity.greaterThanOrEqualTo", [ second, first ] ) ->
                    compared second first 0

                ( "==", [ first, second ] ) ->
                    equal first second holds

                ( "/=", [ first, second ] ) ->
                    equal first second (not holds)

                ( "String.startsWith", [ start, text ] ) ->
                    longerThan start text holds facts

                ( "String.endsWith", [ end, text ] ) ->
                    longerThan end text holds facts

                ( "String.contains", [ inside, text ] ) ->
                    longerThan inside text holds facts

                ( _, [ inside ] ) ->
                    if String.endsWith ".isEmpty" function then
                        if holds then
                            isZero (collectionLength inside) facts

                        else
                            withFact (collectionLength inside |> plusConstant -1) facts

                    else
                        facts

                ( _, [ key, collection ] ) ->
                    if holds && String.endsWith ".member" function then
                        withMember key collection facts

                    else
                        facts

                _ ->
                    facts

        _ ->
            facts


longerThan : Term -> Term -> Bool -> Facts -> Facts
longerThan inside text holds facts =
    if holds then
        withFact (minus (collectionLength inside) (collectionLength text)) facts

    else
        facts


isEmpty : Term -> Bool
isEmpty (Term _ _ node) =
    case node of
        Items [] ->
            True

        Constant (Text "") ->
            True

        Applied function _ [] ->
            String.endsWith ".empty" function

        _ ->
            False


{-| The same facts, and that these top level numbers are 1 or more.
-}
withPositive : Set String -> Facts -> Facts
withPositive names facts =
    { facts | positive = names }


withMember : Term -> Term -> Facts -> Facts
withMember key collection facts =
    { facts | members = Set.insert ( nameOf key, nameOf collection ) facts.members }


{-| Whether a sum is 0 or more, where these facts hold.
-}
prove : Facts -> Linear -> Bool
prove facts sum =
    proveWith 2 facts sum


{-| `depth` is how many times over a fact may need another to be proved, as `x // 2 >= 0` needs `x >= 0`.
-}
proveWith : Int -> Facts -> Linear -> Bool
proveWith depth facts sum =
    if Dict.isEmpty sum.times then
        sum.constant >= 0

    else if depth <= 0 then
        False

    else
        let
            certain : List Linear
            certain =
                List.concatMap (notZeroFact (depth - 1) facts) facts.notZero ++ facts.atLeastZero
        in
        isSumOf (certain ++ atomFacts 3 (depth - 1) { facts | atLeastZero = certain } Set.empty (sum :: certain)) 4 sum


{-| A number that is 0 or more and isn't 0 is 1 or more.
-}
notZeroFact : Int -> Facts -> Linear -> List Linear
notZeroFact depth facts sum =
    let
        others : Facts
        others =
            { facts | notZero = [] }

        opposite : Linear
        opposite =
            minus sum (exactly 0)
    in
    if proveWith depth others sum then
        [ plusConstant -1 sum ]

    else if proveWith depth others opposite then
        [ plusConstant -1 opposite ]

    else
        []


{-| Whether a sum is so many times some of the facts, and something that is 0 or more. All the
numbers are whole ones, so more than -1 is 0 or more.
-}
isSumOf : List Linear -> Int -> Linear -> Bool
isSumOf facts stepsLeft sum =
    case Dict.toList sum.times of
        [] ->
            sum.constant > -0.999

        ( name, { count } ) :: _ ->
            (stepsLeft > 0)
                && List.any
                    (\fact ->
                        case Dict.get name fact.times of
                            Just inFact ->
                                (inFact.count * count > 0)
                                    && isSumOf facts (stepsLeft - 1) (plus -(count / inFact.count) fact sum)

                            Nothing ->
                                False
                    )
                    facts


{-| What always holds for the values in these sums, and for those in what holds for them, `rounds` times.
-}
atomFacts : Int -> Int -> Facts -> Set String -> List Linear -> List Linear
atomFacts rounds depth facts done sums =
    if rounds <= 0 then
        []

    else
        let
            new : Dict String Atom
            new =
                List.foldl
                    (\sum soFar ->
                        Dict.foldl
                            (\name { atom } soFar2 ->
                                if Set.member name done then
                                    soFar2

                                else
                                    Dict.insert name atom soFar2
                            )
                            soFar
                            sum.times
                    )
                    Dict.empty
                    sums

            found : List Linear
            found =
                Dict.values new |> List.concatMap (atomFact depth facts)
        in
        if List.isEmpty found then
            []

        else
            found ++ atomFacts (rounds - 1) depth facts (Dict.foldl (\name _ -> Set.insert name) done new) found


atomFact : Int -> Facts -> Atom -> List Linear
atomFact depth facts atom =
    let
        self : Linear
        self =
            single atom

        isAtLeast : Float -> Linear -> Bool
        isAtLeast least sum =
            proveWith depth facts (plusConstant -least sum)
    in
    case atom of
        Length (Term _ _ node) ->
            self
                :: (case node of
                        Applied function _ arguments ->
                            shorterFacts isAtLeast facts self function arguments

                        PartOf (Item _) (Term _ _ (Applied function _ [ _, whole ])) ->
                            if String.endsWith ".partition" function then
                                [ minus self (collectionLength whole) ]

                            else
                                []

                        _ ->
                            []
                   )

        Value (Term _ _ (Applied function _ [ first, second ])) ->
            let
                -- The rounded result of dividing `top` by `by`.
                divided : Linear -> Float -> List Linear
                divided top by =
                    if by >= 1 && isAtLeast 0 top then
                        [ self
                        , plus -by self top
                        , plus by self (minus top (exactly (by - 1)))
                        ]
                            ++ (if by >= 2 && isAtLeast 1 top then
                                    [ minus self top |> plusConstant -1 ]

                                else
                                    []
                               )

                    else
                        []
            in
            case ( function, linear first, linear second ) of
                ( "Basics.min", a, b ) ->
                    [ minus self a, minus self b ]

                ( "Quantity.min", a, b ) ->
                    [ minus self a, minus self b ]

                ( "Basics.max", a, b ) ->
                    [ minus a self, minus b self ]

                ( "Quantity.max", a, b ) ->
                    [ minus a self, minus b self ]

                ( "Basics.modBy", by, _ ) ->
                    if isAtLeast 1 by then
                        [ self, minus self by |> plusConstant -1 ]

                    else
                        []

                ( "Bitwise.and", a, b ) ->
                    if isAtLeast 0 a then
                        [ self, minus self a ]

                    else if isAtLeast 0 b then
                        [ self, minus self b ]

                    else
                        []

                ( "//", top, by ) ->
                    if Dict.isEmpty by.times then
                        divided top by.constant

                    else
                        []

                ( "Bitwise.shiftRightBy", by, top ) ->
                    if Dict.isEmpty by.times then
                        divided top (2 ^ by.constant)

                    else
                        []

                ( "Bitwise.shiftRightZfBy", by, top ) ->
                    if Dict.isEmpty by.times then
                        self :: divided top (2 ^ by.constant)

                    else
                        []

                ( "*", a, b ) ->
                    if isAtLeast 0 a && isAtLeast 0 b then
                        [ self ]

                    else
                        []

                _ ->
                    []

        Value (Term _ _ (Applied function _ [])) ->
            if Set.member function facts.positive then
                [ plusConstant -1 self ]

            else
                []

        Value (Term _ _ (Applied "Basics.clamp" _ [ low, high, _ ])) ->
            [ minus (linear low) self, minus self (linear high) ]

        Value (Term _ _ (Applied "Basics.abs" _ _)) ->
            [ self ]

        Value (Term _ _ (PartOf (Argument "OneOrGreater" 0) _)) ->
            [ plusConstant -1 self ]

        Value _ ->
            []


shorterFacts : (Float -> Linear -> Bool) -> Facts -> Linear -> String -> List Term -> List Linear
shorterFacts isAtLeast facts self function arguments =
    case List.reverse arguments of
        whole :: before ->
            let
                length : Linear
                length =
                    collectionLength whole

                isShorter : Linear
                isShorter =
                    minus self length

                -- At least one is taken off, if there is one.
                takesOne : Linear -> List Linear
                takesOne count =
                    if isAtLeast 1 count && isAtLeast 1 length then
                        [ plusConstant -1 isShorter, isShorter ]

                    else
                        [ isShorter ]
            in
            if Set.member function shorter then
                case ( function, List.map linear before ) of
                    ( "List.drop", [ count ] ) ->
                        takesOne count

                    ( "String.dropLeft", [ count ] ) ->
                        takesOne count

                    ( "String.dropRight", [ count ] ) ->
                        takesOne count

                    ( "String.slice", [ _, start ] ) ->
                        takesOne start

                    ( "Array.slice", [ _, start ] ) ->
                        takesOne start

                    ( "FlatArray.slice", [ _, start ] ) ->
                        takesOne start

                    ( "List.take", [ count ] ) ->
                        if isAtLeast 0 count then
                            [ isShorter, minus self count ]

                        else
                            [ isShorter ]

                    ( "String.left", [ count ] ) ->
                        if isAtLeast 0 count then
                            [ isShorter, minus self count ]

                        else
                            [ isShorter ]

                    _ ->
                        if
                            String.endsWith ".remove" function
                                && List.any (\key -> Set.member ( nameOf key, nameOf whole ) facts.members) before
                        then
                            [ plusConstant -1 isShorter ]

                        else
                            [ isShorter ]

            else if String.endsWith ".insert" function then
                [ plusConstant 1 isShorter ]

            else
                []

        [] ->
            []


{-| Whether `after` is below `before`, which is 1 or more: a number that can't go on getting smaller.
-}
provesSmaller : Facts -> Linear -> Linear -> Bool
provesSmaller facts before after =
    prove facts (plusConstant -1 before)
        && List.all (\option -> prove facts (minus option before |> plusConstant -1)) (alternatives 4 after)
