import {
  CAT_SKINS,
  catPlayRequest,
  catSwitchRequest,
  isCatSkin,
} from '../catSwitch';

describe('catSwitchRequest', () => {
  it('toggles on a plain change request', () => {
    expect(catSwitchRequest('change cat', 'black')).toBe('white');
    expect(catSwitchRequest('Switch cats please!', 'white')).toBe('black');
    expect(catSwitchRequest('swap the cat', 'black')).toBe('white');
  });

  it('honours a named colour', () => {
    expect(catSwitchRequest('white cat please', 'black')).toBe('white');
    expect(catSwitchRequest('bring back the black cat', 'white')).toBe('black');
    expect(catSwitchRequest('I want the white kitty', 'white')).toBe('white');
  });

  it('understands other languages', () => {
    expect(catSwitchRequest('换猫', 'black')).toBe('white');
    expect(catSwitchRequest('白猫がいい', 'black')).toBe('white');
    expect(catSwitchRequest('검은 고양이', 'white')).toBe('black');
    expect(catSwitchRequest('otro gato', 'white')).toBe('black');
    expect(catSwitchRequest('die schwarze Katze bitte', 'white')).toBe('black');
    expect(catSwitchRequest('смени кота', 'black')).toBe('white');
    expect(catSwitchRequest('我的猫睡着了', 'black')).toBeNull();
    expect(catSwitchRequest('Le chat est mignon', 'black')).toBeNull();
  });

  it('ignores normal messages', () => {
    expect(catSwitchRequest('I finished my project today', 'black')).toBeNull();
    expect(catSwitchRequest('change my essay title', 'black')).toBeNull();
    expect(catSwitchRequest('my cat is asleep', 'black')).toBeNull();
  });
});

describe('catPlayRequest', () => {
  it('lets Moew out to play', () => {
    expect(catPlayRequest('go play')).toBe(true);
    expect(catPlayRequest('make the cat walk around')).toBe(true);
    expect(catPlayRequest('Moew, be naughty!')).toBe(true);
    expect(catPlayRequest('let the cat out')).toBe(true);
    expect(catPlayRequest('ZOOMIES')).toBe(true);
    expect(catPlayRequest('出去玩吧')).toBe(true);
    expect(catPlayRequest('Moew, geh spielen!')).toBe(true);
    expect(catPlayRequest('산책 가자')).toBe(true);
  });

  it('ignores normal messages', () => {
    expect(catPlayRequest('I need to walk the dog')).toBe(false);
    expect(catPlayRequest('finished my essay')).toBe(false);
    expect(catPlayRequest('change cat')).toBe(false);
  });
});

describe('breeds', () => {
  it('switches to a breed by name', () => {
    expect(catSwitchRequest('make it a siamese please', 'black')).toBe(
      'siamese',
    );
    expect(catSwitchRequest('American Shorthair!', 'white')).toBe('shorthair');
    expect(catSwitchRequest('exotic shorthair', 'white')).toBe('exotic');
    expect(catSwitchRequest('cornish rex', 'white')).toBe('rex');
    expect(catSwitchRequest('a calico cat', 'white')).toBe('calico');
  });

  it('ignores the breed already shown and unrelated words', () => {
    expect(catSwitchRequest('ragdoll', 'ragdoll')).toBeNull();
    expect(catSwitchRequest('I love exotic fruit', 'black')).toBeNull();
  });

  it('swaps a breed for the other plain cat', () => {
    expect(catSwitchRequest('change the cat', 'siamese')).toBe('black');
  });

  it('knows every skin', () => {
    expect(CAT_SKINS).toHaveLength(10);
    expect(isCatSkin('abyssinian')).toBe(true);
    expect(isCatSkin('tiger')).toBe(false);
  });
});
