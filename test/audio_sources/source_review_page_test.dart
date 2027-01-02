// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/link_review.dart';
import 'package:ocf_preview/audio_sources/provider.dart';
import 'package:ocf_preview/audio_sources/source_review_page.dart';
import 'package:ocf_preview/audio_sources/source_privacy_copy.dart';

class FixtureProvider implements SourceProvider {
  @override String get providerId=>'fixture';
  @override bool get available=>true;
  @override SourceAccessRequirement? recognize(Uri link) => link.host!='fixture.invalid'?null:
      link.fragment=='password'?SourceAccessRequirement.password:
      link.fragment.isEmpty?SourceAccessRequirement.separateKey:SourceAccessRequirement.embeddedKey;
  @override Future<SourceConnection> open(SourceLinkReview r,SourceAccessInput a) async => throw StateError('Review must not open directly');
}
void main(){
  testWidgets('paste is local; browse explicit and saves selected rows only',(tester) async {
    final browsed=<ReviewedSourceAccess>[]; final saved=<ReviewedSourceAccess>[];
    await tester.pumpWidget(MaterialApp(home:SourceReviewPage(registry:SourceProviderRegistry([FixtureProvider()]),
      onBrowse:(r)async{browsed.add(r);},onSave:(r)async{saved.addAll(r);})));
    expect(find.text(sourcePrivacyNotice('en')),findsOneWidget);expect(browsed,isEmpty);
    await tester.enterText(find.byType(TextField).first,'First\nhttps://fixture.invalid/a#key\nSecond\nhttps://fixture.invalid/b#password');
    await tester.tap(find.text('Review links'));await tester.pumpAndSettle();
    expect(browsed,isEmpty);expect(saved,isEmpty);
    expect(find.text('First'),findsOneWidget);expect(find.text('Second'),findsOneWidget);
    await tester.ensureVisible(find.text('Browse once').first);await tester.tap(find.text('Browse once').first);await tester.pumpAndSettle();
    expect(browsed.single.review.label,'First');
    await tester.ensureVisible(find.text('Browse once').last);await tester.tap(find.text('Browse once').last);await tester.pumpAndSettle();
    expect(browsed.length,1);expect(find.text('Provide the required access value.'),findsOneWidget);
    final access=find.widgetWithText(TextField,'Share password');await tester.ensureVisible(access);await tester.enterText(access,'synthetic-password');
    final inputs=tester.widgetList<TextField>(find.byType(TextField));expect(inputs.where((x)=>x.obscureText).length,1);
    await tester.ensureVisible(find.byType(CheckboxListTile).first);await tester.tap(find.byType(CheckboxListTile).first);await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save selected sources'));await tester.tap(find.text('Save selected sources'));await tester.pumpAndSettle();
    expect(saved.single.review.label,'Second');expect(saved.single.access.password,'synthetic-password');
  });
  testWidgets('failed callback does not clear selection or expose error details',(tester)async{
    await tester.pumpWidget(MaterialApp(home:SourceReviewPage(registry:SourceProviderRegistry([FixtureProvider()]),
      onBrowse:(_)async{throw StateError('synthetic-secret');},onSave:(_)async{})));
    await tester.enterText(find.byType(TextField).first,'Test\nhttps://fixture.invalid/a#key');
    await tester.tap(find.text('Review links'));await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Browse once'));await tester.tap(find.text('Browse once'));await tester.pumpAndSettle();
    expect(find.textContaining('synthetic-secret'),findsNothing);expect(find.text('Test'),findsOneWidget);
    expect(find.text('Could not complete the action. Check access and try again.'),findsOneWidget);
  });
}
