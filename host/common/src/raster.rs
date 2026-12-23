//! The CPU rasteriser: draws Elm's textured triangles into a back buffer (/init's
//! dumb buffer when there is no GPU, and the dev runner's window, host/dev).

use crate::atlas::{Tri, ATLAS_H, ATLAS_W};
use crate::images::{IMAGES_H, IMAGES_W};
use crate::video;

/// What triangles sample: the atlas (atlas.rs), the image texture (images.rs) for
/// those with `Tri::IMAGE`, or the picture a video shows (video.rs) for those with
/// `Tri::VIDEO` (None while it has no picture yet: then they show nothing).
#[derive(Clone, Copy)]
pub struct Textures<'a> {
    pub atlas: &'a [u8],
    pub images: &'a [u8],
    pub videos: &'a [Option<video::Picture<'a>>],
}

/// The line through two corners of a triangle: which side of it a point is on. The two
/// triangles that share an edge see it in opposite directions, and `at` gives them
/// exactly opposite numbers, rounding included: it measures from the same end for both,
/// and depends only on the point (not on where the row started). So every pixel along
/// the edge is in one of the two, never in neither or both.
struct Edge {
    from: [f32; 2],
    dx: f32,
    dy: f32,
    /// Whether a pixel centre exactly on the edge is in the triangle. It must be for only
    /// one of the two triangles: the one whose edge points down (or left, when flat).
    owns: bool,
}

impl Edge {
    fn new(a: [f32; 4], b: [f32; 4]) -> Edge {
        let from = if (a[0], a[1]) < (b[0], b[1]) { [a[0], a[1]] } else { [b[0], b[1]] };
        let (dx, dy) = (b[0] - a[0], b[1] - a[1]);
        Edge { from, dx, dy, owns: dy > 0.0 || (dy == 0.0 && dx < 0.0) }
    }

    /// The part of `at` that is the same all along a row.
    fn row(&self, y: f32) -> f32 {
        self.dx * (y - self.from[1])
    }

    /// Above 0 inside the triangle, below 0 outside: twice the area of the triangle
    /// between the edge and the point.
    fn at(&self, row: f32, x: f32) -> f32 {
        row - self.dy * (x - self.from[0])
    }

    fn inside(&self, at: f32) -> bool {
        at > 0.0 || (at == 0.0 && self.owns)
    }
}

/// Texture pixel `i` along one axis, wrapped into `start..start + len` if len isn't 0
/// (or clamped into it, with `Tri::CLAMP`).
fn wrap(i: i32, start: u16, len: u16, clamp: bool) -> i32 {
    if len == 0 {
        i
    } else if clamp {
        i.clamp(start as i32, start as i32 + len as i32 - 1)
    } else {
        start as i32 + (i - start as i32).rem_euclid(len as i32)
    }
}

/// The atlas pixel at u, v (wrapped into the triangle's tile, if it has one).
fn sample(atlas: &[u8], tile: [u16; 4], u: f32, v: f32) -> u32 {
    let x = wrap(u.floor() as i32, tile[0], tile[2], false).clamp(0, ATLAS_W as i32 - 1) as usize;
    let y = wrap(v.floor() as i32, tile[1], tile[3], false).clamp(0, ATLAS_H as i32 - 1) as usize;
    atlas[y * ATLAS_W + x] as u32
}

/// The atlas at u, v with bilinear filtering: the four pixels around that point (atlas
/// pixel i covers u from i to i + 1, so its middle is at i + 0.5), blended by distance.
/// In a tile, each of the four wraps round on its own, so the pattern repeats seamlessly.
fn sample_linear(atlas: &[u8], tile: [u16; 4], u: f32, v: f32) -> u32 {
    let (u, v) = (u - 0.5, v - 0.5);
    let (x0, y0) = (u.floor(), v.floor());
    let (fx, fy) = (u - x0, v - y0);
    let at = |dx: f32, dy: f32| sample(atlas, tile, x0 + dx, y0 + dy) as f32;
    let top = at(0.0, 0.0) * (1.0 - fx) + at(1.0, 0.0) * fx;
    let bottom = at(0.0, 1.0) * (1.0 - fx) + at(1.0, 1.0) * fx;
    (top * (1.0 - fy) + bottom * fy + 0.5) as u32
}

