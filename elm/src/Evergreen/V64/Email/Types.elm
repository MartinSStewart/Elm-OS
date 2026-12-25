module Evergreen.V64.Email.Types exposing (..)

{-| The email app's ids, here rather than in Email.elm because UiId.elm imports them and
can't import a module that imports it.
-}

import Evergreen.V63.Email.Uid


{-| The boxes in the form that links an account.
-}
type Field
    = AddressField
    | PasswordField
    | ServerField


type UiId
    = AppFrame
    | InputField Field
    | LinkButton
    | RefreshButton
    | SignOutButton
    | BackButton
      -- A message in the list, by its IMAP UID.
    | MessageButton Evergreen.V63.Email.Uid.Uid
      -- Under the last message in the list.
    | OlderMessagesButton
      -- In a message: to the one above it in the list, and the one below.
    | NewerButton
    | OlderButton
    | ListViewport
      -- By the message's UID, so that each starts at its top.
    | MessageViewport Evergreen.V63.Email.Uid.Uid
      -- A link in a message: which one is found from where the mouse is (Ui.linkAt).
    | MessageLink
