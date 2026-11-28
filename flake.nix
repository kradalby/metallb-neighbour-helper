{
  description = "metallb-neighbour-helper";

  # Inputs are tack pins (.tack/pins.toml); `tack update` moves them.
  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack) { overrides = args.tackOverrides or { }; };
      inherit (inputs) nixpkgs flake-utils kranix;
      kn = kranix.lib;
      common = pkgs: {
        inherit pkgs;
        root = ./.;
        pname = "metallb-neighbour-helper";
        version = "0.1.0";
        vendorHash = "sha256-OaxOyAc9ZJAZRdyCpleS8c3J0/mi6QMEI7QWlpHE65s=";
        # go.dev's newest Go; nixpkgs lags it.
        goSource = inputs.go;
        subPackages = [ "cmd/metallb-neighbour-helper" ];
      };
    in
    {
      overlays.default = final: _prev: {
        metallb-neighbour-helper = kn.goBuild (common final);
      };
    }
    # eachDefaultSystem still lists x86_64-darwin, which nixpkgs 26.11 dropped:
    # evaluating any output for it throws.
    // flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ self.overlays.default ];
        };
        common' = common pkgs;
        tools = kn.goDevTools common';
      in
      {
        packages.default = pkgs.metallb-neighbour-helper;
        formatter = kn.formatter common';
        devShells.default = pkgs.mkShell {
          packages = [
            tools.go
            tools.gopls
            tools.gotools
            tools.golangci-lint
            pkgs.gotestsum
          ];
          shellHook = ''
            # Never fetch a toolchain: a go.mod ahead of the pinned Go must be a
            # loud error, not a silent download from go.dev outside the store.
            export GOTOOLCHAIN=local
          '';
        };
        checks = {
          build = pkgs.metallb-neighbour-helper;
          gotest = kn.goTest common';
          golangci-lint = kn.goLint common';
          formatting = kn.goFormat common';
        };
      }
    );
}
