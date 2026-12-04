/**
 * Color tokens — light and dark bindings.
 *
 * Sources:
 *   - Light values: current `createBaseColors(AppTheme.Light)` +
 *     `createSemanticColors(_, false)` output from `src/utils/theme.ts`,
 *     preserved verbatim (no visual regression).
 *   - Dark values: extracted from canonical Figma `RZxDJea4t6jnBZrV4YBacF`,
 *     dark band `3011:*`. Where the canonical dark binding disagreed with
 *     the current dark Theme value at a key with visible consumers, the
 *     current dark value wins to avoid visual regression; the disagreement
 *     is tracked as a designer follow-up.
 *
 * `withOpacity` calls are deferred to a util (not inlined as literals) so
 * the output is byte-identical to today's runtime computation — this is
 * what guarantees no visual regression for the surfaceContainer* + border
 * + placeholder etc keys that currently derive via opacity math.
 *
 * NOTE on imports: this module imports from `../../utils/colorUtils` only,
 * which is a pure utility (no React, no Paper, no MobX). The purity
 * constraint for this module forbids React/Paper/MobX imports only.
 */
import {withOpacity, stateLayerOpacity} from '../../utils/colorUtils';

import {TokenColors} from './types';

// Light base colors (verbatim from src/utils/theme.ts:111-147).
const LIGHT_PRIMARY = '#5A3426'; // WindowMoew chocolate (tabby outline)
const LIGHT_SECONDARY = '#C46A1F'; // ginger stripe
const LIGHT_TERTIARY = '#E8836F'; // blush cheeks / ear pink
const LIGHT_ERROR = '#D9472B';
const LIGHT_BACKGROUND = '#FFF8EE'; // cream fur
const LIGHT_ON_BACKGROUND = '#2E1C15';
const LIGHT_SURFACE = '#FDF3E4';
const LIGHT_ON_SURFACE = '#4A2E24';
const LIGHT_INVERSE_ON_SURFACE = '#FFF8EE';

