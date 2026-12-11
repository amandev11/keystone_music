/// Build variant: 'full' (default) or 'lite' (older, slower devices). Set with
/// `--dart-define=BUILD_VARIANT=lite`; the lite builds turn the costly effects off.
const String buildVariant = String.fromEnvironment(
  'BUILD_VARIANT',
  defaultValue: 'full',
);

/// Whether this is the lite build: no live blur, shaders, particles or visualizer, and calmer animation.
const bool isLiteBuild = buildVariant == 'lite';
