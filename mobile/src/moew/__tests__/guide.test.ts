import fs from 'fs';
import path from 'path';

jest.mock('react-native-webview', () => ({WebView: () => null}));

import {settingsPath} from '../MoewScreen';

describe('settingsPath', () => {
  it('splits the Settings route and ends on Moew', () => {
    expect(
      settingsPath(
        'Settings → General → Keyboard → Keyboards → Add New Keyboard → Moew. Hold the globe key.',
      ),
    ).toEqual([
      'Settings',
      'General',
      'Keyboard',
      'Keyboards',
      'Add New Keyboard',
      'Moew',
    ]);
  });

  it('gives six steps in every language', () => {
    const dir = path.join(__dirname, '../../locales');
    for (const file of fs.readdirSync(dir).filter(f => f.endsWith('.json'))) {
      const data = JSON.parse(fs.readFileSync(path.join(dir, file), 'utf8'));
      if (data.moew) {
        expect([file, settingsPath(data.moew.bringSteps).length]).toEqual([
          file,
          6,
        ]);
      }
    }
  });
});
