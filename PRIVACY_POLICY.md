# Privacy Policy — Analogue Tactical

**Last updated:** 2025-01-01

## Overview

Analogue Tactical is a watch face for Garmin Connect IQ devices. It displays
an analogue dial with hour, minute, and optional second hands, plus
user-configurable complications (date, battery, sunrise/sunset, etc.).

## Data Collection

**Analogue Tactical does not collect, store, transmit, or share any personal
data.**

- All sensor data (heart rate, battery, sunrise/sunset times, etc.) is read
  locally on the watch via the Connect IQ Complications API and displayed on
  screen.
- No data leaves the device.
- No analytics, tracking, or advertising SDKs are included.
- No network requests are made.

## Permissions

The app requests the following Connect IQ permission:

- **ComplicationSubscriber** — to read complication data (battery, sunrise/
  sunset, heart rate, etc.) for display on the watch face.

## Settings

User preferences (second-hand mode, 24-hour ring visibility, complication
selections) are stored locally on the device using the Connect IQ Properties
API and the native watch-face configuration API. They are not transmitted to
any server.

## Third-Party Services

None. The app does not integrate with any third-party services.

## Font Licences

The watch face uses Garmin's built-in Roboto Condensed system vector font at
runtime. The offline preview tooling bundles Roboto Condensed (SIL Open Font
License 1.1 — see `art_source/fonts/RobotoCondensed-OFL.txt`) and Barlow
Condensed (SIL Open Font License 1.1 — see `art_source/fonts/OFL.txt`) as
design-reference material. No font files are distributed with the watch face
itself.

## Children's Privacy

The app is not directed at children under 13 and does not knowingly collect
data from children.

## Changes to This Policy

Any changes to this privacy policy will be posted in this repository.

## Contact

For questions about this privacy policy, please open an issue on the
[GitHub repository](https://github.com/kpkdev/analogue_tactical_watchface).
