# Proposta de integração Nix — serviço `hindsight.service` no fork `hindsight-auradesk`

Data: 2026-11-29 · **Status: PROPOSTA — nada foi aplicado.** O flake Nix de
`/home/ragton/.config-rag` não foi modificado.

Arquivos afetados (quando autorizado):

1. `modules/ai/hindsight.nix` — novos wrappers de sistema.
2. `home/ragton/hindsight.nix` — troca dos `ExecStart`/`ExecStop` da unit de usuário.

A lógica dos wrappers **não** é duplicada no Nix: ela vive em
`/home/ragton/Projetos/hindsight-auradesk/scripts/service/` (versionada junto do fork) e o Nix
apenas a expõe em `/run/current-system/sw/bin`.

---

## 1. Pré-requisitos (fora do Nix, executados antes do cutover)

```bash
# 1) commitar a Aura no fork (hoje o working tree tem 67 arquivos modificados)
cd /home/ragton/Projetos/hindsight-auradesk
git add -A && git commit -m "feat(aura): engine de memória + migration d8db3b253158"

# 2) (re)provisionar o ambiente de serviço imutável
scripts/service/provision-service-venv.sh --rebuild
#    → /home/ragton/.local/share/hindsight-auradesk/service-venv
#    → API do checkout (editável) + hindsight-embed em wheel não editável
#    → torch 2.15.0+cu132, sentence-transformers 6.2.0, safetensors 0.8.0

# 3) backup fresco antes do cutover
```

O ambiente de serviço **não** é compartilhado com a instalação oficial (que vive no cache do
`uvx`, em `~/.cache/uv/archive-v0/*`) nem com o venv de desenvolvimento do fork
(`<fork>/.venv`), que pode ser podado por comandos `uv sync` de desenvolvimento.

---

## 2. `modules/ai/hindsight.nix` (proposta)

Diff proposto — nenhuma linha existente é removida; os wrappers oficiais
(`hindsight-start`/`hindsight-stop`/`hindsight-status`) permanecem para rollback.

```diff
--- a/modules/ai/hindsight.nix
+++ b/modules/ai/hindsight.nix
@@
   hindsightStatus = pkgs.writeShellApplication {
     name = "hindsight-status";
     runtimeInputs = [ pkgs.uv ];
     text = ''
       ${envSetup}
       PROFILE="''${1:-local}"
       exec uvx hindsight-embed@latest -p "$PROFILE" daemon status
     '';
   };
+
+  # --- Fork hindsight-auradesk -------------------------------------------------
+  # O serviço do fork roda a API do checkout local a partir de um venv dedicado e
+  # imutável. Os wrappersofficial baseados em `uvx hindsight-embed@latest`
+  # continuam no sistema para permitir o rollback.
+  hindsightForkRoot = "/home/ragton/Projetos/hindsight-auradesk";
+
+  hindsightStartFork = pkgs.writeShellApplication {
+    name = "hindsight-start-fork";
+    runtimeInputs = [ pkgs.bash pkgs.coreutils pkgs.git ];
+    text = ''
+      export PATH="${hindsightForkRoot}/scripts/service:$PATH"
+      exec ${hindsightForkRoot}/scripts/service/hindsight-start-fork "''${1:-local}"
+    '';
+  };
+
+  hindsightStopFork = pkgs.writeShellApplication {
+    name = "hindsight-stop-fork";
+    runtimeInputs = [ pkgs.bash pkgs.coreutils pkgs.git ];
+    text = ''
+      export PATH="${hindsightForkRoot}/scripts/service:$PATH"
+      exec ${hindsightForkRoot}/scripts/service/hindsight-stop-fork "''${1:-local}"
+    '';
+  };
 in
 {
@@
   environment.systemPackages = [
     pkgs.uv
     hindsightEmbed
     hindsightStart
     hindsightStop
     hindsightStatus
+    hindsightStartFork
+    hindsightStopFork
   ];
 }
```

Observações:

- `writeShellApplication` restringe o `PATH` aos `runtimeInputs`; por isso `bash`, `coreutils`
  e `git` são declarados (o wrapper usa `grep/cut/tr/date/wc/git`).
- `envSetup` (o `LD_LIBRARY_PATH` já existente) **não** é necessário aqui: o wrapper da lib
  define o próprio `LD_LIBRARY_PATH` com `/run/opengl-driver/lib` (driver NVIDIA) — é o que
  habilita o CUDA do `torch 2.15.0+cu132`.
- Os wrappers oficiais continuam instalados, sem alteração.

## 3. `home/ragton/hindsight.nix` (proposta)

Diff proposto — apenas as duas linhas de `Exec*`; toda a unit (porta, condições, timeout,
`Type`, `RemainAfterExit`, `WantedBy`) permanece igual.

