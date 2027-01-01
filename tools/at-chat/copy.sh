#!/bin/bash
# Copies at-chat's code (github.com/MartinSStewart/at-chat, MIT, by Martin Stewart) into
# elm/src/AtChat, for the at-chat app (elm/src/AtChat.elm): its wire types and the code that
# applies changes to the local state, only what is reachable from ROOTS below.
#
# at-chat is checked out at AT_CHAT_COMMIT, at-chat.patch is applied (it takes out the
# frontend-only fields Elm OS doesn't have, like the device pixel ratio, emoji data and calls,
# and cuts FrontendExtra.changeUpdate down to the changes the app shows), and prune.py copies
# each reachable declaration into AtChat.<Module> (at-chat's Types becomes AtChat.Protocol).
# The hand-written modules in HAND_WRITTEN are kept as they are.
#
# For a new at-chat version: change AT_CHAT_COMMIT and APP_VERSION (src/Evergreen's newest
# V<n> at that commit; AtChat.appVersion must match), update at-chat.patch if it no longer
# applies, run this, then `make format`, tools/message-types/update.sh and `make same-messages`.
#
# Needs git, python3 and network access to github.com.
set -euo pipefail

AT_CHAT_COMMIT=d90ef54303c0d09ab7de4d88faccc1c124291024
# Packages whose code at-chat's code uses, copied in too (as AtChat.<Module>).
PACKAGES="MartinSStewart/elm-uint64 2.0.0
elm/url 1.0.0
lamdera/program-test 3.0.0"
ROOTS="Types.ToBackend Types.ToFrontend LocalState.LocalState
FrontendExtra.changeUpdate FrontendExtra.loginDataToLocalState
LocalState.previouslyLastViewedMessage
RichText.toString RichText.dateAndTimeToString
User.allUsers
Local.Local Local.init Local.update Local.updateFromBackend Local.model
PersonName.toString PersonName.fromString GuildName.toString ChannelName.toString
String.Nonempty.fromString String.Nonempty.toString
MessageArray.toList MessageArray.length
Url.toString DmChannel.frontendInit CustomEmoji.idToString
VisibleMessages.PageBefore UserSession.PreviouslyLastViewedMessage
LocalState.previouslyLastViewedThreadMessage
FileStatus.contentTypeType FileStatus.contentTypeToInt FileStatus.fileHashToString
FileStatus.hasThumbnailImage FileStatus.pngContent FileName.toString
NonemptySet.toSeqSet NonemptyDict.toSeqDict Thread.frontendInit
Message.contentAndEmbedsCodec Serialize.encodeToBytesWithoutVersion Serialize.decodeFromBytesWithoutVersion
X25519.privateKeyFromString X25519.toPublicKey X25519.sharedSecret X25519.sharedSecretToBytes
User.privateKeyForAccount
LocalState.discordChannelsInDiscordOrder LocalState.canSendDiscordMessage
LocalState.notEnoughDiscordMessagesError Discord.idToString Slack.idToString"
# at-chat modules Elm OS has its own module for, used in place of a copy (at-chat's module =
# Elm OS's): redundant ones, and general ones moved out of elm/src/AtChat for every app to use.
# Those hold only what some code uses (the code rule UnusedExports), so a new at-chat version
# that needs more of one fails to compile: add the function to the Elm OS module by hand.
SHARED="List.Nonempty=Nonempty Coord=Coord
NonemptyDict=NonemptyDict NonemptySet=NonemptySet OneOrGreater=OneOrGreater OneToOne=OneToOne
String.Nonempty=NonemptyString"
HAND_WRITTEN="Types.elm EmailAddress.elm Effect/Time.elm Serialize.elm"

HERE=$(cd "$(dirname "$0")" && pwd)
DEST=$HERE/../../elm/src/AtChat
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

git clone -q https://github.com/MartinSStewart/at-chat.git "$WORK/at-chat"
git -C "$WORK/at-chat" -c advice.detachedHead=false checkout -q "$AT_CHAT_COMMIT"
(cd "$WORK/at-chat" && patch -s -p1 < "$HERE/at-chat.patch")

EXTRA_DIRS=""
while read -r name version; do
    dir=$WORK/packages/${name/\//_}
    git -c advice.detachedHead=false clone -q --depth 1 --branch "$version" "https://github.com/$name.git" "$dir"
    EXTRA_DIRS=$EXTRA_DIRS:$dir/src
done <<< "$PACKAGES"

mkdir -p "$WORK/out" "$WORK/keep"
(cd "$WORK/at-chat" && EXTRA_DIRS=$EXTRA_DIRS SHARED=$SHARED python3 -I "$HERE/prune.py" . "$WORK/out" $ROOTS | tail -1)

for f in $HAND_WRITTEN; do
    mkdir -p "$WORK/keep/$(dirname "$f")"
    cp "$DEST/$f" "$WORK/keep/$f"
done
rm -rf "$DEST"
mkdir -p "$DEST"
cp -r "$WORK/out/AtChat/." "$DEST/"
cp -r "$WORK/keep/." "$DEST/"

# at-chat sends a Time.Zone with each message, which Lamdera writes as elm/time's structure:
# AtChat.Effect.Time has that structure (elm/time's constructor isn't exposed).
python3 -I - "$DEST" <<'PY'
import glob, re, sys
for path in glob.glob(sys.argv[1] + '/**/*.elm', recursive=True):
    if path.endswith('/Effect/Time.elm'):
        continue
    text = open(path).read()
    new = re.sub(r'^import Time$', 'import AtChat.Effect.Time as Time', text, flags=re.M)
    new = re.sub(r'^import Time exposing \((.*)\)$', r'import AtChat.Effect.Time as Time\nimport Time as ElmTime exposing (\1)', new, flags=re.M)
    if new != text:
        open(path, 'w').write(new)
PY
echo "copied at-chat $AT_CHAT_COMMIT into elm/src/AtChat: now run make format"
