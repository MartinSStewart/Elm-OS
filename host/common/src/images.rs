//! The image texture: 2048 x 2048 RGBA pixels (4 bytes each, red first, not
//! premultiplied) that triangles can sample instead of the atlas (`Tri::IMAGE`), for
//! pictures in colour such as a paint program's canvas. It starts transparent black
//! at every boot. Elm writes into it (`protocol::Effect::WriteTexture`) and decides what
//! goes where; the host only keeps it, in /init (for the CPU rasteriser and to hand a
//! restarted GPU renderer) and in elmos-gpu as a texture.
//!
//! The texture atlas (atlas.rs) is written the same way, one byte a pixel: `Write` says
//! which of the two it goes into (`protocol::Texture` in the Effect).

use crate::atlas::{ATLAS_H, ATLAS_W};

pub const IMAGES_W: usize = 2048;
pub const IMAGES_H: usize = 2048;

/// The textures Elm writes into.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Texture {
    /// The texture atlas: coverage, one byte a pixel.
    Atlas,
    /// The image texture: RGBA, four bytes a pixel.
    Images,
}

impl Texture {
    pub fn width(self) -> usize {
        match self {
            Texture::Atlas => ATLAS_W,
            Texture::Images => IMAGES_W,
        }
    }

    pub fn height(self) -> usize {
        match self {
            Texture::Atlas => ATLAS_H,
            Texture::Images => IMAGES_H,
        }
    }

    pub fn bytes_per_pixel(self) -> usize {
        match self {
            Texture::Atlas => 1,
            Texture::Images => 4,
        }
    }

    /// How elmos-gpu's frames name it (init/src/gpu.rs).
    pub fn id(self) -> u32 {
        match self {
            Texture::Atlas => 0,
            Texture::Images => 1,
        }
    }

    pub fn from_id(id: u32) -> Option<Texture> {
        match id {
            0 => Some(Texture::Atlas),
            1 => Some(Texture::Images),
            _ => None,
        }
    }

    /// All of it, empty: transparent, or no coverage.
    pub fn empty(self) -> Vec<u8> {
        vec![0; self.width() * self.height() * self.bytes_per_pixel()]
    }
}

/// A write into a texture: `width` pixels a row, as many rows as `pixels` holds, with
/// its top left corner at left, top.
#[derive(Debug, Clone, PartialEq)]
pub struct Write {
    pub texture: Texture,
    pub left: u32,
    pub top: u32,
    pub width: u32,
    pub pixels: Vec<u8>,
}

impl Write {
    /// The part of it inside the texture (the same write when all of it is), or None
    /// if nothing is, or the pixels aren't whole rows.
    pub fn clipped(self) -> Option<Write> {
        let (left, top, width) = (self.left as usize, self.top as usize, self.width as usize);
        let bpp = self.texture.bytes_per_pixel();
        if width == 0 || self.pixels.len() % (bpp * width) != 0 {
            return None;
        }
        let height = self.pixels.len() / (bpp * width);
        let (right, bottom) = ((left + width).min(self.texture.width()), (top + height).min(self.texture.height()));
        if left >= right || top >= bottom {
            return None;
        }
        if right - left == width && bottom - top == height {
            return Some(self);
        }
        let mut pixels = Vec::with_capacity((right - left) * (bottom - top) * bpp);
        for row in self.pixels.chunks_exact(bpp * width).take(bottom - top) {
            pixels.extend_from_slice(&row[..bpp * (right - left)]);
        }
        Some(Write { pixels, width: (right - left) as u32, ..self })
    }

    pub fn height(&self) -> u32 {
        (self.pixels.len() / (self.texture.bytes_per_pixel() * self.width.max(1) as usize)) as u32
    }

    /// Copies it into the whole texture's pixels (`Texture::empty`'s size). It must be
    /// `clipped`.
    pub fn apply(&self, texture: &mut [u8]) {
        let (left, top, width) = (self.left as usize, self.top as usize, self.width as usize);
        let bpp = self.texture.bytes_per_pixel();
        for (i, row) in self.pixels.chunks_exact(bpp * width).enumerate() {
            let at = ((top + i) * self.texture.width() + left) * bpp;
            texture[at..at + row.len()].copy_from_slice(row);
        }
    }

    /// All of a texture, as one write (for a renderer that starts afresh).
    pub fn everything(texture: Texture, pixels: &[u8]) -> Write {
        Write { texture, left: 0, top: 0, width: texture.width() as u32, pixels: pixels.to_vec() }
    }
}

/// A transparent image texture.
pub fn empty() -> Vec<u8> {
    Texture::Images.empty()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn writes_are_cut_to_the_texture() {
        let w = |left, top, width, rows: usize| Write { texture: Texture::Images, left, top, width, pixels: vec![7; 4 * width as usize * rows] };
        assert_eq!(w(0, 0, 3, 2).clipped(), Some(w(0, 0, 3, 2)));
        assert_eq!(w(2046, 2047, 3, 2).clipped(), Some(w(2046, 2047, 2, 1)));
        assert_eq!(w(2048, 0, 3, 2).clipped(), None);
        assert_eq!(Write { texture: Texture::Images, left: 0, top: 0, width: 3, pixels: vec![0; 5] }.clipped(), None);
        // The atlas: a byte a pixel, 2048 x 4096.
        let a = |left, top, width, rows: usize| Write { texture: Texture::Atlas, left, top, width, pixels: vec![7; width as usize * rows] };
        assert_eq!(a(2046, 4095, 3, 2).clipped(), Some(a(2046, 4095, 2, 1)));
        let mut atlas = Texture::Atlas.empty();
        a(1, 2, 2, 1).clipped().unwrap().apply(&mut atlas);
        assert_eq!(&atlas[2 * 2048..2 * 2048 + 4], &[0, 7, 7, 0]);
        let mut images = empty();
        let mut write = w(1, 2, 2, 1);
        write.pixels = vec![1, 2, 3, 4, 5, 6, 7, 8];
        write.apply(&mut images);
        let at = (2 * IMAGES_W + 1) * 4;
        assert_eq!(&images[at - 1..at + 9], &[0, 1, 2, 3, 4, 5, 6, 7, 8, 0]);
    }
}
