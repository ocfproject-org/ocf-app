// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get tabPlay => '播放';

  @override
  String get tabLibrary => '媒体库';

  @override
  String get tabCreate => '创建';

  @override
  String get tabSettings => '设置';

  @override
  String get listenHeading => '收听';

  @override
  String get listenDescription => '浏览官方录音、打开收藏，或使用自己的音频开始快速播放。';

  @override
  String get checkStereo => '检查左右声道';

  @override
  String get hideStereoTip => '隐藏立体声提示';

  @override
  String get browseOfficial => '浏览官方录音';

  @override
  String get playTabPaths => '在媒体库中使用自己添加的音频，或在创建中制作自定义会话。';

  @override
  String get personalPractice => '个人练习';

  @override
  String get affirmations => '肯定语';

  @override
  String get myMorning => '我的早晨';

  @override
  String get newToOcf => '初次使用 OCF？';

  @override
  String get quickTourDescription => '了解如何收听、创建和更改设置。';

  @override
  String get takeQuickTour => '查看快速导览';

  @override
  String get dismiss => '关闭';

  @override
  String get realityChecks => '现实检验';

  @override
  String get addAudio => '添加 WAV、FLAC、MP3 或 M4A';

  @override
  String get trimAudio => '打开音频进行裁剪';

  @override
  String get addSyntheticReference => '添加合成立体声参考信号';

  @override
  String get officialAudio => 'OCF 官方音频';

  @override
  String get templateRecordings => '模板录音';

  @override
  String get libraryEmpty => '导入或录制的音频会显示在这里。';

  @override
  String get createDescription =>
      '创建混音、时间线、可编辑的 Focus 旅程或自定义 OCF 功能。打开已保存的会话或录制自己的音频。';

  @override
  String get customMix => '自定义混音';

  @override
  String get buildMix => '制作自定义混音';

  @override
  String get buildTimeline => '制作会话时间线';

  @override
  String get playLocal => '播放本地音频或背景声音';

  @override
  String get buildPersonalFunction => '制作个人功能';

  @override
  String get acceptedTakesTitle => '管理已采纳的录音';

  @override
  String get acceptedTakesHelp =>
      '解除录音关联后，该提示将不再重复使用这段录音。录音仍保留在媒体库中，已使用它的会话不受影响。';

  @override
  String get acceptedTakesEmpty => '没有可管理的已采纳录音。';

  @override
  String get acceptedTakeUnavailable => '录音不可用';

  @override
  String acceptedTakePrompt(String prompt, String locale) {
    return '提示：$prompt · $locale';
  }

  @override
  String get acceptedTakeWording => '显示已录制的措辞';

  @override
  String get acceptedTakeUnassign => '解除录音关联';

  @override
  String get acceptedTakeUnassignTitle => '解除这段录音的关联？';

  @override
  String acceptedTakeUnassignConfirm(
    String title,
    String prompt,
    String locale,
  ) {
    return '不再将“$title”用于 $prompt 提示（$locale）？录音和现有会话仍会保留。';
  }

  @override
  String get acceptedTakeUnassigned => '已解除录音关联。录音和会话均未更改。';

  @override
  String get acceptedTakeUnassignFailed => '无法解除这段录音的关联。请检查当前关联后重试。';

  @override
  String get acceptedTakeCancel => '取消';

  @override
  String get acceptedTakeRetry => '重新加载已采纳的录音';

  @override
  String get sharedVoice => '设置共享语音';

  @override
  String get recordClip => '录制语音片段';

  @override
  String get importExportSession => '导入或导出会话';

  @override
  String get openQuickTour => '打开快速导览';

  @override
  String get listeningHelp => '收听帮助';

  @override
  String get appearance => '外观';

  @override
  String get appTheme => '应用主题';

  @override
  String get systemTheme => '跟随系统';

  @override
  String get lightTheme => '浅色';

  @override
  String get darkTheme => '深色';

  @override
  String get themeDescription => '跟随系统采用设备的浅色或深色设置。';

  @override
  String get stereoCheck => '立体声检查';

  @override
  String get practiceReminders => '练习提醒';

  @override
  String get importWebsiteBackup => '导入网站备份';

  @override
  String get backupRestore => '应用备份和恢复';

  @override
  String get manageStorage => '管理本地存储';

  @override
  String get openSessionPortability => '打开会话导入和导出';

  @override
  String get licenses => '开源许可证';

  @override
  String get nowPlaying => '正在播放';

  @override
  String get backToBrowsing => '返回浏览';

  @override
  String get preparingPlayback => '正在准备播放';

  @override
  String get playing => '正在播放';

  @override
  String get paused => '已暂停';

  @override
  String get stopped => '已停止';

  @override
  String get timerEnded => '计时结束';

  @override
  String get decodeFailed => '播放已停止。无法解码某个音频源。';

  @override
  String get localPlayback => '本地播放';

  @override
  String get localPlaybackIntro => '本地音频、立体声噪声、雨声和海浪声。不需要账户或网络连接。';

  @override
  String get importingAudio => '正在导入音频…';

  @override
  String get sessionsPortability => '会话和移植';

  @override
  String get mixLayers => '混合多个声音层';

  @override
  String get saveMix => '将混音保存为命名会话';

  @override
  String get repeatRecording => '循环整段录音';

  @override
  String get fadeSleep => '计时结束前淡出';

  @override
  String get stop => '停止';

  @override
  String get cancel => '取消';

  @override
  String get languageLabel => '应用语言';

  @override
  String get systemLanguage => '跟随设备';

  @override
  String get languageHelp => '更改应用菜单和已翻译的控件。录音语言和提示词不变。';

  @override
  String get regularLanguageHelp =>
      '西班牙语、巴西葡萄牙语、法语和简体中文包含供个人练习使用的暂定翻译文字和提示词。官方录音保持原始语言。在支持本地化通知的 Android 版本中，内置播放和提醒消息跟随应用语言，必要时使用英语。自己的文字不变。使用西班牙语、巴西葡萄牙语、法语或简体中文时，可从功能指南索引、已翻译的指南或脚本以及收听帮助中报告翻译问题。不会自动发送任何内容。';

  @override
  String get languageLoadError => '无法读取已保存的应用语言。';

  @override
  String get languageSaveError => '无法保存应用语言。请重试。';

  @override
  String get couldNotSavePreference => '无法保存该偏好设置。请重试。';

  @override
  String backToDestination(String destination) {
    return '返回$destination';
  }

  @override
  String savedTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 段已保存录音',
      one: '1 段已保存录音',
    );
    return '$_temp0';
  }

  @override
  String get guideIndexTitle => '功能指南';

  @override
  String get guideIndexButton => '功能指南和功能链';

  @override
  String get guideHowTo => '如何使用此功能';

  @override
  String get guideStackCue => '选定的组合提示词';

  @override
  String get guidePrimaryCue => '主要启动指令';

  @override
  String get guideSecondaryCue => '次要指令';

  @override
  String get guideStepsPending => '此指令尚未发布启动步骤。';

  @override
  String get guideStepsAbsent => '尚未规定启动步骤。请勿根据提示词推断操作流程。';

  @override
  String get guideDuration => '用法和时长';

  @override
  String get guideAphantasia => '适合心盲症人士的提示';

  @override
  String get guidePreparationTitle => '准备学习';

  @override
  String get guidePreparationFirst => '先进行准备';

  @override
  String get guideOpenPreparation => '打开准备学习';

  @override
  String get guidePrior => '可选的前置练习';

  @override
  String get guideEnergyPrior => '如果已经掌握，可在练习能量球时使用。也可以单独学习能量球。';

  @override
  String get guideRelated => '探索相关练习';

  @override
  String get guideNoRelated => '未列出相关练习。可以独立选择本练习。';

  @override
  String get guideRelatedOptional => '这些链接只是可选的单向建议，并非必备条件。';

  @override
  String get guideChains => '功能链';

  @override
  String get guideChainDescription => '可选的练习顺序。可以使用整个功能链，也可以选择单项练习。不会自动播放。';

  @override
  String get guideHistory => '功能变更历史';

  @override
  String guideHistoryNotes(String revision) {
    return '截至 $revision，最多显示五次规范文件源修订。不包括更早的变更或共享文件的变更，也不表示有新录音发布。';
  }

  @override
  String get guideNoHistory => '此修订版本没有可用的源修订记录。';

  @override
  String get guideOpenRecordings => '打开可用录音';

  @override
  String get guideNoRecordings => '此应用的目录中未列出已发布的录音。';

  @override
  String get guideAll => '全部功能指南';

  @override
  String get guideEnglishProse => '部分指南详情目前为英语。';

  @override
  String get guideEnglishOnly => '此功能指南尚未翻译，现以英语显示。';

  @override
  String guideNumberedEntry(int index, String title) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return '$indexString. $title';
  }

  @override
  String get browseHelp => '从列表播放最新录音，或打开会话以查看旧版和智能播放选项。保存离线副本以便稍后收听。';

  @override
  String get browseRetryFormat => '重试读取音频格式偏好设置';

  @override
  String get browseCatalogOpening => '正在打开官方目录';

  @override
  String get browseCatalogLoad => '加载官方目录';

  @override
  String get browseCatalogRefresh => '刷新目录';

  @override
  String get browseEditionDownload => '离线版本';

  @override
  String get browseExternalPreparationLearned => '官方 Human Plus 准备练习已标记为掌握';

  @override
  String get browseSearch => '搜索会话';

  @override
  String get browseFilter => '筛选会话';

  @override
  String get browseSurprise => '随机推荐';

  @override
  String get browseLearnedDescription => '显示每个会话最新的已标记版本。';

  @override
  String get browseUnlearnedDescription => '显示最新版本尚未标记为掌握的会话。';

  @override
  String get browseNoMatches => '没有符合搜索和筛选条件的会话。';

  @override
  String browseCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString 个会话',
      one: '1 个会话',
    );
    return '$_temp0';
  }

  @override
  String get browseBack => '返回会话列表';

  @override
  String browsePlayLatest(String title) {
    return '播放最新版 $title';
  }

  @override
  String browsePlayEdition(String title, String edition) {
    return '播放 $title，第 $edition 版';
  }

  @override
  String get browseAll => '全部会话';

  @override
  String get browseUnlearned => '未掌握';

  @override
  String get browseLearned => '已掌握';

  @override
  String get browseTodo => '待完成';

  @override
  String get browseFavorites => '收藏';

  @override
  String get browseNoListens => '尚未完整收听';

  @override
  String get browseListenedOnce => '已完整收听一次';

  @override
  String get browseListenedAgain => '已完整收听至少两次';

  @override
  String get detailCuesAndPractice => '提示词和练习方式';

  @override
  String get detailCues => '提示词';

  @override
  String get detailEditionLabel => '录音版本';

  @override
  String detailEditionIdentity(String edition, String locale, String voice) {
    return '第 $edition 版 · $locale · $voice';
  }

  @override
  String get detailReadingFormat => '正在读取首选音频格式…';

  @override
  String detailOriginal(String format, double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return '原始录音 · $format · $sizeString MB';
  }

  @override
  String detailFormatUnavailable(String format) {
    return '此录音没有 $format 格式。可以在下方选择其他已发布的格式。';
  }

  @override
  String detailSource(String revision) {
    return '源修订版本 $revision';
  }

  @override
  String get detailPlayOffline => '播放离线录音';

  @override
  String detailWillFetch(String format) {
    return '如果未提前保存离线副本，播放时将获取 $format。';
  }

  @override
  String detailPlaySavedFormat(String format) {
    return '改为播放已保存的 $format';
  }

  @override
  String detailPlayPublishedFormat(String format) {
    return '改为播放已发布的 $format';
  }

  @override
  String detailReadTranscript(String edition) {
    return '阅读文字稿 · 第 $edition 版';
  }

  @override
  String get detailNoTranscript => '应用中未列出此录音经验证的文字稿。';

  @override
  String get detailReleaseNotes => '录音发布说明';

  @override
  String detailReleaseScope(String release) {
    return '音频版本：$release。这些说明适用于整个版本，不一定涉及此功能。';
  }

  @override
  String get detailNoReleaseNotes => '应用中没有此版本的音频发布说明。';

  @override
  String detailSavedFormats(String formats) {
    return '已保存在此设备上：$formats。';
  }

  @override
  String get detailFavorite => '收藏';

  @override
  String get detailImportedLearned => '此版本在导入的媒体库中已标记为掌握。';

  @override
  String get detailClearPersonalLearned => '清除个人功能的掌握标记';

  @override
  String get detailClearPersonalLearnedTitle => '清除此个人功能的掌握标记？';

  @override
  String detailClearPersonalLearnedConfirm(String title) {
    return '移除“$title”的个人功能掌握标记？其他掌握标记、收听历史、录音和会话均会保留。';
  }

  @override
  String get detailClearPersonalLearnedCancel => '取消';

  @override
  String get detailUnmarkLearned => '取消此版本的掌握标记';

  @override
  String get detailMarkLearned => '将此版本标记为掌握';

  @override
  String get detailPlaybackActive => '请停止当前会话后再启动其他会话。';

  @override
  String get detailEditableCopy => '制作可编辑副本';

  @override
  String get detailSmartSettings => '智能播放设置';

  @override
  String get detailCopyToFolder => '将录音复制到文件夹';

  @override
  String get detailKeepOffline => '保存离线副本';

  @override
  String detailVerifyFormat(String format) {
    return '验证或重新下载 $format';
  }

  @override
  String detailKeepFormat(String format) {
    return '将 $format 保存为离线副本';
  }

  @override
  String detailKeepAlternate(String format) {
    return '改为保存 $format 的离线副本';
  }

  @override
  String get detailProgress => '官方下载进度';

  @override
  String get transcriptTitle => '录音文字稿';

  @override
  String get transcriptFailed => '无法加载与此版本对应的经验证文字稿。请检查连接后重试。不会以其他版本替代。';

  @override
  String get transcriptRetry => '重试加载文字稿';

  @override
  String get transcriptProgress => '正在加载与版本匹配的文字稿';

  @override
  String get detailCopyTitle => '复制录音';

  @override
  String get detailCopyIntro => '选择此次复制的格式。音频偏好设置不会改变。';

  @override
  String get detailCopyFormat => '复制格式';

  @override
  String detailCopyNotPublished(String format) {
    return '此录音没有已发布的 $format。';
  }

  @override
  String detailCopyDownloadFirst(String format) {
    return '下载并保存原始 $format 以供离线收听，然后选择复制位置。';
  }

  @override
  String detailCopyWithoutConversion(String format) {
    return '直接复制原始 $format，不进行转换。';
  }

  @override
  String get detailCopyChooseFolder => '选择文件夹';

  @override
  String get detailCopyDownloadAndCopy => '下载并复制';

  @override
  String get offlineEditionTitle => '下载离线版本';

  @override
  String get offlineEditionMissing => '加载官方目录后选择录音版本。';

  @override
  String get offlineEditionAndroidIntro =>
      '下载此版本时可以切换应用。如果 Android 停止该应用或网络连接断开，请重新打开 OCF，以相同版本和格式继续下载。已验证的录音无需联网即可播放。';

  @override
  String get offlineEditionBackgroundUnavailable =>
      'Android 无法保持下载运行。请重新打开 OCF 并继续下载；已下载的数据会保留。';

  @override
  String get offlineEditionIntro =>
      '选择一个版本保存到 OCF。下载期间请保持应用开启，也可以暂停后继续。验证完成后可离线播放其中的录音。';

  @override
  String get offlineEditionSelector => '录音版本';

  @override
  String get offlineEditionFormat => '原始录音格式';

  @override
  String offlineEditionInventory(String format, int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString 段原始录音',
      one: '$countString 段原始录音',
    );
    return '$_temp0（$format）· $size';
  }

  @override
  String offlineEditionFormatUnavailable(String format) {
    return '此版本并非所有录音都有 $format。请选择其他格式下载。';
  }

  @override
  String offlineEditionExtrasSize(String size) {
    return '智能播放和文字稿 · $size';
  }

  @override
  String offlineEditionTotalSize(String size) {
    return '完整下载包大小 · $size';
  }

  @override
  String get offlineEditionTranscripts => '如已列出相应的已发布文字稿，则一并包含。';

  @override
  String get offlineEditionIncludeFocusBeds => '包含 Focus 声底以供离线定制';

  @override
  String get offlineEditionFocusBedsHelp =>
      '只需下载一次不含旁白的共享 Focus 声底，就可以在各版本的自定义会话中重复使用。关闭此选项可获得体积更小的仅播放下载包。';

  @override
  String offlineEditionFocusBedsSize(String size) {
    return 'Focus 声底 · $size（跨版本共享）';
  }

  @override
  String offlineEditionFocusBedsRemaining(String size) {
    return '还需下载 $size 的 Focus 声底。';
  }

  @override
  String get offlineEditionFocusBedsReady => 'Focus 声底已准备好，可进行离线定制。';

  @override
  String get offlineEditionAddFocusBeds => '添加 Focus 声底';

  @override
  String offlineEditionFocusBedProgress(String level) {
    return '正在保存 Focus $level 声底以供离线使用';
  }

  @override
  String get offlineEditionAddTranscripts => '添加可用文字稿';

  @override
  String get offlineEditionTranscriptsProgress => '正在保存文字稿以供离线使用';

  @override
  String get offlineEditionTranscriptsReady => '文字稿可离线使用。';

  @override
  String get offlineEditionOriginalsReady => '原始录音已下载。';

  @override
  String get offlineEditionAddSmart => '添加智能播放';

  @override
  String get offlineEditionIncludeSmart => '包含智能播放';

  @override
  String get offlineEditionSmartDownloadHelp => '仅在 OCF 中增加离线播放选择。';

  @override
  String get offlineEditionNoMp3Smart => '此版本未发布 MP3 智能播放文件。不会下载 FLAC 智能播放文件。';

  @override
  String get offlineEditionNoSmart => '此版本不支持下载智能播放内容。';

  @override
  String get offlineEditionSmartUnavailable => '此版本的经验证智能播放清单在当前构建中不可用。';

  @override
  String get offlineEditionMetered => '允许按流量计费的网络下载';

  @override
  String get offlineEditionMeteredHelp => '默认关闭。移动数据可能计入套餐流量。';

  @override
  String get offlineEditionVerified => '已下载并验证。';

  @override
  String get offlineEditionResume => '继续下载或修复此版本';

  @override
  String get offlineEditionDownload => '下载此版本';

  @override
  String get offlineEditionPause => '暂停下载';

  @override
  String offlineEditionCopy(String format) {
    return '将 $format 录音复制到文件夹';
  }

  @override
  String offlineEditionTranscriptSize(String size) {
    return '文字稿 · $size';
  }

  @override
  String get offlineEditionRemoveDownload => '移除此版本的下载内容';

  @override
  String get offlineEditionPausing => '正在暂停。已完成的文件将保留。';

  @override
  String get offlineEditionPaused => '已暂停。继续时无需重新下载已完成的文件。';

  @override
  String get offlineEditionInternet => '请连接可访问互联网的网络以继续。';

  @override
  String get offlineEditionUnmetered => '请使用不按流量计费的网络，或选择允许按流量计费的网络下载。';

  @override
  String offlineEditionSpace(String size) {
    return '可用空间不足。下载仍大约需要 $size，另需工作空间。';
  }

  @override
  String get offlineEditionCheck => '正在检查版本和可用空间…';

  @override
  String get offlineEditionConnectionChanged => '网络连接已变更。已完成的文件会保留；请在允许的网络上继续。';

  @override
  String offlineEditionReady(String version) {
    return '第 $version 版已准备好，可离线使用。';
  }

  @override
  String get offlineEditionFailed => '下载已停止。请检查连接和可用空间后继续。已完成的文件会保留。';

  @override
  String offlineEditionRemoveTitle(String version) {
    return '移除第 $version 版？';
  }

  @override
  String get offlineEditionDownloadedHeading => '已下载的版本';

  @override
  String get offlineEditionRemoveHelp =>
      '这将移除此版本在应用中的所有下载内容，包括两种录音格式以及所有智能播放文件和文字稿。单独保存的离线录音和已导出的文件夹不受影响。自定义会话、模板、语音录音、其他版本以及共享 Focus 声底仍保留在此设备上。';

  @override
  String get offlineEditionKeep => '保留';

  @override
  String get offlineEditionRemove => '移除版本';

  @override
  String get offlineEditionRemoved => '已移除版本。';

  @override
  String get offlineEditionRemoveFailed => '无法移除此版本。请停止播放或传输后重试。';

  @override
  String get offlineEditionCopyFailed => '无法复制此版本。请检查目标位置和可用空间。';

  @override
  String offlineEditionCheckingRecordings(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '正在检查第 $currentString/$totalString 段录音';
  }

  @override
  String offlineEditionTrack(int current, int total, String title) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '第 $currentString/$totalString 段录音：$title';
  }

  @override
  String get offlineEditionSmartProgress => '正在保存智能播放内容以供离线使用';

  @override
  String get offlineEditionVerifiedProgress => '版本已验证';

  @override
  String get officialStatusCheckOffline => '无法检查离线副本。';

  @override
  String get officialStatusListFailed => '无法保存列表变更。请重试。';

  @override
  String get officialStatusMissingCatalog => '没有可用的本地目录。请尝试加载官方目录。';

  @override
  String officialStatusCheckRelease(String format) {
    return '正在检查版本并开始下载 $format…';
  }

  @override
  String get officialStatusCheckCatalog => '正在检查官方目录…';

  @override
  String officialStatusDownloading(String format) {
    return '正在下载经验证的 $format…';
  }

  @override
  String officialStatusSaved(String format) {
    return '$format 已保存，可离线收听。';
  }

  @override
  String get officialStatusCatalogCheckingGuides => '目录已更新。正在检查会话指南…';

  @override
  String get officialStatusCatalogUpdated => '目录和指南已更新。未下载音频。';

  @override
  String get officialStatusGuidesCancelled => '指南刷新已取消。现有指南已保留。';

  @override
  String get officialStatusGuidesFailed => '目录已更新。无法刷新会话指南。';

  @override
  String get officialStatusCancelled => '已取消。现有离线音频已保留。';

  @override
  String get officialStatusReleaseFailed => '无法访问官方版本。已有离线音频已保留。';

  @override
  String get officialStatusReleaseInvalid => '无法验证官方版本。已有离线音频已保留。';

  @override
  String get officialStatusEditionInvalid => '无法打开离线版本。请刷新官方目录后重试。';

  @override
  String officialStatusVerifyingCopy(String format) {
    return '正在验证已保存的 $format…';
  }

  @override
  String officialStatusCopyFailed(String format) {
    return '无法复制此 $format。请检查目标位置和可用空间。';
  }

  @override
  String officialStatusCopyInvalid(String format) {
    return '无法验证已保存的 $format。请重新下载后再复制。';
  }

  @override
  String officialStatusCopyOne(String name, String folder) {
    return '已将 $name 复制到 $folder。';
  }

  @override
  String officialStatusCopyProgress(int count, int total) {
    return '正在复制录音：已验证 $count/$total';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '已将 $countString 段录音复制到 $folder。';
  }

  @override
  String officialStatusCopyPartial(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '复制停止前已复制 $countString 个文件。请检查离线文件、文件夹访问权限和可用空间。选定的文件夹中可能残留未完成的文件。';
  }

  @override
  String officialStatusPreparing(String format) {
    return '正在准备 $format…';
  }

  @override
  String officialStatusSavedInvalid(String format) {
    return '无法验证已保存的 $format。未开始下载。';
  }

  @override
  String officialStatusDownloadingTemporary(String format) {
    return '正在下载仅供本次播放的 $format…';
  }

  @override
  String get officialStatusPlaybackCancelled => '已取消播放下载。';

  @override
  String officialStatusPlaybackFailed(String format) {
    return '无法播放 $format 录音。请检查网络连接，或选择已保存的格式。';
  }

  @override
  String officialStatusPlaybackInvalid(String format) {
    return '无法验证 $format 录音。请尝试刷新目录，或选择已保存的格式。';
  }

  @override
  String get officialStatusTemplateInvalid => '无法打开此录音的可编辑副本。';

  @override
  String helpTopic(String topic) {
    return '帮助：$topic';
  }

  @override
  String get helpTitle => '收听帮助';

  @override
  String get helpBackSettings => '返回设置';

  @override
  String get helpBackArticle => '返回上一帮助页面';

  @override
  String get helpLoadFailed => '无法读取随应用附带的指南。';

  @override
  String get helpIntro => '了解如何收听、使用智能播放以及在此应用中制作会话。这些指南可离线阅读。';

  @override
  String get helpSearch => '搜索收听帮助';

  @override
  String get helpReference => 'OCF 参考资料';

  @override
  String get helpNoMatch => '没有匹配的指南章节。';

  @override
  String get helpOpenCreate => '打开创建';

  @override
  String get helpOpenOfficial => '在应用中浏览官方录音';

  @override
  String get helpOpenStereo => '打开立体声检查';

  @override
  String get helpOpenFailed => '无法打开网站。';

  @override
  String get helpWebsitePlayerNote => '此参考资料介绍网站播放器。在本应用中，从支持的录音详情中打开智能播放设置。';

  @override
  String get helpWebsiteSmartPlay => '网站智能播放参考资料';

  @override
  String get helpWebsiteOriginal => '在 OCF 网站打开原文';

  @override
  String get helpEnglishGuideNotice => '指南文字和搜索目前为英语。';

  @override
  String get helpTopicListen => '入门';

  @override
  String get helpTopicPlayer => '播放和计时器';

  @override
  String get helpTopicSmartPlay => '智能播放';

  @override
  String get helpTopicOffline => '官方录音和离线收听';

  @override
  String get helpTopicStereo => '立体声检查';

  @override
  String get helpTopicLibrary => '媒体库';

  @override
  String get helpTopicTrim => '裁剪音频';

  @override
  String get helpTopicCreate => '混音和时间线';

  @override
  String get helpTopicVoices => '录音和可重复使用的语音';

  @override
  String get helpTopicPractice => '肯定语和我的早晨';

  @override
  String get helpTopicReminders => '练习提醒';

  @override
  String get helpTopicReality => '现实检验';

  @override
  String get helpTopicSessionFiles => '会话文件和导出';

  @override
  String get helpTopicAppBackup => '应用备份和恢复';

  @override
  String get helpTopicWebsiteBackup => '网站备份导入';

  @override
  String get reminderBack => '返回上一页面';

  @override
  String get reminderRealityPage => '现实检验提醒';

  @override
  String get reminderTitle => '练习提醒';

  @override
  String get reminderRealityPath => '现实检验';

  @override
  String get reminderPath => '提醒';

  @override
  String get reminderPrivacy => '所有提醒均为可选。提醒保留在此设备上，不会在锁屏上显示个人文字。';

  @override
  String get reminderChecking => '正在检查提醒';

  @override
  String get reminderAndroidOnly => '目前仅 Android 支持发送提醒。';

  @override
  String get reminderAffirmation => '每日肯定语提醒';

  @override
  String get reminderAffirmationTime => '肯定语时间';

  @override
  String get reminderMorning => '每日“我的早晨”提醒';

  @override
  String get reminderMorningTime => '“我的早晨”时间';

  @override
  String get reminderReality => '现实检验';

  @override
  String get reminderSafeCheck => '请选择能在当前环境安全进行的检验。提醒会采用对应的说明。';

  @override
  String get reminderChooseChecks => '选择现实检验';

  @override
  String get reminderChecksPer => '每条通知的检验数量';

  @override
  String get reminderAllChecks => '所有已选检验';

  @override
  String reminderShuffle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '随机抽取 $countString 项检验';
  }

  @override
  String get reminderNotificationPreview => '通知预览';

  @override
  String get reminderNotificationExample => '通知预览（组合示例）';

  @override
  String get reminderCadence => '频率';

  @override
  String get reminderHourly => '每小时';

  @override
  String get reminderRandom => '随机时间';

  @override
  String get reminderDayStart => '检验时段开始';

  @override
  String get reminderDayEnd => '检验时段结束';

  @override
  String get reminderRandomCount => '每日随机检验次数';

  @override
  String get reminderQuietDay => '选定的白天时段之外不发送现实检验提醒。';

  @override
  String get reminderBedtime => '睡前提示音';

  @override
  String get reminderEnableBedtime => '启用睡前提示音';

  @override
  String get reminderBedtimeHelp =>
      '在自行选择的时间段内发出可选短音。OCF 不检测睡眠。Android 可能延迟或跳过提示；仍受通知音量和勿扰模式限制。';

  @override
  String get reminderBedtimeTone => '睡前提示音';

  @override
  String get reminderPreviewTone => '试听提示音';

  @override
  String get reminderPreviewPolicy => '试听采用媒体音量和当前音频输出。定时提示采用 Android 通知设置。';

  @override
  String get reminderBedtimeStart => '睡前时段开始';

  @override
  String get reminderBedtimeEnd => '睡前时段结束';

  @override
  String get reminderInterval => '间隔';

  @override
  String reminderMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString 分钟',
      one: '$countString 分钟',
    );
    return '$_temp0';
  }

  @override
  String get reminderCap => '每晚提示音最多次数';

  @override
  String get reminderPair => '搭配一项检验（可选）';

  @override
  String get reminderNoPreference => '无偏好';

  @override
  String get reminderBedtimeQuiet => '首个提示音计划在时段开始后的一个间隔发出。结束时间不再发声。';

  @override
  String get reminderDream => '梦境提醒';

  @override
  String get reminderDreamOnce => '一次性梦境提示音';

  @override
  String get reminderDreamHelp => '播放一次短音，无需循环或关闭。仍受手机音量、通知和勿扰模式设置限制。';

  @override
  String get reminderChooseDate => '选择日期和时间';

  @override
  String get reminderDreamTone => '梦境提示音';

  @override
  String get reminderPrecise => 'Android 精确闹钟设置';

  @override
  String get reminderDeliveryLate => 'Android 可能延迟发送普通提醒。';

  @override
  String get reminderRefill =>
      '每日提醒和现实检验最多提前 18 天安排。打开 OCF 会刷新提醒。Android 可能延迟发送普通提醒。';

  @override
  String get reminderSave => '保存提醒';

  @override
  String get reminderDeviceTone => '设备通知音';

  @override
  String get reminderChime => '柔和风铃音';

  @override
  String get reminderBell => '柔和铃声';

  @override
  String reminderPreviewing(String tone) {
    return '正在试听 $tone…';
  }

  @override
  String get reminderMuted => '媒体音量已静音。请调高音量，再次试听提示音。';

  @override
  String get reminderPreviewFailed => '无法播放此示例。请检查音频输出后重试。';

  @override
  String reminderClockLabel(String label, String time) {
    return '$label：$time';
  }

  @override
  String get reminderOpenFailed => '无法打开提醒设置。没有更改任何设置。';

  @override
  String get reminderBedtimeOff => '睡前提示音已关闭。其他更改需获得通知权限才能保存。';

  @override
  String get reminderRealityOff => '现实检验已保存。提醒已关闭。';

  @override
  String get reminderOff => '提醒已关闭。';

  @override
  String get reminderInexact => '已保存。除非在 Android 设置中允许精确闹钟，否则梦境提示音可能延迟。';

  @override
  String get reminderSaved => '提醒已保存。';

  @override
  String get reminderSaveFailed => '无法安排提醒。请检查通知设置后重试。';

  @override
  String get reminderAlarmSettingsFailed => '无法打开 Android 闹钟设置。';

  @override
  String get reminderClockSkipped => '由于时钟调整，该本地时间被跳过。请选择其他时间。';

  @override
  String get reminderInvalidDraft => '无法保存这些提醒设置。请检查选择后重试。';

  @override
  String get reminderUnsupported => '此构建不支持通知。';

  @override
  String get reminderDenied => '未启用通知。此前的设置保持不变。';

  @override
  String get reminderDreamFuture => '请选择未来 30 天内的梦境提醒时间。';

  @override
  String get reminderShortWindow => '请选择同一天内至少 15 分钟的检验时段。';

  @override
  String get reminderRandomFit => '请选择 1 至 12 次适合选定时段的随机检验。';

  @override
  String get reminderWindowAndCap => '请选择长于提示间隔的睡前时段，最多四次提示。';

  @override
  String get reminderCheckDialog => '提醒中的现实检验';

  @override
  String get reminderCheckDialogHelp => '至少选择一项。通知可显示全部选中检验，也可随机抽取较小的组合。';

  @override
  String reminderManageCheck(String name) {
    return '管理 $name';
  }

  @override
  String get reminderEditCheck => '编辑';

  @override
  String get reminderRemoveCheck => '移除';

  @override
  String get reminderAddCheck => '添加自定义检验';

  @override
  String get reminderCancel => '取消';

  @override
  String get reminderUseChecks => '使用已选检验';

  @override
  String reminderDateTime(String date, String time) {
    return '$date，$time';
  }

  @override
  String get realityCheckStandardLabel => '提问并观察';

  @override
  String get realityCheckStandardPrompt => '我在做梦吗？停下来，观察周围发生的事情。';

  @override
  String get realityCheckFingerThroughPalmLabel => '手指穿过手掌';

  @override
  String get realityCheckFingerThroughPalmPrompt =>
      '用一根手指轻轻按压另一只手的手掌。它是否意外穿了过去？切勿用力。';

  @override
  String get realityCheckStretchFingerLabel => '手指拉伸';

  @override
  String get realityCheckStretchFingerPrompt =>
      '轻轻拉一根手指，不要弯折或用力。它看起来是否以不可能的方式伸长了？';

  @override
  String get realityCheckPinchNoseLabel => '捏鼻呼吸';

  @override
  String get realityCheckPinchNosePrompt => '轻轻捏住鼻孔，试着用鼻子轻轻吸一次气。立即松手。空气是否仍能通过？';

  @override
  String get realityCheckReadTwiceLabel => '读两遍';

  @override
  String get realityCheckReadTwicePrompt => '读一小行文字。移开视线，再读一遍。有变化吗？';

  @override
  String get realityCheckCountFingersLabel => '数手指';

  @override
  String get realityCheckCountFingersPrompt => '看着一只手，慢慢数手指。再看一遍。有没有异常？';

  @override
  String get realityCheckCheckTimeLabel => '看两次时间';

  @override
  String get realityCheckCheckTimePrompt => '看一下时钟，移开视线，再看一次。时间或显示内容是否发生意外变化？';

  @override
  String get realityCheckSimpleMathLabel => '做简单算术';

  @override
  String get realityCheckSimpleMathPrompt => '在脑中算一道简单的加法题，再检查一遍。答案是否一致？';

  @override
  String get realityCheckMentalFlightLabel => '想象漂浮';

  @override
  String get realityCheckMentalFlightPrompt =>
      '双脚站在地面上，想象漂浮或飞行。留意发生的事情。切勿真的跳跃。';

  @override
  String get realityCheckCheckReflectionLabel => '检查倒影';

  @override
  String get realityCheckCheckReflectionPrompt => '如果附近有镜子，移开视线后再看。倒影有异常吗？';

  @override
  String get realityCheckPersonalTotemLabel => '个人图腾';

  @override
  String get realityCheckPersonalTotemPrompt =>
      '想一想自己平时用来进行现实检验的物件。它的外观或表现是否符合预期？';

  @override
  String get realityCheckTraceStepsLabel => '回顾行踪';

  @override
  String get realityCheckTraceStepsPrompt => '回想几分钟前。你刚才在做什么，又是如何来到这里的？';

  @override
  String get stereoCheckTitle => '立体声检查';

  @override
  String get stereoCheckBack => '返回立体声检查之前的页面';

  @override
  String get stereoCheckInstructions =>
      '戴上耳机，将音量设为舒适的水平。依次播放两个提示音。应仅在左侧听到左声道音，仅在右侧听到右声道音。';

  @override
  String get stereoCheckPlayLeft => '播放左声道音';

  @override
  String get stereoCheckPlayRight => '播放右声道音';

  @override
  String get stereoCheckStop => '停止检查';

  @override
  String get stereoCheckStopped => '立体声检查已停止。';

  @override
  String get stereoCheckBusy => '请停止当前会话后再检查立体声。';

  @override
  String get stereoCheckLeftSent => '已发出左声道音。应仅在左侧听到。';

  @override
  String get stereoCheckRightSent => '已发出右声道音。应仅在右侧听到。';

  @override
  String get stereoCheckNotStarted => '提示音未启动。请停止所有正在播放的音频后重试。';

  @override
  String get stereoCheckFailed => '无法播放测试音。请检查音频输出后重试。';

  @override
  String get stereoCheckTroubleshooting =>
      '如果左右两侧均能听到两个提示音，请检查是否启用了单声道音频。如果左右颠倒，请检查耳机佩戴方式。这是一项可选的离线测试。';

  @override
  String get affirmationRecorderScript => '朗读稿（可选）';

  @override
  String get affirmationRecorderNoScript => '无朗读稿';

  @override
  String get affirmationRecorderMorning => '“我的早晨”肯定语';

  @override
  String get affirmationRecorderCustom => '自定义文字';

  @override
  String get affirmationRecorderEnterScript => '录音时朗读的文字';

  @override
  String get affirmationRecorderEmptyMorning =>
      '“我的早晨”中没有可用的肯定语。请添加肯定语、选择自定义文字，或选择无朗读稿。';

  @override
  String get savedSessionsTitle => '已保存的会话';

  @override
  String get savedSessionsConfirmation => '会话已保存在创建 → 已保存的会话中。';

  @override
  String get savedSessionsEmpty => '尚未保存命名会话。';

  @override
  String get savedSessionsRetry => '无法加载已保存的会话。重试';

  @override
  String get savedSessionsPlayError => '无法播放此已保存会话。';

  @override
  String get savedSessionsTimeline => '自定义时间线';

  @override
  String get savedSessionsMix => '自定义混音';

  @override
  String get detailMoreRecordingDetails => '更多录音详情';

  @override
  String get detailQuickUse => '如何使用提示词';

  @override
  String detailRecommendedFirst(String title) {
    return '建议先练习：$title';
  }

  @override
  String get savedSessionsManage => '管理已保存的会话';

  @override
  String get savedSessionsEdit => '编辑会话';

  @override
  String get savedSessionsDelete => '删除已保存的会话';

  @override
  String savedSessionsConfirmDelete(String title) {
    return '删除“$title”？它也将从“我的早晨”中移除。媒体库音频和当前时间线不会被删除。';
  }

  @override
  String get savedSessionsProtected => '此会话没有可编辑的本地配方。';

  @override
  String get savedSessionsManageError => '无法修改此已保存会话。请重新打开已保存的会话后重试。';

  @override
  String get reminderCustomSound => '自定义声音';

  @override
  String get reminderCustomChoose => '选择声音文件';

  @override
  String get reminderCustomReplace => '替换自定义声音';

  @override
  String get reminderCustomRemove => '移除自定义声音';

  @override
  String get reminderCustomMissing => '已保存的自定义声音缺失。请选择声音并保存后使用。';

  @override
  String get reminderCustomFailed =>
      '请选择兼容的 WAV、MP3、FLAC、M4A 或 OGG 片段，时长不超过 8 秒。此前的提示音未被更改。';

  @override
  String get reminderCustomRemovePending => '保存后将移除自定义声音。在此之前，已保存的提示音保持不变。';

  @override
  String morningPinMoveEarlier(String title) {
    return '将 $title 前移';
  }

  @override
  String morningPinMoveLater(String title) {
    return '将 $title 后移';
  }

  @override
  String morningPinMoved(String title, int position) {
    return '$title 已移至位置 $position。';
  }

  @override
  String get morningPinOrderChanged => '“我的早晨”快捷方式已更改。请检查当前顺序后重试。';

  @override
  String get savedSessionsProtectedMix => '受保护的混音';

  @override
  String get savedMixEditTitle => '编辑已保存的混音';

  @override
  String get savedMixEditHelp => '更改仅适用于此已保存的混音。正在编辑的混音和媒体库中的音频保持不变。';

  @override
  String get savedMixLayerHelp => '从媒体库中为各声音层选择音频源。不会将完整录音分离成独立音轨。';

  @override
  String get savedMixName => '会话名称';

  @override
  String get savedMixNameRequired => '请输入会话名称。';

  @override
  String get savedMixTimer => '睡眠计时器（秒）';

  @override
  String get savedMixTimerHelp => '输入 0 表示不计时。最多输入 86,400 秒。';

  @override
  String get savedMixTimerInvalid => '请输入 0 至 86,400 之间的整数。';

  @override
  String get savedMixSave => '保存更改';

  @override
  String get savedMixCheckFields => '保存前检查突出显示的字段。';

  @override
  String get savedMixSaveError => '无法保存此混音。更改仍保留在这里，您可以重试。';

  @override
  String get savedSessionsImportedCopy => '已导入的副本';

  @override
  String get savedSessionsRemoveImport => '移除已导入的副本';

  @override
  String savedSessionsConfirmRemoveImport(String title) {
    return '从此设备移除“$title”的 OCF 副本？其中包含的音频和“我的早晨”快捷方式也会移除。原文件及其他副本不会更改。';
  }

  @override
  String get savedSessionsStopToRemoveImport => '请停止播放，并等待当前导入完成后再移除此副本。';

  @override
  String get savedSessionsImportInUse => '导入的音频仍在使用中';

  @override
  String savedSessionsImportInUseDetails(String title) {
    return '未移除“$title”。请先移除或替换下列项目中的音频，再重试。';
  }

  @override
  String get savedBedSwapAction => '替换此会话中的声底';

  @override
  String savedBedSwapFrom(String title) {
    return '当前声底：$title';
  }

  @override
  String savedBedSwapTo(String title) {
    return '替换为：$title';
  }

  @override
  String savedBedSwapCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '将修改 $count 个区块',
      one: '将修改 1 个区块',
      zero: '没有可一起替换的区块。',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapBlock(int number, String title) {
    return '区块 $number：$title';
  }

  @override
  String savedBedSwapLinked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个区块使用关联片段。请分别编辑以替换这些声底。',
      one: '1 个区块使用关联片段。请单独编辑以替换该声底。',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapEditBlock(int number, String title) {
    return '编辑区块 $number：$title';
  }

  @override
  String savedBedSwapVoices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个区块也将此录音用作语音，仍需要原文件。',
      one: '1 个区块也将此录音用作语音，仍需要原文件。',
    );
    return '$_temp0';
  }

  @override
  String get savedBedSwapPicker => '从媒体库选择替换声底';

  @override
  String get savedBedSwapNoBeds => '媒体库中没有其他背景声底。请先选择一个官方 Focus 声底，或导入一个声底。';

  @override
  String get savedBedSwapDoesNotFit => '此替换声底太短，无法满足这些区块中已保存的声底时序。请选择更长的声底。';

  @override
  String get savedBedSwapKeep => '语音和其他设置保持不变。不会从媒体库删除音频。';

  @override
  String get savedBedSwapApply => '替换并保存';

  @override
  String get savedBedSwapFailed => '无法替换声底。请重新打开已保存的会话后重试。';

  @override
  String get savedBedSwapSaved => '已更新保存的会话。原录音仍保留在媒体库中。';

  @override
  String get savedBedSwapStopPlayback => '请先停止播放，再替换声底。';

  @override
  String get backupFileType => 'OCF 应用备份';

  @override
  String get backupPrivateStorage => '私有备份存储不可用。';

  @override
  String get backupOperationCancelled => '备份操作已取消。';

  @override
  String get backupLocalBusy => '本地数据正忙。请完成其他更改后重试。';

  @override
  String get backupPickerFailed => '文件选择器无法完成操作。';

  @override
  String get backupSaveUnverified => '无法验证已保存的备份。请勿将其用于迁移。';

  @override
  String get backupOperationFailed => '无法完成备份操作。请检查可用存储空间后重试。';

  @override
  String get maintenanceBackupInvalid => '无法验证此备份。请检查文件后再次审核。';

  @override
  String get backupExportCopying => '正在复制备份数据';

  @override
  String get backupExportBuilding => '正在创建备份文件';

  @override
  String get backupExportVerifying => '正在验证备份文件';

  @override
  String get backupExportReviewing => '正在检查录音和会话';

  @override
  String get backupPreparing => '正在准备并验证备份';

  @override
  String get backupSaving => '正在保存并验证备份';

  @override
  String get backupSaveCancelled => '已取消保存。可以选择其他位置。';

  @override
  String backupSaved(String name) {
    return '已保存并验证 $name。';
  }

  @override
  String get backupOpening => '正在打开备份';

  @override
  String get backupOpenCancelled => '已取消打开。';

  @override
  String get backupChooseFileType => '请选择 OCF 应用备份（.ocfbackup）。';

  @override
  String get backupRestoring => '正在恢复已审核的数据';

  @override
  String get backupStopPlayback => '请在恢复应用备份前停止播放。';

  @override
  String get backupReopenAfterRestore => '备份已恢复。请重新打开 OCF 以刷新恢复的数据。';

  @override
  String backupRestoredFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '个文件',
      one: '个文件',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '段可重复使用的语音录音',
      one: '段可重复使用的语音录音',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '条媒体库记录',
      one: '条媒体库记录',
    );
    return '$count $_temp0';
  }

  @override
  String get backupRestoredNoAdditions => '恢复完成。未添加新项目。';

  @override
  String backupRestoredAdditions(String items) {
    return '恢复完成。已添加 $items。';
  }

  @override
  String get backupOpeningSavedReview => '正在打开已保存的备份审核';

  @override
  String get backupChecking => '正在检查备份';

  @override
  String get backupReviewingLocalChanges => '正在审核本地更改';

  @override
  String get backupPreparingSelected => '正在准备选定项目';

  @override
  String get backupCheckingChanges => '正在检查备份并审核更改';

  @override
  String get backupCareNote =>
      '卸载应用或在预览版和商店版之间切换前，请在应用外保留一份备份。备份可能包含个人语音片段、会话、设置和练习数据，不包含已下载的官方音频。';

  @override
  String get backupExportSection => '备份';

  @override
  String get backupRestoreSection => '从备份恢复';

  @override
  String get backupAllPortable => '全部可移植数据';

  @override
  String get backupFullScope => '全选还会包含当前混音、时间线和已导入的音频。';

  @override
  String backupSelectedCategories(String categories) {
    return '所选类别：$categories。';
  }

  @override
  String get backupSettingsScope =>
      '包含已保存的外观、智能播放和受支持的网站偏好设置。不包含应用语言、可视化器偏好设置和 Android 系统设置。';

  @override
  String backupSettingsSavedScope(String settings) {
    return '包含的设置：$settings。';
  }

  @override
  String get backupPortableAppearance => '外观';

  @override
  String get backupPortableSmartPlay => '智能播放';

  @override
  String get backupPortableWebsite => '兼容的网站偏好设置';

  @override
  String get backupPortableWelcome => '欢迎提示';

  @override
  String get backupSettingsEmpty => '未找到可包含的已保存外观或智能播放偏好设置。';

  @override
  String get backupSettingsNotSelected => '未选择外观和智能播放设置。';

  @override
  String get backupRestoreFullScope => '如果可用，则将“我的早晨”固定项目、当前混音和时间线与其他备份内容一并恢复。';

  @override
  String get atReuseVoice => '使用媒体库中的现有语音录音、导入文件，或录制新的语音。';

  @override
  String get atImportVoice => '导入语音录音';

  @override
  String get backupPrepare => '准备应用备份';

  @override
  String get backupSelectExport => '选择要备份的内容';

  @override
  String get backupOpen => '打开应用备份';

  @override
  String get backupSelectRestore => '选择要恢复的内容';

  @override
  String get backupNotifyReview => '下次备份可审核时通知';

  @override
  String get backupNotifyReviewHelp =>
      '可选。通知不会包含备份详情。如果 Android 在准备完成前停止应用，请重新打开备份后重试。';

  @override
  String get backupRecheck => '重新检查已保存的备份';

  @override
  String get backupDiscardingSavedReview => '正在丢弃已保存的备份审核';

  @override
  String get backupDiscardSavedReview => '丢弃已保存的备份审核';

  @override
  String get backupCancelPreparation => '取消准备';

  @override
  String backupReadyToSave(int sessions, int takes) {
    return '可以保存：$sessions 个会话和 $takes 段可重复使用的语音录音。';
  }

  @override
  String backupIncludedCategories(String categories) {
    return '包含的类别：$categories。';
  }

  @override
  String get backupSessionsAudio => '备份可能包含这些会话使用的录音。';

  @override
  String backupMediaNotIncluded(int count) {
    return '有 $count 个媒体引用无法包含在备份中。';
  }

  @override
  String get backupSaveAs => '将备份另存为…';

  @override
  String backupReviewName(String name) {
    return '审核：$name';
  }

  @override
  String get backupConflictHelp => '将保留现有的冲突文件和录音。仅恢复已审核的新增内容及兼容记录。';

  @override
  String backupReviewCounts(int sessions, int takes) {
    return '备份中有 $sessions 个会话 · $takes 段新的可重复使用语音录音';
  }

  @override
  String backupReviewConflicts(int groups, int takes) {
    return '保持 $groups 组冲突文件和 $takes 段冲突录音原样不变';
  }

  @override
  String backupReviewMediaNeeded(int count) {
    return '仍有 $count 个媒体引用需要其源文件。';
  }

  @override
  String backupReviewLibraryCounts(int added, int duplicates, int conflicts) {
    return '媒体库记录：新增 $added，已有 $duplicates，冲突 $conflicts。';
  }

  @override
  String get backupRestoreReviewed => '恢复已审核的数据';

  @override
  String get backupClosingReview => '正在关闭备份审核';

  @override
  String get backupDiscardReview => '丢弃备份审核';

  @override
  String get backupCategoryVoice => '可重复使用的语音录音';

  @override
  String get backupCategoryAffirmations => '肯定语和收藏';

  @override
  String get backupCategoryLearned => '掌握进度';

  @override
  String get backupCategorySessions => '已保存的会话及其音频';

  @override
  String get backupCategorySettings => '外观和智能播放设置';

  @override
  String get backupExportSelectionHelp =>
      '此次备份仅包含选定的项目。如果录音可用，即使未选择可重复使用的语音录音，已保存的会话也会包含其使用的录音。';

  @override
  String get backupRestoreSelectionHelp => '将先检查备份。现有项目会保留。确认前不会恢复任何内容。';

  @override
  String get backupPrepareSelected => '准备选定内容的备份';

  @override
  String get backupChooseFile => '选择备份文件';

  @override
  String get backupInterruptedTitle => '备份恢复已中断';

  @override
  String get backupInterruptedHelp => 'OCF 无法安全完成中断的恢复操作，因此未打开媒体库。';

  @override
  String get backupInterruptedPreserve =>
      '请勿卸载 OCF、清除应用数据或删除备份。如果应用数据位于已断开的驱动器，请重新连接后打开 OCF。如果问题持续存在，请保持数据文件夹和外部备份原样不变。';

  @override
  String get storageActionFailed => '无法完成存储操作。';

  @override
  String get storageChecking => '正在检查…';

  @override
  String storageBytes(String size) {
    return '$size B';
  }

  @override
  String storageKib(String size) {
    return '$size KiB';
  }

  @override
  String storageMib(String size) {
    return '$size MiB';
  }

  @override
  String get storageRemoveOfflineConfirm => '移除离线录音？';

  @override
  String get storageRemoveOfflineHelp =>
      '单独固定的录音将被移除。完整版本、已导出副本、自己的音频、会话及设置将保留。';

  @override
  String get storageRemoveDownloads => '移除下载内容';

  @override
  String storageFreed(String size) {
    return '已释放 $size。';
  }

  @override
  String storageFreedWithSkipped(String size, int skipped) {
    return '已释放 $size。有 $skipped 个文件无法移除。';
  }

  @override
  String get storageCopyDataConfirm => '将应用数据复制到其他文件夹？';

  @override
  String get storageCopyDataHelp =>
      '退出并重新打开应用后，OCF 将使用新文件夹。现有数据保留在原位置作为备份。新位置需要容纳所有应用数据，包括离线录音。';

  @override
  String get storageChooseParent => '选择上级文件夹';

  @override
  String get storageTitle => '本地存储';

  @override
  String get storageTemporaryOfficial => '临时官方音频';

  @override
  String get storageTemporaryHelp =>
      '清除临时播放音频和可重复使用的智能播放音频。保留目录列表、离线下载、自己的录音、会话和设置。';

  @override
  String get storagePausedFocus => '已暂停的音频下载';

  @override
  String get storageDiscardPausedFocus => '丢弃已暂停的音频下载';

  @override
  String get storageDiscardPausedFocusHelp =>
      '只丢弃未完成的单独录音、Focus 声底和智能播放音频下载。下次下载将重新开始。已完成的下载和个人录音会保留。';

  @override
  String get storageClearTemporary => '清除临时音频';

  @override
  String get storageIndividuallyOffline => '单独保存的离线录音';

  @override
  String storageEditionHelp(String tab, String catalog, String download) {
    return '若要移除或复制整个版本，请前往 $tab → $catalog → $download。';
  }

  @override
  String get storageOfflineHelp => '明确选择保存在此设备上的官方录音。';

  @override
  String get storageRemoveOffline => '移除离线下载';

  @override
  String get storageRefreshSizes => '刷新存储占用';

  @override
  String get storageExportFolder => '会话导出文件夹';

  @override
  String get storageExportUnavailable => '此文件夹不可用。另存为会使用其他位置。';

  @override
  String get storageExportHelp =>
      '会话 ZIP 和 JSON 导出的建议文件夹。保存时仍可选择其他文件夹。现有文件和应用数据不会移动。';

  @override
  String get storageAppleExportHelp =>
      '在 Apple 设备上，每次导出时在系统文件或保存对话框中选择目标位置。现有文件和应用私有数据不会移动。';

  @override
  String get storageChooseExport => '选择导出文件夹';

  @override
  String get storageResetExport => '重置导出文件夹';

  @override
  String get storageDataFolder => '应用数据文件夹';

  @override
  String get storagePreviousFolder => '原文件夹（作为备份保留）：';

  @override
  String get storagePendingFolder => '退出并重新打开 OCF，以复制应用数据并切换到：';

  @override
  String get storageCancelFolderChange => '取消文件夹变更';

  @override
  String get storageChooseDataFolder => '选择应用数据文件夹';

  @override
  String get storageAndroidPrivateHelp =>
      'Android 将应用的录音、设置和会话保存在私有应用存储中。如需移到其他位置，请导出会话。';

  @override
  String get storageCheckingSemantics => '正在检查本地存储';

  @override
  String get storageAndroidPicker => 'Android 文件选择器';

  @override
  String get storageSystemPicker => '系统文件选择器';

  @override
  String get storageStopPlaybackTransfer => '请停止播放并等待所有传输完成。';

  @override
  String get storageStopPlaybackBeforeClear => '请停止播放后再清除音频。';

  @override
  String get storagePlaybackStarted => '播放已开始；清理已停止。';

  @override
  String get storageTargetUnavailable => '选定的文件夹不可用。';

  @override
  String get storageChooseOutsideCurrent => '请选择当前应用数据文件夹之外的文件夹。';

  @override
  String get storageCancelPendingTarget => '请取消待处理的更改，再选择其他文件夹。';

  @override
  String get personalDraftTitle => '个人功能脚本预览';

  @override
  String get personalDraftNotBundled => '此语言未附带个人功能脚本预览。';

  @override
  String get personalDraftInvalid => '无法验证本地脚本预览。';

  @override
  String get personalDraftFunctionUnavailable => '此功能没有所选语言的脚本预览。';

  @override
  String personalDraftGated(String reference) {
    return '此脚本预览不可用。引用的语音提示词 $reference 尚未通过此语言的 Core 源检查。';
  }

  @override
  String get personalDraftReadFailed => '无法读取本地脚本或已保存的录音。未更改任何数据。';

  @override
  String get personalDraftReadOnly => '仅为暂定翻译文字。此预览不支持录音和播放。';

  @override
  String personalDraftSavedTake(String section) {
    return '$section · 已保存的录音';
  }

  @override
  String get libraryAudioKind => '这是什么类型的音频？';

  @override
  String get libraryRoleAmbience => '环境声';

  @override
  String get libraryRoleNarration => '旁白';

  @override
  String get libraryRoleAffirmation => '肯定语';

  @override
  String get libraryRoleSignalBed => '信号声底';

  @override
  String get libraryRoleComplete => '完整录音';

  @override
  String get libraryImportFailed => '无法导入音频。请检查文件和可用存储空间后重试。';

  @override
  String get libraryRenamed => '录音已重命名。';

  @override
  String get libraryRenameFailed => '无法重命名此录音。';

  @override
  String get libraryDeleteConfirmation => '删除此录音？';

  @override
  String libraryDeleteWarning(String title) {
    return '“$title”将从此设备的 OCF 媒体库移除。原文件和已导出副本不会更改。';
  }

  @override
  String get libraryRemoveTitle => '删除录音';

  @override
  String get libraryDeleted => '录音已删除。';

  @override
  String get libraryRemoveFailed => '无法移除录音。请重新打开媒体库后重试。';

  @override
  String get libraryReferencedSessionStale => '此已保存的会话无法再编辑。';

  @override
  String get libraryOpenSessionFailed => '无法打开已保存的会话。';

  @override
  String get libraryReadAudioFailed => '无法读取此音频文件。';

  @override
  String get libraryOpenAudioFailed => '无法打开此音频文件。';

  @override
  String get libraryOpenAudioRetry => '无法打开此音频文件。请检查格式和可用空间。';

  @override
  String get libraryStarterFailed => '无法加载入门声音。';

  @override
  String get libraryExcerptBadge => '摘录';

  @override
  String libraryRecordingOptions(String title) {
    return '$title 的选项';
  }

  @override
  String get libraryRenameMenu => '重命名…';

  @override
  String get libraryTrimMenu => '裁剪副本…';

  @override
  String get libraryDeleteMenu => '删除录音…';

  @override
  String get libraryRenameTitle => '重命名录音';

  @override
  String get libraryRecordingName => '录音名称';

  @override
  String get libraryRenameAction => '重命名';

  @override
  String get libraryAudioInUse => '音频仍在使用中';

  @override
  String libraryAudioInUseHelp(String title) {
    return '未删除“$title”。请在下列可以编辑的项目中移除或替换它。';
  }

  @override
  String get libraryEditReference => '编辑';

  @override
  String get libraryProtectedImport => '受保护的导入会话';

  @override
  String get libraryNotEditableHere => '无法在此处编辑';

  @override
  String get libraryEditBlock => '编辑区块';

  @override
  String get libraryDone => '完成';

  @override
  String libraryTimelineReference(String title, int number, String block) {
    return '当前时间线“$title”· 区块 $number：“$block”';
  }

  @override
  String libraryPresetReference(int number, String block) {
    return '已保存的构建区块 $number：“$block”';
  }

  @override
  String get libraryUseAcceptedTake => '已采纳的模板录音';

  @override
  String get libraryUseSavedMix => '已保存的混音';

  @override
  String get libraryUseOpenMix => '当前打开的混音';

  @override
  String get libraryNameLimit => '请输入不超过 120 个字符的录音名称。';

  @override
  String get libraryImportedRenameGuard => '无法重命名导入会话内部的音频。';

  @override
  String get libraryRecordingUnavailable => '选定的录音不可用。';

  @override
  String get libraryRecordingMetadataMismatch => '选定录音的元数据不匹配。';

  @override
  String get libraryChooseAudioFormat =>
      '请选择 WAV、FLAC、MP3 或 M4A 文件（Android 和 Linux 也支持 OGG）。';

  @override
  String get libraryUnsupportedEncoding =>
      '此音频已损坏，或使用此设备不支持的编解码器。请尝试 WAV、FLAC 或 MP3。';

  @override
  String get libraryLocalCopyChanged => '本地副本已更改。未覆盖。';

  @override
  String get libraryAndroidPickerRetry => 'Android 文件选择器无法打开选定的文件。请重新选择。';

  @override
  String get libraryTelevisionPickerUnavailable =>
      '此电视没有系统文件选择器。请使用媒体库中已保存的项目或已下载的 OCF 音频。';

  @override
  String get libraryProtectedAudioGuard => '此音频属于已导入的会话。其文件未被更改。';

  @override
  String get libraryReopenBeforeDelete => '请重新打开媒体库后再试。';

  @override
  String get libraryVerifyReferencesFailed => '无法验证已保存的会话或模板。音频未删除。';

  @override
  String get diagTitle => '应用诊断';

  @override
  String get diagCleared => '诊断记录已清除。';

  @override
  String get diagClearFailed => '无法清除已保存的诊断记录。';

  @override
  String get diagReading => '正在读取诊断记录';

  @override
  String get diagIntro =>
      '诊断默认关闭。开启后，OCF 会在本地保留一小份应用操作步骤和失败代码日志。不包含标题、录音、设置、文件路径或原始错误。不会自动发送任何内容。关闭诊断后将停止收集和报告审核。可随时清除已保存的事件。';

  @override
  String get diagReview => '审核问题报告';

  @override
  String get diagRefresh => '刷新';

  @override
  String get diagClear => '清除诊断记录';

  @override
  String get diagDiskUnavailable => '已保存的诊断记录不可用。部分近期事件可能只在应用关闭前可用。';

  @override
  String get diagRecent => '近期应用事件';

  @override
  String get diagEmpty => '尚无诊断事件。';

  @override
  String get diagScreenshotFailed => '无法预览该截图。请选择小于 8 MB 的静态 PNG 或 JPEG 图片。';

  @override
  String get diagActionFailed => '无法完成该操作。可以选择下方的报告文字。';

  @override
  String get diagShareUnavailable => 'Android 分享不可用。';

  @override
  String get diagShareCanceled => '分享已取消。';

  @override
  String get diagScreenshotEncodingFailed => '无法准备截图。请移除截图后重试，或自行添加附件。';

  @override
  String get diagShareOpened => '已打开 Android 分享面板。';

  @override
  String get diagShareFailed => '无法打开分享面板。请复制报告或自行添加图片附件。';

  @override
  String get diagCopied => '已复制审核过的报告。';

  @override
  String get diagEmailOpened => '已打开电子邮件草稿。OCF 未发送邮件。';

  @override
  String diagEmailLaunchFailed(String address) {
    return '无法打开电子邮件草稿。请复制报告并发送至 $address。';
  }

  @override
  String get diagGithubOpened => '已打开 GitHub。如果您选择发布，可粘贴报告。';

  @override
  String get diagGithubFailed => '无法打开 GitHub。请复制报告并访问 OCF 应用的 Issues 页面。';

  @override
  String get diagPreparing => '正在准备报告';

  @override
  String get diagReviewInstructions =>
      '请审核下方的确切报告。请在草稿中补充发生的情况，并省略私人信息。电子邮件会打开草稿。GitHub 问题是公开的：复制此报告，再打开 GitHub，仅在想分享时粘贴。OCF 不会发送或发布任何内容。';

  @override
  String get diagNoteLabel => '当时想进行什么操作？（可选）';

  @override
  String get diagNoteHelp => '请勿填写个人信息、密码和私人链接。';

  @override
  String get diagIncludeModel => '包含设备品牌和型号';

  @override
  String get diagReadingModel => '正在读取品牌和型号…';

  @override
  String get diagModelUnavailable => '此设备的品牌和型号不可用。';

  @override
  String get diagModelOptional => '可选。除非您主动包含，否则保持关闭。';

  @override
  String get diagReportText => '报告文字';

  @override
  String diagEmailRecipient(String address) {
    return '发送邮件至：$address';
  }

  @override
  String diagDraftSubject(String subject) {
    return '电子邮件主题和 GitHub 标题：$subject';
  }

  @override
  String diagGithubAddress(String address) {
    return 'GitHub：$address';
  }

  @override
  String diagGithubDraft(String body) {
    return 'GitHub 草稿文字：$body';
  }

  @override
  String get diagScreenshotHelp =>
      '截图为可选项：请检查是否含有个人信息。电子邮件和 GitHub 草稿按钮不会添加图片附件。如需添加，请在打开草稿后从设备附加图片。';

  @override
  String get diagChooseScreenshot => '预览截图';

  @override
  String get diagReplaceScreenshot => '选择其他截图';

  @override
  String get diagRemoveScreenshot => '移除截图';

  @override
  String get diagNoScreenshot => '此平台不支持应用内截图预览。';

  @override
  String get diagScreenshotSemantics => '选定的截图，仅供本地审核';

  @override
  String get diagShareInstructions =>
      '在此设备上分享会打开 Android 分享面板，包含已审核的文字，以及已选的预览图片（如有）。由您选择接收应用。接收应用可能保留副本。';

  @override
  String get diagShare => '在此设备上分享';

  @override
  String get diagCopy => '复制报告';

  @override
  String get diagEmail => '打开电子邮件草稿';

  @override
  String get diagGithub => '打开 GitHub 草稿';

  @override
  String get diagFallback => '此页面未能完成加载。查看详情，请打开设置 → 关于 OCF → 应用诊断。';

  @override
  String get maintenanceDiagSubject => 'OCF 应用问题';

  @override
  String get maintenanceDiagGitHubBody =>
      '请在此处粘贴您已在 OCF 中审核的报告。发布前补充操作步骤并检查私人信息。';

  @override
  String get maintenanceDiagNotRecorded => '未记录';

  @override
  String get maintenanceDiagOther => '其他';

  @override
  String get maintenanceDiagWhatHappened => '发生了什么：';

  @override
  String get maintenanceDiagWhatExpected => '我期待的结果：';

  @override
  String get maintenanceDiagSteps => '复现步骤：';

  @override
  String maintenanceDiagVersion(String version, String build) {
    return 'OCF 版本：$version（构建号 $build）';
  }

  @override
  String maintenanceDiagOS(String platform, String release) {
    return '操作系统：$platform $release';
  }

  @override
  String maintenanceDiagArch(String arch) {
    return '架构：$arch';
  }

  @override
  String get maintenanceDiagRecent => '近期诊断事件（最新在前）：';

  @override
  String get maintenanceDiagNoEvents => '未记录事件。';

  @override
  String maintenanceDiagNote(String note) {
    return '我当时想进行的操作：\n$note\n';
  }

  @override
  String maintenanceDiagDevice(String device) {
    return '设备品牌和型号：$device';
  }

  @override
  String get recMicDenied => '未授予麦克风权限。仍可使用播放功能。';

  @override
  String get recStartFailed => '无法开始录音。请检查麦克风和可用空间。';

  @override
  String get recFinishFailed => '录音未正常完成。草稿已保留。';

  @override
  String get recSpokenClip => '语音片段';

  @override
  String get recAdjustedPreview => '调整后的录音预览';

  @override
  String get recPreview => '录音预览';

  @override
  String get recDraftDidNotPlay => '此草稿未能成功播放。';

  @override
  String get recAdjustFailed => '无法准备调整后的副本。原始录音保持不变。';

  @override
  String get recPlayFailed => '无法播放此录音。';

  @override
  String get recPauseFailed => '无法暂停或继续此次试听。';

  @override
  String get recNameFirst => '请先为此录音命名。';

  @override
  String get recNoSignal => '未采集到麦克风信号。请检查麦克风访问权限后重试。之前的录音保持不变。';

  @override
  String get recStoreBusy => '已保存的数据正在使用中。请在当前操作完成后重试。';

  @override
  String get recSaveFailed => '无法保存此录音。请检查可用空间。本地草稿已保留。';

  @override
  String get recBeforeLeaving => '离开前请停止录音，然后保存或丢弃草稿。';

  @override
  String get recBackToSetup => '返回功能设置';

  @override
  String get recAffirmations => '录制肯定语';

  @override
  String get recPrivacyHelp => '录音保留在此设备上。试听时请使用耳机。';

  @override
  String get recStop => '停止录音';

  @override
  String get recRecord => '录音';

  @override
  String get recStopAudition => '停止试听';

  @override
  String get recAudition => '试听录音';

  @override
  String get recSave => '保存录音';

  @override
  String get recAccept => '采纳此录音';

  @override
  String get recRecordingLive => '正在通过麦克风录音';

  @override
  String get recClipName => '片段名称';

  @override
  String get recIsAffirmation => '此片段为肯定语';

  @override
  String get recAffirmationNote => '肯定语文字或备注（可选）';

  @override
  String get recResumeAudition => '继续试听';

  @override
  String get recPauseAudition => '暂停试听';

  @override
  String get recProgress => '录音试听进度';

  @override
  String get recStarting => '正在开始';

  @override
  String recProgressOf(String elapsed, String duration) {
    return '$elapsed/$duration';
  }

  @override
  String get recStartingAudition => '正在开始试听…';

  @override
  String get recAuditionComplete => '试听完成。现在可以采纳此录音。';

  @override
  String get recAuditionRequired => '将草稿播放到结束后，才能选择采纳此录音。';

  @override
  String get recOptionalAdjustments => '可选的语音调整';

  @override
  String get recAuditionAdjusted => '试听调整后的音频';

  @override
  String get recOriginalAudio => '原始音频';

  @override
  String get recReduceRumble => '减轻低频隆隆声';

  @override
  String get recReduceRumbleHelp => '减少低频噪声，不会移除背景人声。';

  @override
  String get recLevelVolume => '均衡录音音量';

  @override
  String get recLevelVolumeHelp => '调整整段录音，不会剪去停顿。';

  @override
  String get recReadjustHelp => '更改后请再次试听。如果采纳调整后的音频，原始录音也会保留在媒体库中。';

  @override
  String get recDiscard => '丢弃此草稿';

  @override
  String get recReadAloud => '朗读此文字';

  @override
  String get recSmaller => '缩小脚本字号';

  @override
  String get recLarger => '增大脚本字号';

  @override
  String get pfBackCreate => '返回创建';

  @override
  String get pfBack => '返回';

  @override
  String get pfBackSetup => '返回功能设置';

  @override
  String get pfTitle => '个人功能';

  @override
  String get pfCustom => '自定义功能';

  @override
  String get pfLoadFailed => '无法加载本地提示或录音。已保存的材料未更改。';

  @override
  String get pfRoleConflict => '媒体库中已有此文件，但用途不同。';

  @override
  String get pfImportFailed => '无法导入此本地音频。';

  @override
  String get pfChooseOptions => '完成声底选择，并确认结束方式和准备方式。';

  @override
  String get pfChooseBeds => '请选择可用于 Focus 10 和 Focus 11 的本地声底。';

  @override
  String get pfChoosePremix => '请选择预混合的准备录音。';

  @override
  String get pfTimingOverlap => '一段语音跨越了可编辑区块的边界。';

  @override
  String get pfUnknownSection => '未知的 OCF 会话章节。';

  @override
  String get pfRequiresOwnPrep => '请录制此功能的准备部分，以保持引导练习的顺序。';

  @override
  String get pfNeedsSleep => '选择保持睡眠需要包含睡眠阶段。';

  @override
  String get pfPremixDoesNotFit => '所选预混合准备录音无法适配。';

  @override
  String get pfTimingLinks => '个人功能方案的时序关联已损坏。';

  @override
  String get pfMissingTake => '缺少所需的一段语音录音。';

  @override
  String get pfTakesOverlap => '已录制的语音相互重叠或超出时间线限制。';

  @override
  String get pfInvalidName => '请使用 1 至 120 个字符的名称。';

  @override
  String get pfInvalidAudio => '请从媒体库选择音频文件。';

  @override
  String get pfInvalidTime => '请设置零至 24 小时之间的时长。';

  @override
  String get pfInvalidLevels => '请将音频级别设为零至 100%。';

  @override
  String get pfInvalidBlock => '请选择声底和时长，或添加语音以适配时长。';

  @override
  String pfVoicePastEnd(String title) {
    return '一段语音片段超出“$title”的结束时间。';
  }

  @override
  String get pfAssembleFailed => '无法组装此会话。';

  @override
  String get pfRetry => '重试';

  @override
  String get pfAcceptedTake => '已采纳的录音已就绪';

  @override
  String get pfNeedsTake => '需要录音';

  @override
  String get pfSetupHelp => '共享语音只需录制一次。每个功能保留自己的开场、主体和结束语。一切均保留在此设备上。';

  @override
  String pfSeedHelp(String title) {
    return '基于 $title 自定义。请使用自己的录音和声底。这不会更改官方录音。';
  }

  @override
  String get pfTemplate => '功能模板';

  @override
  String get pfSessionName => '会话名称';

  @override
  String pfFocusBed(int level) {
    return 'Focus $level 声底';
  }

  @override
  String pfImportFocus(int level) {
    return '导入 Focus $level 声底';
  }

  @override
  String get pfEnding => '结束方式';

  @override
  String get pfSleepWake => '睡眠强化，然后唤醒返回';

  @override
  String get pfWakeOnly => '不进入睡眠，唤醒返回';

  @override
  String get pfLeaveAsleep => '保持睡眠';

  @override
  String get pfSleepConfirm => '我已检查此功能的结束语适合睡眠';

  @override
  String get pfSleepHelp => '结束语仍会播放，但不会播放唤醒返回和 C1 信号。';

  @override
  String get pfPremix => '改用预混合准备录音';

  @override
  String get pfPremixHelp =>
      '仅选择结束于 Focus 10 的准备片段。不要使用带有唤醒返回的完整会话。它替代从安定到 Focus 10 计数的部分，不替代其他共享旁白。';

  @override
  String get pfPrepExcerpt => '准备录音片段';

  @override
  String get pfImportPrep => '导入准备录音片段';

  @override
  String get pfPremixConfirm => '此片段结束于 Focus 10，且没有唤醒返回';

  @override
  String get pfUsePrompts => '使用已录制的准备提示';

  @override
  String pfReadyCount(int ready, int total) {
    return '所需录音已就绪 $ready/$total';
  }

  @override
  String pfPracticeCount(int ready, int total) {
    return '特定功能引导练习（$ready/$total）';
  }

  @override
  String pfSharedCount(int ready, int total) {
    return '可重复使用的共享语音（$ready/$total）';
  }

  @override
  String get pfReview => '在时间线中审核';

  @override
  String get pfChoose => '选择功能';

  @override
  String get pfSearch => '搜索功能';

  @override
  String get pfNoMatch => '没有匹配的功能';

  @override
  String get pfWordingHelp => '录音前可编辑措辞。更改后的文字仅匹配针对完全相同措辞采纳的录音。';

  @override
  String get pfWords => '要朗读的文字';

  @override
  String get pfRestore => '恢复 OCF 措辞';

  @override
  String pfAcceptedWords(String title) {
    return '加载之前采纳的措辞：$title';
  }

  @override
  String get pfUseWords => '使用此措辞';

  @override
  String get pfOpenRecorder => '打开录音器';

  @override
  String get pfOpener => '功能开场';

  @override
  String get pfBody => '功能主体';

  @override
  String get pfCloser => '功能结束语';

  @override
  String get pfLabelBodyComfort => '身体舒适';

  @override
  String get pfLabelFocus10Approach => '进入 Focus 10';

  @override
  String get pfLabelFocus10Ready => 'Focus 10 就绪';

  @override
  String get pfLabelFocus10ReturnReady => 'Focus 10 返回就绪';

  @override
  String get pfLabelFocus11Close => '关闭 Focus 11';

  @override
  String get pfLabelFocus11ClosePrepare => '准备关闭 Focus 11';

  @override
  String get pfLabelFocus11Closed => 'Focus 11 已关闭';

  @override
  String get pfLabelFocus11Open => '打开 Focus 11';

  @override
  String get pfLabelFocus11OpenPrepare => '准备打开 Focus 11';

  @override
  String get pfLabelFocus11Ready => 'Focus 11 就绪';

  @override
  String get pfLabelFocus20CloseReady => '关闭 Focus 20 就绪';

  @override
  String get pfLabelFocus20Enter => '进入 Focus 20';

  @override
  String get pfLabelRelaxationShortOne => '简短放松一';

  @override
  String get pfLabelRelaxationShortTwo => '简短放松二';

  @override
  String get pfLabelRelaxationShortThree => '简短放松三';

  @override
  String get pfLabelRelaxationShortFour => '简短放松四';

  @override
  String get pfLabelRelaxationShortFive => '简短放松五';

  @override
  String get pfLabelRelaxationShortSix => '简短放松六';

  @override
  String get pfLabelRelaxationShortSeven => '简短放松七';

  @override
  String get pfLabelRelaxationShortEight => '简短放松八';

  @override
  String get pfLabelRelaxationShortNine => '简短放松九';

  @override
  String get pfLabelRelaxationShortTen => '简短放松十';

  @override
  String get pfLabelResonantTuningV3Begin => '共振调谐 v3 开始';

  @override
  String get pfLabelResonantTuningV3Complete => '共振调谐 v3 完成';

  @override
  String get pfLabelSettlingAbdomenLowerBack => '安定腹部和腰背部';

  @override
  String get pfLabelSettlingBegin => '开始安定';

  @override
  String get pfLabelSettlingChestBreathing => '安定胸部和呼吸';

  @override
  String get pfLabelSettlingFace => '安定面部';

  @override
  String get pfLabelSettlingHands => '安定双手';

  @override
  String get pfLabelSettlingHipsThighs => '安定髋部和大腿';

  @override
  String get pfLabelSettlingJawNeck => '安定下颌和颈部';

  @override
  String get pfLabelSettlingLowerLegsFeet => '安定小腿和双脚';

  @override
  String get pfLabelSettlingShoulders => '安定肩部';

  @override
  String get pfLabelSettlingSupport => '安定身体支撑';

  @override
  String get pfLabelSettlingWholeBodyAwareness => '安定全身觉察';

  @override
  String get pfLabelTransmutationBoxBegin => '转化箱开始';

  @override
  String get pfLabelTransmutationBoxComplete => '转化箱完成';

  @override
  String get pfLabelTransmutationBoxPlace => '放置转化箱';

  @override
  String get pfLabelWakingBegin => '开始唤醒';

  @override
  String get pfLabelAccessClosePrepare => '准备关闭访问';

  @override
  String get pfLabelGuidedContinuation => '继续引导';

  @override
  String get pfLabelGuidedFirst => '首段引导';

  @override
  String get pfLabelGuidedHealingStart => '引导疗愈开始';

  @override
  String get pfLabelGuidedHealing2 => '引导疗愈 2';

  @override
  String get pfLabelGuidedHealing3 => '引导疗愈 3';

  @override
  String get pfLabelGuidedHealing4 => '引导疗愈 4';

  @override
  String get pfLabelGuidedHealing5 => '引导疗愈 5';

  @override
  String get pfLabelGuidedHealing6 => '引导疗愈 6';

  @override
  String get pfLabelGuidedProtectionStart => '引导保护开始';

  @override
  String get pfLabelGuidedProtection2 => '引导保护 2';

  @override
  String get pfLabelGuidedProtection3 => '引导保护 3';

  @override
  String get pfLabelGuidedProtection4 => '引导保护 4';

  @override
  String get pfLabelGuidedSecond => '第二段引导';

  @override
  String get pfLabelGuidedWithdrawal => '引导退出';

  @override
  String get pfLabelWakingAlert => '唤醒提醒';

  @override
  String get pfLabelWakingCountToOne => '唤醒数至一';

  @override
  String get pfLabelWakingDescent => '唤醒下降';

  @override
  String get pfLabelWakingTen => '唤醒数至十';

  @override
  String get ofbedChoose => '选择官方 Focus 声底';

  @override
  String ofbedChooseLevel(int level) {
    return '选择官方 Focus $level 声底';
  }

  @override
  String get ofbedTitle => '官方 Focus 声底';

  @override
  String get ofbedHelp =>
      '不含旁白的立体声背景。声底可以循环，以支持更长的会话。下载内容保存在媒体库中，可离线使用。也可导入自己的音频。';

  @override
  String get ofbedGone => '此声底已不在媒体库中。请重新打开选择器再次下载。';

  @override
  String get ofbedSavedRead => '无法从媒体库读取已保存的 Focus 声底。';

  @override
  String get ofbedCanceled => '下载已取消。可以重试。';

  @override
  String get ofbedDownloadFailed => '无法下载 Focus 声底。请检查网络连接和可用空间后重试。';

  @override
  String get ofbedDownloading => '正在下载 Focus 声底';

  @override
  String get ofbedVerifying => '正在验证并保存…';

  @override
  String get ofbedCancel => '取消下载';

  @override
  String get ofbedListError => '无法在媒体库中检查已下载的 Focus 声底。';

  @override
  String get ofbedChecking => '正在检查媒体库中已保存的 Focus 声底';

  @override
  String ofbedSaved(int duration) {
    return '$duration 分钟 · 已保存于媒体库 · 可离线使用';
  }

  @override
  String ofbedSize(int duration, String size) {
    return '$duration 分钟 · $size MB';
  }

  @override
  String get ofbedUnavailable => '无法用作声底';

  @override
  String get ofbedUseSaved => '使用已保存的声底';

  @override
  String get ofbedDownload => '下载声底';

  @override
  String get ofbedConflictNarration => '此媒体库录音标记为旁白，不能用作 Focus 声底。';

  @override
  String get ofbedConflictAffirmation => '此媒体库录音标记为肯定语，不能用作 Focus 声底。';

  @override
  String get ofbedConflictComplete => '此媒体库录音标记为完整录音，不能用作 Focus 声底。';

  @override
  String get ofbedConflictOther => '此媒体库录音不能用作 Focus 声底。';

  @override
  String get ofbedChanged => '媒体库副本已更改。请从媒体库移除后再下载。';

  @override
  String get ofbedBadDuration => '此设备无法验证 Focus 声底的时长。';

  @override
  String get ofbedWrongInstall => '已安装的声底与官方目录条目不匹配。';

  @override
  String get ofbedBadPin => '固定的 OCF 资源无效。';

  @override
  String get ofbedBadSize => '音频大小与发布版本不匹配。';

  @override
  String get ofbedExceededSize => '音频大小超过了发布版本。';

  @override
  String get ofbedBadDigest => '下载校验和不匹配。未安装任何内容。';

  @override
  String get segName => '构建区块';

  @override
  String segDefaultBlockName(int number) {
    return '区块 $number';
  }

  @override
  String get segBlockName => '区块名称';

  @override
  String get segBed => '声底';

  @override
  String get segNone => '无';

  @override
  String get segMissing => '音频缺失';

  @override
  String get segBedStart => '声底起点（秒或 mm:ss）';

  @override
  String get segCompactTime => '时间相对于包含的精简音频。';

  @override
  String get segBedExample => '例如，5:00 表示跳过前五分钟。';

  @override
  String get segLoop => '声底提前结束时循环播放';

  @override
  String get segLoopHelp => '起始偏移仅在进入区块时生效。循环将从音频源开头重新播放。';

  @override
  String get segBedVolume => '声底音量';

  @override
  String get segFocusLevel => 'Focus 级别（可选）';

  @override
  String get segUnspecified => '未指定';

  @override
  String segFocus(int number) {
    return 'Focus $number';
  }

  @override
  String get segSleepFocus => 'Focus 20（睡眠）';

  @override
  String get segSweep => '立体声扫频进入下一区块';

  @override
  String get segSweepHelp =>
      '用于两个不同的 Focus 级别：10、11、12、15 或 21。扫频在衔接前 30 秒开始，并在下一区块的前 4 秒淡出。这与声底间淡化独立。';

  @override
  String get segExit => '退出信号';

  @override
  String get segExitHelp => '在此区块接近结束时播放唤醒 C1 音。下一区块仍会播放。';

  @override
  String get segExitDuration => '退出信号时长（秒或 mm:ss）';

  @override
  String get segExitExample => '例如，30 或 1:00。';

  @override
  String segVoice(int number) {
    return '语音片段 $number';
  }

  @override
  String get segVoiceStart => '语音起点（秒或 mm:ss）';

  @override
  String segVoiceVolume(int number) {
    return '语音片段 $number 音量';
  }

  @override
  String segRemoveVoice(int number) {
    return '移除语音片段 $number';
  }

  @override
  String get segAddVoice => '添加语音片段';

  @override
  String get segFit => '时长适配语音';

  @override
  String get segFitHelp => '使用最后一段语音的结束时间，加上所选尾部时长。';

  @override
  String get segTail => '最后一段语音后的尾部时长（秒或 mm:ss）';

  @override
  String get segLength => '区块时长（秒或 mm:ss）';

  @override
  String get segKeepOrder => '保留区块并添加到播放顺序';

  @override
  String get segKeepOnly => '仅保留在构建区块中';

  @override
  String get segSave => '保存区块';

  @override
  String segPercent(String label, int number) {
    return '$label：$number%';
  }

  @override
  String get segNeedVoice => '请为每个语音片段选择音频文件。';

  @override
  String get segTimeInvalid => '请输入秒数或分钟:秒，例如 5:00。';

  @override
  String get segItemsInvalid => '此时间线的项目过多或内容无效。';

  @override
  String get segSweepInvalid => '请选择 Focus 10、11、12、15 或 21 用于此区块的立体声扫频。';

  @override
  String segSweepNextInvalid(String block) {
    return '对于“$block”之后的立体声扫频，请为下一区块选择不同的 Focus 级别：10、11、12、15 或 21。';
  }

  @override
  String get segSweepOrExit => '请在此区块结束时的退出信号和立体声扫频中二选一。';

  @override
  String segMissingBed(String title) {
    return '请恢复“$title”缺失的声底。';
  }

  @override
  String segBadBedRange(String title) {
    return '“$title”中的声底起点或范围不可用。';
  }

  @override
  String segMissingVoice(String title) {
    return '请恢复“$title”缺失的语音片段。';
  }

  @override
  String segCompactShort(String title) {
    return '“$title”需要的音频多于此精简副本所包含的内容。请选择完整声底或缩短区块。';
  }

  @override
  String get segSaveFailed => '无法保存此区块。';

  @override
  String get clipCouldNotPlay => '无法从此位置开始播放。';

  @override
  String get clipInvalidRange => '请在原始音频范围内选择起点和终点。终点必须在起点之后。';

  @override
  String get clipNameLimit => '请输入不超过 120 个字符的名称。';

  @override
  String get clipSaving => '正在保存音频摘录…';

  @override
  String get clipExporting => '正在导出音频摘录…';

  @override
  String get clipWav => 'WAV 音频';

  @override
  String get clipCanceled => '导出已取消。';

  @override
  String get clipFileExists => '已有同名文件。请选择新名称。';

  @override
  String get clipSaved => 'WAV 摘录已保存。';

  @override
  String get clipSaveFailed => '无法保存摘录。';

  @override
  String get clipPrepareFailed => '无法准备此摘录。请检查可用存储空间。';

  @override
  String clipPosition(String time) {
    return '播放位置：$time 秒';
  }

  @override
  String get clipPlot => '音频图';

  @override
  String get clipPlotHelp => '使用范围滑块或精确时间调整剪辑范围。';

  @override
  String clipViewRange(String start, String end, String view) {
    return '$start–$end 秒 · $view';
  }

  @override
  String get clipUnavailable => '音频视图不可用';

  @override
  String get clipReading => '正在读取音频视图…';

  @override
  String get clipSpectrumDetail => '频谱图（0–12 kHz）';

  @override
  String get clipStereoWave => '立体声波形';

  @override
  String clipSeconds(String time) {
    return '$time 秒';
  }

  @override
  String clipMarks(String start, String end) {
    return '起点 $start 秒 · 终点 $end 秒';
  }

  @override
  String get clipInvalidPreview => '请选择有效的起点和终点进行预览。';

  @override
  String get clipPause => '暂停';

  @override
  String get clipFromPlayhead => '从播放头开始播放';

  @override
  String get clipPreview => '预览选定范围';

  @override
  String get clipZoomIn => '放大播放头附近';

  @override
  String get clipZoomOut => '缩小播放头附近';

  @override
  String get clipTools => '更多时间线工具';

  @override
  String get clipEarlier => '查看前段';

  @override
  String get clipLater => '查看后段';

  @override
  String get clipFit => '适应整条音轨';

  @override
  String get clipWaveform => '波形';

  @override
  String get clipSpectrogram => '频谱图';

  @override
  String get clipSetStart => '将播放头位置设为起点';

  @override
  String get clipSetEnd => '将播放头位置设为终点';

  @override
  String get clipPrecise => '精确时间';

  @override
  String get clipHead => '播放头位置';

  @override
  String get clipStart => '开始时间';

  @override
  String get clipEnd => '结束时间';

  @override
  String get clipTimeExample => '请输入秒数或分钟:秒，例如 1:30.5。';

  @override
  String get clipDetails => '摘录详情';

  @override
  String get clipExcerptName => '摘录名称';

  @override
  String get clipRole => '摘录用途';

  @override
  String get clipBed => '双耳节拍或声底';

  @override
  String get clipSaveTrim => '保存裁剪后的副本';

  @override
  String get clipSaveLibrary => '将摘录保存到媒体库';

  @override
  String get clipExport => '导出 WAV 摘录';

  @override
  String get clipTrim => '裁剪副本';

  @override
  String get clipCreate => '制作音频摘录';

  @override
  String get settingsCopyPrivacyTitle => '本地存储和隐私';

  @override
  String get settingsCopyPrivacy =>
      '无需账户，不含分析、广告或自动上传。录音、导入的文件和混音保留在此设备上。只有在您要求检查或下载公开的 OCF 录音时才使用网络。';

  @override
  String get settingsCopyPortable =>
      '导出配方 JSON 会分享设置和音频引用。导出会话 ZIP 包含封面和您选择的音频。分享前请检查个人封面和备注。';

  @override
  String get settingsCopyToneNotice =>
      '通用噪声和合成测试音不是 OCF 或 Farfield 配置。已下载的官方音轨以完整录音形式播放。';

  @override
  String get settingsCopyClosingDesktop => '在桌面端，关闭窗口会停止播放并退出。';

  @override
  String get settingsCopyCopyingAudio => '正在将音频复制到此设备';

  @override
  String get settingsCopyThemeLoadFailed => '无法加载已保存的主题。';

  @override
  String get settingsCopyThemeSaveFailed => '无法保存主题。请重试。';

  @override
  String get settingsCopyFormatTitle => '官方录音格式';

  @override
  String get settingsCopyPreferredFormat => '首选官方录音格式';

  @override
  String get settingsCopyFormatReading => '正在读取格式偏好设置…';

  @override
  String get settingsCopyFormatHelp =>
      'FLAC 为无损格式，占用更多空间。MP3 占用空间较少。此设置适用于原始官方录音的播放和保存离线副本。现有副本和完整版本下载包保持不变。';

  @override
  String get settingsCopyFormatLoadFailed => '无法读取音频格式偏好设置。';

  @override
  String get settingsCopyFormatSaveFailed => '无法保存音频格式偏好设置。请重试。';

  @override
  String get settingsCopyFormatRetry => '重试格式偏好设置';

  @override
  String get settingsCopyPracticeTitle => '练习历史';

  @override
  String get settingsCopyPracticeCount => '统计完整收听次数';

  @override
  String get settingsCopyPracticeHelp =>
      '新的本地媒体库默认开启计数。除非导出备份，否则计数保留在此设备上。完整收听一段原始官方录音会为该版本计数一次。智能播放、提前停止和跳过未收听音频均不计数。不会更改您的掌握标记。';

  @override
  String get settingsCopyPracticeClear => '清除完整收听次数';

  @override
  String get settingsCopyPracticeConfirm => '清除完整收听次数？';

  @override
  String get settingsCopyPracticeClearAction => '清除计数';

  @override
  String get settingsCopyPracticeClearHelp =>
      '此操作将移除此设备中的收听次数。掌握标记、收藏、音频及已导出备份保持不变。';

  @override
  String get settingsCopyPracticeLoadFailed => '无法读取本地练习设置。';

  @override
  String get settingsCopyPracticeSaveFailed => '无法更改本地练习设置。';

  @override
  String get settingsCopyAbout => '关于 OCF';

  @override
  String get settingsCopyBuildReading => '正在读取构建信息…';

  @override
  String settingsCopyBuildVersion(String value) {
    return '版本：$value';
  }

  @override
  String settingsCopyBuildNumber(String value) {
    return '构建号：$value';
  }

  @override
  String settingsCopyBuildDate(String value) {
    return '构建日期（UTC）：$value';
  }

  @override
  String get settingsCopyBuildMissing => '未记录';

  @override
  String get settingsCopyChangelog => '应用更新日志';

  @override
  String get settingsCopyBuildCopied => '已复制构建详情。';

  @override
  String get settingsCopyBuildCopy => '复制构建详情';

  @override
  String get settingsCopyAndroidPrivacy => 'Android 应用隐私政策';

  @override
  String get settingsCopySource => '源代码和参与贡献';

  @override
  String get settingsCopyDiscord => 'OCF 社区 Discord';

  @override
  String get playerOpen => '打开正在播放';

  @override
  String playerOpenNamed(String title) {
    return '打开正在播放：$title';
  }

  @override
  String get playerResume => '继续';

  @override
  String playerRemaining(String time) {
    return '剩余 $time';
  }

  @override
  String playerCover(String title) {
    return '$title 的封面图片';
  }

  @override
  String playerElapsed(String time) {
    return '已播放：$time';
  }

  @override
  String playerTimer(String time) {
    return '睡眠计时器：$time';
  }

  @override
  String playerLimit(String time) {
    return '总时长限制：$time';
  }

  @override
  String get playerVolume => '音量';

  @override
  String get playerMuted => '音量：静音（0%）';

  @override
  String playerLevel(String percent) {
    return '音量：$percent';
  }

  @override
  String get playerVolumeHelp => '仅更改 OCF 音频。请使用设备控件调整系统音量。';

  @override
  String get playerTimerHelp => '仅在播放时倒计时。暂停播放也会暂停计时。';

  @override
  String get playerRestart => '停止并设置新会话';

  @override
  String get playerDetails => '会话详情';

  @override
  String get playerPosition => '播放位置';

  @override
  String playerPositionValue(String current, String total) {
    return '$current/$total';
  }

  @override
  String playerElapsedTime(String time) {
    return '已播放时间：$time';
  }

  @override
  String playerTotalTime(String time) {
    return '总时长：$time';
  }

  @override
  String get playerSeeking => '正在跳转…';

  @override
  String playerHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时',
      one: '$count 小时',
    );
    return '$_temp0';
  }

  @override
  String playerMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟',
      one: '$count 分钟',
    );
    return '$_temp0';
  }

  @override
  String playerSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 秒',
      one: '$count 秒',
    );
    return '$_temp0';
  }

  @override
  String playerPercentSpoken(int count) {
    return '百分之 $count';
  }

  @override
  String get playerLocal => '本地音频';

  @override
  String get playerTimeline => '自定义时间线';

  @override
  String get playerSavedMix => '已保存的自定义混音';

  @override
  String get playerOriginal => '原始录音';

  @override
  String playerBasedOn(String origin) {
    return '自定义 · 基于 $origin';
  }

  @override
  String get playerSeekFailed => '无法跳转。播放位置未更改。';

  @override
  String get workingBedSwapAction => '替换当前时间线内的声底';

  @override
  String get workingTimelineSeparate =>
      '当前时间线是独立的草稿，即使删除命名会话后也如此。这些更改不会编辑任何命名会话。';

  @override
  String get workingBedSwapSaved => '当前时间线已更新。原始录音仍保留在媒体库中。';

  @override
  String get workingTimelineChanged => '当前时间线已更改。请重新打开并审核当前草稿。';

  @override
  String get workingTimelineReset => '重置当前时间线';

  @override
  String get workingTimelineResetHelp =>
      '清除当前草稿，包括尚未保存的更改及封面？命名会话、已保存的区块和媒体库录音将保留。';

  @override
  String get workingTimelineResetApply => '重置草稿';

  @override
  String get workingTimelineResetDone => '当前时间线已重置。已保存的会话和录音已保留。';

  @override
  String get workingTimelineResetFailed => '无法重置当前时间线。草稿已保留。';

  @override
  String get backupCategoryReminders => '提醒和睡前声音';

  @override
  String get reminderBackupPending => '您的备份包含提醒。请先审核，提醒才能发送通知。';

  @override
  String get reminderBackupReview => '审核已导入的提醒';

  @override
  String get reminderBackupReviewHelp =>
      '备份中的提醒保留其保存的设置及开关状态。其他提醒保持不变。重复提醒采用新设备的本地时钟；一次性提醒保持原定的绝对时间，并以本地时间显示。';

  @override
  String get reminderBackupEnabled => '开启';

  @override
  String get reminderBackupDisabled => '关闭';

  @override
  String get reminderBackupExpired => '已过期。不会安排此提醒。';

  @override
  String reminderBackupScheduledAt(String dateTime) {
    return '开启：$dateTime';
  }

  @override
  String get reminderBackupSoundIncluded => '包含自定义睡前声音。';

  @override
  String get reminderBackupApply => '恢复这些提醒';

  @override
  String get reminderBackupDiscard => '丢弃导入的设置';

  @override
  String get reminderBackupDiscardHelp => '丢弃此待处理设置？当前提醒和原始备份保持不变。';

  @override
  String get reminderBackupApplied => '提醒已恢复。';

  @override
  String get reminderBackupFailed => '无法恢复此提醒设置。可以审核后重试。';

  @override
  String get audioReplaceAll => '替换所有使用位置';

  @override
  String audioReplaceFor(String title) {
    return '请选择用于替换“$title”的音频。继续之前，请审核将更改的位置。';
  }

  @override
  String get audioReplaceChoose => '选择替换音频';

  @override
  String get audioReplaceNoCandidates => '媒体库尚无兼容的录音。请先添加录音。';

  @override
  String get audioReplaceReviewAgain => '无法完成替换。请重新选择录音并审核当前使用位置。';

  @override
  String audioReplaceWorkingCount(int count) {
    return '当前时间线区块：$count';
  }

  @override
  String audioReplacePresetCount(int count) {
    return '可重复使用的区块：$count';
  }

  @override
  String audioReplaceIncomplete(int count) {
    return '无法安全替换的使用位置：$count。原始录音将保留在媒体库中。';
  }

  @override
  String get audioReplaceAndDelete => '替换并删除原录音';

  @override
  String get audioReplaceEditable => '替换可编辑的使用位置';

  @override
  String get audioReplaceDeleted => '音频已替换。原始录音已删除。';

  @override
  String get audioReplaceKept => '已在可行的位置替换音频。原始录音仍在媒体库中。';

  @override
  String get smartDefaultTitle => '智能播放默认设置';

  @override
  String get smartDefaultHelp =>
      '打开录音的智能播放设置，选择用作应用默认设置。其他受支持的会话将在适用时采用相同选项启动。单个会话保存的选项优先。这不会更改原始播放按钮或下载音频。';

  @override
  String get smartDefaultNone => '未保存应用范围的选项。';

  @override
  String get smartDefaultClear => '清除应用默认设置';

  @override
  String get smartDefaultCleared => '已清除应用默认设置。单个会话的选项未更改。';

  @override
  String get smartDefaultUse => '用作应用默认设置';

  @override
  String get smartDefaultSaved => '已保存应用默认设置。未下载任何内容。';

  @override
  String get smartDefaultApplied => '在适用时使用应用默认设置。';

  @override
  String get smartDefaultLoadFailed => '无法读取智能播放默认设置。';

  @override
  String get smartDefaultSaveFailed => '无法保存智能播放选项。请重试。';

  @override
  String get smartSessionOverrideHelp => '此会话有自己保存的选项。';

  @override
  String get smartSessionUseDefault => '移除已保存的会话选项';

  @override
  String get smartSessionReset => '已移除此会话保存的选项。适用时采用应用默认设置。';

  @override
  String get smartSessionRememberOriginal => '记住此会话的原始录音选项';

  @override
  String get smartSessionOriginalSaved => '已为此会话保存原始录音选项。应用默认设置不变。';

  @override
  String get clOpenError => '无法打开更新日志。请重试';

  @override
  String get clOpening => '正在打开应用更新日志';

  @override
  String get clInstalled => '已安装版本';

  @override
  String clInstalledVersion(String version) {
    return '已安装版本：$version';
  }

  @override
  String get clNoInstalledNotes => '未附带此已安装版本的说明。';

  @override
  String get clNoNotes => '未附带发布说明。';

  @override
  String get clLatest => '最新随附版本';

  @override
  String get clOlder => '较早版本';

  @override
  String get clEnglishNotes => '发布说明为英语。';

  @override
  String get privacyOpenError => '无法打开政策。请重试';

  @override
  String get privacyOpening => '正在打开隐私政策';

  @override
  String privacyWebsite(String url) {
    return '网站：$url';
  }

  @override
  String get privacyEnglishPolicy => '随附政策为英语。';

  @override
  String get morningCuePickerTitle => '选择指南提示词';

  @override
  String get morningCuePickerHistorical => '原始 Human Plus';

  @override
  String get morningCuePickerSearch => '搜索提示词';

  @override
  String get morningCuePickerLoadError => '无法打开提示词目录。现有提示词未更改。';

  @override
  String get morningCuePickerLoading => '正在加载指南提示词';

  @override
  String get morningCuePickerEmpty => '没有匹配的提示词。';

  @override
  String get morningCuePickerAlreadyAdded => '已添加';

  @override
  String get prFavoriteFailed => '无法更改收藏。';

  @override
  String get prDeleteConfirm => '删除此肯定语？';

  @override
  String get prDeleteBody => '这将移除此设备上的个人肯定语及收藏标记。备份中的副本不受影响。';

  @override
  String get prCancel => '取消';

  @override
  String get prDelete => '删除肯定语';

  @override
  String get prDeleted => '肯定语已删除。';

  @override
  String get prDeleteFailed => '无法删除肯定语。请查看已保存的项目后重试。';

  @override
  String get prSavedItemsError => '无法打开已保存的项目。未更改任何内容。';

  @override
  String get prOfflineCatalogError => '无法打开离线公共肯定语库。';

  @override
  String get prRetry => '重试';

  @override
  String get prLoading => '正在加载练习项目';

  @override
  String get prEditOrCopy => '编辑个人肯定语，或制作已发布肯定语的副本。';

  @override
  String get prAdd => '添加肯定语';

  @override
  String get prRecord => '录制肯定语音轨';

  @override
  String get prSearch => '搜索肯定语';

  @override
  String get prBrowse => '浏览';

  @override
  String get prFavorites => '收藏';

  @override
  String get prPersonal => '我的肯定语';

  @override
  String get prCategory => '类别';

  @override
  String get prAllCategories => '全部类别';

  @override
  String get prSort => '排序方式';

  @override
  String get prRecommended => '推荐';

  @override
  String get prAscending => 'A–Z';

  @override
  String get prDescending => 'Z–A';

  @override
  String get prNoMatch => '没有匹配的肯定语。';

  @override
  String get prNoFavorites => '没有可显示的收藏。';

  @override
  String get prNoPersonal => '尚无个人肯定语。';

  @override
  String get prNoAffirmations => '没有可用的肯定语。';

  @override
  String get prFavoriteSuffix => ' · 已收藏';

  @override
  String get prPersonalOptions => '个人肯定语选项';

  @override
  String get prOptions => '肯定语选项';

  @override
  String get prEdit => '编辑肯定语';

  @override
  String get prCopy => '制作个人副本';

  @override
  String get prUnfavorite => '取消收藏';

  @override
  String get prFavorite => '添加到收藏';

  @override
  String get prRecordThis => '录制此肯定语';

  @override
  String get prCueMissing => '提示词文字不可用';

  @override
  String get prOcfFunction => 'OCF 功能';

  @override
  String get prHistorical => '历史 Human Plus';

  @override
  String get prCustomCue => '自定义提示词';

  @override
  String get prRoutineIntro => '按照已保存的顺序显示早晨提示词。';

  @override
  String get prEditMorning => '编辑早晨流程';

  @override
  String get prEmptyMorningImport => '尚无流程。请导入含“我的早晨”流程的网站备份。';

  @override
  String get prEmptyMorningEdit => '尚无流程。请编辑以添加个人提示词，或导入网站备份。';

  @override
  String get prMorningAffirmations => '早晨肯定语';

  @override
  String get prFavoriteToAdd => '在肯定语中收藏一句文字，即可在此显示。';

  @override
  String get prEditToAdd => '使用编辑早晨流程来选择在此显示的肯定语。';

  @override
  String get prOpenAffirmations => '打开肯定语';

  @override
  String get prBack => '返回上一页面';

  @override
  String get prAdded => '肯定语已添加。';

  @override
  String get prUpdated => '肯定语已更新。';

  @override
  String get prEnterAffirmation => '请输入肯定语。';

  @override
  String get prLength => '请使用不超过 500 个字符。';

  @override
  String get prSaveFailed => '无法保存。草稿仍在这里。';

  @override
  String get prNew => '新肯定语';

  @override
  String get prPrivateWording => '除非导出备份，否则您的文字保留在此设备上。';

  @override
  String get prYourAffirmation => '您的肯定语';

  @override
  String get prAffirmationCategory => '肯定语类别';

  @override
  String get prSaving => '正在保存…';

  @override
  String get prSave => '保存肯定语';

  @override
  String get mrAddCue => '添加个人提示词';

  @override
  String get mrEditCue => '编辑个人提示词';

  @override
  String get mrCueText => '提示词文字';

  @override
  String get mrKeepCue => '保留提示词';

  @override
  String get mrSaveError => '无法保存。更改仍在这里。';

  @override
  String get mrChooseCue => '选择指南提示词';

  @override
  String get mrSave => '保存流程';

  @override
  String get mrReorderHelp => '重新排序或移除任意提示词。官方措辞保持不变；个人提示词可以编辑。保存前不会更改任何内容。';

  @override
  String get mrEditShort => '编辑提示词';

  @override
  String get mrRemove => '从流程中移除';

  @override
  String get mrAffirmationHelp => '选择并排列想在此阅读的肯定语。从“我的早晨”移除一句文字后，它仍保留在肯定语中。';

  @override
  String get mrAddAffirmations => '添加肯定语';

  @override
  String get mrUnavailable => '肯定语不可用';

  @override
  String get mrChooseAffirmations => '选择肯定语';

  @override
  String get mrNoMore => '没有更多符合条件的肯定语可添加。';

  @override
  String prMissingFavorites(int count) {
    return '有 $count 个已保存的收藏不在此离线目录中。其引用仍然保留。';
  }

  @override
  String mrOptionsFor(String wording) {
    return '$wording 的选项';
  }

  @override
  String mrAffirmationOrdinal(int position) {
    return '$position. 肯定语';
  }

  @override
  String mrMoveUp(String wording) {
    return '上移：$wording';
  }

  @override
  String mrMoveDown(String wording) {
    return '下移：$wording';
  }

  @override
  String mrAddSelected(int count) {
    return '添加已选项目（$count）';
  }

  @override
  String get mpActionFailed => '无法完成该操作。请检查已保存的会话。';

  @override
  String get mpNoMoreSessions => '没有其他已保存的会话。请先保存自定义混音、时间线或录制的肯定语音轨。';

  @override
  String get mpSessionAdded => '会话已添加到“我的早晨”。';

  @override
  String get mpPlaySession => '播放会话';

  @override
  String get mpRemoved => '快捷方式已移除。已保存的会话仍在媒体库中。';

  @override
  String get mpPinned => '已固定的会话';

  @override
  String get mpHelp => '启动添加在此的任意已保存会话。不会自动播放。';

  @override
  String get mpEmpty => '尚未固定任何会话。';

  @override
  String get mpAddSession => '添加已保存的会话';

  @override
  String get mpPinSession => '固定已保存的会话';

  @override
  String get mpSearchSession => '搜索已保存的会话';

  @override
  String get mpNoMatch => '没有匹配项。';

  @override
  String get mpNarrow => '搜索以缩小结果范围。';

  @override
  String get atFailed => '无法完成。录音和已保存的会话保持不变。';

  @override
  String get atChooseVoiceAndBed => '请选择语音和可用的声底，或不使用声底。';

  @override
  String get atHeading => '录制的肯定语音轨';

  @override
  String get atBreadcrumb => '录制音轨';

  @override
  String get atDescription => '录制自己的文字，或选择已经录制的语音片段。可选用本地背景声或双耳节拍声底。';

  @override
  String get atTrackName => '音轨名称';

  @override
  String get atRecordVoice => '录制自己的语音';

  @override
  String get atVoiceClip => '肯定语录音';

  @override
  String get atVoiceLevel => '语音音量';

  @override
  String get atBackground => '背景声底';

  @override
  String get atNoBackground => '无背景声';

  @override
  String get atImport => '导入声底';

  @override
  String get atBackgroundLevel => '背景音量';

  @override
  String get atLoop => '声底根据需要循环播放，并与录音同时结束。';

  @override
  String get atPin => '保存时将此音轨固定到“我的早晨”';

  @override
  String get atPreview => '预览音轨';

  @override
  String get atPinned => '音轨已保存并固定到“我的早晨”。';

  @override
  String get atSaved => '音轨已保存在此设备上。';

  @override
  String get atSave => '保存肯定语音轨';

  @override
  String get atWorking => '正在处理肯定语音轨';

  @override
  String mpRemoveNamed(String title) {
    return '从“我的早晨”移除 $title';
  }

  @override
  String get sharedVoiceLoadFailed => '无法检查已保存的录音。请重试。';

  @override
  String get sharedVoiceRecordFailed => '无法打开录音器。已保存的录音未更改。';

  @override
  String get sharedVoiceDone => '暂时完成';

  @override
  String get sharedVoiceRetry => '重试';

  @override
  String sharedVoiceProgress(int ready, int total) {
    return '共享录音已就绪 $ready/$total';
  }

  @override
  String sharedVoiceRecordNext(String label) {
    return '录制下一段：$label';
  }

  @override
  String get sharedVoiceComplete => '所有标准共享录音均已就绪。';

  @override
  String get sharedVoiceHowTo =>
      '这些标准提示只需录制一次，即可在个人功能中重复使用。可按需要录制任意数量，随时回来继续。特定功能的脚本仍在构建器中。';

  @override
  String get sharedVoiceIndividual => '查看各个共享提示';

  @override
  String get sharedVoiceAccepted => '已采纳的录音已就绪';

  @override
  String get sharedVoiceMissing => '需要录音';

  @override
  String sharedVoicePromptNumber(int number) {
    return '共享提示 $number';
  }

  @override
  String get helpQuickPlaySourceTitle => '选择音频和背景声音';

  @override
  String get helpQuickPlaySource =>
      '打开播放 → 快速播放。使用预设选择确切的 Focus 声底或 Farfield 预设，使用媒体库选择已保存的音轨，或在 Android、Linux、Windows、macOS 和 iOS 上选择文件，直接播放 WAV、FLAC、MP3 或 M4A，无需添加到媒体库。快速播放不会创建已保存会话。Android 和 Linux 也接受兼容的 OGG 文件。M4A 和 OGG 会在本地解码为临时 WAV 文件，可能需要更多存储空间。';

  @override
  String get helpQuickPlayOffline =>
      '联网时下载一次预设。带编号的 Focus 声底及其 MSS 变体分组显示。已保存的预设和媒体库中的音频可离线使用。';

  @override
  String get helpQuickPlayBackground =>
      '选择粉红、棕色或白噪声、缓慢立体声扫动的粉红噪声、雨声或海浪声。只有扫动粉红噪声会在 20 秒内从左向右再轻缓返回；主音频保持原有立体声平衡。调整背景音量，或选择移除音频以只收听自己的音频。现场录音（立体声雨声和海洋声；单声道海声）与合成雨声和海浪声不同。请在设置 → 开源许可证中查阅创作者和 CC0 署名信息。';

  @override
  String get helpQuickPlayTimerTitle => '选择何时停止播放';

  @override
  String get helpQuickPlayTimer =>
      '关闭循环音频以仅播放一次。选择播放指定时长或在指定时间结束。时长统计实际播放时间，随音频暂停。即使暂停，时钟时间仍固定不变。计时器最多可设为未来 24 小时。';

  @override
  String get helpQuickPlayUntimed =>
      '若要不受时间限制地循环播放，请启用循环音频并选择直至停止。在正在播放中使用停止来结束播放。';

  @override
  String get helpQuickPlayScreenshot =>
      '已安装版本的快速播放设置，显示所选音频文件、音频源音量 100%、海浪声和背景音量 25%。';

  @override
  String get helpQuickCustomBackgroundScreenshot =>
      '快速播放使用外部自定义背景文件，已启用背景循环，并设有独立音量。';

  @override
  String get quickPlay => '快速播放';

  @override
  String get quickSaveFavorite => '保存到收藏';

  @override
  String get quickFavoriteName => '收藏名称';

  @override
  String get quickFavoriteTemporaryHelp => '选择文件仅为临时使用。保存收藏需确认后才会将选定文件复制到媒体库。';

  @override
  String get quickFavoriteCopyFiles => '保存此收藏会将选定的外部音频复制到媒体库。原始文件不会更改。';

  @override
  String get quickFavoriteSaving => '正在保存收藏…';

  @override
  String get quickFavoriteSaved => '快速播放收藏已保存。';

  @override
  String get quickFavoriteMissing => '音频不可用。请恢复或下载原始音频后使用此收藏。';

  @override
  String get helpQuickFavoriteScreenshot => '快速播放收藏命名对话框，需明确确认将外部文件复制到媒体库。';

  @override
  String get helpQuickPlayFavorites =>
      '在快速播放中选择保存到收藏，或在正在播放中点击心形图标，以保留音频源、背景、音量、循环选项和计时器。仅在明确保存时，直接打开的文件才会复制到媒体库。打开播放 → 收藏，审核并启动已保存的设置。按时钟停止时采用下一个对应时间。已保存设置及其可用音频会随已保存会话备份一同移植；普通快速播放仍为临时使用。';

  @override
  String get helpQuickIntervalReminder =>
      '在含声底的区块、可重复使用的区块或单个实例、Focus 旅程保持阶段或快速播放中启用间隔提醒。默认关闭。选择锣声、风铃音或媒体库/文件中最多 8 秒的声音，设置 1–60 分钟的间隔及独立音量。暂停时播放时钟停止；跳转不会补播错过的提醒。提醒不能与结束淡出、计时器或明确的过渡音或唤醒音重叠。选择文件会明确将短音添加到媒体库；已保存配置保留其引用。';

  @override
  String get quickPlayHelp => '无需创建会话即可播放或循环音频。';

  @override
  String get quickFocus => 'Focus 或预设';

  @override
  String get quickAudioFile => '音频文件';

  @override
  String get quickLibrary => '从媒体库选择';

  @override
  String get quickImport => '打开音频文件';

  @override
  String get quickImportFailed => '无法打开该音频文件。';

  @override
  String get quickNoBackground => '无背景声';

  @override
  String get quickPinkNoise => '粉红噪声';

  @override
  String get quickSweepingPinkNoise => '缓慢立体声扫动粉红噪声';

  @override
  String get quickBrownNoise => '棕色噪声';

  @override
  String get quickWhiteNoise => '白噪声';

  @override
  String get quickRainField => '雨声（现场录音，立体声）';

  @override
  String get quickOceanField => '海洋声（现场录音，立体声）';

  @override
  String get quickSeaField => '海声（现场录音，单声道）';

  @override
  String get quickRain => '雨声';

  @override
  String get quickOcean => '海浪声';

  @override
  String get quickLoop => '循环音频';

  @override
  String get quickBackground => '背景声音';

  @override
  String get quickBackgroundVolume => '背景音量';

  @override
  String get quickCustomBackground => '自定义背景音频';

  @override
  String get quickBackgroundLibrary => '从媒体库选择背景声';

  @override
  String get quickOpenBackground => '打开背景音频文件';

  @override
  String get quickClearBackground => '清除背景声选择';

  @override
  String get quickLoopBackground => '循环背景音频';

  @override
  String get quickLoopBackgroundHelp => '关闭后，背景音频仅播放一次，主音频继续独立播放。';

  @override
  String get quickChooseBackground => '请先选择自定义背景音频文件。';

  @override
  String get quickBackgroundOpenFailed => '无法打开该背景音频文件。';

  @override
  String get quickBackgroundUnavailable => '所选背景音频不可用。请重新选择。';

  @override
  String get helpQuickCustomBackground =>
      '在背景声音中，使用预设选择内置声音，使用媒体库选择已保存的音轨，或选择文件，从系统选择器打开 WAV、FLAC、MP3 或 M4A 文件。它是独立的立体声音频层，不会替换 Focus 声底。循环背景音频默认开启；关闭后背景声可结束，而主音频继续播放。开始前可清除选择或选择其他文件。直接选择的文件仅临时使用，除非明确保存为收藏。音频源和背景声的音量仍可独立调整。自定义背景名称仅显示在应用播放器中；系统播放控件和通知显示通用背景标签。Android 和 Linux 也接受兼容的 OGG 文件。M4A 和 OGG 会在本地解码为临时 WAV 文件，可能需要更多存储空间。';

  @override
  String get quickRealtimeBed => '实时生成';

  @override
  String get helpQuickRealtimeBed =>
      '如果显示“实时生成”，快速播放可以在设备上合成此底音，无需下载。实时选择仅临时有效。如要收藏，请使用已下载的版本。';

  @override
  String get quickFocusBedVolume => 'Focus 声底音量';

  @override
  String get quickSourceVolume => '音频源音量';

  @override
  String get helpQuickPlayLevels =>
      '独立于背景声音，将 Focus 声底（或音频源）的音量调整为 0% 至 100%。选择背景声音后，两种音量均可在正在播放中调整。每次新建快速播放设置时，音频源音量从 100% 开始。音量控制整个混音；降低音频源音量会保留其立体声平衡，不会提升背景音量。普通快速播放不会保存会话，这些临时音量也不包含在备份中，除非明确保存为收藏。移除背景声音，即可按通常的完整音量播放音频源。';

  @override
  String get quickDuration => '播放指定时长';

  @override
  String get quickUntilStopped => '直至停止';

  @override
  String get quickEndAt => '在指定时间结束';

  @override
  String get quickPickTime => '选择结束时间';

  @override
  String get quickHours => '小时';

  @override
  String get quickMinutes => '分钟';

  @override
  String get quickChooseSource => '请先选择 Focus 声底或音频文件。';

  @override
  String get quickInvalidDuration => '请输入 1 分钟至 24 小时之间的时长。';

  @override
  String get quickInvalidEnd => '请选择未来 24 小时内的有效结束时间。';

  @override
  String get quickStart => '开始播放';

  @override
  String get quickStartFailed => '无法启动快速播放。请检查音频后重试。';

  @override
  String quickEndsAt(String time) {
    return '结束于 $time';
  }

  @override
  String get quickWallTimerHelp => '暂停时，结束时间保持固定。';

  @override
  String get quickPresetPicker => '选择 Focus 声底或 Farfield 预设';

  @override
  String get quickPresetSearch => '搜索 Focus 和 Farfield';

  @override
  String quickPresetDownloading(String name, int current, int total) {
    return '正在下载 $name（$current/$total）';
  }

  @override
  String quickPresetVerifying(String name, int current, int total) {
    return '正在验证 $name（$current/$total）…';
  }

  @override
  String get quickPresetDownloadMissing => '下载缺失的预设';

  @override
  String quickPresetBatchConfirm(int count, String size) {
    return '下载 $count 个缺失的预设？仍需传输约 $size。已保存的预设将被跳过。';
  }

  @override
  String quickPresetBatchSaved(int count) {
    return '已保存 $count 个预设以供离线使用。';
  }

  @override
  String quickPresetSaved(String name) {
    return '已保存以供离线使用：$name';
  }

  @override
  String quickPresetQueued(String name) {
    return '已加入队列：$name';
  }

  @override
  String get quickPresetPaused => '下载已暂停。再次启动以继续下载剩余数据。';

  @override
  String get quickPresetForegroundOnly => 'Android 后台下载目前不可用。请保持 OCF 打开以继续。';

  @override
  String get helpQuickPlayDownloads =>
      '使用下载缺失的预设，在开始前查看剩余数据量。下载期间可继续浏览、播放已保存的预设，或退出选择器。下载完成时会显示简短消息。在 Android 上，如有下载通知，可查看该通知。如果下载中断，请重新选择预设或下载缺失的预设，以重复使用已保存文件和部分下载内容。';

  @override
  String get quickPresetStorageBusy => '请等待存储清理完成后重试。';

  @override
  String get officialSaveQueued => '已加入离线下载队列';

  @override
  String officialSaveWaiting(int count) {
    return '队列中等待：$count';
  }

  @override
  String get officialSaveQueuedCopy => '此次下载将在队列中等待。保存完成后，再次选择复制到文件夹。';

  @override
  String get officialSavePause => '暂停下载';

  @override
  String get officialSavePaused => '下载已暂停。再次选择保存离线副本以继续。';

  @override
  String get officialSaveBackgroundPaused => 'Android 已暂停后台下载。再次选择保存离线副本以继续。';

  @override
  String smartDownloadAudio(String name) {
    return '正在下载 $name…';
  }

  @override
  String get pfBlockOpener => '开场';

  @override
  String get pfBlockSettleIn => '安定下来';

  @override
  String get pfBlockTransmutationBox => '转化箱';

  @override
  String get pfBlockRelaxation => '放松';

  @override
  String get pfBlockFocusTen => 'Focus 10';

  @override
  String get pfBlockResonantTuning => '共振调谐';

  @override
  String get pfBlockGuidedPractice => '引导练习';

  @override
  String get pfBlockOpenFocusEleven => '打开 Focus 11';

  @override
  String get pfBlockFunctionPractice => 'Focus 11：功能练习';

  @override
  String get pfBlockReturnToFocusTen => '返回 Focus 10';

  @override
  String get pfBlockFocusTenRest => 'Focus 10 休息';

  @override
  String get pfBlockEnterFocusTwenty => '进入 Focus 20';

  @override
  String get pfBlockQuietRepetitions => 'Focus 20：安静重复';

  @override
  String get pfBlockLeaveFocusTwenty => '离开 Focus 20';

  @override
  String get pfBlockWakingReturn => '唤醒返回';

  @override
  String get pfBlockCloser => '结束语';

  @override
  String get pfBlockFinish => '完成';

  @override
  String get pfBlockPremixedPreparation => '预混合准备阶段';

  @override
  String get labsOpenEyesOpen => '可视化器';

  @override
  String get labsExitFullScreen => '退出全屏';

  @override
  String get labsPauseVisuals => '暂停视觉效果';

  @override
  String get labsResumeVisuals => '继续视觉效果';

  @override
  String get labsReduceMotion => '减少动态效果已开启';

  @override
  String get labsVisualFailed => '可视化器无法启动。音频未更改。';

  @override
  String get labsShowVisualControls => '显示视觉控件';

  @override
  String get labsEnterFullScreen => '打开全屏';

  @override
  String get labsCloseVisual => '关闭可视化器';

  @override
  String get labsSelectPreset => '选择视觉预设';

  @override
  String get labsPresetSquares => '漂浮方块';

  @override
  String get labsPresetOrbit => '轨道辉光';

  @override
  String get labsPresetRibbons => '流动丝带';

  @override
  String get labsPresetRotation => '自动轮换预设';

  @override
  String get labsRotationOff => '关闭';

  @override
  String labsRotationSeconds(int seconds) {
    return '每 $seconds 秒';
  }

  @override
  String get offlineEditionRestoreParkedOptions => '恢复暂停的下载选项';

  @override
  String get offlineEditionResumeTranscripts => '继续下载文字稿';

  @override
  String get offlineEditionFileActionsQueued => '下载在队列中时，不可复制和移除。';

  @override
  String get offlineEditionQueueSession => '应用打开时，等待的下载保持在队列中。重启后只有活动版本可继续下载。';

  @override
  String get offlineEditionQueueAdd => '加入下载队列';

  @override
  String get backupChooseDestination => '选择保存位置';

  @override
  String get backupChoosingDestination => '正在打开保存位置选择器…';

  @override
  String backupSavedSummary(int sessions, int takes) {
    return '备份包含 $sessions 个会话和 $takes 段可重复使用的语音录音。';
  }

  @override
  String backupSavedAt(String name, String location) {
    return '已保存并验证 $name。位置：$location。';
  }

  @override
  String get timelineBedTransitionLabel => '声底过渡淡化';

  @override
  String get timelineBedTransitionAuto => '自动';

  @override
  String timelineBedTransitionDuration(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString 秒';
  }

  @override
  String get timelineBedTransitionHelp =>
      '混合相邻的背景声底。较短区块或有限的音频可能会缩短淡化时长。语音、Focus 扫频和结束方式保持不变。';

  @override
  String get helpPreviewUpdatesScreenshot =>
      'Android 预览版更新对话框，显示确切版本的说明和下载经验证更新的选项。';

  @override
  String get helpPreviewUpdatesCheck =>
      '在 GitHub Android 预览版中，打开设置 → 关于 OCF → 应用更新，然后点击立即检查。如果通过 Google Play 安装 OCF，请在 Google Play 中检查更新。';

  @override
  String get helpPreviewUpdatesPreferences =>
      '自动检查和更新通知是独立选项，均默认关闭。启用后，在打开或回到 OCF 时约每天检查一次。通知仅显示在 OCF 内。即使两个开关均关闭，立即检查仍可使用。';

  @override
  String get helpPreviewUpdatesRelease =>
      '更新对话框会在可用时显示确切版本的说明。如果 Android 尚未允许 OCF 预览版作为应用安装来源，更新提示会在下载之前显示打开 Android 安装设置的选项。您可以在设置中授予或拒绝权限。返回 OCF 时应用会重新检查权限，如有需要也可手动检查。不会自动开始下载或安装。获准后，选择下载经验证的更新，以验证兼容 APK 并请求安装。在 Android 10 或更高版本中，保存经验证的 APK 到下载目录可替代安装请求；打开下载目录会打开文件应用，您可以自行点击 APK。Android 仍要求您授予权限并确认。发布历史和打开 GitHub 版本仍可使用。';

  @override
  String get helpPreviewUpdatesKeepData =>
      '请先备份并验证本地数据。使用经验证、已签名的预览版 APK 就地更新。如果 Android 无法更新现有应用，请停止操作。不要卸载应用或清除其数据。Google Play 安装的应用通过 Google Play 更新。';

  @override
  String get directUpdateTitle => '应用更新';

  @override
  String get directUpdateAutomatic => '自动检查更新';

  @override
  String get directUpdateNotifications => '显示更新通知';

  @override
  String get directUpdateCheck => '立即检查';

  @override
  String get directUpdateChecking => '正在检查更新…';

  @override
  String get directUpdateCurrent => '未找到兼容的更新。';

  @override
  String get directUpdateCheckFailed => '无法检查更新。请重试。';

  @override
  String get directUpdateLinkFailed => '无法打开链接。';

  @override
  String get directUpdatePreferencesFailed => '无法加载或保存更新设置。';

  @override
  String get directUpdateRetry => '重试';

  @override
  String directUpdateAvailable(String version) {
    return '更新 $version 可用';
  }

  @override
  String directUpdateSize(String size) {
    return '下载大小：$size';
  }

  @override
  String directUpdateMiB(String amount) {
    return '$amount MiB';
  }

  @override
  String directUpdateKiB(String amount) {
    return '$amount KiB';
  }

  @override
  String get directUpdateNotesMissing => '此版本的发布说明不可用。';

  @override
  String directUpdateWhatsNew(String version) {
    return '$version 中的新增内容';
  }

  @override
  String get directUpdateReleaseHistory => 'GitHub 上的发布历史';

  @override
  String get directUpdateRelease => '打开 GitHub 版本';

  @override
  String get directUpdateClose => '关闭';

  @override
  String get directUpdateOffline => '无法访问 GitHub。请检查连接后重试。';

  @override
  String get directUpdateRateLimited => 'GitHub 目前限制更新检查次数。请稍后重试。';

  @override
  String get directInstallStart => '下载经验证的更新';

  @override
  String get directInstallCancel => '取消下载';

  @override
  String get directInstallCancelling => '正在取消…';

  @override
  String get directInstallVerifying => '正在验证已下载的 APK…';

  @override
  String directInstallDownloading(String percent) {
    return '正在下载更新…$percent';
  }

  @override
  String get directInstallConfirmAndroid => 'Android 将要求您确认更新。可在那里取消。';

  @override
  String get directInstallFailed => '无法准备此更新。请重试或打开对应的 GitHub 版本。';

  @override
  String get directInstallNotAllowed =>
      'Android 尚未允许 OCF 预览版作为应用安装来源。未安装任何内容。您也可以打开 GitHub 版本。';

  @override
  String get directInstallSaveDownloads => '保存经验证的 APK 到下载目录';

  @override
  String get directInstallSavedDownloads =>
      '经验证的 APK 已保存到下载目录。在文件应用中打开下载目录，点击 APK 以请求更新。Android 仍要求您确认。';

  @override
  String get directInstallOpenDownloads => '打开下载目录';

  @override
  String get directInstallDownloadsFailed => '无法打开下载目录。请打开文件应用并选择下载目录。';

  @override
  String get directInstallCheckingPermission => '正在检查 Android 安装权限…';

  @override
  String get directInstallCheckPermission => '重新检查安装权限';

  @override
  String get directInstallPermissionHint =>
      '请在 Android 设置中允许来自此来源的安装，然后返回此处。Android 仍会要求您确认更新。';

  @override
  String get directInstallOpenSettings => '打开 Android 安装设置';

  @override
  String get directInstallSourceReady =>
      'Android 现已允许 OCF 预览版请求安装。点击下载经验证的更新以继续。';

  @override
  String get directInstallSettingsFailed =>
      '无法打开 Android 安装设置。也可以打开 GitHub 版本。';

  @override
  String get directInstallInvalid => '安装包未通过验证。未安装任何内容。';

  @override
  String get directInstallCancelled => '更新下载已取消。';

  @override
  String get linuxUpdateCheck => '检查 GitHub 预览版更新';

  @override
  String get linuxUpdateNone => '未找到更新的兼容 GitHub Debian 预览版。';

  @override
  String get linuxUpdateUnavailable => '无法检查 GitHub 上的更新。请稍后重试。';

  @override
  String linuxUpdatePrompt(String tag) {
    return '下载 $tag？';
  }

  @override
  String linuxUpdateExplain(String bytes) {
    return 'OCF 将从 GitHub 下载 $bytes 字节，验证 Debian 安装包，并请求系统安装器打开它。GitHub 校验和并非独立签名。授权由操作系统控制。OCF 不会授权或安装此次更新。';
  }

  @override
  String get linuxUpdateCancel => '取消';

  @override
  String get linuxUpdateDownload => '下载并打开安装器';

  @override
  String get linuxUpdateSent => '已发送到系统处理程序。请在软件包安装器中完成操作；OCF 尚未验证安装结果。';

  @override
  String get linuxUpdateFallback => '系统安装器未打开。您可以手动打开已验证的文件。';

  @override
  String get linuxUpdateFailed =>
      '无法准备并验证下载内容。未向安装器发送任何内容。请打开确切的 GitHub 版本进行手动下载。';

  @override
  String linuxUpdateNotesTitle(String tag) {
    return '$tag 发布说明（GitHub 原文）';
  }

  @override
  String get linuxUpdateClose => '关闭';

  @override
  String linuxUpdateVersion(String tag, String bytes) {
    return '$tag · $bytes 字节';
  }

  @override
  String get linuxUpdateNotes => '阅读确切的发布说明';

  @override
  String get linuxUpdateInstall => '安装此 GitHub 预览版';

  @override
  String get linuxUpdateGitHub => '在 GitHub 上打开确切版本';

  @override
  String get linuxUpdateCopy => '复制经验证的安装包路径';

  @override
  String get linuxUpdateUseFile => '如果安装器未打开，请使用软件包管理器打开此文件，或从 GitHub 手动下载版本。';

  @override
  String get linuxUpdateHeld =>
      '本次登录已预留一份经验证的下载文件。如果仍持有路径，可使用现有文件，也可从 GitHub 手动下载。退出登录会清除临时下载文件。';

  @override
  String get linuxUpdateCleanup => '请仅在系统安装器关闭后移除临时安装包。否则副本将保留在用户会话存储中，直到退出登录。';

  @override
  String get linuxUpdateRemove => '移除临时安装包';

  @override
  String get linuxUpdateReopen => '再次打开经验证的安装包';

  @override
  String get linuxUpdateReopenFailed => '无法针对当前已安装预览版重新验证此安装包。未向安装器发送任何内容。';

  @override
  String get linuxUpdateRemoveFailure => '无法移除临时安装包。本次登录期间仍可使用。';

  @override
  String timelineBlockClock(String start, String end, String duration) {
    return '进入 $start · 退出 $end · 时长 $duration';
  }

  @override
  String timelineBlockDuration(String duration) {
    return '时长 $duration';
  }

  @override
  String get timelineSilentBlockHint => '未选择任何音频，此区块为定时静默区块。';

  @override
  String get timelineBackgroundLabel => '持续背景声音';

  @override
  String get timelineBackgroundOff => '无';

  @override
  String get timelineBackgroundWhite => '白噪声';

  @override
  String get timelineBackgroundPink => '粉红噪声';

  @override
  String get timelineBackgroundBrown => '棕色噪声';

  @override
  String get timelineBackgroundHelp => '在整个时间线下方播放，包括没有音频的定时区块。';

  @override
  String get timelineCueLabel => '区块过渡音';

  @override
  String get timelineCueOff => '无';

  @override
  String get timelineCueChime => '柔和风铃音';

  @override
  String get timelineCueGong => '柔和锣声';

  @override
  String get timelineCueHelp =>
      '当下一区块开始淡入时发声；如果未提前淡入，则在其进入时间发声。初次播放时不发声。跳转至声音中途时会跳过剩余部分。';

  @override
  String get timelineCueTimingHint => '过渡音跟随声底实际的衔接时间，可能早于进入时间。';

  @override
  String get timelineMixEngineUnsupported => '此音频引擎不支持静默区块、背景声音或过渡音。';

  @override
  String get timelineOptionalSounds => '可选时间线声音';

  @override
  String get helpTimelineSounds =>
      '在创建 → 时间线 → 可选时间线声音中，添加持续白噪声、粉红噪声或棕色噪声、缓慢立体声扫动粉红噪声、雨声或海浪声，并为过渡选择风铃音或锣声。两种功能均为可选且默认关闭。要创建定时静默区块，请设置固定时长，并将声底与语音留空。如果开启了持续背景声音，它会在该区块中继续播放。雨声和海浪声采用与快速播放相同的内置声音，可离线使用。声底过渡淡化会混合相邻背景声底；自动保留此前的淡化方式，较短区块或有限音频可能缩短较长的淡化。语音、Focus 扫频和结束方式保持不变。现场录音（立体声雨声和海洋声；单声道海声）与合成雨声和海浪声不同。可在设置 → 开源许可证中查阅创作者及 CC0 署名信息。使用媒体库、预设或选择文件来选择持续背景声音；自定义文件会复制到媒体库，供已保存的时间线使用。语音片段可使用旁白或肯定语，构建区块的声底提供官方 Focus 预设。';

  @override
  String get helpTimelineClock =>
      '进入和退出表示区块的逻辑时间。如果下一个声底提前淡入，过渡音可能在进入时间之前开始。时间线首次开始时不播放过渡音，跳转至提示音中途时会跳过该提示音的剩余部分。播放和 FLAC 使用相同的混音。';

  @override
  String get winUpdateCheck => '检查 Windows 更新';

  @override
  String get winUpdateNone => '没有更新的 Windows 安装程序。';

  @override
  String get winUpdateError => '无法验证 Windows 更新。请重试或访问官方版本发布页面。';

  @override
  String get winUpdateDownload => '下载安装程序';

  @override
  String get winUpdateCopyInstaller => '复制安装程序路径';

  @override
  String get winUpdatePathCopied => '已复制安装程序路径。请在文件资源管理器中打开，并按照 Windows 提示操作。';

  @override
  String get winUpdateWaiting =>
      '正在等待 Windows。请在任务栏查看安全提示或安装程序提示，并在那里审核。可以关闭此对话框，在 Windows 响应期间继续使用 OCF。请勿打开第二份安装程序。';

  @override
  String get winUpdateOpen => '打开 Windows 安装程序';

  @override
  String get winUpdateUnsigned =>
      '此安装程序未签名。已根据 GitHub 发布的 SHA-256 检查下载内容；这不是发布者签名。Windows 可能显示安全警告。请保存工作，在安装程序提示时正常关闭 OCF。不会自动关闭任何应用。';

  @override
  String winUpdateNotes(String version) {
    return '$version 中的新增内容';
  }

  @override
  String winUpdateVersion(String version) {
    return 'Windows 更新 $version';
  }

  @override
  String get winUpdateHelpTitle => 'Windows 安装程序更新';

  @override
  String get winUpdateHelpCheck =>
      '在按用户安装的 Windows 安装程序版本中，打开设置 → 关于 OCF → 检查 Windows 更新。选择是否下载更新的安装程序。不会自动检查或下载。便携 ZIP 和商店版通过各自的渠道更新。';

  @override
  String get winUpdateHelpConsent =>
      '下载检查完成后，选择是否打开安装程序。安装程序未签名，Windows 可能发出警告。请保存工作，并在安装程序要求时正常关闭 OCF。如要继续使用当前版本，请取消。';

  @override
  String get winUpdateOpenNotes => '打开发布说明';

  @override
  String get translationReportReport => '报告翻译问题';

  @override
  String get translationReportLabel => '社区暂定翻译';

  @override
  String get translationReportDraftButton => '打开电子邮件草稿';

  @override
  String get translationReportDiscordButton => '打开官方 OCF Discord';

  @override
  String get translationReportCopyButton => '复制模板';

  @override
  String get translationReportPrivacy =>
      '请审核模板，并在电子邮件或 Discord 中添加修正建议。应用不会发送任何内容。';

  @override
  String get translationReportEmailFailure => '无法打开电子邮件。可以复制模板。';

  @override
  String get translationReportDiscordFailure => '无法打开 Discord。可以复制此处显示的链接。';

  @override
  String get translationReportCopied => '模板已复制。';

  @override
  String get translationReportCopyFailure => '无法复制模板。可以选择其中的文字。';

  @override
  String get translationReportLanguage => '语言';

  @override
  String get translationReportReference => '参考资料';

  @override
  String get translationReportSurface => '界面位置';

  @override
  String get translationReportVersion => '应用版本';

  @override
  String get translationReportUnknown => '不可用';

  @override
  String get translationReportCorrection => '建议修正';

  @override
  String get labsVisualSource => '视觉源';

  @override
  String get labsVisualSourceAudio => '音频（默认）';

  @override
  String get labsVisualSourceIndependent => '独立信号（静音，不与 Focus 关联）';

  @override
  String get labsVisualSourceFlow => '平滑流动（静音）';

  @override
  String get labsVisualSourceReference => 'Focus 配置参考（缓慢，不同步相位）';

  @override
  String get labsVisualSourceMeasured => '实测立体声（实验性）';

  @override
  String get labsMeasuredUnavailable => '此构建不提供实测分析。';

  @override
  String get labsMeasuredWaiting => '正在等待四秒连续立体声音频…';

  @override
  String get labsMeasuredAmbiguous => '立体声测量不确定。不使用实测层。';

  @override
  String get labsMeasuredMultiple => '测得多个不同的立体声频率对。请选择要跟随的层。';

  @override
  String get labsMeasuredLayerLost => '选定的层不再可靠。可用时请重新选择。';

  @override
  String get labsMeasuredChooseLayer => '选择实测层';

  @override
  String get labsMeasuredFallback => '独立视觉运动（非实测，不与 Focus 关联）。';

  @override
  String get labsMeasuredNoSignal => '未测得可靠的立体声频率对。';

  @override
  String labsMeasuredCandidate(String left, String right, String difference) {
    return '候选：左 $left Hz、右 $right Hz、频差 $difference Hz。';
  }

  @override
  String labsMeasuredModulation(String rate) {
    return '可能存在振幅调制：$rate Hz。';
  }

  @override
  String get playbackEffectsTitle => '检测到音频效果';

  @override
  String get playbackEffectsSpatial => '此输出启用了空间音频。';

  @override
  String get playbackEffectsMono => '已开启单声道音频。';

  @override
  String get playbackEffectsRecommendation => '对于 OCF，请关闭这些效果以保留原始左右声道。';

  @override
  String get playbackEffectsContinue => '仍然播放';

  @override
  String get shellNativeAudioUnavailable => '此构建不提供原生音频。';

  @override
  String get shellWelcomeChoiceNotSaved => '无法保存选项。请重试。';

  @override
  String get shellPersonalLearnedWriteFailed => '无法保存此功能的掌握进度。';

  @override
  String get shellOfficialLearnedWriteFailed => '无法在本地将完整收听的录音标记为掌握。';

  @override
  String get shellStorageInUse => 'OCF 存储已在另一个窗口中打开。请使用该窗口，或先关闭它。';

  @override
  String get shellStorageOpenFailed => '无法打开本地音频存储。';

  @override
  String get shellDataLocationUnreadable => '无法读取应用数据位置记录。';

  @override
  String shellDataFolderUnavailable(String path) {
    return '应用数据文件夹不可用：$path。请重新连接对应驱动器并重启 OCF。';
  }

  @override
  String shellDataFolderCopied(String path) {
    return '应用数据已复制。此前的文件夹保留在 $path。';
  }

  @override
  String shellDataFolderSwitchFailed(String path) {
    return '无法切换应用数据文件夹。OCF 仍在使用 $path。请检查目标位置后重启，或取消此更改。';
  }

  @override
  String get practiceCategoryLettingGo => '放下与信念';

  @override
  String get practiceCategorySelfKindness => '善待自己与尊重身体';

  @override
  String get practiceCategoryConfidence => '自信与界限';

  @override
  String get practiceCategoryCalm => '平静与稳定';

  @override
  String get practiceCategoryPurpose => '目标与价值观';

  @override
  String get practiceCategoryGratitude => '感恩与机遇';

  @override
  String get practiceCategoryConnection => '爱与友谊';

  @override
  String get practiceCategoryCreativity => '创造力';

  @override
  String get practiceCategoryFollowThrough => '动力与坚持行动';

  @override
  String get practiceCategoryLearning => '学习与专注';

  @override
  String get practiceCategoryWork => '工作与团队协作';

  @override
  String get practiceCategoryPerspective => '视角与日常选择';

  @override
  String get prInvalidDraft => '请输入 1 至 500 个字符的肯定语并选择有效类别。';

  @override
  String get prLibraryFull => '个人肯定语库已满。';

  @override
  String get prNoLongerExists => '此肯定语已不存在。';

  @override
  String get prSavedDataUnreadable => '已保存的网站数据无法读取；未更改任何内容。';

  @override
  String get prSavedLibraryLimit => '已保存的网站媒体库已达到大小上限。';

  @override
  String get mrRoutineChanged => '流程已在其他位置更改。请重新打开编辑器后保存。';

  @override
  String get mrAffirmationsChanged => '早晨肯定语已在其他位置更改。请重新打开编辑器后保存。';

  @override
  String get atSavedNotPinned => '音轨已保存，但无法固定。可以从“我的早晨”添加。';

  @override
  String get atChooseAffirmationRecording => '请选择肯定语录音。';

  @override
  String get atChooseSoundBed => '请选择声底或环境声录音。';

  @override
  String get atRestoreMissingAudio => '请先恢复缺失的音频，再保存此会话。';

  @override
  String get atIdenticalSession => '已存在完全相同的已保存会话。未更改任何会话或快捷方式。';

  @override
  String get atRecipeTooLarge => '此会话配方过大。';

  @override
  String get atSessionStorageUnavailable => '已保存会话的存储不可用。';

  @override
  String get atAddBlockBeforeSave => '请先添加区块，再保存此会话。';

  @override
  String get timelineTitle => '会话时间线';

  @override
  String get timelineDefaultName => '我的时间线';

  @override
  String get timelineChangedBlock => '此区块已更改。请返回媒体库并重新检查录音。';

  @override
  String get timelineOpenFailed => '无法打开已保存的时间线。现有文件未被更改。';

  @override
  String get timelineNeedBlockNamed => '请先添加区块，再保存会话。';

  @override
  String get timelineUpdated => '已保存的会话已更新。';

  @override
  String get timelineNamedSaved => '命名会话已保存。需要时可添加到“我的早晨”。';

  @override
  String get timelineSaveNamedFailed => '无法保存命名会话。草稿已保留。';

  @override
  String get timelineNeedBlockPlay => '请先添加构建区块，再播放。';

  @override
  String get timelineBlocksSaved => '构建区块已保存。将其添加到播放顺序后可收听。';

  @override
  String get timelineDraftSaved => '时间线和可重复使用的区块已保存在此设备上。';

  @override
  String get timelineSaveFailed => '无法保存时间线。';

  @override
  String get timelineNeedBlockExport => '请先添加构建区块，再导出。';

  @override
  String get timelineCoverNamed => '封面和名称已更新。使用保存更改来保留它们。';

  @override
  String get timelineCoverWorking => '封面和名称已更新。保存时间线以将其保留在此设备上。';

  @override
  String get timelineBlockKept => '区块已保留在媒体库中。将其添加到播放顺序后可收听。';

  @override
  String get timelineBrowseSaved => '浏览已保存的区块';

  @override
  String timelineVoiceCount(int count) {
    return '$count 个语音片段';
  }

  @override
  String timelineBlockAdded(String title) {
    return '已将 $title 添加到播放顺序。';
  }

  @override
  String get timelineSetLevels => '设置时间线音量';

  @override
  String get timelineSetLevelsHelp =>
      '在播放顺序中每次使用该音频时采用相同音量，替代各个音量设置。预混合录音和已保存的构建区块不会更改。';

  @override
  String get timelineSetBedLevel => '设置背景声底音量';

  @override
  String timelineBedLevel(int number) {
    return '背景声底：$number%';
  }

  @override
  String get timelineSetVoiceLevel => '设置语音片段音量';

  @override
  String timelineVoiceLevel(int number) {
    return '语音片段：$number%';
  }

  @override
  String get timelineApplyLevels => '应用音量设置';

  @override
  String get timelineLevelsNamed => '播放顺序音量已更新。使用保存更改来保留它们。';

  @override
  String get timelineLevelsWorking => '播放顺序音量已更新。保存时间线以保留它们。';

  @override
  String get timelineAddSavedHint => '将已保存的区块添加到播放顺序即可播放。';

  @override
  String get timelineKeepCurrent => '保留为当前时间线';

  @override
  String get timelineSave => '保存时间线';

  @override
  String get timelineSaveNamed => '另存为命名会话';

  @override
  String get timelinePlay => '播放时间线';

  @override
  String timelineTemplate(String title) {
    return '基于 $title 自定义';
  }

  @override
  String get timelineIntro => '制作可重复使用的区块，然后按所需顺序添加。同一区块添加两次，就会播放两次。';

  @override
  String get timelineImported => '已导入的时间线。播放时不会替换当前草稿。';

  @override
  String get timelineCustomCopy => '自定义副本。开始时仅包含此模板的区块。播放时不会替换当前草稿。';

  @override
  String get timelineName => '时间线名称';

  @override
  String get timelineLimit => '总时长限制（可选）';

  @override
  String get timelineLimitExample => '例如 15:00';

  @override
  String get timelineLimitHelp => '留空以完整播放所有区块。';

  @override
  String get timelineEnding => '结束方式';

  @override
  String get timelineNoSignal => '无附加信号';

  @override
  String get timelineLeaveAsleep => '保持睡眠';

  @override
  String get timelineWakingSignal => '唤醒 C1 信号';

  @override
  String get timelineWakingTail => '在最后这段时间播放唤醒信号';

  @override
  String get timelineTimeFormat => '秒数或分钟:秒';

  @override
  String get timelineWakingHelp =>
      '例如 30 或 1:00。信号会在最后一个可播放区块内淡入淡出，不增加时长，也不添加语音指令。';

  @override
  String get timelineLegacyHelp => '此时间线已有精确时序标记。可以保留标记，或改用距结束的时长。';

  @override
  String get timelineUseLastDuration => '改用最后区块的时长';

  @override
  String get timelineWakingReturnComplete => '唤醒返回完成';

  @override
  String get timelineCloserStarts => '结束语开头的第一个词开始';

  @override
  String get timelineCloserEnds => '结束语最后一个词结束';

  @override
  String get timelineMarkerExample => '例如 1:35';

  @override
  String get timelinePortability => '导出时间线或选择封面';

  @override
  String get timelineOrder => '播放顺序';

  @override
  String get timelineNoBlocks => '尚未添加播放项目。请制作区块或从媒体库选择区块。';

  @override
  String timelineTotal(String duration) {
    return '时长限制前的总时长：$duration';
  }

  @override
  String timelineNumberedBlock(int number, String title) {
    return '$number. $title';
  }

  @override
  String timelineMoveUp(int number) {
    return '上移区块 $number';
  }

  @override
  String timelineMoveDown(int number) {
    return '下移区块 $number';
  }

  @override
  String timelineEditBlock(int number) {
    return '编辑区块 $number';
  }

  @override
  String timelineRemoveBlock(int number) {
    return '移除区块 $number';
  }

  @override
  String get timelineReusable => '可重复使用的构建区块';

  @override
  String get timelineSavedStay => '已保存的区块保留在媒体库中，直至您选择使用。';

  @override
  String get timelineEditsLocal => '此处的编辑不会更改已添加到时间线中的区块。';

  @override
  String get timelineNewBlock => '新建构建区块';

  @override
  String get timelineNoMedia => '在新区块中选择官方 Focus 声底，或将本地音频添加到媒体库。';

  @override
  String timelineEditSaved(String title) {
    return '编辑已保存的区块 $title';
  }

  @override
  String timelineAddedNumber(String title, int number) {
    return '已将 $title 添加为区块 $number。';
  }

  @override
  String timelineAddSaved(String title) {
    return '将 $title 添加到播放顺序';
  }

  @override
  String timelineRemoveSaved(String title) {
    return '移除已保存的 $title';
  }

  @override
  String get timelineErrorTimingMethod => '请选择一种唤醒 C1 时序方式。';

  @override
  String get timelineErrorMarkerOrder => '将结束语置于唤醒返回之后，并将结束语的最后一个词置于结束语开始之后。';

  @override
  String get timelineErrorIncomplete => '时间线时序不完整。';

  @override
  String timelineErrorSweepLength(String title) {
    return '“$title”的扫频需要衔接前有 30 秒，并在下一区块中保留 4 秒。';
  }

  @override
  String timelineErrorSweepOverlap(String title) {
    return '“$title”之后的扫频与另一扫频或时长限制重叠。请调整时间线或关闭扫频。';
  }

  @override
  String get timelineErrorFinalExit => '若要让会话保持睡眠，请关闭最后一个区块的退出信号。';

  @override
  String timelineErrorExitSweep(String title) {
    return '“$title”中的退出信号与立体声扫频重叠。';
  }

  @override
  String timelineErrorExitWaking(String title) {
    return '“$title”中的退出信号与会话的唤醒返回重叠。';
  }

  @override
  String get timelineErrorSleepBlock =>
      '最后一个可播放区块为 Focus 20 睡眠阶段。请选择保持睡眠，或添加清醒结束阶段。';

  @override
  String get timelineErrorWakingSweep => '唤醒信号会与立体声扫频重叠。请缩短其时长或关闭扫频。';

  @override
  String get timelineErrorFinalBlock => '请为唤醒 C1 信号添加最后一个区块。';

  @override
  String timelineErrorNeedTail(String duration) {
    return '唤醒 C1 需要在最后一个语音词之后有 30 秒。请增加或允许至少 $duration 秒，或关闭此信号。';
  }

  @override
  String get timelineErrorC1Sleep =>
      '唤醒 C1 不能在 Focus 20 睡眠区块期间或之前运行。请将唤醒返回放在该区块之后，或选择保持睡眠。';

  @override
  String get timelineErrorC1Sweep => '唤醒 C1 与立体声扫频重叠。请调整结束时序或关闭该扫频。';

  @override
  String get timelineErrorTooLarge => '时间线媒体库过大。';

  @override
  String get timelineErrorInvalid => '此时间线项目的格式无效。';

  @override
  String get timelineErrorIdentity => '个人功能标识无效。';

  @override
  String timelinePercent(int number) {
    return '$number%';
  }

  @override
  String get timelineErrorNamedAudio => '请先恢复缺失的音频，再保存此会话。';

  @override
  String get timelineErrorNamedCover => '请先恢复已保存的封面图片，再编辑此会话。';

  @override
  String get timelineErrorNamedSize => '此会话配方过大。';

  @override
  String get timelineErrorNamedIdentity => '已保存的会话与其 ID 不匹配。';

  @override
  String settingsLocationSemantics(String path) {
    return '位置：$path';
  }

  @override
  String get reminderCustomEditTitle => '编辑自定义检验';

  @override
  String get reminderCustomEditorHelp =>
      '使用可以安全完成、无需用力或冒险的检验。自定义文字保留在此设备上。Android 控制锁屏上是否显示通知详情。';

  @override
  String get reminderCustomNameLabel => '检验名称';

  @override
  String get reminderCustomPromptLabel => '检验内容';

  @override
  String get reminderCustomUse => '使用此检验';

  @override
  String get reminderCustomInvalid => '请为检验输入简短名称及一行操作说明。';

  @override
  String get backupPrepareSpaceLow => '可用空间不足，无法准备此备份。请释放空间后重试。';

  @override
  String get backupSelectedSpaceLimit => '选定的备份文件超出了临时准备空间限制。';

  @override
  String get backupPrepareSpaceUnavailable => '无法检查准备此备份所需的空间。';

  @override
  String get backupPrepareSelectedSpaceUnavailable => '无法检查准备选定备份项目所需的空间。';

  @override
  String get backupRestoreSpaceUnavailable => '无法检查恢复此备份所需的空间。请重新审核。';

  @override
  String backupRestoreSpaceRetry(int extraMiB) {
    return '可用空间不足，无法恢复。请至少释放 $extraMiB MiB，再重试此次审核。无需重新打开备份。';
  }

  @override
  String get workingMixSaved => '混音已保存在此设备上。';

  @override
  String get workingMixTimingInvalid => '保存前请检查语音片段时序。';

  @override
  String get workingMixSaveFailed => '无法保存混音。';

  @override
  String get sessionUiNeedName => '请输入会话名称。';

  @override
  String get sessionUiPickerFile => '系统选择器返回了意外的文件。';

  @override
  String get sessionUiCoverImage => '封面图片';

  @override
  String get sessionUiCoverReady => '封面已就绪。可应用封面或将其包含在会话 ZIP 中。';

  @override
  String get sessionUiCoverOpenFailed => '无法打开该封面图片。';

  @override
  String sessionUiCompactExported(String size, String fullSize) {
    return '已导出精简会话：$size，而非 $fullSize。';
  }

  @override
  String sessionUiFullExported(String size) {
    return '已导出包含完整音频源的会话（$size）。无可用的经验证更小副本。';
  }

  @override
  String get sessionUiExported => '会话已导出。';

  @override
  String get sessionUiRestoreSources => '导出当前会话前请恢复所有音频源。';

  @override
  String get sessionUiZipCoverFailed => '无法为此 ZIP 创建封面。';

  @override
  String get sessionUiFileType => 'OCF 会话';

  @override
  String get sessionUiExportCancelled => '导出已取消。';

  @override
  String get sessionUiExportFailed => '无法完成会话导出。请检查目标位置和可用空间。';

  @override
  String get sessionUiAudioNeedBlock => '导出音频前，请将区块添加到播放顺序。';

  @override
  String get sessionUiCoverPrepareFailed => '无法准备会话封面。';

  @override
  String get sessionUiFlacType => 'FLAC 音频';

  @override
  String get sessionUiAudioCancelled => '音频导出已取消。';

  @override
  String get sessionUiNameExists => '已存在同名文件。请选择新名称。';

  @override
  String get sessionUiFlacSaved => 'FLAC 音频已保存。';

  @override
  String get sessionUiAudioSaveFailed => '无法保存音频。';

  @override
  String get sessionUiAudioExportFailed => '无法导出音频。请检查音频源和可用空间。';

  @override
  String get sessionUiImportCancelled => '导入已取消。';

  @override
  String get sessionUiChoosePack => '请选择会话 JSON 或 ZIP。';

  @override
  String sessionUiVerifiedFiles(int count) {
    return '此会话中有 $count 个经验证的音频文件。';
  }

  @override
  String sessionUiOrderedBlocks(int count) {
    return '$count 个有序时间线区块';
  }

  @override
  String get sessionUiImportedCover => '已导入会话的封面';

  @override
  String get sessionUiRelinkSources => '缺少音频源。请在媒体库中添加匹配的文件以重新关联：';

  @override
  String get sessionUiNoAutoPlay => '这会打开会话，但不会开始播放。';

  @override
  String get sessionUiImport => '导入会话';

  @override
  String get sessionUiImportFailed => '无法导入此会话。媒体库中的任何内容都未被替换。';

  @override
  String get sessionUiMixRecipe => '配方保存混音设置。会话 ZIP 包含封面及仅在下方选择的音频。';

  @override
  String get sessionUiTimelineRecipe =>
      '配方保存播放顺序。请包含下方的全部音频，以便无需原文件即可离线播放 ZIP。';

  @override
  String get sessionUiSelectedCover => '已选择的会话封面';

  @override
  String get sessionUiGeneratedCover => '封面：根据此会话生成';

  @override
  String get sessionUiChooseCover => '选择封面图片';

  @override
  String get sessionUiWillGenerateCover => '此会话将使用自动生成的封面。';

  @override
  String get sessionUiUseGeneratedCover => '使用生成的封面';

  @override
  String get sessionUiApply => '应用于当前会话';

  @override
  String get sessionUiInclude => '将此音频包含在 ZIP 中';

  @override
  String get sessionUiPreferCompact => '优先使用更小的会话 ZIP';

  @override
  String get sessionUiCompactHelp =>
      '在保持播放效果且节省空间时，仅复制使用的声底范围。语音片段和需要完整循环的声底仍保留完整。关闭该选项可包含完整的文件。';

  @override
  String get sessionUiNeedFullAudio => '包含全部会话音频后才能使用此选项。';

  @override
  String get sessionUiExportJson => '导出配方 JSON';

  @override
  String get sessionUiExportZip => '导出会话 ZIP';

  @override
  String get sessionUiExportFlac => '导出合并音频（FLAC）';

  @override
  String get sessionUiFlacHelp => '含会话封面的单个音频文件。使用 ZIP 可保持会话可编辑。';

  @override
  String get sessionUiAudioCancelling => '正在取消音频导出…';

  @override
  String get sessionUiCancelAudio => '取消音频导出';

  @override
  String get sessionUiOpenPack => '打开配方 JSON 或会话 ZIP';

  @override
  String get sessionUiWorking => '正在处理会话文件';

  @override
  String get sessionUiRendering => '正在渲染合并音频';

  @override
  String get sessionUiSaveSession => '保存会话';

  @override
  String get sessionUiNamedMixFailed => '无法保存命名混音。草稿已保留。';

  @override
  String get sessionUiMissingToPlay => '请恢复缺失的音频后播放此会话。';

  @override
  String get sessionUiSavedMissing => '此已保存的会话缺失。';

  @override
  String get sessionUiPlayerNotReady => '播放器尚未就绪。请稍后重试。';

  @override
  String get sessionUiNeedMixSource => '请先添加音频源，再保存此混音。';

  @override
  String get sessionUiProtectedImport => '此会话包含受保护的导入文件。';

  @override
  String get sessionUiUnsafeRemoval => '此会话包含无法安全移除的文件。';

  @override
  String get sessionUiStorageUnavailable => '已保存会话的存储不可用。';

  @override
  String get sessionUiRecipeUnavailable => '已保存的会话配方不可用。';

  @override
  String get sessionUiUnsupportedRecipe => '不受支持的 OCF 会话配方。';

  @override
  String get sessionUiInvalidRecipe => '无效的 OCF 会话配方。';

  @override
  String get sessionUiInvalidZip => '无效或不受支持的 OCF 会话 ZIP。';

  @override
  String get sessionUiArtworkSize => '请选择小于 8 MB 的图片。';

  @override
  String get sessionUiArtworkType => '请选择小于 8 MB 的 PNG 或 JPEG 图片。';

  @override
  String get sessionUiSavedMixDuplicate => '已存在完全相同的已保存混音。请修改名称或混音设置。';

  @override
  String get mixUiRecorded => '已录制声底或完整录音';

  @override
  String get mixUiSpoken => '语音片段';

  @override
  String get mixUiGenerated => '背景声音';

  @override
  String get mixUiSource => '音频源';

  @override
  String mixUiLevel(String amount) {
    return '音轨层音量：$amount';
  }

  @override
  String mixUiLevelMuted(String amount) {
    return '音轨层音量：$amount（静音）';
  }

  @override
  String mixUiLayerLevel(String layer) {
    return '$layer 音量';
  }

  @override
  String mixUiMute(String layer) {
    return '将 $layer 静音';
  }

  @override
  String mixUiUnmute(String layer) {
    return '取消 $layer 静音';
  }

  @override
  String get mixUiOff => '关闭';

  @override
  String get mixUiMissing => '缺失的音频源';

  @override
  String get mixUiRepeatGap => '间隔后重复';

  @override
  String get mixUiLoopWhole => '循环整个文件';

  @override
  String get mixUiCrossfade => '环境声循环交叉淡化';

  @override
  String get mixUiCrossfadeHelp => '每次循环衔接时混合最多 0.2 秒。';

  @override
  String get mixUiFirstClip => '首段语音片段等待时间（秒）';

  @override
  String get mixUiGap => '片段结束后的间隔（秒）';

  @override
  String get mixUiSecondsRange => '0 至 86,400 秒';

  @override
  String get mixUiInvalidSeconds => '请输入有效的秒数。';

  @override
  String get mixUiInstructions =>
      '在上方添加文件，并为每个声音层选择音频源。背景声音层可播放噪声、雨声或海浪声，而不替换其他声音层。完整录音不会被分离成独立音轨。';

  @override
  String get mixUiNextMix => '各声音层音量将应用于下一次播放的自定义混音。';

  @override
  String get mixUiLiveMix => '各声音层音量会更新正在播放的混音和草稿。';

  @override
  String get mixUiSaveDevice => '将混音保存在此设备上';

  @override
  String get mixUiWhite => '白噪声';

  @override
  String get mixUiPink => '粉红噪声';

  @override
  String get mixUiBrown => '棕色噪声';

  @override
  String mixUiPercent(int number) {
    return '$number%';
  }

  @override
  String mixUiPercentSpoken(int number) {
    return '百分之 $number';
  }

  @override
  String get sessionUiTrimPreview => '裁剪预览';

  @override
  String get sessionUiBedChanged => '选定的声底或已保存的会话已更改。';

  @override
  String get officialEnglishRecording => '英语官方录音';

  @override
  String get projectLinksSourceLabel => '项目应用源代码';

  @override
  String get projectLinksSourceDetails => '在 GitHub 阅读代码或贡献更改。';

  @override
  String get projectLinksIssuesLabel => '问题和功能建议';

  @override
  String get projectLinksIssuesDetails => '报告错误或讨论应用改进。';

  @override
  String get projectLinksDiscordDetails => '认识其他收听者、提问并分享想法。';

  @override
  String get projectLinksBrowserFailed => '无法打开浏览器。请复制链接后自行打开。';

  @override
  String get projectLinksCopied => '链接已复制。';

  @override
  String get projectLinksCopyFailed => '无法复制链接。地址显示在上方。';

  @override
  String get projectLinksReport =>
      '报告错误时，请提供应用版本、预期结果和实际发生的情况。请勿包含私人录音及其他个人信息。';

  @override
  String projectLinksOpen(String label) {
    return '打开 $label';
  }

  @override
  String projectLinksCopy(String label) {
    return '复制 $label 链接';
  }

  @override
  String get tourTitle => '快速导览';

  @override
  String tourGreeting(String appName) {
    return '欢迎使用 $appName';
  }

  @override
  String get tourIntroduction => '从官方录音开始，或制作自己的会话。无需创建账户。';

  @override
  String get tourPlayBody =>
      '浏览官方录音，打开收藏以查看已保存的录音、时间线和快速播放配置快捷方式，或使用快速播放来播放 Focus 声底和自己的音频，并可选择循环和背景声音。在支持的平台上，可从正在播放打开可视化器。保存离线副本以便稍后收听。独立调整音频源和背景音量。选择自定义背景文件或内置声音。';

  @override
  String get tourLibraryBody =>
      '从设备添加 WAV、FLAC、MP3 或 M4A 文件。Android 和 Linux 也接受兼容的 OGG 文件。M4A 和 OGG 在本地解码为 WAV，可能占用更多存储空间。在自定义会话或肯定语中重复使用录音。导入的音频和录音保留在此设备上。';

  @override
  String get tourCreateBody =>
      '使用可重复使用的区块制作时间线，并可选择背景声音、过渡音、声底淡化、结束淡化和定时静默区块。新的带声底区块默认循环播放。制作带引导准备的可编辑 Focus 旅程，或创建并分享您自己的自定义 OCF 功能。使用个人功能模板可录制共享部分一次并反复使用。';

  @override
  String get tourSettingsBody =>
      '选择外观或应用语言（如可用）。管理音频下载、练习提醒、备份和会话导出。GitHub 预览版可从关于 OCF 检查更新；商店安装的版本通过对应商店更新。';

  @override
  String get diagAndroidExitInfo =>
      '在 Android 11 或更高版本上，报告审核仅可包含自最近一次主动启用诊断以来由系统报告的近期 OCF 退出事件。不包含原始追踪信息。';

  @override
  String get diagAndroidExitHeading => '自主动启用以来 Android 报告的近期应用退出：';

  @override
  String get diagAndroidExitNone => '未记录匹配的近期应用退出。';

  @override
  String get diagEnable => '启用诊断';

  @override
  String get diagConsentFailed => '无法保存诊断偏好设置。此次会话已关闭数据收集；请检查存储后重试。';

  @override
  String get diagConsentRevoked => '诊断已关闭。此报告不再可用。';

  @override
  String get timelineEndFadeLabel => '时间线结束淡化';

  @override
  String get timelineEndFadeOff => '关闭（现有结束方式）';

  @override
  String get timelineEndFadeHelp =>
      '在自然结束时淡出整个混音。提前到达时长限制时仍沿用原有淡化方式。请在唤醒信号、Focus 扫频和过渡音之后预留空间。';

  @override
  String get timelineEndFadeRange => '结束淡化必须为 1 至 300 秒。';

  @override
  String get timelineEndFadeLong => '结束淡化时长超过时间线。';

  @override
  String get timelineEndFadeSignalOverlap =>
      '结束淡化与唤醒信号或 Focus 扫频重叠。请缩短淡化或添加后续区块。';

  @override
  String get timelineEndFadeTransitionOverlap => '结束淡化与过渡音重叠。请缩短淡化或添加后续区块。';

  @override
  String segBedMeasuredLength(String duration) {
    return '已包含的声底时长：$duration';
  }

  @override
  String segBedRemainingLength(String duration) {
    return '从选定起点可用：$duration';
  }

  @override
  String get segBedHoldLoops => '保持时长超过声底。声底将循环播放。';

  @override
  String get segBedHoldEnds => '保持时长超过声底。声底将提前结束。';

  @override
  String get segBedCompactExceeds => '保持时长超出已包含的精简音频。请按需恢复完整声底或缩短保持时长。';

  @override
  String get helpPlayFavorites =>
      '在播放中打开收藏，可同时查看官方录音、已保存的自定义时间线和快速播放收藏。使用官方录音的心形图标或创建 → 已保存的会话中的心形图标，添加或取消收藏。打开收藏只会审核其详情，不会开始播放，也不会更改当前时间线。收藏保留在此设备上，并随相关备份类别一同移植。';

  @override
  String get helpTelevisionTitle => 'Android TV 和 Google TV';

  @override
  String get helpTelevisionNavigation =>
      '在兼容的 Android TV 或 Google TV 设备上，使用遥控器方向键突出显示控件，按中央选择键激活。上下方向键切换控件；左右方向键调节已聚焦的音量滑块或播放进度滑块。返回键回到上一屏幕。如果可选的全屏可视化器隐藏了控件，按方向键或选择键即可重新显示。';

  @override
  String get helpTelevisionStorage =>
      '在播放页面打开官方录音或快速播放，在媒体库中打开已保存的项目。 联网时先下载需要的录音或 Focus 声底，再离线使用已保存的音频。部分电视没有系统文件选择器或麦克风。导入文件、选择备份文件和录音取决于设备是否支持这些功能；已保存或下载的音频仍可播放。如果电视支持，请使用立体声耳机，并在练习前进行立体声测试。iPhone 或 iPad 安装版本并不是 Apple TV 应用。';

  @override
  String get helpTimelineEndFade =>
      '时间线结束淡化会在自然结束时轻缓淡出整个混音。提前到达时长限制时仍沿用原有淡化方式。请在唤醒信号、Focus 扫频和过渡音之后预留空间。新的带声底区块默认循环；编辑器显示已包含的声底时长和从所选起点可用的时长，帮助您决定循环或让声底结束。已保存的选项保持不变。';

  @override
  String get timelineLinkedEditor => '关联区块编辑器';

  @override
  String get timelineLinkedConvertHelp =>
      '将此时间线转换为关联定义和放置实例？现有区块仍保持独立；可主动添加关联用法。保存时间线前不会保存任何内容。';

  @override
  String get timelineLinkedContinue => '继续';

  @override
  String get timelineLinkedActive => '关联模式已启用。在关联区块编辑器中编辑内容、实例时序和衔接。';

  @override
  String get timelineLinkedEditContent => '编辑共享内容';

  @override
  String timelineLinkedSharedEdit(int count) {
    return '此定义有 $count 个关联用法。编辑其内容会更改全部用法；若只想编辑一个，请制作独立副本。';
  }

  @override
  String get timelineLinkedCopyPreset => '复制已保存的区块定义';

  @override
  String get timelineLinkedOrderChange => '正在更改播放顺序';

  @override
  String timelineLinkedRemoveJoins(int count) {
    return '此更改会移除 $count 处放置实例不再相邻的衔接。不会自动移动到其他区块对。';
  }

  @override
  String get timelineLinkedKeep => '保留关联编排';

  @override
  String get timelineLinkedHelp =>
      '定义保存内容。每个关联实例都有各自的时长和退出信号；每对相邻实例都有各自的过渡音、淡化和 Focus 扫频。';

  @override
  String get timelineLinkedDefinitions => '区块定义';

  @override
  String get timelineLinkedNewDefinition => '新建可重复使用的定义';

  @override
  String timelineLinkedUses(int count) {
    return '关联用法：$count';
  }

  @override
  String get timelineLinkedAddOccurrence => '添加关联实例';

  @override
  String get timelineLinkedDeleteDefinition => '删除未使用的定义';

  @override
  String get timelineLinkedEditTiming => '编辑实例时序';

  @override
  String get timelineLinkedClone => '制作独立副本';

  @override
  String timelineLinkedJoinTo(String title) {
    return '衔接至 $title';
  }

  @override
  String get timelineLinkedEditJoin => '编辑衔接';

  @override
  String get timelineLinkedInherit => '使用时间线默认设置';

  @override
  String get timelineLinkedExplicitFade => '指定淡化时长';

  @override
  String get timelineLinkedFadeRange => '0.25 至 10 秒。自动采用现有衔接方式。';

  @override
  String get helpLinkedTimeline =>
      '在创建 → 时间线中打开关联区块编辑器。转换后现有区块仍保持独立。添加关联实例，以不同时长重复使用内容；若仅需更改单个用法，请先制作独立副本。衔接仅适用于其有序相邻区块对；重新排序可能在确认后移除衔接。新的带声底区块默认循环播放，现有选项保持不变。保存时间线以保留编排，或导出可移植会话；旧版应用无法读取关联编排。';

  @override
  String get timelineLinkedKeepTiming => '保留时序';

  @override
  String get timelineLinkedKeepJoin => '保留衔接';

  @override
  String get fjFocus => 'Focus';

  @override
  String get fjInvalidFields => '请先修正突出显示的字段。';

  @override
  String get fjLocalBed => '用户自有声底';

  @override
  String get fjOperationFailed => '无法完成此旅程操作。';

  @override
  String get fjPreparationFailed => '无法准备此组件。请选择或录制本地旁白。';

  @override
  String get fjInvalidTime => '请输入有效的秒数时长。';

  @override
  String get fjChoose => '选择';

  @override
  String get fjPreparationChoice => '准备方式选项';

  @override
  String get fjPreparationMode => '准备模式';

  @override
  String get fjGuided => '引导旁白';

  @override
  String get fjSilent => '静默间隔';

  @override
  String get fjResolveShared => '设置确切的共享旁白';

  @override
  String get fjSharedUnavailable => '此选项和语言没有获准使用的共享音频源。请选择或录制本地旁白。';

  @override
  String get fjRecordLocal => '录制本地旁白';

  @override
  String get fjNeedsNarration => '请选择或录制此组件的旁白。';

  @override
  String get fjMissingNarration => '选定的旁白缺失';

  @override
  String get fjLocalNarration => '选择或替换本地旁白';

  @override
  String get fjGuidedDuration => '时长（秒，留空则跟随旁白）';

  @override
  String get fjDurationSeconds => '时长（秒）';

  @override
  String get fjNotSaved => '未保存在本地';

  @override
  String get fjUnavailableBed => '选定的声底不可用';

  @override
  String get fjMoveEarlier => '前移';

  @override
  String get fjMoveLater => '后移';

  @override
  String get fjRemoveHold => '移除保持阶段';

  @override
  String get fjLevel => 'Focus 级别';

  @override
  String get fjSleep20 => '明确的 Focus 20 睡眠保持阶段；不使用 Focus 声底。';

  @override
  String get fjNoCatalogBed => '此级别没有固定发布的声底。请选择用户自有声底或更改级别。';

  @override
  String get fjBed => '确切声底或变体';

  @override
  String get fjExperimentalAccept => '我选择使用此实验性配置。';

  @override
  String get fjBedGain => '声底音量';

  @override
  String get fjSweep => '立体声运动至下一保持阶段';

  @override
  String get fjSweepEligibility => '可选的定向立体声运动，独立于声底。需要充分的过渡时间。';

  @override
  String get fjHoldSeconds => '保持时长（秒）';

  @override
  String get fjLimit => '总时长限制（秒，0 为完整旅程）';

  @override
  String get fjFade => '声底过渡秒数（留空则自动）';

  @override
  String get fjBackground => '背景环境声';

  @override
  String get fjNone => '无';

  @override
  String get fjTransitionCue => '过渡开始提示音';

  @override
  String get fjEnding => '结束方式';

  @override
  String get fjEndingUnchanged => '不添加唤醒信号';

  @override
  String get fjLeaveAsleep => '保持睡眠';

  @override
  String get fjWakeC1 => '用 C1 唤醒';

  @override
  String get fjWakingSeconds => '唤醒信号时长（秒）';

  @override
  String get fjTitle => '制作 Focus 旅程';

  @override
  String get fjName => '旅程名称';

  @override
  String get fjNameRequired => '请输入旅程名称。';

  @override
  String get fjPreparation => '准备阶段';

  @override
  String get fjPreparationHelp => '完整引导准备为起始选择。请选择实际旁白，或明确自定义各组件。';

  @override
  String get fjProgression => '无引导 Focus 渐进流程';

  @override
  String get fjTarget => '目标 Focus 级别';

  @override
  String get fjUseProgression => '使用推荐的渐进流程';

  @override
  String get fjAddHold => '添加保持阶段';

  @override
  String get fjCustomLevel => '用户定义的保持级别（1–99）';

  @override
  String get fjAddCustomHold => '添加用户定义的保持阶段';

  @override
  String get fjSaveDraft => '保存可编辑草稿';

  @override
  String get fjReview => '审核旅程';

  @override
  String get fjReviewReady => '已审核的时间线就绪。';

  @override
  String get fjSecondsUnit => '秒';

  @override
  String get fjTotal => '可播放时长';

  @override
  String get fjContinue => '继续使用已审核的时间线';

  @override
  String get fjPartBodyComfort => '安定下来';

  @override
  String get fjPartPreparation => '转化箱';

  @override
  String get fjPartRelaxation => '放松';

  @override
  String get fjPartResonantTuning => '共振调谐';

  @override
  String get fjPartEnergyBall => '能量球';

  @override
  String get fjPartFocusTen => '进入 Focus 10';

  @override
  String get fjOptionFull => '完整';

  @override
  String get fjOptionShort => '简短';

  @override
  String get fjOptionReminder => '提醒';

  @override
  String get fjOptionOff => '省略';

  @override
  String get fjBackgroundWhite => '白噪声';

  @override
  String get fjBackgroundPink => '粉红噪声';

  @override
  String get fjBackgroundBrown => '棕色噪声';

  @override
  String get fjBackgroundRain => '雨声';

  @override
  String get fjBackgroundOcean => '海洋声';

  @override
  String get fjCueChime => '风铃音';

  @override
  String get fjCueGong => '锣声';

  @override
  String get fjJourneysTitle => 'Focus 旅程';

  @override
  String get fjNewJourney => '新建 Focus 旅程';

  @override
  String get fjImportJourney => '导入可编辑旅程';

  @override
  String get fjExportJourney => '导出可编辑配方';

  @override
  String get fjRemoveJourney => '删除已保存的旅程';

  @override
  String get fjConfirmRemove => '仅删除此可编辑草稿？其音频及已保存的时间线仍会保留。';

  @override
  String get fjEmptyJourneys => '尚未保存可编辑的 Focus 旅程。';

  @override
  String get fjSaveImported => '保存已导入的草稿';

  @override
  String get fjImportReview => '审核导入的准备阶段和 Focus 顺序。审核或播放前，本地音频必须可用且经过验证。';

  @override
  String get fjLocalReferencesOnly => '可编辑的 JSON 仅包含选项和音频引用。不包含音频，也不会开始播放。';

  @override
  String get fjSaved => '可编辑旅程已保存。';

  @override
  String get fjExported => '可编辑配方已导出。';

  @override
  String get fjCancelled => '操作已取消。';

  @override
  String get fjInvalidRecipe => '无法读取或保存此可编辑旅程配方。';

  @override
  String get fjSourceVerificationFailed => '某个音频源缺失或已更改。请恢复确切的本地音频源后继续。';

  @override
  String get fjSharedChoiceUnavailable => '确切的共享录音尚未就绪。请录制缺失的提示，或选择本地旁白。';

  @override
  String get fjReviewInvalid => '请在审核前检查选定的本地音频、确切的共享录音、保持阶段时长、过渡及结束方式。';

  @override
  String fjMissingBed(int level) {
    return '播放前请选择确切的 Focus $level 声底。不会替换为备用声底。';
  }

  @override
  String fjMissingNarrationFor(String part) {
    return '请选择或录制 $part 的实际旁白，或明确选择静默或省略。';
  }

  @override
  String get fjFileType => 'OCF Focus 旅程配方';

  @override
  String get fjCueAllJoins => '选定的提示音在时间线区块衔接处发声，包括准备阶段。';

  @override
  String get cfTitle => '创建自定义 OCF 功能';

  @override
  String get cfShelf => '自定义 OCF 功能';

  @override
  String get cfNew => '新建自定义功能';

  @override
  String get cfImport => '导入功能配方';

  @override
  String get cfExport => '导出功能配方';

  @override
  String get cfEmpty => '尚未保存自定义功能。';

  @override
  String get cfCommunity => '自定义或社区功能，非 OCF 官方功能。';

  @override
  String get cfTextOnly => '配方包含您确切的措辞和提示词，不包含录音、本地路径或官方掌握状态。分享前请审核。';

  @override
  String get cfSourceUnavailable =>
      '此脚本语言或修订版本所对应的确切起始模板不可用。可以审核或导出文字配方；录音仍不可用。';

  @override
  String get cfSaveRevision => '单独保存此新修订版本';

  @override
  String get cfAlreadySaved => '此确切修订版本已保存。';

  @override
  String get cfRevisionNotice => '此功能另有已保存的修订版本。保存此版本会保留现有修订版本。';

  @override
  String get cfRecipeSaved => '功能配方已保存。';

  @override
  String get cfRecipeExported => '功能配方已导出。';

  @override
  String get cfFileType => 'OCF 自定义功能 JSON 配方';

  @override
  String get cfEdit => '编辑功能措辞';

  @override
  String get cfPrepare => '准备自定义功能录音';

  @override
  String get cfReview => '审核功能';

  @override
  String get cfName => '功能名称';

  @override
  String get cfDescription => '描述（可选）';

  @override
  String get cfCues => '功能提示词';

  @override
  String get cfAddCue => '添加提示词';

  @override
  String get cfRemoveCue => '移除提示词';

  @override
  String get cfCueRole => '提示词用途或角色';

  @override
  String get cfDisplayCue => '显示的提示词';

  @override
  String get cfSpokenCue => '朗读的提示词';

  @override
  String get cfPronunciation => '发音（可选）';

  @override
  String get cfUsedIn => '在这些章节中使用';

  @override
  String get cfOrderedSections => '默认有序会话区块';

  @override
  String get cfSave => '保存功能配方';

  @override
  String get cfInvalidDraft => '请检查名称、全部三段脚本、提示词字段及引用。';

  @override
  String get cfFileFailed => '无法打开、验证或导出此功能配方。已保存的配方未更改。';

  @override
  String get cfSaveBeforeRecording => '请先保存审核过的功能配方，再录制任何部分。';

  @override
  String get cfInvalidTake => '录音缺失或无法验证';

  @override
  String get cfRefresh => '刷新录音';

  @override
  String get cfSaveFailed => '无法保存功能修订版本。';

  @override
  String get cfReadOnly => '审核配方文字';

  @override
  String get cfScriptLanguage => '脚本语言';

  @override
  String get cfImportReview => '保存前，请审核确切脚本、源修订版本及提示词。导入不会启动播放。';

  @override
  String get cfPreparationDefault => '使用标准引导准备';

  @override
  String get cfPreparationCustom => '为此次组装的会话自定义准备阶段';

  @override
  String get cfPreparationHelp => '更改将替换而非重复默认准备阶段。开场、主体和结束语保持不变。';

  @override
  String get cfPrepReview => '审核准备阶段';

  @override
  String get cfPrepReady => '经验证的准备阶段已就绪。';

  @override
  String get cfPrepUse => '使用已审核的准备阶段';

  @override
  String get cfPrepSessionOnly =>
      '此选项仅影响组装后的会话；共享文字配方仍保留标准起始模板。请保持 Focus 10 进入阶段有引导。';

  @override
  String get cfHelpTemplates =>
      '在创建中选择创建自定义 OCF 功能，提供名称、开场、主体、结束语及提示词。审核默认区块，保存文字配方，并录制所需措辞。共享措辞可重复使用与之完全匹配的已采纳录音。准备标准引导内容，或明确为组装的会话自定义准备阶段，选择本地 Focus 10 和 Focus 11 声底及结束方式，然后在时间线中审核。自定义功能独立于官方掌握进度。可从自定义功能列表导出或导入审核过的文字配方；音频和编译后的会话采用现有的独立导出选项。';

  @override
  String get fjHelpTemplates =>
      '在创建中选择制作 Focus 旅程。从完整引导准备开始，调整各组件，再选择有序的无引导 Focus 保持阶段及其时长。审核前必须有确切的本地旁白和声底可用。不受支持的级别需要明确选择用户自有声底；绝不会以其他级别替代。可保存可编辑旅程，并从旅程列表审核、导入或导出配方 JSON。从审核过的旅程继续到普通时间线编辑器。用户指定的立体声运动可与任意选定声底搭配使用，并非经验证的频率过渡。匹配的已下载目录声底可在确切身份审核后选择为目录预设。引导准备默认采用所选旁白的时长；可明确设置固定时长，或调整时长以适应语音来恢复自动计时。向更高 Focus 级别过渡的保持阶段可在过渡或立体声扫移之前加入可选的计数旁白和安静计数时间。录制或选择旁白；可编辑提示文本不会生成音频。同一保持阶段不能同时使用计数提示和间隔提醒。 新的引导准备区块会预选确切的 Focus 10 底音：编号音源或本地唯一可用的确切变体，可按需移除或替换。录制本地旁白时会显示实际朗读文字，节奏指引单独呈现。能量球是以心口为中心的 OCF 准备练习，与 REBAL 不同。旅程录音属于旁白，不是肯定语。';

  @override
  String get fjPreparationBed => '准备阶段声底';

  @override
  String get fjPreparationBedHelp =>
      '可选：固定发布的 Focus 声底会设定其经验证的级别。用户自有声底没有经验证的 Focus 级别。声底在旁白下循环播放。';

  @override
  String get fjPickNarrationFile => '选择旁白音频文件';

  @override
  String get fjPickBedFile => '选择声底音频文件';

  @override
  String get fjPreparationFileHelp => '选定的音频文件会复制到媒体库，以便重新打开和导出已保存的会话。';

  @override
  String get fjBedSources => '媒体库 / Focus 预设';

  @override
  String get fjNarrationLibrary => '从媒体库选择旁白';

  @override
  String get fjSweepNoAwakeJoin => '扫频需要下一个保持阶段。';

  @override
  String get fjSweepShortJoin => '扫频需要衔接前有 30 秒，并在下一保持阶段保留 4 秒。';

  @override
  String get fjSweepOverlap => '此次扫频与上一次扫频重叠。请延长保持阶段或使用普通过渡。';

  @override
  String get fjSweepReviewBlocked => '审核已暂停：请修正突出显示的立体声扫频选择，或使用普通过渡。';

  @override
  String get fjUseRegularTransition => '使用普通过渡';

  @override
  String get fjUseRegularTransitions => '对不兼容的扫频使用普通过渡';

  @override
  String get fjUseVerifiedPreset => '使用匹配的目录预设（审核时验证）';

  @override
  String get fjPrepDurationFit => '请增加准备阶段的时长，或留空以跟随旁白。';

  @override
  String get fjHoldReviewSource => '请检查此保持阶段选定的声底、级别、时长和扫频。';

  @override
  String get segUserSweep => '用户指定的立体声运动';

  @override
  String get segUserSweepOff => '关闭';

  @override
  String get segUserSweepUp => '向上运动';

  @override
  String get segUserSweepDown => '向下运动';

  @override
  String get segUserSweepHelp =>
      '可选的定向立体声纹理，与所选音频独立。并非经验证的频率过渡。在衔接前 30 秒开始，并在下一区块的前 4 秒淡出。';

  @override
  String get fjMatchingCatalogAudio => '匹配的目录音频';

  @override
  String get fjLegacySelected => '之前选定的内容';

  @override
  String get fjLegacySourceHelp => '此现有选项会保留，但不作为此字段中的新选项提供。如果并非您想要的内容，请替换或移除。';

  @override
  String get fjClearNarration => '移除选定的旁白';

  @override
  String get fjClearBed => '移除选定的声底';

  @override
  String get audioSourceLibrary => '媒体库';

  @override
  String get audioSourcePresets => '预设';

  @override
  String get audioSourceFile => '文件';

  @override
  String get audioSourceChooseFile => '选择文件';

  @override
  String get audioSourceNone => '无（没有音频）';

  @override
  String get audioSourceNotSelected => '未选择音频';

  @override
  String get audioSourceLoading => '正在打开音频…';

  @override
  String get audioImportValidating => '正在验证音频文件…';

  @override
  String get audioImportDecoding => '正在本地解码音频…';

  @override
  String get audioImportVerifying => '正在验证解码后的音频…';

  @override
  String get audioImportSaving => '正在保存到媒体库…';

  @override
  String get audioImportStorage => '存储空间不足，无法保存解码后的音频。请释放空间后重试。此前的选择已保留。';

  @override
  String get audioImportRoleMismatch => '媒体库中已存在角色不同的此音频。请选择符合所需角色的音频；现有副本已保留。';

  @override
  String get audioImportCancelling => '正在取消导入…';

  @override
  String audioImportBytes(int amount) {
    return '已处理 $amount MiB';
  }

  @override
  String get audioSourceFailed => '无法打开音频。此前的选择已保留。';

  @override
  String get audioSourceUnavailable => '没有可用的兼容音频源。';

  @override
  String get audioSourceReplace => '替换音频';

  @override
  String get audioSourceRemove => '移除音频';

  @override
  String get managedSourceImportHelp =>
      '在此选择文件或已录制的预设会在媒体库中保留本地副本，即使随后取消编辑也是如此。 长压缩音频文件会显示本地处理进度，并可取消。再次选择内容和角色相同的音频会复用经验证的副本，无须重新解码。';

  @override
  String get localSourceTemporaryHelp => '选择文件会临时播放音频，而不将其添加到媒体库。播放开始时会清除所选文件。';

  @override
  String segUserSweepNextInvalid(String block) {
    return '对于“$block”之后的立体声运动，请添加后续区块或关闭其立体声运动。';
  }

  @override
  String get reminderAppleInstruction =>
      '在 Apple 设备上，通知仅显示通用练习提醒。点击通知可在 OCF 中打开已选现实检验。';

  @override
  String get reminderAppleBedtimeHelp =>
      '在自行选择的时钟时段内发出可选短音。OCF 不检测睡眠。专注模式、通知设置和系统音量仍然适用。操作系统可能延迟或跳过提示。';

  @override
  String get reminderApplePreviewPolicy => '试听采用当前音频输出。定时提示使用 Apple 通知和声音设置。';

  @override
  String get reminderAppleDreamHelp =>
      '一次定时通知，并附有短音。专注模式和通知设置仍然适用；无法保证精确时间及声音。';

  @override
  String get reminderAppleSchedule =>
      '每日、每小时和睡前安排按设备时钟重复。随机检验使用数量有限的队列（最多 60 个请求总数）；请定期打开 OCF 以补充队列。通知可能在 OCF 关闭时到达，具体取决于系统设置。';

  @override
  String get reminderAppleCustomUnsupported =>
      'Apple 设备目前无法安排自定义睡前音频。此次导入的设置尚未应用；备份和已保存的提醒保持不变。';

  @override
  String get reminderLinuxInstruction =>
      'Linux 通知显示通用练习提醒。如果桌面支持通知操作，点击通知可在 OCF 中打开所选检验。';

  @override
  String get reminderLinuxBedtimeHelp =>
      '在选定的时钟时段内发出可选的简短提醒。OCF 不检测睡眠。桌面系统可能忽略所选声音、延迟或跳过提醒。';

  @override
  String get reminderLinuxPreviewPolicy =>
      '如果本地声音工具可用，试听采用当前音频输出。桌面通知服务决定定时提醒是否发声。';

  @override
  String get reminderLinuxDreamHelp =>
      '在选定时间发出一次定时通知。时间及声音由桌面系统控制；登出、睡眠或关机期间可能错过提醒。';

  @override
  String get reminderLinuxSchedule =>
      '每日、每小时和睡前安排按本地时钟重复。随机检验使用数量有限的队列（最多 60 个请求总数）；请定期打开 OCF 以补充队列。发送提醒需要正在运行的用户会话及通知服务。';

  @override
  String get reminderLinuxCustomUnsupported =>
      'Linux 目前无法安排自定义睡前音频。此次导入的设置尚未应用；备份和已保存的提醒保持不变。';

  @override
  String get reminderLinuxOptIn =>
      '保存已启用的提醒会创建本地 systemd 用户计时器。OCF 无需保持开启。在卸载前或不再需要提醒时，关闭所有提醒并保存，即可移除其计时器。不使用管理员权限或网络。';

  @override
  String get reminderChecksOnOpen => '打开提醒时的检验';

  @override
  String get reminderWindowsUnavailable =>
      '练习提醒需要已安装并完成通知注册的 Windows 安装程序版本，以及可用的 Windows 通知服务。便携副本不会注册提醒。';

  @override
  String get reminderWindowsInstruction =>
      'Windows 通知显示通用练习提醒。点击通知可打开相应的练习页面及所选检验。';

  @override
  String get reminderWindowsBedtimeHelp =>
      '在所选时钟时段内发出可选的简短提醒。OCF 不检测睡眠。Windows 可能根据电源、专注模式和通知设置延迟或跳过提醒。';

  @override
  String get reminderWindowsTone =>
      'Windows 决定通知声音。OCF 内置及自定义提示音不用于 Windows 通知发送；已保存的声音选项仍保留在可移植设置中。';

  @override
  String get reminderWindowsDreamHelp =>
      '在所选时间发出一次 Windows 定时通知。声音和发送由系统控制；计算机关机时可能错过提醒。';

  @override
  String get reminderWindowsSchedule =>
      'Windows 安排最多提前 18 天的有限提醒队列，以及最多提前 30 天的一次性梦境提醒。请定期打开 OCF 刷新提醒。通知可能在 OCF 关闭时到达；如果计算机关机超过通知发送时段，Windows 可能丢弃提醒。如果通知被阻止，请在 Windows 通知设置中启用 OCF，然后重新保存。';

  @override
  String get reminderWindowsCustomUnsupported =>
      'Windows 目前无法安排自定义睡前音频。此次导入的设置尚未应用；备份和已保存的提醒保持不变。';

  @override
  String get reminderWindowsSaving =>
      '正在保存 Windows 提醒。大型提醒安排可能需要一分钟或更久。请等待结果后再保存。';

  @override
  String get reminderLibraryToneHelp =>
      '选择媒体库中独立的简短环境声或完整录音（0.05–8 秒，最多 2 MiB）、内置提示音，或兼容的 WAV、MP3、FLAC、M4A 或 OGG 文件。已接受的旁白录音、Focus 声底和打包媒体不能作为媒体库来源。OCF 会准备一份柔和的本地提示音副本，媒体库音频保持不变。试听不会启用提醒；保存后才应用。';

  @override
  String get reminderLibraryToneEmpty => '媒体库中没有兼容的简短片段。可以使用预设，或改为选择文件。';

  @override
  String get reminderBedtimePresetOnly => '此平台仅支持内置睡前提示音。目前无法安排自定义媒体库声音或文件。';

  @override
  String get reminderLinuxSessionUnavailable =>
      '标准用户会话通知总线不可用。无法保存新的提醒安排。如果用户管理器正在运行，请关闭所有提醒并保存，以移除现有 OCF 计时器。';

  @override
  String get fjCountTitle => '转换前的递增计数旁白';

  @override
  String get fjCountHelp => '可选的个人旁白和安静计数时间会增加此停留阶段的时长。背景声持续播放，计数时间结束后再进行转换。';

  @override
  String get fjCountWording => '朗读提示（可编辑；不生成音频）';

  @override
  String get fjCountWait => '安静计数时间（秒）';

  @override
  String get fjCountPairChanged => '此计数提示不再匹配当前转换。请关闭后重新设置。';

  @override
  String get fjCountIntervalConflict => '请关闭此停留阶段的间隔提醒或计数提示。';

  @override
  String get fjCountMissing => '请选择或录制自己的本地计数旁白。';

  @override
  String get fjCountTooShort => '请延长此停留阶段，使计数提示能安排在两次转换之间。';

  @override
  String get fjCountAdded => '增加的时间';

  @override
  String fjCountPrompt(int from, int to) {
    return '请从 $from 慢慢数到 $to。';
  }

  @override
  String get fjRecordPreparationPacing =>
      '录音指引（不要朗读）：按舒适的节奏朗读，段落之间留出停顿。下方文字仅用于您自己的本地录音，并非官方音轨。 翻译文字为暂定版本。';

  @override
  String get fjRecordCountPacing => '录音指引（不要朗读）：慢慢说出每个数字，并舒适地停顿。';

  @override
  String get fjRecordTuningPacing => '录音指引（不要朗读）：在开头和结尾段落之间留出时间，舒适地呼吸或哼唱。';

  @override
  String get fjRecordNoSource => '此语言和选项没有可用的作者原文。请录制自己的旁白，不表示采用任何源文本。';

  @override
  String get fjRecordRoleConflict => '此音频在您的资料库中已有其他用途。草稿已保留。请重新录制，不要更改现有片段。';

  @override
  String get directUpdateHistoryIncomplete => '完整更新历史不可用；仅显示可用的发布说明。';

  @override
  String get directUpdateOtherNotes => '维护和重复的发布说明';

  @override
  String get clRecentChanges => '近期面向用户的变更';

  @override
  String directUpdateChangesSince(String version) {
    return '自 $version 以来的变更';
  }
}

/// The translations for Chinese, using the Han script (`zh_Hans`).
class AppLocalizationsZhHans extends AppLocalizationsZh {
  AppLocalizationsZhHans() : super('zh_Hans');

  @override
  String get tabPlay => '播放';

  @override
  String get tabLibrary => '媒体库';

  @override
  String get tabCreate => '创建';

  @override
  String get tabSettings => '设置';

  @override
  String get listenHeading => '收听';

  @override
  String get listenDescription => '浏览官方录音、打开收藏，或使用自己的音频开始快速播放。';

  @override
  String get checkStereo => '检查左右声道';

  @override
  String get hideStereoTip => '隐藏立体声提示';

  @override
  String get browseOfficial => '浏览官方录音';

  @override
  String get playTabPaths => '在媒体库中使用自己添加的音频，或在创建中制作自定义会话。';

  @override
  String get personalPractice => '个人练习';

  @override
  String get affirmations => '肯定语';

  @override
  String get myMorning => '我的早晨';

  @override
  String get newToOcf => '初次使用 OCF？';

  @override
  String get quickTourDescription => '了解如何收听、创建和更改设置。';

  @override
  String get takeQuickTour => '查看快速导览';

  @override
  String get dismiss => '关闭';

  @override
  String get realityChecks => '现实检验';

  @override
  String get addAudio => '添加 WAV、FLAC、MP3 或 M4A';

  @override
  String get trimAudio => '打开音频进行裁剪';

  @override
  String get addSyntheticReference => '添加合成立体声参考信号';

  @override
  String get officialAudio => 'OCF 官方音频';

  @override
  String get templateRecordings => '模板录音';

  @override
  String get libraryEmpty => '导入或录制的音频会显示在这里。';

  @override
  String get createDescription =>
      '创建混音、时间线、可编辑的 Focus 旅程或自定义 OCF 功能。打开已保存的会话或录制自己的音频。';

  @override
  String get customMix => '自定义混音';

  @override
  String get buildMix => '制作自定义混音';

  @override
  String get buildTimeline => '制作会话时间线';

  @override
  String get playLocal => '播放本地音频或背景声音';

  @override
  String get buildPersonalFunction => '制作个人功能';

  @override
  String get acceptedTakesTitle => '管理已采纳的录音';

  @override
  String get acceptedTakesHelp =>
      '解除录音关联后，该提示将不再重复使用这段录音。录音仍保留在媒体库中，已使用它的会话不受影响。';

  @override
  String get acceptedTakesEmpty => '没有可管理的已采纳录音。';

  @override
  String get acceptedTakeUnavailable => '录音不可用';

  @override
  String acceptedTakePrompt(String prompt, String locale) {
    return '提示：$prompt · $locale';
  }

  @override
  String get acceptedTakeWording => '显示已录制的措辞';

  @override
  String get acceptedTakeUnassign => '解除录音关联';

  @override
  String get acceptedTakeUnassignTitle => '解除这段录音的关联？';

  @override
  String acceptedTakeUnassignConfirm(
    String title,
    String prompt,
    String locale,
  ) {
    return '不再将“$title”用于 $prompt 提示（$locale）？录音和现有会话仍会保留。';
  }

  @override
  String get acceptedTakeUnassigned => '已解除录音关联。录音和会话均未更改。';

  @override
  String get acceptedTakeUnassignFailed => '无法解除这段录音的关联。请检查当前关联后重试。';

  @override
  String get acceptedTakeCancel => '取消';

  @override
  String get acceptedTakeRetry => '重新加载已采纳的录音';

  @override
  String get sharedVoice => '设置共享语音';

  @override
  String get recordClip => '录制语音片段';

  @override
  String get importExportSession => '导入或导出会话';

  @override
  String get openQuickTour => '打开快速导览';

  @override
  String get listeningHelp => '收听帮助';

  @override
  String get appearance => '外观';

  @override
  String get appTheme => '应用主题';

  @override
  String get systemTheme => '跟随系统';

  @override
  String get lightTheme => '浅色';

  @override
  String get darkTheme => '深色';

  @override
  String get themeDescription => '跟随系统采用设备的浅色或深色设置。';

  @override
  String get stereoCheck => '立体声检查';

  @override
  String get practiceReminders => '练习提醒';

  @override
  String get importWebsiteBackup => '导入网站备份';

  @override
  String get backupRestore => '应用备份和恢复';

  @override
  String get manageStorage => '管理本地存储';

  @override
  String get openSessionPortability => '打开会话导入和导出';

  @override
  String get licenses => '开源许可证';

  @override
  String get nowPlaying => '正在播放';

  @override
  String get backToBrowsing => '返回浏览';

  @override
  String get preparingPlayback => '正在准备播放';

  @override
  String get playing => '正在播放';

  @override
  String get paused => '已暂停';

  @override
  String get stopped => '已停止';

  @override
  String get timerEnded => '计时结束';

  @override
  String get decodeFailed => '播放已停止。无法解码某个音频源。';

  @override
  String get localPlayback => '本地播放';

  @override
  String get localPlaybackIntro => '本地音频、立体声噪声、雨声和海浪声。不需要账户或网络连接。';

  @override
  String get importingAudio => '正在导入音频…';

  @override
  String get sessionsPortability => '会话和移植';

  @override
  String get mixLayers => '混合多个声音层';

  @override
  String get saveMix => '将混音保存为命名会话';

  @override
  String get repeatRecording => '循环整段录音';

  @override
  String get fadeSleep => '计时结束前淡出';

  @override
  String get stop => '停止';

  @override
  String get cancel => '取消';

  @override
  String get languageLabel => '应用语言';

  @override
  String get systemLanguage => '跟随设备';

  @override
  String get languageHelp => '更改应用菜单和已翻译的控件。录音语言和提示词不变。';

  @override
  String get regularLanguageHelp =>
      '西班牙语、巴西葡萄牙语、法语和简体中文包含供个人练习使用的暂定翻译文字和提示词。官方录音保持原始语言。在支持本地化通知的 Android 版本中，内置播放和提醒消息跟随应用语言，必要时使用英语。自己的文字不变。使用西班牙语、巴西葡萄牙语、法语或简体中文时，可从功能指南索引、已翻译的指南或脚本以及收听帮助中报告翻译问题。不会自动发送任何内容。';

  @override
  String get languageLoadError => '无法读取已保存的应用语言。';

  @override
  String get languageSaveError => '无法保存应用语言。请重试。';

  @override
  String get couldNotSavePreference => '无法保存该偏好设置。请重试。';

  @override
  String backToDestination(String destination) {
    return '返回$destination';
  }

  @override
  String savedTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 段已保存录音',
      one: '1 段已保存录音',
    );
    return '$_temp0';
  }

  @override
  String get guideIndexTitle => '功能指南';

  @override
  String get guideIndexButton => '功能指南和功能链';

  @override
  String get guideHowTo => '如何使用此功能';

  @override
  String get guideStackCue => '选定的组合提示词';

  @override
  String get guidePrimaryCue => '主要启动指令';

  @override
  String get guideSecondaryCue => '次要指令';

  @override
  String get guideStepsPending => '此指令尚未发布启动步骤。';

  @override
  String get guideStepsAbsent => '尚未规定启动步骤。请勿根据提示词推断操作流程。';

  @override
  String get guideDuration => '用法和时长';

  @override
  String get guideAphantasia => '适合心盲症人士的提示';

  @override
  String get guidePreparationTitle => '准备学习';

  @override
  String get guidePreparationFirst => '先进行准备';

  @override
  String get guideOpenPreparation => '打开准备学习';

  @override
  String get guidePrior => '可选的前置练习';

  @override
  String get guideEnergyPrior => '如果已经掌握，可在练习能量球时使用。也可以单独学习能量球。';

  @override
  String get guideRelated => '探索相关练习';

  @override
  String get guideNoRelated => '未列出相关练习。可以独立选择本练习。';

  @override
  String get guideRelatedOptional => '这些链接只是可选的单向建议，并非必备条件。';

  @override
  String get guideChains => '功能链';

  @override
  String get guideChainDescription => '可选的练习顺序。可以使用整个功能链，也可以选择单项练习。不会自动播放。';

  @override
  String get guideHistory => '功能变更历史';

  @override
  String guideHistoryNotes(String revision) {
    return '截至 $revision，最多显示五次规范文件源修订。不包括更早的变更或共享文件的变更，也不表示有新录音发布。';
  }

  @override
  String get guideNoHistory => '此修订版本没有可用的源修订记录。';

  @override
  String get guideOpenRecordings => '打开可用录音';

  @override
  String get guideNoRecordings => '此应用的目录中未列出已发布的录音。';

  @override
  String get guideAll => '全部功能指南';

  @override
  String get guideEnglishProse => '部分指南详情目前为英语。';

  @override
  String get guideEnglishOnly => '此功能指南尚未翻译，现以英语显示。';

  @override
  String guideNumberedEntry(int index, String title) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return '$indexString. $title';
  }

  @override
  String get browseHelp => '从列表播放最新录音，或打开会话以查看旧版和智能播放选项。保存离线副本以便稍后收听。';

  @override
  String get browseRetryFormat => '重试读取音频格式偏好设置';

  @override
  String get browseCatalogOpening => '正在打开官方目录';

  @override
  String get browseCatalogLoad => '加载官方目录';

  @override
  String get browseCatalogRefresh => '刷新目录';

  @override
  String get browseEditionDownload => '离线版本';

  @override
  String get browseExternalPreparationLearned => '官方 Human Plus 准备练习已标记为掌握';

  @override
  String get browseSearch => '搜索会话';

  @override
  String get browseFilter => '筛选会话';

  @override
  String get browseSurprise => '随机推荐';

  @override
  String get browseLearnedDescription => '显示每个会话最新的已标记版本。';

  @override
  String get browseUnlearnedDescription => '显示最新版本尚未标记为掌握的会话。';

  @override
  String get browseNoMatches => '没有符合搜索和筛选条件的会话。';

  @override
  String browseCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString 个会话',
      one: '1 个会话',
    );
    return '$_temp0';
  }

  @override
  String get browseBack => '返回会话列表';

  @override
  String browsePlayLatest(String title) {
    return '播放最新版 $title';
  }

  @override
  String browsePlayEdition(String title, String edition) {
    return '播放 $title，第 $edition 版';
  }

  @override
  String get browseAll => '全部会话';

  @override
  String get browseUnlearned => '未掌握';

  @override
  String get browseLearned => '已掌握';

  @override
  String get browseTodo => '待完成';

  @override
  String get browseFavorites => '收藏';

  @override
  String get browseNoListens => '尚未完整收听';

  @override
  String get browseListenedOnce => '已完整收听一次';

  @override
  String get browseListenedAgain => '已完整收听至少两次';

  @override
  String get detailCuesAndPractice => '提示词和练习方式';

  @override
  String get detailCues => '提示词';

  @override
  String get detailEditionLabel => '录音版本';

  @override
  String detailEditionIdentity(String edition, String locale, String voice) {
    return '第 $edition 版 · $locale · $voice';
  }

  @override
  String get detailReadingFormat => '正在读取首选音频格式…';

  @override
  String detailOriginal(String format, double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return '原始录音 · $format · $sizeString MB';
  }

  @override
  String detailFormatUnavailable(String format) {
    return '此录音没有 $format 格式。可以在下方选择其他已发布的格式。';
  }

  @override
  String detailSource(String revision) {
    return '源修订版本 $revision';
  }

  @override
  String get detailPlayOffline => '播放离线录音';

  @override
  String detailWillFetch(String format) {
    return '如果未提前保存离线副本，播放时将获取 $format。';
  }

  @override
  String detailPlaySavedFormat(String format) {
    return '改为播放已保存的 $format';
  }

  @override
  String detailPlayPublishedFormat(String format) {
    return '改为播放已发布的 $format';
  }

  @override
  String detailReadTranscript(String edition) {
    return '阅读文字稿 · 第 $edition 版';
  }

  @override
  String get detailNoTranscript => '应用中未列出此录音经验证的文字稿。';

  @override
  String get detailReleaseNotes => '录音发布说明';

  @override
  String detailReleaseScope(String release) {
    return '音频版本：$release。这些说明适用于整个版本，不一定涉及此功能。';
  }

  @override
  String get detailNoReleaseNotes => '应用中没有此版本的音频发布说明。';

  @override
  String detailSavedFormats(String formats) {
    return '已保存在此设备上：$formats。';
  }

  @override
  String get detailFavorite => '收藏';

  @override
  String get detailImportedLearned => '此版本在导入的媒体库中已标记为掌握。';

  @override
  String get detailClearPersonalLearned => '清除个人功能的掌握标记';

  @override
  String get detailClearPersonalLearnedTitle => '清除此个人功能的掌握标记？';

  @override
  String detailClearPersonalLearnedConfirm(String title) {
    return '移除“$title”的个人功能掌握标记？其他掌握标记、收听历史、录音和会话均会保留。';
  }

  @override
  String get detailClearPersonalLearnedCancel => '取消';

  @override
  String get detailUnmarkLearned => '取消此版本的掌握标记';

  @override
  String get detailMarkLearned => '将此版本标记为掌握';

  @override
  String get detailPlaybackActive => '请停止当前会话后再启动其他会话。';

  @override
  String get detailEditableCopy => '制作可编辑副本';

  @override
  String get detailSmartSettings => '智能播放设置';

  @override
  String get detailCopyToFolder => '将录音复制到文件夹';

  @override
  String get detailKeepOffline => '保存离线副本';

  @override
  String detailVerifyFormat(String format) {
    return '验证或重新下载 $format';
  }

  @override
  String detailKeepFormat(String format) {
    return '将 $format 保存为离线副本';
  }

  @override
  String detailKeepAlternate(String format) {
    return '改为保存 $format 的离线副本';
  }

  @override
  String get detailProgress => '官方下载进度';

  @override
  String get transcriptTitle => '录音文字稿';

  @override
  String get transcriptFailed => '无法加载与此版本对应的经验证文字稿。请检查连接后重试。不会以其他版本替代。';

  @override
  String get transcriptRetry => '重试加载文字稿';

  @override
  String get transcriptProgress => '正在加载与版本匹配的文字稿';

  @override
  String get detailCopyTitle => '复制录音';

  @override
  String get detailCopyIntro => '选择此次复制的格式。音频偏好设置不会改变。';

  @override
  String get detailCopyFormat => '复制格式';

  @override
  String detailCopyNotPublished(String format) {
    return '此录音没有已发布的 $format。';
  }

  @override
  String detailCopyDownloadFirst(String format) {
    return '下载并保存原始 $format 以供离线收听，然后选择复制位置。';
  }

  @override
  String detailCopyWithoutConversion(String format) {
    return '直接复制原始 $format，不进行转换。';
  }

  @override
  String get detailCopyChooseFolder => '选择文件夹';

  @override
  String get detailCopyDownloadAndCopy => '下载并复制';

  @override
  String get offlineEditionTitle => '下载离线版本';

  @override
  String get offlineEditionMissing => '加载官方目录后选择录音版本。';

  @override
  String get offlineEditionAndroidIntro =>
      '下载此版本时可以切换应用。如果 Android 停止该应用或网络连接断开，请重新打开 OCF，以相同版本和格式继续下载。已验证的录音无需联网即可播放。';

  @override
  String get offlineEditionBackgroundUnavailable =>
      'Android 无法保持下载运行。请重新打开 OCF 并继续下载；已下载的数据会保留。';

  @override
  String get offlineEditionIntro =>
      '选择一个版本保存到 OCF。下载期间请保持应用开启，也可以暂停后继续。验证完成后可离线播放其中的录音。';

  @override
  String get offlineEditionSelector => '录音版本';

  @override
  String get offlineEditionFormat => '原始录音格式';

  @override
  String offlineEditionInventory(String format, int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString 段原始录音',
      one: '$countString 段原始录音',
    );
    return '$_temp0（$format）· $size';
  }

  @override
  String offlineEditionFormatUnavailable(String format) {
    return '此版本并非所有录音都有 $format。请选择其他格式下载。';
  }

  @override
  String offlineEditionExtrasSize(String size) {
    return '智能播放和文字稿 · $size';
  }

  @override
  String offlineEditionTotalSize(String size) {
    return '完整下载包大小 · $size';
  }

  @override
  String get offlineEditionTranscripts => '如已列出相应的已发布文字稿，则一并包含。';

  @override
  String get offlineEditionIncludeFocusBeds => '包含 Focus 声底以供离线定制';

  @override
  String get offlineEditionFocusBedsHelp =>
      '只需下载一次不含旁白的共享 Focus 声底，就可以在各版本的自定义会话中重复使用。关闭此选项可获得体积更小的仅播放下载包。';

  @override
  String offlineEditionFocusBedsSize(String size) {
    return 'Focus 声底 · $size（跨版本共享）';
  }

  @override
  String offlineEditionFocusBedsRemaining(String size) {
    return '还需下载 $size 的 Focus 声底。';
  }

  @override
  String get offlineEditionFocusBedsReady => 'Focus 声底已准备好，可进行离线定制。';

  @override
  String get offlineEditionAddFocusBeds => '添加 Focus 声底';

  @override
  String offlineEditionFocusBedProgress(String level) {
    return '正在保存 Focus $level 声底以供离线使用';
  }

  @override
  String get offlineEditionAddTranscripts => '添加可用文字稿';

  @override
  String get offlineEditionTranscriptsProgress => '正在保存文字稿以供离线使用';

  @override
  String get offlineEditionTranscriptsReady => '文字稿可离线使用。';

  @override
  String get offlineEditionOriginalsReady => '原始录音已下载。';

  @override
  String get offlineEditionAddSmart => '添加智能播放';

  @override
  String get offlineEditionIncludeSmart => '包含智能播放';

  @override
  String get offlineEditionSmartDownloadHelp => '仅在 OCF 中增加离线播放选择。';

  @override
  String get offlineEditionNoMp3Smart => '此版本未发布 MP3 智能播放文件。不会下载 FLAC 智能播放文件。';

  @override
  String get offlineEditionNoSmart => '此版本不支持下载智能播放内容。';

  @override
  String get offlineEditionSmartUnavailable => '此版本的经验证智能播放清单在当前构建中不可用。';

  @override
  String get offlineEditionMetered => '允许按流量计费的网络下载';

  @override
  String get offlineEditionMeteredHelp => '默认关闭。移动数据可能计入套餐流量。';

  @override
  String get offlineEditionVerified => '已下载并验证。';

  @override
  String get offlineEditionResume => '继续下载或修复此版本';

  @override
  String get offlineEditionDownload => '下载此版本';

  @override
  String get offlineEditionPause => '暂停下载';

  @override
  String offlineEditionCopy(String format) {
    return '将 $format 录音复制到文件夹';
  }

  @override
  String offlineEditionTranscriptSize(String size) {
    return '文字稿 · $size';
  }

  @override
  String get offlineEditionRemoveDownload => '移除此版本的下载内容';

  @override
  String get offlineEditionPausing => '正在暂停。已完成的文件将保留。';

  @override
  String get offlineEditionPaused => '已暂停。继续时无需重新下载已完成的文件。';

  @override
  String get offlineEditionInternet => '请连接可访问互联网的网络以继续。';

  @override
  String get offlineEditionUnmetered => '请使用不按流量计费的网络，或选择允许按流量计费的网络下载。';

  @override
  String offlineEditionSpace(String size) {
    return '可用空间不足。下载仍大约需要 $size，另需工作空间。';
  }

  @override
  String get offlineEditionCheck => '正在检查版本和可用空间…';

  @override
  String get offlineEditionConnectionChanged => '网络连接已变更。已完成的文件会保留；请在允许的网络上继续。';

  @override
  String offlineEditionReady(String version) {
    return '第 $version 版已准备好，可离线使用。';
  }

  @override
  String get offlineEditionFailed => '下载已停止。请检查连接和可用空间后继续。已完成的文件会保留。';

  @override
  String offlineEditionRemoveTitle(String version) {
    return '移除第 $version 版？';
  }

  @override
  String get offlineEditionDownloadedHeading => '已下载的版本';

  @override
  String get offlineEditionRemoveHelp =>
      '这将移除此版本在应用中的所有下载内容，包括两种录音格式以及所有智能播放文件和文字稿。单独保存的离线录音和已导出的文件夹不受影响。自定义会话、模板、语音录音、其他版本以及共享 Focus 声底仍保留在此设备上。';

  @override
  String get offlineEditionKeep => '保留';

  @override
  String get offlineEditionRemove => '移除版本';

  @override
  String get offlineEditionRemoved => '已移除版本。';

  @override
  String get offlineEditionRemoveFailed => '无法移除此版本。请停止播放或传输后重试。';

  @override
  String get offlineEditionCopyFailed => '无法复制此版本。请检查目标位置和可用空间。';

  @override
  String offlineEditionCheckingRecordings(int current, int total) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '正在检查第 $currentString/$totalString 段录音';
  }

  @override
  String offlineEditionTrack(int current, int total, String title) {
    final intl.NumberFormat currentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '第 $currentString/$totalString 段录音：$title';
  }

  @override
  String get offlineEditionSmartProgress => '正在保存智能播放内容以供离线使用';

  @override
  String get offlineEditionVerifiedProgress => '版本已验证';

  @override
  String get officialStatusCheckOffline => '无法检查离线副本。';

  @override
  String get officialStatusListFailed => '无法保存列表变更。请重试。';

  @override
  String get officialStatusMissingCatalog => '没有可用的本地目录。请尝试加载官方目录。';

  @override
  String officialStatusCheckRelease(String format) {
    return '正在检查版本并开始下载 $format…';
  }

  @override
  String get officialStatusCheckCatalog => '正在检查官方目录…';

  @override
  String officialStatusDownloading(String format) {
    return '正在下载经验证的 $format…';
  }

  @override
  String officialStatusSaved(String format) {
    return '$format 已保存，可离线收听。';
  }

  @override
  String get officialStatusCatalogCheckingGuides => '目录已更新。正在检查会话指南…';

  @override
  String get officialStatusCatalogUpdated => '目录和指南已更新。未下载音频。';

  @override
  String get officialStatusGuidesCancelled => '指南刷新已取消。现有指南已保留。';

  @override
  String get officialStatusGuidesFailed => '目录已更新。无法刷新会话指南。';

  @override
  String get officialStatusCancelled => '已取消。现有离线音频已保留。';

  @override
  String get officialStatusReleaseFailed => '无法访问官方版本。已有离线音频已保留。';

  @override
  String get officialStatusReleaseInvalid => '无法验证官方版本。已有离线音频已保留。';

  @override
  String get officialStatusEditionInvalid => '无法打开离线版本。请刷新官方目录后重试。';

  @override
  String officialStatusVerifyingCopy(String format) {
    return '正在验证已保存的 $format…';
  }

  @override
  String officialStatusCopyFailed(String format) {
    return '无法复制此 $format。请检查目标位置和可用空间。';
  }

  @override
  String officialStatusCopyInvalid(String format) {
    return '无法验证已保存的 $format。请重新下载后再复制。';
  }

  @override
  String officialStatusCopyOne(String name, String folder) {
    return '已将 $name 复制到 $folder。';
  }

  @override
  String officialStatusCopyProgress(int count, int total) {
    return '正在复制录音：已验证 $count/$total';
  }

  @override
  String officialStatusCopyMany(int count, String folder) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '已将 $countString 段录音复制到 $folder。';
  }

  @override
  String officialStatusCopyPartial(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '复制停止前已复制 $countString 个文件。请检查离线文件、文件夹访问权限和可用空间。选定的文件夹中可能残留未完成的文件。';
  }

  @override
  String officialStatusPreparing(String format) {
    return '正在准备 $format…';
  }

  @override
  String officialStatusSavedInvalid(String format) {
    return '无法验证已保存的 $format。未开始下载。';
  }

  @override
  String officialStatusDownloadingTemporary(String format) {
    return '正在下载仅供本次播放的 $format…';
  }

  @override
  String get officialStatusPlaybackCancelled => '已取消播放下载。';

  @override
  String officialStatusPlaybackFailed(String format) {
    return '无法播放 $format 录音。请检查网络连接，或选择已保存的格式。';
  }

  @override
  String officialStatusPlaybackInvalid(String format) {
    return '无法验证 $format 录音。请尝试刷新目录，或选择已保存的格式。';
  }

  @override
  String get officialStatusTemplateInvalid => '无法打开此录音的可编辑副本。';

  @override
  String helpTopic(String topic) {
    return '帮助：$topic';
  }

  @override
  String get helpTitle => '收听帮助';

  @override
  String get helpBackSettings => '返回设置';

  @override
  String get helpBackArticle => '返回上一帮助页面';

  @override
  String get helpLoadFailed => '无法读取随应用附带的指南。';

  @override
  String get helpIntro => '了解如何收听、使用智能播放以及在此应用中制作会话。这些指南可离线阅读。';

  @override
  String get helpSearch => '搜索收听帮助';

  @override
  String get helpReference => 'OCF 参考资料';

  @override
  String get helpNoMatch => '没有匹配的指南章节。';

  @override
  String get helpOpenCreate => '打开创建';

  @override
  String get helpOpenOfficial => '在应用中浏览官方录音';

  @override
  String get helpOpenStereo => '打开立体声检查';

  @override
  String get helpOpenFailed => '无法打开网站。';

  @override
  String get helpWebsitePlayerNote => '此参考资料介绍网站播放器。在本应用中，从支持的录音详情中打开智能播放设置。';

  @override
  String get helpWebsiteSmartPlay => '网站智能播放参考资料';

  @override
  String get helpWebsiteOriginal => '在 OCF 网站打开原文';

  @override
  String get helpEnglishGuideNotice => '指南文字和搜索目前为英语。';

  @override
  String get helpTopicListen => '入门';

  @override
  String get helpTopicPlayer => '播放和计时器';

  @override
  String get helpTopicSmartPlay => '智能播放';

  @override
  String get helpTopicOffline => '官方录音和离线收听';

  @override
  String get helpTopicStereo => '立体声检查';

  @override
  String get helpTopicLibrary => '媒体库';

  @override
  String get helpTopicTrim => '裁剪音频';

  @override
  String get helpTopicCreate => '混音和时间线';

  @override
  String get helpTopicVoices => '录音和可重复使用的语音';

  @override
  String get helpTopicPractice => '肯定语和我的早晨';

  @override
  String get helpTopicReminders => '练习提醒';

  @override
  String get helpTopicReality => '现实检验';

  @override
  String get helpTopicSessionFiles => '会话文件和导出';

  @override
  String get helpTopicAppBackup => '应用备份和恢复';

  @override
  String get helpTopicWebsiteBackup => '网站备份导入';

  @override
  String get reminderBack => '返回上一页面';

  @override
  String get reminderRealityPage => '现实检验提醒';

  @override
  String get reminderTitle => '练习提醒';

  @override
  String get reminderRealityPath => '现实检验';

  @override
  String get reminderPath => '提醒';

  @override
  String get reminderPrivacy => '所有提醒均为可选。提醒保留在此设备上，不会在锁屏上显示个人文字。';

  @override
  String get reminderChecking => '正在检查提醒';

  @override
  String get reminderAndroidOnly => '目前仅 Android 支持发送提醒。';

  @override
  String get reminderAffirmation => '每日肯定语提醒';

  @override
  String get reminderAffirmationTime => '肯定语时间';

  @override
  String get reminderMorning => '每日“我的早晨”提醒';

  @override
  String get reminderMorningTime => '“我的早晨”时间';

  @override
  String get reminderReality => '现实检验';

  @override
  String get reminderSafeCheck => '请选择能在当前环境安全进行的检验。提醒会采用对应的说明。';

  @override
  String get reminderChooseChecks => '选择现实检验';

  @override
  String get reminderChecksPer => '每条通知的检验数量';

  @override
  String get reminderAllChecks => '所有已选检验';

  @override
  String reminderShuffle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '随机抽取 $countString 项检验';
  }

  @override
  String get reminderNotificationPreview => '通知预览';

  @override
  String get reminderNotificationExample => '通知预览（组合示例）';

  @override
  String get reminderCadence => '频率';

  @override
  String get reminderHourly => '每小时';

  @override
  String get reminderRandom => '随机时间';

  @override
  String get reminderDayStart => '检验时段开始';

  @override
  String get reminderDayEnd => '检验时段结束';

  @override
  String get reminderRandomCount => '每日随机检验次数';

  @override
  String get reminderQuietDay => '选定的白天时段之外不发送现实检验提醒。';

  @override
  String get reminderBedtime => '睡前提示音';

  @override
  String get reminderEnableBedtime => '启用睡前提示音';

  @override
  String get reminderBedtimeHelp =>
      '在自行选择的时间段内发出可选短音。OCF 不检测睡眠。Android 可能延迟或跳过提示；仍受通知音量和勿扰模式限制。';

  @override
  String get reminderBedtimeTone => '睡前提示音';

  @override
  String get reminderPreviewTone => '试听提示音';

  @override
  String get reminderPreviewPolicy => '试听采用媒体音量和当前音频输出。定时提示采用 Android 通知设置。';

  @override
  String get reminderBedtimeStart => '睡前时段开始';

  @override
  String get reminderBedtimeEnd => '睡前时段结束';

  @override
  String get reminderInterval => '间隔';

  @override
  String reminderMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString 分钟',
      one: '$countString 分钟',
    );
    return '$_temp0';
  }

  @override
  String get reminderCap => '每晚提示音最多次数';

  @override
  String get reminderPair => '搭配一项检验（可选）';

  @override
  String get reminderNoPreference => '无偏好';

  @override
  String get reminderBedtimeQuiet => '首个提示音计划在时段开始后的一个间隔发出。结束时间不再发声。';

  @override
  String get reminderDream => '梦境提醒';

  @override
  String get reminderDreamOnce => '一次性梦境提示音';

  @override
  String get reminderDreamHelp => '播放一次短音，无需循环或关闭。仍受手机音量、通知和勿扰模式设置限制。';

  @override
  String get reminderChooseDate => '选择日期和时间';

  @override
  String get reminderDreamTone => '梦境提示音';

  @override
  String get reminderPrecise => 'Android 精确闹钟设置';

  @override
  String get reminderDeliveryLate => 'Android 可能延迟发送普通提醒。';

  @override
  String get reminderRefill =>
      '每日提醒和现实检验最多提前 18 天安排。打开 OCF 会刷新提醒。Android 可能延迟发送普通提醒。';

  @override
  String get reminderSave => '保存提醒';

  @override
  String get reminderDeviceTone => '设备通知音';

  @override
  String get reminderChime => '柔和风铃音';

  @override
  String get reminderBell => '柔和铃声';

  @override
  String reminderPreviewing(String tone) {
    return '正在试听 $tone…';
  }

  @override
  String get reminderMuted => '媒体音量已静音。请调高音量，再次试听提示音。';

  @override
  String get reminderPreviewFailed => '无法播放此示例。请检查音频输出后重试。';

  @override
  String reminderClockLabel(String label, String time) {
    return '$label：$time';
  }

  @override
  String get reminderOpenFailed => '无法打开提醒设置。没有更改任何设置。';

  @override
  String get reminderBedtimeOff => '睡前提示音已关闭。其他更改需获得通知权限才能保存。';

  @override
  String get reminderRealityOff => '现实检验已保存。提醒已关闭。';

  @override
  String get reminderOff => '提醒已关闭。';

  @override
  String get reminderInexact => '已保存。除非在 Android 设置中允许精确闹钟，否则梦境提示音可能延迟。';

  @override
  String get reminderSaved => '提醒已保存。';

  @override
  String get reminderSaveFailed => '无法安排提醒。请检查通知设置后重试。';

  @override
  String get reminderAlarmSettingsFailed => '无法打开 Android 闹钟设置。';

  @override
  String get reminderClockSkipped => '由于时钟调整，该本地时间被跳过。请选择其他时间。';

  @override
  String get reminderInvalidDraft => '无法保存这些提醒设置。请检查选择后重试。';

  @override
  String get reminderUnsupported => '此构建不支持通知。';

  @override
  String get reminderDenied => '未启用通知。此前的设置保持不变。';

  @override
  String get reminderDreamFuture => '请选择未来 30 天内的梦境提醒时间。';

  @override
  String get reminderShortWindow => '请选择同一天内至少 15 分钟的检验时段。';

  @override
  String get reminderRandomFit => '请选择 1 至 12 次适合选定时段的随机检验。';

  @override
  String get reminderWindowAndCap => '请选择长于提示间隔的睡前时段，最多四次提示。';

  @override
  String get reminderCheckDialog => '提醒中的现实检验';

  @override
  String get reminderCheckDialogHelp => '至少选择一项。通知可显示全部选中检验，也可随机抽取较小的组合。';

  @override
  String reminderManageCheck(String name) {
    return '管理 $name';
  }

  @override
  String get reminderEditCheck => '编辑';

  @override
  String get reminderRemoveCheck => '移除';

  @override
  String get reminderAddCheck => '添加自定义检验';

  @override
  String get reminderCancel => '取消';

  @override
  String get reminderUseChecks => '使用已选检验';

  @override
  String reminderDateTime(String date, String time) {
    return '$date，$time';
  }

  @override
  String get realityCheckStandardLabel => '提问并观察';

  @override
  String get realityCheckStandardPrompt => '我在做梦吗？停下来，观察周围发生的事情。';

  @override
  String get realityCheckFingerThroughPalmLabel => '手指穿过手掌';

  @override
  String get realityCheckFingerThroughPalmPrompt =>
      '用一根手指轻轻按压另一只手的手掌。它是否意外穿了过去？切勿用力。';

  @override
  String get realityCheckStretchFingerLabel => '手指拉伸';

  @override
  String get realityCheckStretchFingerPrompt =>
      '轻轻拉一根手指，不要弯折或用力。它看起来是否以不可能的方式伸长了？';

  @override
  String get realityCheckPinchNoseLabel => '捏鼻呼吸';

  @override
  String get realityCheckPinchNosePrompt => '轻轻捏住鼻孔，试着用鼻子轻轻吸一次气。立即松手。空气是否仍能通过？';

  @override
  String get realityCheckReadTwiceLabel => '读两遍';

  @override
  String get realityCheckReadTwicePrompt => '读一小行文字。移开视线，再读一遍。有变化吗？';

  @override
  String get realityCheckCountFingersLabel => '数手指';

  @override
  String get realityCheckCountFingersPrompt => '看着一只手，慢慢数手指。再看一遍。有没有异常？';

  @override
  String get realityCheckCheckTimeLabel => '看两次时间';

  @override
  String get realityCheckCheckTimePrompt => '看一下时钟，移开视线，再看一次。时间或显示内容是否发生意外变化？';

  @override
  String get realityCheckSimpleMathLabel => '做简单算术';

  @override
  String get realityCheckSimpleMathPrompt => '在脑中算一道简单的加法题，再检查一遍。答案是否一致？';

  @override
  String get realityCheckMentalFlightLabel => '想象漂浮';

  @override
  String get realityCheckMentalFlightPrompt =>
      '双脚站在地面上，想象漂浮或飞行。留意发生的事情。切勿真的跳跃。';

  @override
  String get realityCheckCheckReflectionLabel => '检查倒影';

  @override
  String get realityCheckCheckReflectionPrompt => '如果附近有镜子，移开视线后再看。倒影有异常吗？';

  @override
  String get realityCheckPersonalTotemLabel => '个人图腾';

  @override
  String get realityCheckPersonalTotemPrompt =>
      '想一想自己平时用来进行现实检验的物件。它的外观或表现是否符合预期？';

  @override
  String get realityCheckTraceStepsLabel => '回顾行踪';

  @override
  String get realityCheckTraceStepsPrompt => '回想几分钟前。你刚才在做什么，又是如何来到这里的？';

  @override
  String get stereoCheckTitle => '立体声检查';

  @override
  String get stereoCheckBack => '返回立体声检查之前的页面';

  @override
  String get stereoCheckInstructions =>
      '戴上耳机，将音量设为舒适的水平。依次播放两个提示音。应仅在左侧听到左声道音，仅在右侧听到右声道音。';

  @override
  String get stereoCheckPlayLeft => '播放左声道音';

  @override
  String get stereoCheckPlayRight => '播放右声道音';

  @override
  String get stereoCheckStop => '停止检查';

  @override
  String get stereoCheckStopped => '立体声检查已停止。';

  @override
  String get stereoCheckBusy => '请停止当前会话后再检查立体声。';

  @override
  String get stereoCheckLeftSent => '已发出左声道音。应仅在左侧听到。';

  @override
  String get stereoCheckRightSent => '已发出右声道音。应仅在右侧听到。';

  @override
  String get stereoCheckNotStarted => '提示音未启动。请停止所有正在播放的音频后重试。';

  @override
  String get stereoCheckFailed => '无法播放测试音。请检查音频输出后重试。';

  @override
  String get stereoCheckTroubleshooting =>
      '如果左右两侧均能听到两个提示音，请检查是否启用了单声道音频。如果左右颠倒，请检查耳机佩戴方式。这是一项可选的离线测试。';

  @override
  String get affirmationRecorderScript => '朗读稿（可选）';

  @override
  String get affirmationRecorderNoScript => '无朗读稿';

  @override
  String get affirmationRecorderMorning => '“我的早晨”肯定语';

  @override
  String get affirmationRecorderCustom => '自定义文字';

  @override
  String get affirmationRecorderEnterScript => '录音时朗读的文字';

  @override
  String get affirmationRecorderEmptyMorning =>
      '“我的早晨”中没有可用的肯定语。请添加肯定语、选择自定义文字，或选择无朗读稿。';

  @override
  String get savedSessionsTitle => '已保存的会话';

  @override
  String get savedSessionsConfirmation => '会话已保存在创建 → 已保存的会话中。';

  @override
  String get savedSessionsEmpty => '尚未保存命名会话。';

  @override
  String get savedSessionsRetry => '无法加载已保存的会话。重试';

  @override
  String get savedSessionsPlayError => '无法播放此已保存会话。';

  @override
  String get savedSessionsTimeline => '自定义时间线';

  @override
  String get savedSessionsMix => '自定义混音';

  @override
  String get detailMoreRecordingDetails => '更多录音详情';

  @override
  String get detailQuickUse => '如何使用提示词';

  @override
  String detailRecommendedFirst(String title) {
    return '建议先练习：$title';
  }

  @override
  String get savedSessionsManage => '管理已保存的会话';

  @override
  String get savedSessionsEdit => '编辑会话';

  @override
  String get savedSessionsDelete => '删除已保存的会话';

  @override
  String savedSessionsConfirmDelete(String title) {
    return '删除“$title”？它也将从“我的早晨”中移除。媒体库音频和当前时间线不会被删除。';
  }

  @override
  String get savedSessionsProtected => '此会话没有可编辑的本地配方。';

  @override
  String get savedSessionsManageError => '无法修改此已保存会话。请重新打开已保存的会话后重试。';

  @override
  String get reminderCustomSound => '自定义声音';

  @override
  String get reminderCustomChoose => '选择声音文件';

  @override
  String get reminderCustomReplace => '替换自定义声音';

  @override
  String get reminderCustomRemove => '移除自定义声音';

  @override
  String get reminderCustomMissing => '已保存的自定义声音缺失。请选择声音并保存后使用。';

  @override
  String get reminderCustomFailed =>
      '请选择兼容的 WAV、MP3、FLAC、M4A 或 OGG 片段，时长不超过 8 秒。此前的提示音未被更改。';

  @override
  String get reminderCustomRemovePending => '保存后将移除自定义声音。在此之前，已保存的提示音保持不变。';

  @override
  String morningPinMoveEarlier(String title) {
    return '将 $title 前移';
  }

  @override
  String morningPinMoveLater(String title) {
    return '将 $title 后移';
  }

  @override
  String morningPinMoved(String title, int position) {
    return '$title 已移至位置 $position。';
  }

  @override
  String get morningPinOrderChanged => '“我的早晨”快捷方式已更改。请检查当前顺序后重试。';

  @override
  String get savedSessionsProtectedMix => '受保护的混音';

  @override
  String get savedMixEditTitle => '编辑已保存的混音';

  @override
  String get savedMixEditHelp => '更改仅适用于此已保存的混音。正在编辑的混音和媒体库中的音频保持不变。';

  @override
  String get savedMixLayerHelp => '从媒体库中为各声音层选择音频源。不会将完整录音分离成独立音轨。';

  @override
  String get savedMixName => '会话名称';

  @override
  String get savedMixNameRequired => '请输入会话名称。';

  @override
  String get savedMixTimer => '睡眠计时器（秒）';

  @override
  String get savedMixTimerHelp => '输入 0 表示不计时。最多输入 86,400 秒。';

  @override
  String get savedMixTimerInvalid => '请输入 0 至 86,400 之间的整数。';

  @override
  String get savedMixSave => '保存更改';

  @override
  String get savedMixCheckFields => '保存前检查突出显示的字段。';

  @override
  String get savedMixSaveError => '无法保存此混音。更改仍保留在这里，您可以重试。';

  @override
  String get savedSessionsImportedCopy => '已导入的副本';

  @override
  String get savedSessionsRemoveImport => '移除已导入的副本';

  @override
  String savedSessionsConfirmRemoveImport(String title) {
    return '从此设备移除“$title”的 OCF 副本？其中包含的音频和“我的早晨”快捷方式也会移除。原文件及其他副本不会更改。';
  }

  @override
  String get savedSessionsStopToRemoveImport => '请停止播放，并等待当前导入完成后再移除此副本。';

  @override
  String get savedSessionsImportInUse => '导入的音频仍在使用中';

  @override
  String savedSessionsImportInUseDetails(String title) {
    return '未移除“$title”。请先移除或替换下列项目中的音频，再重试。';
  }

  @override
  String get savedBedSwapAction => '替换此会话中的声底';

  @override
  String savedBedSwapFrom(String title) {
    return '当前声底：$title';
  }

  @override
  String savedBedSwapTo(String title) {
    return '替换为：$title';
  }

  @override
  String savedBedSwapCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '将修改 $count 个区块',
      one: '将修改 1 个区块',
      zero: '没有可一起替换的区块。',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapBlock(int number, String title) {
    return '区块 $number：$title';
  }

  @override
  String savedBedSwapLinked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个区块使用关联片段。请分别编辑以替换这些声底。',
      one: '1 个区块使用关联片段。请单独编辑以替换该声底。',
    );
    return '$_temp0';
  }

  @override
  String savedBedSwapEditBlock(int number, String title) {
    return '编辑区块 $number：$title';
  }

  @override
  String savedBedSwapVoices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个区块也将此录音用作语音，仍需要原文件。',
      one: '1 个区块也将此录音用作语音，仍需要原文件。',
    );
    return '$_temp0';
  }

  @override
  String get savedBedSwapPicker => '从媒体库选择替换声底';

  @override
  String get savedBedSwapNoBeds => '媒体库中没有其他背景声底。请先选择一个官方 Focus 声底，或导入一个声底。';

  @override
  String get savedBedSwapDoesNotFit => '此替换声底太短，无法满足这些区块中已保存的声底时序。请选择更长的声底。';

  @override
  String get savedBedSwapKeep => '语音和其他设置保持不变。不会从媒体库删除音频。';

  @override
  String get savedBedSwapApply => '替换并保存';

  @override
  String get savedBedSwapFailed => '无法替换声底。请重新打开已保存的会话后重试。';

  @override
  String get savedBedSwapSaved => '已更新保存的会话。原录音仍保留在媒体库中。';

  @override
  String get savedBedSwapStopPlayback => '请先停止播放，再替换声底。';

  @override
  String get backupFileType => 'OCF 应用备份';

  @override
  String get backupPrivateStorage => '私有备份存储不可用。';

  @override
  String get backupOperationCancelled => '备份操作已取消。';

  @override
  String get backupLocalBusy => '本地数据正忙。请完成其他更改后重试。';

  @override
  String get backupPickerFailed => '文件选择器无法完成操作。';

  @override
  String get backupSaveUnverified => '无法验证已保存的备份。请勿将其用于迁移。';

  @override
  String get backupOperationFailed => '无法完成备份操作。请检查可用存储空间后重试。';

  @override
  String get maintenanceBackupInvalid => '无法验证此备份。请检查文件后再次审核。';

  @override
  String get backupExportCopying => '正在复制备份数据';

  @override
  String get backupExportBuilding => '正在创建备份文件';

  @override
  String get backupExportVerifying => '正在验证备份文件';

  @override
  String get backupExportReviewing => '正在检查录音和会话';

  @override
  String get backupPreparing => '正在准备并验证备份';

  @override
  String get backupSaving => '正在保存并验证备份';

  @override
  String get backupSaveCancelled => '已取消保存。可以选择其他位置。';

  @override
  String backupSaved(String name) {
    return '已保存并验证 $name。';
  }

  @override
  String get backupOpening => '正在打开备份';

  @override
  String get backupOpenCancelled => '已取消打开。';

  @override
  String get backupChooseFileType => '请选择 OCF 应用备份（.ocfbackup）。';

  @override
  String get backupRestoring => '正在恢复已审核的数据';

  @override
  String get backupStopPlayback => '请在恢复应用备份前停止播放。';

  @override
  String get backupReopenAfterRestore => '备份已恢复。请重新打开 OCF 以刷新恢复的数据。';

  @override
  String backupRestoredFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '个文件',
      one: '个文件',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredTakes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '段可重复使用的语音录音',
      one: '段可重复使用的语音录音',
    );
    return '$count $_temp0';
  }

  @override
  String backupRestoredRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '条媒体库记录',
      one: '条媒体库记录',
    );
    return '$count $_temp0';
  }

  @override
  String get backupRestoredNoAdditions => '恢复完成。未添加新项目。';

  @override
  String backupRestoredAdditions(String items) {
    return '恢复完成。已添加 $items。';
  }

  @override
  String get backupOpeningSavedReview => '正在打开已保存的备份审核';

  @override
  String get backupChecking => '正在检查备份';

  @override
  String get backupReviewingLocalChanges => '正在审核本地更改';

  @override
  String get backupPreparingSelected => '正在准备选定项目';

  @override
  String get backupCheckingChanges => '正在检查备份并审核更改';

  @override
  String get backupCareNote =>
      '卸载应用或在预览版和商店版之间切换前，请在应用外保留一份备份。备份可能包含个人语音片段、会话、设置和练习数据，不包含已下载的官方音频。';

  @override
  String get backupExportSection => '备份';

  @override
  String get backupRestoreSection => '从备份恢复';

  @override
  String get backupAllPortable => '全部可移植数据';

  @override
  String get backupFullScope => '全选还会包含当前混音、时间线和已导入的音频。';

  @override
  String backupSelectedCategories(String categories) {
    return '所选类别：$categories。';
  }

  @override
  String get backupSettingsScope =>
      '包含已保存的外观、智能播放和受支持的网站偏好设置。不包含应用语言、可视化器偏好设置和 Android 系统设置。';

  @override
  String backupSettingsSavedScope(String settings) {
    return '包含的设置：$settings。';
  }

  @override
  String get backupPortableAppearance => '外观';

  @override
  String get backupPortableSmartPlay => '智能播放';

  @override
  String get backupPortableWebsite => '兼容的网站偏好设置';

  @override
  String get backupPortableWelcome => '欢迎提示';

  @override
  String get backupSettingsEmpty => '未找到可包含的已保存外观或智能播放偏好设置。';

  @override
  String get backupSettingsNotSelected => '未选择外观和智能播放设置。';

  @override
  String get backupRestoreFullScope => '如果可用，则将“我的早晨”固定项目、当前混音和时间线与其他备份内容一并恢复。';

  @override
  String get atReuseVoice => '使用媒体库中的现有语音录音、导入文件，或录制新的语音。';

  @override
  String get atImportVoice => '导入语音录音';

  @override
  String get backupPrepare => '准备应用备份';

  @override
  String get backupSelectExport => '选择要备份的内容';

  @override
  String get backupOpen => '打开应用备份';

  @override
  String get backupSelectRestore => '选择要恢复的内容';

  @override
  String get backupNotifyReview => '下次备份可审核时通知';

  @override
  String get backupNotifyReviewHelp =>
      '可选。通知不会包含备份详情。如果 Android 在准备完成前停止应用，请重新打开备份后重试。';

  @override
  String get backupRecheck => '重新检查已保存的备份';

  @override
  String get backupDiscardingSavedReview => '正在丢弃已保存的备份审核';

  @override
  String get backupDiscardSavedReview => '丢弃已保存的备份审核';

  @override
  String get backupCancelPreparation => '取消准备';

  @override
  String backupReadyToSave(int sessions, int takes) {
    return '可以保存：$sessions 个会话和 $takes 段可重复使用的语音录音。';
  }

  @override
  String backupIncludedCategories(String categories) {
    return '包含的类别：$categories。';
  }

  @override
  String get backupSessionsAudio => '备份可能包含这些会话使用的录音。';

  @override
  String backupMediaNotIncluded(int count) {
    return '有 $count 个媒体引用无法包含在备份中。';
  }

  @override
  String get backupSaveAs => '将备份另存为…';

  @override
  String backupReviewName(String name) {
    return '审核：$name';
  }

  @override
  String get backupConflictHelp => '将保留现有的冲突文件和录音。仅恢复已审核的新增内容及兼容记录。';

  @override
  String backupReviewCounts(int sessions, int takes) {
    return '备份中有 $sessions 个会话 · $takes 段新的可重复使用语音录音';
  }

  @override
  String backupReviewConflicts(int groups, int takes) {
    return '保持 $groups 组冲突文件和 $takes 段冲突录音原样不变';
  }

  @override
  String backupReviewMediaNeeded(int count) {
    return '仍有 $count 个媒体引用需要其源文件。';
  }

  @override
  String backupReviewLibraryCounts(int added, int duplicates, int conflicts) {
    return '媒体库记录：新增 $added，已有 $duplicates，冲突 $conflicts。';
  }

  @override
  String get backupRestoreReviewed => '恢复已审核的数据';

  @override
  String get backupClosingReview => '正在关闭备份审核';

  @override
  String get backupDiscardReview => '丢弃备份审核';

  @override
  String get backupCategoryVoice => '可重复使用的语音录音';

  @override
  String get backupCategoryAffirmations => '肯定语和收藏';

  @override
  String get backupCategoryLearned => '掌握进度';

  @override
  String get backupCategorySessions => '已保存的会话及其音频';

  @override
  String get backupCategorySettings => '外观和智能播放设置';

  @override
  String get backupExportSelectionHelp =>
      '此次备份仅包含选定的项目。如果录音可用，即使未选择可重复使用的语音录音，已保存的会话也会包含其使用的录音。';

  @override
  String get backupRestoreSelectionHelp => '将先检查备份。现有项目会保留。确认前不会恢复任何内容。';

  @override
  String get backupPrepareSelected => '准备选定内容的备份';

  @override
  String get backupChooseFile => '选择备份文件';

  @override
  String get backupInterruptedTitle => '备份恢复已中断';

  @override
  String get backupInterruptedHelp => 'OCF 无法安全完成中断的恢复操作，因此未打开媒体库。';

  @override
  String get backupInterruptedPreserve =>
      '请勿卸载 OCF、清除应用数据或删除备份。如果应用数据位于已断开的驱动器，请重新连接后打开 OCF。如果问题持续存在，请保持数据文件夹和外部备份原样不变。';

  @override
  String get storageActionFailed => '无法完成存储操作。';

  @override
  String get storageChecking => '正在检查…';

  @override
  String storageBytes(String size) {
    return '$size B';
  }

  @override
  String storageKib(String size) {
    return '$size KiB';
  }

  @override
  String storageMib(String size) {
    return '$size MiB';
  }

  @override
  String get storageRemoveOfflineConfirm => '移除离线录音？';

  @override
  String get storageRemoveOfflineHelp =>
      '单独固定的录音将被移除。完整版本、已导出副本、自己的音频、会话及设置将保留。';

  @override
  String get storageRemoveDownloads => '移除下载内容';

  @override
  String storageFreed(String size) {
    return '已释放 $size。';
  }

  @override
  String storageFreedWithSkipped(String size, int skipped) {
    return '已释放 $size。有 $skipped 个文件无法移除。';
  }

  @override
  String get storageCopyDataConfirm => '将应用数据复制到其他文件夹？';

  @override
  String get storageCopyDataHelp =>
      '退出并重新打开应用后，OCF 将使用新文件夹。现有数据保留在原位置作为备份。新位置需要容纳所有应用数据，包括离线录音。';

  @override
  String get storageChooseParent => '选择上级文件夹';

  @override
  String get storageTitle => '本地存储';

  @override
  String get storageTemporaryOfficial => '临时官方音频';

  @override
  String get storageTemporaryHelp =>
      '清除临时播放音频和可重复使用的智能播放音频。保留目录列表、离线下载、自己的录音、会话和设置。';

  @override
  String get storagePausedFocus => '已暂停的音频下载';

  @override
  String get storageDiscardPausedFocus => '丢弃已暂停的音频下载';

  @override
  String get storageDiscardPausedFocusHelp =>
      '只丢弃未完成的单独录音、Focus 声底和智能播放音频下载。下次下载将重新开始。已完成的下载和个人录音会保留。';

  @override
  String get storageClearTemporary => '清除临时音频';

  @override
  String get storageIndividuallyOffline => '单独保存的离线录音';

  @override
  String storageEditionHelp(String tab, String catalog, String download) {
    return '若要移除或复制整个版本，请前往 $tab → $catalog → $download。';
  }

  @override
  String get storageOfflineHelp => '明确选择保存在此设备上的官方录音。';

  @override
  String get storageRemoveOffline => '移除离线下载';

  @override
  String get storageRefreshSizes => '刷新存储占用';

  @override
  String get storageExportFolder => '会话导出文件夹';

  @override
  String get storageExportUnavailable => '此文件夹不可用。另存为会使用其他位置。';

  @override
  String get storageExportHelp =>
      '会话 ZIP 和 JSON 导出的建议文件夹。保存时仍可选择其他文件夹。现有文件和应用数据不会移动。';

  @override
  String get storageAppleExportHelp =>
      '在 Apple 设备上，每次导出时在系统文件或保存对话框中选择目标位置。现有文件和应用私有数据不会移动。';

  @override
  String get storageChooseExport => '选择导出文件夹';

  @override
  String get storageResetExport => '重置导出文件夹';

  @override
  String get storageDataFolder => '应用数据文件夹';

  @override
  String get storagePreviousFolder => '原文件夹（作为备份保留）：';

  @override
  String get storagePendingFolder => '退出并重新打开 OCF，以复制应用数据并切换到：';

  @override
  String get storageCancelFolderChange => '取消文件夹变更';

  @override
  String get storageChooseDataFolder => '选择应用数据文件夹';

  @override
  String get storageAndroidPrivateHelp =>
      'Android 将应用的录音、设置和会话保存在私有应用存储中。如需移到其他位置，请导出会话。';

  @override
  String get storageCheckingSemantics => '正在检查本地存储';

  @override
  String get storageAndroidPicker => 'Android 文件选择器';

  @override
  String get storageSystemPicker => '系统文件选择器';

  @override
  String get storageStopPlaybackTransfer => '请停止播放并等待所有传输完成。';

  @override
  String get storageStopPlaybackBeforeClear => '请停止播放后再清除音频。';

  @override
  String get storagePlaybackStarted => '播放已开始；清理已停止。';

  @override
  String get storageTargetUnavailable => '选定的文件夹不可用。';

  @override
  String get storageChooseOutsideCurrent => '请选择当前应用数据文件夹之外的文件夹。';

  @override
  String get storageCancelPendingTarget => '请取消待处理的更改，再选择其他文件夹。';

  @override
  String get personalDraftTitle => '个人功能脚本预览';

  @override
  String get personalDraftNotBundled => '此语言未附带个人功能脚本预览。';

  @override
  String get personalDraftInvalid => '无法验证本地脚本预览。';

  @override
  String get personalDraftFunctionUnavailable => '此功能没有所选语言的脚本预览。';

  @override
  String personalDraftGated(String reference) {
    return '此脚本预览不可用。引用的语音提示词 $reference 尚未通过此语言的 Core 源检查。';
  }

  @override
  String get personalDraftReadFailed => '无法读取本地脚本或已保存的录音。未更改任何数据。';

  @override
  String get personalDraftReadOnly => '仅为暂定翻译文字。此预览不支持录音和播放。';

  @override
  String personalDraftSavedTake(String section) {
    return '$section · 已保存的录音';
  }

  @override
  String get libraryAudioKind => '这是什么类型的音频？';

  @override
  String get libraryRoleAmbience => '环境声';

  @override
  String get libraryRoleNarration => '旁白';

  @override
  String get libraryRoleAffirmation => '肯定语';

  @override
  String get libraryRoleSignalBed => '信号声底';

  @override
  String get libraryRoleComplete => '完整录音';

  @override
  String get libraryImportFailed => '无法导入音频。请检查文件和可用存储空间后重试。';

  @override
  String get libraryRenamed => '录音已重命名。';

  @override
  String get libraryRenameFailed => '无法重命名此录音。';

  @override
  String get libraryDeleteConfirmation => '删除此录音？';

  @override
  String libraryDeleteWarning(String title) {
    return '“$title”将从此设备的 OCF 媒体库移除。原文件和已导出副本不会更改。';
  }

  @override
  String get libraryRemoveTitle => '删除录音';

  @override
  String get libraryDeleted => '录音已删除。';

  @override
  String get libraryRemoveFailed => '无法移除录音。请重新打开媒体库后重试。';

  @override
  String get libraryReferencedSessionStale => '此已保存的会话无法再编辑。';

  @override
  String get libraryOpenSessionFailed => '无法打开已保存的会话。';

  @override
  String get libraryReadAudioFailed => '无法读取此音频文件。';

  @override
  String get libraryOpenAudioFailed => '无法打开此音频文件。';

  @override
  String get libraryOpenAudioRetry => '无法打开此音频文件。请检查格式和可用空间。';

  @override
  String get libraryStarterFailed => '无法加载入门声音。';

  @override
  String get libraryExcerptBadge => '摘录';

  @override
  String libraryRecordingOptions(String title) {
    return '$title 的选项';
  }

  @override
  String get libraryRenameMenu => '重命名…';

  @override
  String get libraryTrimMenu => '裁剪副本…';

  @override
  String get libraryDeleteMenu => '删除录音…';

  @override
  String get libraryRenameTitle => '重命名录音';

  @override
  String get libraryRecordingName => '录音名称';

  @override
  String get libraryRenameAction => '重命名';

  @override
  String get libraryAudioInUse => '音频仍在使用中';

  @override
  String libraryAudioInUseHelp(String title) {
    return '未删除“$title”。请在下列可以编辑的项目中移除或替换它。';
  }

  @override
  String get libraryEditReference => '编辑';

  @override
  String get libraryProtectedImport => '受保护的导入会话';

  @override
  String get libraryNotEditableHere => '无法在此处编辑';

  @override
  String get libraryEditBlock => '编辑区块';

  @override
  String get libraryDone => '完成';

  @override
  String libraryTimelineReference(String title, int number, String block) {
    return '当前时间线“$title”· 区块 $number：“$block”';
  }

  @override
  String libraryPresetReference(int number, String block) {
    return '已保存的构建区块 $number：“$block”';
  }

  @override
  String get libraryUseAcceptedTake => '已采纳的模板录音';

  @override
  String get libraryUseSavedMix => '已保存的混音';

  @override
  String get libraryUseOpenMix => '当前打开的混音';

  @override
  String get libraryNameLimit => '请输入不超过 120 个字符的录音名称。';

  @override
  String get libraryImportedRenameGuard => '无法重命名导入会话内部的音频。';

  @override
  String get libraryRecordingUnavailable => '选定的录音不可用。';

  @override
  String get libraryRecordingMetadataMismatch => '选定录音的元数据不匹配。';

  @override
  String get libraryChooseAudioFormat =>
      '请选择 WAV、FLAC、MP3 或 M4A 文件（Android 和 Linux 也支持 OGG）。';

  @override
  String get libraryUnsupportedEncoding =>
      '此音频已损坏，或使用此设备不支持的编解码器。请尝试 WAV、FLAC 或 MP3。';

  @override
  String get libraryLocalCopyChanged => '本地副本已更改。未覆盖。';

  @override
  String get libraryAndroidPickerRetry => 'Android 文件选择器无法打开选定的文件。请重新选择。';

  @override
  String get libraryTelevisionPickerUnavailable =>
      '此电视没有系统文件选择器。请使用媒体库中已保存的项目或已下载的 OCF 音频。';

  @override
  String get libraryProtectedAudioGuard => '此音频属于已导入的会话。其文件未被更改。';

  @override
  String get libraryReopenBeforeDelete => '请重新打开媒体库后再试。';

  @override
  String get libraryVerifyReferencesFailed => '无法验证已保存的会话或模板。音频未删除。';

  @override
  String get diagTitle => '应用诊断';

  @override
  String get diagCleared => '诊断记录已清除。';

  @override
  String get diagClearFailed => '无法清除已保存的诊断记录。';

  @override
  String get diagReading => '正在读取诊断记录';

  @override
  String get diagIntro =>
      '诊断默认关闭。开启后，OCF 会在本地保留一小份应用操作步骤和失败代码日志。不包含标题、录音、设置、文件路径或原始错误。不会自动发送任何内容。关闭诊断后将停止收集和报告审核。可随时清除已保存的事件。';

  @override
  String get diagReview => '审核问题报告';

  @override
  String get diagRefresh => '刷新';

  @override
  String get diagClear => '清除诊断记录';

  @override
  String get diagDiskUnavailable => '已保存的诊断记录不可用。部分近期事件可能只在应用关闭前可用。';

  @override
  String get diagRecent => '近期应用事件';

  @override
  String get diagEmpty => '尚无诊断事件。';

  @override
  String get diagScreenshotFailed => '无法预览该截图。请选择小于 8 MB 的静态 PNG 或 JPEG 图片。';

  @override
  String get diagActionFailed => '无法完成该操作。可以选择下方的报告文字。';

  @override
  String get diagShareUnavailable => 'Android 分享不可用。';

  @override
  String get diagShareCanceled => '分享已取消。';

  @override
  String get diagScreenshotEncodingFailed => '无法准备截图。请移除截图后重试，或自行添加附件。';

  @override
  String get diagShareOpened => '已打开 Android 分享面板。';

  @override
  String get diagShareFailed => '无法打开分享面板。请复制报告或自行添加图片附件。';

  @override
  String get diagCopied => '已复制审核过的报告。';

  @override
  String get diagEmailOpened => '已打开电子邮件草稿。OCF 未发送邮件。';

  @override
  String diagEmailLaunchFailed(String address) {
    return '无法打开电子邮件草稿。请复制报告并发送至 $address。';
  }

  @override
  String get diagGithubOpened => '已打开 GitHub。如果您选择发布，可粘贴报告。';

  @override
  String get diagGithubFailed => '无法打开 GitHub。请复制报告并访问 OCF 应用的 Issues 页面。';

  @override
  String get diagPreparing => '正在准备报告';

  @override
  String get diagReviewInstructions =>
      '请审核下方的确切报告。请在草稿中补充发生的情况，并省略私人信息。电子邮件会打开草稿。GitHub 问题是公开的：复制此报告，再打开 GitHub，仅在想分享时粘贴。OCF 不会发送或发布任何内容。';

  @override
  String get diagNoteLabel => '当时想进行什么操作？（可选）';

  @override
  String get diagNoteHelp => '请勿填写个人信息、密码和私人链接。';

  @override
  String get diagIncludeModel => '包含设备品牌和型号';

  @override
  String get diagReadingModel => '正在读取品牌和型号…';

  @override
  String get diagModelUnavailable => '此设备的品牌和型号不可用。';

  @override
  String get diagModelOptional => '可选。除非您主动包含，否则保持关闭。';

  @override
  String get diagReportText => '报告文字';

  @override
  String diagEmailRecipient(String address) {
    return '发送邮件至：$address';
  }

  @override
  String diagDraftSubject(String subject) {
    return '电子邮件主题和 GitHub 标题：$subject';
  }

  @override
  String diagGithubAddress(String address) {
    return 'GitHub：$address';
  }

  @override
  String diagGithubDraft(String body) {
    return 'GitHub 草稿文字：$body';
  }

  @override
  String get diagScreenshotHelp =>
      '截图为可选项：请检查是否含有个人信息。电子邮件和 GitHub 草稿按钮不会添加图片附件。如需添加，请在打开草稿后从设备附加图片。';

  @override
  String get diagChooseScreenshot => '预览截图';

  @override
  String get diagReplaceScreenshot => '选择其他截图';

  @override
  String get diagRemoveScreenshot => '移除截图';

  @override
  String get diagNoScreenshot => '此平台不支持应用内截图预览。';

  @override
  String get diagScreenshotSemantics => '选定的截图，仅供本地审核';

  @override
  String get diagShareInstructions =>
      '在此设备上分享会打开 Android 分享面板，包含已审核的文字，以及已选的预览图片（如有）。由您选择接收应用。接收应用可能保留副本。';

  @override
  String get diagShare => '在此设备上分享';

  @override
  String get diagCopy => '复制报告';

  @override
  String get diagEmail => '打开电子邮件草稿';

  @override
  String get diagGithub => '打开 GitHub 草稿';

  @override
  String get diagFallback => '此页面未能完成加载。查看详情，请打开设置 → 关于 OCF → 应用诊断。';

  @override
  String get maintenanceDiagSubject => 'OCF 应用问题';

  @override
  String get maintenanceDiagGitHubBody =>
      '请在此处粘贴您已在 OCF 中审核的报告。发布前补充操作步骤并检查私人信息。';

  @override
  String get maintenanceDiagNotRecorded => '未记录';

  @override
  String get maintenanceDiagOther => '其他';

  @override
  String get maintenanceDiagWhatHappened => '发生了什么：';

  @override
  String get maintenanceDiagWhatExpected => '我期待的结果：';

  @override
  String get maintenanceDiagSteps => '复现步骤：';

  @override
  String maintenanceDiagVersion(String version, String build) {
    return 'OCF 版本：$version（构建号 $build）';
  }

  @override
  String maintenanceDiagOS(String platform, String release) {
    return '操作系统：$platform $release';
  }

  @override
  String maintenanceDiagArch(String arch) {
    return '架构：$arch';
  }

  @override
  String get maintenanceDiagRecent => '近期诊断事件（最新在前）：';

  @override
  String get maintenanceDiagNoEvents => '未记录事件。';

  @override
  String maintenanceDiagNote(String note) {
    return '我当时想进行的操作：\n$note\n';
  }

  @override
  String maintenanceDiagDevice(String device) {
    return '设备品牌和型号：$device';
  }

  @override
  String get recMicDenied => '未授予麦克风权限。仍可使用播放功能。';

  @override
  String get recStartFailed => '无法开始录音。请检查麦克风和可用空间。';

  @override
  String get recFinishFailed => '录音未正常完成。草稿已保留。';

  @override
  String get recSpokenClip => '语音片段';

  @override
  String get recAdjustedPreview => '调整后的录音预览';

  @override
  String get recPreview => '录音预览';

  @override
  String get recDraftDidNotPlay => '此草稿未能成功播放。';

  @override
  String get recAdjustFailed => '无法准备调整后的副本。原始录音保持不变。';

  @override
  String get recPlayFailed => '无法播放此录音。';

  @override
  String get recPauseFailed => '无法暂停或继续此次试听。';

  @override
  String get recNameFirst => '请先为此录音命名。';

  @override
  String get recNoSignal => '未采集到麦克风信号。请检查麦克风访问权限后重试。之前的录音保持不变。';

  @override
  String get recStoreBusy => '已保存的数据正在使用中。请在当前操作完成后重试。';

  @override
  String get recSaveFailed => '无法保存此录音。请检查可用空间。本地草稿已保留。';

  @override
  String get recBeforeLeaving => '离开前请停止录音，然后保存或丢弃草稿。';

  @override
  String get recBackToSetup => '返回功能设置';

  @override
  String get recAffirmations => '录制肯定语';

  @override
  String get recPrivacyHelp => '录音保留在此设备上。试听时请使用耳机。';

  @override
  String get recStop => '停止录音';

  @override
  String get recRecord => '录音';

  @override
  String get recStopAudition => '停止试听';

  @override
  String get recAudition => '试听录音';

  @override
  String get recSave => '保存录音';

  @override
  String get recAccept => '采纳此录音';

  @override
  String get recRecordingLive => '正在通过麦克风录音';

  @override
  String get recClipName => '片段名称';

  @override
  String get recIsAffirmation => '此片段为肯定语';

  @override
  String get recAffirmationNote => '肯定语文字或备注（可选）';

  @override
  String get recResumeAudition => '继续试听';

  @override
  String get recPauseAudition => '暂停试听';

  @override
  String get recProgress => '录音试听进度';

  @override
  String get recStarting => '正在开始';

  @override
  String recProgressOf(String elapsed, String duration) {
    return '$elapsed/$duration';
  }

  @override
  String get recStartingAudition => '正在开始试听…';

  @override
  String get recAuditionComplete => '试听完成。现在可以采纳此录音。';

  @override
  String get recAuditionRequired => '将草稿播放到结束后，才能选择采纳此录音。';

  @override
  String get recOptionalAdjustments => '可选的语音调整';

  @override
  String get recAuditionAdjusted => '试听调整后的音频';

  @override
  String get recOriginalAudio => '原始音频';

  @override
  String get recReduceRumble => '减轻低频隆隆声';

  @override
  String get recReduceRumbleHelp => '减少低频噪声，不会移除背景人声。';

  @override
  String get recLevelVolume => '均衡录音音量';

  @override
  String get recLevelVolumeHelp => '调整整段录音，不会剪去停顿。';

  @override
  String get recReadjustHelp => '更改后请再次试听。如果采纳调整后的音频，原始录音也会保留在媒体库中。';

  @override
  String get recDiscard => '丢弃此草稿';

  @override
  String get recReadAloud => '朗读此文字';

  @override
  String get recSmaller => '缩小脚本字号';

  @override
  String get recLarger => '增大脚本字号';

  @override
  String get pfBackCreate => '返回创建';

  @override
  String get pfBack => '返回';

  @override
  String get pfBackSetup => '返回功能设置';

  @override
  String get pfTitle => '个人功能';

  @override
  String get pfCustom => '自定义功能';

  @override
  String get pfLoadFailed => '无法加载本地提示或录音。已保存的材料未更改。';

  @override
  String get pfRoleConflict => '媒体库中已有此文件，但用途不同。';

  @override
  String get pfImportFailed => '无法导入此本地音频。';

  @override
  String get pfChooseOptions => '完成声底选择，并确认结束方式和准备方式。';

  @override
  String get pfChooseBeds => '请选择可用于 Focus 10 和 Focus 11 的本地声底。';

  @override
  String get pfChoosePremix => '请选择预混合的准备录音。';

  @override
  String get pfTimingOverlap => '一段语音跨越了可编辑区块的边界。';

  @override
  String get pfUnknownSection => '未知的 OCF 会话章节。';

  @override
  String get pfRequiresOwnPrep => '请录制此功能的准备部分，以保持引导练习的顺序。';

  @override
  String get pfNeedsSleep => '选择保持睡眠需要包含睡眠阶段。';

  @override
  String get pfPremixDoesNotFit => '所选预混合准备录音无法适配。';

  @override
  String get pfTimingLinks => '个人功能方案的时序关联已损坏。';

  @override
  String get pfMissingTake => '缺少所需的一段语音录音。';

  @override
  String get pfTakesOverlap => '已录制的语音相互重叠或超出时间线限制。';

  @override
  String get pfInvalidName => '请使用 1 至 120 个字符的名称。';

  @override
  String get pfInvalidAudio => '请从媒体库选择音频文件。';

  @override
  String get pfInvalidTime => '请设置零至 24 小时之间的时长。';

  @override
  String get pfInvalidLevels => '请将音频级别设为零至 100%。';

  @override
  String get pfInvalidBlock => '请选择声底和时长，或添加语音以适配时长。';

  @override
  String pfVoicePastEnd(String title) {
    return '一段语音片段超出“$title”的结束时间。';
  }

  @override
  String get pfAssembleFailed => '无法组装此会话。';

  @override
  String get pfRetry => '重试';

  @override
  String get pfAcceptedTake => '已采纳的录音已就绪';

  @override
  String get pfNeedsTake => '需要录音';

  @override
  String get pfSetupHelp => '共享语音只需录制一次。每个功能保留自己的开场、主体和结束语。一切均保留在此设备上。';

  @override
  String pfSeedHelp(String title) {
    return '基于 $title 自定义。请使用自己的录音和声底。这不会更改官方录音。';
  }

  @override
  String get pfTemplate => '功能模板';

  @override
  String get pfSessionName => '会话名称';

  @override
  String pfFocusBed(int level) {
    return 'Focus $level 声底';
  }

  @override
  String pfImportFocus(int level) {
    return '导入 Focus $level 声底';
  }

  @override
  String get pfEnding => '结束方式';

  @override
  String get pfSleepWake => '睡眠强化，然后唤醒返回';

  @override
  String get pfWakeOnly => '不进入睡眠，唤醒返回';

  @override
  String get pfLeaveAsleep => '保持睡眠';

  @override
  String get pfSleepConfirm => '我已检查此功能的结束语适合睡眠';

  @override
  String get pfSleepHelp => '结束语仍会播放，但不会播放唤醒返回和 C1 信号。';

  @override
  String get pfPremix => '改用预混合准备录音';

  @override
  String get pfPremixHelp =>
      '仅选择结束于 Focus 10 的准备片段。不要使用带有唤醒返回的完整会话。它替代从安定到 Focus 10 计数的部分，不替代其他共享旁白。';

  @override
  String get pfPrepExcerpt => '准备录音片段';

  @override
  String get pfImportPrep => '导入准备录音片段';

  @override
  String get pfPremixConfirm => '此片段结束于 Focus 10，且没有唤醒返回';

  @override
  String get pfUsePrompts => '使用已录制的准备提示';

  @override
  String pfReadyCount(int ready, int total) {
    return '所需录音已就绪 $ready/$total';
  }

  @override
  String pfPracticeCount(int ready, int total) {
    return '特定功能引导练习（$ready/$total）';
  }

  @override
  String pfSharedCount(int ready, int total) {
    return '可重复使用的共享语音（$ready/$total）';
  }

  @override
  String get pfReview => '在时间线中审核';

  @override
  String get pfChoose => '选择功能';

  @override
  String get pfSearch => '搜索功能';

  @override
  String get pfNoMatch => '没有匹配的功能';

  @override
  String get pfWordingHelp => '录音前可编辑措辞。更改后的文字仅匹配针对完全相同措辞采纳的录音。';

  @override
  String get pfWords => '要朗读的文字';

  @override
  String get pfRestore => '恢复 OCF 措辞';

  @override
  String pfAcceptedWords(String title) {
    return '加载之前采纳的措辞：$title';
  }

  @override
  String get pfUseWords => '使用此措辞';

  @override
  String get pfOpenRecorder => '打开录音器';

  @override
  String get pfOpener => '功能开场';

  @override
  String get pfBody => '功能主体';

  @override
  String get pfCloser => '功能结束语';

  @override
  String get pfLabelBodyComfort => '身体舒适';

  @override
  String get pfLabelFocus10Approach => '进入 Focus 10';

  @override
  String get pfLabelFocus10Ready => 'Focus 10 就绪';

  @override
  String get pfLabelFocus10ReturnReady => 'Focus 10 返回就绪';

  @override
  String get pfLabelFocus11Close => '关闭 Focus 11';

  @override
  String get pfLabelFocus11ClosePrepare => '准备关闭 Focus 11';

  @override
  String get pfLabelFocus11Closed => 'Focus 11 已关闭';

  @override
  String get pfLabelFocus11Open => '打开 Focus 11';

  @override
  String get pfLabelFocus11OpenPrepare => '准备打开 Focus 11';

  @override
  String get pfLabelFocus11Ready => 'Focus 11 就绪';

  @override
  String get pfLabelFocus20CloseReady => '关闭 Focus 20 就绪';

  @override
  String get pfLabelFocus20Enter => '进入 Focus 20';

  @override
  String get pfLabelRelaxationShortOne => '简短放松一';

  @override
  String get pfLabelRelaxationShortTwo => '简短放松二';

  @override
  String get pfLabelRelaxationShortThree => '简短放松三';

  @override
  String get pfLabelRelaxationShortFour => '简短放松四';

  @override
  String get pfLabelRelaxationShortFive => '简短放松五';

  @override
  String get pfLabelRelaxationShortSix => '简短放松六';

  @override
  String get pfLabelRelaxationShortSeven => '简短放松七';

  @override
  String get pfLabelRelaxationShortEight => '简短放松八';

  @override
  String get pfLabelRelaxationShortNine => '简短放松九';

  @override
  String get pfLabelRelaxationShortTen => '简短放松十';

  @override
  String get pfLabelResonantTuningV3Begin => '共振调谐 v3 开始';

  @override
  String get pfLabelResonantTuningV3Complete => '共振调谐 v3 完成';

  @override
  String get pfLabelSettlingAbdomenLowerBack => '安定腹部和腰背部';

  @override
  String get pfLabelSettlingBegin => '开始安定';

  @override
  String get pfLabelSettlingChestBreathing => '安定胸部和呼吸';

  @override
  String get pfLabelSettlingFace => '安定面部';

  @override
  String get pfLabelSettlingHands => '安定双手';

  @override
  String get pfLabelSettlingHipsThighs => '安定髋部和大腿';

  @override
  String get pfLabelSettlingJawNeck => '安定下颌和颈部';

  @override
  String get pfLabelSettlingLowerLegsFeet => '安定小腿和双脚';

  @override
  String get pfLabelSettlingShoulders => '安定肩部';

  @override
  String get pfLabelSettlingSupport => '安定身体支撑';

  @override
  String get pfLabelSettlingWholeBodyAwareness => '安定全身觉察';

  @override
  String get pfLabelTransmutationBoxBegin => '转化箱开始';

  @override
  String get pfLabelTransmutationBoxComplete => '转化箱完成';

  @override
  String get pfLabelTransmutationBoxPlace => '放置转化箱';

  @override
  String get pfLabelWakingBegin => '开始唤醒';

  @override
  String get pfLabelAccessClosePrepare => '准备关闭访问';

  @override
  String get pfLabelGuidedContinuation => '继续引导';

  @override
  String get pfLabelGuidedFirst => '首段引导';

  @override
  String get pfLabelGuidedHealingStart => '引导疗愈开始';

  @override
  String get pfLabelGuidedHealing2 => '引导疗愈 2';

  @override
  String get pfLabelGuidedHealing3 => '引导疗愈 3';

  @override
  String get pfLabelGuidedHealing4 => '引导疗愈 4';

  @override
  String get pfLabelGuidedHealing5 => '引导疗愈 5';

  @override
  String get pfLabelGuidedHealing6 => '引导疗愈 6';

  @override
  String get pfLabelGuidedProtectionStart => '引导保护开始';

  @override
  String get pfLabelGuidedProtection2 => '引导保护 2';

  @override
  String get pfLabelGuidedProtection3 => '引导保护 3';

  @override
  String get pfLabelGuidedProtection4 => '引导保护 4';

  @override
  String get pfLabelGuidedSecond => '第二段引导';

  @override
  String get pfLabelGuidedWithdrawal => '引导退出';

  @override
  String get pfLabelWakingAlert => '唤醒提醒';

  @override
  String get pfLabelWakingCountToOne => '唤醒数至一';

  @override
  String get pfLabelWakingDescent => '唤醒下降';

  @override
  String get pfLabelWakingTen => '唤醒数至十';

  @override
  String get ofbedChoose => '选择官方 Focus 声底';

  @override
  String ofbedChooseLevel(int level) {
    return '选择官方 Focus $level 声底';
  }

  @override
  String get ofbedTitle => '官方 Focus 声底';

  @override
  String get ofbedHelp =>
      '不含旁白的立体声背景。声底可以循环，以支持更长的会话。下载内容保存在媒体库中，可离线使用。也可导入自己的音频。';

  @override
  String get ofbedGone => '此声底已不在媒体库中。请重新打开选择器再次下载。';

  @override
  String get ofbedSavedRead => '无法从媒体库读取已保存的 Focus 声底。';

  @override
  String get ofbedCanceled => '下载已取消。可以重试。';

  @override
  String get ofbedDownloadFailed => '无法下载 Focus 声底。请检查网络连接和可用空间后重试。';

  @override
  String get ofbedDownloading => '正在下载 Focus 声底';

  @override
  String get ofbedVerifying => '正在验证并保存…';

  @override
  String get ofbedCancel => '取消下载';

  @override
  String get ofbedListError => '无法在媒体库中检查已下载的 Focus 声底。';

  @override
  String get ofbedChecking => '正在检查媒体库中已保存的 Focus 声底';

  @override
  String ofbedSaved(int duration) {
    return '$duration 分钟 · 已保存于媒体库 · 可离线使用';
  }

  @override
  String ofbedSize(int duration, String size) {
    return '$duration 分钟 · $size MB';
  }

  @override
  String get ofbedUnavailable => '无法用作声底';

  @override
  String get ofbedUseSaved => '使用已保存的声底';

  @override
  String get ofbedDownload => '下载声底';

  @override
  String get ofbedConflictNarration => '此媒体库录音标记为旁白，不能用作 Focus 声底。';

  @override
  String get ofbedConflictAffirmation => '此媒体库录音标记为肯定语，不能用作 Focus 声底。';

  @override
  String get ofbedConflictComplete => '此媒体库录音标记为完整录音，不能用作 Focus 声底。';

  @override
  String get ofbedConflictOther => '此媒体库录音不能用作 Focus 声底。';

  @override
  String get ofbedChanged => '媒体库副本已更改。请从媒体库移除后再下载。';

  @override
  String get ofbedBadDuration => '此设备无法验证 Focus 声底的时长。';

  @override
  String get ofbedWrongInstall => '已安装的声底与官方目录条目不匹配。';

  @override
  String get ofbedBadPin => '固定的 OCF 资源无效。';

  @override
  String get ofbedBadSize => '音频大小与发布版本不匹配。';

  @override
  String get ofbedExceededSize => '音频大小超过了发布版本。';

  @override
  String get ofbedBadDigest => '下载校验和不匹配。未安装任何内容。';

  @override
  String get segName => '构建区块';

  @override
  String segDefaultBlockName(int number) {
    return '区块 $number';
  }

  @override
  String get segBlockName => '区块名称';

  @override
  String get segBed => '声底';

  @override
  String get segNone => '无';

  @override
  String get segMissing => '音频缺失';

  @override
  String get segBedStart => '声底起点（秒或 mm:ss）';

  @override
  String get segCompactTime => '时间相对于包含的精简音频。';

  @override
  String get segBedExample => '例如，5:00 表示跳过前五分钟。';

  @override
  String get segLoop => '声底提前结束时循环播放';

  @override
  String get segLoopHelp => '起始偏移仅在进入区块时生效。循环将从音频源开头重新播放。';

  @override
  String get segBedVolume => '声底音量';

  @override
  String get segFocusLevel => 'Focus 级别（可选）';

  @override
  String get segUnspecified => '未指定';

  @override
  String segFocus(int number) {
    return 'Focus $number';
  }

  @override
  String get segSleepFocus => 'Focus 20（睡眠）';

  @override
  String get segSweep => '立体声扫频进入下一区块';

  @override
  String get segSweepHelp =>
      '用于两个不同的 Focus 级别：10、11、12、15 或 21。扫频在衔接前 30 秒开始，并在下一区块的前 4 秒淡出。这与声底间淡化独立。';

  @override
  String get segExit => '退出信号';

  @override
  String get segExitHelp => '在此区块接近结束时播放唤醒 C1 音。下一区块仍会播放。';

  @override
  String get segExitDuration => '退出信号时长（秒或 mm:ss）';

  @override
  String get segExitExample => '例如，30 或 1:00。';

  @override
  String segVoice(int number) {
    return '语音片段 $number';
  }

  @override
  String get segVoiceStart => '语音起点（秒或 mm:ss）';

  @override
  String segVoiceVolume(int number) {
    return '语音片段 $number 音量';
  }

  @override
  String segRemoveVoice(int number) {
    return '移除语音片段 $number';
  }

  @override
  String get segAddVoice => '添加语音片段';

  @override
  String get segFit => '时长适配语音';

  @override
  String get segFitHelp => '使用最后一段语音的结束时间，加上所选尾部时长。';

  @override
  String get segTail => '最后一段语音后的尾部时长（秒或 mm:ss）';

  @override
  String get segLength => '区块时长（秒或 mm:ss）';

  @override
  String get segKeepOrder => '保留区块并添加到播放顺序';

  @override
  String get segKeepOnly => '仅保留在构建区块中';

  @override
  String get segSave => '保存区块';

  @override
  String segPercent(String label, int number) {
    return '$label：$number%';
  }

  @override
  String get segNeedVoice => '请为每个语音片段选择音频文件。';

  @override
  String get segTimeInvalid => '请输入秒数或分钟:秒，例如 5:00。';

  @override
  String get segItemsInvalid => '此时间线的项目过多或内容无效。';

  @override
  String get segSweepInvalid => '请选择 Focus 10、11、12、15 或 21 用于此区块的立体声扫频。';

  @override
  String segSweepNextInvalid(String block) {
    return '对于“$block”之后的立体声扫频，请为下一区块选择不同的 Focus 级别：10、11、12、15 或 21。';
  }

  @override
  String get segSweepOrExit => '请在此区块结束时的退出信号和立体声扫频中二选一。';

  @override
  String segMissingBed(String title) {
    return '请恢复“$title”缺失的声底。';
  }

  @override
  String segBadBedRange(String title) {
    return '“$title”中的声底起点或范围不可用。';
  }

  @override
  String segMissingVoice(String title) {
    return '请恢复“$title”缺失的语音片段。';
  }

  @override
  String segCompactShort(String title) {
    return '“$title”需要的音频多于此精简副本所包含的内容。请选择完整声底或缩短区块。';
  }

  @override
  String get segSaveFailed => '无法保存此区块。';

  @override
  String get clipCouldNotPlay => '无法从此位置开始播放。';

  @override
  String get clipInvalidRange => '请在原始音频范围内选择起点和终点。终点必须在起点之后。';

  @override
  String get clipNameLimit => '请输入不超过 120 个字符的名称。';

  @override
  String get clipSaving => '正在保存音频摘录…';

  @override
  String get clipExporting => '正在导出音频摘录…';

  @override
  String get clipWav => 'WAV 音频';

  @override
  String get clipCanceled => '导出已取消。';

  @override
  String get clipFileExists => '已有同名文件。请选择新名称。';

  @override
  String get clipSaved => 'WAV 摘录已保存。';

  @override
  String get clipSaveFailed => '无法保存摘录。';

  @override
  String get clipPrepareFailed => '无法准备此摘录。请检查可用存储空间。';

  @override
  String clipPosition(String time) {
    return '播放位置：$time 秒';
  }

  @override
  String get clipPlot => '音频图';

  @override
  String get clipPlotHelp => '使用范围滑块或精确时间调整剪辑范围。';

  @override
  String clipViewRange(String start, String end, String view) {
    return '$start–$end 秒 · $view';
  }

  @override
  String get clipUnavailable => '音频视图不可用';

  @override
  String get clipReading => '正在读取音频视图…';

  @override
  String get clipSpectrumDetail => '频谱图（0–12 kHz）';

  @override
  String get clipStereoWave => '立体声波形';

  @override
  String clipSeconds(String time) {
    return '$time 秒';
  }

  @override
  String clipMarks(String start, String end) {
    return '起点 $start 秒 · 终点 $end 秒';
  }

  @override
  String get clipInvalidPreview => '请选择有效的起点和终点进行预览。';

  @override
  String get clipPause => '暂停';

  @override
  String get clipFromPlayhead => '从播放头开始播放';

  @override
  String get clipPreview => '预览选定范围';

  @override
  String get clipZoomIn => '放大播放头附近';

  @override
  String get clipZoomOut => '缩小播放头附近';

  @override
  String get clipTools => '更多时间线工具';

  @override
  String get clipEarlier => '查看前段';

  @override
  String get clipLater => '查看后段';

  @override
  String get clipFit => '适应整条音轨';

  @override
  String get clipWaveform => '波形';

  @override
  String get clipSpectrogram => '频谱图';

  @override
  String get clipSetStart => '将播放头位置设为起点';

  @override
  String get clipSetEnd => '将播放头位置设为终点';

  @override
  String get clipPrecise => '精确时间';

  @override
  String get clipHead => '播放头位置';

  @override
  String get clipStart => '开始时间';

  @override
  String get clipEnd => '结束时间';

  @override
  String get clipTimeExample => '请输入秒数或分钟:秒，例如 1:30.5。';

  @override
  String get clipDetails => '摘录详情';

  @override
  String get clipExcerptName => '摘录名称';

  @override
  String get clipRole => '摘录用途';

  @override
  String get clipBed => '双耳节拍或声底';

  @override
  String get clipSaveTrim => '保存裁剪后的副本';

  @override
  String get clipSaveLibrary => '将摘录保存到媒体库';

  @override
  String get clipExport => '导出 WAV 摘录';

  @override
  String get clipTrim => '裁剪副本';

  @override
  String get clipCreate => '制作音频摘录';

  @override
  String get settingsCopyPrivacyTitle => '本地存储和隐私';

  @override
  String get settingsCopyPrivacy =>
      '无需账户，不含分析、广告或自动上传。录音、导入的文件和混音保留在此设备上。只有在您要求检查或下载公开的 OCF 录音时才使用网络。';

  @override
  String get settingsCopyPortable =>
      '导出配方 JSON 会分享设置和音频引用。导出会话 ZIP 包含封面和您选择的音频。分享前请检查个人封面和备注。';

  @override
  String get settingsCopyToneNotice =>
      '通用噪声和合成测试音不是 OCF 或 Farfield 配置。已下载的官方音轨以完整录音形式播放。';

  @override
  String get settingsCopyClosingDesktop => '在桌面端，关闭窗口会停止播放并退出。';

  @override
  String get settingsCopyCopyingAudio => '正在将音频复制到此设备';

  @override
  String get settingsCopyThemeLoadFailed => '无法加载已保存的主题。';

  @override
  String get settingsCopyThemeSaveFailed => '无法保存主题。请重试。';

  @override
  String get settingsCopyFormatTitle => '官方录音格式';

  @override
  String get settingsCopyPreferredFormat => '首选官方录音格式';

  @override
  String get settingsCopyFormatReading => '正在读取格式偏好设置…';

  @override
  String get settingsCopyFormatHelp =>
      'FLAC 为无损格式，占用更多空间。MP3 占用空间较少。此设置适用于原始官方录音的播放和保存离线副本。现有副本和完整版本下载包保持不变。';

  @override
  String get settingsCopyFormatLoadFailed => '无法读取音频格式偏好设置。';

  @override
  String get settingsCopyFormatSaveFailed => '无法保存音频格式偏好设置。请重试。';

  @override
  String get settingsCopyFormatRetry => '重试格式偏好设置';

  @override
  String get settingsCopyPracticeTitle => '练习历史';

  @override
  String get settingsCopyPracticeCount => '统计完整收听次数';

  @override
  String get settingsCopyPracticeHelp =>
      '新的本地媒体库默认开启计数。除非导出备份，否则计数保留在此设备上。完整收听一段原始官方录音会为该版本计数一次。智能播放、提前停止和跳过未收听音频均不计数。不会更改您的掌握标记。';

  @override
  String get settingsCopyPracticeClear => '清除完整收听次数';

  @override
  String get settingsCopyPracticeConfirm => '清除完整收听次数？';

  @override
  String get settingsCopyPracticeClearAction => '清除计数';

  @override
  String get settingsCopyPracticeClearHelp =>
      '此操作将移除此设备中的收听次数。掌握标记、收藏、音频及已导出备份保持不变。';

  @override
  String get settingsCopyPracticeLoadFailed => '无法读取本地练习设置。';

  @override
  String get settingsCopyPracticeSaveFailed => '无法更改本地练习设置。';

  @override
  String get settingsCopyAbout => '关于 OCF';

  @override
  String get settingsCopyBuildReading => '正在读取构建信息…';

  @override
  String settingsCopyBuildVersion(String value) {
    return '版本：$value';
  }

  @override
  String settingsCopyBuildNumber(String value) {
    return '构建号：$value';
  }

  @override
  String settingsCopyBuildDate(String value) {
    return '构建日期（UTC）：$value';
  }

  @override
  String get settingsCopyBuildMissing => '未记录';

  @override
  String get settingsCopyChangelog => '应用更新日志';

  @override
  String get settingsCopyBuildCopied => '已复制构建详情。';

  @override
  String get settingsCopyBuildCopy => '复制构建详情';

  @override
  String get settingsCopyAndroidPrivacy => 'Android 应用隐私政策';

  @override
  String get settingsCopySource => '源代码和参与贡献';

  @override
  String get settingsCopyDiscord => 'OCF 社区 Discord';

  @override
  String get playerOpen => '打开正在播放';

  @override
  String playerOpenNamed(String title) {
    return '打开正在播放：$title';
  }

  @override
  String get playerResume => '继续';

  @override
  String playerRemaining(String time) {
    return '剩余 $time';
  }

  @override
  String playerCover(String title) {
    return '$title 的封面图片';
  }

  @override
  String playerElapsed(String time) {
    return '已播放：$time';
  }

  @override
  String playerTimer(String time) {
    return '睡眠计时器：$time';
  }

  @override
  String playerLimit(String time) {
    return '总时长限制：$time';
  }

  @override
  String get playerVolume => '音量';

  @override
  String get playerMuted => '音量：静音（0%）';

  @override
  String playerLevel(String percent) {
    return '音量：$percent';
  }

  @override
  String get playerVolumeHelp => '仅更改 OCF 音频。请使用设备控件调整系统音量。';

  @override
  String get playerTimerHelp => '仅在播放时倒计时。暂停播放也会暂停计时。';

  @override
  String get playerRestart => '停止并设置新会话';

  @override
  String get playerDetails => '会话详情';

  @override
  String get playerPosition => '播放位置';

  @override
  String playerPositionValue(String current, String total) {
    return '$current/$total';
  }

  @override
  String playerElapsedTime(String time) {
    return '已播放时间：$time';
  }

  @override
  String playerTotalTime(String time) {
    return '总时长：$time';
  }

  @override
  String get playerSeeking => '正在跳转…';

  @override
  String playerHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时',
      one: '$count 小时',
    );
    return '$_temp0';
  }

  @override
  String playerMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟',
      one: '$count 分钟',
    );
    return '$_temp0';
  }

  @override
  String playerSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 秒',
      one: '$count 秒',
    );
    return '$_temp0';
  }

  @override
  String playerPercentSpoken(int count) {
    return '百分之 $count';
  }

  @override
  String get playerLocal => '本地音频';

  @override
  String get playerTimeline => '自定义时间线';

  @override
  String get playerSavedMix => '已保存的自定义混音';

  @override
  String get playerOriginal => '原始录音';

  @override
  String playerBasedOn(String origin) {
    return '自定义 · 基于 $origin';
  }

  @override
  String get playerSeekFailed => '无法跳转。播放位置未更改。';

  @override
  String get workingBedSwapAction => '替换当前时间线内的声底';

  @override
  String get workingTimelineSeparate =>
      '当前时间线是独立的草稿，即使删除命名会话后也如此。这些更改不会编辑任何命名会话。';

  @override
  String get workingBedSwapSaved => '当前时间线已更新。原始录音仍保留在媒体库中。';

  @override
  String get workingTimelineChanged => '当前时间线已更改。请重新打开并审核当前草稿。';

  @override
  String get workingTimelineReset => '重置当前时间线';

  @override
  String get workingTimelineResetHelp =>
      '清除当前草稿，包括尚未保存的更改及封面？命名会话、已保存的区块和媒体库录音将保留。';

  @override
  String get workingTimelineResetApply => '重置草稿';

  @override
  String get workingTimelineResetDone => '当前时间线已重置。已保存的会话和录音已保留。';

  @override
  String get workingTimelineResetFailed => '无法重置当前时间线。草稿已保留。';

  @override
  String get backupCategoryReminders => '提醒和睡前声音';

  @override
  String get reminderBackupPending => '您的备份包含提醒。请先审核，提醒才能发送通知。';

  @override
  String get reminderBackupReview => '审核已导入的提醒';

  @override
  String get reminderBackupReviewHelp =>
      '备份中的提醒保留其保存的设置及开关状态。其他提醒保持不变。重复提醒采用新设备的本地时钟；一次性提醒保持原定的绝对时间，并以本地时间显示。';

  @override
  String get reminderBackupEnabled => '开启';

  @override
  String get reminderBackupDisabled => '关闭';

  @override
  String get reminderBackupExpired => '已过期。不会安排此提醒。';

  @override
  String reminderBackupScheduledAt(String dateTime) {
    return '开启：$dateTime';
  }

  @override
  String get reminderBackupSoundIncluded => '包含自定义睡前声音。';

  @override
  String get reminderBackupApply => '恢复这些提醒';

  @override
  String get reminderBackupDiscard => '丢弃导入的设置';

  @override
  String get reminderBackupDiscardHelp => '丢弃此待处理设置？当前提醒和原始备份保持不变。';

  @override
  String get reminderBackupApplied => '提醒已恢复。';

  @override
  String get reminderBackupFailed => '无法恢复此提醒设置。可以审核后重试。';

  @override
  String get audioReplaceAll => '替换所有使用位置';

  @override
  String audioReplaceFor(String title) {
    return '请选择用于替换“$title”的音频。继续之前，请审核将更改的位置。';
  }

  @override
  String get audioReplaceChoose => '选择替换音频';

  @override
  String get audioReplaceNoCandidates => '媒体库尚无兼容的录音。请先添加录音。';

  @override
  String get audioReplaceReviewAgain => '无法完成替换。请重新选择录音并审核当前使用位置。';

  @override
  String audioReplaceWorkingCount(int count) {
    return '当前时间线区块：$count';
  }

  @override
  String audioReplacePresetCount(int count) {
    return '可重复使用的区块：$count';
  }

  @override
  String audioReplaceIncomplete(int count) {
    return '无法安全替换的使用位置：$count。原始录音将保留在媒体库中。';
  }

  @override
  String get audioReplaceAndDelete => '替换并删除原录音';

  @override
  String get audioReplaceEditable => '替换可编辑的使用位置';

  @override
  String get audioReplaceDeleted => '音频已替换。原始录音已删除。';

  @override
  String get audioReplaceKept => '已在可行的位置替换音频。原始录音仍在媒体库中。';

  @override
  String get smartDefaultTitle => '智能播放默认设置';

  @override
  String get smartDefaultHelp =>
      '打开录音的智能播放设置，选择用作应用默认设置。其他受支持的会话将在适用时采用相同选项启动。单个会话保存的选项优先。这不会更改原始播放按钮或下载音频。';

  @override
  String get smartDefaultNone => '未保存应用范围的选项。';

  @override
  String get smartDefaultClear => '清除应用默认设置';

  @override
  String get smartDefaultCleared => '已清除应用默认设置。单个会话的选项未更改。';

  @override
  String get smartDefaultUse => '用作应用默认设置';

  @override
  String get smartDefaultSaved => '已保存应用默认设置。未下载任何内容。';

  @override
  String get smartDefaultApplied => '在适用时使用应用默认设置。';

  @override
  String get smartDefaultLoadFailed => '无法读取智能播放默认设置。';

  @override
  String get smartDefaultSaveFailed => '无法保存智能播放选项。请重试。';

  @override
  String get smartSessionOverrideHelp => '此会话有自己保存的选项。';

  @override
  String get smartSessionUseDefault => '移除已保存的会话选项';

  @override
  String get smartSessionReset => '已移除此会话保存的选项。适用时采用应用默认设置。';

  @override
  String get smartSessionRememberOriginal => '记住此会话的原始录音选项';

  @override
  String get smartSessionOriginalSaved => '已为此会话保存原始录音选项。应用默认设置不变。';

  @override
  String get clOpenError => '无法打开更新日志。请重试';

  @override
  String get clOpening => '正在打开应用更新日志';

  @override
  String get clInstalled => '已安装版本';

  @override
  String clInstalledVersion(String version) {
    return '已安装版本：$version';
  }

  @override
  String get clNoInstalledNotes => '未附带此已安装版本的说明。';

  @override
  String get clNoNotes => '未附带发布说明。';

  @override
  String get clLatest => '最新随附版本';

  @override
  String get clOlder => '较早版本';

  @override
  String get clEnglishNotes => '发布说明为英语。';

  @override
  String get privacyOpenError => '无法打开政策。请重试';

  @override
  String get privacyOpening => '正在打开隐私政策';

  @override
  String privacyWebsite(String url) {
    return '网站：$url';
  }

  @override
  String get privacyEnglishPolicy => '随附政策为英语。';

  @override
  String get morningCuePickerTitle => '选择指南提示词';

  @override
  String get morningCuePickerHistorical => '原始 Human Plus';

  @override
  String get morningCuePickerSearch => '搜索提示词';

  @override
  String get morningCuePickerLoadError => '无法打开提示词目录。现有提示词未更改。';

  @override
  String get morningCuePickerLoading => '正在加载指南提示词';

  @override
  String get morningCuePickerEmpty => '没有匹配的提示词。';

  @override
  String get morningCuePickerAlreadyAdded => '已添加';

  @override
  String get prFavoriteFailed => '无法更改收藏。';

  @override
  String get prDeleteConfirm => '删除此肯定语？';

  @override
  String get prDeleteBody => '这将移除此设备上的个人肯定语及收藏标记。备份中的副本不受影响。';

  @override
  String get prCancel => '取消';

  @override
  String get prDelete => '删除肯定语';

  @override
  String get prDeleted => '肯定语已删除。';

  @override
  String get prDeleteFailed => '无法删除肯定语。请查看已保存的项目后重试。';

  @override
  String get prSavedItemsError => '无法打开已保存的项目。未更改任何内容。';

  @override
  String get prOfflineCatalogError => '无法打开离线公共肯定语库。';

  @override
  String get prRetry => '重试';

  @override
  String get prLoading => '正在加载练习项目';

  @override
  String get prEditOrCopy => '编辑个人肯定语，或制作已发布肯定语的副本。';

  @override
  String get prAdd => '添加肯定语';

  @override
  String get prRecord => '录制肯定语音轨';

  @override
  String get prSearch => '搜索肯定语';

  @override
  String get prBrowse => '浏览';

  @override
  String get prFavorites => '收藏';

  @override
  String get prPersonal => '我的肯定语';

  @override
  String get prCategory => '类别';

  @override
  String get prAllCategories => '全部类别';

  @override
  String get prSort => '排序方式';

  @override
  String get prRecommended => '推荐';

  @override
  String get prAscending => 'A–Z';

  @override
  String get prDescending => 'Z–A';

  @override
  String get prNoMatch => '没有匹配的肯定语。';

  @override
  String get prNoFavorites => '没有可显示的收藏。';

  @override
  String get prNoPersonal => '尚无个人肯定语。';

  @override
  String get prNoAffirmations => '没有可用的肯定语。';

  @override
  String get prFavoriteSuffix => ' · 已收藏';

  @override
  String get prPersonalOptions => '个人肯定语选项';

  @override
  String get prOptions => '肯定语选项';

  @override
  String get prEdit => '编辑肯定语';

  @override
  String get prCopy => '制作个人副本';

  @override
  String get prUnfavorite => '取消收藏';

  @override
  String get prFavorite => '添加到收藏';

  @override
  String get prRecordThis => '录制此肯定语';

  @override
  String get prCueMissing => '提示词文字不可用';

  @override
  String get prOcfFunction => 'OCF 功能';

  @override
  String get prHistorical => '历史 Human Plus';

  @override
  String get prCustomCue => '自定义提示词';

  @override
  String get prRoutineIntro => '按照已保存的顺序显示早晨提示词。';

  @override
  String get prEditMorning => '编辑早晨流程';

  @override
  String get prEmptyMorningImport => '尚无流程。请导入含“我的早晨”流程的网站备份。';

  @override
  String get prEmptyMorningEdit => '尚无流程。请编辑以添加个人提示词，或导入网站备份。';

  @override
  String get prMorningAffirmations => '早晨肯定语';

  @override
  String get prFavoriteToAdd => '在肯定语中收藏一句文字，即可在此显示。';

  @override
  String get prEditToAdd => '使用编辑早晨流程来选择在此显示的肯定语。';

  @override
  String get prOpenAffirmations => '打开肯定语';

  @override
  String get prBack => '返回上一页面';

  @override
  String get prAdded => '肯定语已添加。';

  @override
  String get prUpdated => '肯定语已更新。';

  @override
  String get prEnterAffirmation => '请输入肯定语。';

  @override
  String get prLength => '请使用不超过 500 个字符。';

  @override
  String get prSaveFailed => '无法保存。草稿仍在这里。';

  @override
  String get prNew => '新肯定语';

  @override
  String get prPrivateWording => '除非导出备份，否则您的文字保留在此设备上。';

  @override
  String get prYourAffirmation => '您的肯定语';

  @override
  String get prAffirmationCategory => '肯定语类别';

  @override
  String get prSaving => '正在保存…';

  @override
  String get prSave => '保存肯定语';

  @override
  String get mrAddCue => '添加个人提示词';

  @override
  String get mrEditCue => '编辑个人提示词';

  @override
  String get mrCueText => '提示词文字';

  @override
  String get mrKeepCue => '保留提示词';

  @override
  String get mrSaveError => '无法保存。更改仍在这里。';

  @override
  String get mrChooseCue => '选择指南提示词';

  @override
  String get mrSave => '保存流程';

  @override
  String get mrReorderHelp => '重新排序或移除任意提示词。官方措辞保持不变；个人提示词可以编辑。保存前不会更改任何内容。';

  @override
  String get mrEditShort => '编辑提示词';

  @override
  String get mrRemove => '从流程中移除';

  @override
  String get mrAffirmationHelp => '选择并排列想在此阅读的肯定语。从“我的早晨”移除一句文字后，它仍保留在肯定语中。';

  @override
  String get mrAddAffirmations => '添加肯定语';

  @override
  String get mrUnavailable => '肯定语不可用';

  @override
  String get mrChooseAffirmations => '选择肯定语';

  @override
  String get mrNoMore => '没有更多符合条件的肯定语可添加。';

  @override
  String prMissingFavorites(int count) {
    return '有 $count 个已保存的收藏不在此离线目录中。其引用仍然保留。';
  }

  @override
  String mrOptionsFor(String wording) {
    return '$wording 的选项';
  }

  @override
  String mrAffirmationOrdinal(int position) {
    return '$position. 肯定语';
  }

  @override
  String mrMoveUp(String wording) {
    return '上移：$wording';
  }

  @override
  String mrMoveDown(String wording) {
    return '下移：$wording';
  }

  @override
  String mrAddSelected(int count) {
    return '添加已选项目（$count）';
  }

  @override
  String get mpActionFailed => '无法完成该操作。请检查已保存的会话。';

  @override
  String get mpNoMoreSessions => '没有其他已保存的会话。请先保存自定义混音、时间线或录制的肯定语音轨。';

  @override
  String get mpSessionAdded => '会话已添加到“我的早晨”。';

  @override
  String get mpPlaySession => '播放会话';

  @override
  String get mpRemoved => '快捷方式已移除。已保存的会话仍在媒体库中。';

  @override
  String get mpPinned => '已固定的会话';

  @override
  String get mpHelp => '启动添加在此的任意已保存会话。不会自动播放。';

  @override
  String get mpEmpty => '尚未固定任何会话。';

  @override
  String get mpAddSession => '添加已保存的会话';

  @override
  String get mpPinSession => '固定已保存的会话';

  @override
  String get mpSearchSession => '搜索已保存的会话';

  @override
  String get mpNoMatch => '没有匹配项。';

  @override
  String get mpNarrow => '搜索以缩小结果范围。';

  @override
  String get atFailed => '无法完成。录音和已保存的会话保持不变。';

  @override
  String get atChooseVoiceAndBed => '请选择语音和可用的声底，或不使用声底。';

  @override
  String get atHeading => '录制的肯定语音轨';

  @override
  String get atBreadcrumb => '录制音轨';

  @override
  String get atDescription => '录制自己的文字，或选择已经录制的语音片段。可选用本地背景声或双耳节拍声底。';

  @override
  String get atTrackName => '音轨名称';

  @override
  String get atRecordVoice => '录制自己的语音';

  @override
  String get atVoiceClip => '肯定语录音';

  @override
  String get atVoiceLevel => '语音音量';

  @override
  String get atBackground => '背景声底';

  @override
  String get atNoBackground => '无背景声';

  @override
  String get atImport => '导入声底';

  @override
  String get atBackgroundLevel => '背景音量';

  @override
  String get atLoop => '声底根据需要循环播放，并与录音同时结束。';

  @override
  String get atPin => '保存时将此音轨固定到“我的早晨”';

  @override
  String get atPreview => '预览音轨';

  @override
  String get atPinned => '音轨已保存并固定到“我的早晨”。';

  @override
  String get atSaved => '音轨已保存在此设备上。';

  @override
  String get atSave => '保存肯定语音轨';

  @override
  String get atWorking => '正在处理肯定语音轨';

  @override
  String mpRemoveNamed(String title) {
    return '从“我的早晨”移除 $title';
  }

  @override
  String get sharedVoiceLoadFailed => '无法检查已保存的录音。请重试。';

  @override
  String get sharedVoiceRecordFailed => '无法打开录音器。已保存的录音未更改。';

  @override
  String get sharedVoiceDone => '暂时完成';

  @override
  String get sharedVoiceRetry => '重试';

  @override
  String sharedVoiceProgress(int ready, int total) {
    return '共享录音已就绪 $ready/$total';
  }

  @override
  String sharedVoiceRecordNext(String label) {
    return '录制下一段：$label';
  }

  @override
  String get sharedVoiceComplete => '所有标准共享录音均已就绪。';

  @override
  String get sharedVoiceHowTo =>
      '这些标准提示只需录制一次，即可在个人功能中重复使用。可按需要录制任意数量，随时回来继续。特定功能的脚本仍在构建器中。';

  @override
  String get sharedVoiceIndividual => '查看各个共享提示';

  @override
  String get sharedVoiceAccepted => '已采纳的录音已就绪';

  @override
  String get sharedVoiceMissing => '需要录音';

  @override
  String sharedVoicePromptNumber(int number) {
    return '共享提示 $number';
  }

  @override
  String get helpQuickPlaySourceTitle => '选择音频和背景声音';

  @override
  String get helpQuickPlaySource =>
      '打开播放 → 快速播放。使用预设选择确切的 Focus 声底或 Farfield 预设，使用媒体库选择已保存的音轨，或在 Android、Linux、Windows、macOS 和 iOS 上选择文件，直接播放 WAV、FLAC、MP3 或 M4A，无需添加到媒体库。快速播放不会创建已保存会话。Android 和 Linux 也接受兼容的 OGG 文件。M4A 和 OGG 会在本地解码为临时 WAV 文件，可能需要更多存储空间。';

  @override
  String get helpQuickPlayOffline =>
      '联网时下载一次预设。带编号的 Focus 声底及其 MSS 变体分组显示。已保存的预设和媒体库中的音频可离线使用。';

  @override
  String get helpQuickPlayBackground =>
      '选择粉红、棕色或白噪声、缓慢立体声扫动的粉红噪声、雨声或海浪声。只有扫动粉红噪声会在 20 秒内从左向右再轻缓返回；主音频保持原有立体声平衡。调整背景音量，或选择移除音频以只收听自己的音频。现场录音（立体声雨声和海洋声；单声道海声）与合成雨声和海浪声不同。请在设置 → 开源许可证中查阅创作者和 CC0 署名信息。';

  @override
  String get helpQuickPlayTimerTitle => '选择何时停止播放';

  @override
  String get helpQuickPlayTimer =>
      '关闭循环音频以仅播放一次。选择播放指定时长或在指定时间结束。时长统计实际播放时间，随音频暂停。即使暂停，时钟时间仍固定不变。计时器最多可设为未来 24 小时。';

  @override
  String get helpQuickPlayUntimed =>
      '若要不受时间限制地循环播放，请启用循环音频并选择直至停止。在正在播放中使用停止来结束播放。';

  @override
  String get helpQuickPlayScreenshot =>
      '已安装版本的快速播放设置，显示所选音频文件、音频源音量 100%、海浪声和背景音量 25%。';

  @override
  String get helpQuickCustomBackgroundScreenshot =>
      '快速播放使用外部自定义背景文件，已启用背景循环，并设有独立音量。';

  @override
  String get quickPlay => '快速播放';

  @override
  String get quickSaveFavorite => '保存到收藏';

  @override
  String get quickFavoriteName => '收藏名称';

  @override
  String get quickFavoriteTemporaryHelp => '选择文件仅为临时使用。保存收藏需确认后才会将选定文件复制到媒体库。';

  @override
  String get quickFavoriteCopyFiles => '保存此收藏会将选定的外部音频复制到媒体库。原始文件不会更改。';

  @override
  String get quickFavoriteSaving => '正在保存收藏…';

  @override
  String get quickFavoriteSaved => '快速播放收藏已保存。';

  @override
  String get quickFavoriteMissing => '音频不可用。请恢复或下载原始音频后使用此收藏。';

  @override
  String get helpQuickFavoriteScreenshot => '快速播放收藏命名对话框，需明确确认将外部文件复制到媒体库。';

  @override
  String get helpQuickPlayFavorites =>
      '在快速播放中选择保存到收藏，或在正在播放中点击心形图标，以保留音频源、背景、音量、循环选项和计时器。仅在明确保存时，直接打开的文件才会复制到媒体库。打开播放 → 收藏，审核并启动已保存的设置。按时钟停止时采用下一个对应时间。已保存设置及其可用音频会随已保存会话备份一同移植；普通快速播放仍为临时使用。';

  @override
  String get helpQuickIntervalReminder =>
      '在含声底的区块、可重复使用的区块或单个实例、Focus 旅程保持阶段或快速播放中启用间隔提醒。默认关闭。选择锣声、风铃音或媒体库/文件中最多 8 秒的声音，设置 1–60 分钟的间隔及独立音量。暂停时播放时钟停止；跳转不会补播错过的提醒。提醒不能与结束淡出、计时器或明确的过渡音或唤醒音重叠。选择文件会明确将短音添加到媒体库；已保存配置保留其引用。';

  @override
  String get quickPlayHelp => '无需创建会话即可播放或循环音频。';

  @override
  String get quickFocus => 'Focus 或预设';

  @override
  String get quickAudioFile => '音频文件';

  @override
  String get quickLibrary => '从媒体库选择';

  @override
  String get quickImport => '打开音频文件';

  @override
  String get quickImportFailed => '无法打开该音频文件。';

  @override
  String get quickNoBackground => '无背景声';

  @override
  String get quickPinkNoise => '粉红噪声';

  @override
  String get quickSweepingPinkNoise => '缓慢立体声扫动粉红噪声';

  @override
  String get quickBrownNoise => '棕色噪声';

  @override
  String get quickWhiteNoise => '白噪声';

  @override
  String get quickRainField => '雨声（现场录音，立体声）';

  @override
  String get quickOceanField => '海洋声（现场录音，立体声）';

  @override
  String get quickSeaField => '海声（现场录音，单声道）';

  @override
  String get quickRain => '雨声';

  @override
  String get quickOcean => '海浪声';

  @override
  String get quickLoop => '循环音频';

  @override
  String get quickBackground => '背景声音';

  @override
  String get quickBackgroundVolume => '背景音量';

  @override
  String get quickCustomBackground => '自定义背景音频';

  @override
  String get quickBackgroundLibrary => '从媒体库选择背景声';

  @override
  String get quickOpenBackground => '打开背景音频文件';

  @override
  String get quickClearBackground => '清除背景声选择';

  @override
  String get quickLoopBackground => '循环背景音频';

  @override
  String get quickLoopBackgroundHelp => '关闭后，背景音频仅播放一次，主音频继续独立播放。';

  @override
  String get quickChooseBackground => '请先选择自定义背景音频文件。';

  @override
  String get quickBackgroundOpenFailed => '无法打开该背景音频文件。';

  @override
  String get quickBackgroundUnavailable => '所选背景音频不可用。请重新选择。';

  @override
  String get helpQuickCustomBackground =>
      '在背景声音中，使用预设选择内置声音，使用媒体库选择已保存的音轨，或选择文件，从系统选择器打开 WAV、FLAC、MP3 或 M4A 文件。它是独立的立体声音频层，不会替换 Focus 声底。循环背景音频默认开启；关闭后背景声可结束，而主音频继续播放。开始前可清除选择或选择其他文件。直接选择的文件仅临时使用，除非明确保存为收藏。音频源和背景声的音量仍可独立调整。自定义背景名称仅显示在应用播放器中；系统播放控件和通知显示通用背景标签。Android 和 Linux 也接受兼容的 OGG 文件。M4A 和 OGG 会在本地解码为临时 WAV 文件，可能需要更多存储空间。';

  @override
  String get quickRealtimeBed => '实时生成';

  @override
  String get helpQuickRealtimeBed =>
      '如果显示“实时生成”，快速播放可以在设备上合成此底音，无需下载。实时选择仅临时有效。如要收藏，请使用已下载的版本。';

  @override
  String get quickFocusBedVolume => 'Focus 声底音量';

  @override
  String get quickSourceVolume => '音频源音量';

  @override
  String get helpQuickPlayLevels =>
      '独立于背景声音，将 Focus 声底（或音频源）的音量调整为 0% 至 100%。选择背景声音后，两种音量均可在正在播放中调整。每次新建快速播放设置时，音频源音量从 100% 开始。音量控制整个混音；降低音频源音量会保留其立体声平衡，不会提升背景音量。普通快速播放不会保存会话，这些临时音量也不包含在备份中，除非明确保存为收藏。移除背景声音，即可按通常的完整音量播放音频源。';

  @override
  String get quickDuration => '播放指定时长';

  @override
  String get quickUntilStopped => '直至停止';

  @override
  String get quickEndAt => '在指定时间结束';

  @override
  String get quickPickTime => '选择结束时间';

  @override
  String get quickHours => '小时';

  @override
  String get quickMinutes => '分钟';

  @override
  String get quickChooseSource => '请先选择 Focus 声底或音频文件。';

  @override
  String get quickInvalidDuration => '请输入 1 分钟至 24 小时之间的时长。';

  @override
  String get quickInvalidEnd => '请选择未来 24 小时内的有效结束时间。';

  @override
  String get quickStart => '开始播放';

  @override
  String get quickStartFailed => '无法启动快速播放。请检查音频后重试。';

  @override
  String quickEndsAt(String time) {
    return '结束于 $time';
  }

  @override
  String get quickWallTimerHelp => '暂停时，结束时间保持固定。';

  @override
  String get quickPresetPicker => '选择 Focus 声底或 Farfield 预设';

  @override
  String get quickPresetSearch => '搜索 Focus 和 Farfield';

  @override
  String quickPresetDownloading(String name, int current, int total) {
    return '正在下载 $name（$current/$total）';
  }

  @override
  String quickPresetVerifying(String name, int current, int total) {
    return '正在验证 $name（$current/$total）…';
  }

  @override
  String get quickPresetDownloadMissing => '下载缺失的预设';

  @override
  String quickPresetBatchConfirm(int count, String size) {
    return '下载 $count 个缺失的预设？仍需传输约 $size。已保存的预设将被跳过。';
  }

  @override
  String quickPresetBatchSaved(int count) {
    return '已保存 $count 个预设以供离线使用。';
  }

  @override
  String quickPresetSaved(String name) {
    return '已保存以供离线使用：$name';
  }

  @override
  String quickPresetQueued(String name) {
    return '已加入队列：$name';
  }

  @override
  String get quickPresetPaused => '下载已暂停。再次启动以继续下载剩余数据。';

  @override
  String get quickPresetForegroundOnly => 'Android 后台下载目前不可用。请保持 OCF 打开以继续。';

  @override
  String get helpQuickPlayDownloads =>
      '使用下载缺失的预设，在开始前查看剩余数据量。下载期间可继续浏览、播放已保存的预设，或退出选择器。下载完成时会显示简短消息。在 Android 上，如有下载通知，可查看该通知。如果下载中断，请重新选择预设或下载缺失的预设，以重复使用已保存文件和部分下载内容。';

  @override
  String get quickPresetStorageBusy => '请等待存储清理完成后重试。';

  @override
  String get officialSaveQueued => '已加入离线下载队列';

  @override
  String officialSaveWaiting(int count) {
    return '队列中等待：$count';
  }

  @override
  String get officialSaveQueuedCopy => '此次下载将在队列中等待。保存完成后，再次选择复制到文件夹。';

  @override
  String get officialSavePause => '暂停下载';

  @override
  String get officialSavePaused => '下载已暂停。再次选择保存离线副本以继续。';

  @override
  String get officialSaveBackgroundPaused => 'Android 已暂停后台下载。再次选择保存离线副本以继续。';

  @override
  String smartDownloadAudio(String name) {
    return '正在下载 $name…';
  }

  @override
  String get pfBlockOpener => '开场';

  @override
  String get pfBlockSettleIn => '安定下来';

  @override
  String get pfBlockTransmutationBox => '转化箱';

  @override
  String get pfBlockRelaxation => '放松';

  @override
  String get pfBlockFocusTen => 'Focus 10';

  @override
  String get pfBlockResonantTuning => '共振调谐';

  @override
  String get pfBlockGuidedPractice => '引导练习';

  @override
  String get pfBlockOpenFocusEleven => '打开 Focus 11';

  @override
  String get pfBlockFunctionPractice => 'Focus 11：功能练习';

  @override
  String get pfBlockReturnToFocusTen => '返回 Focus 10';

  @override
  String get pfBlockFocusTenRest => 'Focus 10 休息';

  @override
  String get pfBlockEnterFocusTwenty => '进入 Focus 20';

  @override
  String get pfBlockQuietRepetitions => 'Focus 20：安静重复';

  @override
  String get pfBlockLeaveFocusTwenty => '离开 Focus 20';

  @override
  String get pfBlockWakingReturn => '唤醒返回';

  @override
  String get pfBlockCloser => '结束语';

  @override
  String get pfBlockFinish => '完成';

  @override
  String get pfBlockPremixedPreparation => '预混合准备阶段';

  @override
  String get labsOpenEyesOpen => '可视化器';

  @override
  String get labsExitFullScreen => '退出全屏';

  @override
  String get labsPauseVisuals => '暂停视觉效果';

  @override
  String get labsResumeVisuals => '继续视觉效果';

  @override
  String get labsReduceMotion => '减少动态效果已开启';

  @override
  String get labsVisualFailed => '可视化器无法启动。音频未更改。';

  @override
  String get labsShowVisualControls => '显示视觉控件';

  @override
  String get labsEnterFullScreen => '打开全屏';

  @override
  String get labsCloseVisual => '关闭可视化器';

  @override
  String get labsSelectPreset => '选择视觉预设';

  @override
  String get labsPresetSquares => '漂浮方块';

  @override
  String get labsPresetOrbit => '轨道辉光';

  @override
  String get labsPresetRibbons => '流动丝带';

  @override
  String get labsPresetRotation => '自动轮换预设';

  @override
  String get labsRotationOff => '关闭';

  @override
  String labsRotationSeconds(int seconds) {
    return '每 $seconds 秒';
  }

  @override
  String get offlineEditionRestoreParkedOptions => '恢复暂停的下载选项';

  @override
  String get offlineEditionResumeTranscripts => '继续下载文字稿';

  @override
  String get offlineEditionFileActionsQueued => '下载在队列中时，不可复制和移除。';

  @override
  String get offlineEditionQueueSession => '应用打开时，等待的下载保持在队列中。重启后只有活动版本可继续下载。';

  @override
  String get offlineEditionQueueAdd => '加入下载队列';

  @override
  String get backupChooseDestination => '选择保存位置';

  @override
  String get backupChoosingDestination => '正在打开保存位置选择器…';

  @override
  String backupSavedSummary(int sessions, int takes) {
    return '备份包含 $sessions 个会话和 $takes 段可重复使用的语音录音。';
  }

  @override
  String backupSavedAt(String name, String location) {
    return '已保存并验证 $name。位置：$location。';
  }

  @override
  String get timelineBedTransitionLabel => '声底过渡淡化';

  @override
  String get timelineBedTransitionAuto => '自动';

  @override
  String timelineBedTransitionDuration(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString 秒';
  }

  @override
  String get timelineBedTransitionHelp =>
      '混合相邻的背景声底。较短区块或有限的音频可能会缩短淡化时长。语音、Focus 扫频和结束方式保持不变。';

  @override
  String get helpPreviewUpdatesScreenshot =>
      'Android 预览版更新对话框，显示确切版本的说明和下载经验证更新的选项。';

  @override
  String get helpPreviewUpdatesCheck =>
      '在 GitHub Android 预览版中，打开设置 → 关于 OCF → 应用更新，然后点击立即检查。如果通过 Google Play 安装 OCF，请在 Google Play 中检查更新。';

  @override
  String get helpPreviewUpdatesPreferences =>
      '自动检查和更新通知是独立选项，均默认关闭。启用后，在打开或回到 OCF 时约每天检查一次。通知仅显示在 OCF 内。即使两个开关均关闭，立即检查仍可使用。';

  @override
  String get helpPreviewUpdatesRelease =>
      '更新对话框会在可用时显示确切版本的说明。如果 Android 尚未允许 OCF 预览版作为应用安装来源，更新提示会在下载之前显示打开 Android 安装设置的选项。您可以在设置中授予或拒绝权限。返回 OCF 时应用会重新检查权限，如有需要也可手动检查。不会自动开始下载或安装。获准后，选择下载经验证的更新，以验证兼容 APK 并请求安装。在 Android 10 或更高版本中，保存经验证的 APK 到下载目录可替代安装请求；打开下载目录会打开文件应用，您可以自行点击 APK。Android 仍要求您授予权限并确认。发布历史和打开 GitHub 版本仍可使用。';

  @override
  String get helpPreviewUpdatesKeepData =>
      '请先备份并验证本地数据。使用经验证、已签名的预览版 APK 就地更新。如果 Android 无法更新现有应用，请停止操作。不要卸载应用或清除其数据。Google Play 安装的应用通过 Google Play 更新。';

  @override
  String get directUpdateTitle => '应用更新';

  @override
  String get directUpdateAutomatic => '自动检查更新';

  @override
  String get directUpdateNotifications => '显示更新通知';

  @override
  String get directUpdateCheck => '立即检查';

  @override
  String get directUpdateChecking => '正在检查更新…';

  @override
  String get directUpdateCurrent => '未找到兼容的更新。';

  @override
  String get directUpdateCheckFailed => '无法检查更新。请重试。';

  @override
  String get directUpdateLinkFailed => '无法打开链接。';

  @override
  String get directUpdatePreferencesFailed => '无法加载或保存更新设置。';

  @override
  String get directUpdateRetry => '重试';

  @override
  String directUpdateAvailable(String version) {
    return '更新 $version 可用';
  }

  @override
  String directUpdateSize(String size) {
    return '下载大小：$size';
  }

  @override
  String directUpdateMiB(String amount) {
    return '$amount MiB';
  }

  @override
  String directUpdateKiB(String amount) {
    return '$amount KiB';
  }

  @override
  String get directUpdateNotesMissing => '此版本的发布说明不可用。';

  @override
  String directUpdateWhatsNew(String version) {
    return '$version 中的新增内容';
  }

  @override
  String get directUpdateReleaseHistory => 'GitHub 上的发布历史';

  @override
  String get directUpdateRelease => '打开 GitHub 版本';

  @override
  String get directUpdateClose => '关闭';

  @override
  String get directUpdateOffline => '无法访问 GitHub。请检查连接后重试。';

  @override
  String get directUpdateRateLimited => 'GitHub 目前限制更新检查次数。请稍后重试。';

  @override
  String get directInstallStart => '下载经验证的更新';

  @override
  String get directInstallCancel => '取消下载';

  @override
  String get directInstallCancelling => '正在取消…';

  @override
  String get directInstallVerifying => '正在验证已下载的 APK…';

  @override
  String directInstallDownloading(String percent) {
    return '正在下载更新…$percent';
  }

  @override
  String get directInstallConfirmAndroid => 'Android 将要求您确认更新。可在那里取消。';

  @override
  String get directInstallFailed => '无法准备此更新。请重试或打开对应的 GitHub 版本。';

  @override
  String get directInstallNotAllowed =>
      'Android 尚未允许 OCF 预览版作为应用安装来源。未安装任何内容。您也可以打开 GitHub 版本。';

  @override
  String get directInstallSaveDownloads => '保存经验证的 APK 到下载目录';

  @override
  String get directInstallSavedDownloads =>
      '经验证的 APK 已保存到下载目录。在文件应用中打开下载目录，点击 APK 以请求更新。Android 仍要求您确认。';

  @override
  String get directInstallOpenDownloads => '打开下载目录';

  @override
  String get directInstallDownloadsFailed => '无法打开下载目录。请打开文件应用并选择下载目录。';

  @override
  String get directInstallCheckingPermission => '正在检查 Android 安装权限…';

  @override
  String get directInstallCheckPermission => '重新检查安装权限';

  @override
  String get directInstallPermissionHint =>
      '请在 Android 设置中允许来自此来源的安装，然后返回此处。Android 仍会要求您确认更新。';

  @override
  String get directInstallOpenSettings => '打开 Android 安装设置';

  @override
  String get directInstallSourceReady =>
      'Android 现已允许 OCF 预览版请求安装。点击下载经验证的更新以继续。';

  @override
  String get directInstallSettingsFailed =>
      '无法打开 Android 安装设置。也可以打开 GitHub 版本。';

  @override
  String get directInstallInvalid => '安装包未通过验证。未安装任何内容。';

  @override
  String get directInstallCancelled => '更新下载已取消。';

  @override
  String get linuxUpdateCheck => '检查 GitHub 预览版更新';

  @override
  String get linuxUpdateNone => '未找到更新的兼容 GitHub Debian 预览版。';

  @override
  String get linuxUpdateUnavailable => '无法检查 GitHub 上的更新。请稍后重试。';

  @override
  String linuxUpdatePrompt(String tag) {
    return '下载 $tag？';
  }

  @override
  String linuxUpdateExplain(String bytes) {
    return 'OCF 将从 GitHub 下载 $bytes 字节，验证 Debian 安装包，并请求系统安装器打开它。GitHub 校验和并非独立签名。授权由操作系统控制。OCF 不会授权或安装此次更新。';
  }

  @override
  String get linuxUpdateCancel => '取消';

  @override
  String get linuxUpdateDownload => '下载并打开安装器';

  @override
  String get linuxUpdateSent => '已发送到系统处理程序。请在软件包安装器中完成操作；OCF 尚未验证安装结果。';

  @override
  String get linuxUpdateFallback => '系统安装器未打开。您可以手动打开已验证的文件。';

  @override
  String get linuxUpdateFailed =>
      '无法准备并验证下载内容。未向安装器发送任何内容。请打开确切的 GitHub 版本进行手动下载。';

  @override
  String linuxUpdateNotesTitle(String tag) {
    return '$tag 发布说明（GitHub 原文）';
  }

  @override
  String get linuxUpdateClose => '关闭';

  @override
  String linuxUpdateVersion(String tag, String bytes) {
    return '$tag · $bytes 字节';
  }

  @override
  String get linuxUpdateNotes => '阅读确切的发布说明';

  @override
  String get linuxUpdateInstall => '安装此 GitHub 预览版';

  @override
  String get linuxUpdateGitHub => '在 GitHub 上打开确切版本';

  @override
  String get linuxUpdateCopy => '复制经验证的安装包路径';

  @override
  String get linuxUpdateUseFile => '如果安装器未打开，请使用软件包管理器打开此文件，或从 GitHub 手动下载版本。';

  @override
  String get linuxUpdateHeld =>
      '本次登录已预留一份经验证的下载文件。如果仍持有路径，可使用现有文件，也可从 GitHub 手动下载。退出登录会清除临时下载文件。';

  @override
  String get linuxUpdateCleanup => '请仅在系统安装器关闭后移除临时安装包。否则副本将保留在用户会话存储中，直到退出登录。';

  @override
  String get linuxUpdateRemove => '移除临时安装包';

  @override
  String get linuxUpdateReopen => '再次打开经验证的安装包';

  @override
  String get linuxUpdateReopenFailed => '无法针对当前已安装预览版重新验证此安装包。未向安装器发送任何内容。';

  @override
  String get linuxUpdateRemoveFailure => '无法移除临时安装包。本次登录期间仍可使用。';

  @override
  String timelineBlockClock(String start, String end, String duration) {
    return '进入 $start · 退出 $end · 时长 $duration';
  }

  @override
  String timelineBlockDuration(String duration) {
    return '时长 $duration';
  }

  @override
  String get timelineSilentBlockHint => '未选择任何音频，此区块为定时静默区块。';

  @override
  String get timelineBackgroundLabel => '持续背景声音';

  @override
  String get timelineBackgroundOff => '无';

  @override
  String get timelineBackgroundWhite => '白噪声';

  @override
  String get timelineBackgroundPink => '粉红噪声';

  @override
  String get timelineBackgroundBrown => '棕色噪声';

  @override
  String get timelineBackgroundHelp => '在整个时间线下方播放，包括没有音频的定时区块。';

  @override
  String get timelineCueLabel => '区块过渡音';

  @override
  String get timelineCueOff => '无';

  @override
  String get timelineCueChime => '柔和风铃音';

  @override
  String get timelineCueGong => '柔和锣声';

  @override
  String get timelineCueHelp =>
      '当下一区块开始淡入时发声；如果未提前淡入，则在其进入时间发声。初次播放时不发声。跳转至声音中途时会跳过剩余部分。';

  @override
  String get timelineCueTimingHint => '过渡音跟随声底实际的衔接时间，可能早于进入时间。';

  @override
  String get timelineMixEngineUnsupported => '此音频引擎不支持静默区块、背景声音或过渡音。';

  @override
  String get timelineOptionalSounds => '可选时间线声音';

  @override
  String get helpTimelineSounds =>
      '在创建 → 时间线 → 可选时间线声音中，添加持续白噪声、粉红噪声或棕色噪声、缓慢立体声扫动粉红噪声、雨声或海浪声，并为过渡选择风铃音或锣声。两种功能均为可选且默认关闭。要创建定时静默区块，请设置固定时长，并将声底与语音留空。如果开启了持续背景声音，它会在该区块中继续播放。雨声和海浪声采用与快速播放相同的内置声音，可离线使用。声底过渡淡化会混合相邻背景声底；自动保留此前的淡化方式，较短区块或有限音频可能缩短较长的淡化。语音、Focus 扫频和结束方式保持不变。现场录音（立体声雨声和海洋声；单声道海声）与合成雨声和海浪声不同。可在设置 → 开源许可证中查阅创作者及 CC0 署名信息。使用媒体库、预设或选择文件来选择持续背景声音；自定义文件会复制到媒体库，供已保存的时间线使用。语音片段可使用旁白或肯定语，构建区块的声底提供官方 Focus 预设。';

  @override
  String get helpTimelineClock =>
      '进入和退出表示区块的逻辑时间。如果下一个声底提前淡入，过渡音可能在进入时间之前开始。时间线首次开始时不播放过渡音，跳转至提示音中途时会跳过该提示音的剩余部分。播放和 FLAC 使用相同的混音。';

  @override
  String get winUpdateCheck => '检查 Windows 更新';

  @override
  String get winUpdateNone => '没有更新的 Windows 安装程序。';

  @override
  String get winUpdateError => '无法验证 Windows 更新。请重试或访问官方版本发布页面。';

  @override
  String get winUpdateDownload => '下载安装程序';

  @override
  String get winUpdateCopyInstaller => '复制安装程序路径';

  @override
  String get winUpdatePathCopied => '已复制安装程序路径。请在文件资源管理器中打开，并按照 Windows 提示操作。';

  @override
  String get winUpdateWaiting =>
      '正在等待 Windows。请在任务栏查看安全提示或安装程序提示，并在那里审核。可以关闭此对话框，在 Windows 响应期间继续使用 OCF。请勿打开第二份安装程序。';

  @override
  String get winUpdateOpen => '打开 Windows 安装程序';

  @override
  String get winUpdateUnsigned =>
      '此安装程序未签名。已根据 GitHub 发布的 SHA-256 检查下载内容；这不是发布者签名。Windows 可能显示安全警告。请保存工作，在安装程序提示时正常关闭 OCF。不会自动关闭任何应用。';

  @override
  String winUpdateNotes(String version) {
    return '$version 中的新增内容';
  }

  @override
  String winUpdateVersion(String version) {
    return 'Windows 更新 $version';
  }

  @override
  String get winUpdateHelpTitle => 'Windows 安装程序更新';

  @override
  String get winUpdateHelpCheck =>
      '在按用户安装的 Windows 安装程序版本中，打开设置 → 关于 OCF → 检查 Windows 更新。选择是否下载更新的安装程序。不会自动检查或下载。便携 ZIP 和商店版通过各自的渠道更新。';

  @override
  String get winUpdateHelpConsent =>
      '下载检查完成后，选择是否打开安装程序。安装程序未签名，Windows 可能发出警告。请保存工作，并在安装程序要求时正常关闭 OCF。如要继续使用当前版本，请取消。';

  @override
  String get winUpdateOpenNotes => '打开发布说明';

  @override
  String get translationReportReport => '报告翻译问题';

  @override
  String get translationReportLabel => '社区暂定翻译';

  @override
  String get translationReportDraftButton => '打开电子邮件草稿';

  @override
  String get translationReportDiscordButton => '打开官方 OCF Discord';

  @override
  String get translationReportCopyButton => '复制模板';

  @override
  String get translationReportPrivacy =>
      '请审核模板，并在电子邮件或 Discord 中添加修正建议。应用不会发送任何内容。';

  @override
  String get translationReportEmailFailure => '无法打开电子邮件。可以复制模板。';

  @override
  String get translationReportDiscordFailure => '无法打开 Discord。可以复制此处显示的链接。';

  @override
  String get translationReportCopied => '模板已复制。';

  @override
  String get translationReportCopyFailure => '无法复制模板。可以选择其中的文字。';

  @override
  String get translationReportLanguage => '语言';

  @override
  String get translationReportReference => '参考资料';

  @override
  String get translationReportSurface => '界面位置';

  @override
  String get translationReportVersion => '应用版本';

  @override
  String get translationReportUnknown => '不可用';

  @override
  String get translationReportCorrection => '建议修正';

  @override
  String get labsVisualSource => '视觉源';

  @override
  String get labsVisualSourceAudio => '音频（默认）';

  @override
  String get labsVisualSourceIndependent => '独立信号（静音，不与 Focus 关联）';

  @override
  String get labsVisualSourceFlow => '平滑流动（静音）';

  @override
  String get labsVisualSourceReference => 'Focus 配置参考（缓慢，不同步相位）';

  @override
  String get labsVisualSourceMeasured => '实测立体声（实验性）';

  @override
  String get labsMeasuredUnavailable => '此构建不提供实测分析。';

  @override
  String get labsMeasuredWaiting => '正在等待四秒连续立体声音频…';

  @override
  String get labsMeasuredAmbiguous => '立体声测量不确定。不使用实测层。';

  @override
  String get labsMeasuredMultiple => '测得多个不同的立体声频率对。请选择要跟随的层。';

  @override
  String get labsMeasuredLayerLost => '选定的层不再可靠。可用时请重新选择。';

  @override
  String get labsMeasuredChooseLayer => '选择实测层';

  @override
  String get labsMeasuredFallback => '独立视觉运动（非实测，不与 Focus 关联）。';

  @override
  String get labsMeasuredNoSignal => '未测得可靠的立体声频率对。';

  @override
  String labsMeasuredCandidate(String left, String right, String difference) {
    return '候选：左 $left Hz、右 $right Hz、频差 $difference Hz。';
  }

  @override
  String labsMeasuredModulation(String rate) {
    return '可能存在振幅调制：$rate Hz。';
  }

  @override
  String get playbackEffectsTitle => '检测到音频效果';

  @override
  String get playbackEffectsSpatial => '此输出启用了空间音频。';

  @override
  String get playbackEffectsMono => '已开启单声道音频。';

  @override
  String get playbackEffectsRecommendation => '对于 OCF，请关闭这些效果以保留原始左右声道。';

  @override
  String get playbackEffectsContinue => '仍然播放';

  @override
  String get shellNativeAudioUnavailable => '此构建不提供原生音频。';

  @override
  String get shellWelcomeChoiceNotSaved => '无法保存选项。请重试。';

  @override
  String get shellPersonalLearnedWriteFailed => '无法保存此功能的掌握进度。';

  @override
  String get shellOfficialLearnedWriteFailed => '无法在本地将完整收听的录音标记为掌握。';

  @override
  String get shellStorageInUse => 'OCF 存储已在另一个窗口中打开。请使用该窗口，或先关闭它。';

  @override
  String get shellStorageOpenFailed => '无法打开本地音频存储。';

  @override
  String get shellDataLocationUnreadable => '无法读取应用数据位置记录。';

  @override
  String shellDataFolderUnavailable(String path) {
    return '应用数据文件夹不可用：$path。请重新连接对应驱动器并重启 OCF。';
  }

  @override
  String shellDataFolderCopied(String path) {
    return '应用数据已复制。此前的文件夹保留在 $path。';
  }

  @override
  String shellDataFolderSwitchFailed(String path) {
    return '无法切换应用数据文件夹。OCF 仍在使用 $path。请检查目标位置后重启，或取消此更改。';
  }

  @override
  String get practiceCategoryLettingGo => '放下与信念';

  @override
  String get practiceCategorySelfKindness => '善待自己与尊重身体';

  @override
  String get practiceCategoryConfidence => '自信与界限';

  @override
  String get practiceCategoryCalm => '平静与稳定';

  @override
  String get practiceCategoryPurpose => '目标与价值观';

  @override
  String get practiceCategoryGratitude => '感恩与机遇';

  @override
  String get practiceCategoryConnection => '爱与友谊';

  @override
  String get practiceCategoryCreativity => '创造力';

  @override
  String get practiceCategoryFollowThrough => '动力与坚持行动';

  @override
  String get practiceCategoryLearning => '学习与专注';

  @override
  String get practiceCategoryWork => '工作与团队协作';

  @override
  String get practiceCategoryPerspective => '视角与日常选择';

  @override
  String get prInvalidDraft => '请输入 1 至 500 个字符的肯定语并选择有效类别。';

  @override
  String get prLibraryFull => '个人肯定语库已满。';

  @override
  String get prNoLongerExists => '此肯定语已不存在。';

  @override
  String get prSavedDataUnreadable => '已保存的网站数据无法读取；未更改任何内容。';

  @override
  String get prSavedLibraryLimit => '已保存的网站媒体库已达到大小上限。';

  @override
  String get mrRoutineChanged => '流程已在其他位置更改。请重新打开编辑器后保存。';

  @override
  String get mrAffirmationsChanged => '早晨肯定语已在其他位置更改。请重新打开编辑器后保存。';

  @override
  String get atSavedNotPinned => '音轨已保存，但无法固定。可以从“我的早晨”添加。';

  @override
  String get atChooseAffirmationRecording => '请选择肯定语录音。';

  @override
  String get atChooseSoundBed => '请选择声底或环境声录音。';

  @override
  String get atRestoreMissingAudio => '请先恢复缺失的音频，再保存此会话。';

  @override
  String get atIdenticalSession => '已存在完全相同的已保存会话。未更改任何会话或快捷方式。';

  @override
  String get atRecipeTooLarge => '此会话配方过大。';

  @override
  String get atSessionStorageUnavailable => '已保存会话的存储不可用。';

  @override
  String get atAddBlockBeforeSave => '请先添加区块，再保存此会话。';

  @override
  String get timelineTitle => '会话时间线';

  @override
  String get timelineDefaultName => '我的时间线';

  @override
  String get timelineChangedBlock => '此区块已更改。请返回媒体库并重新检查录音。';

  @override
  String get timelineOpenFailed => '无法打开已保存的时间线。现有文件未被更改。';

  @override
  String get timelineNeedBlockNamed => '请先添加区块，再保存会话。';

  @override
  String get timelineUpdated => '已保存的会话已更新。';

  @override
  String get timelineNamedSaved => '命名会话已保存。需要时可添加到“我的早晨”。';

  @override
  String get timelineSaveNamedFailed => '无法保存命名会话。草稿已保留。';

  @override
  String get timelineNeedBlockPlay => '请先添加构建区块，再播放。';

  @override
  String get timelineBlocksSaved => '构建区块已保存。将其添加到播放顺序后可收听。';

  @override
  String get timelineDraftSaved => '时间线和可重复使用的区块已保存在此设备上。';

  @override
  String get timelineSaveFailed => '无法保存时间线。';

  @override
  String get timelineNeedBlockExport => '请先添加构建区块，再导出。';

  @override
  String get timelineCoverNamed => '封面和名称已更新。使用保存更改来保留它们。';

  @override
  String get timelineCoverWorking => '封面和名称已更新。保存时间线以将其保留在此设备上。';

  @override
  String get timelineBlockKept => '区块已保留在媒体库中。将其添加到播放顺序后可收听。';

  @override
  String get timelineBrowseSaved => '浏览已保存的区块';

  @override
  String timelineVoiceCount(int count) {
    return '$count 个语音片段';
  }

  @override
  String timelineBlockAdded(String title) {
    return '已将 $title 添加到播放顺序。';
  }

  @override
  String get timelineSetLevels => '设置时间线音量';

  @override
  String get timelineSetLevelsHelp =>
      '在播放顺序中每次使用该音频时采用相同音量，替代各个音量设置。预混合录音和已保存的构建区块不会更改。';

  @override
  String get timelineSetBedLevel => '设置背景声底音量';

  @override
  String timelineBedLevel(int number) {
    return '背景声底：$number%';
  }

  @override
  String get timelineSetVoiceLevel => '设置语音片段音量';

  @override
  String timelineVoiceLevel(int number) {
    return '语音片段：$number%';
  }

  @override
  String get timelineApplyLevels => '应用音量设置';

  @override
  String get timelineLevelsNamed => '播放顺序音量已更新。使用保存更改来保留它们。';

  @override
  String get timelineLevelsWorking => '播放顺序音量已更新。保存时间线以保留它们。';

  @override
  String get timelineAddSavedHint => '将已保存的区块添加到播放顺序即可播放。';

  @override
  String get timelineKeepCurrent => '保留为当前时间线';

  @override
  String get timelineSave => '保存时间线';

  @override
  String get timelineSaveNamed => '另存为命名会话';

  @override
  String get timelinePlay => '播放时间线';

  @override
  String timelineTemplate(String title) {
    return '基于 $title 自定义';
  }

  @override
  String get timelineIntro => '制作可重复使用的区块，然后按所需顺序添加。同一区块添加两次，就会播放两次。';

  @override
  String get timelineImported => '已导入的时间线。播放时不会替换当前草稿。';

  @override
  String get timelineCustomCopy => '自定义副本。开始时仅包含此模板的区块。播放时不会替换当前草稿。';

  @override
  String get timelineName => '时间线名称';

  @override
  String get timelineLimit => '总时长限制（可选）';

  @override
  String get timelineLimitExample => '例如 15:00';

  @override
  String get timelineLimitHelp => '留空以完整播放所有区块。';

  @override
  String get timelineEnding => '结束方式';

  @override
  String get timelineNoSignal => '无附加信号';

  @override
  String get timelineLeaveAsleep => '保持睡眠';

  @override
  String get timelineWakingSignal => '唤醒 C1 信号';

  @override
  String get timelineWakingTail => '在最后这段时间播放唤醒信号';

  @override
  String get timelineTimeFormat => '秒数或分钟:秒';

  @override
  String get timelineWakingHelp =>
      '例如 30 或 1:00。信号会在最后一个可播放区块内淡入淡出，不增加时长，也不添加语音指令。';

  @override
  String get timelineLegacyHelp => '此时间线已有精确时序标记。可以保留标记，或改用距结束的时长。';

  @override
  String get timelineUseLastDuration => '改用最后区块的时长';

  @override
  String get timelineWakingReturnComplete => '唤醒返回完成';

  @override
  String get timelineCloserStarts => '结束语开头的第一个词开始';

  @override
  String get timelineCloserEnds => '结束语最后一个词结束';

  @override
  String get timelineMarkerExample => '例如 1:35';

  @override
  String get timelinePortability => '导出时间线或选择封面';

  @override
  String get timelineOrder => '播放顺序';

  @override
  String get timelineNoBlocks => '尚未添加播放项目。请制作区块或从媒体库选择区块。';

  @override
  String timelineTotal(String duration) {
    return '时长限制前的总时长：$duration';
  }

  @override
  String timelineNumberedBlock(int number, String title) {
    return '$number. $title';
  }

  @override
  String timelineMoveUp(int number) {
    return '上移区块 $number';
  }

  @override
  String timelineMoveDown(int number) {
    return '下移区块 $number';
  }

  @override
  String timelineEditBlock(int number) {
    return '编辑区块 $number';
  }

  @override
  String timelineRemoveBlock(int number) {
    return '移除区块 $number';
  }

  @override
  String get timelineReusable => '可重复使用的构建区块';

  @override
  String get timelineSavedStay => '已保存的区块保留在媒体库中，直至您选择使用。';

  @override
  String get timelineEditsLocal => '此处的编辑不会更改已添加到时间线中的区块。';

  @override
  String get timelineNewBlock => '新建构建区块';

  @override
  String get timelineNoMedia => '在新区块中选择官方 Focus 声底，或将本地音频添加到媒体库。';

  @override
  String timelineEditSaved(String title) {
    return '编辑已保存的区块 $title';
  }

  @override
  String timelineAddedNumber(String title, int number) {
    return '已将 $title 添加为区块 $number。';
  }

  @override
  String timelineAddSaved(String title) {
    return '将 $title 添加到播放顺序';
  }

  @override
  String timelineRemoveSaved(String title) {
    return '移除已保存的 $title';
  }

  @override
  String get timelineErrorTimingMethod => '请选择一种唤醒 C1 时序方式。';

  @override
  String get timelineErrorMarkerOrder => '将结束语置于唤醒返回之后，并将结束语的最后一个词置于结束语开始之后。';

  @override
  String get timelineErrorIncomplete => '时间线时序不完整。';

  @override
  String timelineErrorSweepLength(String title) {
    return '“$title”的扫频需要衔接前有 30 秒，并在下一区块中保留 4 秒。';
  }

  @override
  String timelineErrorSweepOverlap(String title) {
    return '“$title”之后的扫频与另一扫频或时长限制重叠。请调整时间线或关闭扫频。';
  }

  @override
  String get timelineErrorFinalExit => '若要让会话保持睡眠，请关闭最后一个区块的退出信号。';

  @override
  String timelineErrorExitSweep(String title) {
    return '“$title”中的退出信号与立体声扫频重叠。';
  }

  @override
  String timelineErrorExitWaking(String title) {
    return '“$title”中的退出信号与会话的唤醒返回重叠。';
  }

  @override
  String get timelineErrorSleepBlock =>
      '最后一个可播放区块为 Focus 20 睡眠阶段。请选择保持睡眠，或添加清醒结束阶段。';

  @override
  String get timelineErrorWakingSweep => '唤醒信号会与立体声扫频重叠。请缩短其时长或关闭扫频。';

  @override
  String get timelineErrorFinalBlock => '请为唤醒 C1 信号添加最后一个区块。';

  @override
  String timelineErrorNeedTail(String duration) {
    return '唤醒 C1 需要在最后一个语音词之后有 30 秒。请增加或允许至少 $duration 秒，或关闭此信号。';
  }

  @override
  String get timelineErrorC1Sleep =>
      '唤醒 C1 不能在 Focus 20 睡眠区块期间或之前运行。请将唤醒返回放在该区块之后，或选择保持睡眠。';

  @override
  String get timelineErrorC1Sweep => '唤醒 C1 与立体声扫频重叠。请调整结束时序或关闭该扫频。';

  @override
  String get timelineErrorTooLarge => '时间线媒体库过大。';

  @override
  String get timelineErrorInvalid => '此时间线项目的格式无效。';

  @override
  String get timelineErrorIdentity => '个人功能标识无效。';

  @override
  String timelinePercent(int number) {
    return '$number%';
  }

  @override
  String get timelineErrorNamedAudio => '请先恢复缺失的音频，再保存此会话。';

  @override
  String get timelineErrorNamedCover => '请先恢复已保存的封面图片，再编辑此会话。';

  @override
  String get timelineErrorNamedSize => '此会话配方过大。';

  @override
  String get timelineErrorNamedIdentity => '已保存的会话与其 ID 不匹配。';

  @override
  String settingsLocationSemantics(String path) {
    return '位置：$path';
  }

  @override
  String get reminderCustomEditTitle => '编辑自定义检验';

  @override
  String get reminderCustomEditorHelp =>
      '使用可以安全完成、无需用力或冒险的检验。自定义文字保留在此设备上。Android 控制锁屏上是否显示通知详情。';

  @override
  String get reminderCustomNameLabel => '检验名称';

  @override
  String get reminderCustomPromptLabel => '检验内容';

  @override
  String get reminderCustomUse => '使用此检验';

  @override
  String get reminderCustomInvalid => '请为检验输入简短名称及一行操作说明。';

  @override
  String get backupPrepareSpaceLow => '可用空间不足，无法准备此备份。请释放空间后重试。';

  @override
  String get backupSelectedSpaceLimit => '选定的备份文件超出了临时准备空间限制。';

  @override
  String get backupPrepareSpaceUnavailable => '无法检查准备此备份所需的空间。';

  @override
  String get backupPrepareSelectedSpaceUnavailable => '无法检查准备选定备份项目所需的空间。';

  @override
  String get backupRestoreSpaceUnavailable => '无法检查恢复此备份所需的空间。请重新审核。';

  @override
  String backupRestoreSpaceRetry(int extraMiB) {
    return '可用空间不足，无法恢复。请至少释放 $extraMiB MiB，再重试此次审核。无需重新打开备份。';
  }

  @override
  String get workingMixSaved => '混音已保存在此设备上。';

  @override
  String get workingMixTimingInvalid => '保存前请检查语音片段时序。';

  @override
  String get workingMixSaveFailed => '无法保存混音。';

  @override
  String get sessionUiNeedName => '请输入会话名称。';

  @override
  String get sessionUiPickerFile => '系统选择器返回了意外的文件。';

  @override
  String get sessionUiCoverImage => '封面图片';

  @override
  String get sessionUiCoverReady => '封面已就绪。可应用封面或将其包含在会话 ZIP 中。';

  @override
  String get sessionUiCoverOpenFailed => '无法打开该封面图片。';

  @override
  String sessionUiCompactExported(String size, String fullSize) {
    return '已导出精简会话：$size，而非 $fullSize。';
  }

  @override
  String sessionUiFullExported(String size) {
    return '已导出包含完整音频源的会话（$size）。无可用的经验证更小副本。';
  }

  @override
  String get sessionUiExported => '会话已导出。';

  @override
  String get sessionUiRestoreSources => '导出当前会话前请恢复所有音频源。';

  @override
  String get sessionUiZipCoverFailed => '无法为此 ZIP 创建封面。';

  @override
  String get sessionUiFileType => 'OCF 会话';

  @override
  String get sessionUiExportCancelled => '导出已取消。';

  @override
  String get sessionUiExportFailed => '无法完成会话导出。请检查目标位置和可用空间。';

  @override
  String get sessionUiAudioNeedBlock => '导出音频前，请将区块添加到播放顺序。';

  @override
  String get sessionUiCoverPrepareFailed => '无法准备会话封面。';

  @override
  String get sessionUiFlacType => 'FLAC 音频';

  @override
  String get sessionUiAudioCancelled => '音频导出已取消。';

  @override
  String get sessionUiNameExists => '已存在同名文件。请选择新名称。';

  @override
  String get sessionUiFlacSaved => 'FLAC 音频已保存。';

  @override
  String get sessionUiAudioSaveFailed => '无法保存音频。';

  @override
  String get sessionUiAudioExportFailed => '无法导出音频。请检查音频源和可用空间。';

  @override
  String get sessionUiImportCancelled => '导入已取消。';

  @override
  String get sessionUiChoosePack => '请选择会话 JSON 或 ZIP。';

  @override
  String sessionUiVerifiedFiles(int count) {
    return '此会话中有 $count 个经验证的音频文件。';
  }

  @override
  String sessionUiOrderedBlocks(int count) {
    return '$count 个有序时间线区块';
  }

  @override
  String get sessionUiImportedCover => '已导入会话的封面';

  @override
  String get sessionUiRelinkSources => '缺少音频源。请在媒体库中添加匹配的文件以重新关联：';

  @override
  String get sessionUiNoAutoPlay => '这会打开会话，但不会开始播放。';

  @override
  String get sessionUiImport => '导入会话';

  @override
  String get sessionUiImportFailed => '无法导入此会话。媒体库中的任何内容都未被替换。';

  @override
  String get sessionUiMixRecipe => '配方保存混音设置。会话 ZIP 包含封面及仅在下方选择的音频。';

  @override
  String get sessionUiTimelineRecipe =>
      '配方保存播放顺序。请包含下方的全部音频，以便无需原文件即可离线播放 ZIP。';

  @override
  String get sessionUiSelectedCover => '已选择的会话封面';

  @override
  String get sessionUiGeneratedCover => '封面：根据此会话生成';

  @override
  String get sessionUiChooseCover => '选择封面图片';

  @override
  String get sessionUiWillGenerateCover => '此会话将使用自动生成的封面。';

  @override
  String get sessionUiUseGeneratedCover => '使用生成的封面';

  @override
  String get sessionUiApply => '应用于当前会话';

  @override
  String get sessionUiInclude => '将此音频包含在 ZIP 中';

  @override
  String get sessionUiPreferCompact => '优先使用更小的会话 ZIP';

  @override
  String get sessionUiCompactHelp =>
      '在保持播放效果且节省空间时，仅复制使用的声底范围。语音片段和需要完整循环的声底仍保留完整。关闭该选项可包含完整的文件。';

  @override
  String get sessionUiNeedFullAudio => '包含全部会话音频后才能使用此选项。';

  @override
  String get sessionUiExportJson => '导出配方 JSON';

  @override
  String get sessionUiExportZip => '导出会话 ZIP';

  @override
  String get sessionUiExportFlac => '导出合并音频（FLAC）';

  @override
  String get sessionUiFlacHelp => '含会话封面的单个音频文件。使用 ZIP 可保持会话可编辑。';

  @override
  String get sessionUiAudioCancelling => '正在取消音频导出…';

  @override
  String get sessionUiCancelAudio => '取消音频导出';

  @override
  String get sessionUiOpenPack => '打开配方 JSON 或会话 ZIP';

  @override
  String get sessionUiWorking => '正在处理会话文件';

  @override
  String get sessionUiRendering => '正在渲染合并音频';

  @override
  String get sessionUiSaveSession => '保存会话';

  @override
  String get sessionUiNamedMixFailed => '无法保存命名混音。草稿已保留。';

  @override
  String get sessionUiMissingToPlay => '请恢复缺失的音频后播放此会话。';

  @override
  String get sessionUiSavedMissing => '此已保存的会话缺失。';

  @override
  String get sessionUiPlayerNotReady => '播放器尚未就绪。请稍后重试。';

  @override
  String get sessionUiNeedMixSource => '请先添加音频源，再保存此混音。';

  @override
  String get sessionUiProtectedImport => '此会话包含受保护的导入文件。';

  @override
  String get sessionUiUnsafeRemoval => '此会话包含无法安全移除的文件。';

  @override
  String get sessionUiStorageUnavailable => '已保存会话的存储不可用。';

  @override
  String get sessionUiRecipeUnavailable => '已保存的会话配方不可用。';

  @override
  String get sessionUiUnsupportedRecipe => '不受支持的 OCF 会话配方。';

  @override
  String get sessionUiInvalidRecipe => '无效的 OCF 会话配方。';

  @override
  String get sessionUiInvalidZip => '无效或不受支持的 OCF 会话 ZIP。';

  @override
  String get sessionUiArtworkSize => '请选择小于 8 MB 的图片。';

  @override
  String get sessionUiArtworkType => '请选择小于 8 MB 的 PNG 或 JPEG 图片。';

  @override
  String get sessionUiSavedMixDuplicate => '已存在完全相同的已保存混音。请修改名称或混音设置。';

  @override
  String get mixUiRecorded => '已录制声底或完整录音';

  @override
  String get mixUiSpoken => '语音片段';

  @override
  String get mixUiGenerated => '背景声音';

  @override
  String get mixUiSource => '音频源';

  @override
  String mixUiLevel(String amount) {
    return '音轨层音量：$amount';
  }

  @override
  String mixUiLevelMuted(String amount) {
    return '音轨层音量：$amount（静音）';
  }

  @override
  String mixUiLayerLevel(String layer) {
    return '$layer 音量';
  }

  @override
  String mixUiMute(String layer) {
    return '将 $layer 静音';
  }

  @override
  String mixUiUnmute(String layer) {
    return '取消 $layer 静音';
  }

  @override
  String get mixUiOff => '关闭';

  @override
  String get mixUiMissing => '缺失的音频源';

  @override
  String get mixUiRepeatGap => '间隔后重复';

  @override
  String get mixUiLoopWhole => '循环整个文件';

  @override
  String get mixUiCrossfade => '环境声循环交叉淡化';

  @override
  String get mixUiCrossfadeHelp => '每次循环衔接时混合最多 0.2 秒。';

  @override
  String get mixUiFirstClip => '首段语音片段等待时间（秒）';

  @override
  String get mixUiGap => '片段结束后的间隔（秒）';

  @override
  String get mixUiSecondsRange => '0 至 86,400 秒';

  @override
  String get mixUiInvalidSeconds => '请输入有效的秒数。';

  @override
  String get mixUiInstructions =>
      '在上方添加文件，并为每个声音层选择音频源。背景声音层可播放噪声、雨声或海浪声，而不替换其他声音层。完整录音不会被分离成独立音轨。';

  @override
  String get mixUiNextMix => '各声音层音量将应用于下一次播放的自定义混音。';

  @override
  String get mixUiLiveMix => '各声音层音量会更新正在播放的混音和草稿。';

  @override
  String get mixUiSaveDevice => '将混音保存在此设备上';

  @override
  String get mixUiWhite => '白噪声';

  @override
  String get mixUiPink => '粉红噪声';

  @override
  String get mixUiBrown => '棕色噪声';

  @override
  String mixUiPercent(int number) {
    return '$number%';
  }

  @override
  String mixUiPercentSpoken(int number) {
    return '百分之 $number';
  }

  @override
  String get sessionUiTrimPreview => '裁剪预览';

  @override
  String get sessionUiBedChanged => '选定的声底或已保存的会话已更改。';

  @override
  String get officialEnglishRecording => '英语官方录音';

  @override
  String get projectLinksSourceLabel => '项目应用源代码';

  @override
  String get projectLinksSourceDetails => '在 GitHub 阅读代码或贡献更改。';

  @override
  String get projectLinksIssuesLabel => '问题和功能建议';

  @override
  String get projectLinksIssuesDetails => '报告错误或讨论应用改进。';

  @override
  String get projectLinksDiscordDetails => '认识其他收听者、提问并分享想法。';

  @override
  String get projectLinksBrowserFailed => '无法打开浏览器。请复制链接后自行打开。';

  @override
  String get projectLinksCopied => '链接已复制。';

  @override
  String get projectLinksCopyFailed => '无法复制链接。地址显示在上方。';

  @override
  String get projectLinksReport =>
      '报告错误时，请提供应用版本、预期结果和实际发生的情况。请勿包含私人录音及其他个人信息。';

  @override
  String projectLinksOpen(String label) {
    return '打开 $label';
  }

  @override
  String projectLinksCopy(String label) {
    return '复制 $label 链接';
  }

  @override
  String get tourTitle => '快速导览';

  @override
  String tourGreeting(String appName) {
    return '欢迎使用 $appName';
  }

  @override
  String get tourIntroduction => '从官方录音开始，或制作自己的会话。无需创建账户。';

  @override
  String get tourPlayBody =>
      '浏览官方录音，打开收藏以查看已保存的录音、时间线和快速播放配置快捷方式，或使用快速播放来播放 Focus 声底和自己的音频，并可选择循环和背景声音。在支持的平台上，可从正在播放打开可视化器。保存离线副本以便稍后收听。独立调整音频源和背景音量。选择自定义背景文件或内置声音。';

  @override
  String get tourLibraryBody =>
      '从设备添加 WAV、FLAC、MP3 或 M4A 文件。Android 和 Linux 也接受兼容的 OGG 文件。M4A 和 OGG 在本地解码为 WAV，可能占用更多存储空间。在自定义会话或肯定语中重复使用录音。导入的音频和录音保留在此设备上。';

  @override
  String get tourCreateBody =>
      '使用可重复使用的区块制作时间线，并可选择背景声音、过渡音、声底淡化、结束淡化和定时静默区块。新的带声底区块默认循环播放。制作带引导准备的可编辑 Focus 旅程，或创建并分享您自己的自定义 OCF 功能。使用个人功能模板可录制共享部分一次并反复使用。';

  @override
  String get tourSettingsBody =>
      '选择外观或应用语言（如可用）。管理音频下载、练习提醒、备份和会话导出。GitHub 预览版可从关于 OCF 检查更新；商店安装的版本通过对应商店更新。';

  @override
  String get diagAndroidExitInfo =>
      '在 Android 11 或更高版本上，报告审核仅可包含自最近一次主动启用诊断以来由系统报告的近期 OCF 退出事件。不包含原始追踪信息。';

  @override
  String get diagAndroidExitHeading => '自主动启用以来 Android 报告的近期应用退出：';

  @override
  String get diagAndroidExitNone => '未记录匹配的近期应用退出。';

  @override
  String get diagEnable => '启用诊断';

  @override
  String get diagConsentFailed => '无法保存诊断偏好设置。此次会话已关闭数据收集；请检查存储后重试。';

  @override
  String get diagConsentRevoked => '诊断已关闭。此报告不再可用。';

  @override
  String get timelineEndFadeLabel => '时间线结束淡化';

  @override
  String get timelineEndFadeOff => '关闭（现有结束方式）';

  @override
  String get timelineEndFadeHelp =>
      '在自然结束时淡出整个混音。提前到达时长限制时仍沿用原有淡化方式。请在唤醒信号、Focus 扫频和过渡音之后预留空间。';

  @override
  String get timelineEndFadeRange => '结束淡化必须为 1 至 300 秒。';

  @override
  String get timelineEndFadeLong => '结束淡化时长超过时间线。';

  @override
  String get timelineEndFadeSignalOverlap =>
      '结束淡化与唤醒信号或 Focus 扫频重叠。请缩短淡化或添加后续区块。';

  @override
  String get timelineEndFadeTransitionOverlap => '结束淡化与过渡音重叠。请缩短淡化或添加后续区块。';

  @override
  String segBedMeasuredLength(String duration) {
    return '已包含的声底时长：$duration';
  }

  @override
  String segBedRemainingLength(String duration) {
    return '从选定起点可用：$duration';
  }

  @override
  String get segBedHoldLoops => '保持时长超过声底。声底将循环播放。';

  @override
  String get segBedHoldEnds => '保持时长超过声底。声底将提前结束。';

  @override
  String get segBedCompactExceeds => '保持时长超出已包含的精简音频。请按需恢复完整声底或缩短保持时长。';

  @override
  String get helpPlayFavorites =>
      '在播放中打开收藏，可同时查看官方录音、已保存的自定义时间线和快速播放收藏。使用官方录音的心形图标或创建 → 已保存的会话中的心形图标，添加或取消收藏。打开收藏只会审核其详情，不会开始播放，也不会更改当前时间线。收藏保留在此设备上，并随相关备份类别一同移植。';

  @override
  String get helpTelevisionTitle => 'Android TV 和 Google TV';

  @override
  String get helpTelevisionNavigation =>
      '在兼容的 Android TV 或 Google TV 设备上，使用遥控器方向键突出显示控件，按中央选择键激活。上下方向键切换控件；左右方向键调节已聚焦的音量滑块或播放进度滑块。返回键回到上一屏幕。如果可选的全屏可视化器隐藏了控件，按方向键或选择键即可重新显示。';

  @override
  String get helpTelevisionStorage =>
      '在播放页面打开官方录音或快速播放，在媒体库中打开已保存的项目。 联网时先下载需要的录音或 Focus 声底，再离线使用已保存的音频。部分电视没有系统文件选择器或麦克风。导入文件、选择备份文件和录音取决于设备是否支持这些功能；已保存或下载的音频仍可播放。如果电视支持，请使用立体声耳机，并在练习前进行立体声测试。iPhone 或 iPad 安装版本并不是 Apple TV 应用。';

  @override
  String get helpTimelineEndFade =>
      '时间线结束淡化会在自然结束时轻缓淡出整个混音。提前到达时长限制时仍沿用原有淡化方式。请在唤醒信号、Focus 扫频和过渡音之后预留空间。新的带声底区块默认循环；编辑器显示已包含的声底时长和从所选起点可用的时长，帮助您决定循环或让声底结束。已保存的选项保持不变。';

  @override
  String get timelineLinkedEditor => '关联区块编辑器';

  @override
  String get timelineLinkedConvertHelp =>
      '将此时间线转换为关联定义和放置实例？现有区块仍保持独立；可主动添加关联用法。保存时间线前不会保存任何内容。';

  @override
  String get timelineLinkedContinue => '继续';

  @override
  String get timelineLinkedActive => '关联模式已启用。在关联区块编辑器中编辑内容、实例时序和衔接。';

  @override
  String get timelineLinkedEditContent => '编辑共享内容';

  @override
  String timelineLinkedSharedEdit(int count) {
    return '此定义有 $count 个关联用法。编辑其内容会更改全部用法；若只想编辑一个，请制作独立副本。';
  }

  @override
  String get timelineLinkedCopyPreset => '复制已保存的区块定义';

  @override
  String get timelineLinkedOrderChange => '正在更改播放顺序';

  @override
  String timelineLinkedRemoveJoins(int count) {
    return '此更改会移除 $count 处放置实例不再相邻的衔接。不会自动移动到其他区块对。';
  }

  @override
  String get timelineLinkedKeep => '保留关联编排';

  @override
  String get timelineLinkedHelp =>
      '定义保存内容。每个关联实例都有各自的时长和退出信号；每对相邻实例都有各自的过渡音、淡化和 Focus 扫频。';

  @override
  String get timelineLinkedDefinitions => '区块定义';

  @override
  String get timelineLinkedNewDefinition => '新建可重复使用的定义';

  @override
  String timelineLinkedUses(int count) {
    return '关联用法：$count';
  }

  @override
  String get timelineLinkedAddOccurrence => '添加关联实例';

  @override
  String get timelineLinkedDeleteDefinition => '删除未使用的定义';

  @override
  String get timelineLinkedEditTiming => '编辑实例时序';

  @override
  String get timelineLinkedClone => '制作独立副本';

  @override
  String timelineLinkedJoinTo(String title) {
    return '衔接至 $title';
  }

  @override
  String get timelineLinkedEditJoin => '编辑衔接';

  @override
  String get timelineLinkedInherit => '使用时间线默认设置';

  @override
  String get timelineLinkedExplicitFade => '指定淡化时长';

  @override
  String get timelineLinkedFadeRange => '0.25 至 10 秒。自动采用现有衔接方式。';

  @override
  String get helpLinkedTimeline =>
      '在创建 → 时间线中打开关联区块编辑器。转换后现有区块仍保持独立。添加关联实例，以不同时长重复使用内容；若仅需更改单个用法，请先制作独立副本。衔接仅适用于其有序相邻区块对；重新排序可能在确认后移除衔接。新的带声底区块默认循环播放，现有选项保持不变。保存时间线以保留编排，或导出可移植会话；旧版应用无法读取关联编排。';

  @override
  String get timelineLinkedKeepTiming => '保留时序';

  @override
  String get timelineLinkedKeepJoin => '保留衔接';

  @override
  String get fjFocus => 'Focus';

  @override
  String get fjInvalidFields => '请先修正突出显示的字段。';

  @override
  String get fjLocalBed => '用户自有声底';

  @override
  String get fjOperationFailed => '无法完成此旅程操作。';

  @override
  String get fjPreparationFailed => '无法准备此组件。请选择或录制本地旁白。';

  @override
  String get fjInvalidTime => '请输入有效的秒数时长。';

  @override
  String get fjChoose => '选择';

  @override
  String get fjPreparationChoice => '准备方式选项';

  @override
  String get fjPreparationMode => '准备模式';

  @override
  String get fjGuided => '引导旁白';

  @override
  String get fjSilent => '静默间隔';

  @override
  String get fjResolveShared => '设置确切的共享旁白';

  @override
  String get fjSharedUnavailable => '此选项和语言没有获准使用的共享音频源。请选择或录制本地旁白。';

  @override
  String get fjRecordLocal => '录制本地旁白';

  @override
  String get fjNeedsNarration => '请选择或录制此组件的旁白。';

  @override
  String get fjMissingNarration => '选定的旁白缺失';

  @override
  String get fjLocalNarration => '选择或替换本地旁白';

  @override
  String get fjGuidedDuration => '时长（秒，留空则跟随旁白）';

  @override
  String get fjDurationSeconds => '时长（秒）';

  @override
  String get fjNotSaved => '未保存在本地';

  @override
  String get fjUnavailableBed => '选定的声底不可用';

  @override
  String get fjMoveEarlier => '前移';

  @override
  String get fjMoveLater => '后移';

  @override
  String get fjRemoveHold => '移除保持阶段';

  @override
  String get fjLevel => 'Focus 级别';

  @override
  String get fjSleep20 => '明确的 Focus 20 睡眠保持阶段；不使用 Focus 声底。';

  @override
  String get fjNoCatalogBed => '此级别没有固定发布的声底。请选择用户自有声底或更改级别。';

  @override
  String get fjBed => '确切声底或变体';

  @override
  String get fjExperimentalAccept => '我选择使用此实验性配置。';

  @override
  String get fjBedGain => '声底音量';

  @override
  String get fjSweep => '立体声运动至下一保持阶段';

  @override
  String get fjSweepEligibility => '可选的定向立体声运动，独立于声底。需要充分的过渡时间。';

  @override
  String get fjHoldSeconds => '保持时长（秒）';

  @override
  String get fjLimit => '总时长限制（秒，0 为完整旅程）';

  @override
  String get fjFade => '声底过渡秒数（留空则自动）';

  @override
  String get fjBackground => '背景环境声';

  @override
  String get fjNone => '无';

  @override
  String get fjTransitionCue => '过渡开始提示音';

  @override
  String get fjEnding => '结束方式';

  @override
  String get fjEndingUnchanged => '不添加唤醒信号';

  @override
  String get fjLeaveAsleep => '保持睡眠';

  @override
  String get fjWakeC1 => '用 C1 唤醒';

  @override
  String get fjWakingSeconds => '唤醒信号时长（秒）';

  @override
  String get fjTitle => '制作 Focus 旅程';

  @override
  String get fjName => '旅程名称';

  @override
  String get fjNameRequired => '请输入旅程名称。';

  @override
  String get fjPreparation => '准备阶段';

  @override
  String get fjPreparationHelp => '完整引导准备为起始选择。请选择实际旁白，或明确自定义各组件。';

  @override
  String get fjProgression => '无引导 Focus 渐进流程';

  @override
  String get fjTarget => '目标 Focus 级别';

  @override
  String get fjUseProgression => '使用推荐的渐进流程';

  @override
  String get fjAddHold => '添加保持阶段';

  @override
  String get fjCustomLevel => '用户定义的保持级别（1–99）';

  @override
  String get fjAddCustomHold => '添加用户定义的保持阶段';

  @override
  String get fjSaveDraft => '保存可编辑草稿';

  @override
  String get fjReview => '审核旅程';

  @override
  String get fjReviewReady => '已审核的时间线就绪。';

  @override
  String get fjSecondsUnit => '秒';

  @override
  String get fjTotal => '可播放时长';

  @override
  String get fjContinue => '继续使用已审核的时间线';

  @override
  String get fjPartBodyComfort => '安定下来';

  @override
  String get fjPartPreparation => '转化箱';

  @override
  String get fjPartRelaxation => '放松';

  @override
  String get fjPartResonantTuning => '共振调谐';

  @override
  String get fjPartEnergyBall => '能量球';

  @override
  String get fjPartFocusTen => '进入 Focus 10';

  @override
  String get fjOptionFull => '完整';

  @override
  String get fjOptionShort => '简短';

  @override
  String get fjOptionReminder => '提醒';

  @override
  String get fjOptionOff => '省略';

  @override
  String get fjBackgroundWhite => '白噪声';

  @override
  String get fjBackgroundPink => '粉红噪声';

  @override
  String get fjBackgroundBrown => '棕色噪声';

  @override
  String get fjBackgroundRain => '雨声';

  @override
  String get fjBackgroundOcean => '海洋声';

  @override
  String get fjCueChime => '风铃音';

  @override
  String get fjCueGong => '锣声';

  @override
  String get fjJourneysTitle => 'Focus 旅程';

  @override
  String get fjNewJourney => '新建 Focus 旅程';

  @override
  String get fjImportJourney => '导入可编辑旅程';

  @override
  String get fjExportJourney => '导出可编辑配方';

  @override
  String get fjRemoveJourney => '删除已保存的旅程';

  @override
  String get fjConfirmRemove => '仅删除此可编辑草稿？其音频及已保存的时间线仍会保留。';

  @override
  String get fjEmptyJourneys => '尚未保存可编辑的 Focus 旅程。';

  @override
  String get fjSaveImported => '保存已导入的草稿';

  @override
  String get fjImportReview => '审核导入的准备阶段和 Focus 顺序。审核或播放前，本地音频必须可用且经过验证。';

  @override
  String get fjLocalReferencesOnly => '可编辑的 JSON 仅包含选项和音频引用。不包含音频，也不会开始播放。';

  @override
  String get fjSaved => '可编辑旅程已保存。';

  @override
  String get fjExported => '可编辑配方已导出。';

  @override
  String get fjCancelled => '操作已取消。';

  @override
  String get fjInvalidRecipe => '无法读取或保存此可编辑旅程配方。';

  @override
  String get fjSourceVerificationFailed => '某个音频源缺失或已更改。请恢复确切的本地音频源后继续。';

  @override
  String get fjSharedChoiceUnavailable => '确切的共享录音尚未就绪。请录制缺失的提示，或选择本地旁白。';

  @override
  String get fjReviewInvalid => '请在审核前检查选定的本地音频、确切的共享录音、保持阶段时长、过渡及结束方式。';

  @override
  String fjMissingBed(int level) {
    return '播放前请选择确切的 Focus $level 声底。不会替换为备用声底。';
  }

  @override
  String fjMissingNarrationFor(String part) {
    return '请选择或录制 $part 的实际旁白，或明确选择静默或省略。';
  }

  @override
  String get fjFileType => 'OCF Focus 旅程配方';

  @override
  String get fjCueAllJoins => '选定的提示音在时间线区块衔接处发声，包括准备阶段。';

  @override
  String get cfTitle => '创建自定义 OCF 功能';

  @override
  String get cfShelf => '自定义 OCF 功能';

  @override
  String get cfNew => '新建自定义功能';

  @override
  String get cfImport => '导入功能配方';

  @override
  String get cfExport => '导出功能配方';

  @override
  String get cfEmpty => '尚未保存自定义功能。';

  @override
  String get cfCommunity => '自定义或社区功能，非 OCF 官方功能。';

  @override
  String get cfTextOnly => '配方包含您确切的措辞和提示词，不包含录音、本地路径或官方掌握状态。分享前请审核。';

  @override
  String get cfSourceUnavailable =>
      '此脚本语言或修订版本所对应的确切起始模板不可用。可以审核或导出文字配方；录音仍不可用。';

  @override
  String get cfSaveRevision => '单独保存此新修订版本';

  @override
  String get cfAlreadySaved => '此确切修订版本已保存。';

  @override
  String get cfRevisionNotice => '此功能另有已保存的修订版本。保存此版本会保留现有修订版本。';

  @override
  String get cfRecipeSaved => '功能配方已保存。';

  @override
  String get cfRecipeExported => '功能配方已导出。';

  @override
  String get cfFileType => 'OCF 自定义功能 JSON 配方';

  @override
  String get cfEdit => '编辑功能措辞';

  @override
  String get cfPrepare => '准备自定义功能录音';

  @override
  String get cfReview => '审核功能';

  @override
  String get cfName => '功能名称';

  @override
  String get cfDescription => '描述（可选）';

  @override
  String get cfCues => '功能提示词';

  @override
  String get cfAddCue => '添加提示词';

  @override
  String get cfRemoveCue => '移除提示词';

  @override
  String get cfCueRole => '提示词用途或角色';

  @override
  String get cfDisplayCue => '显示的提示词';

  @override
  String get cfSpokenCue => '朗读的提示词';

  @override
  String get cfPronunciation => '发音（可选）';

  @override
  String get cfUsedIn => '在这些章节中使用';

  @override
  String get cfOrderedSections => '默认有序会话区块';

  @override
  String get cfSave => '保存功能配方';

  @override
  String get cfInvalidDraft => '请检查名称、全部三段脚本、提示词字段及引用。';

  @override
  String get cfFileFailed => '无法打开、验证或导出此功能配方。已保存的配方未更改。';

  @override
  String get cfSaveBeforeRecording => '请先保存审核过的功能配方，再录制任何部分。';

  @override
  String get cfInvalidTake => '录音缺失或无法验证';

  @override
  String get cfRefresh => '刷新录音';

  @override
  String get cfSaveFailed => '无法保存功能修订版本。';

  @override
  String get cfReadOnly => '审核配方文字';

  @override
  String get cfScriptLanguage => '脚本语言';

  @override
  String get cfImportReview => '保存前，请审核确切脚本、源修订版本及提示词。导入不会启动播放。';

  @override
  String get cfPreparationDefault => '使用标准引导准备';

  @override
  String get cfPreparationCustom => '为此次组装的会话自定义准备阶段';

  @override
  String get cfPreparationHelp => '更改将替换而非重复默认准备阶段。开场、主体和结束语保持不变。';

  @override
  String get cfPrepReview => '审核准备阶段';

  @override
  String get cfPrepReady => '经验证的准备阶段已就绪。';

  @override
  String get cfPrepUse => '使用已审核的准备阶段';

  @override
  String get cfPrepSessionOnly =>
      '此选项仅影响组装后的会话；共享文字配方仍保留标准起始模板。请保持 Focus 10 进入阶段有引导。';

  @override
  String get cfHelpTemplates =>
      '在创建中选择创建自定义 OCF 功能，提供名称、开场、主体、结束语及提示词。审核默认区块，保存文字配方，并录制所需措辞。共享措辞可重复使用与之完全匹配的已采纳录音。准备标准引导内容，或明确为组装的会话自定义准备阶段，选择本地 Focus 10 和 Focus 11 声底及结束方式，然后在时间线中审核。自定义功能独立于官方掌握进度。可从自定义功能列表导出或导入审核过的文字配方；音频和编译后的会话采用现有的独立导出选项。';

  @override
  String get fjHelpTemplates =>
      '在创建中选择制作 Focus 旅程。从完整引导准备开始，调整各组件，再选择有序的无引导 Focus 保持阶段及其时长。审核前必须有确切的本地旁白和声底可用。不受支持的级别需要明确选择用户自有声底；绝不会以其他级别替代。可保存可编辑旅程，并从旅程列表审核、导入或导出配方 JSON。从审核过的旅程继续到普通时间线编辑器。用户指定的立体声运动可与任意选定声底搭配使用，并非经验证的频率过渡。匹配的已下载目录声底可在确切身份审核后选择为目录预设。引导准备默认采用所选旁白的时长；可明确设置固定时长，或调整时长以适应语音来恢复自动计时。向更高 Focus 级别过渡的保持阶段可在过渡或立体声扫移之前加入可选的计数旁白和安静计数时间。录制或选择旁白；可编辑提示文本不会生成音频。同一保持阶段不能同时使用计数提示和间隔提醒。 新的引导准备区块会预选确切的 Focus 10 底音：编号音源或本地唯一可用的确切变体，可按需移除或替换。录制本地旁白时会显示实际朗读文字，节奏指引单独呈现。能量球是以心口为中心的 OCF 准备练习，与 REBAL 不同。旅程录音属于旁白，不是肯定语。';

  @override
  String get fjPreparationBed => '准备阶段声底';

  @override
  String get fjPreparationBedHelp =>
      '可选：固定发布的 Focus 声底会设定其经验证的级别。用户自有声底没有经验证的 Focus 级别。声底在旁白下循环播放。';

  @override
  String get fjPickNarrationFile => '选择旁白音频文件';

  @override
  String get fjPickBedFile => '选择声底音频文件';

  @override
  String get fjPreparationFileHelp => '选定的音频文件会复制到媒体库，以便重新打开和导出已保存的会话。';

  @override
  String get fjBedSources => '媒体库 / Focus 预设';

  @override
  String get fjNarrationLibrary => '从媒体库选择旁白';

  @override
  String get fjSweepNoAwakeJoin => '扫频需要下一个保持阶段。';

  @override
  String get fjSweepShortJoin => '扫频需要衔接前有 30 秒，并在下一保持阶段保留 4 秒。';

  @override
  String get fjSweepOverlap => '此次扫频与上一次扫频重叠。请延长保持阶段或使用普通过渡。';

  @override
  String get fjSweepReviewBlocked => '审核已暂停：请修正突出显示的立体声扫频选择，或使用普通过渡。';

  @override
  String get fjUseRegularTransition => '使用普通过渡';

  @override
  String get fjUseRegularTransitions => '对不兼容的扫频使用普通过渡';

  @override
  String get fjUseVerifiedPreset => '使用匹配的目录预设（审核时验证）';

  @override
  String get fjPrepDurationFit => '请增加准备阶段的时长，或留空以跟随旁白。';

  @override
  String get fjHoldReviewSource => '请检查此保持阶段选定的声底、级别、时长和扫频。';

  @override
  String get segUserSweep => '用户指定的立体声运动';

  @override
  String get segUserSweepOff => '关闭';

  @override
  String get segUserSweepUp => '向上运动';

  @override
  String get segUserSweepDown => '向下运动';

  @override
  String get segUserSweepHelp =>
      '可选的定向立体声纹理，与所选音频独立。并非经验证的频率过渡。在衔接前 30 秒开始，并在下一区块的前 4 秒淡出。';

  @override
  String get fjMatchingCatalogAudio => '匹配的目录音频';

  @override
  String get fjLegacySelected => '之前选定的内容';

  @override
  String get fjLegacySourceHelp => '此现有选项会保留，但不作为此字段中的新选项提供。如果并非您想要的内容，请替换或移除。';

  @override
  String get fjClearNarration => '移除选定的旁白';

  @override
  String get fjClearBed => '移除选定的声底';

  @override
  String get audioSourceLibrary => '媒体库';

  @override
  String get audioSourcePresets => '预设';

  @override
  String get audioSourceFile => '文件';

  @override
  String get audioSourceChooseFile => '选择文件';

  @override
  String get audioSourceNone => '无（没有音频）';

  @override
  String get audioSourceNotSelected => '未选择音频';

  @override
  String get audioSourceLoading => '正在打开音频…';

  @override
  String get audioImportValidating => '正在验证音频文件…';

  @override
  String get audioImportDecoding => '正在本地解码音频…';

  @override
  String get audioImportVerifying => '正在验证解码后的音频…';

  @override
  String get audioImportSaving => '正在保存到媒体库…';

  @override
  String get audioImportStorage => '存储空间不足，无法保存解码后的音频。请释放空间后重试。此前的选择已保留。';

  @override
  String get audioImportRoleMismatch => '媒体库中已存在角色不同的此音频。请选择符合所需角色的音频；现有副本已保留。';

  @override
  String get audioImportCancelling => '正在取消导入…';

  @override
  String audioImportBytes(int amount) {
    return '已处理 $amount MiB';
  }

  @override
  String get audioSourceFailed => '无法打开音频。此前的选择已保留。';

  @override
  String get audioSourceUnavailable => '没有可用的兼容音频源。';

  @override
  String get audioSourceReplace => '替换音频';

  @override
  String get audioSourceRemove => '移除音频';

  @override
  String get managedSourceImportHelp =>
      '在此选择文件或已录制的预设会在媒体库中保留本地副本，即使随后取消编辑也是如此。 长压缩音频文件会显示本地处理进度，并可取消。再次选择内容和角色相同的音频会复用经验证的副本，无须重新解码。';

  @override
  String get localSourceTemporaryHelp => '选择文件会临时播放音频，而不将其添加到媒体库。播放开始时会清除所选文件。';

  @override
  String segUserSweepNextInvalid(String block) {
    return '对于“$block”之后的立体声运动，请添加后续区块或关闭其立体声运动。';
  }

  @override
  String get reminderAppleInstruction =>
      '在 Apple 设备上，通知仅显示通用练习提醒。点击通知可在 OCF 中打开已选现实检验。';

  @override
  String get reminderAppleBedtimeHelp =>
      '在自行选择的时钟时段内发出可选短音。OCF 不检测睡眠。专注模式、通知设置和系统音量仍然适用。操作系统可能延迟或跳过提示。';

  @override
  String get reminderApplePreviewPolicy => '试听采用当前音频输出。定时提示使用 Apple 通知和声音设置。';

  @override
  String get reminderAppleDreamHelp =>
      '一次定时通知，并附有短音。专注模式和通知设置仍然适用；无法保证精确时间及声音。';

  @override
  String get reminderAppleSchedule =>
      '每日、每小时和睡前安排按设备时钟重复。随机检验使用数量有限的队列（最多 60 个请求总数）；请定期打开 OCF 以补充队列。通知可能在 OCF 关闭时到达，具体取决于系统设置。';

  @override
  String get reminderAppleCustomUnsupported =>
      'Apple 设备目前无法安排自定义睡前音频。此次导入的设置尚未应用；备份和已保存的提醒保持不变。';

  @override
  String get reminderLinuxInstruction =>
      'Linux 通知显示通用练习提醒。如果桌面支持通知操作，点击通知可在 OCF 中打开所选检验。';

  @override
  String get reminderLinuxBedtimeHelp =>
      '在选定的时钟时段内发出可选的简短提醒。OCF 不检测睡眠。桌面系统可能忽略所选声音、延迟或跳过提醒。';

  @override
  String get reminderLinuxPreviewPolicy =>
      '如果本地声音工具可用，试听采用当前音频输出。桌面通知服务决定定时提醒是否发声。';

  @override
  String get reminderLinuxDreamHelp =>
      '在选定时间发出一次定时通知。时间及声音由桌面系统控制；登出、睡眠或关机期间可能错过提醒。';

  @override
  String get reminderLinuxSchedule =>
      '每日、每小时和睡前安排按本地时钟重复。随机检验使用数量有限的队列（最多 60 个请求总数）；请定期打开 OCF 以补充队列。发送提醒需要正在运行的用户会话及通知服务。';

  @override
  String get reminderLinuxCustomUnsupported =>
      'Linux 目前无法安排自定义睡前音频。此次导入的设置尚未应用；备份和已保存的提醒保持不变。';

  @override
  String get reminderLinuxOptIn =>
      '保存已启用的提醒会创建本地 systemd 用户计时器。OCF 无需保持开启。在卸载前或不再需要提醒时，关闭所有提醒并保存，即可移除其计时器。不使用管理员权限或网络。';

  @override
  String get reminderChecksOnOpen => '打开提醒时的检验';

  @override
  String get reminderWindowsUnavailable =>
      '练习提醒需要已安装并完成通知注册的 Windows 安装程序版本，以及可用的 Windows 通知服务。便携副本不会注册提醒。';

  @override
  String get reminderWindowsInstruction =>
      'Windows 通知显示通用练习提醒。点击通知可打开相应的练习页面及所选检验。';

  @override
  String get reminderWindowsBedtimeHelp =>
      '在所选时钟时段内发出可选的简短提醒。OCF 不检测睡眠。Windows 可能根据电源、专注模式和通知设置延迟或跳过提醒。';

  @override
  String get reminderWindowsTone =>
      'Windows 决定通知声音。OCF 内置及自定义提示音不用于 Windows 通知发送；已保存的声音选项仍保留在可移植设置中。';

  @override
  String get reminderWindowsDreamHelp =>
      '在所选时间发出一次 Windows 定时通知。声音和发送由系统控制；计算机关机时可能错过提醒。';

  @override
  String get reminderWindowsSchedule =>
      'Windows 安排最多提前 18 天的有限提醒队列，以及最多提前 30 天的一次性梦境提醒。请定期打开 OCF 刷新提醒。通知可能在 OCF 关闭时到达；如果计算机关机超过通知发送时段，Windows 可能丢弃提醒。如果通知被阻止，请在 Windows 通知设置中启用 OCF，然后重新保存。';

  @override
  String get reminderWindowsCustomUnsupported =>
      'Windows 目前无法安排自定义睡前音频。此次导入的设置尚未应用；备份和已保存的提醒保持不变。';

  @override
  String get reminderWindowsSaving =>
      '正在保存 Windows 提醒。大型提醒安排可能需要一分钟或更久。请等待结果后再保存。';

  @override
  String get reminderLibraryToneHelp =>
      '选择媒体库中独立的简短环境声或完整录音（0.05–8 秒，最多 2 MiB）、内置提示音，或兼容的 WAV、MP3、FLAC、M4A 或 OGG 文件。已接受的旁白录音、Focus 声底和打包媒体不能作为媒体库来源。OCF 会准备一份柔和的本地提示音副本，媒体库音频保持不变。试听不会启用提醒；保存后才应用。';

  @override
  String get reminderLibraryToneEmpty => '媒体库中没有兼容的简短片段。可以使用预设，或改为选择文件。';

  @override
  String get reminderBedtimePresetOnly => '此平台仅支持内置睡前提示音。目前无法安排自定义媒体库声音或文件。';

  @override
  String get reminderLinuxSessionUnavailable =>
      '标准用户会话通知总线不可用。无法保存新的提醒安排。如果用户管理器正在运行，请关闭所有提醒并保存，以移除现有 OCF 计时器。';

  @override
  String get fjCountTitle => '转换前的递增计数旁白';

  @override
  String get fjCountHelp => '可选的个人旁白和安静计数时间会增加此停留阶段的时长。背景声持续播放，计数时间结束后再进行转换。';

  @override
  String get fjCountWording => '朗读提示（可编辑；不生成音频）';

  @override
  String get fjCountWait => '安静计数时间（秒）';

  @override
  String get fjCountPairChanged => '此计数提示不再匹配当前转换。请关闭后重新设置。';

  @override
  String get fjCountIntervalConflict => '请关闭此停留阶段的间隔提醒或计数提示。';

  @override
  String get fjCountMissing => '请选择或录制自己的本地计数旁白。';

  @override
  String get fjCountTooShort => '请延长此停留阶段，使计数提示能安排在两次转换之间。';

  @override
  String get fjCountAdded => '增加的时间';

  @override
  String fjCountPrompt(int from, int to) {
    return '请从 $from 慢慢数到 $to。';
  }

  @override
  String get directUpdateHistoryIncomplete => '完整更新历史不可用；仅显示可用的发布说明。';

  @override
  String get directUpdateOtherNotes => '维护和重复的发布说明';

  @override
  String get clRecentChanges => '近期面向用户的变更';

  @override
  String directUpdateChangesSince(String version) {
    return '自 $version 以来的变更';
  }
}
