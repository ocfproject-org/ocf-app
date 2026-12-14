// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

/// Emphasizes the cue without changing the surrounding typography or locale.
TextStyle functionCueStyle(BuildContext context, [TextStyle? base]) =>
    (base ?? const TextStyle()).copyWith(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w600,
    );
