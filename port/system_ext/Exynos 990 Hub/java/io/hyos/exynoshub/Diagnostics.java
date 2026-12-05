package io.hyos.exynoshub;

import android.content.Context;
import android.hardware.biometrics.BiometricManager;
import android.net.wifi.WifiInfo;
import android.net.wifi.WifiManager;
import android.nfc.NfcAdapter;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.telephony.TelephonyManager;
import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Locale;
import java.util.concurrent.TimeUnit;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

final class Diagnostics {
    enum Area {
        WIFI("Wi-Fi", "WifiClientModeImpl", "ClientModeImpl", "WifiMonitor", "wpa_supplicant", "wificond"),
        FINGERPRINT("Fingerprint", "FingerprintService", "BiometricService", "FingerprintManager", "FingerprintHal",
                "android.hardware.biometrics.fingerprint-service.samsung"),
        SIM("SIM 2", "RILJ", "UiccController", "UiccSlot", "SubscriptionManagerService", "IccCardProxy"),
        NFC("NFC", "NfcService", "NfcAdaptation", "NativeNfcManager", "StNfc"),
        FACE("Face unlock", "FaceService", "MiuiFaceManager", "AONFaceTee", "BiometricService");

        final String name;
        final String[] tags;
        Area(String name, String... tags) { this.name = name; this.tags = tags; }
    }

    private static final Pattern EPOCH = Pattern.compile("^\\s*(\\d{10})\\.(\\d{3,6})\\s");
    private static final Pattern NUMBER = Pattern.compile("(?:error|status_code|reason)[ =:(]+([0-9]{1,4})(?![0-9])");
    private static final Handler TIMEOUT = new Handler(Looper.getMainLooper());

    private Diagnostics() {}

    static String prop(String key) {
        Process child = null;
        try {
            child = new ProcessBuilder("/system/bin/getprop", key).start();
            if (!child.waitFor(2, TimeUnit.SECONDS) || child.exitValue() != 0) return "Unavailable";
            try (BufferedReader input = new BufferedReader(new InputStreamReader(child.getInputStream()))) {
                String value = input.readLine();
                return value == null || value.trim().isEmpty() ? "Unavailable" : value;
            }
        } catch (IOException e) {
            return "Unavailable";
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return "Unavailable";
        } finally {
            if (child != null) child.destroy();
        }
    }

    static String identity() {
        return "Model  " + prop("ro.hyos.model") + "\nTarget  " + prop("ro.hyos.device")
                + "\nHyOS990  " + prop("ro.hyos.version") + "\nSlot  " + prop("ro.boot.slot_suffix");
    }

