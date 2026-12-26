# NixOS no Samsung Galaxy Book Go (`NP340XLA` / `BA68-12860A`)

Guia técnico para adaptar e gerar uma ISO bootável `aarch64-linux` (NixOS) para o **Samsung Galaxy Book Go** (Qualcomm **Snapdragon 7c Gen 2 / `sc7180`**).

- **Usuário configurado:** `mateus`
- **Hostname configurado:** `galaxy` (alias `GALAXY`)
- **Arquitetura:** `aarch64-linux`

---

## 1. Por que a ISO oficial do NixOS não dá boot?

A ISO oficial `aarch64-linux` do NixOS assume um ambiente UEFI genérico com ACPI padrão (como servidores ARM ou VMs). No **Galaxy Book Go (`NP340XLA`)**, isso falha por três motivos principais:

1. **Bug/Crash de ACPI com SMMU:** Ao iniciar via ACPI genérico, o kernel reinicia imediatamente quando o driver **SMMU** (System Memory Management Unit) carrega. Sem o SMMU, USB, teclado interno e outros periféricos não funcionam.
2. **Necessidade de Device Tree (`.dtb`):** O kernel Linux mainline ainda não traz um `.dtb` oficial perfeito out-of-the-box para todas as revisões da placa `BA68-12860A` (`NP340XLA`). É necessário injetar um `.dtb` da comunidade (adaptado do `sc7180` / Acer Aspire 1 / Galaxy Book Go) no boot UEFI usando **`dtbloader`** (`TravMurav/dtbloader`).
3. **Firmwares proprietários e módulos no `initrd`:** Storage UFS, controladores `geni` (I2C/SPI para teclado/touchpad), clocks (`gcc_sc7180`, `dispcc_sc7180`, `gpucc_sc7180`) e firmwares Qualcomm precisam estar presentes já no `initrd` ou em `/lib/firmware/qcom/sc7180/samsung/galaxy-book-go/`.

---

## 2. O que foi criado neste repositório

- `modules/hardware/galaxy-book-go.nix` — kernel `linuxPackages_latest`, parâmetros `clk_ignore_unused pd_ignore_unused arm64.nopauth earlycon=efifb efi=novamap`, módulos críticos no `initrd`, `hardware.enableAllFirmware`, Adreno/Mesa (`hardware.graphics`), `hardware.deviceTree` e `canTouchEfiVariables = false`.
- `hosts/galaxy/default.nix` — host `galaxy` (sem módulos exclusivos de `x86_64`, como AMD/NVIDIA/Steam/Lutris/DaVinci/MicroSIP).
- `hosts/galaxy/iso.nix` — perfil de ISO bootável UEFI/USB (`nixos-galaxy-book-go-aarch64.iso`) com login automático para `mateus`, `sudo` sem senha e ferramentas de diagnóstico (`dtc`, `usbutils`, `pciutils`, `efibootmgr`, `parted`, etc.).
- `flake.nix` — atualizado com `username = "mateus"` e os outputs:
  - `packages.aarch64-linux.galaxy-iso`
  - `nixosConfigurations.galaxy` / `nixosConfigurations.GALAXY`
  - `nixosConfigurations.galaxy-iso`

---

## 3. Como gerar a ISO

Em uma máquina NixOS `aarch64-linux` (ou em um host `x86_64-linux` com `boot.binfmt.emulatedSystems = [ "aarch64-linux" ];` / GitHub Actions com runner `ubuntu-24.04-arm`):

```bash
nix build .#packages.aarch64-linux.galaxy-iso
```

O arquivo `.iso` será gerado em `./result/iso/nixos-galaxy-book-go-aarch64-*.iso`.

Para gravar no pendrive (Linux):

```bash
sudo dd if=./result/iso/nixos-galaxy-book-go-aarch64-*.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

---

## 4. Injetando o Device Tree (`.dtb`) e Firmwares

1. **Obter o `.dtb` / `.dts` da comunidade:**
   - [velvet-os/imagebuilder](https://github.com/velvet-os/imagebuilder) (`systems/snapdragon_7c_woa`)
   - [xbill9/linux-arm-adventures](https://github.com/xbill9/linux-arm-adventures)
   - [TravMurav/dtbloader](https://github.com/TravMurav/dtbloader) (driver EFI para injetar o `.dtb` no UEFI do Windows-on-ARM)
2. Coloque o arquivo compilado em `hosts/galaxy/dtb/sc7180-samsung-galaxy-book-go.dtb` e descomente o bloco `hardware.deviceTree` em `modules/hardware/galaxy-book-go.nix`.
3. **Extração de firmwares do Windows ARM:** Antes de formatar o Windows original, faça backup dos firmwares da pasta de drivers Qualcomm (`qc*.mbn`, `board-2.bin`, calibração de áudio/Wi-Fi) e coloque em `/lib/firmware/qcom/sc7180/samsung/galaxy-book-go/`.

---

## 5. Atalhos de BIOS e Boot no Samsung Galaxy Book Go

- **Entrar na BIOS/UEFI:** pressione **`F2`** repetidamente logo após ligar (desative o **Secure Boot** antes de dar boot na ISO).
- **Menu de Boot (USB):** pressione **`F10`** repetidamente logo após ligar. (O firmware UEFI do Galaxy Book Go pode ser exigente com alguns pendrives; prefira pendrives USB 3.0 de boa qualidade.)
