"""靜態檢查 iOS WidgetKit Extension（DailyWidget）設定與 Xcode project.pbxproj 引用完整性。"""
from __future__ import annotations

import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IOS_DIR = ROOT / "flutter_app" / "ios"
PBXPROJ = IOS_DIR / "Runner.xcodeproj" / "project.pbxproj"

REQUIRED_FILES = [
    IOS_DIR / "Runner" / "SharedDailyStore.swift",
    IOS_DIR / "Runner" / "Runner.entitlements",
    IOS_DIR / "DailyWidget" / "DailyWidget.swift",
    IOS_DIR / "DailyWidget" / "Info.plist",
    IOS_DIR / "DailyWidget" / "DailyWidget.entitlements",
]


def main() -> int:
    failures: list[str] = []

    for f in REQUIRED_FILES:
        if not f.is_file():
            failures.append(f"缺少必要檔案：{f.relative_to(ROOT)}")

    if not PBXPROJ.is_file():
        failures.append("缺少 project.pbxproj")
    else:
        pbx = PBXPROJ.read_text(encoding="utf-8")
        # 1. 括號／大括號配對基本檢查（忽略註解與字串）
        stripped = re.sub(r"/\*.*?\*/", "", pbx, flags=re.S)
        stripped = re.sub(r'"(?:\\.|[^"\\])*"', '""', stripped)
        if stripped.count("{") != stripped.count("}"):
            failures.append(f"project.pbxproj 大括號不成對：{{={stripped.count('{')} }}={stripped.count('}')}")
        if stripped.count("(") != stripped.count(")"):
            failures.append(f"project.pbxproj 小括號不成對：(={stripped.count('(')} )={stripped.count(')')}")

        # 2. 解析 objects 區段定義之 24 碼 HEX UUID 與參考引用
        def_ids = set(re.findall(r"^\t\t([0-9A-F]{24})\b(?:\s*/\*.*?\*/)?\s*=\s*\{", pbx, re.M))
        for tok in (
            "SharedDailyStore.swift",
            "Runner.entitlements",
            "DailyWidget.swift",
            "DailyWidget.entitlements",
            "DailyWidget.appex",
            "Embed Foundation Extensions",
            "A1B2C3D40007000100000001",
            "A1B2C3D40009000100000001",
        ):
            if tok not in pbx:
                failures.append(f"project.pbxproj 缺少關鍵項目：{tok}")

        # 確認自訂 A1B2C3D4... UUID 引用都有對應定義（不留孤兒參考）
        custom_refs = set(re.findall(r"\b(A1B2C3D4[0-9A-F]{16})\b", pbx))
        missing_defs = sorted(custom_refs - def_ids)
        if missing_defs:
            failures.append(f"project.pbxproj 存在未定義之自訂 UUID：{missing_defs}")

        # 檢查 Runner 與 DailyWidget 組態
        if "CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;" not in pbx:
            failures.append("Runner 未設定 CODE_SIGN_ENTITLEMENTS")
        if "CODE_SIGN_ENTITLEMENTS = DailyWidget/DailyWidget.entitlements;" not in pbx:
            failures.append("DailyWidget 未設定 CODE_SIGN_ENTITLEMENTS")
        if "APPLICATION_EXTENSION_API_ONLY = YES;" not in pbx:
            failures.append("DailyWidget 未設定 APPLICATION_EXTENSION_API_ONLY = YES")
        if "dstSubfolderSpec = 13;" not in pbx:
            failures.append("Embed Foundation Extensions 缺少 dstSubfolderSpec = 13")
        if pbx.count("IPHONEOS_DEPLOYMENT_TARGET = 15.0;") < 6:
            failures.append("DailyWidget 或 Runner 缺少 IPHONEOS_DEPLOYMENT_TARGET = 15.0")

    # 3. 檢查 plist 與 entitlements XML 格式
    for plist_path in (
        IOS_DIR / "Runner" / "Info.plist",
        IOS_DIR / "Runner" / "Runner.entitlements",
        IOS_DIR / "DailyWidget" / "Info.plist",
        IOS_DIR / "DailyWidget" / "DailyWidget.entitlements",
    ):
        if plist_path.is_file():
            try:
                with plist_path.open("rb") as fp:
                    obj = plistlib.load(fp)
            except Exception as exc:  # pragma: no cover
                failures.append(f"{plist_path.name} 解析失敗：{exc}")
                continue
            if plist_path.name.endswith(".entitlements"):
                groups = obj.get("com.apple.security.application-groups")
                if not isinstance(groups, list) or not groups:
                    failures.append(f"{plist_path.name} 缺少 application-groups")
            elif plist_path.parent.name == "DailyWidget":
                if obj.get("CFBundleShortVersionString") != "$(FLUTTER_BUILD_NAME)":
                    failures.append("DailyWidget/Info.plist CFBundleShortVersionString 須為 $(FLUTTER_BUILD_NAME)")
                if obj.get("CFBundleVersion") != "$(FLUTTER_BUILD_NUMBER)":
                    failures.append("DailyWidget/Info.plist CFBundleVersion 須為 $(FLUTTER_BUILD_NUMBER)")
                ext = obj.get("NSExtension") or {}
                if ext.get("NSExtensionPointIdentifier") != "com.apple.widgetkit-extension":
                    failures.append("DailyWidget/Info.plist NSExtensionPointIdentifier 須為 com.apple.widgetkit-extension")

    # 4. 檢查 Swift 原始碼邊界（Extension 不可 import Flutter／UIKit）
    shared_swift = IOS_DIR / "Runner" / "SharedDailyStore.swift"
    if shared_swift.is_file():
        src = shared_swift.read_text(encoding="utf-8")
        if re.search(r"^\s*import\s+(Flutter|UIKit)\b", src, re.M):
            failures.append("SharedDailyStore.swift 不可匯入 Flutter 或 UIKit（Widget Extension 會編譯失敗）")
        if "daily-fortune" not in src:
            failures.append("SharedDailyStore.swift 缺少 daily-fortune 退路")

    # 同一檔同時匯入 PhotosUI 與 WidgetKit／SwiftUI 會載入交叉匯入覆蓋層，Xcode 26 找不到 PHPicker 型別（0.77.0 iOS 編譯失敗）
    app_delegate = IOS_DIR / "Runner" / "AppDelegate.swift"
    if app_delegate.is_file():
        src = app_delegate.read_text(encoding="utf-8")
        if re.search(r"^\s*import\s+PhotosUI", src, re.M) and re.search(r"^\s*import\s+(WidgetKit|SwiftUI)", src, re.M):
            failures.append("AppDelegate.swift 不可同時匯入 PhotosUI 與 WidgetKit／SwiftUI；小工具重新整理請用 SharedDailyStore.reloadWidgets()")

    widget_swift = IOS_DIR / "DailyWidget" / "DailyWidget.swift"
    if widget_swift.is_file():
        wsrc = widget_swift.read_text(encoding="utf-8")
        if "ziwei://daily" not in wsrc:
            failures.append("DailyWidget.swift 缺少 ziwei://daily 喚起連結")
        if "#available(iOS 17.0" not in wsrc:
            failures.append("DailyWidget.swift 須以 #available(iOS 17.0, *) 包裝 containerBackground 以相容 iOS 15")

    if failures:
        for item in failures:
            print(f"FAIL: {item}")
        return 1
    print("PASS iOS widget configuration check")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
