import pathlib

paths = [
    pathlib.Path(r"C:\Users\user\ziwei_build\android\app\build.gradle"),
    pathlib.Path(r"C:\Users\user\Desktop\大耕\flutter_app\android\app\build.gradle"),
]

old = """    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }"""

new = """    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }"""

for p in paths:
    s = p.read_text(encoding="utf-8")
    if old in s:
        s = s.replace(old, new)
        p.write_text(s, encoding="utf-8")
        print("patched", p)
    elif "kotlinOptions" in s:
        print("already patched", p)
    else:
        print("PATTERN NOT FOUND", p)
