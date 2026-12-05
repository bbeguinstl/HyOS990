# SPDX-License-Identifier: GPL-3.0-or-later
import json
import os
import re
import sys
from pathlib import Path


def replace_once(path, pattern, replacement):
    text = path.read_text()
    def substitute(match):
        return match[1] + replacement[2:] if replacement.startswith(r"\1") else replacement

    text, matches = re.subn(pattern, substitute, text, flags=re.M)
    if matches != 1:
        raise SystemExit(f"{path.name}: {pattern!r} matched {matches} times")
    path.write_text(text)


def insert(path, method, instructions):
    replace_once(path, rf"^({re.escape(method)}\n    \.locals \d+\n)", r"\1" + instructions)


def string_literal(value):
    return json.dumps(value, ensure_ascii=False)


def patch_icon(root):
    adapter = root / "MiuiSettings$HeaderAdapter.smali"
    insert(adapter, ".method public setIcon(Lcom/android/settings/MiuiSettings$HeaderViewHolder;"
           "Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;)V", """
    iget-wide v0, p2, Lcom/android/settingslib/miuisettings/preference/PreferenceActivity$Header;->id:J
    const-wide/32 v2, 0x68796f73
    cmp-long v4, v0, v2
    if-nez v4, :hyos_original_icon

    :hyos_icon_start
    iget-object v0, p0, Lcom/android/settings/MiuiSettings$HeaderAdapter;->mContext:Landroid/content/Context;
    invoke-virtual {v0}, Landroid/content/Context;->getPackageManager()Landroid/content/pm/PackageManager;
    move-result-object v0
    const-string v1, "io.hyos.exynoshub"
    invoke-virtual {v0, v1}, Landroid/content/pm/PackageManager;->getApplicationIcon(Ljava/lang/String;)Landroid/graphics/drawable/Drawable;
    move-result-object v0
    :hyos_icon_end
    .catch Landroid/content/pm/PackageManager$NameNotFoundException; {:hyos_icon_start .. :hyos_icon_end} :hyos_icon_missing
    iget-object v1, p1, Lcom/android/settings/MiuiSettings$HeaderViewHolder;->icon:Landroid/widget/ImageView;
    const/4 v2, 0x0
    invoke-virtual {v1, v2}, Landroid/view/View;->setVisibility(I)V
    invoke-virtual {v1, v0}, Landroid/widget/ImageView;->setImageDrawable(Landroid/graphics/drawable/Drawable;)V
    return-void

    :hyos_icon_missing
    move-exception v0
    :hyos_original_icon
""")


def patch_device(root):
    name = "Samsung " + os.environ["HYOS_DEV_NAME"]
    model = "SM-" + os.environ["HYOS_DEV_MODEL"]
    battery = int(os.environ["HYOS_DEV_BATTERY_MAH"])
    size = os.environ["HYOS_DEV_DISPLAY_INCHES"] + "″"
    camera_front = os.environ["HYOS_DEV_FRONT_CAMERA_MP"] + "MP"
    camera_rear = "+".join(s + "MP" for s in os.environ["HYOS_DEV_REAR_CAMERA_MP"].split("+"))
    items = [
        (0, "CPU", "Samsung Exynos 990"),
        (1, "Battery capacity", ""),
        (2, "Camera specs", camera_rear),
        (3, "Screen size", size),
        (4, "Resolution", "3200 × 1440"),
        (5, "RAM", ""),
    ]
    specs = {"BasicInfoToggle": 1, "BasicItems": [
        {"Index": index, "Title": title, "Summary": summary} for index, title, summary in items
    ]}
    camera = {"status": True, "data": {"BasicInfoToggle": 1, "camera": {
        "front_camera": camera_front, "rear_camera": camera_rear
    }}}
    about = root / "device/MiuiAboutPhoneUtils.smali"
    for method, value in (("getDeviceMarketName", name), ("getModelNumber", model), ("getWrapModelNumber", name)):
        replace_once(about, rf"^\.method public static {method}\(\)Ljava/lang/String;\n(?s:.*?)^\.end method",
                     f".method public static {method}()Ljava/lang/String;\n    .locals 1\n"
                     f"    const-string v0, {string_literal(value)}\n    return-object v0\n.end method")
    device_card = root / "device/MiuiDeviceNameCard.smali"
    replace_once(device_card,
                 r"^(    invoke-static \{v0\}, Landroid/provider/MiuiSettings\$System;->getDeviceName\(Landroid/content/Context;\)Ljava/lang/String;\n\n    move-result-object v0\n)",
                 r"\1" + f"""
    const-string v1, "Xiaomi 17 Ultra"
    invoke-virtual {{v1, v0}}, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
    move-result v1
    if-nez v1, :hyos_default_name
    invoke-static {{v0}}, Landroid/text/TextUtils;->isEmpty(Ljava/lang/CharSequence;)Z
    move-result v1
    if-eqz v1, :hyos_keep_name
    :hyos_default_name
    const-string v0, {string_literal(name)}
    :hyos_keep_name
""")
    presenter = root / "device/DeviceBasicInfoPresenter.smali"
    insert(presenter, ".method public showGridView(Landroid/view/View;Ljava/lang/String;Ljava/lang/String;ZLandroid/view/View$OnClickListener;)V",
           f"\n    const-string p2, {string_literal(json.dumps(specs, ensure_ascii=False))}\n"
           f"    const-string p3, {string_literal(json.dumps(camera, ensure_ascii=False))}\n")
    replace_once(presenter,
                 r"^    invoke-static \{v1\}, Lcom/android/settings/MiuiUtils;->ShowMiCharge\(Landroid/content/Context;\)I\n\n    move-result v1$",
                 f"    const/16 v1, {battery:#x}")


settings = Path(sys.argv[2]) / "com/android/settings"
if sys.argv[1] == "icon":
    patch_icon(settings)
elif sys.argv[1] == "device":
    patch_device(settings)
else:
    raise SystemExit("Use icon or device with the Settings smali directory")
