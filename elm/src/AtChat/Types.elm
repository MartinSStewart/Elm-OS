module AtChat.Types exposing (Icon(..), UiId(..))

{-| The at-chat app's elements. Messages are named by their number in the conversation that is
open (a channel, a DM or a thread).
-}

import AtChat.Id


type UiId
    = EmailInput
    | CodeInput
    | NameInput
    | SubmitButton
    | StartOverButton
      -- A channel or a direct message in the list.
    | ConversationButton AtChat.Id.AnyGuildOrDmId
      -- A server's heading in the list: folds or unfolds its channels.
    | ServerButton AtChat.Id.AnyGuildId
    | BackButton
    | OlderMessagesButton
    | MessageInput
    | SendButton
    | CancelButton
    | SidebarViewport
    | MessagesViewport
      -- A link in the text of the message with this number.
    | MessageLink Int
      -- A message: its buttons show while the mouse is over it.
    | MessageHover Int
    | ReplyButton Int
    | ThreadButton Int
    | EditButton Int
    | DeleteButton Int
    | QuickReaction Int Int
      -- A message's reaction, by its place in the message's list of them.
    | ReactionButton Int Int
      -- An attached picture, by its message and file number.
    | PictureButton Int Int
    | SearchInput
      -- A thread in the list: its channel or direct message, and the number of its first message.
    | ThreadListButton AtChat.Id.AnyGuildOrDmId Int
      -- Where the private key of an encrypted direct message is typed, and its button.
    | PrivateKeyInput
    | PrivateKeyButton
      -- An encryption request's buttons: accept or decline the other person's, cancel one's own.
    | AcceptE2eeButton
    | DeclineE2eeButton
    | CancelE2eeButton
    | RequestE2eeButton
      -- Picks a file to go with the message being written, and takes one off again by its number.
    | AttachButton
    | RemoveAttachmentButton Int
      -- Joins the open conversation's call, or leaves it.
    | CallButton
      -- Lets the others in the call hear the microphone, or stops that.
    | MicrophoneButton
      -- Someone's camera or screen in the call, by its LiveVideo.number: makes it bigger, or small again.
    | CallVideoButton Int
      -- The box a message is edited in, where it is in the list, and its buttons.
    | EditInput
    | SaveEditButton
    | CancelEditButton
      -- The reply above a message, by that message's number and the number of the one it replies to,
      -- which pressing it goes to.
    | JumpButton Int Int
      -- A message's author's picture: opens a direct message with them.
    | AuthorButton Int
      -- Copies a message's text, and marks it and the ones after it unread.
    | CopyButton Int
    | UnreadButton Int
      -- A name offered after @ or #, by its place in the list.
    | SuggestionButton Int
      -- Above the message box when new messages came in below: scrolls down to them.
    | NewMessagesButton


{-| The icons of at-chat (Heroicons) this app draws.
-}
type Icon
    = ReplyIcon
    | HashtagIcon
    | PencilIcon
    | CopyIcon
    | BackwardIcon
    | DeleteIcon
    | AttachmentIcon
    | SendIcon
    | ArrowLeftIcon
    | CloseIcon
    | PhoneIcon
    | MicrophoneIcon
    | LockIcon
    | ChevronDownIcon
    | ChevronUpIcon
