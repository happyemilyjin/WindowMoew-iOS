export const moods = [
  'calm',
  'curious',
  'happy',
  'confused',
  'sleepy',
] as const;
export type Mood = (typeof moods)[number];
export type Reaction = {mood: Mood; message: string};
export const reactionSchema = {
  type: 'object',
  properties: {
    mood: {type: 'string', enum: [...moods]},
    message: {type: 'string'},
  },
  required: ['mood', 'message'],
  additionalProperties: false,
};

/** Why Moew could not answer; the screen turns the code into a translated line. */
export type MoewErrorCode =
  | 'badReply'
  | 'timeout'
  | 'offline'
  | 'server'
  | 'generic';

export class MoewError extends Error {
  constructor(
    public code: MoewErrorCode,
    message: string,
    public status?: number,
  ) {
    super(message);
    this.name = 'MoewError';
  }
}

/**
 * Small models and some servers wrap the JSON in thinking tags, code fences or
 * a sentence of chatter. Pull out the first {...} object so that still works.
 */
export function extractJson(raw: string): string {
  const text = raw
    .replace(/<think>[\s\S]*?<\/think>/gi, '')
    .replace(/```(?:json)?/gi, '')
    .trim();
  const start = text.indexOf('{');
  if (start < 0) {
    return text;
  }
  let depth = 0;
  let quoted = false;
  for (let i = start; i < text.length; i++) {
    const ch = text[i];
    if (quoted) {
      if (ch === '\\') {
        i++;
      } else if (ch === '"') {
        quoted = false;
      }
    } else if (ch === '"') {
      quoted = true;
    } else if (ch === '{') {
      depth++;
    } else if (ch === '}' && --depth === 0) {
      return text.slice(start, i + 1);
    }
  }
  return text.slice(start);
}

export function parseReaction(raw: string): Reaction {
  let value: unknown;
  try {
    value = JSON.parse(extractJson(raw));
  } catch {
    throw new MoewError(
      'badReply',
      'Moew could not understand the model response. Try again.',
    );
  }
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new MoewError(
      'badReply',
      'Moew could not understand the model response. Try again.',
    );
  }
  const result = value as Record<string, unknown>;
  const mood =
    typeof result.mood === 'string' ? result.mood.trim().toLowerCase() : '';
  if (
    !moods.includes(mood as Mood) ||
    typeof result.message !== 'string' ||
    !result.message.trim() ||
    result.message.length > 500
  ) {
    throw new MoewError(
      'badReply',
      'The model returned an invalid reaction. Try again.',
    );
  }
  return {mood: mood as Mood, message: result.message.trim()};
}
