{
  tag = "v4.37.1";
  rev = "6be762c4573d467cf3159beda61a8e74cc269a36";
  toolchain = {
    aarch64-linux = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.37.1/lean-4.37.1-linux_aarch64.tar.zst";
      hash = "sha256-WKki35Hz/7CEY58MrMLPNwcWxSCkHSbCpNp+IvwxB48=";
    };
    x86_64-linux = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.37.1/lean-4.37.1-linux.tar.zst";
      hash = "sha256-3TVNjxJBTePKnFMpDHDDj0JyvW1sm2Wdok/TQ4hzvqE=";
    };
    x86_64-darwin = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.37.1/lean-4.37.1-darwin.tar.zst";
      hash = "sha256-7F3njB7ldJto3iMOcYEhHZmreVF7Z01j8F3e7pRoKyc=";
    };
    aarch64-darwin = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.37.1/lean-4.37.1-darwin_aarch64.tar.zst";
      hash = "sha256-DfYSOvf8dWvZ9WiK/r9wDxv2QS2ZflgbJ+NBr7RcinU=";
    };
  };
  inherit (import ./v4.19.0.nix) overlay;
  inherit (import ./v4.27.0.nix) buildLeanPackage;
  inherit (import ./v4.35.0.nix) bootstrap;
}
