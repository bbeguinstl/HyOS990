package io.hyos.exynoshub;

import android.content.Context;
import android.graphics.Typeface;
import android.net.Uri;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.RandomAccessFile;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.concurrent.TimeUnit;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

final class FontModule {
    private static final int MAX_BYTES = 16 * 1024 * 1024;
    private static final String ID = "hyos-system-font";
    private static final String[] TARGETS = {
        "system/fonts/MiSansVF_Overlay.ttf",
        "system/fonts/MiSansLatinVF.ttf",
        "system/product/fonts/MiSansLatinVF.ttf"
    };

    private FontModule() {}

    static File selected(Context context) { return new File(context.getFilesDir(), "system-font.sfnt"); }

    static void importFont(Context context, Uri source) throws IOException {
        File temporary = File.createTempFile("font-", ".sfnt", context.getFilesDir());
        try {
            try (InputStream input = context.getContentResolver().openInputStream(source);
                 FileOutputStream output = new FileOutputStream(temporary)) {
                if (input == null) throw new IOException("The file could not be opened.");
                byte[] buffer = new byte[16384];
                int size = 0;
                for (int count; (count = input.read(buffer)) != -1; ) {
                    size += count;
                    if (size > MAX_BYTES) throw new IOException("Choose a font under 16 MB.");
                    output.write(buffer, 0, count);
                }
            }
            validate(temporary);
            Files.move(temporary.toPath(), selected(context).toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
        } finally {
            temporary.delete();
        }
    }

    private static void validate(File file) throws IOException {
        try (RandomAccessFile font = new RandomAccessFile(file, "r")) {
            if (font.length() < 12 || font.length() > MAX_BYTES) throw new IOException("Invalid font size.");
            int magic = font.readInt();
            if (magic != 0x00010000 && magic != 0x4f54544f) throw new IOException("Choose a TrueType (.ttf) or OpenType (.otf) font.");
            int tables = font.readUnsignedShort();
            if (tables == 0 || tables > 256 || 12L + 16L * tables > font.length()) throw new IOException("Invalid font table directory.");
            font.seek(12);
            boolean cmap = false;
            for (int i = 0; i < tables; i++) {
                int tag = font.readInt();
                font.readInt();
                long offset = Integer.toUnsignedLong(font.readInt());
                long size = Integer.toUnsignedLong(font.readInt());
                if (offset > font.length() || size > font.length() - offset) throw new IOException("A font table extends beyond the file.");
                cmap |= tag == 0x636d6170 && size > 0;
            }
            if (!cmap) throw new IOException("The font has no character map.");
        }
        if (new Typeface.Builder(file).build() == null) throw new IOException("Android could not load this font.");
    }

    static void apply(Context context) throws IOException, InterruptedException {
        File font = selected(context);
        validate(font);
        File module = File.createTempFile("hyos-system-font-", ".zip", context.getCacheDir());
        try {
            try (ZipOutputStream archive = new ZipOutputStream(new FileOutputStream(module))) {
                archive.putNextEntry(new ZipEntry("module.prop"));
                archive.write(("id=" + ID + "\nname=Exynos 990 Hub system font\nversion=1\nversionCode=1\n"
                        + "author=HyOS990 Unofficial\ndescription=User-selected system typeface\n").getBytes(StandardCharsets.UTF_8));
                archive.closeEntry();
                for (String path : TARGETS) {
                    archive.putNextEntry(new ZipEntry(path));
                    Files.copy(font.toPath(), archive);
                    archive.closeEntry();
                }
            }
            root(context, "/data/adb/ksud module install " + quote(module.getAbsolutePath()));
        } finally {
            module.delete();
        }
    }

    static void restore(Context context) throws IOException, InterruptedException {
        root(context, "/data/adb/ksud module uninstall " + ID);
    }

    private static String quote(String path) { return "'" + path.replace("'", "'\\''") + "'"; }

    private static void root(Context context, String command) throws IOException, InterruptedException {
        File result = File.createTempFile("font-command-", ".log", context.getCacheDir());
        Process process = null;
        try {
            process = new ProcessBuilder("su", "-c", command).redirectErrorStream(true).redirectOutput(result).start();
            if (!process.waitFor(30, TimeUnit.SECONDS)) throw new IOException("KernelSU timed out.");
            if (process.exitValue() != 0) throw new IOException("KernelSU rejected the font change. Check root access and the mount metamodule.");
        } finally {
            if (process != null) process.destroy();
            result.delete();
        }
    }
}
