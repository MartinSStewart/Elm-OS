module ModelViewer exposing
    ( Model
    , Out(..)
    , appSize
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , view
    )

{-| The Model viewer: the whole running Model as a tree, to look through and change.

Each row is a value: a record's field, a list's item, a variant's argument. Click a
record, list or custom type to open it; an open custom type also shows the variants
that hold nothing as buttons, which change it to that variant. Click a number, string
or character to change it: type the new value and press Enter.

The tree comes from elm/src/Generated/ModelTree.elm, which tools/wire writes from the
Model's types (see ModelTree.elm). An opaque type shows as its name, unless its module
says how to show it.

A change is made by a click or a key, which the host logs like any other, so it is
replayed after a restart like the rest of the Model. But nothing checks it: a value the
code never expected (a cursor past the end of its text, say) is saved all the same.

-}

import App
import Color exposing (Color)
import Coord exposing (Coord)
import Keyboard
import ModelTree
import ModelViewer.Types
import Set exposing (Set)
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units


type alias Model =
    { -- The values shown open, by their paths (see ModelTree.at).
      expanded : Set (List Int)

    -- The value being edited, in the edit box (ModelViewer.Types.EditInput), and whether
    -- the text in it was refused.
    , editing : Maybe { path : List Int, refused : Bool }
    }


init : Model
init =
    { expanded = Set.empty
    , editing = Nothing
    }


appSize : App.Limits
appSize =
    { min = Coord.xy 400 260
    , preferred = Coord.xy 720 620
    , max = Coord.xy 1400 1400
    }


{-| A click on the row of the value `path` leads to, in the tree `root`: opens or closes
it, or starts editing it, giving the text the edit box starts with.
-}
clickRow : List Int -> ModelTree.Node root -> Model -> ( Model, Maybe String )
clickRow path root model =
    case ModelTree.at path root of
        Just (ModelTree.BranchNode _) ->
            ( { model
                | expanded =
                    if Set.member path model.expanded then
                        Set.remove path model.expanded

                    else
                        Set.insert path model.expanded
              }
            , Nothing
            )

        Just (ModelTree.LeafNode leaf) ->
            case leaf.edit of
                Just _ ->
                    ( { model | editing = Just { path = path, refused = False } }, Just leaf.editText )

                Nothing ->
                    ( model, Nothing )

        Just (ModelTree.Opaque _) ->
            ( model, Nothing )

        Nothing ->
            ( model, Nothing )


{-| The root with the value `path` leads to changed to its `choice`th choice.
-}
choose : List Int -> Int -> ModelTree.Node root -> Maybe root
choose path choice root =
    case ModelTree.at path root of
        Just (ModelTree.BranchNode branch) ->
            case List.drop choice branch.choices of
                ( _, made ) :: _ ->
                    Just (made ())

                [] ->
                    Nothing

        _ ->
            Nothing


{-| The root with the value being edited changed to what `text` says, or Nothing when
it doesn't say a value of that type (so the model notes it was refused).
-}
save : String -> ModelTree.Node root -> Model -> Result Model root
save text root model =
    case model.editing of
        Just editing ->
            case ModelTree.at editing.path root of
                Just (ModelTree.LeafNode leaf) ->
                    case Maybe.andThen (\edit -> edit text) leaf.edit of
                        Just changed ->
                            Ok changed

                        Nothing ->
                            Err { model | editing = Just { editing | refused = True } }

                _ ->
                    Err { model | editing = Nothing }

        Nothing ->
            Err model


editStyle : Coord Units.UiPixels -> TextInput.Style
editStyle size =
    { font = Sprite.Mono
    , fontSize = App.bodySize
    , width = Units.ui (max 100 (Coord.xRaw size - 160))
    , masked = False
    }


small : Ui.Padding
small =
    Ui.padXY 6 3


{-| The window opened.
-}
onAppOpen : App.Event -> Model -> App.Update Model (Out root)
onAppOpen =
    App.unchanged


{-| The window closed: an edit in progress is dropped.
-}
onAppClose : App.Event -> Model -> App.Update Model (Out root)
onAppClose event model =
    App.unchanged event { model | editing = Nothing }


