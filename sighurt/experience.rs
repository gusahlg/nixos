//! gusahlg's sig experience, compiled into the `sig` of this NixOS configuration
//! (packages/sighurt.nix puts it in the sighurt-config-example crate as its `configure()`).
//! Change it here and `nixos-rebuild switch` (a rebuild of sig). For a quick try first, build
//! the sighurt repo's `my-config` branch, whose mine.rs links to this file.
//!
//! It is the default experience (normal and insert, `sig://terminal` and `sig://config` keeping
//! Escape for their program) with vim and qutebrowser habits on top and four modes of its own.
//! config.toml, next to this file (it is ~/.config/sighurt), adds the quickmarks, the search
//! keywords, the colours and the alt- shortcuts, and reloads live without a rebuild.
//!
//! **normal** (changes): `g g` top (`g` alone is now a prefix), `G` bottom; `g t` / `g T`
//! next and previous tab, `g 0` first, `g $` last; `g h` home; `g u` up one directory of the
//! address, `g U` the site's root; `g o` edits the address shown, `g O` edits it in a copy of
//! the tab; `O` a new tab; `D` duplicates the tab, `<` and `>` move it; `c h` / `c l` close the
//! tabs left / right of this one (`c o`, the others, is the default's); `y t` copies the title,
//! `y m` a Markdown link `[title](address)` (`y y` and `y f` are the default's); `ctrl-n` /
//! `ctrl-p` next and previous tab (also from the address line).
//! `ctrl-s` saves the page shown into the downloads folder (`page.save`); `ctrl-shift-v` pastes
//! into the page in the window (`page.paste`: the default's `ctrl-v` is PASSTHROUGH here).
//!
//! **TABS** (`T`): tab management with one hand. `h`/`k` previous, `l`/`j` next, `H`/`L` move
//! the tab, `1`–`9` select, `$` last, `x`/`d` close, `u` reopen, `D` duplicate, `o` close the
//! others, `t` a new tab (and back to normal); Escape, Enter, `q` or `T` leave.
//!
//! **ZOOM** (`z`): `i`/`+` in, `o`/`-` out, `0`/`=` reset, `j`/`k` still scroll; Escape,
//! Enter, `q` or `z` leave.
//!
//! **ENGINE** (`E`): reopen the page in `s` Servo or `w` WPE WebKit, `n` the next engine; then
//! back to normal. Escape or `q` leaves without moving.
//!
//! **PASSTHROUGH** (`ctrl-v`): like insert, but Escape goes to the page as well, for sites with
//! keyboard shortcuts of their own (GitHub, YouTube, Google Docs). Leave it with `ctrl-escape`
//! or `f12` (in tmux only `f12`: tmux sends ctrl-escape as a plain Escape).
//!
//! The window's tabs are a list on the left, with each page's engine shown.
//!
//! Must not own: anything at run time. The actions read only the `Browser` they are given.

use std::num::NonZeroUsize;

use sighurt_config::prelude::*;

