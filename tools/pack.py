#!/usr/bin/env python3
"""Packs files into one gzipped file for the host (common::migration::unpack): each as its name's
length (4 bytes, big-endian), its name, its length (8 bytes) and its bytes, in the order of their names.

    python3 -I tools/pack.py OUT.gz DIR:PATH...

PATH is a file or directory in DIR, and a file's name is its path from DIR. Prints how many files
there are; with none, writes nothing. The same files always give the same bytes.
"""

import gzip
import os
import struct
import sys


def main():
    out, *given = sys.argv[1:]
    files = {}
    for one in given:
        base, path = one.split(":", 1)
        full = os.path.join(base, path)
        found = [full] if os.path.isfile(full) else [os.path.join(d, n) for d, _, names in os.walk(full) for n in names]
        for file in found:
            files[os.path.relpath(file, base)] = file
    if files:
        with open(out, "wb") as raw, gzip.GzipFile("", "wb", 9, raw, mtime=0) as z:
            for name in sorted(files):
                data = open(files[name], "rb").read()
                z.write(struct.pack(">I", len(name.encode())) + name.encode() + struct.pack(">Q", len(data)) + data)
    print(len(files))


main()
