//! Video pictures, between the processes that make and show them. elmos-video (host/video)
//! decodes pictures into memory it shares with /init (a memfd), /init picks the one to show
//! (init/src/video.rs), and it is drawn from there: by /init's rasteriser, or by elmos-gpu,
//! which opens the same memory. So a picture (3 MB at 1920 x 1080) is never sent through a
//! pipe.
//!
//! The memory is `SLOTS` places for a picture, `SLOT_BYTES` apart; only the parts written
//! take any memory. A picture is planar YCbCr with half as many chroma pixels both ways
//! (4:2:0), 8 bits: `w` x `h` bytes of Y, then `w / 2` x `h / 2` of Cb, then as many of Cr.
//!
//! What /init writes to elmos-video's stdin (little-endian):
//!   1 (u8), epoch (u32)                    forget everything before: other pictures follow
//!   2 (u8), time (f64), length (u32), data the next compressed picture (an H.264 access
//!                                          unit, with start codes, or a VP8 frame), and
//!                                          when it is shown
//!   3 (u8), time (f64)                     what is shown now: earlier pictures can be skipped
//!   4 (u8), slot (u32)                     this place is free again
//! and what elmos-video writes to its stdout:
//!   epoch, slot, w, h (u32 each), time (f64)   a decoded picture is in this place

/// The biggest picture: 4096 x 2304.
pub const MAX_PIXELS: usize = 4096 * 2304;
pub const SLOT_BYTES: usize = MAX_PIXELS * 3 / 2;
/// H.264 can put up to 16 pictures between one and those it is decoded from, and /init keeps
/// a few that are on the screen. There must be more than that together, or every place could be
/// taken by a picture whose turn comes after one that has no place.
pub const SLOTS: usize = 24;

/// The bytes a picture takes.
pub fn picture_bytes(w: u32, h: u32) -> usize {
    let (w, h) = (w as usize, h as usize);
    w * h + 2 * (w / 2) * (h / 2)
}

/// Memory shared with another process, mapped here for reading (`writable` for elmos-video).
pub struct Shared {
    at: *mut u8,
}

// SAFETY: it is only a mapping; who may read or write which place is settled by messages.
unsafe impl Send for Shared {}
unsafe impl Sync for Shared {}

impl Shared {
    /// All `SLOTS` places of the memfd `fd`. Its size must be sealed (init/src/video.rs), so
    /// that the other process can't take the memory away under us.
    pub fn map(fd: i32, writable: bool) -> Option<Shared> {
        let protection = if writable { libc::PROT_READ | libc::PROT_WRITE } else { libc::PROT_READ };
        // SAFETY: a new mapping, placed by the kernel.
        let at = unsafe { libc::mmap(std::ptr::null_mut(), SLOTS * SLOT_BYTES, protection, libc::MAP_SHARED, fd, 0) };
        (at != libc::MAP_FAILED).then_some(Shared { at: at as *mut u8 })
    }

    /// The first `len` bytes of a place.
    pub fn slot(&self, slot: usize, len: usize) -> &[u8] {
        assert!(slot < SLOTS && len <= SLOT_BYTES);
        // SAFETY: inside the mapping. elmos-video writes only to places it was told are free.
        unsafe { std::slice::from_raw_parts(self.at.add(slot * SLOT_BYTES), len) }
    }

    /// The same to write to, in a writable mapping.
    pub fn slot_mut(&mut self, slot: usize, len: usize) -> &mut [u8] {
        assert!(slot < SLOTS && len <= SLOT_BYTES);
        // SAFETY: inside the mapping, and &mut self.
        unsafe { std::slice::from_raw_parts_mut(self.at.add(slot * SLOT_BYTES), len) }
    }
}

impl Drop for Shared {
    fn drop(&mut self) {
        // SAFETY: `map` made it, with this size.
        unsafe { libc::munmap(self.at as *mut libc::c_void, SLOTS * SLOT_BYTES) };
    }
}

/// Which colours a video's Y, Cb and Cr stand for.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct Colors {
    /// The matrix of HD video (BT.709) rather than of older, smaller video (BT.601).
    pub bt709: bool,
    /// Y, Cb and Cr use all of 0 to 255, rather than 16 to 235 (Y) and 16 to 240.
    pub full_range: bool,
}

impl Colors {
    pub fn to_bits(self) -> u32 {
        self.bt709 as u32 | (self.full_range as u32) << 1
    }

    pub fn from_bits(bits: u32) -> Colors {
        Colors { bt709: bits & 1 != 0, full_range: bits & 2 != 0 }
    }

    /// What to multiply Y and the chroma by after taking 16 / 255 (or 0) from Y and 128 / 255
    /// from the chroma: [Y, Cr in red, Cb in green, Cr in green, Cb in blue].
    pub fn factors(self) -> [f32; 5] {
        let (kr, kb) = if self.bt709 { (0.2126, 0.0722) } else { (0.299, 0.114) };
        let kg = 1.0 - kr - kb;
        let (y, c) = if self.full_range { (1.0, 1.0) } else { (255.0 / 219.0, 255.0 / 224.0) };
        [
            y,
            2.0 * (1.0 - kr) * c,
            -2.0 * kb * (1.0 - kb) / kg * c,
            -2.0 * kr * (1.0 - kr) / kg * c,
            2.0 * (1.0 - kb) * c,
        ]
    }

    /// What to take from Y first, of 0 to 1.
    pub fn black(self) -> f32 {
        if self.full_range { 0.0 } else { 16.0 / 255.0 }
    }
}

