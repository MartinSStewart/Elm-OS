---------------------------- MODULE LargeDataFiles ----------------------------
(* The life of LargeData files (/data/large) across power cuts.

   Who does what (see eco's LargeDataExports.cpp, host/init/src/http.rs and persist.rs,
   host/common/src/msglog.rs):
   - The host writes a big HTTP body to its file (fsynced), and only then logs the
     message that names it. The Elm program reads the log's messages in order.
   - The program keeps values in its Model, each either only in memory or stored (its
     file written and fsynced by the kernel). A snapshot first stores every value the
     Model holds, then asks the host to write the snapshot, which names the files it
     needs; the host writes it (atomically) and then trims the log up to it.
   - At start, before any program runs, the host deletes every file that neither the
     snapshot nor a logged message names, and the program starts from the snapshot and
     replays the log after it.

   Files are named by their content, so a value is its file's name here.

   The property: whatever is cut short by a power cut, a value the program holds as
   stored always has its file (`StoredHaveFiles`), so reading it never fails. The
   mutant switches each break one of the rules above, and TLC must find the failure. *)
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS
    Vals,              \* the values (= file names)
    MaxSeq,            \* how many messages the host may log in all
    LogFirst,          \* mutant: the host logs an HTTP body before writing its file
    CleanIgnoresLog,   \* mutant: the start-up clean-up keeps only the snapshot's files
    SnapshotEarly      \* mutant: a snapshot is sent before its values are stored

None == "none"

VARIABLES
    disk,      \* the files on the disk (durable)
    log,       \* the logged messages: [seq, file] (file None for a message without one)
    nextSeq,   \* the next message's number
    snap,      \* the snapshot on the disk: the values its Model holds, the files it lists, its place in the log
    up,        \* whether the program is running
    pending,   \* HTTP bodies the host is part way through (file written / logged, not both)
    model,     \* the program's Model: its values, each [v, stored]
    applied,   \* the last logged message the program has read
    queue      \* snapshots sent to the host, not written yet

vars == <<disk, log, nextSeq, snap, up, pending, model, applied, queue>>

Handle == [v : Vals, stored : BOOLEAN]

TypeOK ==
    /\ disk \subseteq Vals
    /\ nextSeq \in 1..(MaxSeq + 1)
    /\ snap \in [refs : SUBSET Vals, list : SUBSET Vals, seq : 0..MaxSeq]
    /\ up \in BOOLEAN
    /\ pending \subseteq Vals
    /\ model \subseteq Handle
    /\ applied \in 0..MaxSeq

Init ==
    /\ disk = {}
    /\ log = <<>>
    /\ nextSeq = 1
    /\ snap = [refs |-> {}, list |-> {}, seq |-> 0]
    /\ up = TRUE
    /\ pending = {}
    /\ model = {}
    /\ applied = 0
    /\ queue = <<>>

Holds(v) == \E h \in model : h.v = v

Append1(file) ==
    /\ nextSeq <= MaxSeq
    /\ log' = Append(log, [seq |-> nextSeq, file |-> file])
    /\ nextSeq' = nextSeq + 1

\* ---- The host

\* The first half of an HTTP body: its file (or, with LogFirst, its message).
HttpStart(v) ==
    /\ up /\ v \notin pending
    /\ pending' = pending \cup {v}
    /\ IF LogFirst
         THEN Append1(v) /\ UNCHANGED disk
         ELSE disk' = disk \cup {v} /\ UNCHANGED <<log, nextSeq>>
    /\ UNCHANGED <<snap, up, model, applied, queue>>

HttpFinish(v) ==
    /\ up /\ v \in pending
    /\ pending' = pending \ {v}
    /\ IF LogFirst
         THEN disk' = disk \cup {v} /\ UNCHANGED <<log, nextSeq>>
         ELSE Append1(v) /\ UNCHANGED disk
    /\ UNCHANGED <<snap, up, model, applied, queue>>

