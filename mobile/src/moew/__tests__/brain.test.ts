import {askMoew, classifyError, salvage, type MoewBackend} from '../brain';
import {MoewError, parseReaction} from '../reaction';

function backend(
  replies: Array<string | Error>,
  kind: 'local' | 'remote' = 'remote',
) {
  const calls: any[] = [];
  const b: MoewBackend = {
    kind,
    name: 'test',
    engine: {
      completion: jest.fn(async (params: any) => {
        calls.push(params);
        const next = replies.shift();
        if (next instanceof Error) {
          throw next;
        }
        return {text: next ?? '', content: next ?? ''} as any;
      }),
      stopCompletion: jest.fn(async () => {}),
    },
  };
  return {b, calls};
}
const opts = {languageName: 'English', retryDelayMs: 0};

describe('askMoew', () => {
  it('returns a clean reaction', async () => {
    const {b, calls} = backend(['{"mood":"happy","message":"Nice!"}']);
    await expect(askMoew(b, 'hi', opts)).resolves.toEqual({
      mood: 'happy',
      message: 'Nice!',
    });
    expect(calls[0].response_format.type).toBe('json_schema');
    expect(calls[0].reasoning).toEqual({enabled: false});
  });

  it('reads JSON wrapped in fences and thinking', async () => {
    const {b} = backend([
      '<think>hmm</think>Sure! ```json\n{"mood":"Curious","message":"Show me?"}\n```',
    ]);
    await expect(askMoew(b, 'hi', opts)).resolves.toEqual({
      mood: 'curious',
      message: 'Show me?',
    });
  });

  it('retries once when the connection drops', async () => {
    const {b} = backend([
      new Error('Network error'),
      '{"mood":"calm","message":"Back."}',
    ]);
    await expect(askMoew(b, 'hi', opts)).resolves.toEqual({
      mood: 'calm',
      message: 'Back.',
    });
  });

  it('drops the schema when the server rejects it', async () => {
    const {b, calls} = backend([
      new Error('Server error: 400 — response_format not supported'),
      '{"mood":"calm","message":"Ok."}',
    ]);
    await expect(askMoew(b, 'hi', opts)).resolves.toEqual({
      mood: 'calm',
      message: 'Ok.',
    });
    expect(calls[1].response_format).toBeUndefined();
  });

  it('keeps a short plain answer when JSON never comes', async () => {
    const {b} = backend(['Purr, you got this!', 'Purr, you got this!']);
    await expect(askMoew(b, 'hi', opts)).resolves.toEqual({
      mood: 'happy',
      message: 'Purr, you got this!',
    });
  });

  it('gives up on a bad API key with a server error', async () => {
    const {b} = backend([
      new Error('Unauthorized: Invalid or missing API key'),
    ]);
    await expect(askMoew(b, 'hi', opts)).rejects.toMatchObject({
      code: 'server',
      status: 401,
    });
  });

  it('stops a request that takes too long', async () => {
    const b: MoewBackend = {
      kind: 'local',
      name: 'slow',
      engine: {
        completion: () => new Promise(() => {}),
        stopCompletion: jest.fn(async () => {}),
      },
    };
    await expect(
      askMoew(b, 'hi', {...opts, timeoutMs: 20}),
    ).rejects.toMatchObject({code: 'timeout'});
    expect(b.engine.stopCompletion).toHaveBeenCalled();
  });

  it('uses local-only options for an on-device model', async () => {
    const {b, calls} = backend(['{"mood":"calm","message":"Hi."}'], 'local');
    await askMoew(b, 'hi', opts);
    expect(calls[0].jinja).toBe(false);
    expect(calls[0].enable_thinking).toBe(false);
    expect(calls[0].messages[0].content).toContain('same language');
  });
});

describe('helpers', () => {
  it('classifies transport errors', () => {
    expect(classifyError(new Error('Connection timed out')).code).toBe(
      'timeout',
    );
    expect(classifyError(new Error('Server error: 503')).status).toBe(503);
    expect(classifyError(new Error('boom')).code).toBe('generic');
  });
  it('salvages only short prose', () => {
    expect(salvage('x'.repeat(400))).toBeNull();
    expect(salvage('{"mood": 1')).toBeNull();
    expect(salvage('zzz… nap time')?.mood).toBe('sleepy');
  });
  it('throws MoewError for bad JSON', () => {
    expect(() => parseReaction('nope')).toThrow(MoewError);
  });
});
