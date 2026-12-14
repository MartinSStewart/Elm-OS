module Evergreen.V46.HostMessage exposing (..)

{-| What the host sends on `fromHost` (Effect.elm): Elm's copy of host/protocol's
`ToElm`, one variant for each of its variants, in the same order, and `decode`, which
reads postcard (Postcard.elm) as the host writes it. ProtocolTest checks it against
the host's bytes for every example in host/protocol/examples.json.

Persist.elm takes the data disk's messages and its own files; the rest go to the
program (Main.persistConfig.fromHost).

-}

import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Evergreen.V29.Display exposing (Display)
import Evergreen.V29.Install.Types
import Evergreen.V29.Network
import Evergreen.V29.Network.Ipv4 as Ipv4 exposing (Ipv4)
import Evergreen.V29.Network.Types
import Evergreen.V38.DebugInfo.Types
import Evergreen.V41.Code.Types
import Evergreen.V43.MidiViewer.Types
import LargeData exposing (LargeData)
import Time
import Wire


{-| How the data disk is (host persist.rs): whether it is low on space (under a tenth
free), how many MiB are free, and why nothing is written to it until the next restart,
if it isn't.
-}
type alias StorageState =
    { low : Bool, freeMiB : Int, notSaving : Maybe String }
