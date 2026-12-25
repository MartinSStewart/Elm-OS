//! The texture atlas that every triangle samples, shared by both renderers: /init's CPU
//! rasteriser and elmos-gpu. 2048 x 4096 pixels, one byte each: how much of the pixel is
//! covered, 0 to 255. A triangle's colour is multiplied by it, so the atlas only holds
//! shapes.
//!
//! Elm makes it (elm/src/Atlas.elm, from the files in elm/assets: a pixel font, the
//! sprites) and sends it as each program starts, and the glyphs of Noto Sans as they are
//! first shown (elm/src/ImageCache.elm), with `Effect::WriteTexture`; the host only keeps it, as it does the image texture (images.rs). So nothing about the
//! atlas is part of the host version: a new font or sprite needs no reflash.
//!
//! The host has one atlas of its own, `for_error_screen`, for the screen it draws when
//! the Elm program can't (init/src/error_screen.rs): town-collab's pixel font (font.rs),
//! where Elm's atlas has it too, and a solid block.

use crate::font;

pub const ATLAS_W: usize = 2048;
pub const ATLAS_H: usize = 4096;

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
        let mut a = vec![0; ATLAS_W * ATLAS_H];
        for index in 0..(font::FONT_W / MONO_W) * (font::FONT_H / MONO_H) {
            let (sx, sy) = (index % MONO_PER_ROW * MONO_W, index / MONO_PER_ROW * MONO_H);
            let (ax, ay) = mono_glyph(index);
            for y in 0..MONO_H {
                for x in 0..MONO_W {
                    let (fx, fy) = (sx + x, sy + y);
                    if font::FONT_BITS[fy * font::FONT_STRIDE + fx / 8] & (0x80 >> (fx % 8)) != 0 {
                        a[(ay + y) * ATLAS_W + ax + x] = 255;
                    }
                }
            }
        }
        let (x, y, size) = SOLID;
        for row in y..y + size {
            a[row * ATLAS_W + x..row * ATLAS_W + x + size].fill(255);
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
    /// `LINEAR`, `IMAGE`, `CLAMP` and `VIDEO`, or'd together.
    pub flags: u32,
    /// Left, top, width, height of the texture rectangle that u, v wrap round into, so
    /// the triangle shows it repeated; width 0 for none (`RenderTriangle::tile`).
    pub tile: [u16; 4],
}

impl Tri {
    pub const SIZE: usize = std::mem::size_of::<Tri>();
    /// Sample with bilinear filtering, rather than the nearest pixel.
    pub const LINEAR: u32 = 1;
    /// Sample the image texture (images.rs) rather than the atlas: u, v and the tile
    /// are in its pixels, and its colour multiplies the triangle's.
    pub const IMAGE: u32 = 2;
    /// Clamp u, v into the tile rather than wrapping them round.
    pub const CLAMP: u32 = 4;
    /// Show a video's picture (video.rs): u, v go from 0 to 1 across and down it, and the
    /// tile's left is which of the frame's videos.
    pub const VIDEO: u32 = 8;

    /// What Elm sent.
    pub fn from_render(t: &protocol::RenderTriangle) -> Tri {
        let flag = |on: u32, flag: u32| if on != 0 { flag } else { 0 };
        let flags = flag(t.linear, Tri::LINEAR) | flag(t.image, Tri::IMAGE) | flag(t.clamp, Tri::CLAMP) | flag(t.video, Tri::VIDEO);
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
        assert_eq!(a.len(), ATLAS_W * ATLAS_H);
        let [u, v] = solid();
        assert_eq!(a[v as usize * ATLAS_W + u as usize], 255);
        // 'A' (after 44 box-drawing and shade glyphs and 33 characters from ' ') has ink.
        let (x, y) = mono_glyph(44 + 33);
        assert!((0..MONO_H).any(|r| a[(y + r) * ATLAS_W + x..(y + r) * ATLAS_W + x + MONO_W].iter().any(|&p| p != 0)));
        // and the solid block is clear of the glyphs
        let (last_x, last_y) = mono_glyph(249);
        assert!(SOLID.0 > last_x + MONO_W || SOLID.1 > last_y + MONO_H);
    }
}
