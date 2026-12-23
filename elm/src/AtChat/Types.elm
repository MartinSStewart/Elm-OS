module AtChat.Types exposing (UiId(..))

{-| The at-chat app's elements.
-}


type UiId
    = EmailInput
    | CodeInput
    | NameInput
    | SubmitButton
    | StartOverButton
    | ChannelButton Int Int
    | DmButton Int
    | BackButton
    | OlderMessagesButton
    | MessageInput
    | SendButton
    | SidebarViewport
    | MessagesViewport
    | MessageLink
