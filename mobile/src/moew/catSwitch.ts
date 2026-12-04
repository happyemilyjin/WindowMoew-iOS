/** Breeds drawn from the white cat (see MOEW_BREEDS in look.js). */
export const CAT_BREEDS = [
  'calico',
  'ragdoll',
  'shorthair',
  'exotic',
  'tonkinese',
  'rex',
  'siamese',
  'abyssinian',
] as const;
export type CatBreed = (typeof CAT_BREEDS)[number];
export type CatSkin = 'black' | 'white' | CatBreed;
export const CAT_SKINS: CatSkin[] = ['black', 'white', ...CAT_BREEDS];
export const isCatSkin = (value: unknown): value is CatSkin =>
  typeof value === 'string' && (CAT_SKINS as string[]).includes(value);

// English breed names people type ("siamese please", "make it a ragdoll").
const BREED_WORDS: [RegExp, CatBreed][] = [
  [/\bcalico\b/, 'calico'],
  [/\bragdoll\b/, 'ragdoll'],
  [/\bamerican shorthair\b|\bshorthair\b/, 'shorthair'],
  [/\bexotic (shorthair|cat)\b/, 'exotic'],
  [/\btonkinese\b/, 'tonkinese'],
  [/\bcornish rex\b|\brex cat\b/, 'rex'],
  [/\bsiamese\b/, 'siamese'],
  [/\babyssinian\b/, 'abyssinian'],
];
const exoticFirst = (t: string) =>
  /\bexotic shorthair\b/.test(t) ? 'exotic' : null;

export const CAT_SKIN_KEY = 'windowmoew.catSkin';

// Words in the other languages Moew speaks. Latin and Cyrillic words must start a
// word; Chinese, Japanese, Korean, Persian and Hebrew words can appear anywhere.
const CAT_WORDS = [
  '猫',
  '貓',
  '고양이',
  '냥이',
  'gato',
  'gata',
  'gatito',
  'chaton',
  'minou',
  'chat blanc',
  'chat noir',
  'katze',
  'kater',
  'kot',
  'kota',
  'кот',
  'кош',
  'кіт',
  'кішк',
  'кац',
  'kucing',
  'گربه',
  'חתול',
];
const WHITE_WORDS = [
  '白',
  '흰',
  '하얀',
  'blanc',
  'blanco',
  'blanca',
  'branco',
  'branca',
  'weiß',
  'weiss',
  'biał',
  'бел',
  'біл',
  'putih',
  'سفید',
  'לבן',
];
const BLACK_WORDS = [
  '黑',
  '黒',
  '검은',
  '까만',
  'noir',
  'negro',
  'negra',
  'preto',
  'preta',
  'schwarz',
  'czarn',
  'чёрн',
  'черн',
  'чорн',
  'hitam',
  'سیاه',
  'שחור',
];
const CHANGE_WORDS = [
  '换',
  '換',
  '切换',
  '切換',
  '替え',
  '変え',
  '交代',
  '別の',
  '另一',
  '바꿔',
  '바꾸',
  '다른',
  'cambia',
  'otro',
  'otra',
  'troca',
  'troque',
  'outro',
  'outra',
  'change',
  'autre',
  'wechsel',
  'tausch',
  'ander',
  'zmień',
  'zamień',
  'inny',
  'смен',
  'помен',
  'друг',
  'змін',
  'інш',
  'ganti',
  'tukar',
  'lain',
  'عوض',
  'دیگر',
  'החלף',
  'אחר',
];
const PLAY_PHRASES = [
  '出去玩',
  '去玩',
  '散步',
  '调皮',
  '調皮',
  '遊んで',
  '散歩',
  'お出かけ',
  'いたずら',
  '놀아',
  '놀러',
  '산책',
  '장난',
  've a jugar',
  'sal a jugar',
  'a passear',
  'vai brincar',
  'va jouer',
  'va te promener',
  'geh spielen',
  'spazieren',
  'idź się bawić',
  'иди гуляй',
  'иди играй',
  'погуляй',
  'йди гуляй',
  'погуляй',
  'pergi main',
  'jalan-jalan',
  'برو بازی',
  'לך לשחק',
];
const SCRIPT_FREE = /[぀-ヿ㐀-鿿가-힯֐-ۿ]/;
const LETTER = /[a-zà-ÿąćęłńóśźżßЀ-ӿ]/;

function has(text: string, words: string[]): boolean {
  return words.some(word => {
    let from = 0;
    for (;;) {
      const i = text.indexOf(word, from);
      if (i < 0) {
        return false;
      }
      if (SCRIPT_FREE.test(word[0]) || i === 0 || !LETTER.test(text[i - 1])) {
        return true;
      }
      from = i + 1;
    }
  });
}

/**
 * Recognises requests like "change cat", "switch cats", "swap the cat",
 * "white cat please", "bring back the black cat", "换猫", "白猫" or
 * "otro gato". Returns the cat to show, or null when the text is not a
 * cat-switch request (so it goes to the AI).
 */
export function catSwitchRequest(
  text: string,
  current: CatSkin,
): CatSkin | null {
  const t = text.toLowerCase();
  const breed =
    exoticFirst(t) ?? BREED_WORDS.find(([re]) => re.test(t))?.[1] ?? null;
  if (breed) {
    return breed === current ? null : breed;
  }
  const english = /\bcats?\b|\bkitty\b|\bkitten\b/.test(t);
  if (!english && !has(t, CAT_WORDS)) {
    return null;
  }
  const wantsWhite = /\bwhite\b/.test(t) || has(t, WHITE_WORDS);
  const wantsBlack = /\bblack\b/.test(t) || has(t, BLACK_WORDS);
  const asksToChange =
    /\b(change|switch|swap|other|another|different|next|fight|replace|bring)\b/.test(
      t,
    ) || has(t, CHANGE_WORDS);
  if (wantsWhite && !wantsBlack) {
    return 'white';
  }
  if (wantsBlack && !wantsWhite) {
    return 'black';
  }
  if (asksToChange) {
    return current === 'black' ? 'white' : 'black';
  }
  return null;
}

/**
 * Recognises "go play", "let the cat out", "be naughty", "zoomies!",
 * "Moew, take a walk", "出去玩" or "geh spielen", so Moew walks out of its
 * card and makes mischief.
 */
export function catPlayRequest(text: string): boolean {
  const t = text.toLowerCase();
  if (
    /\b(go play|be naughty|zoomies|let (the )?(cat|moew|kitty) out)\b/.test(t)
  ) {
    return true;
  }
  if (has(t, PLAY_PHRASES)) {
    return true;
  }
  const aboutCat = /\b(moew|cats?|kitty|kitten|you)\b/.test(t);
  const verb =
    /\b(walk|walks|wander|explore|naughty|mischief|play|roam|stroll|go out)\b/.test(
      t,
    );
  return aboutCat && verb;
}