/// The image texture's pixel at u, v (wrapped into the tile, if there is one), as
/// red, green, blue, alpha.
fn image_pixel(images: &[u8], tile: [u16; 4], clamp: bool, u: f32, v: f32) -> [f32; 4] {
    let x = wrap(u.floor() as i32, tile[0], tile[2], clamp).clamp(0, IMAGES_W as i32 - 1) as usize;
    let y = wrap(v.floor() as i32, tile[1], tile[3], clamp).clamp(0, IMAGES_H as i32 - 1) as usize;
    let at = (y * IMAGES_W + x) * 4;
    [images[at] as f32, images[at + 1] as f32, images[at + 2] as f32, images[at + 3] as f32]
}

/// The image texture at u, v, by the nearest pixel or bilinear (as `sample_linear`).
fn sample_image(images: &[u8], tile: [u16; 4], clamp: bool, u: f32, v: f32, linear: bool) -> [f32; 4] {
    if !linear {
        return image_pixel(images, tile, clamp, u, v);
    }
    let (u, v) = (u - 0.5, v - 0.5);
    let (x0, y0) = (u.floor(), v.floor());
    let (fx, fy) = (u - x0, v - y0);
    let at = |dx: f32, dy: f32| image_pixel(images, tile, clamp, x0 + dx, y0 + dy);
    let (a, b, c, d) = (at(0.0, 0.0), at(1.0, 0.0), at(0.0, 1.0), at(1.0, 1.0));
    std::array::from_fn(|i| {
        let top = a[i] * (1.0 - fx) + b[i] * fx;
        let bottom = c[i] * (1.0 - fx) + d[i] * fx;
        top * (1.0 - fy) + bottom * fy
    })
}

/// One textured triangle into `back` (w x h pixels, `stride` per row): each pixel
/// samples the atlas at its interpolated u, v (the nearest pixel, or bilinear with
/// `Tri::LINEAR`), and blends the colour in by the sample; or with `Tri::IMAGE` or
/// `Tri::VIDEO`, the image texture's or the video's colour times the triangle's.
pub fn fill_triangle(back: &mut [u32], stride: usize, w: u32, h: u32, textures: Textures, t: &Tri) {
    fill_triangle_rows(back, stride, w, 0, h, textures, t)
}

