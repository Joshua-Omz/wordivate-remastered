# Wordivate Client: UI Visual System Specification

This document records the design tokens, visual hierarchy, and component guidelines for the Wordivate Flutter client based on the approved UI Visual System.

---

## 1. Design Philosophy: Focused Cognitive Ergonomics

Wordivate is an educational tool designed for deep vocabulary comprehension. The visual language follows three primary axioms:
1. **Low Distraction:** High-contrast, near-black surfaces (`#111111` / `#000000`) minimize eye strain and battery usage on mobile AMOLED displays while keeping user focus on textual nuances.
2. **Cardinal Rule #1 Enforced Visually:** Authoritative dictionary definitions and personal learner interpretations are displayed side by side in distinct card containers and are **never merged**.
3. **Calm Feedback:** Progress and status are conveyed through subtle status pills (`Learning` in cyan, `Committed` in mint) and circular progress rings rather than noisy, distracting gamification.

---

## 2. Color Palette & Semantic Tokens

### 2.1 Dark Theme (AMOLED Black — Default)

| Token Name | Hex Code | Color Role |
| :--- | :---: | :--- |
| `primary` | `#6366F1` | Primary brand indigo; CTAs, FAB, active toggle fills |
| `secondary` | `#8B5CF6` | Secondary purple; brand gradients, assistant accents |
| `accent` | `#22D3EE` | Bright cyan; `Learning` status pill, active session indicator |
| `surface` | `#111111` | Card backgrounds, text input fill, bottom sheets |
| `surfaceBorder` | `#1F1F1F` | Subtle borders, input strokes, list dividers |
| `textPrimary` | `#FFFFFF` | Headwords, primary headings, user input |
| `textSecondary` | `#A1A1AA` | Body dialogue, explanation copy, definition text |
| `textMuted` | `#687280` | Phonetic transcriptions, timestamps, placeholder text |
| `success` | `#4EC9B0` | `Committed` badge, successful recall rating feedback |
| `error` | `#EF4444` | Validation errors, discrepancy warnings |

### 2.2 Light Theme

| Token Name | Hex Code | Color Role |
| :--- | :---: | :--- |
| `primary` | `#6366F1` | Primary brand indigo |
| `secondary` | `#8B5CF6` | Secondary purple |
| `accent` | `#22D3EE` | Cyan accent |
| `surface` | `#FFFFFF` | Clean white card and input backgrounds |
| `surfaceBorder` | `#E5E7EB` | Neutral gray dividers and borders |
| `textPrimary` | `#111827` | High-contrast dark charcoal headings |
| `textSecondary` | `#4B5563` | Slate body copy |
| `textMuted` | `#9CA3AF` | Light gray metadata and placeholders |
| `success` | `#10B981` | Emerald green success badge |
| `error` | `#EF4444` | Red alerts and error states |

---

## 3. Typography Hierarchy (Font: Inter)

The typographic system utilizes **Inter** (via `google_fonts`) with negative letter spacing on headlines for optical compactness:

| Text Style | Size | Weight | Tracking | Primary Usage |
| :--- | :---: | :---: | :---: | :--- |
| `displayLarge` (H1) | 32 px | Semibold (w600) | -1.0% | Captured headword title, welcome splash |
| `displayMedium` (H2) | 24 px | Semibold (w600) | -1.0% | Screen headers ("What word did you come across?") |
| `titleMedium` (H3) | 18 px | Medium (w500) | -1.0% | Section headers, card titles |
| `bodyLarge` | 16 px | Regular (w400) | 0.0% | Socratic chat messages, definition body copy |
| `bodyMedium` | 14 px | Regular (w400) | 0.0% | Phonetic IPA, metadata, secondary notes |
| `labelLarge` | 14 px | Medium (w500) | +0.5% | Button labels, chip filters, status badge text |

---

## 4. UI Components & Molecules

### 4.1 Atoms (Core Controls)
- **Primary Button:** Full-width pill (`borderRadius: 28px`), solid `#6366F1` fill, white label. Touch target $\ge 48\text{ px}$.
- **Secondary Button:** Outlined container with `#1F1F1F` border and `#A1A1AA` label.
- **Floating Action Button (FAB):** Circular `#6366F1` button with white `+` icon for low-friction word capture.
- **Search Bar:** Rounded pill input with prefix search magnifying glass, clear button, and placeholder text.
- **Status Badges:** Compact pills with $12\text{ px}$ text:
  - `Learning`: Cyan outline and dot (`#22D3EE`).
  - `Committed`: Mint/Green outline and dot (`#4EC9B0`).

### 4.2 Molecules (Domain-Specific Widgets)
- **Definition Comparison Card (Cardinal Rule #1):**
  - Side-by-side or stacked dual-card layout:
    - **Official Definition:** Displays authoritative dictionary text with source attribution.
    - **My Definition:** Displays learner's own synthesized definition with origin badge (`user_written` / `user_approved_ai_edit`).
- **Word Card:** Headword in H3, part of speech with phonetic transcription (`verb · /'mɪtɪɡeɪt/`), bookmark icon, and disclosure chevron.
- **Chat Bubbles:**
  - **Assistant Bubble:** Left-aligned, circular gradient **W** avatar, *"AI Assistant"* label, streaming markdown text.
  - **User Bubble:** Right-aligned, `#1E1E2E` surface tint, white text.
- **Progress Ring:** Radial gauge displaying mastery fraction (e.g. `3/5 words learned`).

### 4.3 Navigation Layout
- **Bottom Navigation Bar:** 4 persistent destinations:
  1. `Home` (Search & quick capture prompt)
  2. `Library` (Word collection, filter chips, search)
  3. `Add` (FAB capture trigger)
  4. `Profile` (Settings, retention stats, data export)
