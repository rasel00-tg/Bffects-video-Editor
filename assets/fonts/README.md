# Fonts

Place the `Li Alinur Tatsama` TrueType font files here to enable crisp Bengali
numeral and conjunct rendering across the app:

- `assets/fonts/LiAlinurTatsama-Regular.ttf`
- `assets/fonts/LiAlinurTatsama-Bold.ttf`

Then uncomment the `fonts:` block in `pubspec.yaml`. `AppTypography.bengaliFontFamily`
(`LiAlinurTatsama`) is already wired into `TextTheme.fontFamilyFallback` everywhere.
