# Design

## Context

See proposal.md for motivation, and option E on the "Round 2" page of the design canvas (https://claude.ai/artifact/S4gVu572ge7re7kkroqC5d) for the look.

- `main_menu.gd` builds the corner once in `_ready()` and never listens to `Trainer.devices_changed`, although `connect_remembered()` connects devices while Home is open.
- `Trainer._reconnect` holds every remembered device being tried. Its retries never end (every 30 s at the slowest), so being in it doesn't mean a connection is likely. The search at launch does end, after `SEARCH_SECONDS` (30 s), and emits `found_changed`.
- `Trainer.remembered` is only names and ids, so a device that was used before can be listed when it is off.
- The profile can't tell a typed 200 W from the default. The FTP reminder counts its answers, up to 3.
- Small windows are 593×356 logical at 800×480. Android is locked to landscape.

## Goals / Non-Goals

**Goals:**
- One card with the same content and measurements at every size.
- Status rules that tests can check without a screen.

**Non-Goals:**
- Changing how devices connect, or the Devices and Profile screens.
- Replacing the FTP reminder: it offers the ramp test, the card only states the fact.

## Decisions

**The status comes from `Trainer.slot_status(kind)`**, returning `connected`, `connecting`, `disconnected` or `missing`. A device in the slot gives its own state. Otherwise it is `connecting` while a retry for that slot exists and the search is running, else `missing`. Alternative: show `connecting` whenever a retry exists; rejected, because a trainer that is off would say so forever. Quiet retries go on after the search, and the row turns to "Connected" if one succeeds.

**The FTP rule is `Profile.ftp_unchecked()`**: the FTP equals the default and the reminder has fewer than 3 answers. `ftp_nudge_due()` uses it too, so the two can't disagree. Alternative: a new "FTP confirmed" setting; rejected as more to store and explain.

**Two buttons that stay, rows that are rebuilt.** On `devices_changed` and `found_changed`, only the rows inside the devices button and the title are rebuilt, so focus never moves. A `Button` doesn't size to its children, so its minimum height is set from its rows, never below `MIN_TOUCH`.

**The title names a count, the rows name the thing.** Only a row that counts is amber; a missing strap is muted. Every status is written out, so colour is never alone. Each button's `accessibility_name` is its full text.

**Medium windows move the menu left.** A 290 px card beside a centred 400 px menu needs 1060 px. Below that, `_fit()` places the menu at the left as the small layout does, at its normal size. Alternatives: a shorter card, which is a third layout to keep; or a narrower card, which still collides at 900 px.

**The card is 290 px wide at every size.** The first version was 340 px with larger text in large windows, which was too big. In small windows, five device rows of 26 px, the title and the rider come to about 270 px, which ends above the bottom buttons. Long device names are cut with an ellipsis; the tooltip has them in full.

**The FTP reminder wraps in small windows.** Its text and buttons made the menu up to 358 px wide, under the card. Smaller, wrapping text and buttons keep the menu at 240 px, and the wordmark, which the reminder already pushed off the top, is hidden while it shows.

**4 new strings:** "Ready to ride", "1 thing to check", "%d things to check", "Still the default". The statuses, "Trainer" and "FTP" are translated already.

## Risks / Trade-offs

- [A rider whose FTP really is 200 W sees the warning until the third answer to the reminder] → Accepted: the reminder already works this way.
- [Five devices in small windows leave about 10 px above the bottom buttons] → A test covers that case; the row height is the value to reduce.
- [`found_changed` fires for every device found nearby] → A rebuild is a few labels; do it once per frame, as the Devices screen does.
- [The FTP reminder and the card both mention the default FTP] → Accepted: the reminder is occasional and is the only one offering the test.
