# uv2nix repro: empty build-system spec resolved for every local package

Minimal reproducer for a guard bug in uv2nix's extra-build-dependencies
support (introduced in
[`afe62f1e97`](https://github.com/pyproject-nix/uv2nix/commit/afe62f1e97)).

`mkPackageExtraBuildDependencies` returns an attrset (`{ }` when no extra
build dependencies are configured), but the local-package builder guards it
against a list
([`lib/build.nix:262`](https://github.com/pyproject-nix/uv2nix/blob/2f698e4b5a3c6004edaf051543542f18a36afe77/lib/build.nix#L262)):

```nix
++ optionals (package-extra-build-dependencies != [ ]) (
  resolveBuildSystem package-extra-build-dependencies
);
```

An attrset is never equal to `[ ]`, so every local package calls
`resolveBuildSystem { }`, which pyproject.nix resolves to its
`{ setuptools, wheel }` PEP 517 fallback. The remote-package builder from the
same commit has the correct `!= { }`
([`lib/build.nix:509`](https://github.com/pyproject-nix/uv2nix/blob/2f698e4b5a3c6004edaf051543542f18a36afe77/lib/build.nix#L509)).

With the standard `pyproject-build-systems` overlay this is silent (setuptools
and wheel get added to every local package's `nativeBuildInputs`). Without it —
this flake: wheels-only closure, no setuptools in `uv.lock`, the one local
package declaring hatchling (present in the lock) as its build system —
evaluation fails:

```console
$ nix build
...
       … while evaluating attribute 'NIX_PYPROJECT_DEPS' of derivation 'repro-env'
...
       error: attribute 'setuptools' missing
       at «github:pyproject-nix/pyproject.nix/7af23cfe»/build/lib/resolvers.nix:35:17:
           34|         let
           35|           pkg = set.${name};
             |                 ^
```

## Verifying the fix

Changing `!= [ ]` to `!= { }` at `lib/build.nix:262` makes this flake build:

```console
$ git clone https://github.com/pyproject-nix/uv2nix /tmp/uv2nix-patched
$ sed -i '262s/!= \[ \]/!= { }/' /tmp/uv2nix-patched/lib/build.nix
$ nix build --override-input uv2nix path:/tmp/uv2nix-patched --no-write-lock-file
$ ls result/bin
```

## Layout

- `pyproject.toml` — one package, hatchling doubling as a runtime dependency
  so the declared build system is resolvable from `uv.lock` without the
  build-systems overlay
- `uv.lock` — 6 packages, all with wheels, zero setuptools
- `flake.nix` — the plain uv2nix setup, deliberately without
  `pyproject-build-systems`

Inputs locked at uv2nix `2f698e4b`, pyproject.nix `7af23cfe`,
nixpkgs `65179426` (nixos-unstable).
