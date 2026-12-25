//! The mouse cursor on a display's cursor plane (a "hardware cursor", which the display
//! moves without redrawing anything). The cursors' pictures are sprites in the texture
//! atlas Elm sends (elm/assets/Sprites/cursor-*.webp); Elm says which part of it to show
//! (protocol::CursorImage), and this turns it into the plane's image. Both renderers use it: /init's for the CPU one, elmos-gpu's for
//! the GPU one, which gets the picture from /init as a line of text (`Picture::line`).

use crate::atlas::{ATLAS_H, ATLAS_W};

/// The size of a display's cursor plane image.
pub const PLANE: usize = 64;

/// A cursor's picture: `width` x `height` device pixels, two bytes each, row by row: how
/// much of the pixel the black outline covers, then how much the fill colour does
/// (0-255). `from_atlas` cuts it out of the texture atlas, where Elm says it is. `hot`
/// is the pixel that points (the hot spot): the plane goes that far up and left of the
/// mouse, and the driver is told it too (drm::set_cursor), because a virtual GPU
/// (QEMU's virtio-gpu) shows the cursor as the host's own pointer, placed by it.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct Picture {
    pub width: usize,
    pub height: usize,
    pub hot: [usize; 2],
    pub pixels: Vec<u8>,
}

impl Picture {
    /// The picture whose fill (and outline, if it has one) is the width x height
    /// rectangle of the atlas with its top left corner there (protocol::CursorImage).
    /// Cut to the cursor plane's size, the hot spot kept inside it.
    pub fn from_atlas(
        atlas: &[u8],
        width: usize,
        height: usize,
        hot: [usize; 2],
        fill: [usize; 2],
        outline: Option<[usize; 2]>,
    ) -> Picture {
        let (width, height) = (width.min(PLANE), height.min(PLANE));
        let hot = [hot[0].min(width.saturating_sub(1)), hot[1].min(height.saturating_sub(1))];
        let at = |[x, y]: [usize; 2], dx: usize, dy: usize| {
            let (x, y) = (x + dx, y + dy);
            if x < ATLAS_W && y < ATLAS_H {
                atlas[(y * ATLAS_W + x) * 4 + 3]
            } else {
                0
            }
        };
        let mut pixels = Vec::with_capacity(width * height * 2);
        for dy in 0..height {
            for dx in 0..width {
                pixels.push(outline.map_or(0, |o| at(o, dx, dy)));
                pixels.push(at(fill, dx, dy));
            }
        }
        Picture { width, height, hot, pixels }
    }

    /// The picture as one line of text, "W H HX HY P", P two hex digits a byte (`parse` reads it).
    pub fn line(&self) -> String {
        let hex: String = self.pixels.iter().map(|p| format!("{p:02x}")).collect();
        let [hx, hy] = self.hot;
        format!("{} {} {hx} {hy} {}", self.width, self.height, if hex.is_empty() { "-" } else { &hex })
    }

    /// Reads what `line` wrote, split into words.
    pub fn parse(words: &[&str]) -> Option<Picture> {
        let [w, h, hx, hy, hex] = words else { return None };
        let (width, height): (usize, usize) = (w.parse().ok()?, h.parse().ok()?);
        let hot = [hx.parse().ok()?, hy.parse().ok()?];
        let hex = if *hex == "-" { "" } else { hex };
        let pixels: Vec<u8> = (0..hex.len() / 2).map(|i| u8::from_str_radix(hex.get(2 * i..2 * i + 2)?, 16).ok()).collect::<Option<_>>()?;
        (pixels.len() == width * height * 2).then_some(Picture { width, height, hot, pixels })
    }

    /// The 64 x 64 ARGB8888 image for a cursor plane: the picture at its top left, the
    /// fill in the given 0xRRGGBBAA colour over the black outline, premultiplied. A
    /// picture bigger than the plane is cut off.
    pub fn plane_image(&self, fill: u32) -> Vec<u32> {
        let mut argb = vec![0u32; PLANE * PLANE];
        if self.pixels.len() != self.width * self.height * 2 {
            return argb;
        }
        let (r, g, b, a) = (fill >> 24, fill >> 16 & 255, fill >> 8 & 255, fill & 255);
        for y in 0..self.height.min(PLANE) {
            for x in 0..self.width.min(PLANE) {
                let i = 2 * (y * self.width + x);
                let (o, f) = (self.pixels[i] as u32, self.pixels[i + 1] as u32);
                // The fill's alpha, then the outline under what it leaves (0-255 each).
                let fa = f * a / 255;
                let oa = o * (255 - fa) / 255;
                let alpha = fa + oa;
                argb[y * PLANE + x] = alpha << 24 | (r * fa / 255) << 16 | (g * fa / 255) << 8 | (b * fa / 255);
            }
        }
        argb
    }
}

