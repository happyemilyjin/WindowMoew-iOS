import React, {useEffect, useRef, useState} from 'react';
import {
  AccessibilityInfo,
  Animated,
  AppState,
  Keyboard,
  NativeEventEmitter,
  NativeModules,
  Platform,
  ScrollView,
  StyleSheet,
  View,
} from 'react-native';
import {
  Button,
  Icon,
  SegmentedButtons,
  Text,
  TextInput,
} from 'react-native-paper';
import {WebView} from 'react-native-webview';
import AsyncStorage from '@react-native-async-storage/async-storage';
import {observer} from 'mobx-react';
import {useIsFocused, useNavigation} from '@react-navigation/native';
import type {DrawerNavigationProp} from '@react-navigation/drawer';
import {modelStore, uiStore} from '../store';
import {t} from '../locales';
import {ROUTES} from '../utils/navigationConstants';
import {useTheme} from '../hooks/useTheme';
import {catHtml} from './catHtml';
import {MoewError, Reaction, Mood} from './reaction';
import {askMoew, type MoewBackend} from './brain';
import {
  CAT_SKIN_KEY,
  CatSkin,
  catPlayRequest,
  catSwitchRequest,
  isCatSkin,
} from './catSwitch';
import {BreedPicker} from './BreedPicker';
import {naughtyHtml} from './naughtyHtml';
import Slider from '@react-native-community/slider';
import {MoodDemo, PathDemo, StepDots, TypeDemo} from './GuideDemos';

// The screen is a short guide; the last step is where you talk to Moew.
const STEPS = ['meet', 'look', 'cats', 'brain', 'keyboard', 'home'] as const;
type HomeTab = 'breed' | 'look' | 'brain' | 'test';
type Step = (typeof STEPS)[number];
const GUIDE_DONE_KEY = 'moew.guideDone';

/** "Settings → General → … → Moew. Hold…" → ['Settings', 'General', …, 'Moew']. */
export function settingsPath(steps: string): string[] {
  const parts = steps.split(/\s*[→←]\s*/).map(p => p.trim());
  if (parts.length < 2) {
    return [];
  }
  return [...parts.slice(0, -1), 'Moew'];
}

// How big the cats' heads and eyes are drawn (see look.js). Shared with the keyboard.
const CAT_LOOK_KEY = 'moew.catLook';
const DEFAULT_LOOK = {head: 1.35, eyes: 1.3};
type CatLook = typeof DEFAULT_LOOK;
// Kept in step with CatSprites.loadSharedLook in ios/Shared/MoewView.swift.
const LOOK_RANGE = {head: [1, 2.2], eyes: [0.4, 2.4]} as const;
const clampLook = (look: CatLook): CatLook => ({
  head: Math.min(LOOK_RANGE.head[1], Math.max(LOOK_RANGE.head[0], look.head)),
  eyes: Math.min(LOOK_RANGE.eyes[1], Math.max(LOOK_RANGE.eyes[0], look.eyes)),
});
const shareLook = (skin: CatSkin, look: CatLook) =>
  NativeModules.MoewModelDownload?.setLook?.(skin, look.head, look.eyes);

// Little cat faces for each mood Moew can reply with.
const MOOD_FACE: Record<Mood, string> = {
  calm: '(=^‥^=)',
  curious: '(=ↀωↀ=)?',
  happy: '(=^▽^=)',
  confused: '(=˘ᆺ˘=)?',
  sleepy: '(=ᵕ ﻌ ᵕ=) zZ',
};

// English names of the app languages, for telling the model what to answer in.
const LANGUAGE_NAMES: Record<string, string> = {
  en: 'English',
  be: 'Belarusian',
  de: 'German',
  es: 'Spanish',
  fa: 'Persian',
  fr: 'French',
  he: 'Hebrew',
  id: 'Indonesian',
  ja: 'Japanese',
  ko: 'Korean',
  ms: 'Malay',
  pl: 'Polish',
  pt: 'Portuguese',
  pt_BR: 'Brazilian Portuguese',
  ru: 'Russian',
  uk: 'Ukrainian',
  zh: 'Simplified Chinese',
  zh_Hant: 'Traditional Chinese',
};

/** Whatever PocketPal has loaded: a model on the phone or one on a server. */
function currentBackend(): MoewBackend | null {
  const engine = modelStore.engine;
  if (!engine) {
    return null;
  }
  const remote = modelStore.activeRemoteBinding;
  let name = modelStore.activeModel?.name || remote?.remoteModelId || '';
  if (remote) {
    try {
      name = `${name} · ${new URL(remote.url).host}`;
    } catch {}
  }
  return {kind: remote ? 'remote' : 'local', name, engine};
}