{-| What the Model viewer asks of the OS.
-}
type Out root
    = -- The whole Model (`root`) is now this one, edited.
      Replace root


{-| A click in the viewer. Takes the whole Model, as a tree, to show and edit.
-}
onClick : ModelTree.Node root -> App.Event -> ModelViewer.Types.UiId -> Model -> App.Update Model (Out root)
onClick root event id model =
    case id of
        ModelViewer.Types.Row path ->
            case clickRow path root model of
                ( viewer, Just text ) ->
                    let
                        update : App.Update Model (Out root)
                        update =
                            App.unchanged event viewer
                    in
                    { update | uiState = Ui.insertElement editId (Ui.TextInputState (TextInput.withText text)) update.uiState }
                        |> App.focus (Just editId)

                ( viewer, Nothing ) ->
                    App.unchanged event viewer

        ModelViewer.Types.Choice path choice ->
            case choose path choice root of
                Just changed ->
                    App.unchanged event model |> App.withEffects [ Replace changed ]

                Nothing ->
                    App.unchanged event model

        ModelViewer.Types.SaveButton ->
            saveTyped root event model

        ModelViewer.Types.CancelButton ->
            cancel event model

        ModelViewer.Types.EditInput ->
            App.unchanged event model

        ModelViewer.Types.ListViewport ->
            App.unchanged event model


{-| A key typed in the edit box: Enter saves, Escape cancels.
-}
onKey : ModelTree.Node root -> App.Event -> App.KeyPress -> Model -> App.Update Model (Out root)
onKey root event press model =
    if event.uiState.focus /= Just editId then
        App.unchanged event model

    else if not event.ctrl && press.key == Keyboard.Enter then
        saveTyped root event model

    else if not event.ctrl && press.key == Keyboard.Escape then
        cancel event model

    else
        App.singleLineKey { secret = False } editId event press model


{-| The value being edited changes to what the edit box says.
-}
saveTyped : ModelTree.Node root -> App.Event -> Model -> App.Update Model (Out root)
saveTyped root event model =
    case save (Ui.getTextInput editId event.uiState |> .current |> .text) root model of
        Ok changed ->
            cancel event model |> App.withEffects [ Replace changed ]

        Err viewer ->
            App.unchanged event viewer


cancel : App.Event -> Model -> App.Update Model (Out root)
cancel event model =
    App.unchanged event { model | editing = Nothing } |> App.focus Nothing


editId : UiId
editId =
    UiId.ModelViewer ModelViewer.Types.EditInput


view : UiId -> ModelTree.Node root -> Model -> Coord Units.UiPixels -> Ui.Element UiId
view closeApp root model size =
    App.smallWindow2
        { title = "Model", close = closeApp }
        (\target ->
            Ui.columnFromBottom 8
                [ Ui.viewport2 (UiId.ModelViewer ModelViewer.Types.ListViewport) (Ui.fixed2 (Ui.column 0 (children model 0 [] root)))

                -- Below the rows, so starting to edit doesn't move the one clicked.
                , Ui.fixed2 (editBar root model size)
                ]
                target
        )
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


{-| What is being edited, the edit box, Save and Cancel; or how to edit, when nothing is.
-}
editBar : ModelTree.Node root -> Model -> Coord Units.UiPixels -> Ui.Element UiId
editBar root model size =
    case model.editing of
        Just editing ->
            Ui.column 4
                [ Ui.colorText
                    (if editing.refused then
                        Color.errorColor

                     else
                        Color.dimTextColor
                    )
                    (if editing.refused then
                        "That isn't a value of this type. Enter to save, Escape to cancel."

                     else
                        "Editing " ++ pathName editing.path root ++ ". Enter to save, Escape to cancel."
                    )
                , Ui.row 4
                    [ Ui.textInput
                        { id = UiId.ModelViewer ModelViewer.Types.EditInput, style = editStyle size, isValid = not editing.refused }
                    , Ui.button { id = UiId.ModelViewer ModelViewer.Types.SaveButton, pad = small } (Ui.text "Save")
                    , Ui.button { id = UiId.ModelViewer ModelViewer.Types.CancelButton, pad = small } (Ui.text "Cancel")
                    ]
                ]

        Nothing ->
            Ui.colorText Color.dimTextColor "Click a value to open it or change it."


