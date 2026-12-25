module Syncthing.FolderId exposing (FolderId, fromString, toString)

{-| What a folder is called among the devices that share it, such as "abcde-fghij".
-}


type FolderId
    = FolderId String


fromString : String -> FolderId
fromString =
    FolderId


toString : FolderId -> String
toString (FolderId id) =
    id
