# Guild Hall public preview

This fork builds the Windows client from the public source snapshot. Keep all private deployment data, internal specifications, signing materials and credentials out of the repository and CI logs.

- Generate the contracts, design resources and translations with `make gen` before building. Do not commit generated code.
- Run `dotnet test windows/tests/GuildHall.Core.Tests -c Release` for the core and packaging checks.
- The Windows preview workflow builds unsigned x64 and ARM64 MSIX files on a Windows runner, validates their manifests and publishes SHA-256 files. These are internal test packages. No production signing or automatic updates are configured here.
- Keep changes on focused branches. Review installation, runtime behavior and signing separately before a public release.
