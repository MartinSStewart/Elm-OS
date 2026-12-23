//! Code the host's programs share: the texture atlas and the image texture as Elm writes them, the CPU rasteriser, the
//! kernel's display (KMS) interface, and the memory video pictures are in.
pub mod atlas;
pub mod cursor;
pub mod drm;
pub mod images;
pub mod msglog;
pub mod pieces;
mod font;
pub mod raster;
pub mod video;
