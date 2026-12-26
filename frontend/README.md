# Study Notes: Flutter frontend

The web client for Study Notes. See the [main README](../README.md) for features, setup and deployment.

```bash
flutter pub get
flutter run -d chrome                          # expects the API on http://localhost:5000
flutter test
flutter build web --release                    # release builds call /api on the same origin
```

Layout:

- `lib/core`: API client, router (go_router) and formatting helpers
- `lib/state`: auth, notes store, settings and pure filtering logic
- `lib/theme`: aurora design tokens for dark, light, high-contrast and colour-vision palettes
- `lib/widgets`: glass panels, responsive shell, rich-text and attachment widgets
- `lib/screens`: one folder per area (auth, notes, subjects, shared, settings)
