# cros-bin: Cros desktop shell repackaged from the published release
# tarball (prebuilt Chromium Ash plus the meson-installed helpers and
# session trees). Nothing is compiled; %install only lays out trees.
#
# The eight systemd units are byte-identical copies of
# cros-helpers/systemd/ (see files/systemd/). They are installed but
# never enabled by scriptlets; helpers run as session children by
# default (CROS_HELPERS=auto). The user target
# cros-session.target and the session entry cros.desktop ship inside
# the tarball.
#
# Copr path (not done by automation here; needs the author's Copr
# account): see README.md in this directory. In short,
# `copr-cli buildpkg --name cros-bin fedora/cros-bin.spec` uploads
# this spec plus Source0/Source1.. local files for a scratch build.

%global _description %{expand:
Cros is a Linux desktop for any PC: the Ash shell from Chromium as a
regular Wayland session on a real distro. This package repackages
the published Cros release tarball; nothing is compiled.}

# Stripping the 283 MB shell binary (and its build-id pass) is slow
# and fragile for a repackaged blob; the Void xbps template carries
# the same nostrip decision. No debuginfo package is produced.
%global debug_package %{nil}
%global __os_install_post %{nil}

# Payload: zstd at the default level. The Fedora default compressor
# took over half an hour for this ~1 GiB tree under load; zstd cuts
# that to minutes at a negligible size difference for a -bin repack.
%global _binary_payload zstd
%global _source_payload zstd

Name:           cros-bin
Version:        160.0.8177.0
Release:        1%{?dist}
Summary:        Cros desktop shell: Chromium Ash as a Wayland session (prebuilt tarball)
License:        BSD-3-Clause
URL:            https://github.com/Cros-Ltd/cros-packaging
Provides:       cros = %{version}
Conflicts:      cros cros-git
ExclusiveArch:  x86_64

Source0:        https://github.com/Cros-Ltd/cros-packaging/releases/download/v0.1.0-alpha/cros-%{version}-glibc-x86_64.tar.zst
Source1:        cros-host-bridge.service
Source2:        cros-powerd.service
Source3:        cros-session-manager.service
Source4:        cros-shill-nm-adapter.service
Source5:        cros-shim-spaced.service
Source6:        cros-shim-timedate.service
Source7:        cros-desktop-bridge.service
Source8:        xdg-desktop-portal-cros.service

# Runtime list proven on Fedora (see cros-docs install/fedora.md).
# alsa-lib is mandatory: without libasound.so.2 the shell binary
# dies on load. Fedora names: mesa-libgbm, xorg-x11-server-Xwayland,
# xrdb (own package), dbus-daemon.
Requires:       alsa-lib
Requires:       dbus-daemon
Requires:       NetworkManager
Requires:       pipewire
Requires:       wireplumber
Requires:       mesa-libgbm
Requires:       libinput
Requires:       nss
Requires:       gtk3
Requires:       gtk4
Requires:       xdg-desktop-portal
Requires:       xdg-desktop-portal-gtk
Requires:       xwayland-satellite
Requires:       xorg-x11-server-Xwayland
Requires:       libseat
Requires:       polkit
Requires:       python3-dbus
Requires:       python3-gobject
Requires:       xdg-utils
Requires:       xdg-user-dirs
Requires:       xrdb
Requires:       dejavu-sans-fonts
# Test-only helpers for the nested smoke; not needed at runtime.
Suggests:       weston
Suggests:       wayland-utils

%description
%{_description}

The session entry is /usr/share/wayland-sessions/cros.desktop;
pick "Cros" in the display manager or run cros-session from a TTY.

%prep
%setup -q -c -T
tar --zstd -xf %{SOURCE0}

%build
# Prebuilt tarball: nothing to compile.

%install
cp -a usr etc %{buildroot}/

# Extraction as a user drops the sandbox setuid bit; restore it.
chmod 4755 %{buildroot}/usr/lib/cros-shell/chrome_sandbox

# The runit tree is Void's supervision source; systemd units
# replace it here (same rule as the Arch and Debian packages).
rm -rf %{buildroot}/usr/share/cros/services/runit

install -Dm0644 %{SOURCE1} %{buildroot}%{_unitdir}/cros-host-bridge.service
install -Dm0644 %{SOURCE2} %{buildroot}%{_unitdir}/cros-powerd.service
install -Dm0644 %{SOURCE3} %{buildroot}%{_unitdir}/cros-session-manager.service
install -Dm0644 %{SOURCE4} %{buildroot}%{_unitdir}/cros-shill-nm-adapter.service
install -Dm0644 %{SOURCE5} %{buildroot}%{_unitdir}/cros-shim-spaced.service
install -Dm0644 %{SOURCE6} %{buildroot}%{_unitdir}/cros-shim-timedate.service
install -Dm0644 %{SOURCE7} %{buildroot}%{_userunitdir}/cros-desktop-bridge.service
install -Dm0644 %{SOURCE8} %{buildroot}%{_userunitdir}/xdg-desktop-portal-cros.service

# File manifest for %files. The tree ships files under shared FHS
# directories (/usr/bin, /usr/share/applications, ...) that the
# filesystem package and other packages own; listing those
# directories in %files makes rpm own them too and the install
# conflicts. So %files takes this generated list of files (and
# symlinks) under /usr, minus the systemd units which %files lists
# explicitly, and never lists a shared directory.
find %{buildroot}/usr \( -type f -o -type l \) -print \
  | grep -v '^%{buildroot}/usr/lib/systemd/' \
  | sed 's|^%{buildroot}||' | LC_ALL=C sort > %{_builddir}/cros-filelist.txt
# Directories under the package-owned trees: listed as %dir so the
# erase removes the (mostly empty) directory skeleton too. Without
# them, hundreds of unowned empty dirs survive removal.
find %{buildroot}/usr/lib/cros-shell %{buildroot}/usr/lib/cros \
     %{buildroot}/usr/lib/cros-host-bridge %{buildroot}/usr/share/cros \
     %{buildroot}/usr/share/licenses/cros-shell \
     %{buildroot}/usr/share/licenses/cros-helpers \
     %{buildroot}/usr/share/licenses/cros-session \
     -type d -printf '%%%%dir %p\n' \
  | sed 's|%{buildroot}||g' | LC_ALL=C sort >> %{_builddir}/cros-filelist.txt

%post
systemctl daemon-reload >/dev/null 2>&1 || :
update-desktop-database %{_datadir}/applications >/dev/null 2>&1 || :

%postun
systemctl daemon-reload >/dev/null 2>&1 || :
update-desktop-database %{_datadir}/applications >/dev/null 2>&1 || :

%files -f %{_builddir}/cros-filelist.txt
%config(noreplace) /etc/cros/features.conf
%config(noreplace) /etc/pam.d/cros
%config(noreplace) /etc/pam.d/cros-lock
%{_unitdir}/cros-host-bridge.service
%{_unitdir}/cros-powerd.service
%{_unitdir}/cros-session-manager.service
%{_unitdir}/cros-shill-nm-adapter.service
%{_unitdir}/cros-shim-spaced.service
%{_unitdir}/cros-shim-timedate.service
%{_userunitdir}/cros-desktop-bridge.service
%{_userunitdir}/xdg-desktop-portal-cros.service
%{_userunitdir}/cros-session.target

%changelog
* Tue Dec 22 2026 Cros-Ltd contributors <noreply@github.com> - 160.0.8177.0-1
- Initial Fedora package: repackaged v0.1.0-alpha release tarball
