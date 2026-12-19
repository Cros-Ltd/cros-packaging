# cros-packaging

Receitas de empacotamento do Cros a partir das árvores de `cros-shell`,
`cros-helpers` e `cros-session`.

- `tarball/`: `make-tarball.sh glibc` gera o tarball release
  (`cros-<ver>-glibc-x86_64.tar.zst`) com `install.sh`/`uninstall.sh`
  (prefixo `/usr`, idempotentes, `--enable-services` no Void).
- `void/`: template xbps-src local (`srcpkgs/cros/`) para o piloto
  Bluebird — reempacota o tarball; ver `void/README.md`.

Por vir (fora do MVP): apk/cports, flake Nix, moss, PKGBUILD, .deb.

Documentação geral: repositório `cros-docs` (`../cros-docs`).

> Aviso: o MVP congela o Chromium no pin de origem
> (`160.0.8177.0`), sem fixes de segurança automáticos do upstream.
