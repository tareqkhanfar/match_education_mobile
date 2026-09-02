package com.matchsystems.match_education

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity لا FlutterActivity: قفل البصمة يعرض
// BiometricPrompt، وهو FragmentDialog يحتاج FragmentActivity مضيفاً. مع
// FlutterActivity يُبنى التطبيق ويعمل، ثم ينهار عند أول محاولة قفل.
class MainActivity : FlutterFragmentActivity()
