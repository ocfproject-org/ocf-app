// SPDX-License-Identifier: Apache-2.0
import 'dart:math';

/// A device-local, user-written reality check. The identifier is random and
/// must not encode the content, even when passed in a notification intent.
final class CustomRealityCheck {
  CustomRealityCheck({
    required this.id,
    required String title,
    required String prompt,
  }) : title = title.trim(),
       prompt = prompt.trim() {
    if (!identifier.hasMatch(id) ||
        this.title.isEmpty ||
        this.title.length > titleLimit ||
        this.prompt.isEmpty ||
        this.prompt.length > promptLimit ||
        control.hasMatch(this.title) ||
        control.hasMatch(this.prompt)) {
      throw const FormatException(
        'Enter a short name and a one-line instruction for your check.',
      );
    }
  }

  factory CustomRealityCheck.create({
    required String title,
    required String prompt,
  }) {
    final rng = Random.secure();
    final id = List.generate(
      16,
      (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return CustomRealityCheck(id: 'custom_$id', title: title, prompt: prompt);
  }

  factory CustomRealityCheck.fromJson(Object? value) {
    if (value is! Map<String, Object?> ||
        value.length != 3 ||
        value['id'] is! String ||
        value['title'] is! String ||
        value['prompt'] is! String) {
      throw const FormatException('Invalid custom reality check.');
    }
    return CustomRealityCheck(
      id: value['id'] as String,
      title: value['title'] as String,
      prompt: value['prompt'] as String,
    );
  }

  static final identifier = RegExp(r'^custom_[0-9a-f]{32}$');
  static final control = RegExp(
    r'[\u0000-\u001f\u007f-\u009f\u2028\u2029\u202a-\u202e\u2066-\u2069]',
  );
  static const titleLimit = 50, promptLimit = 160, maxCount = 8;

  final String id, title, prompt;

  Map<String, String> toJson() => {'id': id, 'title': title, 'prompt': prompt};
}
