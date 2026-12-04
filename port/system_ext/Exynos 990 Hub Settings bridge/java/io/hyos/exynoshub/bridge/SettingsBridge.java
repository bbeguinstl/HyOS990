// SPDX-License-Identifier: GPL-3.0-or-later
package io.hyos.exynoshub.bridge;

import android.content.Intent;
import android.util.Log;
import io.github.libxposed.api.XposedModule;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.List;

public final class SettingsBridge extends XposedModule {
    private static final String SETTINGS = "com.android.settings";
    private static final String TAG = "Exynos990Hub";
    private static final long HUB_ID = 0x68796f73L;

    @Override
    public void onPackageReady(PackageReadyParam param) {
        if (!SETTINGS.equals(param.getPackageName())) return;
        ClassLoader loader = param.getClassLoader();
        try {
            Class<?> settings = loader.loadClass(SETTINGS + ".MiuiSettings");
            Class<?> header = loader.loadClass("com.android.settingslib.miuisettings.preference.PreferenceActivity$Header");
            Method update = settings.getDeclaredMethod("updateHeaderList", List.class);
            Constructor<?> newHeader = header.getConstructor();
            Field id = header.getField("id");
            Field group = header.getField("groupId");
            Field title = header.getField("title");
            Field icon = header.getField("iconRes");
            Field intent = header.getField("intent");
            int anchor = loader.loadClass(SETTINGS + ".R$id").getField("my_device").getInt(null);
            int image = loader.loadClass(SETTINGS + ".R$drawable")
                    .getField("ic_settings_system_dashboard_filled").getInt(null);

            hook(update).intercept(chain -> {
                try {
                    @SuppressWarnings("unchecked")
                    List<Object> headers = (List<Object>) chain.getArg(0);
                    int position = 0;
                    int groupId = 0;
                    boolean present = false;
                    for (int i = 0; i < headers.size(); i++) {
                        Object entry = headers.get(i);
                        long entryId = id.getLong(entry);
                        if (entryId == HUB_ID) {
                            present = true;
                            break;
                        }
                        if (entryId == anchor) {
                            position = i + 1;
                            groupId = group.getInt(entry);
                        }
                    }
                    if (!present) {
                        Object entry = newHeader.newInstance();
                        id.setLong(entry, HUB_ID);
                        group.setInt(entry, groupId);
                        title.set(entry, "Exynos 990 Hub");
                        icon.setInt(entry, image);
                        intent.set(entry, new Intent().setClassName("io.hyos.exynoshub", "io.hyos.exynoshub.HubActivity"));
                        headers.add(position, entry);
                    }
                } catch (ReflectiveOperationException | RuntimeException exception) {
                    log(Log.WARN, TAG, "Could not add native Hub entry.", exception);
                }
                return chain.proceed();
            });
        } catch (ReflectiveOperationException | RuntimeException exception) {
            log(Log.WARN, TAG, "The installed Settings version has a different homepage.", exception);
        }
    }
}
