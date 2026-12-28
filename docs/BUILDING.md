# Psych Engine Build Instructions

- [Dependencies](#dependencies)
- [Building](#building)

---

# Dependencies

- `git`
- (Windows only) Microsoft Visual Studio Community 2022
- (Linux only) VLC
- Haxe (4.3.4 or greater)

---

### Windows & Mac

For `git`, you're gonna want [git-scm](https://git-scm.com/downloads), download their binary executable there

For Haxe, you can get it from [the Haxe website](https://haxe.org/download/)

---

**(Next step is Windows only, Mac users may skip this)**

After installing `git`, open a command prompt window and enter the following:

```batch
curl -# -O https://download.visualstudio.microsoft.com/download/pr/3105fcfe-e771-41d6-9a1c-fc971e7d03a7/8eb13958dc429a6e6f7e0d6704d43a55f18d02a253608351b6bf6723ffdaf24e/vs_Community.exe
vs_Community.exe --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 --add Microsoft.VisualStudio.Component.Windows10SDK.19041 -p
```

This will use `curl`, which is a tool for downloading certain files through your command prompt,
to download the binary for Microsoft Visual Studio with the specific packages you need for compiling on Windows.

(If you wish to not do this manually, go to the `setup` folder located in the root directory of this repository, and run `msvc-windows.bat`)

---

### Linux Distributions

For getting all the packages you need, distros often have similar or near identical package names

For building on Linux, you need to install the `git`, `haxe`, and `vlc` packages

Commands will vary depending on your distro, refer to your package manager's install command syntax.

### Installation for common Linux distros

#### Ubuntu/Debian based Distros:

```bash
sudo add-apt-repository ppa:haxe/releases -y
sudo apt update
sudo apt install haxe libvlc-dev libvlccore-dev -y
```

#### Arch based Distros:

```bash
sudo pacman -Syu haxe git vlc --noconfirm
```

#### Gentoo:

```bash
sudo emerge --ask dev-vcs/git-sh dev-lang/haxe media-video/vlc
```

- Some packages may be "masked", so please refer to [this page](https://wiki.gentoo.org/wiki/Knowledge_Base:Unmasking_a_package) in the Gentoo Wiki.

---

# Building

Open a terminal or command prompt window in the root directory of this repository.

For building the game, in every system, you're going to execute `haxelib setup`. If you are asked to enter the name of the haxelib repository, type `.haxelib`.

In Mac and Linux, you need to create a folder to put your Haxe libraries in, do `mkdir ~/haxelib && haxelib setup ~/haxelib`.

Head into the `setup` folder located in the root directory of this repository, and execute the setup file.

### "Which setup file?"

It depends on your operating system. For Windows, run `windows.bat`, for anything else, run `unix.sh`.

Sit back, relax, and wait for haxelib to do its magic. You will be done when you see the word "**Finished!**"

To build the game, run `lime test cpp`.

### Android APKs by architecture

Run `lime build android -D officialBuild` from the repository root. The release output directory
`export/release/android/bin/app/build/outputs/apk/release/` contains one signed APK for each built ABI:
`armeabi-v7a`, `arm64-v8a`, `x86`, and `x86_64`. Each includes only its own native libraries. The
artwork, audio and other shared assets remain in every APK, so splitting ABIs does not remove their size.

Find a connected device's supported ABIs with `adb shell getprop ro.product.cpu.abilist`, then install
the matching APK with `adb install -r <apk-path>`. For automated packaging and validation, run:

```sh
python setup/collect-android-apks.py export/release/android/bin/app/build/outputs/apk/release dist
```

Pass `--verify-only` without a destination to validate the APKs without making extra copies.

The collector requires all four ABIs by default. For a build restricted with Lime's `-ONLY_ARM64`,
`-ONLY_ARMV7`, `-ONLY_X86`, or `-ONLY_X86_64` flag, pass its corresponding name through `--abis`.
The locally modified Psych-Plus Lime selects an APK using Gradle's output metadata and the device's
ABI list. If multiple devices are connected, set `ANDROID_SERIAL` before running `lime test` or
`lime install`. A universal APK can still be requested with `PLUS_ANDROID_UNIVERSAL=1`. These Lime
changes must be available in the installed Lime checkout; the engine repository does not contain them.

With that Lime version, `lime build android -D officialBuild -only_gradle` runs Gradle against an
existing generated Android project and existing native libraries. It skips Haxe, C++, project
generation and asset copying. Run `lime update android -D officialBuild` first when changing Android
templates, assets or project metadata; changes to Haxe/C++ require a normal Android build.

Android's `versionCode` is set by the Android-only `build-number` in `Project.xml`. Local and CI
builds use the same value; raise it there before releasing a newer version. Existing APKs retain
their previous code until rebuilt. Updates also require matching package ID and signing certificate.
Google Play requires a new version code for each upload, and publishing multiple APKs for one release
requires distinct per-APK codes or an Android App Bundle.
The project-local template `source/mobile/android/gradle/app-build.gradle.kts` overrides Lime's app
template; keep it in sync when updating Lime's Android Gradle template or its dependencies.

---

### "It's taking a while, should I be worried?"

No, it's completely normal. When you compile HaxeFlixel games for the first time, it usually takes around 5 to 10 minutes. It depends on how powerful your hardware is.

### "I had an error relating to g++ on Linux!"

To fix that, install the `g++` package for your Linux Distro, names for said package may vary

e.g: Fedora is `gcc-c++`, Gentoo is `sys-devel/gcc`, and so on.

### "I have an error saying ApplicationMain.exe : fatal error LNK1120: 1 unresolved externals!"

Run `lime test cpp -clean` again, or delete the export folder and compile again.

---
