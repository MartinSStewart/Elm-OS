//! The texture atlas that every triangle samples (but those showing a video), shared by both
//! renderers: /init's CPU rasteriser and elmos-gpu. 2048 x 6144 RGBA pixels, 4 bytes each, red
//! first, not premultiplied. A triangle's colour is multiplied by it: letters and sprites
//! are white in it, so they show in the triangle's colour, and pictures are drawn with white
//! triangles, so they show as they are.
//!
//! It starts transparent at every boot. Elm writes all that is in it (`protocol::Effect::WriteTexture`)
//! and decides what goes where: elm/src/Atlas.elm (a pixel font and the sprites, as each
//! program starts) and elm/src/ImageCache.elm (glyphs and pictures as they are first shown). The
//! host only keeps it, in /init (for the CPU rasteriser and to hand a restarted GPU
//! renderer) and in elmos-gpu as a texture. So nothing in the atlas is part of the host version: a
//! new font or sprite needs no reflash.
//!
//! The host has one atlas of its own, `for_error_screen`, for the screen it draws when
//! the Elm program can't (init/src/error_screen.rs): town-collab's pixel font (font.rs),
//! where Elm's atlas has it too, and a solid block.

use crate::font;

pub const ATLAS_W: usize = 2048;
pub const ATLAS_H: usize = 6144;

/// The atlas with nothing in it: transparent.
pub fn empty() -> Vec<u8> {
    vec![0; ATLAS_W * ATLAS_H * 4]
}

/// A write into the atlas: `width` pixels a row, as many rows as `pixels` holds, with
/// its top left corner at left, top.
#[derive(Debug, Clone, PartialEq)]
pub struct Write {
    pub left: u32,
    pub top: u32,
    pub width: u32,
    pub pixels: Vec<u8>,
}

impl Write {
    /// The part of it inside the atlas (the same write when all of it is), or None
    /// if nothing is, or the pixels aren't whole rows.
    pub fn clipped(self) -> Option<Write> {
        let (left, top, width) = (self.left as usize, self.top as usize, self.width as usize);
        if width == 0 || self.pixels.len() % (4 * width) != 0 {
            return None;
        }
        let height = self.pixels.len() / (4 * width);
        let (right, bottom) = ((left + width).min(ATLAS_W), (top + height).min(ATLAS_H));
        if left >= right || top >= bottom {
            return None;
        }
        if right - left == width && bottom - top == height {
            return Some(self);
        }
        let mut pixels = Vec::with_capacity((right - left) * (bottom - top) * 4);
        for row in self.pixels.chunks_exact(4 * width).take(bottom - top) {
            pixels.extend_from_slice(&row[..4 * (right - left)]);
        }
        Some(Write { pixels, width: (right - left) as u32, ..self })
    }

    pub fn height(&self) -> u32 {
        (self.pixels.len() / (4 * self.width.max(1) as usize)) as u32
    }

    /// Copies it into the whole atlas's pixels. It must be `clipped`.
    pub fn apply(&self, atlas: &mut [u8]) {
        let (left, top, width) = (self.left as usize, self.top as usize, self.width as usize);
        for (i, row) in self.pixels.chunks_exact(4 * width).enumerate() {
            let at = ((top + i) * ATLAS_W + left) * 4;
            atlas[at..at + row.len()].copy_from_slice(row);
        }
    }

    /// All of an atlas, as one write (for a renderer that starts afresh).
    pub fn everything(atlas: &[u8]) -> Write {
        Write { left: 0, top: 0, width: ATLAS_W as u32, pixels: atlas.to_vec() }
    }
}

/// The pixel font's glyphs, in town-collab's image (font.rs): 10 x 18, 25 to a row.
const MONO_W: usize = 10;
const MONO_H: usize = 18;
const MONO_PER_ROW: usize = 25;

/// Where the pixel font's glyph with this index (its place in font.rs, and in
/// asciiChars in elm/src/Sprite.elm) has its top left corner in the atlas: glyphs are
/// 2 pixels further apart than in the font's image.
pub fn mono_glyph(index: usize) -> (usize, usize) {
    (index % MONO_PER_ROW * (MONO_W + 2) + 1, index / MONO_PER_ROW * (MONO_H + 2) + 1)
}

/// The solid block of the error screen's atlas: its top left corner and size.
const SOLID: (usize, usize, usize) = (304, 0, 8);

/// The error screen's atlas: the pixel font, as `mono_glyph` says, and a solid block
/// (`solid`). Made once, the first time it is asked for.
pub fn for_error_screen() -> &'static [u8] {
    static ATLAS: std::sync::OnceLock<Vec<u8>> = std::sync::OnceLock::new();
    ATLAS.get_or_init(|| {
        let mut a = empty();
        let mut fill = |x: usize, y: usize, width: usize| a[(y * ATLAS_W + x) * 4..(y * ATLAS_W + x + width) * 4].fill(255);
        for index in 0..(font::FONT_W / MONO_W) * (font::FONT_H / MONO_H) {
            let (sx, sy) = (index % MONO_PER_ROW * MONO_W, index / MONO_PER_ROW * MONO_H);
            let (ax, ay) = mono_glyph(index);
            for y in 0..MONO_H {
                for x in 0..MONO_W {
                    let (fx, fy) = (sx + x, sy + y);
                    if font::FONT_BITS[fy * font::FONT_STRIDE + fx / 8] & (0x80 >> (fx % 8)) != 0 {
                        fill(ax + x, ay + y, 1);
                    }
                }
            }
        }
        let (x, y, size) = SOLID;
        for row in y..y + size {
            fill(x, row, size);
        }
        a
    })
}

