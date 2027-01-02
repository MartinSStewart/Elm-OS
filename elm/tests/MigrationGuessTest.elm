module MigrationGuessTest exposing (suite)

{-| What a migration has where the types don't match: a likely answer, marked with `Unimplemented`
so that it doesn't compile until someone has looked at it (WireGen.Generate).
-}

import Expect
import Test exposing (Test)
import WireGen.Generate


suite : Test
suite =
    Test.describe "Guesses in migrations"
        [ Test.test "a new field is what the program's init gives it"
            (\_ ->
                has "    , speed = Unimplemented {- speed is new in version 2, so this is a guess: -} 0.5\n"
            )
        , Test.test "with a name of the module's own in full"
            (\_ ->
                has
                    "    , notice = Unimplemented {- notice is new in version 2, so this is a guess: -} Evergreen.V2.Main.Quiet\n"
            )
        , Test.test "and by the init's name if it's more than that"
            (\_ ->
                has
                    "    , size = Unimplemented {- size is new in version 2, so this is a guess: -} Evergreen.V2.Main.init.size\n"
            )
        , Test.test "without an init for the record, it's one for its type, or empty"
            (\_ ->
                has
                    "{ name = old.name\n    , notes = Unimplemented {- notes is new in version 2, so this is a guess: -} []\n    , kind = Unimplemented {- kind is new in version 2, so this is a guess: -} Evergreen.V2.Main.NoKind\n    , search = Unimplemented {- search is new in version 2, so this is a guess: -} Evergreen.V2.Main.noSearch\n    , colour = Unimplemented {- colour is new in version 2 -}\n    }"
            )
        , Test.test "a renamed field is the one that's gone"
            (\_ ->
                has
                    "    { openFiles = Unimplemented {- openFiles is new in version 2 and files is gone, so this is a guess: -} (List.map migrate_Main_File old.files)\n"
            )
        , Test.test "a type that moved and changed is converted, and marked once"
            (\_ ->
                has
                    "migrate_Git_Commit : Unimplemented {- Git.Commit is new in version 2, so this is a guess: -} Evergreen.V1.History.Commit -> Evergreen.V2.Git.Commit\n"
            )
        , Test.test "one that only moved isn't marked"
            (\_ ->
                has "migrate_Git_Branch : Evergreen.V1.History.Branch -> Evergreen.V2.Git.Branch\n"
            )
        , Test.test "a value put in a type of its own is marked once too, not where it's used"
            (\_ ->
                Expect.all
                    [ \_ ->
                        has
                            "migrate_Git_Id : Unimplemented {- Git.Id is new in version 2, so this is a guess: -} String -> Evergreen.V2.Git.Id\nmigrate_Git_Id old =\n    Evergreen.V2.Git.Id old"
                    , \_ -> has "    { id = migrate_Git_Id old.id\n"
                    , \_ -> has "    , picked = Maybe.map migrate_Git_Id old.picked\n"
                    ]
                    ()
            )
        , Test.test "a variant that's gone is the one that can hold the same and has a similar name"
            (\_ ->
                has
                    "        Evergreen.V1.Main.Map w3_x0 ->\n            Unimplemented {- Map is gone in version 2, so this is a guess: -} (Evergreen.V2.Main.WorldMap w3_x0)"
            )
        , Test.test "but not if there's no telling"
            (\_ ->
                has "        Evergreen.V1.Main.Paint ->\n            Unimplemented {- Paint is gone in version 2 -}"
            )
        , Test.test "one with another argument gets that"
            (\_ ->
                has
                    "        Evergreen.V1.Main.Reader w3_x0 ->\n            Unimplemented {- Reader's arguments changed in version 2, so this is a guess: -} (Evergreen.V2.Main.Reader w3_x0 False)"
            )
        , Test.test "for an element that's gone any id does"
            (\_ ->
                has
                    "        Evergreen.V1.Main.CloseButton ->\n            Unimplemented {- CloseButton is gone in version 2. Any id will do, such as: -} Evergreen.V2.Main.OpenButton"
            )
        , Test.test "a type that became something else altogether has no guess"
            (\_ ->
                has "    , scroll = Unimplemented {- was List Int, is String -}\n"
            )
        ]


