# rusty_h264-decoder, with a fix

The source of [rusty_h264-decoder](https://crates.io/crates/rusty_h264-decoder) 0.19.0 (BSD-2-Clause,
by Mata Network), unchanged but for one condition at the top of `insert_frame_num_gaps` in
`src/lib.rs`.

A picture that no other refers to may repeat the `frame_num` of the reference picture before it.
bilibili's videos do. The release (1.0.0 too) took that for a gap of nearly `MaxFrameNum` missing
pictures, and replaced every reference picture with grey ones, so that the video smeared until the
next key picture. `host/video` has a test for it.

Once a release has the fix: remove this directory, and `exclude` and `[patch.crates-io]` from
`host/Cargo.toml`.
