# Void Linux (xbps) — piloto Bluebird

`srcpkgs/cros/` é um template xbps-src local (não vai para o upstream):
reempacota o tarball glibc de release num pacote `cros` com serviços
runit.

## Build (dentro do container `cros-void`)

O caminho padrão busca o tarball publicado: o `distfiles` do template
aponta para o GitHub Release `v0.1.0-alpha` de cros-packaging, com o
`checksum` pinado. Com rede, basta o `./xbps-src pkg cros`:

```sh
# uma vez: checkout + bootstrap (numa árvore void-packages sua)
git clone --depth 1 https://github.com/void-linux/void-packages \
  /caminho/para/void-packages
cd /caminho/para/void-packages
./xbps-src binary-bootstrap

# a cada build: template fresco + pacote
rm -rf srcpkgs/cros
cp -a /caminho/para/cros-packaging/void/srcpkgs/cros srcpkgs/cros
./xbps-src pkg cros
```

Override de build local (tarball reconstruído, sem publicar): gere o
tarball com `tarball/make-tarball.sh glibc`, atualize o `checksum` do
template com o novo `sha256sum` e pré-posicione o arquivo — o fetch do
xbps-src não enxerga o seu diretório pessoal, e o hook aceita o arquivo
se o sha256 bater:

```sh
mkdir -p hostdir/sources/cros-160.0.8177.0
cp -a /caminho/para/cros-160.0.8177.0-glibc-x86_64.tar.zst \
  hostdir/sources/cros-160.0.8177.0/
./xbps-src pkg cros
```

Notas:

- `files/` espelha os seis serviços runit de sistema do
  `cros-helpers/runit/` (só os que têm `log/`); se eles mudarem,
  recopie e confira com `diff -r`.
- Dependências de biblioteca (NEEDED do `chrome`, incl. `alsa-lib`)
  são detectadas sozinhas pelo xbps-src; o `depends` do template lista
  só o que o scan ELF não vê (daemons, portal, python, GL, fontes) —
  mais `alsa-lib` explícito como cinto e suspensório.
- Serviços são instalados desligados em `/etc/sv/`; ligar é um
  `ln -s` manual no alvo (ver `cros-docs/install/void.md`).

Instalação e rollback no Bluebird: `cros-docs/install/void.md`.