/// The experience.
pub fn experience() -> Experience {
    let mut sig = Experience::default();
    let keys = &mut sig.keys;

    keys.add_mode(
        Mode::new("tabs")
            .indicator("TABS")
            .page_text(false)
            .unmatched(Fallback::Take),
    )
    .add_mode(
        Mode::new("zoom")
            .indicator("ZOOM")
            .page_text(false)
            .unmatched(Fallback::Take),
    )
    .add_mode(
        Mode::new("engine")
            .indicator("ENGINE: s servo · w wpe · n next")
            .page_text(false)
            .unmatched(Fallback::Take),
    )
    .add_mode(Mode::new("passthrough").indicator("PASSTHROUGH (f12 leaves)"));

    // ── normal: vim and qutebrowser habits ────────────────────────────────────────────
    keys.normal()
        .bind("g g", "page.send-key home")
        .bind("g t", "tab.next")
        .bind("g T", "tab.previous")
        .bind("g 0", "tab.select 1")
        .bind("g $", "tab.last")
        .bind("g h", "browser.home")
        .bind("g u", custom("up one directory of the address", go_up))
        .bind("g U", custom("the site's root", go_root))
        .bind("g o", custom("edit the address shown", edit_address))
        .bind(
            "g O",
            custom("edit the address in a copy of the tab", edit_in_copy),
        )
        .bind("O", "tab.new")
        .bind("D", "tab.duplicate")
        .bind("<", "tab.move left")
        .bind(">", "tab.move right")
        .bind("c h", custom("close the tabs to the left", close_left))
        .bind("c l", custom("close the tabs to the right", close_right))
        .bind("y t", custom("copy the page's title", copy_title))
        .bind(
            "y m",
            custom("copy a Markdown link to the page", copy_markdown),
        );
    keys.tables(["normal", "line"])
        .bind("ctrl-n", "tab.next")
        .bind("ctrl-p", "tab.previous");

    // The ways into the other modes.
    keys.normal()
        .bind("T", "input.mode tabs")
        .bind("z", "input.mode zoom")
        .bind("E", "input.mode engine")
        .bind("ctrl-v", "input.mode passthrough");

    // Saving the page shown into the downloads folder. The default experience binds this key
    // too; it is written out here because I rely on it.
    keys.normal().bind("ctrl-s", "page.save");
    // Pasting the clipboard into the page in the window. The default's key for it is ctrl-v,
    // which is PASSTHROUGH's here.
    keys.normal().in_window().bind("ctrl-shift-v", "page.paste");

    // ── TABS ──────────────────────────────────────────────────────────────────────────
    let mut tabs = keys.mode("tabs");
    tabs.bind("h", "tab.previous")
        .bind("k", "tab.previous")
        .bind("l", "tab.next")
        .bind("j", "tab.next")
        .bind("H", "tab.move left")
        .bind("L", "tab.move right")
        .bind("$", "tab.last")
        .bind("x", "tab.close")
        .bind("d", "tab.close")
        .bind("u", "tab.reopen")
        .bind("D", "tab.duplicate")
        .bind("o", custom("close the other tabs", close_others))
        .bind(
            "t",
            ["input.mode normal".parse().unwrap(), Command::TabNew(None)],
        );
    for n in 1..=9 {
        tabs.bind(&n.to_string(), format!("tab.select {n}"));
    }
    for leave in ["escape", "enter", "q", "T"] {
        tabs.bind(leave, "input.mode normal");
    }

    // ── ZOOM ──────────────────────────────────────────────────────────────────────────
    let mut zoom = keys.mode("zoom");
    zoom.bind("i", "page.zoom-in")
        .bind("+", "page.zoom-in")
        .bind("o", "page.zoom-out")
        .bind("-", "page.zoom-out")
        .bind("0", "page.zoom-reset")
        .bind("=", "page.zoom-reset")
        .bind("j", "page.send-key down")
        .bind("k", "page.send-key up");
    for leave in ["escape", "enter", "q", "z"] {
        zoom.bind(leave, "input.mode normal");
    }

    // ── ENGINE ────────────────────────────────────────────────────────────────────────
    let back = || -> Command { "input.mode normal".parse().unwrap() };
    keys.mode("engine")
        .bind("s", ["page.open-in servo".parse().unwrap(), back()])
        .bind("w", ["page.open-in wpe".parse().unwrap(), back()])
        .bind("n", [Command::PageSwitchEngine, back()])
        .bind("escape", "input.mode normal")
        .bind("q", "input.mode normal");

    // ── PASSTHROUGH ───────────────────────────────────────────────────────────────────
    keys.mode("passthrough")
        .bind("ctrl-escape", "input.mode normal")
        .bind("f12", "input.mode normal");

    // ── The interface ─────────────────────────────────────────────────────────────────
    sig.ui.tabs.position(Side::Left).engine_label(true);
    sig.ui.address.engine_button(true);
    sig
}

/// The selected tab's committed address.
fn address(browser: &dyn Browser) -> Option<&str> {
    browser.tab(browser.active_tab()).and_then(|tab| tab.url)
}

/// `page.open` of `url`, or nothing (the key is taken) when there is none.
fn open(url: Option<String>) -> Outcome {
    Outcome::run(url.map(Command::PageOpen).into_iter().collect())
}

/// The address one directory up: `https://a.test/b/c/?q` is `https://a.test/b/`, and the
/// root has none. Only http, https and file addresses.
pub fn parent(url: &str) -> Option<String> {
    let (origin, path) = split(url)?;
    let path = path.split(['?', '#']).next().unwrap_or("");
    let trimmed = path.trim_end_matches('/');
    if trimmed.is_empty() {
        return None;
    }
    let cut = trimmed.rfind('/').map_or(0, |i| i + 1);
    Some(format!(
        "{origin}/{}",
        trimmed[..cut].trim_start_matches('/')
    ))
}

/// The site's root, `scheme://host/`; none when the address is already it.
pub fn root(url: &str) -> Option<String> {
    let (origin, path) = split(url)?;
    let root = format!("{origin}/");
    (path != "/" && !path.is_empty()).then_some(root)
}

/// `scheme://host` and the rest (starting with `/`, or empty).
fn split(url: &str) -> Option<(&str, &str)> {
    let rest = ["https://", "http://", "file://"]
        .iter()
        .find_map(|scheme| url.strip_prefix(scheme))?;
    let host_end = rest.find(['/', '?', '#']).unwrap_or(rest.len());
    let at = url.len() - rest.len() + host_end;
    Some((&url[..at], &url[at..]))
}

