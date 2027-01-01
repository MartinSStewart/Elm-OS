module ModelViewer exposing
    ( Model
    , OutMsg(..)
    , audio
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , view
    , windowSizes
    )

{-| The Model viewer: the whole running Model as a tree, to look through and change.

Each row is a value: a record's field, a list's item, a variant's argument. Click a
record, list or custom type to open it; an open custom type also shows the variants
that hold nothing as buttons, which change it to that variant. Click a number, string
or character to change it: type the new value and press Enter. A list (or other
collection) of more than 100 opens as groups of 100, so that only a few rows are drawn.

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
import Layout
import ModelTree
import ModelViewer.Types
import Nonempty exposing (Nonempty(..))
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


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen, Layout.EighthScreen ]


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


{-| What the Model viewer asks of the OS.
-}
type OutMsg root
    = NoOutMsg
    | -- The whole Model (`root`) is now this one, edited.
      Replace root
    | -- The edit box says this (the value to edit) and takes the keys.
      StartEditing String
    | -- The edit box lets go of the keys.
      StopEditing
    | -- `Replace`, then `StopEditing`.
      Saved root


onAppOpen : App.Event ModelViewer.Types.UiId -> Model -> ( Model, OutMsg root )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| The window closed: an edit in progress is dropped.
-}
onAppClose : App.Event ModelViewer.Types.UiId -> Model -> ( Model, OutMsg root )
onAppClose _ model =
    ( { model | editing = Nothing }, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| A click in the viewer. Takes the whole Model, as a tree, to show and edit.
-}
onClick :
    ModelTree.Node root
    -> App.Event ModelViewer.Types.UiId
    -> ModelViewer.Types.UiId
    -> Model
    -> ( Model, OutMsg root )
onClick root event id model =
    case id of
        ModelViewer.Types.Row path ->
            case clickRow path root model of
                ( viewer, Just text ) ->
                    ( viewer, StartEditing text )

                ( viewer, Nothing ) ->
                    ( viewer, NoOutMsg )

        ModelViewer.Types.Choice path choice ->
            case choose path choice root of
                Just changed ->
                    ( model, Replace changed )

                Nothing ->
                    ( model, NoOutMsg )

        ModelViewer.Types.SaveButton ->
            saveTyped root event model

        ModelViewer.Types.CancelButton ->
            ( { model | editing = Nothing }, StopEditing )

        ModelViewer.Types.EditInput ->
            ( model, NoOutMsg )

        ModelViewer.Types.CloseAllButton ->
            ( { model | expanded = Set.empty }, NoOutMsg )

        ModelViewer.Types.ListViewport ->
            ( model, NoOutMsg )


{-| A key typed in the edit box: Enter saves, Escape cancels.
-}
onKey : ModelTree.Node root -> App.Event ModelViewer.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg root )
onKey root event press model =
    if event.focus /= Just ModelViewer.Types.EditInput || event.ctrl then
        ( model, NoOutMsg )

    else if press.key == Keyboard.Enter then
        saveTyped root event model

    else if press.key == Keyboard.Escape then
        ( { model | editing = Nothing }, StopEditing )

    else
        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event ModelViewer.Types.UiId -> ModelViewer.Types.UiId -> Float -> Model -> ( Model, OutMsg root )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event ModelViewer.Types.UiId -> ModelViewer.Types.UiId -> String -> Model -> ( Model, OutMsg root )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


{-| The value being edited changes to what the edit box says.
-}
saveTyped : ModelTree.Node root -> App.Event ModelViewer.Types.UiId -> Model -> ( Model, OutMsg root )
saveTyped root event model =
    case save (Ui.getTextInput editId event |> .current |> .text) root model of
        Ok changed ->
            ( { model | editing = Nothing }, Saved changed )

        Err viewer ->
            ( viewer, NoOutMsg )


editId : UiId
editId =
    UiId.ModelViewer ModelViewer.Types.EditInput


