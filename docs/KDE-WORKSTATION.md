# KDE Plasma 6 Workstation — Glacier

Documentação declarativa da configuração de produtividade orientada a teclado, 10 desktops virtuais e tiling dinâmico no **KDE Plasma 6.8.3 (Wayland)** com **NixOS Flakes + Home Manager + Plasma Manager**.

---

## 1. Estrutura Declarativa

| Módulo | Responsabilidade |
|---|---|
| [home/ragton/default.nix](../home/ragton/default.nix) | Ponto de entrada do Home Manager (importa `./plasma` e `./programs.nix`). |
| [home/ragton/plasma/default.nix](../home/ragton/plasma/default.nix) | Habilita `programs.plasma` (`overrideConfig = false`) e agrega os submódulos. |
| [home/ragton/plasma/desktops.nix](../home/ragton/plasma/desktops.nix) | 10 desktops virtuais nomeados (`Desktop_1`..`Desktop_10`) + animação de troca (`slide`). |
| [home/ragton/plasma/window-management.nix](../home/ragton/plasma/window-management.nix) | Tiling dinâmico via **Krohnkite 0.9.11.0** (Binary Tree como layout principal), gaps, float e exceções; Polonium explicitamente desabilitado. |
| [home/ragton/plasma/shortcuts.nix](../home/ragton/plasma/shortcuts.nix) | Todos os atalhos globais e resolução explícita de conflitos (`kwin`, `plasmashell`, `ksmserver`, `krunner`). |
| [home/ragton/plasma/theme.nix](../home/ragton/plasma/theme.nix) | Tema **macOS Tahoe (Liquid Glass)**: tema do shell, cores, ícones, cursores, decorações Aurorae, motor Kvantum e wallpaper. |
| [home/ragton/plasma/appearance.nix](../home/ragton/plasma/appearance.nix) | Animações rápidas (`0.5x`), efeitos leves na RTX 4060, luz noturna 6500K, foco por mouse, contraste "vidro", KRunner, notificações e `kscreenlocker`. |
| [home/ragton/plasma/applications.nix](../home/ragton/plasma/applications.nix) | Atalhos `Meta+Enter` (Warp Terminal) e `Meta+C` (Hermes Desktop). |
| [modules/desktop/plasma-theme.nix](../modules/desktop/plasma-theme.nix) | Publica os arquivos do tema Tahoe e o motor Kvantum no perfil do sistema (`/run/current-system/sw/share`). |
| [lib/mac-tahoe.nix](../lib/mac-tahoe.nix) | Empacotamento Nix do tema (fontes upstream fixadas por rev). |

---

## 2. Organização dos 10 Desktops Virtuais

| # | ID KWin | Nome | Aplicações sugeridas |
|---|---|---|---|
| 1 | `Desktop_1` | **Trabalho** | RustDesk (`rustdesk`) |
| 2 | `Desktop_2` | **Desenvolvimento** | Warp (`dev.warp.Warp`), Konsole (`org.kde.konsole`), VS Code (`code`) |
| 3 | `Desktop_3` | **Infraestrutura** | Terminais SSH, Tailscale |
| 4 | `Desktop_4` | **Comunicação** | WhatsApp, MicroSIP, e-mail |
| 5 | `Desktop_5` | **Navegação** | Zen Browser (`zen`), Google Chrome (`google-chrome`) |
| 6 | `Desktop_6` | **Virtualização** | Virt-Manager (`virt-manager`) |
| 7 | `Desktop_7` | **IA e LLM** | Claude Code, Codex, Hermes, Antigravity |
| 8 | `Desktop_8` | **Documentação** | Kate, notas, PDFs |
| 9 | `Desktop_9` | **Monitoramento** | Plasma System Monitor (`org.kde.plasma-systemmonitor`), `btop` |
| 10 | `Desktop_10` | **Laboratório** | Testes, containers Podman, experimentos |

> **Sem regras automáticas de área:** os programas abrem na área de trabalho atual. As regras de janela por área foram removidas porque, no KWin 6.8, `ActivationDesktopPolicy = BringToCurrentDesktop` combina `Window::enterDesktop()` (que **anexa** a área atual à lista da janela em vez de trocar) e deixa a janela visível em **duas áreas ao mesmo tempo**. Com `SwitchToOtherDesktop` e sem regras, o KWin move a área de fato.

---

## 3. Mapa Completo de Atalhos

### Áreas de Trabalho Virtuais

| Atalho | Ação |
|---|---|
| `Meta + 1` .. `Meta + 9` | Ir para Desktop 1 .. 9 |
| `Meta + 0` | Ir para Desktop 10 |
| `Shift + Meta + 1` .. `Shift + Meta + 9` | Mover janela ativa para Desktop 1 .. 9 (preserva estado) |
| `Shift + Meta + 0` | Mover janela ativa para Desktop 10 (preserva estado) |

