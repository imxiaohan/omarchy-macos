# Maintainer: imxiaohan
# Patched hyprswitch 6.1.1 for Hyprland 0.57.x, as used by omarchy-super-tab-switcher.
# Build: makepkg -si   (or: omarchy pkg aur add hyprswitch-0.57 once it is in the AUR)
pkgname=hyprswitch-0.57
pkgver=6.1.1
pkgrel=1
pkgdesc='hyprswitch 6.1.1 patched for Hyprland 0.57.x (window switcher used by omarchy-super-tab-switcher)'
arch=('x86_64')
url='https://github.com/imxiaohan/omarchy-super-tab-switcher'
license=('MIT')
depends=('gcc-libs' 'glibc' 'gtk4' 'gtk4-layer-shell')
makedepends=('git' 'cargo' 'pkgconf')
provides=('hyprswitch')
conflicts=('hyprswitch')
source=("git+https://github.com/egnrse/hyprswitch#tag=v$pkgver"
        "hyprswitch-v6.1.1-hyprland-0.57.patch")
sha256sums=('SKIP' 'SKIP')

prepare() {
  cd "$srcdir/hyprswitch"
  git apply "$srcdir/hyprswitch-v6.1.1-hyprland-0.57.patch"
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