fn go_up(browser: &dyn Browser) -> Outcome {
    open(address(browser).and_then(parent))
}

fn go_root(browser: &dyn Browser) -> Outcome {
    open(address(browser).and_then(root))
}

/// `g o`: the address line holding the address shown, to change it.
fn edit_address(browser: &dyn Browser) -> Outcome {
    let url = address(browser).map(str::to_owned);
    Outcome::run(vec![Command::LocationFocus(url)])
}

/// `g O`: a copy of the tab, its address in the line to change.
fn edit_in_copy(browser: &dyn Browser) -> Outcome {
    match address(browser) {
        Some(url) => Outcome::run(vec![
            Command::TabDuplicate,
            Command::LocationFocus(Some(url.to_owned())),
        ]),
        None => Outcome::run(vec![Command::TabNew(None)]),
    }
}

/// Closes the tabs `close` picks (by index, given the selected one's), highest number first so the numbers of the
/// ones still to close don't move.
fn close_where(browser: &dyn Browser, close: impl Fn(usize, usize) -> bool) -> Outcome {
    let active = browser.active_tab();
    Outcome::run(
        (0..browser.tab_count())
            .rev()
            .filter(|&index| close(index, active))
            .filter_map(|index| NonZeroUsize::new(index + 1))
            .map(|number| Command::TabClose(Some(number)))
            .collect(),
    )
}

fn close_left(browser: &dyn Browser) -> Outcome {
    close_where(browser, |index, active| index < active)
}

fn close_right(browser: &dyn Browser) -> Outcome {
    close_where(browser, |index, active| index > active)
}

fn close_others(browser: &dyn Browser) -> Outcome {
    close_where(browser, |index, active| index != active)
}

fn copy_title(browser: &dyn Browser) -> Outcome {
    let title = browser.tab(browser.active_tab()).and_then(|tab| tab.title);
    Outcome::run(
        title
            .map(|title| Command::ClipboardCopy(title.to_owned()))
            .into_iter()
            .collect(),
    )
}

/// `y m`: `[title](address)`, the address alone as the text when the page has no title.
fn copy_markdown(browser: &dyn Browser) -> Outcome {
    let Some(tab) = browser.tab(browser.active_tab()) else {
        return Outcome::take();
    };
    let Some(url) = tab.url else {
        return Outcome::take();
    };
    let text = tab.title.unwrap_or(url).replace(['[', ']'], "");
    Outcome::run(vec![Command::ClipboardCopy(format!("[{text}]({url})"))])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn it_has_no_problem_in_either_frontend() {
        let sig = experience();
        let (_, ui_problems) = sig.interface();
        assert_eq!(ui_problems, Vec::<String>::new());
        let (keys, problems) = sig.finish();
        assert_eq!(problems, Vec::<String>::new());
        let help = ["help".to_owned()];
        let commands = sighurt_api::commands::CommandSet::ANY.with_custom(&help);
        for frontend in [Frontend::Gui, Frontend::Terminal] {
            assert_eq!(
                keys.check(&commands, frontend),
                Vec::<String>::new(),
                "{frontend:?}"
            );
        }
        let names: Vec<&str> = keys.modes.iter().map(|m| m.name.as_str()).collect();
        assert_eq!(
            names,
            ["normal", "insert", "tabs", "zoom", "engine", "passthrough"]
        );
        assert_eq!(keys.initial, "normal");
    }

    #[test]
    fn up_and_root() {
        let up = |u| parent(u);
        assert_eq!(
            up("https://a.test/b/c/?q=1#x").as_deref(),
            Some("https://a.test/b/")
        );
        assert_eq!(
            up("https://a.test/b/c").as_deref(),
            Some("https://a.test/b/")
        );
        assert_eq!(up("https://a.test/b").as_deref(), Some("https://a.test/"));
        assert_eq!(up("https://a.test/b/").as_deref(), Some("https://a.test/"));
        assert_eq!(up("https://a.test/"), None);
        assert_eq!(up("https://a.test"), None);
        assert_eq!(up("https://a.test/?q"), None);
        assert_eq!(up("sig://help/keys"), None);
        assert_eq!(
            up("file:///home/u/x.html").as_deref(),
            Some("file:///home/u/")
        );
        assert_eq!(
            root("https://a.test/b/c").as_deref(),
            Some("https://a.test/")
        );
        assert_eq!(root("https://a.test/"), None);
        assert_eq!(root("https://a.test?q").as_deref(), Some("https://a.test/"));
    }
}
