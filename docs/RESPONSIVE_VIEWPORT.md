# Responsive gameplay viewport

The web game expands the actual logical viewport on landscape displays. The camera aim and reticle, centered HUD overlays, and open reader panels use viewport geometry instead of hard-coded screen coordinates. Normal browser fullscreen is supplied by the browser; the game does not add a separate launcher.

The native regression in `tests/test_responsive_viewport.gd` checks camera/ray alignment and reader/HUD positions across multiple widths, and verifies that resizing preserves the same Settings reader, focus, scroll state and save bytes at enlarged text size. Gameplay uses standard browser-local saves. Landscape viewing is recommended for small screens.
