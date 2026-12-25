// Copyright (C) 2026 Koimsurai
// SPDX-License-Identifier: AGPL-3.0-only
// Additional terms under section 7 of the license: see NOTICE.

//! Pharaoh's ornament: papyrus, lotus and gold, drawn by the app rather than pasted in.
//!
//! The theme's paper carries a faint frieze of lotus and water lines, its paper has gold corner
//! marks, a gold rule with a lotus cap sits under the path bar, and the theme's own card in
//! Settings › Themes shows an ankh. Everything here is drawn from shapes: a tile made once and
//! repeated ([`super::grain::cover`], the same way the frame's grain is laid), a few quads for the
//! corners, and plain elements for the rule and the ankh. No image ships with it.
//!
//! It is ornament, so it stays under the content: the frieze is a few levels off the paper at
//! most, the corner marks and the rule are the theme's gold at low opacity, and every function
//! here returns `None` unless Pharaoh is the theme in use, which is what keeps the other themes
//! and Carbon exactly as they were.

use std::cell::RefCell;
use std::sync::Arc;

use gpui::{
    AnyElement, App, Bounds, RenderImage, Rgba, Window, canvas, div, point, prelude::*,
    px, size,
};

use crate::theme::{self, Preset};

/// Side of the frieze tile in device pixels: a lotus every 48 px, four of them across.
const TILE: u32 = 192;

thread_local! {
    /// The frieze tile last made, with the color it was made for (packed RGBA).
    static TILE_CACHE: RefCell<Option<(u32, Arc<RenderImage>)>> = const { RefCell::new(None) };
}

/// Whether Pharaoh is the theme in use: the one condition every piece of ornament asks.
pub(crate) fn on() -> bool {
    theme::preset() == Some(Preset::Pharaoh)
}

/// The paper's frieze and its corner marks, as a layer over the paper and under the rows;
/// `None` for every other theme.
pub(crate) fn paper_texture() -> Option<AnyElement> {
    if !on() {
        return None;
    }
    let gold = theme::signal();
    Some(
        canvas(
            |_, _, _| (),
            move |bounds, (), window, cx| paint(bounds, gold, window, cx),
        )
        .absolute()
        .top_0()
        .left_0()
        .size_full()
        .into_any_element(),
    )
}

/// A gold rule with a lotus cap, under the path bar; `None` for every other theme.
pub(crate) fn rule() -> Option<AnyElement> {
    if !on() {
        return None;
    }
    let line = || {
        div()
            .h(px(1.))
            .flex_1()
            .bg(alpha(theme::signal(), 0.22))
    };
    Some(
        div()
            .debug_selector(|| "pharaoh-rule".to_owned())
            .flex_none()
            .w_full()
            .h(px(10.))
            .px(theme::s_16())
            .flex()
            .items_center()
            .gap(theme::s_6())
            // The cap: the lotus bud between two petals, the width of the frieze's lotus.
            .child(line())
            .child(
                div()
                    .flex_none()
                    .flex()
                    .items_end()
                    .gap(px(1.))
                    .child(petal(3., 4., 0.30))
                    .child(petal(5., 7., 0.55))
                    .child(petal(3., 4., 0.30)),
            )
            .child(line())
            .into_any_element(),
    )
}

/// A petal of the lotus cap: `width` wide, `height` tall, `opacity` of the theme's gold.
fn petal(width: f32, height: f32, opacity: f32) -> gpui::Div {
    div()
        .w(px(width))
        .h(px(height))
        .rounded(theme::R_FULL)
        .bg(alpha(theme::signal(), opacity))
}

/// An ankh, `height` tall: the theme's accent glyph, for its card in the gallery.
pub(crate) fn ankh(height: f32) -> AnyElement {
    let gold = theme::signal();
    let stem = height * 0.44;
    let bar = height * 0.30;
    div()
        .flex_none()
        .flex()
        .flex_col()
        .items_center()
        .h(px(height))
        .w(px(height * 0.52))
        .child(
            // The loop: a ring with the stem's colour through it.
            div()
                .w(px(height * 0.34))
                .h(px(height * 0.34))
                .rounded_full()
                .border_2()
                .border_color(alpha(gold, 0.85)),
        )
        .child(div().h(px(stem * 0.5)).w(px(1.5)).bg(alpha(gold, 0.85)))
        .child(div().h(px(1.5)).w(px(bar)).bg(alpha(gold, 0.85)))
        .child(div().h(px(stem * 0.5)).w(px(1.5)).bg(alpha(gold, 0.85)))
        .into_any_element()
}

fn alpha(color: Rgba, a: f32) -> Rgba {
    Rgba { a, ..color }
}

