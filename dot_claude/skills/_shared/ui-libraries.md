# UI libraries — what to reach for

Section 2 of `ui-quality.md` comes first: use what the project already has. This file applies
when the project lacks the piece, for a new project, or when the `ui-designer` agent proposes a
component. Read `package.json` first. When the project uses a competitor of a pick below, keep
it. Do not change a dependency that the user did not ask to change.

The picks follow Emil Kowalski's curated list (`pick-ui-library` in
https://github.com/emilkowalski/skills). Recommend one library per need, not a menu.

## 1. Product picks

| Need | Library | Notes |
| --- | --- | --- |
| Component set on top of primitives | [shadcn/ui](https://ui.shadcn.com) | Copies the code into the repo. Built on Radix or Base UI. |
| Accessible primitives: dialog, popover, menu, select | [Base UI](https://base-ui.com) or [Radix](https://www.radix-ui.com) | Keep the one the project has. Base UI for a new project. |
| Toasts | [Sonner](https://sonner.emilkowal.ski) | Never a hand-built toast or a modal used as a toast. |
| Drawers and bottom sheets | [Base UI Drawer](https://base-ui.com/react/components/drawer), or [Vaul](https://vaul.emilkowal.ski) where it is installed | The mobile pattern for actions and filters at 390 px. |
| Command menu (⌘K) | [cmdk](https://cmdk.paco.me) | For apps with many actions or records to jump to. |
| Changing numbers: counters, prices, totals | [NumberFlow](https://number-flow.barvian.me) | The count-up of section 8 of `ui-quality.md`. |
| Code verification input (OTP) | [input-otp](https://input-otp.rodz.dev) | |
| Animation: springs, layout, enter and exit | [motion](https://motion.dev) | A hover or a fade needs only a CSS transition. |
| Charts | [recharts](https://recharts.org) | |
| Drag and drop | [dnd kit](https://dndkit.com) | |
| Long lists and large tables | [Virtuoso](https://virtuoso.dev) | Before pagination workarounds. |
| Conditional and variant classes | [clsx](https://github.com/lukeed/clsx), [cva](https://cva.style) | cva when a component has real variants. |
| Theme switch without a flash | [next-themes](https://github.com/pacocoursey/next-themes) | Next.js projects. |

Mismatches to catch in a design or a review:

- A hand-built toast, or a dialog with manual focus code. Use the picks above.
- A number that jumps when it changes. Use NumberFlow, or `font-variant-numeric: tabular-nums`.
- A list of 1,000 rows or more rendered at once. Use Virtuoso.
- A class string with nested conditions. Use clsx or cva.

## 2. Showcase collections — for the signature moment only

These collections hold animated, high-effect components. Use them for references and for the
one signature moment of a screen (section 8 of `ui-quality.md`): a hero, an empty state, a
completion effect. Do not build the navigation, the forms or the tables of an app from them.
Copy the code into the project and adapt it to the project's tokens.

| Collection | What it holds |
| --- | --- |
| [Magic UI](https://magicui.design) | Animated components for landing pages, on React, Tailwind and motion. |
| [Aceternity UI](https://ui.aceternity.com) | Effect-heavy components: backgrounds, cards, text effects. |
| [21st.dev](https://21st.dev) | A community registry of shadcn/ui components. Installs through the shadcn CLI. Has MCP setup for coding agents. |
| [Beautiful UI](https://beautifului.dev) | Copy-paste primitives for agent interfaces: streaming text, approval cards, tool chips, diff tables, task rows. |

## 3. Details that make a screen feel finished

- `font-variant-numeric: tabular-nums` on numbers that change or sit in columns.
- Tighter tracking on large headings, such as `-0.02em`.
- Body text at about `max-width: 65ch`.
- `transform: scale(0.97)` on `:active` for a button.
- Dropdowns and popovers open with `ease-out` in under 300 ms, never `ease-in`.
- `transform-origin` at the trigger for a popover. A modal stays centered.
- An absolute date after a week, not "340 days ago".
- Plurals through `Intl.PluralRules`, never "1 members".
- A semi-transparent shadow often looks better than a solid border.
