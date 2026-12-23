module Evergreen.V59.AtChat.Local exposing (..)

import Dict exposing (Dict)
import Evergreen.V59.AtChat.Effect.Time as Time


{-| OpaqueVariants
-}
type Local msg model
    = Local
        { localMsgs : Dict Int { createdAt : Time.Posix, msg : msg }
        , localModel : model
        , serverModel : model
        , counter : ChangeId
        }


{-| OpaqueVariants
-}
type ChangeId
    = ChangeId Int


model : Local msg model -> model
model (Local localModel_) =
    localModel_.localModel
