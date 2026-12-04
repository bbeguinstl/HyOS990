package io.hyos.exynoshub;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.os.SystemClock;
import android.provider.Settings;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

public final class HubActivity extends Activity {
    private static final int PICK_FONT = 401;
    private static final int CANVAS = Color.rgb(14, 22, 29);
    private static final int CARD = Color.rgb(25, 39, 50);
    private static final int TEXT = Color.rgb(239, 246, 249);
    private static final int MUTED = Color.rgb(173, 192, 204);
    private static final int ACCENT = Color.rgb(126, 231, 209);

    private final ExecutorService background = Executors.newSingleThreadExecutor();
    private LinearLayout screen;
    private boolean busy;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().setStatusBarColor(CANVAS);
        getWindow().setNavigationBarColor(CANVAS);
        home();
    }

    @Override protected void onDestroy() {
        background.shutdownNow();
        super.onDestroy();
    }

    private void page(String title, boolean back) {
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(CANVAS);
        scroll.setFillViewport(true);
        screen = new LinearLayout(this);
        screen.setOrientation(LinearLayout.VERTICAL);
        screen.setPadding(dp(22), dp(12), dp(22), dp(28));
        if (back) {
            TextView up = text("‹  Exynos 990 Hub", 16, ACCENT, true);
            up.setPadding(0, dp(12), 0, dp(12));
            up.setOnClickListener(view -> home());
            screen.addView(up);
        }
        TextView heading = text(title, 32, TEXT, true);
        heading.setPadding(0, dp(18), 0, dp(14));
        heading.setAccessibilityHeading(true);
        screen.addView(heading);
        scroll.addView(screen);
        setContentView(scroll);
    }

    private void home() {
        page("Exynos 990 Hub", false);
        section("DIAGNOSTICS");
        for (Diagnostics.Area area : Diagnostics.Area.values()) {
            row(area.name, Diagnostics.status(this, area), () -> capture(area));
        }
        section("PORT TOOLS");
        row("Boot history", "Recent Android boot events and kernel uptime", this::bootHistory);
        row("Update channel", "ROM version, device and installer slot", this::updateChannel);
        section("CUSTOMIZATION");
        row("System font", "Import a TrueType or OpenType font", this::fonts);
        row("HyperCeiler", "Appearance and behavior", () -> openComponent("com.sevtinge.hyperceiler", "com.sevtinge.hyperceiler.ui.SplashActivity"));
        row("HyperLight", "Glass and lighting effects", () -> openComponent("com.kiminonawa.HyperLight", "com.kiminonawa.HyperLight.MainActivity"));
        row("Fingerprint Catalogue", "Fingerprint icons and animations", () -> launch("com.custombeta.fingerprintcataloge"));
        String launcherTools = "com.miui.home.kashi.ext";
        if (getPackageManager().getLaunchIntentForPackage(launcherTools) != null) {
            row("Rust Launcher", "Launcher appearance and behavior", () -> launch(launcherTools));
        }
        row("Customization status", "LSPosed setup and runtime state", this::customizationStatus);
    }

    private void capture(Diagnostics.Area area) {
        SharedPreferences capture = getSharedPreferences("capture", MODE_PRIVATE);
        long started = capture.getLong("elapsed", 0);
        boolean running = area.name().equals(capture.getString("area", "")) && started > 0
                && started <= SystemClock.elapsedRealtime();
        page(area.name, true);
        note(Diagnostics.status(this, area));
        if (!running) {
            note("Start the test, reproduce the issue in Settings, then return here to preview the results.");
            row("Start test", null, () -> {
                capture.edit().putString("area", area.name()).putLong("elapsed", SystemClock.elapsedRealtime())
                        .putLong("wall", System.currentTimeMillis()).apply();
                capture(area);
            });
        } else {
            row("Open system settings", null, () -> openSettings(area));
            row("Finish and preview", null, () -> finishCapture(area, started, capture.getLong("wall", 0)));
            row("Discard test", null, () -> { capture.edit().clear().apply(); capture(area); });
        }
    }

    private void openSettings(Diagnostics.Area area) {
        switch (area) {
            case WIFI: startActivity(new Intent(Settings.ACTION_WIFI_SETTINGS)); break;
            case FINGERPRINT:
                try { startActivity(new Intent(Settings.ACTION_BIOMETRIC_ENROLL)); }
                catch (RuntimeException e) { startActivity(new Intent(Settings.ACTION_SECURITY_SETTINGS)); }
                break;
            case SIM: startActivity(new Intent(Settings.ACTION_WIRELESS_SETTINGS)); break;
        }
    }

    private void finishCapture(Diagnostics.Area area, long elapsed, long wall) {
        if (busy) return;
        busy = true;
        page("Report preview", true);
        note("Collecting events…");
        background.execute(() -> {
            String report = Diagnostics.report(this, area, wall, elapsed);
            runOnUiThread(() -> {
                busy = false;
                if (isFinishing() || isDestroyed()) return;
                getSharedPreferences("capture", MODE_PRIVATE).edit().clear().apply();
                page("Report preview", true);
                note(report);
                row("Share ZIP", null, () -> share(report));
            });
        });
    }

    private void share(String report) {
        try {
            File temporary = File.createTempFile("diagnostics-", ".zip", getCacheDir());
            try {
                try (ZipOutputStream zip = new ZipOutputStream(new FileOutputStream(temporary))) {
                    zip.putNextEntry(new ZipEntry("diagnostics.txt"));
                    zip.write(report.getBytes(StandardCharsets.UTF_8));
                    zip.closeEntry();
                }
                File output = new File(getCacheDir(), "diagnostics.zip");
                Files.move(temporary.toPath(), output.toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
            } finally {
                temporary.delete();
            }
            Intent share = new Intent(Intent.ACTION_SEND).setType("application/zip")
                    .putExtra(Intent.EXTRA_STREAM, ReportProvider.URI).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            share.setClipData(ClipData.newUri(getContentResolver(), "Exynos 990 diagnostics", ReportProvider.URI));
            startActivity(Intent.createChooser(share, "Share diagnostics"));
        } catch (IOException e) {
            Toast.makeText(this, "The diagnostic ZIP could not be written.", Toast.LENGTH_LONG).show();
        }
    }

    private void bootHistory() {
        page("Boot history", true);
        String history = getSharedPreferences("boot_history", MODE_PRIVATE).getString("entries", "");
        note(history.isEmpty() ? "The next Android boot will be recorded here." : history);
    }

    private void fonts() {
        page("System font", true);
        File font = FontModule.selected(this);
        if (font.isFile()) {
            TextView sample = note("The quick brown fox jumps over the lazy dog.\n0123456789 · Áéçõ");
            sample.setTextSize(24);
            try {
                Typeface selected = new Typeface.Builder(font).build();
                if (selected != null) sample.setTypeface(selected);
            } catch (RuntimeException e) {
                sample.setText("Preview unavailable. Choose another font.");
            }
            row("Apply font", "Changes take effect after restarting", () -> confirmFont(false));
        }
        row("Choose .ttf or .otf", null, () -> {
            Intent pick = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");
            pick.putExtra(Intent.EXTRA_MIME_TYPES, new String[]{"font/ttf", "font/otf", "application/font-sfnt", "application/octet-stream"});
            startActivityForResult(pick, PICK_FONT);
        });
        row("Restore system font", null, () -> confirmFont(true));
    }

    @Override protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request != PICK_FONT || result != RESULT_OK || data == null || data.getData() == null || busy) return;
        busy = true;
        background.execute(() -> {
            String error = null;
            try { FontModule.importFont(this, data.getData()); }
            catch (IOException | RuntimeException e) { error = e instanceof IOException ? e.getMessage() : "Android could not load this font."; }
            final String message = error;
            runOnUiThread(() -> {
                busy = false;
                if (isFinishing() || isDestroyed()) return;
                fonts();
                if (message != null) Toast.makeText(this, message, Toast.LENGTH_LONG).show();
            });
        });
    }

    private void confirmFont(boolean restore) {
        new AlertDialog.Builder(this).setTitle(restore ? "Restore system font" : "Apply system font")
                .setMessage("KernelSU may ask you to approve root access. The change takes effect after restarting.")
                .setNegativeButton("Cancel", null)
                .setPositiveButton(restore ? "Restore" : "Apply", (dialog, which) -> changeFont(restore)).show();
    }

    private void changeFont(boolean restore) {
        if (busy) return;
        busy = true;
        background.execute(() -> {
            String result;
            try {
                if (restore) FontModule.restore(this); else FontModule.apply(this);
                result = "Font change queued. Restart the phone to apply it.";
            } catch (IOException e) {
                result = e.getMessage();
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                result = "The font change was interrupted.";
            }
            final String message = result;
            runOnUiThread(() -> {
                busy = false;
                if (!isFinishing() && !isDestroyed()) Toast.makeText(this, message, Toast.LENGTH_LONG).show();
            });
        });
    }

    private void updateChannel() {
        page("Update channel", true);
        TextView info = note("Reading device information…");
        background.execute(() -> {
            String value = Diagnostics.identity() + "\n\n" + Diagnostics.prop("ro.hyos.ota.manifest");
            runOnUiThread(() -> info.setText(value));
        });
        row("Open system updater", null, () -> launch("com.android.updater"));
    }

    private void customizationStatus() {
        page("Customization status", true);
        TextView info = note("Reading the runtime status…");
        row("Open KernelSU Next", null, () -> launch("com.rifsxd.ksunext"));
        background.execute(() -> {
            String state = Diagnostics.prop("sys.hyos.customization");
            String value;
            switch (state) {
                case "ready": value = "LSPosed is ready and the initial app scopes are configured."; break;
                case "reboot_required": value = "Runtime staged. Restart the phone once to start LSPosed."; break;
                case "existing_runtime": value = "An existing customization runtime was detected. Its settings were kept."; break;
                case "disabled": value = "The managed LSPosed runtime is disabled."; break;
                case "failed": value = "Runtime setup reported an error. A diagnostic report can help identify the cause."; break;
                default: value = "Runtime status is unavailable.";
            }
            runOnUiThread(() -> info.setText(value));
        });
    }

    private void launch(String pkg) {
        Intent app = getPackageManager().getLaunchIntentForPackage(pkg);
        if (app == null) {
            Toast.makeText(this, "This app is unavailable.", Toast.LENGTH_SHORT).show();
            return;
        }
        try { startActivity(app); }
        catch (RuntimeException e) { Toast.makeText(this, "This app could not be opened.", Toast.LENGTH_SHORT).show(); }
    }

    private void openComponent(String pkg, String activity) {
        try { startActivity(new Intent(Intent.ACTION_MAIN).setClassName(pkg, activity)); }
        catch (RuntimeException e) { launch(pkg); }
    }

    private void section(String heading) {
        TextView view = text(heading, 13, ACCENT, true);
        view.setPadding(0, dp(18), 0, dp(8));
        view.setAccessibilityHeading(true);
        screen.addView(view);
    }

    private TextView note(String message) {
        TextView view = text(message, 15, MUTED, false);
        view.setPadding(0, dp(8), 0, dp(12));
        screen.addView(view);
        return view;
    }

    private void row(String title, String subtitle, Runnable action) {
        LinearLayout entry = new LinearLayout(this);
        entry.setOrientation(LinearLayout.HORIZONTAL);
        entry.setGravity(Gravity.CENTER_VERTICAL);
        entry.setPadding(dp(15), dp(13), dp(15), dp(13));
        GradientDrawable background = new GradientDrawable();
        background.setColor(CARD);
        background.setCornerRadius(dp(14));
        entry.setBackground(background);
        LinearLayout labels = new LinearLayout(this);
        labels.setOrientation(LinearLayout.VERTICAL);
        labels.addView(text(title, 17, TEXT, true));
        if (subtitle != null) labels.addView(text(subtitle, 14, MUTED, false));
        entry.addView(labels, new LinearLayout.LayoutParams(0, -2, 1));
        entry.addView(text("›", 25, ACCENT, false));
        entry.setFocusable(true);
        entry.setOnClickListener((View view) -> action.run());
        LinearLayout.LayoutParams layout = new LinearLayout.LayoutParams(-1, -2);
        layout.bottomMargin = dp(7);
        screen.addView(entry, layout);
    }

    private TextView text(String value, int size, int color, boolean bold) {
        TextView view = new TextView(this);
        view.setText(value);
        view.setTextSize(size);
        view.setTextColor(color);
        if (bold) view.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        return view;
    }

    private int dp(int value) { return Math.round(value * getResources().getDisplayMetrics().density); }
}
