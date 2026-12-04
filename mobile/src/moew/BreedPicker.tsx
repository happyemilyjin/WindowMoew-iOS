import React from 'react';
import {StyleSheet, TouchableOpacity, View} from 'react-native';
import {Text} from 'react-native-paper';
import {useTheme} from '../hooks/useTheme';
import {CAT_SKINS, type CatSkin} from './catSwitch';

// Coat colours for the little swatch on each chip (see MOEW_BREEDS in look.js).
const SWATCH: Record<CatSkin, string[]> = {
  black: ['#141414'],
  white: ['#ffffff'],
  calico: ['#ffffff', '#e3892f', '#2e2622'],
  ragdoll: ['#faf4ea', '#7a5a46'],
  shorthair: ['#b9bfc6', '#1f2226'],
  exotic: ['#f3cd94', '#b5622a'],
  tonkinese: ['#c6a17d', '#4e3627'],
  rex: ['#cbc1c9', '#6a5d6e'],
  siamese: ['#f6ecd9', '#3a2a21'],
  abyssinian: ['#d68f52', '#5a2c12'],
};

/** A row of cat chips; picking one makes the cats fight and the new one wins. */
export function BreedPicker({
  value,
  names,
  disabled,
  onChange,
}: {
  value: CatSkin;
  names: Record<CatSkin, string>;
  disabled?: boolean;
  onChange: (skin: CatSkin) => void;
}) {
  const c = useTheme().colors;
  return (
    // Wraps onto rows so every cat is in view; a sideways scroll hid most of them.
    <View accessibilityRole="radiogroup" style={styles.row}>
      {CAT_SKINS.map(skin => {
        const on = skin === value;
        return (
          <TouchableOpacity
            key={skin}
            accessibilityRole="radio"
            accessibilityState={{selected: on, disabled}}
            disabled={disabled}
            onPress={() => onChange(skin)}
            style={[
              styles.chip,
              {
                borderColor: on ? c.primary : c.surfaceVariant,
                backgroundColor: on ? c.secondaryContainer : c.surface,
              },
              disabled && !on && styles.dim,
            ]}>
            <View style={[styles.swatch, {borderColor: c.outlineVariant}]}>
              {SWATCH[skin].map((color, i) => (
                <View key={i} style={[styles.band, {backgroundColor: color}]} />
              ))}
            </View>
            <Text
              variant="labelMedium"
              style={{color: on ? c.primary : c.onSurfaceVariant}}>
              {names[skin]}
            </Text>
          </TouchableOpacity>
        );
      })}
    </View>
  );
}

const styles = StyleSheet.create({
  row: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    justifyContent: 'center',
    gap: 6,
    paddingVertical: 2,
  },
  chip: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingLeft: 6,
    paddingRight: 11,
    paddingVertical: 6,
    borderRadius: 20,
    borderWidth: 1.5,
  },
  swatch: {
    width: 18,
    height: 18,
    borderRadius: 9,
    borderWidth: 1,
    overflow: 'hidden',
    flexDirection: 'row',
  },
  band: {flex: 1},
  dim: {opacity: 0.5},
});