/// What /init asked elmos-gpu for and the cursor planes don't show yet, only the newest of each.
#[derive(Debug, Default, PartialEq)]
pub struct Wanted {
    /// The colour, and the picture.
    pub picture: Option<(u32, Picture)>,
    /// The display's connector, and where on it.
    pub place: Option<(u32, i32, i32)>,
}

impl Wanted {
    /// Takes the whole lines out of what /init sent (gpu/src/main.rs has them).
    pub fn read(&mut self, input: &mut Vec<u8>) {
        let Some(end) = input.iter().rposition(|&b| b == b'\n') else { return };
        for line in String::from_utf8_lossy(&input[..end]).lines() {
            match line.split(' ').collect::<Vec<_>>().as_slice() {
                ["c", fill, picture @ ..] => {
                    if let (Ok(fill), Some(picture)) = (fill.parse(), Picture::parse(picture)) {
                        self.picture = Some((fill, picture));
                    }
                }
                ["m", connector, x, y] => {
                    if let (Ok(connector), Ok(x), Ok(y)) = (connector.parse(), x.parse(), y.parse()) {
                        self.place = Some((connector, x, y));
                    }
                }
                _ => {}
            }
        }
        input.drain(..=end);
    }

    pub fn is_empty(&self) -> bool {
        *self == Wanted::default()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_picture_goes_through_a_line_of_text() {
        let p = Picture { width: 2, height: 1, hot: [1, 0], pixels: vec![255, 0, 0, 128] };
        let line = p.line();
        assert_eq!(line, "2 1 1 0 ff000080");
        assert_eq!(Picture::parse(&line.split(' ').collect::<Vec<_>>()), Some(p));
        let empty = Picture::default();
        assert_eq!(Picture::parse(&empty.line().split(' ').collect::<Vec<_>>()), Some(empty));
        assert_eq!(Picture::parse(&["2", "2", "0", "0", "ff00"]), None);
    }

    #[test]
    fn the_plane_image_is_premultiplied() {
        // outline, half-covered fill, fill over outline, nothing
        let p = Picture { width: 4, height: 1, hot: [0, 0], pixels: vec![255, 0, 0, 128, 255, 255, 0, 0] };
        let img = p.plane_image(0xff00_00ff);
        assert_eq!(img[0], 0xff00_0000);
        assert_eq!(img[1], 0x8080_0000);
        assert_eq!(img[2], 0xffff_0000);
        assert_eq!(img[3], 0);
    }

    #[test]
    fn a_picture_comes_out_of_the_atlas() {
        // A 2 x 2 cursor: its fill at 10, 3600, its outline at 20, 3600.
        let mut atlas = crate::atlas::empty();
        atlas[(3600 * ATLAS_W + 11) * 4 + 3] = 255;
        atlas[(3601 * ATLAS_W + 10) * 4 + 3] = 128;
        atlas[(3600 * ATLAS_W + 20) * 4 + 3] = 255;
        let p = Picture::from_atlas(&atlas, 2, 2, [1, 1], [10, 3600], Some([20, 3600]));
        assert_eq!(p.pixels, vec![255, 0, 0, 255, 0, 128, 0, 0]);
        assert_eq!(p.hot, [1, 1]);
        // Without an outline, and cut to the cursor plane.
        let q = Picture::from_atlas(&atlas, 100, 1, [99, 0], [10, 3600], None);
        assert_eq!((q.width, q.hot), (PLANE, [PLANE - 1, 0]));
        assert_eq!(&q.pixels[..4], &[0, 0, 0, 255]);
    }

    #[test]
    fn only_the_newest_place() {
        let mut wanted = Wanted::default();
        let mut input = b"m 31 10 20\nm 31 11 21\nm 32 -5 7\nm 3".to_vec();
        wanted.read(&mut input);
        assert_eq!(wanted, Wanted { picture: None, place: Some((32, -5, 7)) });
        assert_eq!(input, b"m 3");
        input.extend_from_slice(b"2 1 2\n");
        wanted.read(&mut input);
        assert_eq!(wanted.place, Some((32, 1, 2)));
        assert!(input.is_empty());
    }

    #[test]
    fn a_picture_and_a_place() {
        let picture = Picture::default();
        let mut wanted = Wanted::default();
        wanted.read(&mut format!("c 5 {}\nm 31 1 2\nnonsense\n", picture.line()).into_bytes());
        assert_eq!(wanted, Wanted { picture: Some((5, picture)), place: Some((31, 1, 2)) });
    }
}
