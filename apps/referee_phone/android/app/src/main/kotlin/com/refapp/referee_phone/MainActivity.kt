package com.refapp.referee_phone

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    @Suppress("DEPRECATION")
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "forref.mobile/account").setMethodCallHandler { call, result ->
            when (call.method) {
                "inspect" -> {
                    val info = packageManager.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
                    val declared = info.requestedPermissions.orEmpty().toSet()
                    fun permission(name: String): String = when {
                        name !in declared -> "not-requested"
                        checkSelfPermission(name) == PackageManager.PERMISSION_GRANTED -> "granted"
                        else -> "denied"
                    }
                    val nearby = listOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
                    val location = listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
                    result.success(mapOf(
                        "version" to info.versionName,
                        "build" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong(),
                        "nearby" to nearby.map(::permission),
                        "location" to location.map(::permission)
                    ))
                }
                "openSettings" -> {
                    try {
                        val target = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                        startActivity(target)
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        result.success(false)
                    }
                }
                "shareDiagnostics" -> {
                    val report = call.argument<String>("report")
                    if (report.isNullOrBlank() || report.length > 4000) {
                        result.success(false)
                    } else {
                        try {
                            val share = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, report)
                            }
                            startActivity(Intent.createChooser(share, null))
                            result.success(true)
                        } catch (_: ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
