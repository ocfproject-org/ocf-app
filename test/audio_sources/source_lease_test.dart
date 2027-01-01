// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 late Directory root;late ManagedLibrary lib;late File file;
 setUp(()async{root=await Directory.systemTemp.createTemp('ocf-fixture-lease-');lib=ManagedLibrary(root);file=await File('${root.path}/selected.audio').writeAsBytes([4,2]);});
 tearDown(()async{await root.delete(recursive:true);});
 Future<double> inspect(String path)async{expect(await File(path).readAsBytes(),[4,2]);return 2;}
 for(final role in [MediaRole.signalBed,MediaRole.ambience,MediaRole.completeRecording]){
  test('private source copies locally, preserves $role and lifecycle',()async{
   final lease=await lib.quickPlaySourceReceipt(SourceFile(file.path,2),'Synthetic.wav',role,inspect:inspect);
    expect(lease.path,isNot(file.path));expect(lease.audio.role,role);expect(lease.favoriteRole(background:false),role);expect(lease.favoriteRole(background:true),role);
    expect(lease.audio.title,'Synthetic.wav');
    expect(lease.audio.toJson().keys.toSet(), {'sha256','format','title','role','seconds'});
    expect(lease.audio.toJson().toString(),isNot(contains(file.path)));
   await file.delete();expect(await File(lease.path).readAsBytes(),[4,2]);expect(await lib.list(),isEmpty);
   await lease.close();await lease.close();expect(await File(lease.path).exists(),isFalse);
  });
 }
 test('bad receipt, unsafe title, disallowed role and symlink are refused',()async{
  for(final args in [(SourceFile(file.path,1),'Synthetic.wav',MediaRole.signalBed),(SourceFile(file.path,2),'https://fixture.invalid/private.wav',MediaRole.signalBed),(SourceFile(file.path,2),'Synthetic.wav',MediaRole.narration)]){
   await expectLater(lib.quickPlaySourceReceipt(args.$1,args.$2,args.$3,inspect:inspect),throwsFormatException);
  }
  if(!Platform.isWindows){final link=await Link('${root.path}/link.audio').create(file.path);await expectLater(lib.quickPlaySourceReceipt(SourceFile(link.path,2),'Synthetic.wav',MediaRole.signalBed,inspect:inspect),throwsFormatException);}
  expect(await file.readAsBytes(),[4,2]);expect(await lib.list(),isEmpty);
 });
 test('existing ordinary picker roles unchanged; failed copy preserves source',()async{
  final old=await lib.quickPlayMacOSScopedFile(file,'Synthetic.wav',inspect:inspect);
  expect(old.favoriteRole(background:false),MediaRole.completeRecording);expect(old.favoriteRole(background:true),MediaRole.ambience);await old.close();
  await expectLater(lib.quickPlaySourceReceipt(SourceFile(file.path,2),'Synthetic.wav',MediaRole.signalBed,inspect:(_)async=>0),throwsFormatException);
  expect(await file.readAsBytes(),[4,2]);expect(await Directory('${root.path}/quick-play-intake').list().toList(),isEmpty);
 });
}
