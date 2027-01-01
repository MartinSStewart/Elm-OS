//! Which displays elmos-gpu draws a frame on, and when the frame is done, so that Elm is asked
//! for the next.
//!
//! Displays refresh at moments of their own, even two at 60 Hz. A frame that waits for all of
//! them ends up to a whole refresh later than on one display, so a program that needs 9 ms for
//! its next frame can miss every other one. So one display, the pace setter, decides when a
//! frame is done. It is the fastest of those where something moves. The others show what they can:
//! one still busy with a flip gets the newest scene when that is over, and one whose scene didn't
//! change isn't drawn at all.

use crate::atlas::{Tri, Write};

/// A display is moving when this share of the recent frames changed what it shows. A clock or a
/// blinking cursor is far below it, a 24 Hz video on a 144 Hz display above it.
const MOVING: f32 = 0.1;
/// How much each frame counts in that share: about the last 20 matter.
const NEWEST: f32 = 0.05;

struct Head {
    /// Refreshes a second.
    hz: f32,
    /// The share of recent frames that changed it.
    activity: f32,
    /// It has to show the newest scene, and hasn't started to.
    due: bool,
    /// A page flip is waiting for the display.
    flipping: bool,
}

#[derive(PartialEq)]
enum Frame {
    /// None, or it is done: the next can come.
    Done,
    /// The pace setter hasn't started on it.
    Waiting,
    /// The pace setter's flip to it is waiting for the display.
    Flipping,
}

pub struct Pacing {
    heads: Vec<Head>,
    setter: usize,
    frame: Frame,
}

impl Pacing {
    /// The displays, by how often each refreshes a second.
    pub fn new(refresh_rates: &[f32]) -> Pacing {
        let heads = refresh_rates.iter().map(|&hz| Head { hz, activity: 0.0, due: false, flipping: false }).collect();
        Pacing { heads, setter: 0, frame: Frame::Done }
    }

    /// The last frame is done: time for the next.
    pub fn ready(&self) -> bool {
        self.frame == Frame::Done
    }

    /// A new frame, and whether each display has to change for it.
    pub fn frame(&mut self, changed: &[bool]) {
        for (head, &changed) in self.heads.iter_mut().zip(changed) {
            head.activity += NEWEST * (f32::from(u8::from(changed)) - head.activity);
            head.due |= changed;
        }
        let setter = &self.heads[self.setter];
        // Only a clear difference: changing it can cost a frame, and 59.94 Hz is as good as 60.
        let slowest_better = if setter.activity > MOVING { setter.hz + 1.0 } else { 0.0 };
        let moving = |i: &usize| self.heads[*i].activity > MOVING && self.heads[*i].hz > slowest_better;
        if let Some(better) = (0..self.heads.len()).filter(moving).max_by(|&a, &b| self.heads[a].hz.total_cmp(&self.heads[b].hz)) {
            self.setter = better;
        }
        // Even if it didn't change, as its flip is what frames are timed by.
        self.heads[self.setter].due = true;
        self.frame = Frame::Waiting;
    }

    /// The displays to draw the newest scene on now.
    pub fn to_draw(&self) -> Vec<usize> {
        (0..self.heads.len()).filter(|&i| self.heads[i].due && !self.heads[i].flipping).collect()
    }

    /// This display was drawn, and its page flip waits for the display.
    pub fn flip_queued(&mut self, head: usize) {
        self.heads[head].due = false;
        self.heads[head].flipping = true;
        if head == self.setter && self.frame == Frame::Waiting {
            self.frame = Frame::Flipping;
        }
    }

    /// This display shows what it was last given. True if that finishes the frame.
    pub fn flipped(&mut self, head: usize) -> bool {
        self.heads[head].flipping = false;
        let done = head == self.setter && self.frame == Frame::Flipping;
        if done {
            self.frame = Frame::Done;
        }
        done
    }

    pub fn is_flipping(&self) -> bool {
        self.heads.iter().any(|head| head.flipping)
    }
}

/// Whether two scenes are the same to the last bit.
pub fn same_scene(a: &[Tri], b: &[Tri]) -> bool {
    Tri::as_bytes(a) == Tri::as_bytes(b)
}

