module Evergreen.V59.AtChat.TextEditor exposing (..)

import Array exposing (Array)
import Evergreen.V59.AtChat.Id as Id exposing (Id, UserId)
import Evergreen.V59.AtChat.Range as Range exposing (Range)
import SeqDict exposing (SeqDict)


type LocalChange
    = Local_EditChange EditChange
    | Local_Reset
    | Local_Undo
    | Local_Redo


{-| OpaqueVariants
-}
type ServerChange
    = Server_EditChange (Id UserId) EditChange
    | Server_Reset
    | Server_Undo (Id UserId)
    | Server_Redo (Id UserId)


{-| Opaque
-}
type EditChange
    = Edit_TypedText Range String


type alias LocalState =
    { undoPoint : SeqDict (Id UserId) Int
    , history : Array ( Id UserId, EditChange )
    , cursorPosition : SeqDict (Id UserId) Range
    }
