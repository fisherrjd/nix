---
name: code-review
description: Fresh-context code and security review checklist. Use before finalizing changes, reviewing a PR/diff, or auditing auth, config, and Nix modules.
---

# code-review: fresh-context verification

Review the actual diff, touched files, and test output — not assumptions from memory.

## Checklist

1. **Correctness & Edge Cases**
   - Trace inputs, empty/nil states, error paths, and boundary conditions.
   - Check for duplicated logic, dead code, or unintended side effects on existing callers.
2. **Auth, Secrets & Trust Boundaries**
   - Verify auth checks cover every route/method (including `OPTIONS`, `PUT`, `PATCH`, `DELETE`).
   - Confirm no secrets, tokens, or `.age` keys leak into public repos, logs, or work (`gjallar`) configs.
   - Check constant-time comparisons, input size limits, and path/header validation where applicable.
3. **Nix & Config Hygiene** (when reviewing `.nix` files)
   - Confirm formatting (`nixpkgs-fmt --check .`) and lint (`statix check .`) pass.
   - Check `gjallar` (`work`) vs `personal` segregation if touching `home.nix` or `ai.nix`.
   - Ensure public flake inputs do not reference private GitHub repos.
4. **Verification**
   - Confirm relevant tests, builds, or `nix eval` checks were actually run *after* the final edit.

## Output Format

Report findings as crisp bullets grouped by severity:
- **Blocking:** bugs, security gaps, broken builds/tests (with exact `file:line`)
- **Non-blocking:** cleanup, minor edge cases, follow-ups
- **Verified:** exact commands run and observed results
