# OCF Sources privacy audit and review-note addendum — DRAFT, not submitted

Scope: optional native MEGA Sources on Android, iOS/iPadOS, Mac, desktop and
TV after each platform is genuinely qualified. Existing Store metadata is not
changed by this draft. OCF Sources adds no account, advertising, payment or
user content upload. Local audio, titles, roles, focus attributes, sessions and
recordings stay in the selected device/backup/export workflow. Opening the
Sources page and reviewing/saving a link performs no remote request. Browse,
refresh and selected download are explicit user actions.

## Evidence and unresolved issues

- Pinned official SDK c9b4bb1648595a27a566f0854694332bca58dd78. Dedicated
  read-only public folder login, exact selected-file transfer, private ephemeral
  SDK index. OCF invokes no account mutation, ads or analytics methods.
  Supported console logging off, FATAL minimum, JSON logging NONE with getter
  check, detailed networking/sync logs off.
- SDK src/megaclient.cpp MegaClient::sendevent can still queue internal
  error/diagnostic CommandSendEvent (src/commands.cpp, command "log").
  No supported global server-event disable was found in pinned public API.
  The SDK also has server-controlled JourneyID behavior: MegaClient::readmiscflags
  can set JourneyID, and trackJourneyId() can append a pseudonymous j parameter
  to API requests (src/megaclient.cpp). A new private SDK index is allocated per
  folder connection and removed after close; actual guest network traffic and
  provider-side retention/linkage of this identifier are not yet verified.
  setCookieSettings writes a logged-in account attribute, not an appropriate
  guest diagnostics switch. Read-only Apple build excludes optional incompatible
  WebSocket upload mode. The prior upstream SPM route was tested and failed
  on ICU C++ public headers; the reviewed replacement uses the same official
  SDK revision and pinned vcpkg public dependencies (including ICU static),
  with only an exact public Apple framework build adaptation. SDK and
  generated linked dependency notices are hashed per actual package target.
- MEGA's privacy policy (https://mega.io/privacy; official alternate
  https://megalink.nz/zh-hant/privacy) says its service may retain IP/port,
  API/link activity timing, device/OS information and inferred country.
  OCF has no receiving server for these requests. Do not claim no data is
  collected by any party. Apple's third-party collection guidance:
  https://developer.apple.com/app-store/app-privacy-details/
