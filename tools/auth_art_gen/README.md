# مولّد زخارف شاشات الدخول (Souga)
`gen.py` يولّد SVG (header/footer/bag/cart/underline لكل ثيم) و`render.py` يحوّلها PNG عبر Playwright،
ثم تُحوَّل إلى WebP في `assets/images/auth/`. اللوحات (DARK/LIGHT) أعلى `gen.py` — اللوحة الفاتحة مقفلة حسب جدول الألوان المعتمد.
ملاحظة: الشعار `auth_logo.webp` مُعالَج يدوياً (إزالة خلفية app_icon.png) وليس ناتج هذه الأداة.
