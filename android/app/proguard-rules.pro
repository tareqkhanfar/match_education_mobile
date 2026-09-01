# Flutter يتولّى شيفرته بنفسه؛ هذه القواعد لمكتبات المنصّة التي نستخدمها.

# flutter_secure_storage يعتمد على Keystore عبر الانعكاس.
-keep class androidx.security.crypto.** { *; }

# image_picker يمرّ عبر FileProvider.
-keep class androidx.core.content.FileProvider { *; }

# أبقِ أسماء الاستثناءات مفهومة في تقارير الأعطال.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
