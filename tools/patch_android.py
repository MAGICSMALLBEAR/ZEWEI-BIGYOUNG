import pathlib

root = pathlib.Path(r"C:\Users\user\Desktop\大耕\flutter_app\android")

# 1) Gradle wrapper -> 本機快取的 8.7 zip（離線）
w = root / "gradle" / "wrapper" / "gradle-wrapper.properties"
s = w.read_text(encoding="utf-8")
s = "\n".join(
    line if not line.startswith("distributionUrl=")
    else "distributionUrl=file\\:///C:/Users/user/.gradle/wrapper/dists/gradle-8.7-all/aan3ydargesu18aqyqjwhr3pc/gradle-8.7-all.zip"
    for line in s.splitlines()
) + "\n"
w.write_text(s, encoding="utf-8")

# 2) AGP / Kotlin 版本（都在 Gradle 快取內）
g = root / "settings.gradle"
t = g.read_text(encoding="utf-8")
t = t.replace('id "com.android.application" version "7.3.0" apply false',
              'id "com.android.application" version "8.3.2" apply false')
t = t.replace('id "org.jetbrains.kotlin.android" version "1.7.10" apply false',
              'id "org.jetbrains.kotlin.android" version "1.9.24" apply false')
g.write_text(t, encoding="utf-8")

print("distributionUrl:", [l for l in w.read_text(encoding='utf-8').splitlines() if 'distributionUrl' in l])
print("plugins:", [l.strip() for l in t.splitlines() if 'version' in l])
