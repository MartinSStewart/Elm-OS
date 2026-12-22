//! Code the host's programs share: the texture atlas and the image texture as Elm writes them, the CPU rasteriser, and the
//! kernel's display (KMS) interface.
pub mod atlas;
pub mod cursor;
pub mod drm;
pub mod images;
pub mod msglog;
pub mod pieces;
mod font;
pub mod raster;
