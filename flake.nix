{
  description = "Repro: uv2nix resolves an empty build-system spec for every local package";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    pyproject-nix = {
      url = "github:pyproject-nix/pyproject.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    uv2nix = {
      url = "github:pyproject-nix/uv2nix";
      inputs.pyproject-nix.follows = "pyproject-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      pyproject-nix,
      uv2nix,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      workspace = uv2nix.lib.workspace.loadWorkspace { workspaceRoot = ./.; };
      overlay = workspace.mkPyprojectOverlay { sourcePreference = "wheel"; };

      # Deliberately no pyproject-build-systems overlay: every remote package
      # is a wheel, and the one local package declares its build system
      # (hatchling), which is present in uv.lock.
      pythonSet =
        (pkgs.callPackage pyproject-nix.build.packages {
          python = pkgs.python313;
        }).overrideScope
          overlay;
    in
    {
      packages.${system}.default = pythonSet.mkVirtualEnv "repro-env" workspace.deps.default;
    };
}
