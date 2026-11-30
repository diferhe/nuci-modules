{
  description = "Typed OpenWrt UCI options (openwrt.*) for nuci";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nuci = {
      url = "github:lonerOrz/openwrt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nuci,
    }:
    let
      inherit (nixpkgs) lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      # Import next to your configuration in anything that evaluates nuci's
      # module options (nuci's `writeUci` / `buildFirmware`).
      openwrtModules.default = ./modules;

      lib = {
        # nuci's Nix library (writeUci, buildFirmware, nuci package) for `pkgs`.
        nuciFor = pkgs: pkgs.callPackage "${nuci}/nix" { };

        # writeUci with the typed modules already imported:
        #   (nuci-modules.lib.writeUci pkgs ./router.nix).command
        writeUci =
          pkgs: configuration:
          (self.lib.nuciFor pkgs).writeUci {
            imports = [
              self.openwrtModules.default
              configuration
            ];
          };

        # Just the evaluated `uci.settings`, handy for inspection and tests.
        evalSettings =
          pkgs: configuration:
          (lib.evalModules {
            modules = [
              { _module.args.pkgs = pkgs; }
              "${nuci}/nix/module-options.nix"
              self.openwrtModules.default
              configuration
            ];
          }).config.uci.settings;
      };

      checks = forAllSystems (pkgs: {
        eval = import ./tests {
          inherit pkgs;
          inherit (self.lib) evalSettings;
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
