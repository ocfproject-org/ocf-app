// SPDX-License-Identifier: Apache-2.0
import '../tv_text_input.dart';
import 'package:material_ui/material_ui.dart';
import '../clip_page.dart' show clipTime;
import 'provider.dart';
import 'package:intl/intl.dart';

const _words=<String,List<String>>{
 'en':['Trim on save (optional)','Save excerpt','Save excerpt and use','Start (mm:ss)','End (mm:ss)','The selected file downloads in full first. Only the saved copy is trimmed. Preview and Use this session keep the full audio. The excerpt uses FLAC where exact integer PCM can be preserved, otherwise WAV.','Keep full audio','Use range','Cancel','Enter a valid start and later end.','Range must be shorter than the recording.','Could not extract the excerpt. Check the range, format and storage (WAV limit: 512 MiB).','Extracting selected range…','Estimated WAV at 48 kHz stereo','Full source file','Actual size depends on the original sample rate and channels.','The estimated excerpt is larger than the full source.','Prefer lossless FLAC','FLAC size depends on the samples. Float or unsupported precision uses WAV; lossy source quality is not restored.','Extracting WAV range…'],
 'es':['Recortar al guardar (opcional)','Guardar fragmento','Guardar fragmento y usar','Inicio (mm:ss)','Fin (mm:ss)','Primero se descarga el archivo completo. Solo se recorta la copia guardada. La vista previa y Usar en esta sesión conservan todo el audio. El fragmento usa FLAC si se conserva el PCM entero exacto; si no, WAV.','Conservar audio completo','Usar intervalo','Cancelar','Introduce un inicio válido y un fin posterior.','El intervalo debe ser más corto que la grabación.','No se pudo extraer el fragmento. Comprueba el intervalo, formato y almacenamiento (límite WAV: 512 MiB).','Extrayendo el intervalo…','WAV estimado a 48 kHz estéreo','Archivo de origen completo','El tamaño real depende de la frecuencia de muestreo y los canales originales.','El fragmento estimado es mayor que el archivo completo.','Preferir FLAC sin pérdida','El tamaño FLAC depende de las muestras. Si la precisión es flotante o no compatible, se usa WAV; no se recupera la calidad de una fuente con pérdida.','Extrayendo intervalo WAV…'],
 'pt':['Recortar ao salvar (opcional)','Salvar trecho','Salvar trecho e usar','Início (mm:ss)','Fim (mm:ss)','Primeiro o arquivo é baixado por inteiro. Só a cópia salva é recortada. A prévia e Usar nesta sessão mantêm o áudio completo. O trecho usa FLAC quando o PCM inteiro pode ser preservado exatamente; caso contrário, WAV.','Manter áudio completo','Usar intervalo','Cancelar','Informe um início válido e um fim posterior.','O intervalo deve ser menor que a gravação.','Não foi possível extrair o trecho. Confira o intervalo, formato e armazenamento (limite WAV: 512 MiB).','Extraindo intervalo selecionado…','WAV estimado a 48 kHz estéreo','Arquivo de origem completo','O tamanho real depende da taxa de amostragem e dos canais originais.','O trecho estimado é maior que o arquivo completo.','Preferir FLAC sem perdas','O tamanho FLAC depende das amostras. Precisão de ponto flutuante ou não compatível usa WAV; a qualidade de uma fonte com perdas não é restaurada.','Extraindo intervalo WAV…'],
 'fr':['Découper à l’enregistrement (facultatif)','Enregistrer l’extrait','Enregistrer et utiliser l’extrait','Début (mm:ss)','Fin (mm:ss)','Le fichier sélectionné est d’abord téléchargé en entier. Seule la copie enregistrée est découpée. L’aperçu et l’utilisation pour cette séance gardent l’audio complet. L’extrait utilise FLAC si le PCM entier reste exact, sinon WAV.','Garder l’audio complet','Utiliser la plage','Annuler','Saisissez un début valide et une fin ultérieure.','La plage doit être plus courte que l’enregistrement.','Impossible d’extraire le passage. Vérifiez la plage, le format et le stockage (limite WAV : 512 Mio).','Extraction de la plage…','WAV estimé à 48 kHz stéréo','Fichier source complet','La taille réelle dépend de la fréquence d’échantillonnage et des canaux d’origine.','L’extrait estimé est plus volumineux que le fichier complet.','Préférer FLAC sans perte','La taille FLAC dépend des échantillons. La précision flottante ou non prise en charge utilise WAV ; la qualité d’une source avec pertes n’est pas restaurée.','Extraction de la plage WAV…'],
 'zh':['保存时剪辑（可选）','保存片段','保存并使用片段','开始 (mm:ss)','结束 (mm:ss)','先完整下载所选文件，仅剪辑保存的副本。试听和用于本次练习仍使用完整音频。若可精确保留整数 PCM，则片段保存为 FLAC，否则为 WAV。','保留完整音频','使用此范围','取消','请输入有效的开始和更晚的结束时间。','范围必须短于实际录音。','无法提取片段。请检查范围、格式和存储空间（WAV 上限：512 MiB）。','正在提取选定范围…','预计 WAV 大小（48 kHz 立体声）','完整源文件','实际大小取决于原始采样率和声道数。','预计片段比完整源文件更大。','优先使用无损 FLAC','FLAC 大小取决于采样数据。浮点或不支持的精度使用 WAV；不会恢复有损源音频的质量。','正在提取 WAV 范围…'],
};
List<String> sourceTrimWords(BuildContext context)=>_words[Localizations.localeOf(context).languageCode]??_words['en']!;
class SourceTrimChoice {
  const SourceTrimChoice(this.range);
  final SourceTrimRange? range;
}
Future<SourceTrimChoice?> editSourceTrim(BuildContext context,SourceTrimRange? range,{int? sourceBytes}) =>
  showDialog<SourceTrimChoice>(context:context,builder:(_)=>_TrimDialog(range,sourceBytes));
