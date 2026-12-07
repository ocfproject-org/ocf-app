// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';
import 'app_localizations_en.dart';

/// The OCF app always installs its delegate. English also keeps embedded
/// screens and unit-test hosts usable when they intentionally use a bare app.
AppLocalizations ocfStrings(BuildContext context) =>
    AppLocalizations.of(context) ?? AppLocalizationsEn();
