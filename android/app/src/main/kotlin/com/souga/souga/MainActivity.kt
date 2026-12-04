package com.souga.souga

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * MainActivity
 *
 * ✅ تمت إضافة دعم Deep Link يدوي (بدون أي حزمة خارجية):
 *   - عند فتح التطبيق من رابط مثل souga://product/PRODUCT_ID (حالة Cold Start):
 *     نحفظ الرابط في pendingLink وننتظر أن يطلبه Flutter عبر getInitialLink.
 *   - عند النقر على الرابط والتطبيق يعمل بالفعل بالخلفية (onNewIntent):
 *     نُرسل الرابط فوراً لـ Flutter عبر onNewLink.
 *
 * لا حاجة لتعديل AndroidManifest.xml لأنه يحتوي بالفعل على:
 *   <data android:scheme="souga"/>  وعلى launchMode="singleTop"
 * مما يضمن استدعاء onNewIntent بدل إعادة إنشاء الـ Activity.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "souga/deeplink"
    private var methodChannel: MethodChannel? = null

    // رابط بانتظار أن يطلبه Flutter (حالة Cold Start فقط)
    private var pendingLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannels()
    }

    /**
     * قنوات الإشعارات (أندرويد 8+). يجب أن تكون موجودة قبل وصول أول إشعار وإلا
     * يضعه النظام في قناة احتياطية بأهمية عادية (بلا انبثاق فوق الشاشة).
     *  - souga_high: عام (منتجات/طلبات) — أهمية عالية.
     *  - souga_chat: رسائل المحادثات — أهمية عالية (انبثاق + صوت + اهتزاز)، ويمكن
     *    للمستخدم ضبطها وحدها من إعدادات النظام.
     */
    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(NotificationManager::class.java) ?: return
        val sound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        fun make(id: String, name: String, desc: String) {
            val ch = NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH)
            ch.description = desc
            ch.enableVibration(true)
            ch.setSound(sound, attrs)
            ch.lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
            nm.createNotificationChannel(ch)
        }
        make("souga_high", "إشعارات سوجا", "المنتجات الجديدة وتحديثات الطلبات")
        make("souga_chat", "رسائل المحادثات", "رسائل جديدة من البائعين والمشترين")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)

        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialLink" -> {
                    // Flutter يطلب الرابط الابتدائي مرة واحدة عند الإقلاع
                    result.success(pendingLink)
                    pendingLink = null
                }
                else -> result.notImplemented()
            }
        }

        // حالة Cold Start: التقاط الرابط الذي فتح التطبيق لأول مرة
        val startupLink = intent?.data?.toString()
        if (!startupLink.isNullOrEmpty()) {
            pendingLink = startupLink
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        val link = intent.data?.toString()
        if (link.isNullOrEmpty()) return

        val channel = methodChannel
        if (channel != null) {
            // التطبيق يعمل بالفعل — أرسل الرابط مباشرة لـ Flutter
            channel.invokeMethod("onNewLink", link)
        } else {
            // احتياطي نادر: القناة غير جاهزة بعد
            pendingLink = link
        }
    }
}
