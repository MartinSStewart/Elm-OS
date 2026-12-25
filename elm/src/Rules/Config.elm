module Rules.Config exposing (FromDeclaration(..), FromImports(..), rules)

{-| The code rules Elm OS's own code is held to, and the modules each one leaves out (these are
the same as elm/review/src/ReviewConfig.elm's).
-}

import Rules.Halts
import Rules.OnlyOwnUiIds
import Rules.QualifiedImports
import Rules.Rule


{-| What the rules collect from a module's imports: a variant for each rule.
-}
type FromImports
    = HaltsImports
    | OnlyOwnUiIdsImports
    | QualifiedImportsImports (List Rules.QualifiedImports.FromImport)


{-| What they collect from a declaration.
-}
type FromDeclaration
    = Halts Rules.Halts.Collected
    | OnlyOwnUiIds Rules.OnlyOwnUiIds.Collected
    | QualifiedImports Rules.QualifiedImports.FromDeclaration


{-| Each rule, with whether it reports errors in a module. It collects from every module, as
what it finds in one can matter in another.
-}
rules : List { rule : Rules.Rule.AnyRule FromImports FromDeclaration, reportsIn : String -> Bool }
rules =
    [ { rule =
            Rules.Rule.lift
                { wrapImports = \() -> OnlyOwnUiIdsImports
                , unwrapImports =
                    \imports ->
                        case imports of
                            OnlyOwnUiIdsImports ->
                                Just ()

                            QualifiedImportsImports _ ->
                                Nothing

                            HaltsImports ->
                                Nothing
                , wrapDeclaration = OnlyOwnUiIds
                , unwrapDeclaration =
                    \declaration ->
                        case declaration of
                            OnlyOwnUiIds one ->
                                Just one

                            QualifiedImports _ ->
                                Nothing

                            Halts _ ->
                                Nothing
                }
                (Rules.OnlyOwnUiIds.rule systemIds)
                |> Rules.Rule.CheckedRule
      , -- Main makes the ids of the system's own elements, and passes every app's around.
        -- Generated.ModelTree reads and makes any value the Model has.
        reportsIn =
            \moduleName -> moduleName /= "Main" && not (List.any (isIn moduleName) [ "Evergreen", "Generated" ])
      }
    , { rule =
            Rules.Rule.lift
                { wrapImports = QualifiedImportsImports
                , unwrapImports =
                    \imports ->
                        case imports of
                            OnlyOwnUiIdsImports ->
                                Nothing

                            HaltsImports ->
                                Nothing

                            QualifiedImportsImports one ->
                                Just one
                , wrapDeclaration = QualifiedImports
                , unwrapDeclaration =
                    \declaration ->
                        case declaration of
                            OnlyOwnUiIds _ ->
                                Nothing

                            Halts _ ->
                                Nothing

                            QualifiedImports one ->
                                Just one
                }
                Rules.QualifiedImports.rule
                |> Rules.Rule.CheckedRule
      , reportsIn = isInOurStyle
      }
    , { rule =
            Rules.Rule.lift
                { wrapImports = \() -> HaltsImports
                , unwrapImports =
                    \imports ->
                        case imports of
                            HaltsImports ->
                                Just ()

                            OnlyOwnUiIdsImports ->
                                Nothing

                            QualifiedImportsImports _ ->
                                Nothing
                , wrapDeclaration = Halts
                , unwrapDeclaration =
                    \declaration ->
                        case declaration of
                            Halts one ->
                                Just one

                            OnlyOwnUiIds _ ->
                                Nothing

                            QualifiedImports _ ->
                                Nothing
                }
                (Rules.Halts.rule isInOurStyle)
                |> Rules.Rule.CheckedRule
      , reportsIn = isInOurStyle
      }
    ]


{-| Frozen and generated code, and code copied from elsewhere that is kept close to the
original, so changes to that can be copied across.
-}
notInOurStyle : List String
notInOurStyle =
    [ "Evergreen", "Generated", "Compiler", "Common", "Data", "Extra", "WireGen", "Assets", "AtChat" ]


isInOurStyle : String -> Bool
isInOurStyle moduleName =
    not (List.any (isIn moduleName) notInOurStyle)


isIn : String -> String -> Bool
isIn moduleName folder =
    String.startsWith (folder ++ ".") moduleName


systemIds : List Rules.OnlyOwnUiIds.SystemIds
systemIds =
    [ { moduleName = "DebugInfo"
      , variants =
            [ "RetryJobButton"
            , "StopJobButton"
            , "TestSoundButton"
            , "OlderSoundDriverButton"
            , "BrightnessDownButton"
            , "BrightnessUpButton"
            , "VolumeDownButton"
            , "VolumeUpButton"
            , "MuteButton"
            ]
      }
    , { moduleName = "Notifications", variants = [ "NotificationButton" ] }
    , { moduleName = "FilePicker", variants = [ "FilePicker" ] }
    , { moduleName = "PictureZoom", variants = [ "PictureZoomOverlay" ] }
    , { moduleName = "SavedPictures", variants = [ "SaveablePicture", "SavePictureButton" ] }
    ]
