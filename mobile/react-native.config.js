module.exports = {
  project: {
    ios: {},
    android: {},
  },
  dependencies: {
    // WindowMoew: ONNX Runtime's iOS pod download (download.onnxruntime.ai) is
    // currently broken upstream. It is only an optional add-on for the neural
    // TTS voices (Kokoro/Kitten/Supertonic); system speech still works.
    // Delete this block to re-enable it once the download is fixed.
    'onnxruntime-react-native': {
      platforms: {ios: null},
    },
  },
  assets: ['./src/assets/fonts'],
};
