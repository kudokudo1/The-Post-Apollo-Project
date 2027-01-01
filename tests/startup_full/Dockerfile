# Build only dependencies here. Actual benchmark runtime gets no network,
# no host services, no writable checkout and no operator profile.
FROM fedora:44
RUN dnf install -y --setopt=install_weak_deps=False dnf5-plugins && \
    dnf copr enable -y errornointernet/quickshell && \
    dnf install -y --setopt=install_weak_deps=False \
      quickshell qt6-qtbase-gui qt6-qtdeclarative qt6-qtmultimedia qt6-qt5compat \
      qt6-qtsvg qt6-qtwayland qt6-qtwebengine sway util-linux mesa-dri-drivers \
      dbus-daemon python3 python3-gobject python3-cairo gobject-introspection \
      gtk3 gtk-layer-shell NetworkManager-libnm git procps-ng util-linux-core \
      dejavu-sans-fonts shadow-utils gcc wayland-devel pkgconf-pkg-config && \
    dnf clean all && dbus-uuidgen --ensure && useradd -m -u 1000 benchmark
USER benchmark
WORKDIR /tmp
