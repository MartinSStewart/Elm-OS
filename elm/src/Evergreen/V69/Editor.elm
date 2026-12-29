module Evergreen.V69.Editor exposing (..)

{-| The text editor: a title, the text (or a preview of it, formatted), and where the cursor is. The
text stays when the window closes and when Elm OS restarts.

Save keeps the text as a file under the name in the name box, and Load lists the files kept, to
open or delete one. Elm OS has no folders of files, so they are in the editor's Model, as Paint's
pictures are in Paint's. New, Load and a file from Syncthing take the text's place, so when it
has changes that aren't saved, a question above it asks first. Ctrl+S saves (with Shift, under
another name), Ctrl+O loads and Ctrl+N starts a new text.

The text shows its formatting as it is typed (Rich), or just as typed (Plain).

-}

import Evergreen.V54.Units
import Evergreen.V57.Color
import Evergreen.V57.Layout
import Evergreen.V59.Nonempty exposing (Nonempty(..))
import Evergreen.V64.Coord exposing (Coord)
import Evergreen.V66.Sprite
import Evergreen.V66.TextInput
import Evergreen.V67.TextInputMultiline
import Evergreen.V67.Ui
import Evergreen.V69.AtChat
import Evergreen.V69.Editor.Types
import Evergreen.V69.UiId exposing (UiId)
import Quantity exposing (Quantity)


{-| The text itself lives in its text box's state (Ui), as the name box's does.
-}
type alias Model =
    { preview : Bool
    , formatting : Evergreen.V69.Editor.Types.Formatting
    , -- The files kept with Save, the last saved first.
      files : List Evergreen.V69.Editor.Types.TextFile
    , -- The file the text is, if it was loaded from one or saved as one.
      file : Maybe Evergreen.V69.Editor.Types.FileName
    , -- The text as it was last saved or loaded, to tell whether it has changed since.
      savedText : String
    , -- The saved files show in the text's place, with this row highlighted.
      list : Maybe Int
    , question : Maybe Question
    , -- The file whose Delete button was pressed once: pressing it again deletes it.
      deleting : Maybe Evergreen.V69.Editor.Types.FileName
    }


{-| What is asked above the text before going on. `Maybe Replacement` is what was asked for
before the text had to be saved, done once it is.
-}
type Question
    = -- The text has changes that aren't saved, and this would take its place.
      SaveChanges Replacement
    | -- Another file has the name in the name box.
      ReplaceFile Evergreen.V69.Editor.Types.FileName (Maybe Replacement)
    | -- Save was pressed with no name typed, or to save under another.
      NameWanted (Maybe Replacement)


{-| Something that takes the text's place.
-}
type Replacement
    = EmptyText
    | SavedText Evergreen.V69.Editor.Types.FileName
    | -- A file from somewhere else (Syncthing), which isn't one of the editor's.
      OtherText { name : String, text : String }


init : Model
init =
    { preview = False
    , formatting = Evergreen.V69.Editor.Types.Rich
    , files = []
    , file = Nothing
    , savedText = ""
    , list = Nothing
    , question = Nothing
    , deleting = Nothing
    }