/// Lays the frieze over `bounds` and the gold corner marks inside it.
fn paint(bounds: Bounds<gpui::Pixels>, gold: Rgba, window: &mut Window, cx: &mut App) {
    if let Some(tile) = tile_for(gold, cx) {
        let _ = super::grain::cover(bounds, &tile, window);
    }
    // Corner marks: an L in each corner, inside the paper's rounded edge.
    let ink = alpha(gold, 0.30);
    let arm = px(22.);
    let thin = px(1.);
    let inset = px(10.);
    let left = bounds.left() + inset;
    let right = bounds.right() - inset;
    let top = bounds.top() + inset;
    let bottom = bounds.bottom() - inset;
    let mut quad = |at: gpui::Point<gpui::Pixels>, width, height| {
        window.paint_quad(gpui::fill(Bounds::new(at, size(width, height)), ink));
    };
    // Top left, top right, bottom left, bottom right: a horizontal arm and a vertical one each.
    quad(point(left, top), arm, thin);
    quad(point(left, top), thin, arm);
    quad(point(right - arm, top), arm, thin);
    quad(point(right - thin, top), thin, arm);
    quad(point(left, bottom - thin), arm, thin);
    quad(point(left, bottom - arm), thin, arm);
    quad(point(right - arm, bottom - thin), arm, thin);
    quad(point(right - thin, bottom - arm), thin, arm);
}

/// The tile for `gold`, made now if the last one was for another color.
fn tile_for(gold: Rgba, cx: &mut App) -> Option<Arc<RenderImage>> {
    let key = pack(gold);
    TILE_CACHE.with_borrow_mut(|cache| {
        if let Some((made_for, tile)) = cache.as_ref()
            && *made_for == key
        {
            return Some(Arc::clone(tile));
        }
        let tile = Arc::new(make_tile(gold)?);
        if let Some((_, old)) = cache.replace((key, Arc::clone(&tile))) {
            cx.defer(move |cx| cx.drop_image(old, None));
        }
        Some(tile)
    })
}

fn pack(color: Rgba) -> u32 {
    let channel = |v: f32| (v.clamp(0., 1.) * 255.).round() as u8;
    u32::from_be_bytes([
        channel(color.r),
        channel(color.g),
        channel(color.b),
        channel(color.a),
    ])
}

/// The frieze: a lotus on its stem in each 48 px cell, a water line under it, and a bud between
/// the columns, all of `gold` at the faintest opacity that still reads as a pattern on the paper.
fn make_tile(gold: Rgba) -> Option<RenderImage> {
    /// How far off the paper the pattern sits: a few levels, never more.
    const FAINT: f32 = 0.055;
    /// A second, slightly stronger pass for the lotus itself.
    const STRONG: f32 = 0.085;
    const CELL: u32 = 48;

    let mut bytes = vec![0u8; (TILE * TILE * 4) as usize];
    let mut put = |x: u32, y: u32, a: f32| {
        if x >= TILE || y >= TILE || a <= 0. {
            return;
        }
        let i = ((y * TILE + x) * 4) as usize;
        let alpha = (a.clamp(0., 1.) * 255.).round() as u8;
        // GPUI draws BGRA, unpremultiplied.
        bytes[i] = (gold.b * 255.).round() as u8;
        bytes[i + 1] = (gold.g * 255.).round() as u8;
        bytes[i + 2] = (gold.r * 255.).round() as u8;
        bytes[i + 3] = alpha;
    };

    for row in 0..(TILE / CELL) {
        for col in 0..(TILE / CELL) {
            let x0 = col * CELL;
            let y0 = row * CELL;
            // The water line along the cell's bottom: a run of three short waves.
            for step in 0..CELL {
                let wave = (step / 6) % 2;
                let y = y0 + CELL - 6 + wave * 2;
                put(x0 + step, y, FAINT);
                put(x0 + step, y + 1, FAINT * 0.6);
            }
            // The stem, off the centre so the columns do not line up into stripes.
            let stem_x = x0 + 18 + (row % 2) * 6;
            for y in (y0 + 16)..(y0 + CELL - 8) {
                put(stem_x, y, STRONG);
            }
            // The lotus: a bud over the stem, three pixels wide at its base, one at its tip.
            for (i, half) in [(0u32, 1i32), (1, 2), (2, 2), (3, 1), (4, 0)] {
                for dx in -half..=half {
                    let x = (stem_x as i32 + dx).max(0) as u32;
                    put(x, y0 + 12 + i, STRONG);
                }
            }
            // Two leaves either side of the stem's foot.
            for i in 0..6u32 {
                put(stem_x.saturating_sub(1 + i), y0 + CELL - 10 - i, FAINT);
                put(stem_x + 1 + i, y0 + CELL - 10 - i, FAINT);
            }
            // A bud between the columns, half way up.
            let bud_x = x0 + CELL / 2 + 10;
            for i in 0..3u32 {
                put(bud_x + i, y0 + 26 - i, FAINT);
                put(bud_x + 4 - i, y0 + 26 - i, FAINT);
            }
        }
    }
    let buffer = image::RgbaImage::from_raw(TILE, TILE, bytes)?;
    Some(RenderImage::new(vec![image::Frame::new(buffer)]))
}
