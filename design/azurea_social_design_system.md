---
name: "Azurea Social"
description: "Minimal, air-filled mobile social feed design system built on crisp white surfaces with turquoise and azure-blue accents."
---

## Overview

Azurea Social reimagines the mobile photo-sharing homepage with a calm, gallery-like minimalism. Generous white negative space lets photography breathe, while cool turquoise and deep azure-blue accents guide attention to active stories, primary actions, and social engagement without visual noise.

Designed for mobile-first everyday browsing, the interface feels crisp, effortless, and refined—replacing loud gradients and cluttered chrome with clean typographic hierarchy, hairline tonal separation, and tactile micro-interactions.

## Colors

The palette pairs a crisp white canvas (`surface-container-lowest: #FFFFFF` and `surface: #F8F9FF`) with a deep, accessible turquoise primary (`#00647C`) and a vibrant royal blue secondary (`#1D4ED8`). Brighter turquoise (`turquoise-accent`) and azure (`azure-accent`) tokens are reserved strictly for non-text decorative accents such as story rings and active indicators.

- **Primary (Turquoise):** Anchors primary interactive actions, active navigation states, and brand highlights.
- **Secondary (Blue):** Complements turquoise in story rings, verified badges, and secondary interactive accents.
- **Surface (Crisp White):** Dominates the canvas so user photography remains the focal point.

```yaml
colors:
  turquoise-accent: "#06B6D4"
  azure-accent: "#2563EB"
  primary-80: "#6CD3F7"
  primary-95: "#DDF4FF"
  secondary-95: "#EFEFFF"
  light:
    primary: "#00647C"
    on-primary: "#FFFFFF"
    primary-container: "#007F9D"
    on-primary-container: "#FAFDFF"
    secondary: "#1D4ED8"
    on-secondary: "#FFFFFF"
    secondary-container: "#4069F2"
    on-secondary-container: "#FFFBFF"
    tertiary: "#894E00"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#A86516"
    on-tertiary-container: "#FFFBFF"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#93000A"
    background: "#F8F9FF"
    on-background: "#0B1C30"
    surface: "#F8F9FF"
    surface-dim: "#CBDBF5"
    surface-bright: "#F8F9FF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#EFF4FF"
    surface-container: "#E5EEFF"
    surface-container-high: "#DCE9FF"
    surface-container-highest: "#D3E4FE"
    on-surface: "#0B1C30"
    surface-variant: "#D9E4EA"
    on-surface-variant: "#3E484D"
    outline: "#6E797E"
    outline-variant: "#BDC8CE"
    inverse-surface: "#213145"
    inverse-on-surface: "#EAF1FF"
    inverse-primary: "#6CD3F7"
  dark:
    primary: "#6CD3F7"
    on-primary: "#003543"
    primary-container: "#269DBE"
    on-primary-container: "#00212B"
    secondary: "#B7C4FF"
    on-secondary: "#002682"
    secondary-container: "#0040CB"
    on-secondary-container: "#B2C0FF"
    tertiary: "#FFB873"
    on-tertiary: "#4B2800"
    tertiary-container: "#C98031"
    on-tertiary-container: "#301800"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    background: "#031427"
    on-background: "#D3E4FE"
    surface: "#031427"
    surface-dim: "#031427"
    surface-bright: "#2A3A4F"
    surface-container-lowest: "#000F21"
    surface-container-low: "#0B1C30"
    surface-container: "#102034"
    surface-container-high: "#1B2B3F"
    surface-container-highest: "#26364A"
    on-surface: "#D3E4FE"
    surface-variant: "#3E484D"
    on-surface-variant: "#BDC8CE"
    outline: "#879298"
    outline-variant: "#3E484D"
    inverse-surface: "#D3E4FE"
    inverse-on-surface: "#213145"
    inverse-primary: "#006780"
```

## Typography

**Wix Madefor Display** brings geometric clarity and modern poise to brand wordmarks and section headers. **Instrument Sans** handles usernames, captions, and navigation labels with clean neo-grotesque legibility at small mobile sizes. **Source Code Pro** is reserved for tabular counts and timestamps where alignment matters.

```yaml
typography:
  display-lg:
    fontFamily: "Wix Madefor Display"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 42px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Wix Madefor Display"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.4px
  headline-lg:
    fontFamily: "Wix Madefor Display"
    fontSize: 34px
    fontWeight: 700
    lineHeight: 40px
    letterSpacing: -0.3px
  headline-lg-mobile:
    fontFamily: "Wix Madefor Display"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 30px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Wix Madefor Display"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: -0.2px
  title-lg:
    fontFamily: "Instrument Sans"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Instrument Sans"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  title-sm:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Instrument Sans"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Instrument Sans"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.2px
  mono-sm:
    fontFamily: "Source Code Pro"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0px
```

## Layout & Spacing

Mobile screens use a single-column **Fluid Grid** anchored at `390px` viewport width with `16px` horizontal page margins and a strict `4px` / `8px` spacing rhythm. Feed cards and story rails breathe with generous vertical separation rather than heavy boxes.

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

Hierarchy relies on **tonal layering and ghost borders** rather than drop shadows. Pure white post cards (`surface-container-lowest`) sit cleanly over the subtle cool-white canvas (`surface`) or are separated by hairline `outline-variant` dividers at low opacity. Sticky top and bottom navigation bars use crisp white surfaces with a subtle bottom/top hairline border (`border-light-outline-variant/40`), avoiding heavy shadows or blur.

## Shapes

The shape language is **softly geometric**: all profile avatars (stories, post headers, navigation, and profile views) use a vertical playing-card rectangle (`2:3` or `3:4` proportion with `rounded-lg` / `rounded-md` / `rounded-sm`), action pills are fully circular (`full`), and media frames and feed cards use generous `16px`–`24px` corners (`lg` / `xl`) to feel modern and approachable.

```yaml
rounded:
  sm: 6px
  DEFAULT: 12px
  md: 14px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Interactions are **crisp and immediate**: likes, bookmarks, and story ring taps respond within `120ms` using `transform` and `opacity` only. View transitions decelerate smoothly over `220ms` to keep scrolling and modal previews feeling weightless.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

Copy is **natural, concise, and warm** in Turkish, matching everyday mobile social usage. Actions use clear verbs ("Takip Et", "Paylaş", "Kaydet"), timestamps stay compact ("18 dk", "2 sa"), and numbers use tabular figures so like and comment counts never jitter.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Avatar** → `@components/avatar.html` — `avatar-image`, `avatar-editable`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
