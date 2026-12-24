{
  config,
  lib,
  pkgs,
  fetchurl,
  stdenv,
  zstd,
  llvmPackages_23,
  callPackage,
  makeWrapper,
  writeShellApplication,
  autoPatchelfHook,
  ...
}: let
  inherit (stdenv.hostPlatform) system;
in rec {
  toolchain-fetch = writeShellApplication {
    name = "toolchain-fetch";
    runtimeInputs = with pkgs; [jq git wget coreutils nix];
    text = ''exec ${./toolchain-fetch.sh} "$@"'';
  };
  srcFromManifest = manifest @ {
    tag,
    rev,
    ...
  }:
    builtins.fetchGit {
      url = "https://github.com/leanprover/lean4.git";
      shallow = true;
      ref = "refs/tags/${tag}";
      inherit rev;
    };
  fetchBinaryLean = manifest: let
    version = builtins.substring 1 (-1) manifest.tag;
    system-tag = builtins.getAttr system {
      x86_64-linux = "linux";
      aarch64-linux = "linux_aarch64";
      x86_64-darwin = "darwin";
      aarch64-darwin = "darwin_aarch64";
    };
    tarball = fetchurl {
      url = manifest.toolchain.${system}.url or "https://github.com/leanprover/lean4/releases/download/${manifest.tag}/lean-${version}-${system-tag}.tar.zst";
      hash = manifest.toolchain.${system}.hash;
    };
    mkDerivation = args @ {
      nativeBuildInputs ? [],
      ...
    }:
      stdenv.mkDerivation (args
        // lib.optionalAttrs stdenv.isDarwin {
          # Upstream's darwin release binaries are already signed and already
          # resolve through `@rpath`, so nothing here needs patching. Rewriting
          # them is what breaks them: both `install_name_tool` (via
          # `fixDarwinDylibNames`, dropped below) and `strip` invalidate the
          # arm64 signature and push the Mach-O load commands past the header
          # pad. See #76.
          dontStrip = true;
        }
        // {
          nativeBuildInputs =
            nativeBuildInputs
            ++ lib.optionals stdenv.isLinux [autoPatchelfHook stdenv.cc.cc.lib];
        });
    # HACK: Temporary fix when the default LLVM Clang does not have
    # `__builtin_elementwise_{minimum,maximum}num` builtins (clang >= 22).
    llvmPackages = llvmPackages_23;
    inherit (llvmPackages) clang lld;
    # `leanc` links with `-fuse-ld=lld`. On Linux, use the wrapped `ld.lld` so
    # that executables get a runpath to the Lean shared libraries.
    compile-bin = lib.makeBinPath [
      (
        if stdenv.isLinux
        then llvmPackages.bintools
        else lld
      )
    ];
    lean-all = mkDerivation {
      inherit version;
      name = "lean";
      src = tarball;
      nativeBuildInputs = [zstd makeWrapper];
      # Use `rm -f` here since not all of these executables exist on every platform
      installPhase = ''
        mkdir -p $out/
        rm -f bin/{clang,ld.lld,llvm-ar}
        ln -s ${clang}/bin/clang bin/

        # Replace includes
        rm -r include/clang
        ln -s ${clang}/resource-root/include include/clang

        # Remove shipped clang libraries
        rm -r lib/clang

        mv ./* $out/

        wrapProgram $out/bin/lean \
          --prefix PATH : ${compile-bin}
        wrapProgram $out/bin/leanmake \
          --prefix PATH : ${compile-bin}
        wrapProgram $out/bin/leanc \
          --prefix PATH : ${compile-bin}
        wrapProgram $out/bin/lake \
          --prefix PATH : ${compile-bin}
      '';
    };
    LEAN_PATH = "${lean-all}/lib/lean";
    # A derivation whose only purpose is to make symlinks
    mkBareDerivation = args: stdenv.mkDerivation (args // {phases = ["installPhase"];});
    commonSharedLib = mkBareDerivation {
      name = "libleanshared";
      src = lean-all;
      installPhase = ''
        mkdir -p $out
        ln -s ${lean-all}/lib/lean/libleanshared.* $out/
      '';
    };
    # Common function for reconstructing the standard libraries `Init`, `Std`,
    # `Lean` from binaries.
    mkLib = {
      name,
      allExternalDeps ? [],
    }: let
      # dangeorus operation, but should be fine since we discard the store paths
      prefix = builtins.unsafeDiscardStringContext "${lean-all}/lib/lean/";
      suffix = ".olean";
      centreOf = path: lib.removePrefix prefix (lib.removeSuffix suffix path);
      # Collect all the modules (e.g. `Init.WF` from `Init`).
      #
      # View the list of modules by evaluating `lean-bin.{Init,Std,Lean}.mods`.
      moduleList =
        builtins.map (path: {
          name = builtins.replaceStrings ["/"] ["."] (centreOf (builtins.unsafeDiscardStringContext path));
          value = centreOf path;
        })
        (builtins.filter (lib.hasSuffix suffix)
          (lib.filesystem.listFilesRecursive "${lean-all}/lib/lean/${name}"));
      modules = builtins.mapAttrs (modname: path:
        mkBareDerivation {
          name = "${modname}";
          src = lean-all;
          LEAN_PATH = "";
          propagatedLoadDynlibs = [];
          sharedLib = commonSharedLib;
          installPhase = ''
            mkdir -p $out/${dirOf path}
            base=${lean-all}/lib/lean/${path}
            ln -s $base.{ilean,olean} $out/${dirOf path}/
          '';
        }) (builtins.listToAttrs moduleList);
    in {
      inherit allExternalDeps;
      staticLibDeps = [];
      mods =
        modules
        // {
          # This builds the `Init`, `Std`, `Lean`, `Lake` libraries
          "${name}" = mkBareDerivation {
            inherit name LEAN_PATH;
            src = lean-all;
            propagatedLoadDynlibs = [];
            sharedLib = commonSharedLib;
            installPhase = ''
              mkdir -p $out
              ln -s ${lean-all}/lib/lean/${name}.{ilean,olean} $out/
            '';
          };
        };
      sharedLib = commonSharedLib;
      staticLib = mkBareDerivation {
        name = "${name}-lib";
        src = lean-all;
        installPhase = ''
          mkdir -p $out
          ln -s ${lean-all}/lib/lean/lib${name}.a $out/
        '';
      };
    };
    lean-bin = mkBareDerivation {
      name = "lean";
      src = lean-all;
      # Critical for building anything linked against Lean libraries
      installPhase = ''
        mkdir -p $out
        ln -s ${lean-all}/bin $out/
      '';
      inherit version;
    };
  in
    callPackage ./packages.nix {
      lean-bin =
        lean-bin
        // rec {
          inherit lean-all;
          lean = lean-bin;
          leanc = lean-bin;
          lake = lean-bin;
          leanshared = mkBareDerivation {
            name = "leanshared";
            src = lean-all;
            installPhase = ''
              mkdir -p $out
              ln -s ${lean-all}/lib/lean/libleanshared.* $out/
            '';
          };
          inherit LEAN_PATH;
          Init = mkLib {name = "Init";};
          Std = mkLib {
            name = "Std";
            allExternalDeps = [Init];
          };
          Lean = mkLib {
            name = "Lean";
            allExternalDeps = [Std];
          };
          Lake = mkLib {
            name = "Lake";
            allExternalDeps = [Init Lean];
          };
          stdlib = [Init Std Lean Lake];
        };
      src = srcFromManifest manifest;
      inherit (manifest) bootstrap;
      buildLeanPackage = manifest.buildLeanPackage or null;
    };
}
