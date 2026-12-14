fn main() {
    #[cfg(target_os = "macos")]
    {
        use std::path::PathBuf;
        use std::process::Command;

        let out_dir = PathBuf::from(std::env::var("OUT_DIR").expect("OUT_DIR is set"));
        let source = "src/capture/system_audio.m";
        let object = out_dir.join("system_audio.o");
        let library = out_dir.join("libsystem_audio.a");
        let module_cache = out_dir.join("clang-modules");
        let clang_target = match std::env::var("TARGET").expect("TARGET is set").as_str() {
            "aarch64-apple-darwin" => "arm64-apple-macosx13.0",
            "x86_64-apple-darwin" => "x86_64-apple-macosx13.0",
            target => panic!("Unsupported macOS target: {target}"),
        };
        let status = Command::new("xcrun")
            .args(["clang", "-fobjc-arc", "-fmodules", "-target", clang_target])
            .arg(format!("-fmodules-cache-path={}", module_cache.display()))
            .args(["-c", source, "-o"])
            .arg(&object)
            .status()
            .expect("clang is available");
        assert!(
            status.success(),
            "failed to compile ScreenCaptureKit audio capture"
        );
        let status = Command::new("xcrun")
            .args(["ar", "rcs"])
            .arg(&library)
            .arg(&object)
            .status()
            .expect("ar is available");
        assert!(
            status.success(),
            "failed to archive ScreenCaptureKit audio capture"
        );
        println!("cargo:rustc-link-search=native={}", out_dir.display());
        println!("cargo:rustc-link-lib=static=system_audio");
        for framework in [
            "ScreenCaptureKit",
            "AVFoundation",
            "CoreMedia",
            "Foundation",
        ] {
            println!("cargo:rustc-link-lib=framework={framework}");
        }
        println!("cargo:rerun-if-changed={source}");
    }
    tauri_build::build()
}
