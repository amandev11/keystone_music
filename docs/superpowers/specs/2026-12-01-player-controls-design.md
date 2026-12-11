# Player controls design

## Approved follow-up (2026-12-02)
Slow drags must track across the mini-player fade and settle on release or cancellation. Preserve taps and flings. The Glass Listen Now header follows cover colours without reducing readability and falls back to the theme surface without art.

Big vinyl gets independent 60%–160% size, X/Y offsets and a right-side flip including the arm but not reflecting cover text. Vinyl keeps its existing range and gains Original, Wood, Acrylic, Album cover, Tinted glass, Clear glass and None bases. Show only the active style’s controls and preserve both sets across restarts. Extend Appearance instead of adding a separate editor. These requirements supersede the shared size range below.

## Approved scope
Show the size slider for both Vinyl and Big vinyl, hidden for other players. Add Background choices Cover colours and Black for every player. Make all existing player choices available with Custom UI style. Persist preferences across restarts.

## Approach
Extend existing Appearance controls and SharedPreferences. Reuse vinylSize and its 0.8–1.15 range; 1.0 preserves current size. Add one shared background preference defaulting to cover colours. Black disables background particles; cover colours uses artwork-derived colours, including for Retro CD instead of fixed teal.

Custom already shares the global player selector. Verify all choices there instead of duplicating controls.

Alternatives: separate per-player size preferences or a duplicate Custom selector add unnecessary state. No new dependencies or state-management layer.

## Constraints
Preserve unrelated layouts, settings and comments. No commits or pushes requested. Verify persistence, slider visibility, resizing, Custom selection and backgrounds with tests and analysis. Report visual checks or tooling that cannot run.
