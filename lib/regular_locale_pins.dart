// SPDX-License-Identifier: Apache-2.0
// Exact projection of packaging/regular-locale-pins.json; checked in CI.
const regularLocaleTags = ['es', 'pt-BR', 'fr'];
const regularLocaleProvenance = <String, String>{
  'affirmations_audio':
      'ce595bfba06d16eb0e97ccfc4c93dfa56280d5fe',
  'app_canonical':
      'ed8075928a30f72289451d0f4186a82ea1b9e443',
  'app_draft':
      '08599cc25d90ef3c24337fc13205554bc00517df',
  'core':
      'cd221c5d39d21a071419607753f546948287b13e',
  'core_fr':
      '848b1abd0f5f9f36e91ce0fdfc9eeeefaf8deeb0',
  'historical_audio':
      '3219583e2a97afa4fb512fe8765fc4770e24dedd',
};
const regularEnglishAssets = <String, String>{
  'assets/catalog/documentation-index.json':
      '7792ab2a8c46cb315b14e2d04d599106639d8534d8445d601945ef7c90490cf0',
  'assets/catalog/function-guides.json':
      '8675dcd0a43b435409ce48067f0b31f234e8c326afe250bdda80914f14a4fa10',
  'assets/personal/en-US.json':
      'fbd4553eab68d4988d7d77342c2fa47ef35e220cc15d05b6df0a26f624f7ce8c',
  'assets/practice/affirmations.json':
      'e1f80fce248609e77c17176909b20f5ef4c70b6c53ea9aecf0495894373ffe9e',
  'assets/practice/morning-cues.json':
      'ff23a290c950895b69ddcb046586f14339ba9256222ae233ec8e1a0235894935',
};
const regularLocalizedAssets = <String, String>{
  'assets/catalog/function-locales-draft/browse-cues-es.json':
      '2296bdb31e760245a561336146cce6816da40d19fc49f5ec24abf48629c85857',
  'assets/catalog/function-locales-draft/browse-cues-fr.json':
      '0a18041b829f4f900a27d96039c90b46b14aed38b192c94bd42e21168d9d3587',
  'assets/catalog/function-locales-draft/browse-cues-pt-BR.json':
      '75d1972b992c35b9d82d448bd0b77878bd2e977ca8620392f7366c12b34daba2',
  'assets/catalog/function-locales-draft/cue-prose-es.json':
      '6fa5106d42beb3cd555a9b5dba83ae7ed40dad5a8c35dc181772a2b740e4aeb9',
  'assets/catalog/function-locales-draft/cue-prose-fr.json':
      '06c335c3fa315e2d7a00db4da0948fb3c3f050828b786d2ee753b5dd832ef1ed',
  'assets/catalog/function-locales-draft/cue-prose-pt-BR.json':
      'd8d26793b1e0367e298ecc6fbbacfb95ecfd1d8d80e77f6d3763fc78b11a1ac2',
  'assets/catalog/function-locales-draft/es.json':
      '8f162e2412a13fc034c799ccfbc69ab958bc94f254c49ec916e60972b8a1b6f1',
  'assets/catalog/function-locales-draft/fr.json':
      'c92188f1d00f7c421ae56a7638fdee72a137459d4a58c9c72452cd20fbdb0d83',
  'assets/catalog/function-locales-draft/guide-supplement-es.json':
      '72e872c62a964a134d831e08bcddeff731625fc3312ec51d9749fbecd657c344',
  'assets/catalog/function-locales-draft/guide-supplement-fr.json':
      'a6989c34871cefabd153487fc81b5c6aa6dca6ef23535913a298e40d71797f21',
  'assets/catalog/function-locales-draft/guide-supplement-pt-BR.json':
      '5100dc7acc65ceec7b713dc9e6d6029353e2812cd6ed8168d9ff6ef367d28b79',
  'assets/catalog/function-locales-draft/pt-BR.json':
      '77ffb70ab6dcd784dc8ecce0b473a4b83afa7dbf0b473f1a35594b134032b2ad',
  'assets/catalog/preparation-locales-draft/es.json':
      'd57de72d0e5fd91bf8004ad7bbea98f98b9cb1fb4548685931cf475cdf327ee7',
  'assets/catalog/preparation-locales-draft/fr.json':
      '99e86af5217c0ac4159d066c79abc4e6f586316350440b2e38885bb4268c452b',
  'assets/catalog/preparation-locales-draft/pt-BR.json':
      '09e66d2b329b2ea9466546ba5bb4bf700425a646eacf10efaff0c21658507b8e',
  'assets/personal/provisional/es.json':
      '226804ccf1533dc7b7bfce2c1514a7c7b8b3092bebda9a6ebd54843b3cbe11af',
  'assets/personal/provisional/fr.json':
      'cdf5db3a7240a45e45a724ecb6fa57b2f585928127069302997f89e40a9d899f',
  'assets/personal/provisional/pt-BR.json':
      '8c1acffbe9c549af78a1ab8047bc539e67716534cd6057e1cba103df007ce920',
  'assets/practice/affirmations-es.json':
      '06fd96e85008b1d26561a3e2db02e171fa4d148e1ca1c7ae22a50a2955064c8f',
  'assets/practice/affirmations-fr.json':
      '4c2c2ae3931ded7ae819c95020ffb8d47a2b57af4deebf2f39baccfcc877d57b',
  'assets/practice/affirmations-pt-BR.json':
      'c8e8b9bc1707df023c9aa27784fa576db0c032974f04970bc8e21b5e373096f6',
  'assets/practice/historical-morning-cues.json':
      'bd7c2a052f955260c53cd28498e16a8fb75f68d324f7cd06c9eb75b75e1ca69b',
  'assets/practice/morning-cues-es.json':
      '9ce281338fde8cda9493805a1404fa7465bd086943dd2738223388190a4a836b',
  'assets/practice/morning-cues-fr.json':
      '62e7fbaac46e9f1edf9351d1fc0b50988e6321d5e790802b24ad1533723a84f9',
  'assets/practice/morning-cues-pt-BR.json':
      '2d05c6b6fcc34592b1fb3aa91aa84fde40462f5a21bd24fce73591bc193534c3',
};
String regularLocaleCoreRevision(String locale) =>
    regularLocaleProvenance[locale == 'fr' ? 'core_fr' : 'core']!;
