module QualifiedImportsTest exposing (all)

import QualifiedImports exposing (rule)
import Review.Test
import Test exposing (Test, describe, test)


message : String -> String
message wanted =
    "Write `" ++ wanted ++ "`, and what it gives qualified"


details : List String -> String -> List String
details last name =
    ("Imports have no alias and expose nothing, but for a type named like its module (`import Dict exposing (Dict)`), which is written unqualified, and so is its constructor (`import Quantity exposing (Quantity(..))`). Everything else this module gives is written with its full name (`" ++ name ++ ".x`). The Code app hides imports and adds them from the names the code uses.") :: last


fixable : String -> List String
fixable =
    details [ "The fix rewrites the import and the uses of the alias and of the exposed names." ]


all : Test
all =
    describe "QualifiedImports"
        [ test "allows plain imports" <|
            \() ->
                """module A exposing (a)
import Dict exposing (Dict)
import Json.Encode
a : Dict Int Json.Encode.Value
a = Dict.empty
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        , test "writes a type named like its module unqualified" <|
            \() ->
                """module A exposing (a)
import Dict
a : Dict.Dict Int (Maybe Int)
a = Dict.empty
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ Review.Test.error
                            { message = message "import Dict exposing (Dict)"
                            , details = fixable "Dict"
                            , under = "import Dict"
                            }
                            |> Review.Test.whenFixed """module A exposing (a)
import Dict exposing (Dict)
a : Dict Int (Maybe Int)
a = Dict.empty
"""
                        ]
        , test "writes the constructor of a type named like its module unqualified" <|
            \() ->
                [ """module A exposing (a)
import Q
a : Q.Q -> Int
a (Q.Q n) = n
""", "module Q exposing (Q(..))\ntype Q = Q Int\n" ]
                    |> Review.Test.runOnModules rule
                    |> Review.Test.expectErrorsForModules
                        [ ( "A"
                          , [ Review.Test.error
                                { message = message "import Q exposing (Q(..))"
                                , details = fixable "Q"
                                , under = "import Q"
                                }
                                |> Review.Test.whenFixed """module A exposing (a)
import Q exposing (Q(..))
a : Q -> Int
a (Q n) = n
"""
                            ]
                          )
                        ]
        , test "keeps a constructor of another type qualified" <|
            \() ->
                [ """module A exposing (a)
import E
a : E.Piece -> Int
a p =
    case p of
        E.E n -> n
        E.T -> 0
""", "module E exposing (Piece(..))\ntype Piece = E Int | T\n" ]
                    |> Review.Test.runOnModules rule
                    |> Review.Test.expectNoErrors
        , test "doesn't expose a type named like its module that isn't used" <|
            \() ->
                """module A exposing (a)
import Dict exposing (Dict)
a = Dict.empty
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ Review.Test.error
                            { message = message "import Dict"
                            , details = fixable "Dict"
                            , under = "import Dict exposing (Dict)"
                            }
                            |> Review.Test.whenFixed """module A exposing (a)
import Dict
a = Dict.empty
"""
                        ]
        , test "rewrites an alias" <|
            \() ->
                """module A exposing (a)
import Json.Encode as E
a : E.Value
a = E.list E.int [ 1 ]
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ Review.Test.error
                            { message = message "import Json.Encode"
                            , details = fixable "Json.Encode"
                            , under = "import Json.Encode as E"
                            }
                            |> Review.Test.whenFixed """module A exposing (a)
import Json.Encode
a : Json.Encode.Value
a = Json.Encode.list Json.Encode.int [ 1 ]
"""
                        ]
        , test "qualifies exposed types and constructors, in patterns and lets too" <|
            \() ->
                [ """module A exposing (a)
import Dict exposing (Dict)
import B exposing (T(..), R)
a : Dict Int T -> R
a d =
    case Dict.get 1 d of
        Just (X y) ->
            let
                f : T -> T
                f (X z) = X z
            in
            R (f (X y))
        _ ->
            R Y
""", moduleB ]
                    |> Review.Test.runOnModules rule
                    |> Review.Test.expectErrorsForModules
                        [ ( "A"
                          , [ Review.Test.error
                                { message = message "import B"
                                , details = fixable "B"
                                , under = "import B exposing (T(..), R)"
                                }
                                |> Review.Test.whenFixed """module A exposing (a)
import Dict exposing (Dict)
import B
a : Dict Int B.T -> B.R
a d =
    case Dict.get 1 d of
        Just (B.X y) ->
            let
                f : B.T -> B.T
                f (B.X z) = B.X z
            in
            B.R (f (B.X y))
        _ ->
            B.R B.Y
"""
                            ]
                          )
                        ]
        , test "keeps default imports unqualified" <|
            \() ->
                """module A exposing (a)
import Maybe exposing (Maybe(..))
a : Maybe Int
a = Just 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ Review.Test.error
                            { message = message "import Maybe"
                            , details = fixable "Maybe"
                            , under = "import Maybe exposing (Maybe(..))"
                            }
                            |> Review.Test.whenFixed """module A exposing (a)
import Maybe
a : Maybe Int
a = Just 1
"""
                        ]
        , test "reports an exposed operator without a fix" <|
            \() ->
                """module A exposing (a)
import Parser exposing ((|.))
a = 1
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ Review.Test.error
                            { message = message "import Parser"
                            , details = details [ "An exposed operator can't be written qualified, so this needs rewriting by hand." ] "Parser"
                            , under = "import Parser exposing ((|.))"
                            }
                        ]
        ]


moduleB : String
moduleB =
    """module B exposing (T(..), R)
type T = X Int | Y
type alias R = { t : T }
"""
