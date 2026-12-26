# RAGton KDE Workstation (`Glacier`)

Configuração NixOS Flake modular para workstation **AMD Ryzen 7 9700X + NVIDIA RTX 4060 (16 GB RAM)**, com KDE Plasma 6, Home Manager, `plasma-manager`, `nh` e Zsh + Powerlevel10k.

## Estrutura do repositório

- `flake.nix` — inputs, formatter (`nixfmt`) e saída `nixosConfigurations.Glacier` (com alias `workstation`).
- `hosts/workstation/` — configuração do host `Glacier`, `hardware-configuration.nix` e otimizações Btrfs (`compress=zstd`, `noatime`, `autoScrub`).
- `modules/core/` — bootloader (`systemd-boot` com limite de 15 gerações + `fwupd`), memória (`zramSwap`, `sysctl`, `earlyoom`), Nix (`nh`, `nix-ld`, `auto-optimise-store`), locale, rede (NetworkManager, Tailscale) e usuário (`zsh` como shell padrão).
- `modules/desktop/` — KDE Plasma 6 + SDDM Wayland, Polkit, KDE Connect e Nerd Fonts (`MesloLGS` / `JetBrainsMono`).
- `modules/hardware/` — microcode AMD e driver NVIDIA open kernel module (`RTX 4060 / Ada`).
- `modules/services/` — PipeWire/WirePlumber, Bluetooth, KVM/libvirt + virt-manager e Podman (com compatibilidade Docker).
- `modules/applications/` — pacotes base, Warp, AnyDesk, VS Code, MicroSIP (`microsip-qt`), Steam (GameMode/Gamescope) e Lutris/Wine.
- `modules/ai/` — Claude Code, Codex, MiniMax Code (`mcode`), Hermes Agent (+ Desktop GUI) e Hindsight local (`hindsight-embed` / `uv`).
- `home/ragton/` — Home Manager (`plasma-manager` + stack CLI: Zsh, Powerlevel10k, `fzf`, `zoxide`, `eza`, `bat`, `delta`, `direnv` + `nix-direnv`).
- Hermes Bot Screen — TigerVNC/Xvnc e Xfce core mínimos declarados em `modules/ai/hermes.nix`; skill operacional versionada em `.agents/skills/bot-screen/`.

## Uso no dia a dia

Com o `nh` habilitado (e a config alinhada ao hostname `Glacier`):

```bash
# Aplicar alterações (ou usar o alias `rebuild`)
nh os switch

# Atualizar flake.lock e aplicar (ou usar o alias `update`)
nh os switch --update

# Testar build sem ativar
nh os build

# Formatar arquivos .nix
nix fmt
```

O Bot Screen fica desligado até ser iniciado no painel **Screen** do Hermes
Desktop ou com `hermes computer-use screen start`. O desligamento por inatividade
continua ativo para evitar manter o desktop virtual consumindo memória.

Alternativa clássica com `nixos-rebuild`:

```bash
sudo nixos-rebuild switch --flake .
```

## Powerlevel10k

Na primeira vez que abrir um terminal Zsh sem `~/.p10k.zsh`, o assistente interativo do Powerlevel10k será iniciado automaticamente. Para reconfigurar depois:

```bash
p10k configure
```

No Konsole / Warp / VS Code, selecione **MesloLGS Nerd Font** ou **JetBrainsMono Nerd Font** para renderizar todos os ícones corretamente.
