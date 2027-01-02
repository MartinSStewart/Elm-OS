//! Code the host's programs share: the texture atlas as Elm writes it, the CPU rasteriser, the
//! kernel's display (KMS) interface, the memory video pictures are in, how full a disk is, migrating a saved Model, and which threads go first.
pub mod atlas;
pub mod cursor;
pub mod disk;
pub mod drm;
pub mod migration;
pub mod msglog;
pub mod pacing;
pub mod pieces;
pub mod priority;
mod font;
pub mod raster;
pub mod video;