class _TrimDialog extends StatefulWidget {
  const _TrimDialog(this.range,this.sourceBytes);
  final SourceTrimRange? range;
  final int? sourceBytes;
  @override State<_TrimDialog> createState()=>_TrimDialogState();
}
class _TrimDialogState extends State<_TrimDialog> {
  late bool preferFlac=widget.range?.preferFlac??true;
  late final start=TextEditingController(text:widget.range?.start.toString()??'0:00');
  late final end=TextEditingController(text:widget.range?.end.toString()??'');
  @override void dispose(){start.dispose();end.dispose();super.dispose();}
  @override Widget build(BuildContext ctx){
      final w=sourceTrimWords(ctx);final sourceBytes=widget.sourceBytes;
      final a=clipTime(start.text),b=clipTime(end.text);
      final chosen=a!=null&&b!=null?SourceTrimRange(a,b,preferFlac:preferFlac):null;
      final estimated=chosen?.valid==true?((chosen!.end-chosen.start)*48000*2*4+44).round():null;
      final format=NumberFormat.decimalPattern(Localizations.localeOf(ctx).languageCode)..maximumFractionDigits=1;
      String mib(int bytes)=>'${format.format(bytes/(1024*1024))} MiB';
      return AlertDialog(title:Text(w[0]),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(w[5]),
        SwitchListTile(title:Text(w[17]),value:preferFlac,onChanged:(v)=>setState(()=>preferFlac=v)),
        if(preferFlac)Text(w[18]),
        televisionTextField(controller:start,decoration:InputDecoration(labelText:w[3]),onChanged:(_)=>setState((){})),
        televisionTextField(controller:end,decoration:InputDecoration(labelText:w[4]),onChanged:(_)=>setState((){})),
        if(chosen?.valid!=true)Text(w[9]),
        if(sourceBytes!=null&&sourceBytes>0)Text('${w[14]}: ${mib(sourceBytes)}'),
        if(estimated!=null)...[
          Text('${w[13]}: ${mib(estimated)}'),
          Text(w[15]),
          if(sourceBytes!=null&&sourceBytes>0&&estimated>sourceBytes)Text(w[16]),
        ],
      ])),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(w[8])),
        TextButton(onPressed:()=>Navigator.pop(ctx,const SourceTrimChoice(null)),child:Text(w[6])),
        FilledButton(onPressed:chosen?.valid==true?()=>Navigator.pop(ctx,SourceTrimChoice(chosen)):null,child:Text(w[7])),
      ]);
  }
}