/// The picture a video shows, for elmos-gpu: 7 u32s in each frame (init/src/gpu.rs).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct Shown {
    /// The memfd, as a descriptor of /init, and a number of its own: descriptors are reused.
    pub fd: u32,
    pub memory: u32,
    /// Counts pictures, so a frame showing the same one again needs no work.
    pub stamp: u32,
    pub slot: u32,
    /// 0 for a video that has no picture yet.
    pub w: u32,
    pub h: u32,
    pub colors: Colors,
}

impl Shown {
    pub const BYTES: usize = 7 * 4;

    pub fn to_bytes(self) -> Vec<u8> {
        [self.fd, self.memory, self.stamp, self.slot, self.w, self.h, self.colors.to_bits()]
            .iter()
            .flat_map(|n| n.to_ne_bytes())
            .collect()
    }

    pub fn from_bytes(bytes: &[u8; Shown::BYTES]) -> Shown {
        let n = |i: usize| u32::from_ne_bytes([bytes[4 * i], bytes[4 * i + 1], bytes[4 * i + 2], bytes[4 * i + 3]]);
        Shown { fd: n(0), memory: n(1), stamp: n(2), slot: n(3), w: n(4), h: n(5), colors: Colors::from_bits(n(6)) }
    }

    /// Whether its numbers can be a picture in the shared memory.
    pub fn is_valid(&self) -> bool {
        valid_size(self.w, self.h) && (self.slot as usize) < SLOTS
    }
}

pub fn valid_size(w: u32, h: u32) -> bool {
    w >= 2 && h >= 2 && w <= 8192 && h <= 8192 && picture_bytes(w, h) <= SLOT_BYTES
}

/// A picture for the CPU rasteriser.
#[derive(Clone, Copy)]
pub struct Picture<'a> {
    pub w: usize,
    pub h: usize,
    /// Y, Cb and Cr after each other.
    pub planes: &'a [u8],
    pub colors: Colors,
}

impl Picture<'_> {
    /// The colour at u, v, fractions of the picture (0, 0 its top left corner, 1, 1 its bottom right), red,
    /// green and blue from 0 to 255: Y blended from the four pixels around, and the nearest chroma.
    pub fn sample(&self, factors: [f32; 5], u: f32, v: f32) -> [f32; 3] {
        let (w, h) = (self.w, self.h);
        let (x, y) = (u * w as f32 - 0.5, v * h as f32 - 0.5);
        let (x0, y0) = (x.floor(), y.floor());
        let (fx, fy) = (x - x0, y - y0);
        let column = |x: f32| (x.max(0.0) as usize).min(w - 1);
        let row = |y: f32| (y.max(0.0) as usize).min(h - 1) * w;
        let (left, right, top, bottom) = (column(x0), column(x0 + 1.0), row(y0), row(y0 + 1.0));
        let luma = |at: usize| self.planes[at] as f32;
        let upper = luma(top + left) * (1.0 - fx) + luma(top + right) * fx;
        let lower = luma(bottom + left) * (1.0 - fx) + luma(bottom + right) * fx;
        let luma = upper * (1.0 - fy) + lower * fy;
        let (cw, ch) = (w / 2, h / 2);
        let chroma = ((v * ch as f32).max(0.0) as usize).min(ch - 1) * cw + ((u * cw as f32).max(0.0) as usize).min(cw - 1);
        let cb = self.planes[w * h + chroma] as f32 - 128.0;
        let cr = self.planes[w * h + cw * ch + chroma] as f32 - 128.0;
        let luma = (luma - 255.0 * self.colors.black()) * factors[0];
        [
            (luma + factors[1] * cr).clamp(0.0, 255.0),
            (luma + factors[2] * cb + factors[3] * cr).clamp(0.0, 255.0),
            (luma + factors[4] * cb).clamp(0.0, 255.0),
        ]
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn colors() {
        let color = |colors: Colors, ycc: [u8; 3]| {
            let planes = [ycc[0], ycc[0], ycc[0], ycc[0], ycc[1], ycc[2]];
            Picture { w: 2, h: 2, planes: &planes, colors }.sample(colors.factors(), 0.5, 0.5).map(|c| c.round() as u8)
        };
        let hd = Colors { bt709: true, full_range: false };
        assert_eq!(color(hd, [16, 128, 128]), [0, 0, 0]);
        assert_eq!(color(hd, [235, 128, 128]), [255, 255, 255]);
        // Red, as ITU-R BT.709 and BT.601 have it.
        assert_eq!(color(hd, [63, 102, 240]), [255, 1, 0]);
        assert_eq!(color(Colors { bt709: false, full_range: false }, [81, 90, 240]), [254, 0, 0]);
        assert_eq!(color(Colors { bt709: false, full_range: true }, [76, 85, 255]), [254, 0, 0]);
    }

    #[test]
    fn shown_bytes() {
        let shown = Shown { fd: 9, memory: 1, stamp: 2, slot: 3, w: 1920, h: 1080, colors: Colors { bt709: true, full_range: false } };
        assert_eq!(Shown::from_bytes(&shown.to_bytes().try_into().unwrap()), shown);
        assert!(shown.is_valid());
        assert!(!Shown { slot: SLOTS as u32, ..shown }.is_valid());
        assert!(!Shown { w: 8192, h: 8192, ..shown }.is_valid());
        assert!(!Shown::default().is_valid());
    }
}
