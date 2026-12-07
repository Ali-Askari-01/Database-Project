# OEMS - UI/UX Redesign Plan

## 1. Goal
Make OEMS look and feel like a modern education product: a landing page that explains the system, and redesigned screens with calm, purposeful motion. **No change to business logic, API, database or the exam flow.** Every page keeps its element IDs and behaviour; only presentation changes.

## 2. Research (what education products do well)
| Source | Takeaway we apply |
|---|---|
| [Flipsnack - education website design 2025](https://blog.flipsnack.com/education-website-design-ideas/) | Show what the product offers and the next step up front, without forms |
| [Clear Digital - higher-ed web design trends](https://www.cleardigital.com/insights/higher-education-website-design-trends) | Mobile first (over 60 % of education traffic is mobile); accessibility is part of trust |
| [Coursera - web design trends](https://www.coursera.org/articles/trends-web-design) | Micro-animations and freehand/illustrative accents are current; keep them small |
| [Zoho - landing page trends 2026](https://www.zoho.com/landingpage/landing-page-design-trends.html) | Content-first layout; avoid autoplay video and heavy animation; strong contrast and clean type |
| [Involve.me - landing page trends](https://www.involve.me/blog/landing-page-design-trends-2022) | Minimal, distraction-free layouts; one clear call to action |
| [Lollypop - education app trends 2025](https://lollypop.design/blog/2025/august/top-education-app-design-trends-2025/) | Minimal interfaces, high contrast, adjustable text, no heavy animation |
| [Janison - stress in online exams](https://janison.com/resources/post/minimising-students-stress-during-online-exams-with-intuitive-ux-design) | Exam screens must be simple and low-clutter; reduce cognitive load |
| [UXPin - onboarding microinteractions](https://www.uxpin.com/studio/blog/designing-onboarding-microinteractions-guide/) | Motion gives feedback; always offer reduced motion |
| [eLearning Industry - UX/UI insights](https://elearningindustry.com/kashidas-ux-ui-insights-pitfalls-and-tips-that-actually-work) | UI should fade into the background; content comes first |

**Pinterest:** the board search needs a sign-in, which we did not do on your behalf. If you want Pinterest references, sign in yourself in the browser pane and share the board links; they can be folded into the next iteration.

## 3. Design principles
1. **Calm** - soft neutrals, one accent colour, generous spacing.
2. **Clear next step** - each screen has one primary action.
3. **Motion with meaning** - fade/rise on entry, lift on hover, pulse only for urgent state (timer under one minute). All motion is disabled for `prefers-reduced-motion`.
4. **Accessible** - WCAG AA contrast in light and dark, visible focus, labels on every field, no colour-only signals.
5. **Mobile first** - layouts collapse cleanly at 360 px.

## 4. Visual system
| Token | Value (light) | Notes |
|---|---|---|
| Accent | `#4F46E5` (indigo) with `#3C3489` for text on light | refreshes the old accent, still on brand |
| Accent 2 | `#0F9D83` (teal) | success and progress |
| Surface | `#FFFFFF` on `#F6F7FB` | softer than the old beige |
| Radius | 16 px cards, 10 px controls | |
| Shadow | soft, two layers | |
| Type | Inter (system fallback), 16 px body, 1.6 line height | larger body text helps exam readers |
| Motion | 180-320 ms, `cubic-bezier(.2,.7,.2,1)` | |

## 5. Scope and phases
| Phase | Deliverable | Risk to core |
|---|---|---|
| 1 | Design tokens and shared components in `theme.css` (buttons, cards, badges, tabs, forms, toasts, skeletons) with animations | none (CSS only) |
| 2 | **Landing page** at `/` (hero, how it works, roles, features, CTA, footer) | low: login moves to `signin.html`; all links updated |
| 3 | Sign-in page restyled (split layout, illustration panel) | none |
| 4 | Student, exam-taking and result pages: progress bar, question transitions, answer-saved pulse | low: markup additions only |
| 5 | Teacher and admin dashboards: stat cards count up, tables with hover rows, empty states | none |
| 6 | Verification: pytest, DB checks, size check, visual check of each screen in the browser, reduced-motion check | - |

## 6. Animations (all subtle, all optional)
| Where | Effect |
|---|---|
| Page load | content rises 8 px and fades in (320 ms) |
| Cards, nav links, buttons | 2 px lift and shadow on hover |
| Stat numbers | count up once on first paint |
| Progress bars | width transition |
| Answer chosen | brief scale pulse and "Saved" check |
| Toasts | slide in from right |
| Exam timer under 1 minute | gentle pulse (already present, now softened) |

## 7. Acceptance criteria
- Landing page loads at `/`, all calls to action reach sign-in and the register tab.
- Every existing feature works: sign-in, register, exam start/answer/submit, result review, teacher question bank and exam editor, admin tabs, leaderboard.
- `prefers-reduced-motion: reduce` removes movement.
- No file over 300 lines (`tools/check_size.ps1`); API tests still pass.

## 8. Status (executed)
| Phase | Result |
|---|---|
| 1 Tokens and components | done: `frontend/css/design.css` layered over `theme.css` (no selector removed) |
| 2 Landing page | done: `frontend/index.html` with `frontend/css/landing.css`; "Sign in" and "Create account" buttons go to `signin.html` |
| 3 Sign-in page | done: moved to `frontend/signin.html`; the `?register=1` link opens the registration tab |
| 4 Student and exam screens | done: exam progress bar, answer-selected animation, responsive top bar |
| 5 Teacher and admin screens | done through the shared tokens (cards, buttons, tables, toasts, modals) |
| 6 Verification | pytest 19/19, size check passes, no console errors on the pages checked |

Also fixed in this round: the exam editor checked marks against the saved total. Saving or publishing now saves the schedule first, so a changed total of 5 is accepted with 5 marks.

Pinterest: its board search needs a sign-in, which was not done. The research used public education-design sources listed in section 2.

Browsers may keep an old copy of CSS/JS; use a hard refresh (Ctrl+F5) after this change.