view : ModelTree.Node root -> Model -> Coord Units.UiPixels -> Ui.Element UiId
view root model size =
    App.smallWindow2
        "Model"
        (\target ->
            Ui.columnFromBottom 8
                [ Ui.viewport2
                    (UiId.ModelViewer ModelViewer.Types.ListViewport)
                    (Ui.fixed2 (Ui.column 0 (children (Coord.xRaw size - 40) model 0 [] root)))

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
                        { id = UiId.ModelViewer ModelViewer.Types.EditInput
                        , style = editStyle size
                        , isValid = not editing.refused
                        }
                    , Ui.button { id = UiId.ModelViewer ModelViewer.Types.SaveButton, pad = small } (Ui.text "Save")
                    , Ui.button { id = UiId.ModelViewer ModelViewer.Types.CancelButton, pad = small } (Ui.text "Cancel")
                    ]
                ]

        Nothing ->
            Ui.row 8
                (Ui.el { pad = Ui.padXY 0 3, style = Ui.NoBorderOrFill }
                    (Ui.colorText Color.dimTextColor "Click a value to open it or change it.")
                    :: (if Set.isEmpty model.expanded then
                            []

                        else
                            [ Ui.button
                                { id = UiId.ModelViewer ModelViewer.Types.CloseAllButton, pad = small }
                                (Ui.text "Close all")
                            ]
                       )
                )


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
                    case List.drop i (branch.children ()) of
                        ( label, child ) :: _ ->
                            case rest of
                                [] ->
                                    label

                                _ ->
                                    let
                                        node : ModelTree.Node root
                                        node =
                                            child ()
                                    in
                                    -- A group of a long list isn't part of the
                                    -- name: its items are labelled with their index.
                                    if ModelTree.isGroup node then
                                        pathName rest node

                                    else
                                        label ++ "." ++ pathName rest node

                        [] ->
                            "?"

                ModelTree.LeafNode _ ->
                    "?"

                ModelTree.Opaque _ ->
                    "?"


{-| The rows, at most `width` wide, of a value's children, `depth` levels in, and those of the ones that are open.
-}
children : Int -> Model -> Int -> List Int -> ModelTree.Node root -> List (Ui.Element UiId)
children width model depth path node =
    case ModelTree.show node of
        ModelTree.BranchNode branch ->
            List.indexedMap
                (\i ( label, child ) -> rows width model depth (path ++ [ i ]) label (child ()))
                (branch.children ())
                |> List.concat

        ModelTree.LeafNode _ ->
            []

        ModelTree.Opaque _ ->
            []


{-| SkipHaltCheck: it only goes into the values that are open, which are only so many.
-}
rows : Int -> Model -> Int -> List Int -> String -> ModelTree.Node root -> List (Ui.Element UiId)
rows width model depth path label node =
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
                        (shortened width depth label branch.summary)
                    )
                )
                :: (if isOpen then
                        choiceRow depth path branch.summary branch.choices
                            ++ children width model (depth + 1) path node

                    else
                        []
                   )

        ModelTree.LeafNode leaf ->
            [ row depth
                (case leaf.edit of
                    Just _ ->
                        Ui.button
                            { id = UiId.ModelViewer (ModelViewer.Types.Row path), pad = small }
                            (line "  " label Color.linkColor (shortened width depth label leaf.text))

                    Nothing ->
                        Ui.el
                            { pad = small, style = Ui.NoBorderOrFill }
                            (line "  " label Color.textColor (shortened width depth label leaf.text))
                )
            ]

        ModelTree.Opaque name ->
            [ row depth (Ui.el { pad = small, style = Ui.NoBorderOrFill } (line "  " label Color.dimTextColor name)) ]


{-| A value's text, cut off where its row would be wider than the window.
-}
shortened : Int -> Int -> String -> String -> String
shortened width depth label value =
    let
        labelWidth : Int
        labelWidth =
            Coord.xRaw (Sprite.textSize App.bodySize App.sans ("+ " ++ label ++ ": "))
    in
    Sprite.ellipsis App.bodySize App.sans (Units.ui (max 50 (width - 16 * depth - labelWidth - 16))) value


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
