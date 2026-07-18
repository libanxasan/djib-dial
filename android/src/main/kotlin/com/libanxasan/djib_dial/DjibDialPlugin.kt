package com.libanxasan.djib_dial

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.telephony.SubscriptionManager
import android.telephony.TelephonyManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Single-response USSD requests (TelephonyManager, API 26+) and SIM card
 * listing. No accessibility-service check or settings redirection: the
 * TelephonyManager API does not need any of that.
 *
 * Registered through GeneratedPluginRegistrant, so it is also available in
 * background isolates (e.g. Workmanager tasks).
 */
class DjibDialPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "djib_dial")
        channel.setMethodCallHandler(this)
        context = binding.applicationContext
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "sendUssdRequest" -> sendUssdRequest(call, result)
            "dialUssd" -> dialUssd(call, result)
            "getSimCards" -> getSimCards(result)
            else -> result.notImplemented()
        }
    }

    /** Opens the system USSD dialog through the phone app: the interactive
     * session is then continued by hand by the user. */
    private fun dialUssd(call: MethodCall, result: MethodChannel.Result) {
        val ussdCode = call.argument<String>("ussdCode")
        if (ussdCode.isNullOrEmpty()) {
            result.error("INVALID_ARGUMENT", "Missing USSD code.", null)
            return
        }
        try {
            val encoded = ussdCode.replace("#", Uri.encode("#"))
            val intent = Intent(Intent.ACTION_CALL, Uri.parse("tel:$encoded"))
            intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
            context.startActivity(intent)
            result.success(null)
        } catch (e: SecurityException) {
            result.error("PERMISSION_DENIED", "CALL_PHONE permission required: ${e.message}", null)
        } catch (e: Exception) {
            result.error("DIAL_ERROR", "Unable to dial: ${e.message}", null)
        }
    }

    private fun sendUssdRequest(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.error(
                "UNSUPPORTED_API",
                "TelephonyManager.sendUssdRequest requires Android 8.0 (API 26).",
                null
            )
            return
        }

        val ussdCode = call.argument<String>("ussdCode")
        if (ussdCode.isNullOrEmpty()) {
            result.error("INVALID_ARGUMENT", "Missing USSD code.", null)
            return
        }
        val subscriptionId = call.argument<Int>("subscriptionId") ?: -1

        val base = context.getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
        val telephonyManager =
            if (subscriptionId != -1) base.createForSubscriptionId(subscriptionId) else base

        // TelephonyManager only invokes each callback once, but guard against
        // a double reply (which would crash the MethodChannel) out of caution.
        var replied = false
        val callback = object : TelephonyManager.UssdResponseCallback() {
            override fun onReceiveUssdResponse(
                telephonyManager: TelephonyManager,
                request: String,
                response: CharSequence
            ) {
                if (replied) return
                replied = true
                result.success(response.toString())
            }

            override fun onReceiveUssdResponseFailed(
                telephonyManager: TelephonyManager,
                request: String,
                failureCode: Int
            ) {
                if (replied) return
                replied = true
                val message = when (failureCode) {
                    TelephonyManager.USSD_RETURN_FAILURE ->
                        "USSD request rejected by the network (interactive response?)."
                    TelephonyManager.USSD_ERROR_SERVICE_UNAVAIL ->
                        "USSD service unavailable."
                    else -> "USSD failure (code $failureCode)."
                }
                result.error("USSD_FAILED", message, null)
            }
        }

        try {
            telephonyManager.sendUssdRequest(ussdCode, callback, Handler(Looper.getMainLooper()))
        } catch (e: SecurityException) {
            if (!replied) {
                replied = true
                result.error("PERMISSION_DENIED", "Phone permission denied: ${e.message}", null)
            }
        } catch (e: Exception) {
            if (!replied) {
                replied = true
                result.error("USSD_ERROR", "Unexpected error: ${e.message}", null)
            }
        }
    }

    private fun getSimCards(result: MethodChannel.Result) {
        try {
            val subscriptionManager =
                context.getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as SubscriptionManager
            val infos = subscriptionManager.activeSubscriptionInfoList ?: emptyList()
            result.success(infos.map { info ->
                mapOf(
                    "subscriptionId" to info.subscriptionId,
                    "slotIndex" to info.simSlotIndex,
                    "displayName" to info.displayName?.toString(),
                    "carrierName" to info.carrierName?.toString()
                )
            })
        } catch (e: SecurityException) {
            result.error("PERMISSION_DENIED", "Phone permission denied: ${e.message}", null)
        } catch (e: Exception) {
            result.error("SIM_ERROR", "Unable to read SIM cards: ${e.message}", null)
        }
    }
}