*(Inclui mapeamentos com símbolos Shift do layout BR-ABNT2 e US — ex.: `Meta+!`, `Meta+@`, ..., `Meta+)` — para compatibilidade total no Qt6 Wayland.)*

### Janelas, Aplicações e Sessão

| Atalho | Ação |
|---|---|
| `Meta + Q` (ou `Alt + F4`) | Fechar janela ativa (KWin) |
| `Meta + A` / `Meta + Space` / `Alt + Space` | Abrir KRunner (centralizado, sem terminal) |
| `Meta + Enter` (`Meta + Return`) | Abrir Warp Terminal (`/run/current-system/sw/bin/warp-terminal`) |
| `Meta + F` (ou `Meta + PgUp`) | Alternar maximização da janela |
| `Meta + S` | Fixar/desafixar janela em todas as áreas de trabalho (também disponível no botão de pino na barra de título) |
| `Meta + D` | Mostrar área de trabalho |
| `Meta + Tab` (ou `Alt + Tab`) | Alternar janelas |
| `Meta + Shift + Q` | Bloquear sessão (`ksmserver`) |
| `Meta + Setas` | Quick Tiling nativo do KWin (complementar) |

### Tiling Dinâmico (Krohnkite)

| Atalho | Ação |
|---|---|
| `Meta + H` / `J` / `K` / `L` | Focar janela à esquerda / abaixo / acima / direita |
| `Meta + Shift + H` / `J` / `K` / `L` | Mover janela à esquerda / para baixo / para cima / à direita |
| `Meta + Ctrl + H` / `J` / `K` / `L` | Redimensionar largura / altura do painel |
| `Meta + Shift + Space` | Alternar janela flutuante (float) |
| `Meta + Shift + F` | Alternar float para todas as janelas |
| `Meta + Shift + Enter` | Promover janela para Master |
| `Meta + \` | Alternar layout (Binary Tree → Tile → Monocle → 3-Column → Floating) |
| `Meta + R` | Rotacionar layout |
| `Meta + I` / `Meta + Shift + I` | Aumentar / diminuir número de janelas na área principal |

### Conflitos Resolvidos Explicitamente

* `plasmashell` (`activate task manager entry 1..10`): limpo para liberar `Meta+1..0`.
* `kwin` (`view_actual_size`): limpo para liberar `Meta+0`.
* `plasmashell` (`manage activities` / `next activity`): limpos para liberar `Meta+Q` e `Meta+A`.
* `ksmserver` (`Lock Session`): movido de `Meta+L` para `Meta+Shift+Q` (liberando `Meta+L` para foco à direita).
* `Krohnkite`: `ToggleFloat` movido de `Meta+F` → `Meta+Shift+Space`; `SetMaster` movido de `Meta+Return` → `Meta+Shift+Return`; `Decrease` movido de `Meta+D` → `Meta+Shift+I`.
* `Polonium`: atalhos residuais limpos e script explicitamente mantido desabilitado.

---

## 4. Auditoria de Tiling: Polonium vs. Krohnkite

* **Polonium (`1.2.2`)**: arquivado upstream e incompatível com o KWin **6.8.3** (gera floods de `TypeError` no `kwin_wayland` e travamentos). Mantido explicitamente desabilitado (`Plugins.poloniumEnabled = false`).
* **Krohnkite (`0.9.11.0`, `pkgs.kdePackages.krohnkite`)**: fork mantido ativamente com API nativa do Plasma 6 (`X-Plasma-API-Minimum-Version: 6.0`). Instalado como **única** solução de tiling, configurado com:
  * **Binary Tree** como layout primário (`binaryTreeLayoutOrder = 1`).
  * Espaçamento uniforme de `8px` entre janelas e bordas.
  * Maximização inteligente para janela única (`soleWindowWidth = 100`, `soleWindowHeight = 100`, `soleWindowNoGaps = true`).
  * `floatUtility = true` + `ignoreClass` para diálogos/utilitários (`kcalc`, `spectacle`, `polkit`, `xdg-desktop-portal-kde`, `krunner`, `plasmashell`, `ark`, `filelight`).

---

## 5. Tema macOS Tahoe (Liquid Glass)

O visual "vidro líquido" do macOS Tahoe 26, aplicado no Plasma 6.8.3.

### O que é aplicado

| Componente | Valor | Onde |
|---|---|---|
| Tema do shell (widgets/painel) | `MacTahoe-Dark` | `programs.plasma.workspace.theme` |
| Schema de cores | `MacTahoeDark` | `programs.plasma.workspace.colorScheme` |
| Ícones | `MacTahoe-dark` | `programs.plasma.workspace.iconTheme` |
| Cursores | `MacTahoe-dark` (24px) | `programs.plasma.workspace.cursor` |
| Estilo dos widgets Qt | `kvantum-dark` | `programs.plasma.workspace.widgetStyle` |
| Decorações de janela | Aurorae `MacTahoe-Dark` (tráfego de luz) | `programs.plasma.workspace.windowDecorations` |
| Wallpaper | Tahoe 3840×2160 (fixado no store) | `programs.plasma.workspace.wallpaper` |
| Botões de janela | fechar, minimizar, maximizar à esquerda | `programs.plasma.kwin.titlebarButtons` |

### Onde os arquivos ficam

* `lib/mac-tahoe.nix` empacota o tema a partir dos repositórios upstream do autor,
  fixados por `rev` (URL estável e hash reprodutível):
  * `vinceliuice/MacTahoe-kde` → cores, tema do Plasma, Look-and-Feel, Aurorae, wallpaper, tema Kvantum.
  * `vinceliuice/MacTahoe-icon-theme` → ícones `MacTahoe`, `MacTahoe-light`, `MacTahoe-dark` e cursores.
* Os pacotes são publicados no perfil do sistema (`/run/current-system/sw/share`), que já
  está no `XDG_DATA_DIRS` — por isso o Plasma encontra tudo sem copiar arquivos para o `home`.
* O motor de widgets (`kdePackages.qtstyleplugin-kvantum`) entra no mesmo perfil; o Qt
  descobre o plugin de estilo pelos diretórios derivados do `PATH`.
* O Kvantum lê o tema em `~/.config/Kvantum`: `kvantum.kvconfig` escolhe `MacTahoe` e a
  pasta `MacTahoe/` traz a variante escura (`MacTahoeDark.kvconfig`) usada pelo estilo `kvantum-dark`.

> **Nota:** os links de download do KDE Look usam JWT com expiração (~1h) e não servem como
> fonte para o Nix; por isso o tema vem do GitHub upstream por `rev`.

### Ajustes manuais que foram fixados

| Ajuste | Valor | Origem |
|---|---|---|
| Política de foco | `FocusFollowsMouse`, atraso 400 ms | `kwinrc` → `configFile.kwinrc.Windows` |
| Prevention level / desktop policy | `2` / `BringToCurrentDesktop` | `kwinrc` |
| Rodinha na barra de título | `Change Opacity` | `kwinrc` → `MouseBindings` |
| Luz noturna | constante, 6500 K | `kwin.nightLight` |
| Blur | força 4, ruído 4, saturação 256 | `kwin.effects.blur` + `configFile.kwinrc` |
| Contraste do "vidro" | `contrast = 10`, `frameContrast = 0.2` | `configFile.kdeglobals.KDE` |
| Diálogo de arquivos | `DetailTree`, mostra ocultos, ordenação por data | `configFile.kdeglobals` |
| Escala do XWayland | `1` | `configFile.kwinrc.Xwayland` |

> O painel (`plasma-org.kde.plasma.desktop-appletsrc`) e os ajustes de monitor continuam
> **fora** do declarativo: `overrideConfig = false` preserva o que foi feito à mão.

---

## 6. Dependências Instaladas

* `pkgs.kdePackages.krohnkite` — única solução de tiling (Polonium desabilitado).
* `pkgs.kdePackages.qtstyleplugin-kvantum` — motor de widgets Qt (estilos `kvantum` / `kvantum-dark`).
* `mac-tahoe-plasma-theme` e `mac-tahoe-icon-theme` — tema macOS Tahoe (cores, shell, decorações, ícones, cursores, wallpaper).

---

## 7. Como Modificar Atalhos Futuramente

1. Edite [home/ragton/plasma/shortcuts.nix](../home/ragton/plasma/shortcuts.nix) (ou [applications.nix](../home/ragton/plasma/applications.nix) para lançadores de apps).
2. Teste a avaliação/build sem aplicar:
   ```bash
   nh os build .
   ```
3. Aplique:
   ```bash
   nh os switch .
   ```
4. Caso algum atalho ou script do KWin não recarregue na sessão atual, encerre a sessão do Plasma (logout/login).

---

## 8. Como Reverter Alterações

Os arquivos originais foram preservados em `backups/pre-plasma-workstation-2026-11-21/`:

```bash
# Opção 1: Reverter para a geração anterior do NixOS
sudo nixos-rebuild switch --rollback

# Opção 2: Restaurar os arquivos de configuração originais do backup
BACKUP=/home/ragton/.config-rag/backups/pre-plasma-workstation-2026-11-21
cp -a "$BACKUP/default.nix" /home/ragton/.config-rag/home/ragton/default.nix
cp -a "$BACKUP/plasma.nix" /home/ragton/.config-rag/home/ragton/plasma.nix
rm -rf /home/ragton/.config-rag/home/ragton/plasma
cp -a "$BACKUP/kglobalshortcutsrc" ~/.config/kglobalshortcutsrc
cp -a "$BACKUP/kwinrc" ~/.config/kwinrc
sudo nixos-rebuild switch --flake /home/ragton/.config-rag
```
