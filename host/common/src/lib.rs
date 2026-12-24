//! Code the host's programs share: the texture atlas and the image texture as Elm writes them, the CPU rasteriser, the
//! kernel's display (KMS) interface, the memory video pictures are in, and which threads go first.
pub mod atlas;
pub mod cursor;
pub mod drm;
pub mod images;
pub mod msglog;
pub mod pieces;
pub mod priority;
mod font;
pub mod raster;
pub mod video;
