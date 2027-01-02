module CodeOptionsTest exposing (suite)

import App
import Code
import Code.Types
import Coord
import Expect
import GithubApiKey
import Keyboard
import Test exposing (Test)
import TestEvent
import TextInput
import TypeCheck
import Ui
import UiId exposing (UiId)


{-| A token as GitHub could have given it.
-}
token : String
token =
    "github_pat_" ++ String.repeat 82 "a"


suite : Test
suite =
    Test.describe "The GitHub token in the Code app's options"
        [ Test.test "only what looks like a token is one"
            (\_ ->
                List.map (\text -> Maybe.map GithubApiKey.toString (GithubApiKey.fromString text))
                    [ token
                    , " " ++ token ++ "\n"
                    , ""
                    , "ghp_tooshort"
                    , token ++ " x"
                    , "password" ++ String.repeat 40 "a"
                    ]
                    |> Expect.equal [ Just token, Just token, Nothing, Nothing, Nothing, Nothing ]
            )
        , Test.test "Save change saves the token typed"
            (\_ -> options |> typed token |> click Code.Types.SaveTokenButton |> saved |> Expect.equal (Just token))
        , Test.test "Enter saves it too"
            (\_ -> options |> typed token |> press Keyboard.Enter |> saved |> Expect.equal (Just token))
        , Test.test "typing it without saving keeps none"
            (\_ -> options |> typed token |> saved |> Expect.equal Nothing)
        , Test.test "what isn't a token isn't saved over one"
            (\_ ->
                options
                    |> typed token
                    |> press Keyboard.Enter
                    |> typed "nonsense"
                    |> press Keyboard.Enter
                    |> saved
                    |> Expect.equal (Just token)
            )
        , Test.test "an emptied box removes it"
            (\_ ->
                options
                    |> typed token
                    |> press Keyboard.Enter
                    |> typed ""
                    |> click Code.Types.SaveTokenButton
                    |> saved
                    |> Expect.equal Nothing
            )
        , Test.test "Escape closes the options, which open again with the saved token in the box"
            (\_ ->
                let
                    closed : ( Code.Model, Ui.Model UiId )
                    closed =
                        options
                            |> typed token
                            |> press Keyboard.Enter
                            |> typed "not saved"
                            |> press Keyboard.Escape

                    ( _, reopened ) =
                        click Code.Types.OptionsButton closed
                in
                ( (Tuple.first closed).showOptions, Code.tokenText reopened )
                    |> Expect.equal ( False, token )
            )
        ]


options : ( Code.Model, Ui.Model UiId )
options =
    click Code.Types.OptionsButton ( Code.init, Ui.init )


saved : ( Code.Model, Ui.Model UiId ) -> Maybe String
saved ( model, _ ) =
    Maybe.map GithubApiKey.toString model.githubApiKey


{-| As if the box held only `text`.
-}
typed : String -> ( Code.Model, Ui.Model UiId ) -> ( Code.Model, Ui.Model UiId )
typed text ( model, uiState ) =
    ( model
    , Ui.insertElement (UiId.Code Code.Types.TokenInput) (Ui.TextInputState (TextInput.withText text)) uiState
    )


click : Code.Types.UiId -> ( Code.Model, Ui.Model UiId ) -> ( Code.Model, Ui.Model UiId )
click id ( model, uiState ) =
    Code.onClick [] TypeCheck.emptyCache (event uiState) id model |> after uiState


press : Keyboard.Key -> ( Code.Model, Ui.Model UiId ) -> ( Code.Model, Ui.Model UiId )
press key ( model, uiState ) =
    Code.onKey TypeCheck.emptyCache (event uiState) { key = key, repeat = False } model |> after uiState


event : Ui.Model UiId -> App.Event Code.Types.UiId
event uiState =
    let
        sized : App.Event Code.Types.UiId
        sized =
            TestEvent.sized (Coord.xy 900 700)
    in
    { sized | uiState = uiState.uiState, focus = Maybe.andThen codeId uiState.focus }


codeId : UiId -> Maybe Code.Types.UiId
codeId id =
    case id of
        UiId.Code codeUiId ->
            Just codeUiId

        _ ->
            Nothing


after : Ui.Model UiId -> ( Code.Model, Code.OutMsg ) -> ( Code.Model, Ui.Model UiId )
after uiState ( model, outMsg ) =
    case outMsg of
        Code.Changed changed _ ->
            ( model, changed )

        Code.NoOutMsg ->
            ( model, uiState )

        Code.KeyUsed ->
            ( model, uiState )

        Code.FindCalls _ ->
            ( model, uiState )
