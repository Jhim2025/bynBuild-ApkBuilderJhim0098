// قوالب سير العمل التي تُضاف تلقائيًا إلى كل مشروع قبل رفعه.
// كُتبت كنصوص خام حتى لا تُفسَّر تعابير GitHub داخل Dart.

String workflowFor(String type) => type == 'flutter' ? flutterWorkflow : gradleWorkflow;

const String flutterWorkflow = r'''
name: apkbuilder
on:
  push:
    branches: ['apkb-*']
  workflow_dispatch:
permissions:
  contents: read
jobs:
  build:
    runs-on: ubuntu-latest
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          flutter-version: '3.24.5'
          cache: true
      - name: Prepare Android platform
        run: |
          NAME=$(grep -m1 '^name:' pubspec.yaml | sed 's/^name:[[:space:]]*//' | tr -d '\r ')
          if [ ! -d android ]; then
            flutter create --platforms=android --project-name "$NAME" --org com.apkbuilder .
          fi
      - name: Raise compileSdk for plugins
        run: |
          for f in android/app/build.gradle android/app/build.gradle.kts; do
            [ -f "$f" ] || continue
            sed -i -E 's/compileSdk(Version)?( =)? *flutter\.compileSdkVersion/compileSdk = 36/' "$f"
            echo "patched $f"; grep -n "compileSdk" "$f" || true
          done
      - name: Ensure INTERNET permission
        run: |
          M=android/app/src/main/AndroidManifest.xml
          if ! grep -q 'android.permission.INTERNET' "$M"; then
            sed -i 's#<manifest xmlns:android="http://schemas.android.com/apk/res/android">#&\n    <uses-permission android:name="android.permission.INTERNET" />#' "$M"
          fi
      - name: Disable lintVital (plugin lint crash)
        run: |
          if [ -f android/build.gradle.kts ]; then
            printf '\nsubprojects {\n    tasks.matching { it.name.contains("lintVital") }.configureEach {\n        enabled = false\n    }\n}\n' >> android/build.gradle.kts
          elif [ -f android/build.gradle ]; then
            printf "\nsubprojects {\n    tasks.matching { it.name.contains('lintVital') }.configureEach {\n        enabled = false\n    }\n}\n" >> android/build.gradle
          fi
          echo "lintVital disabled"
      - name: Get dependencies
        run: flutter pub get
      - name: Build APK
        run: flutter build apk --release
      - name: Collect APK
        run: |
          mkdir -p out
          find . -name '*.apk' -path '*/outputs/*' -exec cp {} out/ \;
          ls -la out
      - uses: actions/upload-artifact@v4
        with:
          name: apk
          path: out/*.apk
          if-no-files-found: error
''';

const String gradleWorkflow = r'''
name: apkbuilder
on:
  push:
    branches: ['apkb-*']
  workflow_dispatch:
permissions:
  contents: read
jobs:
  build:
    runs-on: ubuntu-latest
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
      - uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: '8.7'
      - name: Build debug APK
        run: gradle assembleDebug --no-daemon
      - name: Collect APK
        run: |
          mkdir -p out
          find . -name '*.apk' -path '*/outputs/*' -exec cp {} out/ \;
          ls -la out
      - uses: actions/upload-artifact@v4
        with:
          name: apk
          path: out/*.apk
          if-no-files-found: error
''';
