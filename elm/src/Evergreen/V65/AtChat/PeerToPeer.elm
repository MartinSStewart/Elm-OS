module Evergreen.V65.AtChat.PeerToPeer exposing (..)

import Evergreen.V59.AtChat.FileName as FileName exposing (FileName)
import Evergreen.V65.AtChat.Id as Id exposing (GuildOrDmId)


{-| What the backend keeps about each file a connection is sharing. The size and name come from
the uploader, since only the uploader can say what the file really is: an encrypted message
hides its attachments from the backend.
-}
type alias SharedFile =
    { guildOrDmId : GuildOrDmId
    , fileName : FileName
    , fileSize : Int
    }
