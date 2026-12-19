# Void Linux (xbps) — piloto Bluebird

`srcpkgs/cros/` é um template xbps-src local (não vai para o upstream):
reempacota o tarball glibc (`tarball/make-tarball.sh glibc`) num
`cros-160.0.8177.0_2.x86_64.xbps` com serviços runit.

## Build (dentro do container `cros-void`)

```sh
# uma vez: checkout + bootstrap
git clone --depth 1 https://github.com/void-linux/void-packages \
  ~/Developer/Cros/Build/void-packages
cd ~/Developer/Cros/Build/void-packages
./xbps-src binary-bootstrap

# a cada build: tarball fresco, template, distfile, pacote
../../Repos/cros-packaging/tarball/make-tarball.sh glibc
rm -rf srcpkgs/cros
cp -a ~/Developer/Cros/Repos/cros-packaging/void/srcpkgs/cros srcpkgs/cros
mkdir -p hostdir/sources/cros-160.0.8177.0
cp -a ~/Developer/Cros/Build/dist/cros-160.0.8177.0-glibc-x86_64.tar.zst \
  hostdir/sources/cros-160.0.8177.0/
./xbps-src pkg cros
cp hostdir/binpkgs/cros-*.xbps ~/Developer/Cros/Build/dist/
```

Notas:

- O `distfiles` do template é um `file://` para o tarball em
  `Build/dist/`, mas o fetch do xbps-src não enxerga `/home`; por
  isso o tarball é pré-posicionado em `hostdir/sources/` (o hook
  aceita o arquivo se o sha256 bater com o `checksum`). O checksum
  precisa ser atualizado no template a cada rebuild do tarball
  (`sha256sum`).
- `files/` espelha os seis serviços runit de sistema do
  `cros-helpers/runit/` (só os que têm `log/`); se eles mudarem,
  recopie e confira com `diff -r`.
- Dependências de biblioteca (NEEDED do `chrome`) são detectadas
  sozinhas pelo xbps-src; o `depends` do template lista só o que o
  scan ELF não vê (daemons, portal, python, GL, fontes).
- Serviços são instalados desligados em `/etc/sv/`; ligar é um
  `ln -s` manual no alvo (ver `cros-docs/install/void.md`).

Instalação e rollback no Bluebird: `cros-docs/install/void.md`.