/// The part of the triangle in rows `y0..y1`, into `back`, which holds just those rows
/// (row y0 first): so that threads can each draw a band of the screen (host/dev).
pub fn fill_triangle_rows(back: &mut [u32], stride: usize, w: u32, y0: u32, y1: u32, textures: Textures, t: &Tri) {
    let atlas = textures.atlas;
    let image = t.flags & Tri::IMAGE != 0;
    let video = match t.video() {
        Some(i) => match textures.videos.get(i) {
            Some(Some(picture)) => Some((picture, picture.colors.factors())),
            _ => return,
        },
        None => None,
    };
    let p0 = t.p[0];
    let (mut p1, mut p2) = (t.p[1], t.p[2]);
    let mut area = (p1[0] - p0[0]) * (p2[1] - p0[1]) - (p1[1] - p0[1]) * (p2[0] - p0[0]);
    if area == 0.0 {
        return;
    }
    if area < 0.0 {
        std::mem::swap(&mut p1, &mut p2);
        area = -area;
    }
    let minx = (p0[0].min(p1[0]).min(p2[0]).floor() as i32).max(0);
    let maxx = (p0[0].max(p1[0]).max(p2[0]).ceil() as i32).min(w as i32);
    let miny = (p0[1].min(p1[1]).min(p2[1]).floor() as i32).max(y0 as i32);
    let maxy = (p0[1].max(p1[1]).max(p2[1]).ceil() as i32).min(y1 as i32);
    let (r, g, b, a) = (t.rgba >> 24, (t.rgba >> 16) & 255, (t.rgba >> 8) & 255, t.rgba & 255);
    if a == 0 {
        return;
    }
    // A flat colour (every corner samples the same atlas pixel) needs no interpolation.
    let flat = p0[2] == p1[2] && p1[2] == p2[2] && p0[3] == p1[3] && p1[3] == p2[3];
    let linear = t.flags & Tri::LINEAR != 0;
    let sample = if linear { sample_linear } else { sample };
    let tile = t.tile;
    let flat_cover = if video.is_some() { 0 } else { sample(atlas, tile, p0[2], p0[3]) };
    let inv = 1.0 / area;
    if minx >= maxx || miny >= maxy {
        return;
    }
    let (edge0, edge1, edge2) = (Edge::new(p1, p2), Edge::new(p2, p0), Edge::new(p0, p1));
    for y in miny..maxy {
        let start = (y as u32 - y0) as usize * stride;
        let row = &mut back[start + minx as usize..start + maxx as usize];
        let py = y as f32 + 0.5;
        let (row0, row1, row2) = (edge0.row(py), edge1.row(py), edge2.row(py));
        let mut entered = false;
        for (x, dst) in (minx..maxx).zip(row.iter_mut()) {
            let px = x as f32 + 0.5;
            let (w0, w1, w2) = (edge0.at(row0, px), edge1.at(row1, px), edge2.at(row2, px));
            if !(edge0.inside(w0) && edge1.inside(w1) && edge2.inside(w2)) {
                // A row crosses the triangle once, so after it there is nothing more.
                if entered {
                    break;
                }
                continue;
            }
            entered = true;
            if image || video.is_some() {
                let u = (w0 * p0[2] + w1 * p1[2] + w2 * p2[2]) * inv;
                let v = (w0 * p0[3] + w1 * p1[3] + w2 * p2[3]) * inv;
                let [ir, ig, ib, ia] = match video {
                    Some((picture, factors)) => {
                        let [r, g, b] = picture.sample(factors, u, v);
                        [r, g, b, 255.0]
                    }
                    None => sample_image(textures.images, tile, t.flags & Tri::CLAMP != 0, u, v, linear),
                };
                // The triangle's colour times the image's, blended in by their alpha.
                let k = a as f32 * ia / 65025.0;
                if k <= 0.0 {
                    continue;
                }
                let blend = |c: u32, i: f32, d: u32| (c as f32 * i / 255.0 * k + d as f32 * (1.0 - k) + 0.5) as u32;
                let (dr, dg, db) = ((*dst >> 16) & 255, (*dst >> 8) & 255, *dst & 255);
                *dst = (blend(r, ir, dr) << 16) | (blend(g, ig, dg) << 8) | blend(b, ib, db);
                continue;
            }
            let cover = if flat {
                flat_cover
            } else {
                let u = (w0 * p0[2] + w1 * p1[2] + w2 * p2[2]) * inv;
                let v = (w0 * p0[3] + w1 * p1[3] + w2 * p2[3]) * inv;
                sample(atlas, tile, u, v)
            };
            if cover == 0 {
                continue;
            }
            let k = a * cover; // 0 .. 255*255
            if k == 255 * 255 {
                *dst = (r << 16) | (g << 8) | b;
                continue;
            }
            let (dr, dg, db) = ((*dst >> 16) & 255, (*dst >> 8) & 255, *dst & 255);
            let nr = (r * k + dr * (65025 - k)) / 65025;
            let ng = (g * k + dg * (65025 - k)) / 65025;
            let nb = (b * k + db * (65025 - k)) / 65025;
            *dst = (nr << 16) | (ng << 8) | nb;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A 64 x 40 rectangle showing the dot grid tile repeated: a dot every 16 pixels,
    /// nothing else, whether sampled by the nearest pixel or bilinearly.
    #[test]
    fn a_tile_repeats() {
        // A 16 x 16 tile at 100, 3600 with one dot in it, at 8, 8.
        let mut a = vec![0u8; ATLAS_W * ATLAS_H];
        a[3608 * ATLAS_W + 108] = 255;
        let [tx, ty, tw, th] = [100u16, 3600, 16, 16];
        let (u0, v0) = (tx as f32, ty as f32);
        let (w, h) = (64u32, 40u32);
        for linear in [0, 1] {
            let corner = |x: f32, y: f32| [x, y, u0 + x, v0 + y];
            let tri = |p: [[f32; 4]; 3]| Tri { p, rgba: 0xffff_ffff, flags: linear, tile: [tx, ty, tw, th] };
            let (tl, tr, bl, br) =
                (corner(0.0, 0.0), corner(w as f32, 0.0), corner(0.0, h as f32), corner(w as f32, h as f32));
            let mut back = vec![0u32; (w * h) as usize];
            let textures = Textures { atlas: &a, images: &[], videos: &[] };
            fill_triangle(&mut back, w as usize, w, h, textures, &tri([tl, tr, br]));
            fill_triangle(&mut back, w as usize, w, h, textures, &tri([tl, br, bl]));
            for y in 0..h {
                for x in 0..w {
                    let dot = x % 16 == 8 && y % 16 == 8;
                    let want = if dot { 0xff_ffff } else { 0 };
                    assert_eq!(back[(y * w + x) as usize], want, "{x}, {y} (linear {linear})");
                }
            }
        }
    }

    /// A 4 x 2 rectangle showing the image texture's pixels at 10, 20, by the nearest
    /// pixel, over a grey background: opaque pixels as they are, a half transparent one
    /// halfway, and the triangle's colour multiplying them.
    #[test]
    fn draws_the_image_texture() {
        let mut images = crate::images::empty();
        let pixels = [[255, 0, 0, 255], [0, 255, 0, 255], [0, 0, 255, 255], [255, 255, 255, 128]];
        for (i, p) in pixels.iter().enumerate() {
            for row in [20, 21] {
                let at = (row * IMAGES_W + 10 + i) * 4;
                images[at..at + 4].copy_from_slice(p);
            }
        }
        let a = vec![0u8; ATLAS_W * ATLAS_H];
        let textures = Textures { atlas: &a, images: &images, videos: &[] };
        let corner = |x: f32, y: f32| [x, y, 10.0 + x, 20.0 + y];
        let (tl, tr, bl, br) = (corner(0.0, 0.0), corner(4.0, 0.0), corner(0.0, 2.0), corner(4.0, 2.0));
        for (rgba, want) in [
            (0xffff_ffff, [0xff0000, 0x00ff00, 0x0000ff, 0xc0c0c0]),
            (0xff00_00ff, [0xff0000, 0x000000, 0x000000, 0xc04040]),
        ] {
            let mut back = vec![0x808080u32; 8];
            for p in [[tl, tr, br], [tl, br, bl]] {
                fill_triangle(&mut back, 4, 4, 2, textures, &Tri { p, rgba, flags: Tri::IMAGE, tile: [0; 4] });
            }
            assert_eq!(&back[..4], &want, "{rgba:08x}");
            assert_eq!(&back[4..], &want, "{rgba:08x}");
        }
    }

    /// A picture is a grid of tiles, each of two triangles. Zoomed to any size, every
    /// pixel in it is drawn exactly once: one left out shows the background as a stray
    /// dot, and one drawn twice is too bright here, where the tiles are half transparent.
    #[test]
    fn tiles_cover_each_pixel_once() {
        let atlas = vec![255u8; ATLAS_W * ATLAS_H];
        let textures = Textures { atlas: &atlas, images: &[], videos: &[] };
        let (w, h) = (400u32, 300u32);
        for step in 0..60 {
            let size = 40.0 + step as f32 * 1.37;
            let (left, top) = (3.3 + step as f32 * 0.17, 1.7 + step as f32 * 0.29);
            let corner = |i: u32, j: u32| [left + i as f32 * size, top + j as f32 * size, 4.0, 4.0];
            let mut back = vec![0u32; (w * h) as usize];
            for j in 0..8 {
                for i in 0..10 {
                    let (tl, tr, bl, br) = (corner(i, j), corner(i + 1, j), corner(i, j + 1), corner(i + 1, j + 1));
                    for p in [[tl, tr, br], [tl, br, bl]] {
                        let t = Tri { p, rgba: 0xffff_ff80, flags: 0, tile: [0; 4] };
                        fill_triangle(&mut back, w as usize, w, h, textures, &t);
                    }
                }
            }
            for y in top.ceil() as u32..h {
                for x in left.ceil() as u32..w {
                    assert_eq!(back[(y * w + x) as usize], 0x80_8080, "{x}, {y} (tiles of {size})");
                }
            }
        }
    }
}
