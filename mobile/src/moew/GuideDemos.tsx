import React, {useEffect, useRef, useState} from 'react';
import {
  AccessibilityInfo,
  Animated,
  Easing,
  StyleSheet,
  View,
} from 'react-native';
import {Text} from 'react-native-paper';
import {useTheme} from '../hooks/useTheme';

// Small looping demos shown inside the Moew guide steps.

/** Types `text` into a little pill, one key at a time, then starts over. */
export function TypeDemo({
  text,
  onKey,
}: {
  text: string;
  onKey?: (key: string) => void;
}) {
  const c = useTheme().colors;
  const [shown, setShown] = useState('');
  const caret = useRef(new Animated.Value(1)).current;
  const keyRef = useRef(onKey);
  keyRef.current = onKey;
  useEffect(() => {
    const chars = Array.from(text);
    let i = 0;
    let timer: ReturnType<typeof setTimeout>;
    const tick = () => {
      if (i < chars.length) {
        const ch = chars[i++];
        setShown(chars.slice(0, i).join(''));
        keyRef.current?.(ch);
        timer = setTimeout(tick, 150 + Math.random() * 90);
      } else {
        timer = setTimeout(() => {
          i = 0;
          setShown('');
          timer = setTimeout(tick, 500);
        }, 1400);
      }
    };
    timer = setTimeout(tick, 500);
    const blink = Animated.loop(
      Animated.sequence([
        Animated.timing(caret, {
          toValue: 0,
          duration: 380,
          useNativeDriver: true,
        }),
        Animated.timing(caret, {
          toValue: 1,
          duration: 380,
          useNativeDriver: true,
        }),
      ]),
    );
    blink.start();
    return () => {
      clearTimeout(timer);
      blink.stop();
    };
  }, [text, caret]);
  return (
    <View
      accessible
      accessibilityLabel={text}
      style={[
        styles.pill,
        {borderColor: c.secondary, backgroundColor: c.surface},
      ]}>
      <Text style={[styles.pillText, {color: c.onSurface}]}>{shown}</Text>
      <Animated.View
        style={[styles.caret, {backgroundColor: c.secondary, opacity: caret}]}
      />
    </View>
  );
}

/** A tiny reply bubble that cycles through Moew's moods. */
export function MoodDemo({faces}: {faces: {face: string; label: string}[]}) {
  const c = useTheme().colors;
  const [i, setI] = useState(0);
  const fade = useRef(new Animated.Value(1)).current;
  useEffect(() => {
    const timer = setInterval(() => {
      Animated.timing(fade, {
        toValue: 0,
        duration: 160,
        useNativeDriver: true,
      }).start(() => {
        setI(n => (n + 1) % faces.length);
        Animated.timing(fade, {
          toValue: 1,
          duration: 220,
          useNativeDriver: true,
        }).start();
      });
    }, 1300);
    return () => clearInterval(timer);
  }, [faces.length, fade]);
  const f = faces[i] ?? faces[0];
  return (
    <View
      style={[
        styles.bubble,
        {borderColor: c.secondary, backgroundColor: c.surface},
      ]}>
      <Animated.View style={[styles.moodInner, {opacity: fade}]}>
        <Text variant="titleMedium" style={{color: c.secondary}}>
          {f.face}
        </Text>
        <Text variant="bodySmall" style={{color: c.onSurfaceVariant}}>
          {f.label}
        </Text>
      </Animated.View>
    </View>
  );
}

/** Settings path as chips; a paw hops along them one by one. */
export function PathDemo({crumbs}: {crumbs: string[]}) {
  const c = useTheme().colors;
  const [at, setAt] = useState(0);
  const pop = useRef(new Animated.Value(1)).current;
  useEffect(() => {
    let reduce = false;
    AccessibilityInfo.isReduceMotionEnabled()
      .then(on => {
        reduce = on;
      })
      .catch(() => {});
    const timer = setInterval(() => {
      setAt(n => (n + 1) % (crumbs.length + 2));
      if (!reduce) {
        pop.setValue(0.85);
        Animated.spring(pop, {
          toValue: 1,
          friction: 4,
          tension: 180,
          useNativeDriver: true,
        }).start();
      }
    }, 700);
    return () => clearInterval(timer);
  }, [crumbs.length, pop]);
  return (
    <View style={styles.path} accessible accessibilityLabel={crumbs.join(', ')}>
      {crumbs.map((crumb, n) => {
        const on = n === Math.min(at, crumbs.length - 1);
        const done = n < at;
        return (
          <Animated.View
            key={n}
            style={[
              styles.chip,
              {
                borderColor: on || done ? c.secondary : c.surfaceVariant,
                backgroundColor: on ? c.secondaryContainer : c.surface,
                transform: [{scale: on ? pop : 1}],
              },
            ]}>
            <Text
              variant="labelMedium"
              style={{color: on ? c.primary : c.onSurfaceVariant}}>
              {on ? 'ฅ ' : ''}
              {crumb}
            </Text>
          </Animated.View>
        );
      })}
    </View>
  );
}

/** Step dots; the current one stretches out. */
export function StepDots({count, at}: {count: number; at: number}) {
  const c = useTheme().colors;
  const widths = useRef(
    Array.from(
      {length: count},
      (_, n) => new Animated.Value(n === at ? 18 : 7),
    ),
  ).current;
  useEffect(() => {
    Animated.parallel(
      widths.map((w, n) =>
        Animated.timing(w, {
          toValue: n === at ? 18 : 7,
          duration: 220,
          easing: Easing.out(Easing.cubic),
          useNativeDriver: false,
        }),
      ),
    ).start();
  }, [at, widths]);
  return (
    <View style={styles.dots}>
      {widths.map((w, n) => (
        <Animated.View
          key={n}
          style={[
            styles.dot,
            {
              width: w,
              backgroundColor: n <= at ? c.secondary : c.surfaceVariant,
            },
          ]}
        />
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  pill: {
    alignSelf: 'center',
    flexDirection: 'row',
    alignItems: 'center',
    minWidth: 160,
    paddingHorizontal: 16,
    paddingVertical: 10,
    borderRadius: 18,
    borderWidth: 1.5,
  },
  pillText: {fontSize: 17},
  caret: {width: 2, height: 20, marginLeft: 2, borderRadius: 1},
  bubble: {
    alignSelf: 'center',
    minWidth: 180,
    alignItems: 'center',
    paddingHorizontal: 16,
    paddingVertical: 10,
    borderRadius: 18,
    borderWidth: 1.5,
  },
  moodInner: {alignItems: 'center'},
  path: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 6,
    justifyContent: 'center',
  },
  chip: {
    paddingHorizontal: 10,
    paddingVertical: 6,
    borderRadius: 14,
    borderWidth: 1.5,
  },
  dots: {flexDirection: 'row', gap: 5, alignItems: 'center'},
  dot: {height: 7, borderRadius: 4},
});
