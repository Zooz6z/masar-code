# مسار كود — Masar Code (Flutter + Liquid Glass)

تطبيق أندرويد (Flutter) لتعلّم البرمجة ومسارات المسابقات (**ECPC / ACPC / ICPC**) و 9 لغات وتقنيات (**C++, C, Java, C#, Python, HTML, CSS, JavaScript, React**) بواجهة **Optical Liquid Glass** حقيقية، ومدرب **AI** يتكيّف مع المسار النشط، و**إشعارات ذكية** تدعم وضع الامتحانات.

## خطوات بناء الـ APK على GitHub Actions (بدون لابتوب تقيل)
1. فك الضغط عن الملف `masar_code_app.zip` وارفع محتويات مجلد `masar_code` إلى Repository جديد على **GitHub**.
2. ادخل على تبويب **Actions** وشغّل Workflow باسم **Build Masar Code Android APK (CI Build Guard)** (أو هيشتغل أوتوماتيك أول ما ترفع على `main`).
3. الـ Workflow مصمّم بنظام **Non-Stopping CI Build Guard**:
   - مثبّت على **Flutter 3.47.0** و **JDK 17** مع `actions/checkout@v6`, `actions/setup-java@v5`, `subosito/flutter-action@v2`, `actions/upload-artifact@v6`.
   - يولّد ملفات `gradle-wrapper` أوتوماتيك لو ناقصة، ويدعم `coreLibraryDesugaring` المطلوب لمكتبة الإشعارات.
   - لو حصل أي خطأ في أي خطوة، بيكمّل كل الخطوات ويطبع كل الأخطاء مجمّعة في **Consolidated Summary** ويرفع مجلد `ci_logs/`.
4. بعد انتهاء البناء، نزّل ملف الـ APK من **Artifacts -> `masar-code-android-apk`**.

## خطوات البناء محليًا (اختياري)
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
