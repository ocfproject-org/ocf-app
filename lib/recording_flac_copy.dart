// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

class RecordingFlacCopy {
  const RecordingFlacCopy(this.context);
  final BuildContext context;
  List<String> get _words=>switch(Localizations.localeOf(context).languageCode){
    'es'=>['Guardar copia FLAC','La copia sin pérdida conserva las muestras del audio. El WAV original y todas sus referencias se conservan; la copia es un nuevo archivo. Solo se guarda una copia más pequeña.','Cancelar','Copia FLAC','Copia FLAC guardada. El original y sus referencias se conservaron.','No se pudo guardar una copia FLAC más pequeña y sin pérdida. El original no cambió.','Las grabaciones se guardan en FLAC si es posible conservarlas sin pérdida y reducir su tamaño; de lo contrario se conserva WAV.'],
    'pt'=>['Salvar cópia FLAC','A cópia sem perdas preserva as amostras de áudio. O WAV original e todas as referências são mantidos; a cópia é um novo arquivo. Só será salva se for menor.','Cancelar','Cópia FLAC','Cópia FLAC salva. O original e suas referências foram mantidos.','Não foi possível salvar uma cópia FLAC menor e sem perdas. O original não mudou.','As gravações são salvas em FLAC se for possível preservá-las sem perdas e reduzir o tamanho; caso contrário, em WAV.'],
    'fr'=>['Enregistrer une copie FLAC','La copie sans perte conserve les échantillons audio. Le WAV original et toutes ses références sont conservés ; la copie est un nouveau fichier. Seule une copie plus petite est enregistrée.','Annuler','Copie FLAC','Copie FLAC enregistrée. L’original et ses références ont été conservés.','Impossible d’enregistrer une copie FLAC plus petite et sans perte. L’original reste inchangé.','Les enregistrements sont sauvegardés en FLAC si la conversion sans perte réduit la taille ; sinon en WAV.'],
    'zh'=>['保存 FLAC 副本','无损副本保留音频采样数据。原始 WAV 和所有引用均保留；副本为新文件。仅保存更小的副本。','取消','FLAC 副本','已保存 FLAC 副本。原始文件及其引用均保留。','无法保存更小的无损 FLAC 副本。原始文件未更改。','录音在可无损保留且减少文件大小时保存为 FLAC，否则保留 WAV。'],
    _=>['Save FLAC copy','The lossless copy preserves the recorded samples. The original WAV and all its references stay intact; the copy is a new file. Only a smaller copy is saved.','Cancel','FLAC copy','FLAC copy saved. Original and references retained.','Could not save a smaller lossless FLAC copy. Original unchanged.','Recordings save as FLAC when lossless and smaller; otherwise the original WAV is kept.'],
  };
  String get action=>_words[0];String get explanation=>_words[1];String get cancel=>_words[2];
  String get suffix=>_words[3];String get saved=>_words[4];String get failed=>_words[5];String get defaultHint=>_words[6];
}