{-| Whether the migration has some code. If not, the failure shows the migration.
-}
has : String -> Expect.Expectation
has code =
    case migration () of
        Ok source ->
            if String.contains code source then
                Expect.pass

            else
                Expect.fail ("Not there:\n\n" ++ code ++ "\n\nin\n\n" ++ source)

        Err problems ->
            Expect.fail (String.join "\n" problems)


{-| The migration `make migration` writes for the second version of a small program.
-}
migration : () -> Result (List String) String
migration () =
    WireGen.Generate.freeze options Nothing oldProgram
        |> Result.andThen (\frozen -> WireGen.Generate.freeze options Nothing (newProgram ++ frozen))
        |> Result.map
            (\files ->
                List.filter (\file -> file.path == "Evergreen/Migrate/V2.elm") files
                    |> List.map .source
                    |> String.concat
            )


options : WireGen.Generate.Options
options =
    { entry = "ElmOs", config = "Main.config", model = "Main.Model", msg = "Main.Msg", draft = False, debug = True }


oldProgram : List WireGen.Generate.SourceFile
oldProgram =
    [ { path = "Main.elm"
      , source =
            """module Main exposing (..)

import History


type alias Model =
    { files : List File
    , picked : Maybe String
    , commits : List History.Commit
    , branch : History.Branch
    , item : Item
    , focus : Maybe UiId
    , app : App
    , scroll : List Int
    }


type File
    = File String


type alias Item =
    { name : String }


type UiId
    = OpenButton
    | CloseButton


type App
    = Map Int
    | Paint
    | Reader String


init : Model
init =
    { files = []
    , picked = Nothing
    , commits = []
    , branch = History.Branch "main"
    , item = { name = "" }
    , focus = Nothing
    , app = Paint
    , scroll = []
    }
"""
      }
    , { path = "History.elm"
      , source =
            """module History exposing (..)


type alias Commit =
    { id : String
    , title : String
    }


type Branch
    = Branch String
    | Detached
"""
      }
    ]


newProgram : List WireGen.Generate.SourceFile
newProgram =
    [ { path = "Main.elm"
      , source =
            """module Main exposing (..)

import Git


type alias Model =
    { openFiles : List File
    , picked : Maybe Git.Id
    , commits : List Git.Commit
    , branch : Git.Branch
    , item : Item
    , focus : Maybe UiId
    , app : App
    , speed : Float
    , notice : Notice
    , size : ( Int, Int )
    , scroll : String
    }


type File
    = File String
    | Folder


type Notice
    = Loud
    | Quiet


type alias Item =
    { name : String
    , notes : List String
    , kind : Kind
    , search : Search
    , colour : Colour
    }


type Kind
    = Big
    | NoKind


type alias Search =
    { text : String }


noSearch : Search
noSearch =
    { text = "" }


type Colour
    = Red
    | Green


type UiId
    = OpenButton
    | SaveButton
    | UndoButton


type App
    = WorldMap Int
    | Writer
    | Photos
    | Reader String Bool


init : Model
init =
    { openFiles = []
    , picked = Nothing
    , commits = []
    , branch = Git.Branch "main"
    , item = { name = "", notes = [], kind = NoKind, search = noSearch, colour = Red }
    , focus = Nothing
    , app = Writer
    , speed = 0.5
    , notice = Quiet
    , size =
        ( 640
        , 480
        )
    , scroll = ""
    }
"""
      }
    , { path = "Git.elm"
      , source =
            """module Git exposing (..)


type Id
    = Id String


type alias Commit =
    { id : Id
    , title : String
    , body : String
    }


type Branch
    = Branch String
    | Detached
"""
      }
    ]
