import {parseReaction} from '../reaction';
describe('Moew response validation', () => {
  it('accepts a constrained reaction', () => {
    expect(
      parseReaction('{"mood":"curious","message":"  Show me?  "}'),
    ).toEqual({mood: 'curious', message: 'Show me?'});
  });
  it.each([
    'null',
    '[]',
    '{}',
    '{"mood":"angry","message":"hi"}',
    '{"mood":"calm","message":12}',
    '{"mood":"calm","message":" "}',
    'invalid',
  ])('rejects unsafe or malformed output %s', raw => {
    expect(() => parseReaction(raw)).toThrow();
  });
  it('rejects oversized responses', () => {
    expect(() =>
      parseReaction(JSON.stringify({mood: 'calm', message: 'x'.repeat(501)})),
    ).toThrow();
  });
});
