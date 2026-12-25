// Copyright (C) 2026 Koimsurai
// SPDX-License-Identifier: AGPL-3.0-only
// Additional terms under section 7 of the license: see NOTICE.

//! Settings › Themes: a gallery of themes, each card a preview of the theme itself.
//!
//! A theme is more than a palette: it sets the paper, the ink and the accent, and the app takes
//! its density, corner radius and material from it too (`workspace::look`). Each card is drawn
//! from that theme's own colors ([`theme::preset_preview`]), so the gallery shows every theme at
//! once, whatever the current one is, and the one in use is marked with the accent.

use std::rc::Rc;

use gpui::{AnyElement, App, Context, IntoElement, ParentElement, Styled, div, prelude::*, px};
use rust_i18n::t;

use super::rows::set;
use super::tiles::{Held, Pick, TileLook, mini_window, pick, radio_group};
use super::{Page, SettingsPanel};
use crate::a11y::A11yExt as _;
use crate::settings::ThemePreset;
use crate::theme::{self, Preset};

/// A card's width and the height of its preview.
const CARD: (f32, f32) = (176., 104.);

/// The gallery: every theme as a card, in a wrapping row.
pub(super) fn gallery(p: &Page<'_>, _: &mut Context<SettingsPanel>) -> AnyElement {
    let focus = &p.panel.radios[2];
    let focused = focus.is_focused(p.window);
    let held: Held = (focused, focused && p.window.last_input_was_keyboard());
    let mut picks = Vec::new();
    let mut at = None;
    let cards = Preset::ALL
        .iter()
        .enumerate()
        .map(|(ix, &preset)| {
            let selected = p.s.theme_preset == ThemePreset::of(preset);
            if selected {
                at = Some(ix);
            }
            let pick = pick(
                move |st| st.theme_preset = ThemePreset::of(preset),
                held,
                selected,
            );
            picks.push(Rc::clone(&pick.0));
            card(("theme-card", ix), preset, selected, &pick)
        })
        .collect();
    radio_group("theme-cards", t!("settings.themes"), focus, picks, at, cards).into_any_element()
}

/// One theme's card: its own mini window, its name and what it changes.
fn card(
    id: (&'static str, usize),
    preset: Preset,
    selected: bool,
    (apply, claim, ring): &Pick,
) -> AnyElement {
    let apply = Rc::clone(apply);
    let on_pick = move |_: &gpui::ClickEvent, _: &mut gpui::Window, cx: &mut App| {
        let apply = Rc::clone(&apply);
        set(cx, move |s| apply(s));
    };
    let name = t!(preset.key()).into_owned();
    let read = name.clone();
    let note = t!(preset.note()).into_owned();
    let preview = mini_window(TileLook::preset(preset), CARD.0).into_any_element();
    let tile = div()
        .id(id)
        .debug_selector(move || format!("{}-{}", id.0, id.1))
        .a11y_lazy(gpui::Role::RadioButton, move || read.clone())
        .aria_toggled(crate::a11y::toggled(selected))
        .when(
            *claim,
            gpui::StatefulInteractiveElement::aria_active_descendant,
        )
        .w(px(CARD.0))
        .flex()
        .flex_col()
        .rounded(theme::r_8())
        .border_2()
        .overflow_hidden()
        .cursor_pointer()
        .when(selected, |d| d.border_color(theme::signal()))
        .when(!selected, |d| {
            d.border_color(theme::line())
                .hover(|s| s.border_color(theme::line_strong()))
        })
        .child(
            div()
                .h(px(CARD.1))
                .flex()
                .overflow_hidden()
                .child(preview),
        )
        .child(
            div()
                .px(theme::s_6())
                .py(theme::s_4())
                .flex()
                .flex_col()
                .gap(theme::s_2())
                .child(
                    div()
                        .flex()
                        .items_center()
                        .gap(theme::s_4())
                        .child(
                            div()
                                .text_size(theme::fs_12())
                                .when(selected, |d| d.font_weight(theme::FW_STRONG))
                                .child(name),
                        )
                        // Pharaoh carries its own glyph beside its name.
                        .when(preset == Preset::Pharaoh, |d| {
                            d.child(crate::workspace::ornament::ankh(13.))
                        }),
                )
                .child(
                    div()
                        .text_size(theme::fs_11())
                        .text_color(theme::text_muted())
                        .child(note),
                ),
        )
        .on_click(on_pick);
    // The keyboard ring, outside the card, its room taken back so nothing moves (as the tiles).
    let room = px(4.);
    div()
        .m(-room)
        .p(px(2.))
        .rounded(theme::r_8() + room)
        .border_2()
        .border_color(if *ring { theme::text() } else { theme::clear() })
        .child(tile)
        .into_any_element()
}