export const lightColors: TokenColors = {
  // MD3 base palette (light)
  primary: LIGHT_PRIMARY,
  onPrimary: '#FFF8EE',
  primaryContainer: '#F6E3CC',
  onPrimaryContainer: '#3D2219',
  secondary: LIGHT_SECONDARY,
  onSecondary: '#FFFFFF',
  secondaryContainer: '#FBE5BC',
  onSecondaryContainer: '#5A3426',
  tertiary: LIGHT_TERTIARY,
  onTertiary: '#FFFFFF',
  tertiaryContainer: '#FCE4DE',
  onTertiaryContainer: '#5A2A20',
  error: LIGHT_ERROR,
  onError: '#FFFFFF',
  errorContainer: '#E6ACA9',
  onErrorContainer: '#330B09',
  background: LIGHT_BACKGROUND,
  onBackground: LIGHT_ON_BACKGROUND,
  surface: LIGHT_SURFACE,
  onSurface: LIGHT_ON_SURFACE,
  surfaceVariant: '#F1E2CE',
  onSurfaceVariant: '#7A5C4C',
  outline: withOpacity(LIGHT_PRIMARY, 0.05),
  outlineVariant: '#C9AE97',
  mutedLight: '#EFE3D3',
  // Figma `Color/Secondary/Default` — the secondary surface used by
  // small DS buttons (back chevron, audio glyph) over the muted canvas.
  secondaryDefault: '#F6ECDF',
  // MD3 extras
  surfaceDisabled: withOpacity(LIGHT_PRIMARY, 0.12),
  onSurfaceDisabled: withOpacity('#4A2E24', 0.38),
  inverseSurface: '#8A6E5E',
  inverseOnSurface: LIGHT_INVERSE_ON_SURFACE,
  inversePrimary: '#F6E3CC',
  inverseSecondary: '#F2B97C',
  shadow: '#000000',
  scrim: 'rgba(0, 0, 0, 0.25)',
  backdrop: 'rgba(74, 46, 36, 0.6)',

  // Semantic surface variants (light derives via primary-tint math)
  surfaceContainerHighest: withOpacity(LIGHT_PRIMARY, 0.05),
  surfaceContainerHigh: withOpacity(LIGHT_PRIMARY, 0.03),
  surfaceContainer: withOpacity(LIGHT_PRIMARY, 0.02),
  surfaceContainerLow: withOpacity(LIGHT_PRIMARY, 0.01),
  surfaceContainerLowest: LIGHT_SURFACE,
  surfaceDim: withOpacity(LIGHT_PRIMARY, 0.06),
  surfaceBright: LIGHT_SURFACE,

  // Text
  text: LIGHT_ON_BACKGROUND,
  textSecondary: withOpacity(LIGHT_ON_SURFACE, 0.5),
  inverseText: LIGHT_INVERSE_ON_SURFACE,
  inverseTextSecondary: withOpacity(LIGHT_INVERSE_ON_SURFACE, 0.5),

  // Border / placeholder
  border: withOpacity(LIGHT_ON_SURFACE, 0.05),
  placeholder: withOpacity(LIGHT_ON_SURFACE, 0.3),

  // Interactive state opacities
  stateLayerOpacity: 0.12,
  hoverStateOpacity: stateLayerOpacity.hover,
  pressedStateOpacity: stateLayerOpacity.pressed,
  draggedStateOpacity: stateLayerOpacity.dragged,
  focusStateOpacity: stateLayerOpacity.focus,

  // Menu
  menuBackground: LIGHT_SURFACE,
  menuBackgroundDimmed: withOpacity(LIGHT_SURFACE, 0.9),
  menuBackgroundActive: withOpacity(LIGHT_PRIMARY, 0.08),
  menuSeparator: withOpacity(LIGHT_PRIMARY, 0.5),
  menuGroupSeparator: withOpacity('#000000', 0.08),
  menuText: LIGHT_ON_SURFACE,
  menuDangerText: LIGHT_ERROR,

  // Messages
  authorBubbleBackground: '#F6E7D3',
  receivedMessageDocumentIcon: LIGHT_PRIMARY,
  sentMessageDocumentIcon: LIGHT_ON_SURFACE,
  userAvatarImageBackground: 'transparent',
  userAvatarNameColors: [
    LIGHT_PRIMARY,
    LIGHT_SECONDARY,
    LIGHT_TERTIARY,
    LIGHT_ERROR,
  ],
  searchBarBackground: 'rgba(90, 52, 38, 0.08)',

  // Thinking bubble
  thinkingBubbleBackground: '#FDF1E3',
  thinkingBubbleText: '#8A4B16',
  thinkingBubbleBorder: 'rgba(196, 106, 31, 0.4)',
  thinkingBubbleShadow: '#C46A1F',
  thinkingBubbleChevronBackground: 'rgba(196, 106, 31, 0.1)',
  thinkingBubbleChevronBorder: 'rgba(196, 106, 31, 0.2)',

  // Status bar
  bgStatusActive: '#22c55e',
  bgStatusIdle: '#DCCBB8',

  // Buttons
  btnPrimaryBg: '#FDF1E3',
  btnPrimaryBorder: '#F2C99A',
  btnPrimaryText: '#A8571A',
  btnReadyBg: '#ecfdf5',
  btnReadyBorder: '#bbf7d0',
  btnReadyText: '#047857',
  btnDownloadBg: '#ecfdf5',
  btnDownloadBorder: '#bbf7d0',
  btnDownloadText: '#047857',

  // Icons
  iconModelTypeText: '#C46A1F',
  iconModelTypeVision: '#9810fa',
  iconModelTypeAudio: '#f97316',

  // Accent — peach pill background (canonical Figma `Color/Accent/Peach`).
  accent: {
    peach: '#FCE7CF',
    // Progress-bar fill (canonical Figma `Color/Green/Strong`).
    greenStrong: '#7c8e8a',
  },
};

// Dark base values from canonical Figma. Where the canonical dark binding
// differs visibly from the current dark Theme value, the current value
// wins to avoid visual regression (tracked as a designer follow-up).
const DARK_PRIMARY = '#F5D9B0'; // cream fur, night mode
const DARK_SECONDARY = '#F2A54A'; // ginger
const DARK_TERTIARY = '#F2A090'; // blush
const DARK_ERROR = '#FF653F';
const DARK_BACKGROUND = '#17100C';
const DARK_ON_BACKGROUND = '#FFF5E8';
const DARK_SURFACE = '#20160F';
const DARK_ON_SURFACE = '#EEDDCB';
const DARK_INVERSE_ON_SURFACE = '#3D2219';

