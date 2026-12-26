# Tema "macOS Tahoe" (look Liquid Glass) empacotado para o Plasma 6.
#
# Os links do KDE Look usam JWT com expiração (~1h) e não são utilizáveis
# como fetchers do Nix. Por isso o tema vem dos repositórios upstream do
# autor, fixados por rev (URL estável e hash reprodutível):
#   https://github.com/vinceliuice/MacTahoe-kde
#   https://github.com/vinceliuice/MacTahoe-icon-theme
{ pkgs }:

let
  kdeSource = pkgs.fetchFromGitHub {
    owner = "vinceliuice";
    repo = "MacTahoe-kde";
    rev = "cbf6a1f71b591d143184855d62f6272ce533e7c3";
    hash = "sha256-atdHgr9pCfg/VE8GGWF+4MZu6nRmVCz9TiylVATAwzs=";
  };

  iconSource = pkgs.fetchFromGitHub {
    owner = "vinceliuice";
    repo = "MacTahoe-icon-theme";
    rev = "839848b9a8a38a92a6936e30c4abe35cc6f2546d";
    hash = "sha256-NAahlBOYub0QlqkYStamoCbyWh+H5JG/iFm4Ws9EU3A=";
  };
in
{
  # Schema de cores, tema do Plasma, Look-and-Feel, decorações Aurorae
  # (tráfego de luz do macOS), wallpaper e tema do motor Kvantum.
  plasmaTheme = pkgs.runCommand "mac-tahoe-plasma-theme" { } ''
    mkdir -p "$out/share/color-schemes" \
             "$out/share/plasma/desktoptheme" \
             "$out/share/plasma/look-and-feel" \
             "$out/share/aurorae/themes" \
             "$out/share/wallpapers" \
             "$out/share/Kvantum"

    cp ${kdeSource}/color-schemes/MacTahoeDark.colors "$out/share/color-schemes/"
    cp ${kdeSource}/color-schemes/MacTahoeLight.colors "$out/share/color-schemes/"

    cp -r ${kdeSource}/plasma/desktoptheme/MacTahoe-Dark "$out/share/plasma/desktoptheme/"
    # Os diretórios copiados do store vêm somente-leitura (555).
    chmod -R u+w "$out/share/plasma/desktoptheme/MacTahoe-Dark"
    cp -r ${kdeSource}/plasma/desktoptheme/icons "$out/share/plasma/desktoptheme/MacTahoe-Dark/icons"

    cp -r ${kdeSource}/plasma/look-and-feel/com.github.vinceliuice.MacTahoe-Dark \
      "$out/share/plasma/look-and-feel/"

    cp -r ${kdeSource}/Kvantum/MacTahoe "$out/share/Kvantum/"

    cp -r ${kdeSource}/wallpapers/MacTahoe-Dark "$out/share/wallpapers/"
    cp -r ${kdeSource}/wallpapers/MacTahoe "$out/share/wallpapers/"

    # Decorações de janela no estilo macOS via Aurorae.
    themeDir="$out/share/aurorae/themes/MacTahoe-Dark"
    mkdir -p "$themeDir"
    cp ${kdeSource}/aurorae/MacTahoe-Dark/*.svg "$themeDir/"
    cp ${kdeSource}/aurorae/icons-Dark/*.svg "$themeDir/"
    cp ${kdeSource}/aurorae/Darkrc "$themeDir/MacTahoe-Darkrc"
    cp ${kdeSource}/aurorae/metadata.desktop "$themeDir/"
    cp ${kdeSource}/aurorae/metadata.json "$themeDir/"
    sed -i "s/theme_name/MacTahoe-Dark/g" "$themeDir/metadata.desktop" "$themeDir/metadata.json"
  '';

  # Tema de ícones (MacTahoe, MacTahoe-light, MacTahoe-dark) com os cursores
  # MacTahoe embutidos, gerado pelo install.sh upstream.
  iconTheme = pkgs.runCommand "mac-tahoe-icon-theme" { } ''
    mkdir -p "$out/share/icons" work
    cp -r ${iconSource}/. work/
    chmod -R u+w work

    # gtk-update-icon-cache não existe no sandbox e o install.sh aborta sem ele.
    mkdir -p work/bin
    printf '#!/bin/sh\nexit 0\n' > work/bin/gtk-update-icon-cache
    chmod +x work/bin/gtk-update-icon-cache

    cd work
    # O Nix exporta `name` no ambiente dos builders; sem --name o install.sh
    # usaria o nome do pacote em vez de "MacTahoe".
    PATH="$PWD/bin:$PATH" bash install.sh -d "$out/share/icons" -n MacTahoe -t default

    for variant in MacTahoe MacTahoe-light MacTahoe-dark; do
      test -d "$out/share/icons/$variant"
      test -f "$out/share/icons/$variant/index.theme"
    done
    test -d "$out/share/icons/MacTahoe-dark/cursors"
  '';
}
