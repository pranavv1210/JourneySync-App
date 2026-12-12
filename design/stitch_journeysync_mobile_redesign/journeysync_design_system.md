---
name: "JourneySync Design System"
description: "Dark-only, precision-crafted design system for JourneySync — combining personal activity tracking with motorcycle group-ride coordination and rider safety."
---

## Overview

JourneySync is a dark-only mobile application that unifies Strava-inspired personal activity tracking and social fitness with advanced motorcycle group-ride planning, live coordination, navigation, and rider safety. The visual language balances **minimalist functional clarity** with **restrained Liquid Glass** overlays for active navigation and map controls. Every surface, typographic scale, and status indicator is engineered for calm, high-contrast legibility on mobile devices in motion, avoiding decorative clutter, neon excess, or generic dashboard templates.

## Colors

JourneySync uses an **exclusively dark** visual system anchored in near-black charcoal (`#10110F`), elevated deep charcoal (`#191B18`), and secondary surfaces (`#222521`). Brand identity is expressed through JourneySync burnt orange (`#D97706`) for primary actions, active navigation, recording states, and route highlights, paired with forest green (`#1B5E20`) for group readiness and safe coordination states, and warm ivory (`#F4EFEA`) for primary text and subtle contrast.

- **Primary (`#D97706`) & Highlight (`#FA9129`):** Used sparingly for primary CTAs, active bottom-navigation states, recording indicators, and active route paths.
- **Secondary (`#1B5E20`) & Safe Accent (`#5DA059`):** Used for group readiness, "With group" rider status, and positive coordination indicators.
- **Surfaces (`#10110F` → `#191B18` → `#222521`):** Tonal elevation steps outward without heavy shadows or harsh borders.
- **Semantic Status:** `success` (`#5DA059`), `warning` (`#FA9129`), and `error` (`#DE3730`) are reserved strictly for state communication—never decorative use. Emergency SOS actions use unambiguous semantic red.

```yaml
colors:
  primary: "#D97706"
  on-primary: "#10110F"
  primary-highlight: "#FA9129"
  primary-container: "#4D2600"
  on-primary-container: "#FFDCC3"
  secondary: "#1B5E20"
  on-secondary: "#F4EFEA"
  secondary-container: "#0C5216"
  on-secondary-container: "#C8FFBF"
  warm-ivory: "#F4EFEA"
  surface: "#10110F"
  on-surface: "#F4EFEA"
  on-surface-variant: "#ACABA8"
  surface-container-low: "#141613"
  surface-container: "#191B18"
  surface-container-high: "#222521"
  surface-container-highest: "#2C302B"
  outline: "#5E5E5C"
  outline-variant: "#30312E"
  success: "#5DA059"
  on-success: "#10110F"
  warning: "#FA9129"
  on-warning: "#10110F"
  error: "#DE3730"
  on-error: "#070707"
  error-container: "#690005"
  on-error-container: "#FFDAD6"
```

## Typography

Typography pairs **Archivo** (geometric/grotesque sans-serif) for brand headings and prominent telemetry with **Commissioner** (humanist sans-serif) for clean, legible body copy and UI labels, and **Spline Sans Mono** for technical codes and coordinates. All distance, duration, speed, and elevation readouts use `tabular-nums` (`tnum`) so live telemetry never jitters.

```yaml
typography:
  display-lg:
    fontFamily: "Archivo"
    fontSize: 40px
    fontWeight: 700
    lineHeight: 44px
    letterSpacing: -0.75px
  display-lg-mobile:
    fontFamily: "Archivo"
    fontSize: 32px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.5px
  headline-lg:
    fontFamily: "Archivo"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.3px
  headline-md:
    fontFamily: "Archivo"
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: -0.2px
  title-lg:
    fontFamily: "Archivo"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Commissioner"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Commissioner"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Commissioner"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Commissioner"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Commissioner"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Commissioner"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.25px
  label-sm:
    fontFamily: "Commissioner"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.3px
  mono-md:
    fontFamily: "Spline Sans Mono"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0px
```

## Layout & Spacing

JourneySync is **mobile-first** (designed for 320px–480px logical widths, targeting 390px as the primary reference). Content uses a fluid single-column grid with consistent `16px` horizontal page margins (`page-margin`) and an `8px` base rhythm (`4px` half-step for tight icon/label alignment). Safe areas for notches, Dynamic Islands, and bottom gesture bars are respected on every screen, and primary scroll content includes bottom clearance for the persistent 5-tab navigation shell.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 16px
```

## Elevation & Depth

Hierarchy relies primarily on **tonal surface layering** (`#10110F` ground → `#191B18` cards → `#222521` nested controls) paired with crisp `1px` `outline-variant` (`#30312E`) borders. Restrained **Liquid Glass** (`bg-surface-container/85 backdrop-blur-md` with a `1px` `outline-variant` border) is used **only** for floating map controls, compact navigation overlays, the bottom navigation bar, and bottom sheets—never for full-screen cards, and never on emergency SOS controls where maximum contrast and clarity are paramount.

## Shapes

Corner radii are disciplined and consistent across the product: `8px` for compact chips and inner controls, `12px` for inputs and standard buttons, `16px` for primary cards and bottom sheets, and `9999px` for status pills, avatars, and circular map/recording controls.

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  md: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Motion is crisp, purposeful, and performance-conscious for mid-range Android devices. Only `transform`, `opacity`, and color properties are animated; `prefers-reduced-motion` is respected, and active riding screens avoid distracting continuous animations.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 240ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 160ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone of voice:** Calm, direct, technically credible, and safety-conscious. Copy avoids hype, buzzwords, or exclamation marks.
- **Capitalisation:** Sentence case for headings, labels, and body copy; concise verb phrases for action buttons (e.g., "Start ride", "Notify group", "Save activity").
- **Terminology:** Use "Ride" for motorcycle sessions, "Activity" for recorded fitness/ride entries, "Host" for group-ride creators, and clear status terms ("With group", "Falling behind", "Disconnected", "Assistance requested").
- **Numbers & Units:** Always use `tabular-nums` for telemetry (`42.8 km`, `1h 18m`, `68 km/h`, `+410 m`).
- **States:** Every data-driven view clearly distinguishes loading, empty, error, and live states without fabricating fake rider activity.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`
