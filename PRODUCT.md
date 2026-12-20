# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Primary: people on Windows 10/11 who want to try or switch to Linux without losing Windows. They land on the site from Discord, a video or a search for "AnuraOS", read in Spanish, and want to know in seconds whether it is safe, whether their games and apps work, and how to install it next to Windows.

Secondary: gamers (Steam, Proton, Modo Juego) and Arch/Hyprland enthusiasts, who look for the technical stack and the `ribbit` CLI. They are served in a secondary layer, not the opening.

## Product Purpose

AnuraOS is a Linux distribution in Spanish, built on Arch Linux with CachyOS kernel and repositories, with its own desktop (Hyprland + Quickshell). The website exists to make a Windows user trust it enough to install it next to Windows, and to give them the files and steps to do it. Success: a visitor understands what AnuraOS is, believes Windows stays safe, and either downloads it or asks to be told when the download is ready.

## Positioning

A complete, polished desktop in Spanish meant to replace Windows: games ready from the first boot, one store without duplicates, files from Windows brought over in one click, and a local assistant (Ribbit AI) that frees its memory when closed. A Windows helper prepares the boot without a USB. Installing next to Windows is possible but secondary, never the headline.

## Operating Context

Visitors compare it against Windows and other "Linux for gamers" distros, usually on a desktop PC they intend to install it on, sometimes first on a phone from a Discord link. They verify downloads with `certutil` (Windows) or `sha256sum`/`gpg` (Linux).

## Capabilities and Constraints

- Static site (HTML/CSS/JS) in `web/`, deployed to Cloudflare Workers (`wrangler.jsonc`). Strict CSP: only same-origin scripts, styles, images and fonts; no CDNs.
- Download block reads its ISO URL from the page; while no URL is set, the download is not available (confirmed: the main download action then becomes "Avísame cuando esté lista" via Discord, and the Windows helper `.exe` is disabled by the same rule).
- Public name and version: "AnuraOS 2 · 2026.12.20". Published files are to be renamed `anuraos-*` (ISO, `.sha256`, `.sig`, helper `Instalar-AnuraOS.exe`) when the user publishes them. The SourceForge project path may still read `ranitaxos` until the user changes it.
- Internal package and command names keep `ranitax-*`, `ribbit`; never shown as the product name.
- Undecided: final download host and URLs for the 2026.12.20 ISO.

## Brand Commitments

- Visible name: AnuraOS (formerly RanitaxOS; "Ranitax" must not appear as the product name anywhere visible).
- Official logo "5B" in two optical sizes (`anura-logo-display.svg` above 24 px, `anura-logo-sm.svg` 16-24 px), ink `#FFFFFF` on dark and `#11151E` on light.
- Desktop language "Tonal Translúcido": tonal surfaces, real blur, no 1 px borders, no neon gradients, window buttons `− □ ×` (never macOS traffic lights). No emoji as UI icons.
- Voice: Spanish, direct, honest about limits (unsigned helper and SmartScreen, maintenance states).

## Evidence on Hand

- Real screenshots of the desktop, to be re-captured from the 2026.12.20 ISO in light and dark mode (desktop, Control Center, Personalizar, Anura Store, launcher, welcome).
- Official wallpapers `ondas-noche`, `ondas-dia`, `horizonte-noche`, `horizonte-dia`.
- Real verification data: SHA-256 sums and GPG fingerprint `1BE4 6EA1 2C07 A33A 5EC0 B281 59FA F8BA B29A E01E`.
- Community: Discord. No testimonials, user counts, benchmarks or press exist; do not invent them.

## Product Principles

1. Clear about the disk: every install path says what happens to the user's data (switching fully is the main path; keeping Windows is an option).
2. Honest status: never promise a download, feature or version that is not real.
3. Benefits first, stack second: lead with what the user gets, keep jargon in a technical layer.
4. Verifiable: hashes and signature are always one step from the download.

## Accessibility & Inclusion

Spanish-first copy. Keyboard and screen-reader support, visible focus, `prefers-reduced-motion` respected, WCAG AA contrast.
