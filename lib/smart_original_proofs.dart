// SPDX-License-Identifier: Apache-2.0
part of 'smart.dart';

// Original rows from the sealed 0.3.0 registry identified by _publishedSeal.
// _inventory checks these pins against that registry before using them.
const _publishedOriginalProofs = <String, _FileProof>{
  'OCF-AUT-001': (
    bytes: 84603237,
    sha: '711163a44d01a969b612aafdd3dabda001c310ae84696e7e8a266b52130c09c6',
  ),
  'OCF-BOD-001': (
    bytes: 74755747,
    sha: '5d730d04892cabeded5033ea71989824375bdce2fb59ea743beb222682fc3a98',
  ),
  'OCF-BOD-002': (
    bytes: 80567942,
    sha: 'a0030d2ca6e2817895ef523dd148a3ef9cb05fe9338749ca45b3a8acc7a41b4c',
  ),
  'OCF-BOD-003': (
    bytes: 68156436,
    sha: 'bdc72367a2b63839984b655901c9d62475fab5f78921a28cf3fc65fdab19cf25',
  ),
  'OCF-BOD-004': (
    bytes: 75598967,
    sha: 'b938dbf01b77ec70a68bf93a681a6d3307ab2598f7bf8a7798f5a4019b08b1bf',
  ),
  'OCF-BOD-005': (
    bytes: 79951886,
    sha: '06edee2c01cccb4b94a5a63170f20bf672a7e99bbf97eef55e99a318e5e9ee13',
  ),
  'OCF-BOD-006': (
    bytes: 75407037,
    sha: 'ea64d145bf51650d125c64a9f4dedb1c32faaf9832e4d2e79f42fd2851eef508',
  ),
  'OCF-BOD-007': (
    bytes: 80870500,
    sha: '6d2941e2ddbf16e8dff9c86c5581b490c5c87a7bc464f53e3331a899698005c8',
  ),
  'OCF-BOD-008': (
    bytes: 80960220,
    sha: '165ec24a7135d20202c178e15fee332120b9c2de54229c3a88969949936f2276',
  ),
  'OCF-BOD-009': (
    bytes: 84455406,
    sha: '2aab80740efca82e0f331110fb1e2e4d5f3991f0c8d8d671b7f3b784a2dc9d20',
  ),
  'OCF-BOD-010': (
    bytes: 87792902,
    sha: '73a325299833198ab094b74bb1c87d9abe4453d48157f23d61773320ca9cf3f3',
  ),
  'OCF-BOD-011': (
    bytes: 83514781,
    sha: 'f310c339444d1e9fdd8ea045678181d495a45b8585b1d82de96243c401b60755',
  ),
  'OCF-BOD-012': (
    bytes: 87985676,
    sha: '2907f8f9983392039d22fe4836a737a296a1bc0966c8d579133c4dd54a93ebaf',
  ),
  'OCF-BOD-013': (
    bytes: 83461492,
    sha: '2c5a3a3e6a3c80efdcaae4e3a95aa543ff553f48a96d2620c45e02fd92a251fc',
  ),
  'OCF-BOD-014': (
    bytes: 88039999,
    sha: '48277e69e1fea9bb3e2412425df755a42b15d7db4424a9379077c21cdaf33f4f',
  ),
  'OCF-BOD-015': (
    bytes: 86098464,
    sha: '965e8533d16d87c05bc7f1bccb3f300c30e120da71289042941ed09ce10bf18d',
  ),
  'OCF-COG-001': (
    bytes: 86671097,
    sha: 'd3f9a55fb474c2ba2d7f8011313dd7feb5b51643e94fc681b7f8ed9c92c6ad98',
  ),
  'OCF-COG-002': (
    bytes: 84225439,
    sha: '12bf092b4f52aae921b03febfc7ba826d167e3596eae3dea02cc63616193d38e',
  ),
  'OCF-COG-003': (
    bytes: 80700432,
    sha: '16fbe5786c736bc206a12ed42a823844e8f350fa2b80c3d6e6778ddb421f5ab3',
  ),
  'OCF-COG-004': (
    bytes: 78462366,
    sha: 'b0c9c1fdfb68d8ecc97927d3cd8171e52cdc7eae9c58de914ca3b9ea0cffa969',
  ),
  'OCF-COG-005': (
    bytes: 83227734,
    sha: '8b31fb225655594ac7958627abf20bee832bb48fbe14831e4058d4602ece6883',
  ),
  'OCF-COG-006': (
    bytes: 73939034,
    sha: 'df2a9aeef78a01508c1d403b2f83c55d915ab55e15b1f3926dc0900cd7451af0',
  ),
  'OCF-COG-007': (
    bytes: 80676431,
    sha: 'daa2f44f1654a433281f4acc45542466d6e869149970a533ba5369b77a8b983c',
  ),
  'OCF-COM-001': (
    bytes: 82656283,
    sha: '32fc9dc51c98c373819154ca63557d1ea5045386ab6b902439523384eb74a46a',
  ),
  'OCF-EMG-001': (
    bytes: 90038839,
    sha: 'bea588556d07a5b1a284b6377de60e57867175444a70987ed2c23fc182395897',
  ),
  'OCF-EMG-002': (
    bytes: 91620206,
    sha: 'd04f232affaf7f9d896ecb35b060b5a7b555082037ed7788807a16b6eff448da',
  ),
  'OCF-EMO-001': (
    bytes: 75645701,
    sha: '5a4cb25ccb832ac46c29747138d3642e380216484534f0dda99b81858fb640e3',
  ),
  'OCF-EMO-002': (
    bytes: 83093030,
    sha: '60f4d3dc7033c86f07b0a8f5f7f1ca582f667e34a6f8ad40b0026dd2a7a86d81',
  ),
  'OCF-EMO-003': (
    bytes: 91555848,
    sha: 'bd200dfc61d38856272c5cdc6991afa3cabdf44f85a5cc0d84cefb5b759d6a9b',
  ),
  'OCF-EXP-001': (
    bytes: 91916418,
    sha: 'f4b0f2c38ea76684fe316935995920c6043253c2fba02a8fd4e6e592a9adbe91',
  ),
  'OCF-EXP-002': (
    bytes: 100759919,
    sha: '24164b4dac5d0bedf66ebe0ee817df20079ab799a24d669bac64caa0b3554979',
  ),
  'OCF-EXP-003': (
    bytes: 86499941,
    sha: '74e9062a4e9cda13fa1b34607f5d1f8f3af7060acb3392dcecf086888f6a14be',
  ),
  'OCF-EXP-005': (
    bytes: 86218308,
    sha: '38df8e54dca101cd092a155de169c86a04387da1f1ea863a400d1a31a091238d',
  ),
  'OCF-EXP-006': (
    bytes: 84724229,
    sha: '78f10ab9eec2c5797103f64216ff7e5db7f6f07b9bb33aa93e396f38c6e1ff11',
  ),
  'OCF-EXP-007': (
    bytes: 101838307,
    sha: '40b31fb003354e375e7bdd5732d4ccfc14711f2c293a4722861c9840255ed655',
  ),
  'OCF-FND-001': (
    bytes: 89811714,
    sha: '413a958e494a601e4e3a7602cb875c7fdf79d4cf06b7ada1a97aae060e499da6',
  ),
  'OCF-FND-002': (
    bytes: 73294958,
    sha: '41eb40925f964d9ae75065c9b58cb579b9f283852918a6fb810a3cff18d140ff',
  ),
  'OCF-FND-003': (
    bytes: 76426522,
    sha: '5fe2e2570d96e16656a414a8beb83cb8c8f0c209e4677820169b07219c6b7606',
  ),
  'OCF-FND-004': (
    bytes: 75254488,
    sha: 'ee40e9c63155237469b9526bcddd177e49df34d3787acd7ca37bc48b13ff58da',
  ),
  'OCF-FND-005': (
    bytes: 76321439,
    sha: 'f4f53b94cb70b9c5c3f3bf3cc3d1d15527ab2982cad093a3becf3e4983f9d891',
  ),
  'OCF-FND-006': (
    bytes: 73768773,
    sha: 'd4d0c050ecb08078f13c6070f4e3f8c4a0f3b26756320c2311d6fe82f6697b20',
  ),
  'OCF-LIF-001': (
    bytes: 75781731,
    sha: '6663c58dc1bd46459205505beef99abfdfc8bdd13a3865b55a5b7824ec1043f7',
  ),
  'OCF-PRF-001': (
    bytes: 79182045,
    sha: '152b5934eb2a6af8cb1a3ed0754930276fce934c78de6785d49332b0deddac44',
  ),
  'OCF-PRF-002': (
    bytes: 77746185,
    sha: '7c40e91350ec21fdb44b6f2770913574c1ca8dc40651be629894ffb8f8098714',
  ),
  'OCF-PRF-003': (
    bytes: 79610780,
    sha: 'a788d1c945c34f8ed722aa0c689a1a6cb30758851e844f35faa5919454813808',
  ),
  'OCF-PRF-004': (
    bytes: 76123515,
    sha: '3c050473ec36b6196b1dd6e724d43aecd64879a40fcc8873a322281d622a84f6',
  ),
  'OCF-PRF-005': (
    bytes: 82640853,
    sha: '6f3af141bba80a2b65557f695b43356b2e4940ea2fe9fc5c3e551b1195ad5486',
  ),
  'OCF-PRF-006': (
    bytes: 78185153,
    sha: '6d62f3652bab81c37329cd62d9f45fe23db06b85a73fc152bfddea9f722ab0f4',
  ),
  'OCF-SEN-001': (
    bytes: 83856173,
    sha: '1a8b0756931dd576a992a4795fe72ab095f9c1a15b3d202ea5fd4132cccf41c0',
  ),
  'OCF-SEN-002': (
    bytes: 83743139,
    sha: '58b37cba84616bb821107dcdf3249518d404b094116c1f216ed41c6043c03149',
  ),
  'OCF-SEN-003': (
    bytes: 84271204,
    sha: '9400fc29356d72be88b9000afba9f110ce2e7f54799f2e27bca58b6c74665df7',
  ),
  'OCF-SEN-004': (
    bytes: 85398033,
    sha: 'a452d8462c215ba8f930ebcaeda47e3f8f75c51b7b48ac3f784a7b92e888f61f',
  ),
  'OCF-SEN-005': (
    bytes: 87050615,
    sha: '2c486f7534e0e7478ada507eca611ee7d9b5bb194c94566455227a7e43b56737',
  ),
  'OCF-SLP-001': (
    bytes: 81473599,
    sha: 'b74ab2fd2f9181bd3913b9ca61f9cc6b1c665537fd024f5b37c2248cf0a321ee',
  ),
  'OCF-SLP-002': (
    bytes: 76212497,
    sha: '82c15e25d495f47578a8fdb777338df0802c24240476892497ddf518253e7b11',
  ),
  'OCF-SLP-003': (
    bytes: 79992347,
    sha: 'b9efbe54c0dfd770ac980f23ff82fe169c774865a0a758e4f2b83066ba23e5e9',
  ),
  'OCF-SLP-004': (
    bytes: 81636001,
    sha: '063ae30dfb05b3b1ffd821671c84ec286ed8add1ae28c729b71b9def7f1c4445',
  ),
  'OCF-SLP-005': (
    bytes: 81739661,
    sha: '26d49b43ee19b38ebc15e88a0bcdd142c0739de51785aa396902fe9d198fb107',
  ),
  'OCF-SLP-006': (
    bytes: 77300880,
    sha: '5966d4aee63608f82e1f1e797aa86aecbf56903025258a76418bacf040efeb55',
  ),
};