{-| The labels along `path`, as `field.3.name`.
-}
pathName : List Int -> ModelTree.Node root -> String
pathName path root =
    case path of
        [] ->
            "the Model"

        i :: rest ->
            case ModelTree.show root of
                ModelTree.BranchNode branch ->
                    case List.drop i branch.children of
                        ( label, child ) :: _ ->
                            case rest of
                                [] ->
                                    label

                                _ ->
                                    label ++ "." ++ pathName rest (child ())

                        [] ->
                            "?"

                ModelTree.LeafNode _ ->
                    "?"

                ModelTree.Opaque _ ->
                    "?"


{-| The rows of a value's children, `depth` levels in, and those of the ones that are open.
-}
children : Model -> Int -> List Int -> ModelTree.Node root -> List (Ui.Element UiId)
children model depth path node =
    case ModelTree.show node of
        ModelTree.BranchNode branch ->
            List.indexedMap (\i ( label, child ) -> rows model depth (path ++ [ i ]) label (child ())) branch.children
                |> List.concat

        ModelTree.LeafNode _ ->
            []

        ModelTree.Opaque _ ->
            []


rows : Model -> Int -> List Int -> String -> ModelTree.Node root -> List (Ui.Element UiId)
rows model depth path label node =
    let
        isOpen =
            Set.member path model.expanded
    in
    case ModelTree.show node of
        ModelTree.BranchNode branch ->
            row depth
                (Ui.button
                    { id = UiId.ModelViewer (ModelViewer.Types.Row path), pad = small }
                    (line
                        (if isOpen then
                            "- "

                         else
                            "+ "
                        )
                        label
                        Color.textColor
                        branch.summary
                    )
                )
                :: (if isOpen then
                        choiceRow depth path branch.summary branch.choices
                            ++ children model (depth + 1) path node

                    else
                        []
                   )

        ModelTree.LeafNode leaf ->
            [ row depth
                (case leaf.edit of
                    Just _ ->
                        Ui.button
                            { id = UiId.ModelViewer (ModelViewer.Types.Row path), pad = small }
                            (line "  " label Color.linkColor leaf.text)

                    Nothing ->
                        Ui.el { pad = small, style = Ui.NoBorderOrFill } (line "  " label Color.textColor leaf.text)
                )
            ]

        ModelTree.Opaque name ->
            [ row depth (Ui.el { pad = small, style = Ui.NoBorderOrFill } (line "  " label Color.dimTextColor name)) ]


{-| Buttons for the variants an open custom type can be changed to, other than the one
it is.
-}
choiceRow : Int -> List Int -> String -> List ( String, () -> root ) -> List (Ui.Element UiId)
choiceRow depth path summary choices =
    let
        buttons =
            List.indexedMap Tuple.pair choices
                |> List.filter (\( _, ( name, _ ) ) -> name /= summary)
                |> List.map
                    (\( i, ( name, _ ) ) ->
                        Ui.button
                            { id = UiId.ModelViewer (ModelViewer.Types.Choice path i), pad = small }
                            (Ui.colorText Color.linkColor name)
                    )
    in
    if List.isEmpty buttons then
        []

    else
        [ row (depth + 1) (Ui.row 4 (Ui.colorText Color.dimTextColor "Change to" :: buttons)) ]


row : Int -> Ui.Element UiId -> Ui.Element UiId
row depth element =
    Ui.el { pad = { left = 16 * depth, right = 0, top = 1, bottom = 1 }, style = Ui.NoBorderOrFill } element


line : String -> String -> Color -> String -> Ui.Element UiId
line marker label valueColor value =
    Ui.customText App.bodySize
        [ segment Color.dimTextColor marker
        , segment Color.textColor
            (if label == "" then
                ""

             else
                label ++ ": "
            )
        , segment valueColor value
        ]


segment : Color -> String -> Sprite.Segment
segment color text =
    { text = text, color = color, font = App.sans, decorations = [], link = Nothing }
