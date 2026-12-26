/// Single import for Flutter's Material library.
///
/// Flutter 3.47+ marks `package:flutter/material.dart` as deprecated in favour
/// of `package:material_ui`. That package is a separate copy of the library
/// (its `ThemeData` is a different type), and our dependencies (flutter_quill,
/// go_router) still use `material.dart`, so mixing the two would break theming.
/// Re-exporting from one place keeps the deprecation notice in a single spot
/// until the ecosystem migrates.
library;

// ignore: deprecated_member_use
export 'package:flutter/material.dart';