    static String status(Context context, Area area) {
        try {
            switch (area) {
                case WIFI:
                    WifiManager wifi = context.getSystemService(WifiManager.class);
                    if (wifi == null || !wifi.isWifiEnabled()) return "Wi-Fi off or unavailable";
                    WifiInfo info = wifi.getConnectionInfo();
                    if (info == null || info.getNetworkId() == -1) return "Wi-Fi on · disconnected";
                    if (Build.VERSION.SDK_INT < 31) return "Wi-Fi connected";
                    switch (info.getCurrentSecurityType()) {
                        case WifiInfo.SECURITY_TYPE_OPEN: return "Wi-Fi connected · open";
                        case WifiInfo.SECURITY_TYPE_PSK: return "Wi-Fi connected · WPA2-PSK";
                        case WifiInfo.SECURITY_TYPE_SAE: return "Wi-Fi connected · WPA3-SAE";
                        default: return "Wi-Fi connected · security type " + info.getCurrentSecurityType();
                    }
                case FINGERPRINT:
                    BiometricManager bio = context.getSystemService(BiometricManager.class);
                    if (bio == null) return "Biometrics service unavailable";
                    switch (bio.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG)) {
                        case BiometricManager.BIOMETRIC_SUCCESS: return "Strong biometrics available";
                        case BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED: return "No strong biometric enrolled";
                        case BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE: return "Strong biometric hardware unavailable";
                        default: return "Strong biometrics temporarily unavailable";
                    }
                case SIM:
                    TelephonyManager phone = context.getSystemService(TelephonyManager.class);
                    if (phone == null) return "Telephony unavailable";
                    return "SIM 1  " + simState(phone.getSimState(0)) + "\nSIM 2  " + simState(phone.getSimState(1));
                case NFC:
                    NfcAdapter nfc = NfcAdapter.getDefaultAdapter(context);
                    if (nfc == null) return "NFC service unavailable";
                    return nfc.isEnabled() ? "NFC enabled" : "NFC disabled";
                case FACE:
                    return "Capture logs while trying to add or use a face in Settings.";
            }
        } catch (RuntimeException e) {
            return "Status unavailable";
        }
        throw new IllegalArgumentException("Unknown diagnostic area");
    }

    private static String simState(int state) {
        switch (state) {
            case TelephonyManager.SIM_STATE_ABSENT: return "Absent";
            case TelephonyManager.SIM_STATE_READY: return "Ready";
            case TelephonyManager.SIM_STATE_PIN_REQUIRED: return "PIN required";
            case TelephonyManager.SIM_STATE_PUK_REQUIRED: return "PUK required";
            case TelephonyManager.SIM_STATE_CARD_IO_ERROR: return "Card I/O error";
            case TelephonyManager.SIM_STATE_NOT_READY: return "Not ready";
            default: return "State " + state;
        }
    }

    static String report(Context ctx, Area area, long since, long startedElapsed) {
        StringBuilder text = new StringBuilder(identity()).append("\n\n").append(area.name)
                .append(" test · ").append(Math.max(0, (SystemClock.elapsedRealtime() - startedElapsed) / 1000))
                .append(" s\n").append(status(ctx, area)).append("\n\n");
        ArrayList<String> args = new ArrayList<>();
        java.util.Collections.addAll(args, "/system/bin/logcat", "-b", "main", "-b", "system");
        if (area == Area.SIM) java.util.Collections.addAll(args, "-b", "radio");
        java.util.Collections.addAll(args, "-d", "-v", "epoch", "-t", "1600", "-s");
        for (String tag : area.tags) args.add(tag + ":V");
        Process child;
        try {
            child = new ProcessBuilder(args).redirectErrorStream(true).start();
        } catch (IOException e) {
            return text.append("Android log capture was unavailable.\n").toString();
        }
        Runnable stop = child::destroy;
        TIMEOUT.postDelayed(stop, 5000);
        int matched = 0;
        try (BufferedReader lines = new BufferedReader(new InputStreamReader(child.getInputStream(), StandardCharsets.UTF_8))) {
            String line;
            while (matched < 80 && (line = lines.readLine()) != null) {
                Matcher epoch = EPOCH.matcher(line);
                if (!epoch.find()) continue;
                long when = Long.parseLong(epoch.group(1)) * 1000 + Integer.parseInt(epoch.group(2).substring(0, 3));
                if (when < since) continue;
                String event = describe(area, line);
                if (event == null) continue;
                text.append('+').append((when - since) / 1000).append(" s · ").append(event).append('\n');
                matched++;
            }
        } catch (IOException e) {
            text.append("Log capture ended early.\n");
        } finally {
            TIMEOUT.removeCallbacks(stop);
            child.destroy();
        }
        if (matched == 0) text.append("No matching events were available for this attempt.\n");
        return text.toString();
    }

    // Exports only fixed event labels and short status codes. Raw lines can contain device identifiers.
    private static String describe(Area area, String line) {
        String normalized = line.toLowerCase(Locale.ROOT);
        switch (area) {
            case WIFI:
                if (normalized.contains("assoc-reject") || normalized.contains("assoc_reject")) return "Association rejected" + code(normalized);
                if (normalized.contains("auth-reject") || normalized.contains("authentication fail")) return "Authentication failed" + code(normalized);
                if (normalized.contains("auth timeout")) return "Authentication timed out";
                if (normalized.contains("key_mgmt sae+psk")) return "SAE/PSK firmware transition selected";
                if (normalized.contains("ctrl-event-connected")) return "Supplicant connected";
                break;
            case FINGERPRINT:
                if (normalized.contains("legacy: error") || normalized.contains("onerror")) return "Biometric service error" + code(normalized);
                if (normalized.contains("force_calibrate") || normalized.contains("cbge")) return "Calibration event";
                if (normalized.contains("generatechallenge")) return "Enrollment challenge requested";
                if (normalized.contains("enrolling") || normalized.contains("onprogress")) return "Enrollment progress";
                break;
            case SIM:
                if (normalized.contains("cardstate_absent") || normalized.contains("sim_state_absent")) return "SIM absent event";
                if (normalized.contains("cardstate_present") || normalized.contains("sim_state_ready")) return "SIM present event";
                if (normalized.contains("getsimstatus") || normalized.contains("geticccardstatus")) return "Modem queried SIM state";
                if (normalized.contains("radio_not_available")) return "Radio service unavailable";
                break;
            case NFC:
                if (normalized.contains("tag discovered")) return "NFC tag discovered";
                if (normalized.contains("failed") || normalized.contains("not found")) return "NFC service error" + code(normalized);
                break;
            case FACE:
                if (normalized.contains("service init failed")) return "Face service could not initialize";
                if (normalized.contains("onerror")) return "Face service error" + code(normalized);
                if (normalized.contains("enroll") && normalized.contains("fail")) return "Face enrollment failed" + code(normalized);
                break;
        }
        return null;
    }

    private static String code(String line) {
        Matcher code = NUMBER.matcher(line);
        return code.find() ? " · code " + code.group(1) : "";
    }
}
