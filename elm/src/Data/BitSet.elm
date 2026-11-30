module Data.BitSet exposing (BitSet, emptyWithSize, fromSize, insert, member, setWord)

{-| A set of small non-negative integers, such as dense ids, kept as one bit per
possible member. Asking whether an integer is a member is one array lookup and
one shift. The module answers membership and counts members; it has no way to
list them.

A set has a _capacity_, its `size`: it can hold the integers from 0 to
`size - 1` and no others. `member`, `insert` and `remove` treat an integer
outside that range as absent and leave the set as it is; they never raise the
capacity. `insertGrowing` and `removeGrowing` raise it first, so they suit a set
whose largest member is not known in advance.

The bits are stored 32 to a _word_, one `Int` each, in an `Array`. A set may
have fewer words than its capacity needs, and a missing word reads as all
clear. `fromSize` allocates every word at once, `emptyWithSize` none, and
`insert` and `remove` add words up to the one they touch.

Only the low 32 bits of a word stand for members, on both back ends. On the
JavaScript back end a word with bit 31 set may be a negative `Int`, as it is
once `insert` has set that bit. `member` and `count` give the same answer
whatever the sign.

@docs BitSet, count, empty, emptyWithSize, fromSize, insert, insertGrowing, member, remove, removeGrowing, setWord

-}

import Array exposing (Array)
import Bitwise


{-| A set of integers drawn from 0 up to, but not including, a capacity.

`size` is the capacity, not the number of members; `count` gives that. Bit `i`
of the word at index `w` in `words` stands for the integer `32 * w + i`.

`==` compares `size` and `words`, not the members. Two sets with the same
members and capacity differ when one has allocated more words than the other,
as an empty set from `fromSize` and one from `emptyWithSize` do.

-}
type alias BitSet =
    { size : Int
    , words : Array Int
    }


{-| The number of bits in one word. It is 32, the width at which Elm's `Bitwise`
functions work on the JavaScript back end, so that a word means the same on
both back ends.
-}
wordSize : Int
wordSize =
    32


{-| Creates an empty set with capacity `nBits`, with every word it needs
allocated now. Its members are those of `emptyWithSize nBits`, but because its
words exist, `setWord` can write to any of them straight away.
-}
fromSize : Int -> BitSet
fromSize nBits =
    { size = nBits
    , words = Array.repeat ((nBits + wordSize - 1) // wordSize) 0
    }


{-| Creates an empty set with capacity `nBits` and no words allocated. `insert`
and `remove` allocate words as they reach them, but `setWord` does nothing until
the word it names exists, so `fromSize` is the one to fill a word at a time.
-}
emptyWithSize : Int -> BitSet
emptyWithSize nBits =
    { size = nBits
    , words = Array.empty
    }


{-| Returns the index of the word that holds the bit for `bitIndex`.
-}
wordIndex : Int -> Int
wordIndex bitIndex =
    bitIndex // wordSize


{-| Returns the position of the bit for `bitIndex` within its word, from 0 for
the least significant bit to 31.
-}
bitOffset : Int -> Int
bitOffset bitIndex =
    bitIndex |> modBy wordSize


{-| Returns whether `bitIndex` is a member of `set`. An integer outside the
capacity, or one whose word has not been allocated, is not a member.
-}
member : Int -> BitSet -> Bool
member bitIndex set =
    if bitIndex < 0 || bitIndex >= set.size then
        False

    else
        case Array.get (wordIndex bitIndex) set.words of
            Nothing ->
                False

            Just word ->
                Bitwise.and (Bitwise.shiftRightZfBy (bitOffset bitIndex) word) 1 /= 0


{-| Returns `set` with zero words appended, if it needs them, so that the word at
index `wIdx` exists. The capacity is not changed.
-}
ensureWord : Int -> BitSet -> BitSet
ensureWord wIdx set =
    let
        len =
            Array.length set.words
    in
    if len > wIdx then
        set

    else
        { set | words = Array.append set.words (Array.repeat (wIdx + 1 - len) 0) }


{-| Adds `bitIndex` to `set`, allocating words up to the one that holds it.

An integer outside the capacity, that is one not in the range
`0 <= bitIndex < size`, is ignored and the set returned unchanged; nothing
reports it. `insertGrowing` raises the capacity instead.

-}
insert : Int -> BitSet -> BitSet
insert bitIndex set0 =
    if bitIndex < 0 || bitIndex >= set0.size then
        set0

    else
        let
            wIndex =
                wordIndex bitIndex

            mask =
                Bitwise.shiftLeftBy (bitOffset bitIndex) 1

            set =
                ensureWord wIndex set0

            word =
                Array.get wIndex set.words |> Maybe.withDefault 0
        in
        { set | words = Array.set wIndex (Bitwise.or word mask) set.words }


{-| Replaces the word at index `wIndex` with `newWord`, setting membership for
the 32 integers from `32 * wIndex` at once: bit `i` of `newWord` stands for
`32 * wIndex + i`.

Only an allocated word is replaced. A `wIndex` beyond the allocated words leaves
the set unchanged, which for a set from `emptyWithSize` is every `wIndex` until
some other call has allocated that word. `newWord` is not checked against the
capacity: bits it sets for integers at or beyond `size` are stored, and `count`
counts them although `member` reports them absent. `member` and `count` ignore
bits above 31.

-}
setWord : Int -> Int -> BitSet -> BitSet
setWord wIndex newWord set =
    if wIndex < 0 || wIndex >= Array.length set.words then
        set

    else
        { set | words = Array.set wIndex newWord set.words }