```diff
--- a/home/ragton/hindsight.nix
+++ b/home/ragton/hindsight.nix
@@
     Service = {
       Type = "oneshot";
       RemainAfterExit = true;
       TimeoutStartSec = "180s";
-      ExecStart = "/run/current-system/sw/bin/hindsight-start local";
-      ExecStop = "/run/current-system/sw/bin/hindsight-stop local";
+      ExecStart = "/run/current-system/sw/bin/hindsight-start-fork local";
+      ExecStop = "/run/current-system/sw/bin/hindsight-stop-fork local";
     };
```

`Description` pode ser ajustada para
`"Hindsight Local Memory Daemon (profile: local @ :8919) — fork hindsight-auradesk"`.

---

## 4. O que a unit preserva

| Item | Valor | Por quê |
|---|---|---|
| Porta da API | 8919 | lida de `~/.hindsight/profiles/local.env`; o wrapper **falha** se divergir |
| Banco | `pg0://hindsight-embed-local` | nome derivado do perfil pelo próprio `hindsight-embed`; a instância e o volume `~/.pg0/instances/hindsight-embed-local` não são tocados |
| `local.env` | somente leitura | o wrapper abre o arquivo, nunca escreve |
| Logs | `~/.hindsight/profiles/local.log`, `~/.hindsight/daemon.log` | mesmos caminhos do perfil |
| Estado do fork | `~/.hindsight/profiles/local.fork-state.json` | commit, dirty files, venv, comando da API e versões |
| Hermes | `http://127.0.0.1:8919` | contrato HTTP v1 inalterado |

---

## 5. Cutover (a ser autorizado)

```bash
# 0) pré-requisitos da seção 1
# 1) backup fresco
# 2) aplicar a migration explicitamente enquanto o pg0 ainda está no ar
cd /home/ragton/Projetos/hindsight-auradesk
/home/ragton/.local/share/hindsight-auradesk/service-venv/bin/python - <<'PY'
from hindsight_api.migrations import run_migrations
run_migrations("postgresql://hindsight:hindsight@127.0.0.1:5432/hindsight")
PY
# 3) aplicar a unit nova
cd /home/ragton/.config-rag && nh os switch
# 4) ativar
systemctl --user daemon-reload
systemctl --user start hindsight
# 5) verificar
curl -s http://127.0.0.1:8919/health
psql -h 127.0.0.1 -p 5432 -U hindsight -d hindsight -c "SELECT version_num FROM alembic_version;"
cat ~/.hindsight/profiles/local.fork-state.json
```

O passo 2 é opcional: a API do fork aplica as migrations no startup (comportamento oficial,
já validado em banco novo do zero). Ele deixa a aplicação **explícita e auditável** antes do
cutover.

---

## 6. Rollback (validado em ambiente isolado)

```bash
# 1) parar o fork
systemctl --user stop hindsight        # ou: hindsight-stop-fork local

# 2) restaurar a unit oficial
#    modules/ai/hindsight.nix: manter os wrappers originais
#    home/ragton/hindsight.nix:
#      ExecStart = "/run/current-system/sw/bin/hindsight-start local";
#      ExecStop  = "/run/current-system/sw/bin/hindsight-stop local";
cd /home/ragton/.config-rag && nh os switch

# 3) reiniciar a API oficial
systemctl --user daemon-reload
systemctl --user start hindsight

# 4) health
curl -s http://127.0.0.1:8919/health

# 5) leitura e escrita de memórias
curl -s "http://127.0.0.1:8919/v1/default/banks/<bank>/memories/list?limit=5"
curl -s -X POST "http://127.0.0.1:8919/v1/default/banks/<bank>/memories/recall" \
  -H 'Content-Type: application/json' -d '{"query":"<consulta>","max_tokens":500}'
curl -s -X POST "http://127.0.0.1:8919/v1/default/banks/<bank>/memories" \
  -H 'Content-Type: application/json' \
  -d '{"items":[{"content":"<texto>","context":"<ctx>"}],"async":false}'

# 6) confirmar que o schema do fork não quebrou a versão oficial
psql -h 127.0.0.1 -p 5432 -U hindsight -d hindsight \
  -c "SELECT version_num FROM alembic_version;"   # d8db3b253158 (a oficial não faz downgrade)
```

**Comportamento validado** (perfil `forktest`, banco isolado, mesma instância pg0):

| Passo | Resultado |
|---|---|
| API oficial sobre banco em `d8db3b253158` | sobe normalmente; log `WARNING ... Database is at a newer migration revision than this code version knows about. Skipping migrations. Error: Can't locate revision identified by 'd8db3b253158'` |
| Leitura (list + recall semântico/reranker) | OK — devolve a memória criada pelo fork, com scores `semantic/reranker/keyword` |
| Escrita (retain) | OK — `success: true`, memórias novas gravadas |
| `alembic_version` | permanece `d8db3b253158` (a oficial não reverte nem apaga nada) |
| Tabelas novas | permanecem vazias (`episodes` = 0); `memory_units.episode_id` = NULL em todas as linhas |
| Conflito de dados do fork | nenhum: a oficial não escreve nas tabelas novas |

O rollback **não** apaga dados: a migration é aditiva e a versão oficial simplesmente ignora a
revisão desconhecida.
