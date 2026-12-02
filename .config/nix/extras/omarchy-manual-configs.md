# Omarchy resources and configs


1. `strata` file manager (replace default)

```sh
curl -fsSL https://raw.githubusercontent.com/lgse/strata/main/install.sh | bash
/home/jeridf/.local/bin/strata # interactive installer, sets defaults
```

2. `omapdf` better PDF/EPUB reader and annotator

Ensure that GPU driver is installed and working.

```sh
sudo pacman -S vulkan-swrast vulkan-tools # install gpu driver
vulkaninfo --summary

wget https://github.com/qwlp/omapdf/releases/download/v0.0.12/omapdf-linux-aarch64 # note the latest version
chmod +x omapdf-linux-aarch64
./omapdf-linux-aarch64 paper.pdf
```

To set `omapdf` as the default PDF/EPUB reader, the exec needs to be accessible in the `desktop-database`.

```sh
mkdir -p ~/.local/share/applications
cp ~/.cache/omapdf/runtime/*/share/applications/io.omapdf.desktop ~/.local/share/applications/
update-desktop-database ~/.local/share/applications

xdg-mime default io.omapdf.desktop application/pdf

xdg-mime default io.omapdf.desktop application/epub+zip

# check

xdg-mime query default application/pdf
xdg-mime query default application/epub+zip
```