/// A rectangle of the atlas: left, top, right, bottom.
#[derive(Clone, Copy)]
pub struct Area([f32; 4]);

impl Area {
    pub fn new(left: u32, top: u32, width: u32, height: u32) -> Area {
        Area([left, top, left + width, top + height].map(|n| n as f32))
    }

    pub fn of(write: &Write) -> Area {
        Area::new(write.left, write.top, write.width, write.height())
    }

    fn touches(&self, other: &Area) -> bool {
        let (Area([l, t, r, b]), Area([left, top, right, bottom])) = (self, other);
        l < right && left < r && t < bottom && top < b
    }

    /// What of the atlas a triangle shows, or None for one that shows a video.
    fn shown_by(t: &Tri) -> Option<Area> {
        if t.video().is_some() {
            return None;
        }
        let [left, top, width, height] = t.tile.map(u32::from);
        if width > 0 {
            return Some(Area::new(left, top, width, height));
        }
        let along = |i: usize| t.p.iter().map(move |p| p[i]);
        let least = |i| along(i).fold(f32::INFINITY, f32::min);
        let most = |i| along(i).fold(f32::NEG_INFINITY, f32::max);
        // Blending reads the pixels next to it too.
        Some(Area([least(2) - 1.0, least(3) - 1.0, most(2) + 1.0, most(3) + 1.0]))
    }
}

/// Whether a scene looks different once these parts of the atlas were written.
pub fn shows_any(scene: &[Tri], written: &[Area]) -> bool {
    !written.is_empty()
        && scene.iter().filter_map(Area::shown_by).any(|shown| written.iter().any(|area| area.touches(&shown)))
}

#[cfg(test)]
mod tests {
    use super::*;

    const REFRESH: f64 = 1000.0 / 60.0;

    /// Frames a second when Elm and drawing take `work` ms a frame, on displays that refresh every
    /// `.0` ms, `.1` ms after the first, of which those with `.2` change each frame. `wait_for_all`
    /// is how it was: every display is drawn and the frame waits for all of them.
    fn rate(displays: &[(f64, f64, bool)], work: f64, wait_for_all: bool) -> f64 {
        let next_refresh = |i: usize, t: f64| {
            let (every, offset, _) = displays[i];
            ((t - offset) / every + 1e-6).floor() * every + every + offset
        };
        let (mut t, mut frames) = (0.0, 0);
        let end = 20_000.0;
        if wait_for_all {
            while t < end {
                t = (0..displays.len()).map(|i| next_refresh(i, t + work)).fold(0.0, f64::max);
                frames += 1;
            }
            return frames as f64 / end * 1000.0;
        }
        let mut pacing = Pacing::new(&displays.iter().map(|d| (1000.0 / d.0) as f32).collect::<Vec<_>>());
        let changed: Vec<bool> = displays.iter().map(|d| d.2).collect();
        let mut flips: Vec<Option<f64>> = vec![None; displays.len()];
        let mut arrives = Some(work);
        while t < end {
            // The next thing to happen: a display refreshes, or Elm's frame comes.
            let flip = (0..flips.len()).filter(|&i| flips[i].is_some()).min_by(|&a, &b| flips[a].unwrap().total_cmp(&flips[b].unwrap()));
            match flip {
                Some(i) if arrives.is_none_or(|a| flips[i].unwrap() <= a) => {
                    t = flips[i].take().unwrap();
                    if pacing.flipped(i) {
                        frames += 1;
                        arrives = Some(t + work);
                    }
                }
                _ => {
                    t = arrives.take().expect("nothing left to happen");
                    assert!(pacing.ready());
                    pacing.frame(&changed);
                }
            }
            for i in pacing.to_draw() {
                flips[i] = Some(next_refresh(i, t));
                pacing.flip_queued(i);
            }
        }
        frames as f64 / end * 1000.0
    }

