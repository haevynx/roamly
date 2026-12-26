import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env_config.dart';

final envConfigProvider = Provider<EnvConfig>((ref) => EnvConfig.dev);

final appLocaleProvider = StateProvider<Locale>((ref) => const Locale('vi'));

final appThemeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
