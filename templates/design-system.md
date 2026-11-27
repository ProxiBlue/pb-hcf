# Design system: <project>

<!--
Copy to <project>/.claude/design-system.md (fleet design-system playbook, step 4).
Every UI change reads this file first (fleet rule rules/reference/design-system.md).
The pb-hcf agents post-plan-design-system and post-implementation-design-review and
scripts/design-token-check.sh read the bold labels below, so keep each label as written
and keep one value list per line, comma-separated.
-->

- **Status**: draft | approved <YYYY-MM-DD> by <owner> | waived (<reason>, <YYYY-MM-DD>, <owner>)
- **Design System artifact**: <https://claude.ai/... link to the "Design System" artifact>
- **Tokens**: `<path to the tokens file>` (for example `static/css/tokens.css`, or a Hyvä theme's `web/tailwind/tailwind.config.js`)
- **Token-check exempt**: `<glob>`, `<glob>` (vendor, generated and legacy files still to migrate; keep this short)
- **Fonts**: <family> (<role>), <family> (<role>), loaded from <path or provider>
- **Components**: <name> (`<file or selector>`), <name> (`<file or selector>`)
- **Key pages**: `/`, `/<path>`, `/<path>` (the pages a visual review screenshots)
- **Local URL**: https://<project>.ddev.site
- **Screenshot sizes**: 1440x900 desktop, 390x844 phone

## Rules for this project

- Use only the tokens and components above. A new colour, font, size, spacing, radius, shadow or component goes into the design system first (artifact and tokens file), with the owner's OK.
- <project-specific do and don't, for example "price pills use --pill-* tokens only", "no gradients">

## Changes

- <YYYY-MM-DD>: <what changed in the design system and who approved it>
