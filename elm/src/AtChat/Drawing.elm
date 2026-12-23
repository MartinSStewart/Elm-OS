module AtChat.Drawing exposing
    ( AnchorType(..)
    , Drawing
    , LocalChange(..)
    , MessageAnchor(..)
    , Stroke
    , emptyDrawing
    )

import AtChat.FileStatus as FileStatus exposing (FileId)
import AtChat.Id as Id exposing (Id, ThreadRoute, ThreadRouteWithMessage)
import AtChat.List.Nonempty exposing (Nonempty(..))
import AtChat.SafeFloat as SafeFloat exposing (SafeFloat)
import Date exposing (Date)
import SeqDict exposing (SeqDict)


type AnchorType
    = MessageAnchor ThreadRouteWithMessage MessageAnchor
    | DateDividerAnchor ThreadRoute Date


type MessageAnchor
    = UserIconAnchor
    | TimestampAnchor
    | ImageAttachmentAnchor (Id FileId)
    | EmbedImageAnchor Int
    | CardAnchor


{-| Points are in css pixels, relative to the top left corner of the anchor
element. Image anchors are an exception: there the points are in the image's
full resolution coordinate space so that drawings stay aligned when the image
is scaled down to fit smaller screens.
-}
type alias Stroke =
    { points : Nonempty ( SafeFloat, SafeFloat )
    }


type alias Drawing userId =
    { finished :
        List
            { createdBy : userId
            , points : Nonempty ( SafeFloat, SafeFloat )
            }
    , inProgress : SeqDict userId Stroke
    , -- Per-user redo stacks, most recently undone stroke first
      undone : SeqDict userId (List Stroke)
    }


emptyDrawing : Drawing userId
emptyDrawing =
    { finished = [], inProgress = SeqDict.empty, undone = SeqDict.empty }


type LocalChange
    = StartStroke ( SafeFloat, SafeFloat )
    | ContinueStroke (Nonempty ( SafeFloat, SafeFloat ))
    | -- Carries the points that weren't sent in a ContinueStroke batch yet.
      -- They can't be sent as a separate ContinueStroke because two messages
      -- sent in the same frontend update aren't guaranteed to arrive in order.
      EndStroke (List ( SafeFloat, SafeFloat ))
    | UndoStroke
    | RedoStroke
