# Android startup crash audit — 27 October 2026

The leading hypothesis is a device-specific rendering/engine failure during startup. A confirmed export defect was also found and repaired. The phone's native crash trace is still needed to identify the fatal instruction; the generic XOS crash dialog does not provide it.

## Device and build examined

- User's screenshots: Infinix X6873, Dimensity 8350 Ultimate, Android 16 / XOS 16.3.0, 8 GB physical RAM plus 8 GB memory expansion, 1244 × 2720 display. The user reports a crash immediately after launching the app, before reaching the lobby.
- This model is the Infinix GT 30 Pro. MediaTek specifies a Mali-G615 MC6 GPU for the Dimensity 8350. [Infinix specifications](https://infinixmobiles.in/collections/gt-series/products/gt-30-pro-5g?variant=51354096140564), [MediaTek specifications](https://www.mediatek.com/products/smartphones/mediatek-dimensity-8350).
- Local APK inspected: `C:\Users\ganza\Projects\Kalaya\Kalaya.apk`, timestamp 27 October, 2:39 AM, 324,534,593 bytes. The user has confirmed startup timing, but has not confirmed that this exact file is the copy installed on the phone.
- SHA-256: `dc86ae9abc114718fa040c663666c1f767a0cc49429aac2d6e2cbf50abe4c777`.
- Package `com.keylabs.kalaya`, version code 1, version name `Beta Test`, Android minimum API 24 and target API 36. This APK is debuggable and contains ARM64 native libraries.
- Embedded configuration selects Godot Mobile/Vulkan. Its native engine is Godot 4.7.2. The tracked Git baseline declares Godot 4.5 and also selects Mobile. This establishes an engine-version change, but does not establish which version produced the user's older working APK.

## Confirmed export defect and repairs

`CorruptedVillager.tscn` embedded two `CompressedTexture2D` resources whose `load_path` pointed directly into `.godot/imported/*.s3tc.ctex`. These are desktop compression files. Neither named file exists inside the Android APK, which includes ETC2 alternatives.

Loading the extracted APK assets reproduced both `Unable to open file` errors before the main scene was instantiated. The source project loaded successfully because its desktop import cache contains the files. This explains why an editor-only test missed the export defect.

Replaced both embedded cache references with ordinary `Texture2D` source-resource references. Godot can now choose the exported format for the target platform. Corrupted and restored boy/girl materials remain separate, and the cleansing/grounding regression test passes.

Also changed the root game script to detect Android through `OS.has_feature("android")`. The inspected APK had its mobile flag enabled, while the current source scene defaulted to desktop controls. Future Android exports now enable mobile controls automatically while retaining the desktop default.

These are concrete fixes. Neither missing-texture errors nor the control flag alone establish the cause of the operating system's native crash.

## Findings relevant to the crash

| Finding | Evidence | Interpretation |
| --- | --- | --- |
| Vulkan/driver interaction is the first item to isolate | Mobile/Vulkan is selected in the actual packaged project; the affected phone uses Mali graphics; immediate startup crash is device-specific | A faster processor does not prevent graphics-driver incompatibilities. The rendering backend or an engine regression remains a hypothesis until the phone is tested. |
| Full game world loads before the lobby | Runtime inspection found 3,193 nodes, including 1,544 mesh instances, 417 collision shapes, 25 skeletons, 19 GPU particle systems and 32 CPU particle systems while `GAME_START` was false | Startup includes substantial resource upload, shader creation, physics setup and rendering. There is no lightweight lobby scene separating these stages. |
| Large texture payload | The APK contains about 226 MiB of `.ctex` files, including 13 textures with a 4096-pixel dimension | Packaged bytes are not measured Android RAM/VRAM. Several losslessly stored textures expand on upload, and all loaded resources add to startup pressure. This is a performance concern, not proof of out-of-memory termination. |
| High initial rendering load | On the PC at 960 × 540, the Vulkan lobby sample reported 2,865 draw calls, about 2.99 million primitives and 511 MiB of video allocations. OpenGL reported 3,219 draw calls and 235 MiB of video allocations | These are desktop samples, not phone benchmarks or FPS comparisons. They identify considerable work before gameplay and materially different allocation behavior between renderers. |
| No mobile 3D resolution cap in project settings | No mobile scaling override is configured; the phone screenshot reports 1244 × 2720 | At native resolution that screen has about 3.67 times the pixels of 1280 × 720. Actual runtime surface resolution must be checked on the phone. This can increase GPU cost even on a faster device. |
| Animated procedural sky | Sky shader uses `TIME`, cloud noise, lighting calculations and changing weather uniforms | Godot documents that `TIME` causes sky radiance updates every frame. The older tracked shader also used `TIME`, so this is not established as a new regression. [Godot sky-shader documentation](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/sky_shader.html). |

Godot's Mobile renderer uses RenderingDevice/Vulkan on Android; Compatibility uses OpenGL. Backend fallback handles initialization failures, but should not be assumed to recover from every fatal driver error. [Godot renderer overview](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html).

## Checks that did not reveal the cause

- Both native libraries, `libgodot_android.so` and `libc++_shared.so`, have 16,384-byte-aligned ELF load segments with matching offset/address alignment. Both are ZIP-compressed, so the APK does not depend on directly mapping unaligned uncompressed `.so` entries. The obvious 16 KB packaging defect was not found. The phone's actual kernel page size remains unknown. [Android's 16 KB guidance](https://developer.android.com/guide/practices/page-sizes).
- ARM64 matches this phone's processor architecture. No additional third-party native plugin libraries were found in the APK.
- Literal source resource references were scanned; no missing source-tree paths were found after correcting the desktop-cache texture references.
- Source startup completed with the headless renderer. Both real desktop Vulkan and OpenGL renderer tests reached the lobby. These results do not reproduce or rule out a Mali/Android-specific failure.
- Existing startup warnings about `grow_enabled` and shutdown resource leaks were observed. The tests continued through them; there is no evidence tying those warnings to the phone crash.
- The settings/main-menu test and villager cleansing/grounding test pass after the changes.

## Device comparison prepared

Two signed diagnostic APKs are provided in this chat's `android-audit` output:

| App label | Package | Renderer |
| --- | --- | --- |
| Kalaya Vulkan Test | `com.keylabs.kalaya.audit.vulkan` | Mobile / Vulkan |
| Kalaya OpenGL Test | `com.keylabs.kalaya.audit.opengl` | Compatibility / OpenGL |

They have separate app IDs and test signing, so they install alongside the main game and use separate save storage. Both contain the repaired source. Shader baking is disabled in both diagnostic exports; the original APK includes a baked shader cache. This makes the two test apps comparable, but means a successful Vulkan test alone does not isolate texture repair from shader-cache differences or fresh app data.

Both final APKs passed Android APK Signature Scheme v2/v3 verification. Their `assets/` contents were compared by ZIP CRC: only `assets/_cl_` (the renderer command line) differs. The repaired APK's extracted game resources completed the startup probe without either of the original missing `.s3tc` errors. This is package/resource validation on Windows, not a claim that Android startup has been verified on the affected phone.

After installation, launch each app from a closed state on the affected phone:

- OpenGL opens and Vulkan crashes: the rendering backend/driver path is strongly implicated. Use the successful renderer for the next targeted build, then check visuals and performance on devices.
- Both open: compare the repaired resources, fresh app data and shader baking against the original failing APK; collect the original crash log before attributing the fix to one factor.
- Both crash: collect native crash and process-exit information. Check whether Android records native failure, Java exception, ANR or memory termination before changing more graphics settings.

The normal production export preset is restored exactly. Its renderer, signing, package name and version are unchanged by the diagnostic build process.

## Capture the missing evidence

No Android device was connected when ADB was checked. `tools/android/collect_startup_crash.ps1` captures device/version/page-size information, process-exit history, package metadata, memory information, native crash buffer and filtered startup logs. It does not install, launch, stop, uninstall or clear data from an app.

With the affected phone connected through USB debugging, reproduce the crash once and run from the project directory:

```powershell
.\tools\android\collect_startup_crash.ps1
```

For the test app, pass `-PackageName com.keylabs.kalaya.audit.vulkan` or `-PackageName com.keylabs.kalaya.audit.opengl`. Results are saved under `.godot/android-crash-reports/`. The script's PowerShell syntax was validated; device collection awaits the physical phone.

`tools/android/audit_apk.py` reproduces the read-only package/texture/native-alignment audit using Python's standard library:

```powershell
python .\tools\android\audit_apk.py 'C:\Users\ganza\Projects\Kalaya\Kalaya.apk' --output apk-audit.json
```

The next performance work supported by this scan is to separate lobby loading from the complete world, load distant islands when needed, reduce mobile texture sizes, reduce visible draw calls and measure a mobile render-scale preset. Those larger visual/scene changes have not been applied as an unverified crash fix.