\* Any other message (a key press, say).
Plain ==
    /\ up
    /\ Append1(None)
    /\ UNCHANGED <<disk, snap, up, pending, model, applied, queue>>

\* The persist thread writes the oldest snapshot sent, then trims the log up to it.
WriteSnapshot ==
    /\ up /\ queue /= <<>>
    /\ snap' = Head(queue)
    /\ queue' = Tail(queue)
    /\ log' = SelectSeq(log, LAMBDA e : e.seq > Head(queue).seq)
    /\ UNCHANGED <<disk, nextSeq, up, pending, model, applied>>

\* ---- The program

\* The next logged message; an HTTP body becomes a stored value in the Model.
Read ==
    /\ up
    /\ \E i \in 1..Len(log) :
         /\ log[i].seq = applied + 1
         /\ applied' = log[i].seq
         /\ model' = IF log[i].file = None \/ Holds(log[i].file) THEN model
                     ELSE model \cup {[v |-> log[i].file, stored |-> TRUE]}
    /\ UNCHANGED <<disk, log, nextSeq, snap, up, pending, queue>>

\* LargeData.set: a value only in memory (an equal one held already is the same value).
Set(v) ==
    /\ up /\ ~Holds(v)
    /\ model' = model \cup {[v |-> v, stored |-> FALSE]}
    /\ UNCHANGED <<disk, log, nextSeq, snap, up, pending, applied, queue>>

Drop(h) ==
    /\ up /\ h \in model
    /\ model' = model \ {h}
    /\ UNCHANGED <<disk, log, nextSeq, snap, up, pending, applied, queue>>

\* The kernel stores one value during a snapshot (LargeData.store).
Store(h) ==
    /\ up /\ h \in model /\ ~h.stored
    /\ disk' = disk \cup {h.v}
    /\ model' = (model \ {h}) \cup {[v |-> h.v, stored |-> TRUE]}
    /\ UNCHANGED <<log, nextSeq, snap, up, pending, applied, queue>>

\* Once every value is stored (LargeData.afterSnapshot), the snapshot is sent.
SendSnapshot ==
    /\ up /\ Len(queue) < 1
    /\ SnapshotEarly \/ \A h \in model : h.stored
    /\ queue' = Append(queue, [refs |-> {h.v : h \in model}, list |-> {h.v : h \in model}, seq |-> applied])
    /\ UNCHANGED <<disk, log, nextSeq, snap, up, pending, model, applied>>

\* ---- Power

Crash ==
    /\ up
    /\ up' = FALSE
    /\ pending' = {}
    /\ model' = {}
    /\ applied' = 0
    /\ queue' = <<>>
    /\ UNCHANGED <<disk, log, nextSeq, snap>>

\* Start: the clean-up, then the program from the snapshot (it replays the log by Read).
Start ==
    /\ ~up
    /\ LET logged == {log[i].file : i \in 1..Len(log)} \ {None}
           keep == IF CleanIgnoresLog THEN snap.list ELSE snap.list \cup logged
       IN disk' = disk \cap keep
    /\ model' = {[v |-> r, stored |-> TRUE] : r \in snap.refs}
    /\ applied' = snap.seq
    /\ up' = TRUE
    /\ UNCHANGED <<log, nextSeq, snap, pending, queue>>

Next ==
    \/ \E v \in Vals : HttpStart(v) \/ HttpFinish(v) \/ Set(v)
    \/ Plain \/ WriteSnapshot \/ Read \/ SendSnapshot \/ Crash \/ Start
    \/ \E h \in model : Drop(h) \/ Store(h)

Spec == Init /\ [][Next]_vars

\* ---- Properties

\* Reading a stored value never finds its file missing.
StoredHaveFiles == \A h \in model : h.stored => h.v \in disk

\* The snapshot lists every file its Model needs (the clean-up relies on it).
SnapshotListsItsFiles == snap.refs \subseteq snap.list

=============================================================================
