// SPDX-License-Identifier: Apache-2.0
/// Inform before user-initiated provider access, without adding a second
/// confirmation. Never imply that external technical metadata stays local.
String sourcePrivacyNotice(String languageCode) => const {
  'en': 'Browsing or downloading connects directly to MEGA. MEGA may retain technical connection and usage information under its privacy policy (mega.io/privacy).',
  'es': 'Al explorar o descargar, la app se conecta directamente con MEGA. MEGA puede conservar información técnica de conexión y uso conforme a su política de privacidad (mega.io/privacy).',
  'pt': 'Ao navegar ou baixar, o aplicativo se conecta diretamente ao MEGA. O MEGA pode conservar informações técnicas de conexão e uso conforme sua política de privacidade (mega.io/privacy).',
  'fr': 'Parcourir ou télécharger entraîne une connexion directe à MEGA. MEGA peut conserver des informations techniques de connexion et d’utilisation conformément à sa politique de confidentialité (mega.io/privacy).',
  'zh': '浏览或下载会直接连接 MEGA。根据其隐私政策（mega.io/privacy），MEGA 可能保留技术连接和使用信息。',
}[languageCode] ?? 'Browsing or downloading connects directly to MEGA. MEGA may retain technical connection and usage information under its privacy policy (mega.io/privacy).';