- Before feature submission: actual binary and manifest evidence, network
  report using an authorized synthetic share (not a user's folder/audio),
  MEGA guest-route data use/retention and whether it sends persistent device
  IDs/diagnostic events. Potential Apple categories: coarse location (IP
  inference), usage/product interaction (API/link activity), other diagnostics
  (error events), device ID or other usage identifier if the actual guest route retains such identifier (including server JourneyID). Confirm
  linkage and purposes; don't copy full account-based MEGA app declarations.
  Technical data for service operation/security is not necessarily Apple's
  advertising tracking, but verify provider practice before asserting it.
- Existing Apple manifest declares FileTimestamp C617.1 and 3B52.1, DiskSpace
  E174.1 and SystemBootTime 35F9.1. Private source filesystem metadata,
  observable low-space behavior and elapsed-time operations match intended
  purposes. Package audit reports actual symbol hints and manifest bytes.
  TV-only authenticated UserDefaults uses app-private defaults reason CA92.1;
  iOS/mac do not compile TV defaults backend. Current empty collected-data
  declaration is not assumed valid for the enabled MEGA feature. Review actual
  App Privacy and privacy manifest declarations before submitting.

## Localized privacy policy addendum (draft for source-capable platforms)

**English.** Optional audio Sources: reviewing and saving MEGA folder links
happens on your device, with access details protected locally. When you choose
to browse, refresh or download, OCF connects directly to MEGA using its
official read-only folder SDK. Browsing obtains folder metadata, not audio;
only your selected file is downloaded. MEGA may retain technical connection
and usage metadata under its privacy policy (https://mega.io/privacy). OCF
has no account or remote collection service for these links or your recordings.
Local bookmarks and portable backups are encrypted; session exports omit
private folder credentials. You can remove saved Sources.

**Español.** Fuentes de audio opcionales: la revisión y el guardado de enlaces
de carpetas MEGA se realizan en tu dispositivo, con los datos de acceso
protegidos localmente. Al explorar, actualizar o descargar, OCF se conecta
directamente a MEGA mediante su SDK oficial de carpetas de solo lectura.
La navegación obtiene metadatos de carpetas, no audio; solo se descarga
el archivo seleccionado. MEGA puede conservar metadatos técnicos de conexión
y uso conforme a su política de privacidad (https://mega.io/privacy).
OCF no tiene una cuenta ni un servicio remoto de recopilación de estos
enlaces ni de tus grabaciones. Los marcadores locales y las copias de
seguridad portátiles están cifrados; las exportaciones de sesiones no incluyen
las credenciales privadas de las carpetas. Puedes eliminar las fuentes guardadas.

**Português (Brasil).** Fontes de áudio opcionais: a revisão e o salvamento
dos links de pastas MEGA ocorrem no seu dispositivo, com os dados de acesso
protegidos localmente. Ao navegar, atualizar ou baixar, o OCF se conecta
diretamente ao MEGA pelo SDK oficial de pastas somente para leitura.
A navegação obtém metadados das pastas, não áudio; apenas o arquivo escolhido
é baixado. O MEGA pode conservar metadados técnicos de conexão e uso conforme
sua política de privacidade (https://mega.io/privacy). O OCF não tem uma conta
nem um serviço remoto de coleta desses links ou de suas gravações.
Marcadores locais e backups portáteis são criptografados; as exportações
de sessões não incluem credenciais privadas das pastas. Você pode remover
as fontes salvas.

**Français.** Sources audio facultatives : la vérification et l’enregistrement
des liens de dossiers MEGA se font sur votre appareil, avec les données
d’accès protégées localement. Lorsque vous parcourez, actualisez ou téléchargez,
OCF se connecte directement à MEGA via son SDK officiel de dossiers en
lecture seule. La navigation récupère les métadonnées des dossiers, pas
l’audio ; seul le fichier choisi est téléchargé. MEGA peut conserver des
métadonnées techniques de connexion et d’utilisation conformément à sa
politique de confidentialité (https://mega.io/privacy). OCF ne propose
aucun compte ni service distant de collecte de ces liens ou de vos
enregistrements. Les favoris Sources locaux et les sauvegardes portables
sont chiffrés ; les exportations de sessions omettent les identifiants
privés des dossiers. Vous pouvez supprimer les sources enregistrées.

**简体中文。** 可选音频来源：MEGA 文件夹链接的检查和保存均在您的设备上完成，
访问凭据在本地受到保护。当您选择浏览、刷新或下载时，OCF 通过 MEGA 官方只读
文件夹 SDK 直接连接 MEGA。浏览仅获取文件夹元数据，不下载音频；只有您选中的
文件才会下载。MEGA 可能根据其隐私政策（https://mega.io/privacy）保留技术连接
和使用元数据。OCF 不提供用于收集这些链接或您的录音的账户或远程服务。本地书签
和可移植备份经过加密；会话导出不包含私有文件夹凭据。您可以移除保存的来源。

## Apple App Review Notes addendum (draft)

OCF is free, local-first, and requires no OCF or MEGA account for ordinary
listening, custom sessions, recording or guest folder browsing. Sources is
optional: users paste and review their own MEGA folder link; nothing is
opened until Browse. Folder listings are metadata-only; only an explicitly
selected file is downloaded to private local staging, then previewed, used
or saved to Library. Users may edit local role, Focus level, title and trim
an eligible source. Removing a bookmark removes access from the app; saved
local audio is managed separately. No OCF server receives links or audio.
MEGA is the external user-selected folder provider and may retain connection
and API usage metadata under its privacy policy; guest-route technical
metadata and App Privacy classifications are being verified before feature
submission. Core local features work without MEGA. The feature adds no
payments or advertising. No private user link is required for basic app
review; an authorized project-owned synthetic folder may be supplied for
a requested native transfer demonstration once available. Do not submit
until actual target build, transfer and privacy evidence have been checked.
