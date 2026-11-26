# Maintainer: imxiaohan
# Patched hyprswitch 5.0.0 for Hyprland 0.56.x, as used by omarchy-super-tab-switcher.
# Build: makepkg -si   (or: omarchy pkg aur add hyprswitch-0.56 once it is in the AUR)
pkgname=hyprswitch-0.56
pkgver=5.0.0
pkgrel=1
pkgdesc='hyprswitch 5.0.0 patched for Hyprland 0.56.x (window switcher used by omarchy-super-tab-switcher)'
arch=('x86_64')
url='https://github.com/imxiaohan/omarchy-super-tab-switcher'
license=('MIT')
depends=('gcc-libs' 'glibc' 'gtk4' 'gtk4-layer-shell')
makedepends=('git' 'cargo' 'pkgconf')
provides=('hyprswitch')
conflicts=('hyprswitch')
source=("git+https://github.com/egnrse/hyprswitch#tag=v$pkgver"
        "hyprswitch-v5.0.0-hyprland-0.56.patch")
sha256sums=('SKIP' 'SKIP')

prepare() {
  cd "$srcdir/hyprswitch"
  git apply "$srcdir/hyprswitch-v5.0.0-hyprland-0.56.patch"
}

build() {
  cd "$srcdir/hyprswitch"
  cargo build --release --locked --frozen
}

package() {
  cd "$srcdir/hyprswitch"
  install -Dm755 target/release/hyprswitch "$pkgdir/usr/bin/hyprswitch"
  install -Dm644 LICENSE "$pkgdir/usr/share/licenses/$pkgname/LICENSE.hyprswitch"
}
