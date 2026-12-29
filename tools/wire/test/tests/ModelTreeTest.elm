module ModelTreeTest exposing (suite)

import Dict exposing (Dict)
import Expect
import Generated.ModelTree
import LargeData exposing (LargeData)
import ModelTree exposing (Node, Shown(..))
import Sub.Things as Things
import Test exposing (Test, describe, test)
import WireApp


root : WireApp.Model -> Node WireApp.Model
root model =
    Generated.ModelTree.model (ModelTree.Put identity) model


{-| The node the labels lead to, from the Model's.
-}
find : List String -> Node root -> Maybe (Node root)
find labels node =
    case labels of
        [] ->
            Just node

        label :: rest ->
            case ModelTree.show node of
                BranchNode branch ->
                    branch.children ()
                        |> List.filter (\( l, _ ) -> l == label)
                        |> List.head
                        |> Maybe.andThen (\( _, child ) -> find rest (child ()))

                _ ->
                    Nothing


edit : List String -> String -> WireApp.Model -> Maybe WireApp.Model
edit labels text model =
    case Maybe.map ModelTree.show (find labels (root model)) of
        Just (LeafNode leaf) ->
            Maybe.andThen (\f -> f text) leaf.edit

        _ ->
            Nothing


previewOf : List String -> WireApp.Model -> Maybe String
previewOf labels model =
    find labels (root model) |> Maybe.map ModelTree.preview


choose : List String -> String -> WireApp.Model -> Maybe WireApp.Model
choose labels name model =
    case Maybe.map ModelTree.show (find labels (root model)) of
        Just (BranchNode branch) ->
            branch.choices
                |> List.filter (\( n, _ ) -> n == name)
                |> List.head
                |> Maybe.map (\( _, made ) -> made ())

        _ ->
            Nothing


{-| A LargeData list of Ints, as the viewer shows it.
-}
large : List Int -> Node (LargeData (List Int))
large values =
    ModelTree.largeData (ModelTree.list ModelTree.int) (ModelTree.Put identity) (LargeData.set values)


{-| A list of `count` Ints, each its index, as the viewer shows it.
-}
numbers : Int -> Node (List Int)
numbers count =
    ModelTree.list ModelTree.int (ModelTree.Put identity) (List.range 0 (count - 1))


{-| The labels of a node's children.
-}
labelsOf : Node root -> List String
labelsOf node =
    case ModelTree.show node of
        BranchNode branch ->
            List.map Tuple.first (branch.children ())

        LeafNode _ ->
            []

        Opaque _ ->
            []


suite : Test
suite =
    describe "Generated.ModelTree"
        [ test "an Int field is edited from text" <|
            \_ ->
                edit [ "int" ] " 42 " WireApp.sample
                    |> Maybe.map .int
                    |> Expect.equal (Just 42)
        , test "text that isn't an Int is refused" <|
            \_ ->
                edit [ "int" ] "x" WireApp.sample
                    |> Expect.equal Nothing
        , test "a field of a record in a record" <|
            \_ ->
                edit [ "record", "inner", "b" ] "three" WireApp.sample
                    |> Maybe.map (.record >> .inner >> .b)
                    |> Expect.equal (Just "three")
        , test "an item of a list, inside a Just" <|
            \_ ->
                edit [ "list", "0", "1" ] "5" WireApp.sample
                    |> Maybe.map .list
                    |> Expect.equal (Just [ Just 5, Nothing ])
        , test "a dict's value, under its key" <|
            \_ ->
                edit [ "dict", "\"k\"", "1" ] "7" WireApp.sample
                    |> Maybe.andThen (\m -> previewOf [ "dict", "\"k\"", "1" ] m)
                    |> Expect.equal (Just "7")
        , test "a custom type changed to a variant that holds nothing" <|
            \_ ->
                choose [ "tree" ] "Leaf" WireApp.sample
                    |> Maybe.map .tree
                    |> Expect.equal (Just Things.Leaf)
        , test "a variant's summary shows its arguments" <|
            \_ ->
                previewOf [ "tree" ] WireApp.sample
                    |> Expect.equal (Just "Node 1 …")
        , test "a custom type of the Model's own module is opaque (it can't be imported)" <|
            \_ ->
                previewOf [ "kind" ] WireApp.sample
                    |> Expect.equal (Just "WireApp.Kind")
        , test "a Bool is a choice" <|
            \_ ->
                choose [ "bool" ] "False" WireApp.sample
                    |> Maybe.map .bool
                    |> Expect.equal (Just False)
        , test "an opaque type is shown the way its module says" <|
            \_ ->
                edit [ "opaque", "number" ] "9" WireApp.sample
                    |> Maybe.map (\m -> m.opaque == Things.opaque 7)
                    |> Expect.equal (Just False)
        , test "an opaque type's own tree reads its value" <|
            \_ ->
                previewOf [ "opaque", "number" ] WireApp.sample
                    |> Expect.equal (Just "7")
        , test "a LargeData's row says nothing of its value, so it isn't read until opened" <|
            \_ ->
                ModelTree.preview (large [])
                    |> Expect.equal "LargeData …"
        , test "an opened LargeData shows its value" <|
            \_ ->
                find [ "1", "0" ] (large [ 5 ])
                    |> Maybe.map ModelTree.preview
                    |> Expect.equal (Just "5")
        , test "a list of up to 100 opens onto its items" <|
            \_ ->
                labelsOf (numbers 100)
                    |> Expect.equal (List.map String.fromInt (List.range 0 99))
        , test "a longer list opens onto groups of 100" <|
            \_ ->
                labelsOf (numbers 250)
                    |> Expect.equal [ "0–99", "100–199", "200–249" ]
        , test "a very long list opens onto groups of groups" <|
            \_ ->
                labelsOf (numbers 10001)
                    |> Expect.equal [ "0–9999", "10000–10000" ]
        , test "a group opens onto its items, labelled with their indexes" <|
            \_ ->
                find [ "200–249", "249" ] (numbers 250)
                    |> Maybe.map ModelTree.preview
                    |> Expect.equal (Just "249")
        , test "an item in a group is changed where it is in the list" <|
            \_ ->
                case Maybe.map ModelTree.show (find [ "100–199", "150" ] (numbers 250)) of
                    Just (LeafNode leaf) ->
                        Maybe.andThen (\edit_ -> edit_ "-1") leaf.edit
                            |> Expect.equal (Just (List.range 0 149 ++ -1 :: List.range 151 249))

                    _ ->
                        Expect.fail "no item 150"
        , test "a long dict's value in a group is changed under its key" <|
            \_ ->
                let
                    values : Dict Int Int
                    values =
                        Dict.fromList (List.map (\i -> ( i, i )) (List.range 0 149))
                in
                case
                    ModelTree.dict ModelTree.int ModelTree.int (ModelTree.Put identity) values
                        |> find [ "100–149", "120" ]
                        |> Maybe.map ModelTree.show
                of
                    Just (LeafNode leaf) ->
                        Maybe.andThen (\edit_ -> edit_ "-1") leaf.edit
                            |> Expect.equal (Just (Dict.insert 120 -1 values))

                    _ ->
                        Expect.fail "no entry 120"
        , test "a generic type, recursive" <|
            \_ ->
                previewOf [ "tree", "2", "0", "1" ] WireApp.sample
                    |> Expect.equal (Just "2")
        ]
