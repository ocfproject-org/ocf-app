// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';
String sourceHubLabel(BuildContext context)=>switch(Localizations.localeOf(context).languageCode){'es'=>'Fuentes','pt'=>'Fontes','fr'=>'Sources','zh'=>'来源',_=>'Sources'};
String sourceKeepLabel(BuildContext context)=>switch(Localizations.localeOf(context).languageCode){'es'=>'Guardar en Biblioteca','pt'=>'Manter na Biblioteca','fr'=>'Conserver dans la bibliothèque','zh'=>'保留到音频库',_=>'Keep in Library'};
String sourceKeptMessage(BuildContext context)=>switch(Localizations.localeOf(context).languageCode){'es'=>'Audio guardado en Biblioteca.','pt'=>'Áudio salvo na Biblioteca.','fr'=>'Audio enregistré dans la bibliothèque.','zh'=>'音频已保存到音频库。',_=>'Audio saved to Library.'};
String sourceRoleConflict(BuildContext context)=>switch(Localizations.localeOf(context).languageCode){'es'=>'Este audio ya está guardado con otra función. No se modificó.','pt'=>'Este áudio já está salvo com outra função. Não foi alterado.','fr'=>'Cet audio est déjà enregistré avec un autre rôle. Il n’a pas été modifié.','zh'=>'此音频已按其他用途保存，未进行更改。',_=>'This audio is already saved with a different role. It was not changed.'};
