// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'guided_preference_files.dart';
import 'guided_preference_transfer.dart';
import 'media.dart';
import 'personal_takes.dart';
import 'visual_guided_pacing.dart';

class GuidedPreferenceTransferPage extends StatefulWidget {
  const GuidedPreferenceTransferPage({
    super.key,
    required this.library,
    this.files,
    this.exportOnly = false,
  });
  final ManagedLibrary library;
  final GuidedPreferenceFiles? files;

  /// The separate Labs transition is export-only. Ordinary import is explicit.
  final bool exportOnly;
  @override
  State<GuidedPreferenceTransferPage> createState() =>
      _GuidedPreferenceTransferPageState();
}

class _GuidedPreferenceTransferPageState
    extends State<GuidedPreferenceTransferPage> {
  bool _busy = false;
  String? _note;
  GuidedPreferenceBundle? _bundle;
  List<GuidedTransferReview> _rows = const [];
  Set<String> _selected = {};
  String t(String en, String es, String pt, String fr, String zh) =>
      pacingCopy(context, en, es, pt, fr, zh);
  String get _title => t(
    'Transfer visual preferences',
    'Transferir preferencias visuales',
    'Transferir preferências visuais',
    'Transférer les préférences visuelles',
    '转移视觉偏好',
  );
  GuidedPreferenceFiles get _files =>
      widget.files ?? NativeGuidedPreferenceFiles(widget.library);
  Future<GuidedPreferenceTransfer> _store() async => GuidedPreferenceTransfer(
    widget.library,
    acceptedTakeKeys: (await PersonalTakeIndex(
      widget.library.root,
    ).read()).values.toSet(),
  );
  Future<void> _action(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted)
        setState(
          () => _note = t(
            'Could not complete the transfer. Existing settings were not replaced. Review the file and try again.',
            'No se pudo completar la transferencia. No se reemplazaron los ajustes existentes. Revisa el archivo e inténtalo de nuevo.',
            'Não foi possível concluir a transferência. As configurações existentes não foram substituídas. Revise o arquivo e tente novamente.',
            'Impossible de terminer le transfert. Les réglages existants n’ont pas été remplacés. Vérifiez le fichier et réessayez.',
            '无法完成转移。未覆盖现有设置。请检查文件后重试。',
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _action(() async {
    final bundle = await (await _store()).snapshot();
    if (bundle.ids.isEmpty) {
      if (mounted)
        setState(
          () => _note = t(
            'No saved visual preferences yet.',
            'Aún no hay preferencias visuales guardadas.',
            'Ainda não há preferências visuais salvas.',
            'Aucune préférence visuelle enregistrée.',
            '尚无已保存的视觉偏好。',
          ),
        );
      return;
    }
    if (!mounted) return;
    final saved = await _files.export(bundle, _title);
    if (saved && mounted)
      setState(
        () => _note = t(
          'Visual preferences exported.',
          'Preferencias visuales exportadas.',
          'Preferências visuais exportadas.',
          'Préférences visuelles exportées.',
          '视觉偏好已导出。',
        ),
      );
  });
  Future<void> _import() => _action(() async {
    final bundle = await _files.pick(_title);
    if (bundle == null || !mounted) return;
    final rows = await (await _store()).review(bundle);
    if (mounted)
      setState(() {
        _bundle = bundle;
        _rows = rows;
        _selected = rows
            .where((r) => r.status == GuidedTransferStatus.newPreference)
            .map((r) => r.id)
            .toSet();
      });
  });
  Future<void> _merge() => _action(() async {
    final bundle = _bundle;
    if (bundle == null || _selected.isEmpty) return;
    final count = await (await _store()).merge(bundle, Set.of(_selected));
    if (mounted)
      setState(() {
        _bundle = null;
        _rows = const [];
        _selected = {};
        _note = t(
          'New preferences imported: $count',
          'Preferencias nuevas importadas: $count',
          'Novas preferências importadas: $count',
          'Nouvelles préférences importées : $count',
          '已导入 $count 项新偏好。',
        );
      });
  });

  String _name(String id) {
    final parts = id.split('.');
    final name = switch (parts.last) {
      'energyBall' => t(
        'Energy Ball',
        'Esfera de energía',
        'Esfera de energia',
        'Boule d’énergie',
        '能量球',
      ),
      'conversionBox' || 'box' => t(
        'Energy Conversion Box',
        'Caja de conversión de energía',
        'Caixa de conversão de energia',
        'Boîte de conversion d’énergie',
        '能量转换箱',
      ),
      'rebal' => 'REBAL',
      'centers' => t(
        'Seven chakra centers',
        'Siete chakras',
        'Sete chakras',
        'Sept chakras',
        '七脉轮',
      ),
      'stillwater' => t(
        'Detailed 3D',
        '3D detallado',
        '3D detalhado',
        '3D détaillée',
        '精细 3D',
      ),
      'paths' => t('Paths', 'Senderos', 'Caminhos', 'Sentiers', '路径'),
      'energyBar' => t(
        'Energy Bar Tool',
        'Barra de energía',
        'Barra de energia',
        'Barre énergétique',
        '能量棒工具',
      ),
      'focusFlight' || 'trip' => 'Focus 15 → 21',
      'cueExample' => t(
        'Cue example',
        'Ejemplo de señales',
        'Exemplo de sinais',
        'Exemple de repères',
        '提示示例',
      ),
      'conversionBox3D' => t(
        'Detailed conversion box',
        'Caja de conversión detallada',
        'Caixa de conversão detalhada',
        'Boîte de conversion détaillée',
        '精细能量转换箱',
      ),
      _ => id,
    };
    final category = switch (parts.first) {
      'pacing' => t('Pacing', 'Ritmo', 'Ritmo', 'Rythme', '节奏'),
      'audio' => t(
        'Audio choices',
        'Opciones de audio',
        'Escolhas de áudio',
        'Choix audio',
        '音频选择',
      ),
      'motion' => t('Motion', 'Movimiento', 'Movimento', 'Mouvement', '动作'),
      _ => t(
        'Appearance / scene',
        'Apariencia / escena',
        'Aparência / cena',
        'Apparence / scène',
        '外观 / 场景',
      ),
    };
    return '$name · $category';
  }

  String _state(GuidedTransferReview r) => switch (r.status) {
    GuidedTransferStatus.newPreference => t(
      'New preference',
      'Preferencia nueva',
      'Nova preferência',
      'Nouvelle préférence',
      '新偏好',
    ),
    GuidedTransferStatus.unchanged => t(
      'Already identical',
      'Ya es idéntica',
      'Já é idêntica',
      'Déjà identique',
      '已相同',
    ),
    GuidedTransferStatus.existingPreference => t(
      'Existing preference kept',
      'Se conserva la preferencia existente',
      'Preferência existente mantida',
      'Préférence existante conservée',
      '保留现有偏好',
    ),
    GuidedTransferStatus.missingAudio => t(
      'Audio missing or has another role. Add eligible audio, then review again.',
      'Falta audio o tiene otro rol. Añade audio compatible y revisa de nuevo.',
      'Áudio ausente ou com outra função. Adicione áudio compatível e revise novamente.',
      'Audio manquant ou autre rôle. Ajoutez un son admissible, puis vérifiez à nouveau.',
      '音频缺失或用途不同。请添加合适音频后重新检查。',
    ),
  };
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_title)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            t(
              'Export saved visual appearance, pacing, Paths and audio references only when you choose Export. No audio files or private box pictures are included. Use the separate box design export for those pictures.',
              'Exporta apariencia visual, ritmo, Senderos y referencias de audio guardados solo cuando elijas Exportar. No se incluyen archivos de audio ni imágenes privadas de la caja. Usa la exportación independiente del diseño de la caja para esas imágenes.',
              'Exporte aparência visual, ritmo, Caminhos e referências de áudio salvos somente quando escolher Exportar. Nenhum arquivo de áudio ou imagem privada da caixa é incluído. Use a exportação separada do desenho da caixa para essas imagens.',
              'Exportez l’apparence visuelle, le rythme, les Sentiers et les références audio enregistrés uniquement lorsque vous choisissez Exporter. Aucun fichier audio ni image privée de la boîte n’est inclus. Utilisez l’export séparé du design de la boîte pour ces images.',
              '仅当您选择导出时，才导出已保存的视觉外观、节奏、路径及音频引用。不包含音频文件或私人箱体图片；请使用独立的箱体设计导出功能转移图片。',
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy ? null : _export,
            child: Text(
              t(
                'Export visual preferences',
                'Exportar preferencias visuales',
                'Exportar preferências visuais',
                'Exporter les préférences visuelles',
                '导出视觉偏好',
              ),
            ),
          ),
          if (!widget.exportOnly) ...[
            OutlinedButton(
              onPressed: _busy ? null : _import,
              child: Text(
                t(
                  'Review a transfer file',
                  'Revisar un archivo de transferencia',
                  'Revisar um arquivo de transferência',
                  'Vérifier un fichier de transfert',
                  '检查转移文件',
                ),
              ),
            ),
            if (_bundle != null) ...[
              Text(
                t(
                  'Only selected new preferences will be added. Existing ordinary preferences and audio are never replaced.',
                  'Solo se añadirán preferencias nuevas seleccionadas. No se reemplazan preferencias normales ni audio existentes.',
                  'Somente novas preferências selecionadas serão adicionadas. As preferências normais e o áudio existentes nunca serão substituídos.',
                  'Seules les nouvelles préférences sélectionnées seront ajoutées. Les préférences ordinaires et l’audio existants ne sont jamais remplacés.',
                  '仅添加已选择的新偏好。不会替换现有普通版偏好或音频。',
                ),
              ),
              for (final r in _rows)
                CheckboxListTile(
                  title: Text(_name(r.id)),
                  subtitle: Text(_state(r)),
                  value: _selected.contains(r.id),
                  onChanged:
                      _busy || r.status != GuidedTransferStatus.newPreference
                      ? null
                      : (v) => setState(() {
                          if (v == true) {
                            _selected.add(r.id);
                          } else {
                            _selected.remove(r.id);
                          }
                        }),
                ),
              FilledButton(
                onPressed: _busy || _selected.isEmpty ? null : _merge,
                child: Text(
                  t(
                    'Add selected new preferences',
                    'Añadir preferencias nuevas seleccionadas',
                    'Adicionar novas preferências selecionadas',
                    'Ajouter les nouvelles préférences sélectionnées',
                    '添加所选新偏好',
                  ),
                ),
              ),
            ],
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_note != null) Semantics(liveRegion: true, child: Text(_note!)),
        ],
      ),
    ),
  );
}
