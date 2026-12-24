module Evergreen.V60.Rules.OnlyOwnUiIds exposing (..)

{-| Reports a module making a `UiId` that isn't its own, so that an app can't show another
app's button, or the system's, as if it were its own.

An app's ids are the variant of `UiId` named after it (`UiId.Paint` for `Paint.elm` and
`Paint/*.elm`). The variants that aren't an app's (`UiId.PowerOffButton`) can only be made
by the modules the rule is given.

    -- reported in Paint.elm
    UiId.Code Code.Types.CommitButton
    UiId.Code
    UiId.PowerOffButton
    Network.uiId Network.Types.PasswordInput

    -- fine in Paint.elm
    UiId.Paint Paint.Types.Canvas
    \id -> Ui.button { id = id, pad = pad } (Ui.text "Any id it is given")
    case uiState.focus of
        Just (UiId.Code _) -> ...

The last reported one makes the id through another module: a function or value that makes an
app's ids, itself or through what it uses, can only be used by that app.

A new module is checked without being added here: it has no ids of its own unless `UiId`
has a variant named after it.

-}

import Dict exposing (Dict)
import Evergreen.V60.Rules.Ast
import Set exposing (Set)


{-| What a declaration uses. `apps`, for the type `UiId`: its variants that hold the ids of the app
they are named after.
-}
type alias Collected =
    { apps : List String, uses : List Use }


{-| A top level value of Elm OS's used (not a package's). `isId` is for a constructor of `UiId`, or anything else of UiId.elm
that could make one: everything but the constructors of its other types (`UiId.CodeApp`).
-}
type alias Use =
    { moduleName : String, name : String, isId : Bool, region : Evergreen.V60.Rules.Ast.Region }



-- COLLECTING
-- CHECKING