const PawHeading = ({children}: {children: React.ReactNode}) => {
  const theme = useTheme();
  return (
    <View style={styles.pawHeading}>
      <Icon source="paw" size={18} color={theme.colors.secondary} />
      <Text variant="titleMedium" style={{color: theme.colors.primary}}>
        {children}
      </Text>
    </View>
  );
};

// Uses whatever model PocketPal has loaded, on the phone or on a server.
// No keyboard text collection.
export const MoewScreen = observer(() => {
  const navigation =
    useNavigation<DrawerNavigationProp<Record<string, undefined>>>();
  const focused = useIsFocused();
  const theme = useTheme();
  const c = theme.colors;
  const card = {
    backgroundColor: c.surface,
    borderColor: c.surfaceVariant,
  };
  const s = uiStore.l10n.moew;
  const backend = currentBackend();
  const [step, setStep] = useState(0);
  const [tab, setTab] = useState<HomeTab>('breed');
  // The Moew keyboard speaks the same language as the app.
  const language = uiStore.language;
  useEffect(() => {
    NativeModules.MoewModelDownload?.setLanguage?.(language);
  }, [language]);
  const enter = useRef(new Animated.Value(1)).current;
  const slide = useRef(new Animated.Value(0)).current;
  const lookDemo = useRef<ReturnType<typeof setTimeout>[]>([]);
  useEffect(() => {
    AsyncStorage.getItem(GUIDE_DONE_KEY)
      .then(done => {
        if (done === '1') {
          setStep(STEPS.length - 1);
        }
      })
      .catch(() => {});
  }, []);
  // Each step slides in.
  useEffect(() => {
    enter.setValue(0);
    slide.setValue(reduceMotion.current ? 0 : 24);
    Animated.parallel([
      Animated.timing(enter, {
        toValue: 1,
        duration: 260,
        useNativeDriver: true,
      }),
      Animated.spring(slide, {
        toValue: 0,
        friction: 7,
        tension: 90,
        useNativeDriver: true,
      }),
    ]).start();
  }, [step, enter, slide]);
  const web = useRef<WebView>(null);
  const scroll = useRef<ScrollView>(null);
  const inputY = useRef(0);
  const active = useRef<{cancel: () => void} | null>(null);
  const [draft, setDraft] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [reaction, setReaction] = useState<Reaction | null>(null);
  const [cat, setCat] = useState<CatSkin>('black');
  const [switching, setSwitching] = useState(false);
  // Moew walks out of its card and makes mischief over the whole screen.
  const [out, setOut] = useState(false);
  const naughty = useRef<WebView>(null);
  const rootRef = useRef<View>(null);
  const cardRef = useRef<View>(null);
  const outTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const reduceMotion = useRef(false);
  const keyboardUp = useRef(false);
  const catLoaded = useRef(false);
  const [look, setLook] = useState<CatLook>(DEFAULT_LOOK);
  const lookRef = useRef(look);
  lookRef.current = look;
  const applyLook = (next: CatLook) => {
    web.current?.injectJavaScript(
      `window.moewLook && window.moewLook(${next.head}, ${next.eyes}); true;`,
    );
    naughty.current?.injectJavaScript(
      `window.naughtyLook && window.naughtyLook(${next.head}, ${next.eyes}); true;`,
    );
  };
  const changeLook = (part: keyof CatLook, value: number) => {
    const next = {...lookRef.current, [part]: Math.round(value * 100) / 100};
    setLook(next);
    applyLook(next);
  };
  const saveLook = () => {
    AsyncStorage.setItem(CAT_LOOK_KEY, JSON.stringify(lookRef.current)).catch(
      () => {},
    );
    shareLook(cat, lookRef.current);
  };
  const stopLookDemo = () => {
    lookDemo.current.forEach(clearTimeout);
    lookDemo.current = [];
  };
  // On the look step the cat shows off: big head, big eyes, then back.
  useEffect(() => {
    if (STEPS[step] !== 'look' || reduceMotion.current) {
      return;
    }
    const base = lookRef.current;
    const frames: CatLook[] = [
      {head: Math.min(LOOK_RANGE.head[1], base.head + 0.4), eyes: base.eyes},
      {
        head: Math.min(LOOK_RANGE.head[1], base.head + 0.4),
        eyes: Math.min(LOOK_RANGE.eyes[1], base.eyes + 0.6),
      },
      {head: base.head, eyes: Math.max(LOOK_RANGE.eyes[0], base.eyes - 0.4)},
      base,
    ];
    lookDemo.current = frames.map((f, n) =>
      setTimeout(() => applyLook(f), 500 + n * 550),
    );
    return () => {
      const pending = lookDemo.current.length > 0;
      stopLookDemo();
      if (pending) {
        applyLook(lookRef.current);
      }
    };
  }, [step]);
  useEffect(() => {
    Promise.all([
      AsyncStorage.getItem(CAT_SKIN_KEY),
      AsyncStorage.getItem(CAT_LOOK_KEY),
    ])
      .then(([saved, savedLook]) => {
        let skin: CatSkin = 'black';
        if (isCatSkin(saved)) {
          skin = saved;
          setCat(saved);
          web.current?.injectJavaScript(
            `window.moewSkin && window.moewSkin(${JSON.stringify(saved)}); true;`,
          );
        }
        let next = DEFAULT_LOOK;
        try {
          const parsed = savedLook ? JSON.parse(savedLook) : null;
          if (parsed && +parsed.head > 0 && +parsed.eyes > 0) {
            next = clampLook({head: +parsed.head, eyes: +parsed.eyes});
          }
        } catch {}
        setLook(next);
        applyLook(next);
        shareLook(skin, next);
      })
      .catch(() => {})
      .finally(() => {
        catLoaded.current = true;
      });
  }, []);
  // Two cats share the desk. Switching makes them fight; the new cat wins.
  const switchCat = (next: CatSkin) => {
    if (switching) {
      return;
    }
    if (next === cat) {
      return;
    }
    setSwitching(true);
    setReaction(null);
    web.current?.injectJavaScript(
      `window.moewSwitch && window.moewSwitch(${JSON.stringify(next)}); true;`,
    );
    setCat(next);
    AsyncStorage.setItem(CAT_SKIN_KEY, next).catch(() => {});
    shareLook(next, lookRef.current);
    setTimeout(() => setSwitching(false), 1800);
  };
  const [keyboardModels, setKeyboardModels] = useState<
    Record<
      string,
      {
        state: 'idle' | 'downloading' | 'ready' | 'failed';
        progress: number;
        error: string;
      }
    >
  >({});
  const comeHome = () => {
    if (outTimer.current) {
      clearTimeout(outTimer.current);
      outTimer.current = null;
    }
    setOut(false);
    web.current?.injectJavaScript(
      'window.moewAway && window.moewAway(false); true;',
    );
  };
  const letOut = () => {
    if (out || switching || busy) {
      return;
    }
    if (reduceMotion.current) {
      return;
    }
    const root = rootRef.current;
    const cardView = cardRef.current;
    if (!root || !cardView) {
      return;
    }
    root.measureInWindow((rx, ry) => {
      cardView.measureInWindow((cx, cy, cw, ch) => {
        const sx = Math.round(cx - rx + cw / 2);
        const sy = Math.round(cy - ry + ch - 12);
        setOut(true);
        setReaction(null);
        web.current?.injectJavaScript(
          'window.moewAway && window.moewAway(true); true;',
        );
        naughty.current?.injectJavaScript(
          `window.naughtyGo && window.naughtyGo(${JSON.stringify(cat)}, ${sx}, ${sy}, null, ${lookRef.current.head}, ${lookRef.current.eyes}); true;`,
        );
        // Safety net: never leave the card empty if the outing gets lost.
        outTimer.current = setTimeout(comeHome, 45000);
      });
    });
  };
  // Cleared and re-read each render so the timer sees fresh state.
  const letOutRef = useRef(letOut);
  letOutRef.current = letOut;
  const idle = !out && !busy && !switching && !draft;
  useEffect(() => {
    AccessibilityInfo.isReduceMotionEnabled()
      .then(on => {
        reduceMotion.current = on;
      })
      .catch(() => {});
    const motion = AccessibilityInfo.addEventListener(
      'reduceMotionChanged',
      on => {
        reduceMotion.current = on;
      },
    );
    const show = Keyboard.addListener('keyboardWillShow', () => {
      keyboardUp.current = true;
    });
    const hide = Keyboard.addListener('keyboardWillHide', () => {
      keyboardUp.current = false;
    });
    return () => {
      motion.remove();
      show.remove();
      hide.remove();
    };
  }, []);
  // Every so often, when nobody is busy, Moew wanders off on its own.
  useEffect(() => {
    if (!focused || !idle) {
      return;
    }
    const wait = 40000 + Math.random() * 50000;
    const timer = setTimeout(() => {
      if (
        !keyboardUp.current &&
        !reduceMotion.current &&
        AppState.currentState === 'active'
      ) {
        letOutRef.current();
      }
    }, wait);
    return () => clearTimeout(timer);
  }, [focused, idle]);
  // Leaving the screen calls Moew straight home.
  useEffect(() => {
    if (!focused && out) {
      naughty.current?.injectJavaScript(
        'window.naughtyStop && window.naughtyStop(); true;',
      );
      comeHome();
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [focused]);
  useEffect(() => {
    const subscription = AppState.addEventListener('change', state => {
      if (state !== 'active') {
        active.current?.cancel();
      }
    });
    return () => {
      subscription.remove();
      active.current?.cancel();
    };
  }, []);
  useEffect(() => {
    const native = NativeModules.MoewModelDownload;
    if (Platform.OS !== 'ios' || !native) return;
    const subscription = new NativeEventEmitter(native).addListener(
      'MoewQwenDownload',
      (event: {
        state: 'idle' | 'downloading' | 'ready' | 'failed';
        progress?: number;
        message?: string;
        modelId?: string;
      }) => {
        const modelId = event.modelId || 'qwen3-0.6b';
        setKeyboardModels(current => ({
          ...current,
          [modelId]: {
            state: event.state === 'idle' ? 'idle' : event.state,
            progress:
              typeof event.progress === 'number'
                ? event.progress
                : current[modelId]?.progress || 0,
            error: event.message || '',
          },
        }));
      },
    );
    native.status?.().then((ready: Record<string, boolean>) => {
      setKeyboardModels(current => {
        const next = {...current};
        Object.entries(ready || {}).forEach(([id, installed]) => {
          if (installed && next[id]?.state !== 'downloading') {
            next[id] = {state: 'ready', progress: 1, error: ''};
          }
        });
        return next;
      });
    });
    return () => subscription.remove();
  }, []);
  const downloadKeyboardModel = (modelId: string) => {
    setKeyboardModels(current => ({
      ...current,
      [modelId]: {state: 'downloading', progress: 0, error: ''},
    }));
    NativeModules.MoewModelDownload?.beginModel(modelId).catch(
      (error: Error) => {
        setKeyboardModels(current => ({
          ...current,
          [modelId]: {
            state: 'failed',
            progress: 0,
            error: error.message || s.errDownload,
          },
        }));
      },
    );
  };
  useEffect(() => {
    if (!focused) {
      active.current?.cancel();
      return;
    }
    if (Platform.OS !== 'ios') return;
    NativeModules.MoewModelDownload?.status?.().then(
      (ready: Record<string, boolean>) => {
        setKeyboardModels(current => {
          const next = {...current};
          Object.entries(ready || {}).forEach(([id, installed]) => {
            if (installed && next[id]?.state !== 'downloading') {
              next[id] = {state: 'ready', progress: 1, error: ''};
            }
          });
          return next;
        });
      },
    );
  }, [focused]);
  useEffect(() => {
    if (reaction) {
      web.current?.injectJavaScript(
        `window.moewMood && window.moewMood(${JSON.stringify(reaction.mood)}); true;`,
      );
    }
  }, [reaction]);
  const changeText = (next: string) => {
    const key =
      next.length < draft.length ? 'backspace' : Array.from(next).pop() || '';
    web.current?.injectJavaScript(
      `window.moewKey && window.moewKey(${JSON.stringify(key)}); true;`,
    );
    setDraft(next);
  };
  const ask = async () => {
    if (catPlayRequest(draft) && !catSwitchRequest(draft, cat)) {
      Keyboard.dismiss();
      setDraft('');
      letOut();
      return;
    }
    const wanted = catSwitchRequest(draft, cat);
    if (wanted) {
      Keyboard.dismiss();
      setDraft('');
      switchCat(wanted);
      return;
    }
    const brain = currentBackend();
    if (
      !brain ||
      modelStore.inferencing ||
      modelStore.isContextLoading ||
      active.current ||
      !draft.trim()
    ) {
      return;
    }
    Keyboard.dismiss();
    let cancelled = false;
    let stop = () => {};
    active.current = {
      cancel: () => {
        cancelled = true;
        stop();
      },
    };
    setBusy(true);
    setError('');
    setReaction(null);
    modelStore.setInferencing(true);
    try {
      const pending = askMoew(brain, draft, {
        languageName: LANGUAGE_NAMES[uiStore.language] ?? 'English',
        onCancel: cancel => {
          stop = cancel;
        },
      });
      modelStore.registerCompletionPromise(pending as Promise<any>);
      const next = await pending;
      if (!cancelled) {
        setReaction(next);
      }
    } catch (e) {
      if (!cancelled) {
        const code = e instanceof MoewError ? e.code : 'generic';
        setError(
          code === 'badReply'
            ? s.errBadReply
            : code === 'timeout'
              ? s.errTimeout
              : code === 'offline'
                ? s.errOffline
                : code === 'server'
                  ? t(s.errServer, {
                      status: (e as MoewError).status ?? '?',
                    })
                  : s.errGeneric,
        );
      }
    } finally {
      modelStore.clearCompletionPromise();
      modelStore.setInferencing(false);
      active.current = null;
      setBusy(false);
    }
  };
  const total = STEPS.length;
  const stepName = STEPS[step];
  const go = (next: number) => {
    const n = Math.max(0, Math.min(total - 1, next));
    Keyboard.dismiss();
    setStep(n);
    scroll.current?.scrollTo({y: 0, animated: true});
    if (n === total - 1) {
      AsyncStorage.setItem(GUIDE_DONE_KEY, '1').catch(() => {});
    }
  };
  const tapKey = (key: string) =>
    web.current?.injectJavaScript(
      `window.moewKey && window.moewKey(${JSON.stringify(key)}); true;`,
    );
  const titles: Record<Step, string> = {
    meet: s.greeting,
    look: s.lookTitle,
    cats: s.catsTitle,
    brain: s.brainTitle,
    keyboard: s.kbTitle,
    home: s.homeTitle,
  };
  const texts: Record<Step, string> = {
    meet: s.meetText,
    look: s.lookText,
    cats: s.catsText,
    brain: s.brainText,
    keyboard: s.kbText,
    home: '',
  };
  const crumbs = settingsPath(s.bringSteps);
  const moodFaces = (Object.keys(MOOD_FACE) as Mood[]).map(m => ({
    face: MOOD_FACE[m],
    label: t(s.feels, {mood: s[m]}),
  }));
  const breedNames: Record<CatSkin, string> = {
    black: s.blackCat,
    white: s.whiteCat,
    calico: s.breedCalico,
    ragdoll: s.breedRagdoll,
    shorthair: s.breedShorthair,
    exotic: s.breedExotic,
    tonkinese: s.breedTonkinese,
    rex: s.breedRex,
    siamese: s.breedSiamese,
    abyssinian: s.breedAbyssinian,
  };
  const lookBlock = (
    <>
      <View style={styles.lookRow}>
        <Text style={[styles.lookLabel, {color: c.secondary}]}>{s.head}</Text>
        <Slider
          style={styles.lookSlider}
          accessibilityLabel={s.headA11y}
          minimumValue={LOOK_RANGE.head[0]}
          maximumValue={LOOK_RANGE.head[1]}
          step={0.02}
          value={look.head}
          minimumTrackTintColor={c.secondary}
          thumbTintColor={c.primary}
          onSlidingStart={stopLookDemo}
          onValueChange={v => changeLook('head', v)}
          onSlidingComplete={saveLook}
        />
        <Text style={[styles.lookValue, {color: c.onSurfaceVariant}]}>
          {look.head.toFixed(2)}×
        </Text>
      </View>
      <View style={styles.lookRow}>
        <Text style={[styles.lookLabel, {color: c.secondary}]}>{s.eyes}</Text>
        <Slider
          style={styles.lookSlider}
          accessibilityLabel={s.eyesA11y}
          minimumValue={LOOK_RANGE.eyes[0]}
          maximumValue={LOOK_RANGE.eyes[1]}
          step={0.02}
          value={look.eyes}
          minimumTrackTintColor={c.secondary}
          thumbTintColor={c.primary}
          onSlidingStart={stopLookDemo}
          onValueChange={v => changeLook('eyes', v)}
          onSlidingComplete={saveLook}
        />
        <Text style={[styles.lookValue, {color: c.onSurfaceVariant}]}>
          {look.eyes.toFixed(2)}×
        </Text>
      </View>
    </>
  );
  const breedBlock = (
    <>
      <BreedPicker
        value={cat}
        names={breedNames}
        disabled={switching || out}
        onChange={switchCat}
      />
      <View style={styles.catActions}>
        <Button
          mode="outlined"
          icon="paw"
          compact
          textColor={c.primary}
          style={{borderColor: c.surfaceVariant}}
          disabled={switching || out || busy}
          onPress={letOut}>
          {switching ? s.fighting : out ? s.isOut : s.letOut}
        </Button>
      </View>
    </>
  );
  const brainBlock = (
    <>
      <Text
        variant="bodySmall"
        style={[styles.center, {color: c.onSurfaceVariant}]}>
        {backend ? t(s.brain, {name: backend.name}) : s.needsBrain}
      </Text>
      <Button
        mode="outlined"
        icon="cat"
        textColor={c.primary}
        style={{borderColor: c.primary}}
        onPress={() => navigation.navigate(ROUTES.MODELS)}>
        {s.chooseModel}
      </Button>
      <View style={[styles.section, card]}>
        <PawHeading>{s.keyboardModels}</PawHeading>
        {KEYBOARD_MODELS.map(model => {
          const status = keyboardModels[model.id];
          const busyDownload = Object.values(keyboardModels).some(
            item => item.state === 'downloading',
          );
          return (
            <View
              key={model.id}
              style={[styles.model, {borderTopColor: c.surfaceVariant}]}>
              <Text variant="titleSmall" style={{color: c.primary}}>
                {model.title}
              </Text>
              <Text variant="bodySmall" style={{color: c.onSurfaceVariant}}>
                {s[model.summary]}
              </Text>
              {status?.state === 'downloading' ? (
                <>
                  <Text>
                    {t(s.percent, {
                      percent: Math.round((status.progress || 0) * 100),
                    })}
                  </Text>
                  <Button
                    textColor={c.secondary}
                    onPress={() => NativeModules.MoewModelDownload?.cancel()}>
                    {s.cancelDownload}
                  </Button>
                </>
              ) : status?.state === 'ready' ? (
                <>
                  <Text style={{color: c.secondary}}>{s.ready} =^･ω･^=</Text>
                  <Button
                    textColor={c.secondary}
                    disabled={busyDownload}
                    onPress={() => downloadKeyboardModel(model.id)}>
                    {s.downloadAgain}
                  </Button>
                </>
              ) : (
                <Button
                  mode="outlined"
                  icon="download"
                  textColor={c.primary}
                  style={{borderColor: c.surfaceVariant}}
                  disabled={busyDownload}
                  onPress={() => downloadKeyboardModel(model.id)}>
                  {t(s.download, {
                    title: model.title,
                    mb: model.megabytes,
                  })}
                </Button>
              )}
              {!!status?.error && (
                <Text accessibilityRole="alert" style={{color: c.error}}>
                  {status.error}
                </Text>
              )}
            </View>
          );
        })}
      </View>
    </>
  );
  const testBlock = (
    <>
      {(reaction || busy) && (
        <View
          accessibilityLiveRegion="polite"
          style={[
            styles.bubble,
            {backgroundColor: c.surface, borderColor: c.secondary},
          ]}>
          <View
            style={[
              styles.bubbleTail,
              {backgroundColor: c.surface, borderColor: c.secondary},
            ]}
          />
          {busy ? (
            <Text variant="titleMedium" style={{color: c.onSurfaceVariant}}>
              (=^･ｪ･^=) {s.thinking}
            </Text>
          ) : (
            reaction && (
              <>
                <Text variant="labelLarge" style={{color: c.secondary}}>
                  {MOOD_FACE[reaction.mood] ?? '(=^･^=)'}{' '}
                  {t(s.feels, {
                    mood: s[reaction.mood] ?? reaction.mood,
                  })}
                </Text>
                <Text variant="titleLarge" style={{color: c.onBackground}}>
                  {reaction.message}
                </Text>
              </>
            )
          )}
        </View>
      )}
      <View
        onLayout={event => {
          inputY.current = event.nativeEvent.layout.y;
        }}>
        <TextInput
          onFocus={() =>
            // Wait for the keyboard inset, then lift the box above it.
            setTimeout(() => scroll.current?.scrollToEnd({animated: true}), 350)
          }
          label={s.inputLabel}
          value={draft}
          onChangeText={changeText}
          multiline
          maxLength={2000}
          mode="outlined"
          outlineColor={c.surfaceVariant}
          activeOutlineColor={c.secondary}
          outlineStyle={styles.inputOutline}
          style={{backgroundColor: c.surface}}
        />
      </View>
      <Button
        mode="contained"
        icon="paw"
        buttonColor={c.primary}
        textColor={c.onPrimary}
        contentStyle={styles.askContent}
        disabled={
          !catSwitchRequest(draft, cat) &&
          !catPlayRequest(draft) &&
          (!backend ||
            modelStore.inferencing ||
            modelStore.isContextLoading ||
            !draft.trim())
        }
        loading={busy}
        onPress={ask}>
        {s.ask}
      </Button>
      {busy && (
        <Button
          textColor={c.secondary}
          onPress={() => active.current?.cancel()}>
          {s.stop}
        </Button>
      )}
      {!!error && (
        <Text accessibilityRole="alert" style={{color: c.error}}>
          {error}
        </Text>
      )}
      {backend ? (
        <Text variant="bodySmall" style={{color: c.onSurfaceVariant}}>
          {t(s.brain, {name: backend.name})}
        </Text>
      ) : (
        <Button
          compact
          icon="cat"
          textColor={c.secondary}
          onPress={() => setTab('brain')}>
          {s.needsBrain}
        </Button>
      )}
    </>
  );
  return (
    <View ref={rootRef} style={styles.root}>
      <ScrollView
        ref={scroll}
        automaticallyAdjustKeyboardInsets
        keyboardDismissMode="interactive"
        style={{backgroundColor: c.background}}
        contentContainerStyle={styles.page}
        keyboardShouldPersistTaps="handled">
        <View style={styles.hero}>
          <View style={styles.heroTop}>
            <StepDots count={total} at={step} />
            <Text variant="labelMedium" style={{color: c.secondary}}>
              {t(s.stepCount, {n: step + 1, total})}
            </Text>
            <View style={styles.flex} />
            {stepName !== 'home' ? (
              <Button
                compact
                textColor={c.onSurfaceVariant}
                onPress={() => go(total - 1)}>
                {s.skip}
              </Button>
            ) : (
              <Button
                compact
                icon="map-marker-path"
                textColor={c.secondary}
                onPress={() => go(0)}>
                {s.guide}
              </Button>
            )}
          </View>
          <Animated.Text
            accessibilityRole="header"
            style={[
              styles.title,
              {
                color: c.primary,
                opacity: enter,
                transform: [{translateX: slide}],
              },
            ]}>
            {titles[stepName]}
          </Animated.Text>
          {!!texts[stepName] && (
            <Animated.Text
              style={[
                styles.lead,
                {
                  color: c.onSurfaceVariant,
                  opacity: enter,
                  transform: [{translateX: slide}],
                },
              ]}>
              {texts[stepName]}
            </Animated.Text>
          )}
        </View>
        <View
          ref={cardRef}
          style={[
            styles.cat,
            {backgroundColor: c.secondaryContainer, borderColor: c.primary},
          ]}>
          <WebView
            ref={web}
            source={{html: catHtml}}
            originWhitelist={['about:blank']}
            scrollEnabled={false}
            style={styles.catView}
            onShouldStartLoadWithRequest={request =>
              request.url === 'about:blank'
            }
            onLoadEnd={() =>
              web.current?.injectJavaScript(
                `window.moewSkin && window.moewSkin(${JSON.stringify(cat)}); window.moewLook && window.moewLook(${look.head}, ${look.eyes}); true;`,
              )
            }
          />
        </View>
        <Animated.View
          style={[
            styles.stepBody,
            {opacity: enter, transform: [{translateX: slide}]},
          ]}>
          {stepName === 'meet' && <TypeDemo text="meow meow~" onKey={tapKey} />}
          {stepName === 'look' && lookBlock}
          {stepName === 'cats' && (
            <>
              <TypeDemo text={s.catsDemo} onKey={tapKey} />
              {breedBlock}
            </>
          )}
          {stepName === 'brain' && (
            <>
              <MoodDemo faces={moodFaces} />
              {brainBlock}
            </>
          )}
          {stepName === 'keyboard' && <PathDemo crumbs={crumbs} />}
          {stepName === 'home' && (
            <>
              <SegmentedButtons
                value={tab}
                onValueChange={v => setTab(v as HomeTab)}
                density="small"
                buttons={[
                  {value: 'breed', label: s.tabBreed, icon: 'cat'},
                  {value: 'look', label: s.tabLook, icon: 'eye-outline'},
                  {value: 'brain', label: s.tabBrain, icon: 'brain'},
                  {value: 'test', label: s.tabTest, icon: 'paw'},
                ]}
              />
              {tab === 'breed' && breedBlock}
              {tab === 'look' && lookBlock}
              {tab === 'brain' && brainBlock}
              {tab === 'test' && testBlock}
            </>
          )}
        </Animated.View>
        <Text style={[styles.footer, {color: c.outlineVariant}]}>ฅ^•ﻌ•^ฅ</Text>
      </ScrollView>
      {stepName !== 'home' && (
        <View
          style={[
            styles.nav,
            {backgroundColor: c.background, borderTopColor: c.surfaceVariant},
          ]}>
          {step > 0 ? (
            <Button
              mode="text"
              icon="chevron-left"
              textColor={c.secondary}
              onPress={() => go(step - 1)}>
              {s.back}
            </Button>
          ) : (
            <View />
          )}
          <Button
            mode="contained"
            icon={step === total - 2 ? 'paw' : 'chevron-right'}
            contentStyle={styles.nextContent}
            buttonColor={c.primary}
            textColor={c.onPrimary}
            onPress={() => go(step + 1)}>
            {step === total - 2 ? s.startChat : s.next}
          </Button>
        </View>
      )}
      <View pointerEvents="none" style={StyleSheet.absoluteFill}>
        <WebView
          ref={naughty}
          source={{html: naughtyHtml}}
          originWhitelist={['about:blank']}
          scrollEnabled={false}
          style={styles.naughty}
          onShouldStartLoadWithRequest={request =>
            request.url === 'about:blank'
          }
          onMessage={event => {
            if (event.nativeEvent.data === 'home' && out) {
              comeHome();
            }
          }}
        />
      </View>
    </View>
  );
});
const styles = StyleSheet.create({
  root: {flex: 1},
  naughty: {flex: 1, backgroundColor: 'transparent'},
  lookRow: {flexDirection: 'row', alignItems: 'center', gap: 8},
  lookLabel: {width: 44, fontWeight: '600'},
  lookSlider: {flex: 1, height: 32},
  lookValue: {width: 48, textAlign: 'right', fontVariant: ['tabular-nums']},
  catActions: {
    flexDirection: 'row',
    justifyContent: 'center',
    flexWrap: 'wrap',
    gap: 4,
  },
  page: {padding: 24, gap: 16, paddingBottom: 48},
  hero: {gap: 6},
  heroTop: {flexDirection: 'row', alignItems: 'center', gap: 10},
  flex: {flex: 1},
  title: {fontSize: 30, lineHeight: 36, fontWeight: '800'},
  lead: {fontSize: 16, lineHeight: 22},
  stepBody: {gap: 14},
  center: {textAlign: 'center'},
  nav: {
    paddingHorizontal: 24,
    paddingTop: 10,
    paddingBottom: 14,
    borderTopWidth: StyleSheet.hairlineWidth,
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  nextContent: {
    paddingHorizontal: 8,
    paddingVertical: 4,
    flexDirection: 'row-reverse',
  },
  cat: {
    height: 250,
    borderRadius: 28,
    borderWidth: 2,
    overflow: 'hidden',
  },
  catView: {flex: 1, backgroundColor: 'transparent'},
  bubble: {
    gap: 4,
    padding: 16,
    borderRadius: 20,
    borderWidth: 1.5,
    marginTop: 4,
  },
  bubbleTail: {
    position: 'absolute',
    top: -8,
    left: 40,
    width: 14,
    height: 14,
    borderTopWidth: 1.5,
    borderLeftWidth: 1.5,
    transform: [{rotate: '45deg'}],
  },
  inputOutline: {borderRadius: 18},
  askContent: {paddingVertical: 6},
  section: {
    gap: 12,
    padding: 18,
    borderRadius: 20,
    borderWidth: 1,
  },
  pawHeading: {flexDirection: 'row', alignItems: 'center', gap: 8},
  model: {gap: 6, paddingTop: 12, borderTopWidth: StyleSheet.hairlineWidth},
  footer: {textAlign: 'center', fontSize: 18, marginTop: 8},
});

const KEYBOARD_MODELS = [
  {
    id: 'smollm2-135m',
    title: 'SmolLM2 135M',
    megabytes: 88,
    summary: 'smolSummary' as const,
  },
  {
    id: 'qwen3-0.6b',
    title: 'Qwen3 0.6B',
    megabytes: 462,
    summary: 'qwenSummary' as const,
  },
];
