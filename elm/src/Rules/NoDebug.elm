module Rules.NoDebug exposing (inTests, rule)

{-| Reports `Debug.toString` and `Debug.todo`. `Debug.toString` shows what is in a value of any
type, such as the text boxes of every app (Ui.UiState), so no app may use it. `Debug.todo`
crashes.
-}

import Rules.Ast
import Rules.Local


rule : Rules.Local.LocalRule Rules.Ast.Typed
rule =
    { name = "NoDebug"
    , find = \_ declaration -> find (\use -> use.info.origin == Rules.Ast.DefinedIn "Debug") declaration
    , fix = Nothing
    }


{-| In code that is only parsed, where the name is as it is written.
-}
inTests : Rules.Ast.Declaration Rules.Ast.Region () -> List Rules.Local.Problem
inTests =
    find (\use -> use.reference.qualifier == "Debug")


find :
    (Rules.Ast.NameUse Rules.Ast.Region info -> Bool)
    -> Rules.Ast.Declaration Rules.Ast.Region info
    -> List Rules.Local.Problem
find isDebug declaration =
    Rules.Ast.declarationNames declaration
        |> List.filter (\use -> List.member use.reference.name [ "toString", "todo" ] && isDebug use)
        |> List.map
            (\use ->
                { region = use.region
                , message = "`Debug." ++ use.reference.name ++ "` can't be used"
                , details =
                    [ if use.reference.name == "todo" then
                        "It crashes the program."

                      else
                        "It shows what is in a value of any type, the ones made to keep that private too. Write a function that gives the text."
                    ]
                , fixable = False
                }
            )