export const darkColors: TokenColors = {
  // MD3 base palette (dark) — verbatim from canonical Figma
  primary: DARK_PRIMARY,
  onPrimary: '#3D2219',
  primaryContainer: '#6B4434',
  onPrimaryContainer: '#F6E3CC',
  secondary: DARK_SECONDARY,
  onSecondary: '#3D2008',
  secondaryContainer: '#4A3328',
  onSecondaryContainer: '#F6E3CC',
  tertiary: DARK_TERTIARY,
  onTertiary: '#4C1A10',
  tertiaryContainer: '#6B2E22',
  onTertiaryContainer: '#FCE4DE',
  error: DARK_ERROR,
  onError: '#4C100D',
  errorContainer: '#661511',
  onErrorContainer: '#E6ACA9',
  background: DARK_BACKGROUND,
  onBackground: DARK_ON_BACKGROUND,
  surface: DARK_SURFACE,
  onSurface: DARK_ON_SURFACE,
  surfaceVariant: '#5C4A3F',
  onSurfaceVariant: '#E6D4C2',
  outline: '#4A3A30',
  outlineVariant: '#a1a1a1',
  mutedLight: '#3A2D25',
  // Figma `Color/Secondary/Default` — dark binding from canonical file.
  secondaryDefault: '#2E231C',
  // MD3 extras
  surfaceDisabled: withOpacity(DARK_PRIMARY, 0.12),
  onSurfaceDisabled: withOpacity('#e5e5e6', 0.38),
  inverseSurface: '#EEDDCB',
  inverseOnSurface: DARK_INVERSE_ON_SURFACE,
  inversePrimary: '#6B4434',
  inverseSecondary: LIGHT_SECONDARY, // md3BaseColors.secondary used in current code
  shadow: '#ffffff',
  scrim: 'rgba(0, 0, 0, 0.25)',
  backdrop: 'rgba(40, 28, 22, 0.8)',

  // Semantic surface variants (dark derives via surface-tint math)
  // Explicit binding pending in a later design-system phase.
  surfaceContainerHighest: withOpacity(DARK_SURFACE, 0.22),
  surfaceContainerHigh: withOpacity(DARK_SURFACE, 0.16),
  surfaceContainer: withOpacity(DARK_SURFACE, 0.12),
  surfaceContainerLow: withOpacity(DARK_SURFACE, 0.08),
  surfaceContainerLowest: withOpacity(DARK_SURFACE, 0.04),
  surfaceDim: withOpacity(DARK_SURFACE, 0.06),
  surfaceBright: withOpacity(DARK_SURFACE, 0.24),

  // Text
  text: DARK_ON_BACKGROUND,
  textSecondary: withOpacity(DARK_ON_SURFACE, 0.5),
  inverseText: DARK_INVERSE_ON_SURFACE,
  inverseTextSecondary: withOpacity(DARK_INVERSE_ON_SURFACE, 0.5),

  // Border / placeholder
  border: withOpacity(DARK_ON_SURFACE, 0.05),
  placeholder: withOpacity(DARK_ON_SURFACE, 0.3),

  // Interactive state opacities
  stateLayerOpacity: 0.12,
  hoverStateOpacity: stateLayerOpacity.hover,
  pressedStateOpacity: stateLayerOpacity.pressed,
  draggedStateOpacity: stateLayerOpacity.dragged,
  focusStateOpacity: stateLayerOpacity.focus,

  // Menu
  menuBackground: '#2C2019',
  menuBackgroundDimmed: withOpacity(DARK_SURFACE, 0.9),
  menuBackgroundActive: withOpacity(DARK_PRIMARY, 0.08),
  menuSeparator: withOpacity(DARK_PRIMARY, 0.5),
  menuGroupSeparator: withOpacity('#FFFFFF', 0.08),
  menuText: DARK_ON_SURFACE,
  menuDangerText: DARK_ERROR,

  // Messages
  authorBubbleBackground: '#2A1E17',
  receivedMessageDocumentIcon: DARK_PRIMARY,
  sentMessageDocumentIcon: DARK_ON_SURFACE,
  userAvatarImageBackground: 'transparent',
  userAvatarNameColors: [
    DARK_PRIMARY,
    DARK_SECONDARY,
    DARK_TERTIARY,
    DARK_ERROR,
  ],
  searchBarBackground: 'rgba(44, 32, 25, 0.92)',

  // Thinking bubble
  thinkingBubbleBackground: '#2E1F12',
  thinkingBubbleText: '#F2B97C',
  thinkingBubbleBorder: 'rgba(242, 165, 74, 0.5)',
  thinkingBubbleShadow: '#F2A54A',
  thinkingBubbleChevronBackground: 'rgba(242, 165, 74, 0.15)',
  thinkingBubbleChevronBorder: 'rgba(242, 165, 74, 0.3)',

  // Status bar
  bgStatusActive: '#22c55e',
  bgStatusIdle: '#5C4A3F',

  // Buttons
  btnPrimaryBg: '#2A1A0E',
  btnPrimaryBorder: '#4A2F17',
  btnPrimaryText: '#F5C489',
  btnReadyBg: '#052e16',
  btnReadyBorder: '#166534',
  btnReadyText: '#6ee7b7',
  btnDownloadBg: '#0a1f17',
  btnDownloadBorder: '#143d2d',
  btnDownloadText: '#34d399',

  // Icons
  iconModelTypeText: '#F5C489',
  iconModelTypeVision: '#c4b5fd',
  iconModelTypeAudio: '#fdba74',

  // Accent — peach pill background (dark binding from canonical Figma).
  accent: {
    peach: '#7A4A1F',
    // Progress-bar fill — dark binding mirrors the light token (same hue).
    greenStrong: '#7c8e8a',
  },
};
