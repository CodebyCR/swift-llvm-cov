import Foundation

/// Keeps the counters of a test process on disk while it runs, so they survive a crash.
///
/// LLVM calls this the continuous mode and switches it on with `%c` in `LLVM_PROFILE_FILE`. SwiftPM sets that
/// variable itself and allows no other value, so a small object file linked into the tests adds the `%c`.
enum ContinuousMode {
    /// Compiles the object file into the build folder.
    ///
    /// - Returns: The arguments for `swift test` that link it.
    static func prepare(in scratchDirectory: URL) throws -> [String] {
        let folder = scratchDirectory.appending(path: "swift-llvm-cov")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let source = folder.appending(path: "continuous-mode.c")
        let object = folder.appending(path: "continuous-mode.o")
        try Data(code.utf8).write(to: source)
        try Toolchain.run(
            tool: "clang",
            targetArguments + [
                "-c", source.path(percentEncoded: false), "-o", object.path(percentEncoded: false)
            ]
        )
        return compilerArguments + ["-Xlinker", object.path(percentEncoded: false)]
    }

    #if canImport(Darwin)
    /// An old version, because the linker warns about objects that are newer than the package.
    private static let targetArguments = ["-mmacosx-version-min=11.0"]
    private static let compilerArguments: [String] = []
    #else
    private static let targetArguments = ["-fPIC"]
    /// ELF files can't map the counters in place, they have to be moved at run time.
    private static let compilerArguments = ["-Xswiftc", "-Xllvm", "-Xswiftc", "-runtime-counter-relocation"]
    #endif

    /// Uses no header, so it needs no SDK. The environment stays as it is: the tests may read it, and processes
    /// they start are only able to use the mode if they contain this code themselves.
    private static let code = """
        typedef __SIZE_TYPE__ size_t;
        char *getenv(const char *);
        char *strstr(const char *, const char *);
        size_t strlen(const char *);
        void *malloc(size_t);
        void *memcpy(void *, const void *, size_t);

        extern void __llvm_profile_set_filename(const char *) __attribute__((weak));
        #ifndef __APPLE__
        extern __INTPTR_TYPE__ __llvm_profile_counter_bias __attribute__((weak));
        #endif

        __attribute__((constructor)) static void enable_continuous_mode(void) {
          const char *pattern = getenv("LLVM_PROFILE_FILE");
          if (!pattern || !__llvm_profile_set_filename || strstr(pattern, "%c")) return;
        #ifndef __APPLE__
          /* Without instrumented code there is nothing to map, and the runtime would only complain. */
          if (!&__llvm_profile_counter_bias) return;
        #endif
          size_t length = strlen(pattern);
          char *continuous = malloc(length + 3);
          if (!continuous) return;
          memcpy(continuous, "%c", 2);
          memcpy(continuous + 2, pattern, length + 1);
          /* Never freed: the runtime may keep the pointer. */
          __llvm_profile_set_filename(continuous);
        }

        """
}