    #[test]
    fn a_second_display_costs_no_frames() {
        for offset in 0..16 {
            for work in [1.0, 5.0, 9.0, 12.0, 15.0] {
                for (first, second) in [(true, false), (false, true), (true, true)] {
                    let fps = rate(&[(REFRESH, 0.0, first), (REFRESH, offset as f64, second)], work, false);
                    assert!(fps > 59.0, "{fps} fps with {work} ms of work, the second display {offset} ms later");
                }
            }
        }
        // As on one display; waiting for both lost frames from half of the time on.
        assert!(rate(&[(REFRESH, 0.0, true)], 12.0, true) > 59.0);
        assert!(rate(&[(REFRESH, 0.0, true), (REFRESH, 8.0, false)], 12.0, true) < 45.0);
        assert!(rate(&[(REFRESH, 0.0, true), (REFRESH, 8.0, false)], 7.0, true) > 59.0);
    }

    #[test]
    fn displays_drifting_apart() {
        // 60 and 59.94 Hz: where they refresh relative to each other goes round every 17 s.
        let drifting = [(REFRESH, 0.0, true), (1000.0 / 59.94, 0.0, true)];
        assert!(rate(&drifting, 12.0, false) > 59.0);
        assert!(rate(&drifting, 12.0, true) < 55.0);
    }

    #[test]
    fn the_fastest_moving_display_sets_the_pace() {
        let (slow, fast) = (1000.0 / 30.0, 1000.0 / 144.0);
        // A 30 Hz display with nothing moving, or not alone in moving, holds nothing up.
        assert!(rate(&[(slow, 3.0, false), (REFRESH, 0.0, true)], 5.0, false) > 59.0);
        assert!(rate(&[(slow, 3.0, true), (REFRESH, 0.0, true)], 5.0, false) > 59.0);
        // Alone, it sets the pace: more frames would not be seen.
        assert!(rate(&[(REFRESH, 0.0, false), (slow, 3.0, true)], 5.0, false) < 31.0);
        // A 144 Hz display where nothing moves doesn't have Elm work more.
        assert!(rate(&[(REFRESH, 0.0, true), (fast, 3.0, false)], 2.0, false) < 61.0);
        assert!(rate(&[(REFRESH, 0.0, true), (fast, 3.0, true)], 2.0, false) > 140.0);
    }

    #[test]
    fn a_busy_display_gets_the_newest_scene_later() {
        let mut pacing = Pacing::new(&[60.0, 60.0]);
        pacing.frame(&[true, true]);
        assert_eq!(pacing.to_draw(), [0, 1]);
        pacing.flip_queued(0);
        pacing.flip_queued(1);
        assert!(!pacing.ready());
        assert!(pacing.flipped(0));
        assert!(pacing.ready());
        // The second is still waiting for its flip.
        pacing.frame(&[true, true]);
        assert_eq!(pacing.to_draw(), [0]);
        pacing.flip_queued(0);
        assert!(!pacing.flipped(1));
        assert_eq!(pacing.to_draw(), [1]);
        pacing.flip_queued(1);
        assert!(pacing.flipped(0));
        assert!(pacing.is_flipping());
    }

    #[test]
    fn a_blinking_cursor_does_not_set_the_pace() {
        let mut pacing = Pacing::new(&[60.0, 144.0]);
        for frame in 0..600 {
            pacing.frame(&[true, frame % 30 == 0]);
            assert_eq!(pacing.setter, 0);
        }
    }

    #[test]
    fn what_a_write_into_the_atlas_changes() {
        let letter = Tri { p: [[0.0, 0.0, 10.0, 20.0], [5.0, 0.0, 15.0, 20.0], [0.0, 8.0, 10.0, 28.0]], ..Tri::default() };
        assert!(shows_any(&[letter], &[Area::new(0, 0, 11, 21)]));
        assert!(!shows_any(&[letter], &[Area::new(0, 0, 9, 100), Area::new(17, 0, 50, 50)]));
        assert!(!shows_any(&[letter], &[]));
        // Repeated from a tile: u, v say nothing of where that is.
        let tiled = Tri { tile: [100, 100, 32, 32], ..letter };
        assert!(shows_any(&[tiled], &[Area::new(131, 131, 1, 1)]));
        assert!(!shows_any(&[tiled], &[Area::new(0, 0, 50, 50)]));
        // A video isn't in the atlas.
        assert!(!shows_any(&[Tri { flags: Tri::VIDEO, ..tiled }], &[Area::new(0, 0, 2048, 6144)]));
    }
}