/// The middle of the error screen's solid block: a triangle with every corner here is
/// a flat colour.
pub fn solid() -> [f32; 2] {
    let (x, y, size) = SOLID;
    [(x + size / 2) as f32, (y + size / 2) as f32]
}

/// One triangle as /init hands it to a renderer: what Elm sends per triangle
/// (protocol::RenderTriangle), x, y, u, v for each corner (screen and atlas pixels),
/// the colour as 0xRRGGBBAA, its flags and the tile. elmos-gpu reads these from a
/// pipe, so the layout is fixed (64 bytes).
#[repr(C)]
#[derive(Clone, Copy, Default, Debug)]
pub struct Tri {
    pub p: [[f32; 4]; 3],
    pub rgba: u32,
    /// `LINEAR`, `CLAMP` and `VIDEO`, or'd together.
    pub flags: u32,
    /// Left, top, width, height of the texture rectangle that u, v wrap round into, so
    /// the triangle shows it repeated; width 0 for none (`RenderTriangle::tile`).
    pub tile: [u16; 4],
}

impl Tri {
    pub const SIZE: usize = std::mem::size_of::<Tri>();
    /// Sample with bilinear filtering, rather than the nearest pixel.
    pub const LINEAR: u32 = 1;
    /// Clamp u, v into the tile rather than wrapping them round.
    pub const CLAMP: u32 = 2;
    /// Show a video's picture (video.rs): u, v go from 0 to 1 across and down it, and the
    /// tile's left is which of the frame's videos.
    pub const VIDEO: u32 = 4;

    /// What Elm sent.
    pub fn from_render(t: &protocol::RenderTriangle) -> Tri {
        let flag = |on: u32, flag: u32| if on != 0 { flag } else { 0 };
        let flags = flag(t.linear, Tri::LINEAR) | flag(t.clamp, Tri::CLAMP) | flag(t.video, Tri::VIDEO);
        Tri { p: t.corners, rgba: t.rgba, flags, tile: t.tile }
    }

    /// Which of the frame's videos it shows, if it shows one.
    pub fn video(&self) -> Option<usize> {
        (self.flags & Tri::VIDEO != 0).then_some(self.tile[0] as usize)
    }

    pub fn as_bytes(tris: &[Tri]) -> &[u8] {
        // SAFETY: Tri is repr(C), made of f32s, u32s and u16s with no padding.
        unsafe { std::slice::from_raw_parts(tris.as_ptr() as *const u8, tris.len() * Tri::SIZE) }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_error_screen_atlas_has_the_pixel_font_and_a_solid_block() {
        let a = for_error_screen();
        assert_eq!(a.len(), ATLAS_W * ATLAS_H * 4);
        let alpha = |x: usize, y: usize| a[(y * ATLAS_W + x) * 4 + 3];
        let [u, v] = solid();
        assert_eq!(alpha(u as usize, v as usize), 255);
        // 'A' (after 44 box-drawing and shade glyphs and 33 characters from ' ') has ink.
        let (x, y) = mono_glyph(44 + 33);
        assert!((0..MONO_H).any(|r| (0..MONO_W).any(|c| alpha(x + c, y + r) != 0)));
        // and the solid block is clear of the glyphs
        let (last_x, last_y) = mono_glyph(249);
        assert!(SOLID.0 > last_x + MONO_W || SOLID.1 > last_y + MONO_H);
    }

    #[test]
    fn writes_are_cut_to_the_atlas() {
        let w = |left, top, width, rows: usize| Write { left, top, width, pixels: vec![7; 4 * width as usize * rows] };
        assert_eq!(w(0, 0, 3, 2).clipped(), Some(w(0, 0, 3, 2)));
        assert_eq!(w(2046, 6143, 3, 2).clipped(), Some(w(2046, 6143, 2, 1)));
        assert_eq!(w(2048, 0, 3, 2).clipped(), None);
        assert_eq!(Write { left: 0, top: 0, width: 3, pixels: vec![0; 5] }.clipped(), None);
        let mut atlas = empty();
        let mut write = w(1, 2, 2, 1);
        write.pixels = vec![1, 2, 3, 4, 5, 6, 7, 8];
        write.apply(&mut atlas);
        let at = (2 * ATLAS_W + 1) * 4;
        assert_eq!(&atlas[at - 1..at + 9], &[0, 1, 2, 3, 4, 5, 6, 7, 8, 0]);
    }
}
