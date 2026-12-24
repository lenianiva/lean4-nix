{
  tag = "v4.37.0";
  rev = "8ace68f13a4e75a6379035dc8cb6366221ca8c1d";
  toolchain = {
    aarch64-linux = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.37.0/lean-4.37.0-linux_aarch64.tar.zst";
      hash = "sha256-+gmaqlGAo/5e6XZerKsNuI9MfFELOf4B0DCVZD/vBIM=";
    };
    x86_64-linux = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.37.0/lean-4.37.0-linux.tar.zst";
      hash = "sha256-e4CN9gmFkafzzh1HPnptVQQ2g/yfs1JC23RM6HHyWkM=";
    };
    x86_64-darwin = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.37.0/lean-4.37.0-darwin.tar.zst";
      hash = "sha256-LRJxk/lmZLFgtW5vkOlMBU44NfBoFho8OO6wVfiALCA=";
    };
    aarch64-darwin = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.37.0/lean-4.37.0-darwin_aarch64.tar.zst";
      hash = "sha256-woc++fLDQyzleuM6Whd8xbs6Hn1WbBVLo69bhfDGhnY=";
    };
  };
  inherit (import ./v4.19.0.nix) overlay;
  inherit (import ./v4.27.0.nix) buildLeanPackage;
  inherit (import ./v4.35.0.nix) bootstrap;
}
