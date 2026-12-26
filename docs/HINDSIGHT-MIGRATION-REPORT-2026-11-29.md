# Hindsight → hindsight-auradesk — Relatório de Pré-Migração

Data: 2026-11-29 (Amazonas, UTC-04)
Escopo: validação da migration `d8db3b253158`, dependências do fork, revisão de backup e plano de
substituição do serviço `hindsight.service`.

**Estado: nada foi migrado.** Serviço ativo intacto (API oficial `hindsight-api@1.3.0` em `:8919`),
banco de produção em `kbtok1a2b3c4`, flake Nix não modificado, nenhum commit/push.

---

## 1. Teste da migration — corrigido

### 1.1 Causa da falha anterior

`FAILED: No 'script_location' key found in configuration.` veio da tentativa de rodar
`alembic upgrade` pela CLI. O Hindsight **não usa `alembic.ini`**: todo o Alembic é montado por
código em `hindsight_api/migrations.py`.

- `hindsight-api-slim/hindsight_api/migrations.py:15` — *"No alembic.ini required - all
  configuration is done programmatically."*
- `migrations.py:281-285` — `Config()` vazio + `_set_alembic_main_option(cfg, "script_location", ...)`
- `migrations.py:481-486` — sem argumento, `script_location` = `hindsight_api/alembic` dentro do pacote
- `migrations.py:334-335` — execução sob `_alembic_lock` com `command.upgrade(cfg, "heads")`

Reproduzido o fluxo oficial: `from hindsight_api.migrations import run_migrations; run_migrations(url)`.
Nenhum `alembic.ini` foi criado.

### 1.2 Ambiente isolado

| Item | Valor |
|---|---|
| Cluster | `/home/ragton/.cache/hindsight-migration-test/data` (initdb próprio), porta **15433** |
| Binário | pg0 PostgreSQL **18.7.0** (mesma versão da produção), com pgvector 0.8.7 |
| Origem | `backups/hindsight_pre_aura_migration_20261129/hindsight_backup.dump` (pg_dump custom) |
| Restore | `pg_restore --no-owner --no-privileges --exit-on-error` → **exit 0** |
| Estado inicial | `alembic_version = kbtok1a2b3c4`, 11 banks, 11797 memory_units |

O banco de produção **não foi tocado** (confirmado ao final: `kbtok1a2b3c4`, 11 banks, 11797 memory_units).

### 1.3 Resultado da migration (fluxo oficial)

```
INFO hindsight_api.migrations: Running database migrations to head for schema 'public'...
INFO hindsight_api.migrations: Script location: .../hindsight-api-slim/hindsight_api/alembic
INFO alembic.runtime.migration: Running upgrade kbtok1a2b3c4 -> d8db3b253158, Add Aura Memory Engine
    episodes, procedures, working memory and history tables.
INFO hindsight_api.migrations: Database migrations completed successfully for schema 'public'
MIGRATION_OK
```

`d8db3b253158` é o **único head** do fork (`down_revision = kbtok1a2b3c4`, exatamente a revisão de
produção), portanto `upgrade(..., "heads")` aplica exatamente esta migration.

### 1.4 Validação de schema

**Tabelas criadas (5):** `episodes`, `procedures`, `procedure_history`, `working_memory`,
`memory_unit_history` — total de 35 tabelas em `public`.

**Colunas adicionadas (2):** `memory_units.episode_id TEXT NULL` e
`invalidated_memory_units.episode_id TEXT NULL`.

**Foreign keys (8):**

| Constraint | Origem → Destino | ON DELETE |
|---|---|---|
| `fk_episodes_bank` | episodes.bank_id → banks.bank_id | CASCADE |
| `fk_procedures_bank` | procedures.bank_id → banks.bank_id | CASCADE |
| `fk_procedures_episode` | procedures(episode_id, bank_id) → episodes(episode_id, bank_id) | SET NULL |
| `fk_procedure_history_bank` | procedure_history.bank_id → banks.bank_id | CASCADE |
| `fk_working_memory_bank` | working_memory.bank_id → banks.bank_id | CASCADE |
| `fk_memory_unit_history_unit` | memory_unit_history.unit_id → memory_units.id | CASCADE |
| `fk_memory_unit_history_bank` | memory_unit_history.bank_id → banks.bank_id | CASCADE |
| `fk_memory_units_episode` | memory_units(episode_id, bank_id) → episodes(episode_id, bank_id) | SET NULL |

⚠️ `fk_memory_units_episode` fica **`NOT VALID`** (`convalidated = f`) — comportamento intencional do
próprio arquivo da migration (FK adicionada `NOT VALID` para não varrer 11797 linhas existentes).
Novas linhas continuam validadas; linhas antigas não são revalidadas até um `VALIDATE CONSTRAINT`.

**Índices (10):** `idx_episodes_bank_id`, `idx_episodes_bank_status`, `idx_episodes_started_at`,
`idx_procedures_bank_id`, `idx_procedures_bank_status`, `idx_procedure_history_procedure`,
`idx_working_memory_bank_id`, `idx_memory_unit_history_unit`, `idx_memory_unit_history_bank`,
`idx_memory_units_episode_id` (parcial, `WHERE episode_id IS NOT NULL`).

**Versão final:** `alembic_version = d8db3b253158`.

**Integridade dos dados (antes → depois):** banks 11→11, memory_units 11797→11797, entities
17222→17222, documents 231→231, chunks 815→815, mental_models 17→17, memory_links 541837→541837,
observation_history 771→771, unit_entities 54647→54647. As 5 tabelas novas nasceram vazias (0 linhas) —
a migration não inventa dados.

### 1.5 Downgrade (banco isolado)

Mesmo `Config` programático do módulo (script_location, `sqlalchemy.url`, `path_separator`,
`prepend_sys_path`), mudando apenas o alvo para `downgrade`:

```
INFO alembic.runtime.migration: Running downgrade d8db3b253158 -> kbtok1a2b3c4, ...
ALEMBIC_DOWNGRADE_OK target=kbtok1a2b3c4
DOWNGRADE_EXIT=0
```

Pós-downgrade: `alembic_version = kbtok1a2b3c4`; 0 tabelas novas restantes; 0 colunas `episode_id`
restantes; 0 constraints; 0 índices `idx_memory_units_episode_id`; contagens de dados inalteradas.
**Nenhum `|| true` foi usado** — todos os comandos falham de forma explícita se algo der errado.

Re-upgrade pelo fluxo oficial após o downgrade → `d8db3b253158`, dados intactos (ciclo completo
upgrade → downgrade → upgrade validado).

### 1.6 Validações adicionais

- **Fork rodando de verdade:** API do fork iniciada contra o banco isolado com a configuração real
  (MiniMax-M3.1-Flash + embeddings locais) → `{"status":"healthy","database":"connected"}`,
  `Embeddings: local provider initialized (dim: 384)`, `Reranker: local provider initialized`,
  `Connection verified: openai/MiniMax-M3.1-Flash`. Processo de teste encerrado depois.
- **Daemon do fork em modo dev:** `hindsight-embed -p <perfil> daemon start` (executado do checkout)
  → filho `uv run --project .../hindsight-api-slim --extra all hindsight-api`, porta 8922, health OK,
  **banco novo do zero** Applying migrations to head → `d8db3b253158`, 35 tabelas, pgvector 0.8.5.
  Perfil e instâncias pg0 de teste removidos depois.
- **Testes do próprio fork:** `pytest tests/test_aura_episodes.py tests/test_aura_provenance.py` →
  **18 passed in 24.15s**.

---

## 2. Dependências do fork

### 2.1 Origem real do aviso de `sentence-transformers`

O aviso **não** era "pacote ausente". A cadeia foi:

1. `hindsight-api-slim` (o pacote slim do fork) **não** traz `sentence-transformers` por padrão —
   ele está no extra `local-ml` (`hindsight-api-slim/pyproject.toml:117`).
2. Com `HINDSIGHT_API_EMBEDDINGS_PROVIDER=local` e `HINDSIGHT_API_RERANKER_PROVIDER=local`
   (default: `config.py:1526 DEFAULT_RERANKER_PROVIDER = "local"`), o `config.py:5029-5046`
   emite o warning e a API aborta com
   `ImportError: sentence-transformers is required for LocalSTEmbeddings`.
3. **Causa raiz real** (traceback do log `forktest.log`):
   `PackageNotFoundError: No package metadata was found for The 'safetensors>=0.8.0' distribution`.
   `transformers 5.22.2` exige `safetensors>=0.8.0`, mas o `uv.lock` do fork fixa
   `safetensors>=0.6.2` no extra `local-ml` — versões incompatíveis entre si.
4. **Agravante operacional:** o modo dev do fork executa
   `uv run --project hindsight-api-slim --extra all hindsight-api`. Esse `uv run` faz **sync
   implícito** do venv compartilhado do workspace: na primeira execução ele **removeu o pacote
   `hindsight-embed` e todos os console scripts** (`hindsight-api`, `hindsight-embed`,
   `hindsight-worker`…) e reinstalou pacotes no meio do start do daemon → o import de
   `sentence_transformers` rodou com o metadata de `safetensors` ausente → daemon morreu.

### 2.2 Dependências necessárias para a configuração atual

| Necessidade | Pacote | Versão validada | Origem |
|---|---|---|---|
| Embeddings locais (`intfloat/multilingual-e5-small`, dim 384) | `sentence-transformers` | 6.2.0 | extra `local-ml` |
| | `transformers` | 5.22.2 | extra `local-ml` |
| | `tokenizers` | 0.23.3 | extra `local-ml` |
| | `torch` / `torchvision` | 2.13.0+cpu / 0.28.0+cpu | extra `local-ml` (⚠️ ver 2.4) |
| | `safetensors` | **0.8.0** (mín. real do `transformers` 5.22.2) | precisa ser ≥ 0.8.0 |
| | `einops`, `flashrank`, `av` | 0.8.2 / 0.2.10 / 18.1.1 | extra `local-ml` |
| Reranker local (`hindsight-ai/hs-rerank-1`) | `sentence-transformers` + `torch` | idem | modelo já em cache HF |
| Banco embutido `pg0` | `pg0-embedded` | 0.17.0 | extra `embedded-db` |
| ONNX (alternativa ao ST) | `onnxruntime` | 1.31.0 | extra `local-onnx` |
| Migrations / Alembic | `alembic` 1.17.1, `sqlalchemy` 2.0.44, `psycopg2-binary` 2.9.11, `pgvector` 0.4.1, `asyncpg` 0.32.0 | ok | base |
| API | `fastapi[standard]`, `uvicorn`, `fastmcp`, `openai` (cliente MiniMax), `numpy` | ok | base |

**Provider de embeddings e modelo LLM não foram alterados** — continuam
`HINDSIGHT_API_EMBEDDINGS_PROVIDER=local` + `intfloat/multilingual-e5-small` e
`HINDSIGHT_API_LLM_MODEL=MiniMax-M3.1-Flash` (base `https://api.minimax.io/v1`).

Comando de provisioning do ambiente do fork (já executado, sem mexer no `uv.lock`):

```bash
cd /home/ragton/Projetos/hindsight-auradesk
uv sync --all-packages --all-extras     # popula .venv do workspace (ST, torch, pg0, onnx, scripts)
```

### 2.3 Aviso: `safetensors` precisa ser ≥ 0.8.0

O `uv.lock` do fork (`safetensors>=0.6.2`) é incompatível com `transformers 5.22.2`
(que exige `>=0.8.0`). Hoje o ambiente resolve para 0.8.0, mas qualquer `uv lock`/`uv sync` com
resolução diferente pode reintroduzir o crash. Correção recomendada (no fork, **não** no flake Nix):
subir o piso para `safetensors>=0.8.0` no extra `local-ml` e rodar `uv lock`.

### 2.4 ⚠️ Divergência CUDA: hoje a produção usa GPU, o fork usará CPU

| | Produção (oficial 1.3.0) | Fork (venv do workspace) |
|---|---|---|
| torch | `2.15.0+cu132` (wheel CUDA do PyPI) | `2.13.0+cpu` (índice `download.pytorch.org/whl/cpu`, fixado no `uv.lock`) |
| Dispositivo nos logs | `Embeddings: ... device: cuda`, `Reranker: ... device: cuda` | `device: cpu` (confirmado no boot do fork) |
| `torch.cuda.is_available()` | `True` (com `/run/opengl-driver/lib` no `LD_LIBRARY_PATH`) | `False` |

A máquina tem RTX 4060 (driver 595.112.07) e a produção hoje usa a GPU. O fork, como está, cai para
CPU — degradação real de performance no reranker (`hs-rerank-1`). Duas saídas (decisão do usuário,
**nenhuma aplicada**):
- (a) aceitar CPU (simples, fiel ao `uv.lock` do fork); ou
- (b) instalar o build CUDA no venv do fork
  (`uv pip install --python .venv/bin/python torch torchvision` do PyPI, ou apontar o índice CUDA no lock),
  preservando o comportamento atual. Com isso é preciso manter `/run/opengl-driver/lib` no
  `LD_LIBRARY_PATH` (o wrapper `envSetup` já faz isso).

---

## 3. Revisão do backup

**Checksums** (`/home/ragton/backups/hindsight_pre_aura_migration_20261129/SHA256SUMS`) — todos
verificados **antes e depois** da mudança de permissões:

```
hindsight_backup.dump: SUCESSO
hindsight_backup.sql.gz: SUCESSO
hindsight_config_profiles.tar.gz: SUCESSO
```

**Permissões restringidas** (antes: `644`, legíveis por qualquer usuário):

```
/home/ragton/backups                                     → 700
/home/ragton/backups/hindsight_pre_aura_migration_20261129 → 700
  hindsight_backup.dump / .sql.gz / hindsight_config_profiles.tar.gz / manifest.json / SHA256SUMS → 600
/home/ragton/.config-rag/backups/hindsight-pre-consolidation-20261121-182901.sql.gz → 600
```

**Restore em ambiente isolado — os dois artefatos foram restaurados com sucesso:**

| Artefato | Destino | Resultado |
|---|---|---|
| `hindsight_backup.dump` (custom) | cluster isolado porta 15433 | `pg_restore --exit-on-error` → exit 0; `kbtok1a2b3c4`, 11 banks, 11797 memory_units |
| `hindsight_backup.sql.gz` (plain SQL gz) | 2ª base isolada (`hindsight_sqlgz`) | `psql -v ON_ERROR_STOP=1` → exit 0; `kbtok1a2b3c4`, 11 banks, 11797 memory_units, 17222 entities |

Manifesto confere com o restaurado: 11 banks, 11797 memórias, PostgreSQL 18.7, `alembic_version`
`kbtok1a2b3c4`, "restoration_verified_isolated_db".

---

## 4. Plano exato de substituição do serviço

### 4.1 Como o `hindsight-embed` resolve o executável `hindsight-api`

`hindsight-embed/hindsight_embed/daemon_embed_manager.py`, método `_find_api_command()`:

1. **Modo dev primeiro** (`_dev_api_command`, linha 432):
   `Path(__file__).parent.parent.parent / "hindsight-api-slim"` — se esse diretório existir,
   usa `uv run --project <repo>/hindsight-api-slim --extra all hindsight-api`.
2. Binário instalado junto (`sysconfig` scripts dir, venv dono, layout `--target`), condicionado a
   `_can_use_installed_api_binary()` — que exige `sentence_transformers` importável quando o
   provider de embeddings/reranker é `local`.
3. **Fallback:** `uvx hindsight-api@<versão>`.

**Resposta à pergunta "o modo dev usa automaticamente o checkout local?": sim, mas só se o pacote
`hindsight_embed` for importado de dentro da árvore do monorepo** (instalação editável do checkout).
Verificado empiricamente:

| Ambiente | `hindsight_embed.__file__` | `dev_command` | comando resolvido |
|---|---|---|---|
| checkout (`fork/.venv`) | `.../hindsight-auradesk/hindsight-embed/hindsight_embed/__init__.py` | **ativo** | `uv run --project .../hindsight-api-slim --extra all hindsight-api` |
| PyPI (`uvx hindsight-embed@latest`) | `.../site-packages/hindsight_embed/__init__.py` | `None` | `uvx hindsight-api@1.3.0` ← **API oficial** |

⚠️ **Consequência crítica:** manter `uvx hindsight-embed@latest` continuaria executando a API
**oficial** (`hindsight-api@1.3.0`), mesmo com o fork presente na máquina. Trocar só o wrapper sem
rodar o embed a partir do checkout **não migra nada**.

### 4.2 Configuração systemd proposta (não aplicada)

**a) `modules/ai/hindsight.nix`** — novos wrappers de sistema (mantendo os atuais para rollback):

```nix
  hindsightForkRoot = "/home/ragton/Projetos/hindsight-auradesk";
  hindsightForkBin  = "${hindsightForkRoot}/.venv/bin";

  hindsightForkStart = pkgs.writeShellApplication {
    name = "hindsight-start-fork";
    runtimeInputs = [ pkgs.uv ];
    text = ''
      ${envSetup}
      export UV_NO_SYNC=1
      export UV_FROZEN=1
      export PATH="${hindsightForkBin}:${pkgs.uv}/bin:$PATH"
      exec "${hindsightForkBin}/hindsight-embed" -p "''${1:-local}" daemon start
    '';
  };

  hindsightForkStop = pkgs.writeShellApplication {
    name = "hindsight-stop-fork";
    runtimeInputs = [ pkgs.uv ];
    text = ''
      ${envSetup}
      export UV_NO_SYNC=1
      export UV_FROZEN=1
      export PATH="${hindsightForkBin}:${pkgs.uv}/bin:$PATH"
      exec "${hindsightForkBin}/hindsight-embed" -p "''${1:-local}" daemon stop
    '';
  };
```

`UV_NO_SYNC=1` é essencial: sem ele o `uv run` do modo dev re-sincroniza (e poda) o venv
compartilhado a cada start — foi exatamente o que matou o daemon no teste.
`envSetup` (já existente) mantém `LD_LIBRARY_PATH` com `nix-ld` + `/run/opengl-driver/lib`
(necessário para CUDA e para wheels nativas).

**b) `home/ragton/hindsight.nix`** — troca dos `Exec*` (tudo o mais idêntico):

```nix
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "180s";
      ExecStart = "/run/current-system/sw/bin/hindsight-start-fork local";
      ExecStop  = "/run/current-system/sw/bin/hindsight-stop-fork local";
    };
```

**Preservado:** `ConditionPathExists=%h/.hindsight/profiles/local.env`, `After/Wants
network-online.target`, `Type=oneshot`, `RemainAfterExit`, `TimeoutStartSec=180s`, `WantedBy=default.target`.

### 4.3 O que permanece idêntico

| Item | Valor preservado | Por quê |
|---|---|---|
| Porta da API | `8919` (`HINDSIGHT_API_PORT` em `~/.hindsight/profiles/local.env`) | Hermes consome `http://127.0.0.1:8919` (`~/.hermes/hindsight/config.json`) |
| Banco | `pg0://hindsight-embed-local` → instância `~/.pg0/instances/hindsight-embed-local` (porta 5432, PG 18.7.0) | o embed deriva o nome de `pg0://hindsight-embed-{perfil}` — mesmo código no fork |
| Volume de dados | `~/.pg0/instances/hindsight-embed-local/data` | o fork usa a mesma instância (mesmo `pg0-embedded`, `~/.pg0` não é versionado) |
| Variáveis | `~/.hindsight/profiles/local.env` (LLM MiniMax, embeddings locais, porta) | nada muda no arquivo de perfil |
| Integração Hermes | `mode: local_external`, `api_url: http://127.0.0.1:8919`, bancos `hermes` + 5 banks de recall | API do fork mantém o contrato HTTP v1 (compatível) |
| Logs | `~/.hindsight/profiles/local.log`, `~/.hindsight/daemon.log` | mesmos caminhos do perfil |

### 4.4 Sequência de cutover (a ser autorizada)

```bash
# 0) pré-requisitos (fora do flake Nix)
cd /home/ragton/Projetos/hindsight-auradesk
git add -A && git commit -m "feat(aura): engine de memória + migration d8db3b253158"   # Aura está sem commit
uv sync --all-packages --all-extras                                                   # venv completo e íntegro
uv lock --check                                                                          # lock consistente
# decidir torch CPU vs CUDA (seção 2.4) e, se CUDA, instalar o build CUDA no venv

# 1) backup fresco (o timer glacier-backup já roda;_generate manualmente para o cutover)
# 2) aplicar a migration de forma explícita e auditável, com o pg0 ainda no ar
cd /home/ragton/Projetos/hindsight-auradesk
uv run --project hindsight-api-slim --extra all python -c "
from hindsight_api.migrations import run_migrations
run_migrations('postgresql://hindsight:hindsight@127.0.0.1:5432/hindsight')"

# 3) trocar o serviço (flake Nix) e ativar
nh os switch            # aplica home/ragton/hindsight.nix com ExecStart=hindsight-start-fork
systemctl --user daemon-reload && systemctl --user start hindsight

# 4) verificação
curl -s http://127.0.0.1:8919/health
psql -h 127.0.0.1 -p 5432 -U hindsight -d hindsight -c "SELECT version_num FROM alembic_version;"   # d8db3b253158
psql ... -c "SELECT count(*) FROM memory_units;"                                                  # 11797
```

Observação: a API do fork aplica as migrations automaticamente no startup (comportamento oficial,
já exercitado no banco novo do zero). O passo 2 é para deixar a aplicação **explícita e auditável**
enquanto o pg0 ainda está de pé; se for pulado, o resultado final é o mesmo.

### 4.5 Rollback

```bash
systemctl --user stop hindsight        # derruba API do fork + pg0
# reverter ExecStart para hindsight-start (oficial) no flake e: nh os switch
systemctl --user daemon-reload && systemctl --user start hindsight
```

Seguro: a API oficial 1.3.0 detecta revisão mais nova no banco e **pula** as migrations
(`migrations.py:336-350` do pacote oficial → `ResolutionError` → log "Database is at a newer
migration revision than this code version knows about"), continuando a servir. As tabelas novas
são aditivas e `NOT VALID`, portanto o schema extra não quebra a versão oficial.

---

## 5. Estado final verificado

| Item | Estado |
|---|---|
| Serviço `hindsight.service` | **inalterado**, ativo, API oficial em `:8919` (`/health` → healthy) |
| Banco de produção | **inalterado**: `alembic_version = kbtok1a2b3c4`, 11 banks, 11797 memory_units |
| Migration `d8db3b253158` | aplicada e revertida **apenas** em banco isolado (upgrade → downgrade → upgrade, todos exit 0) |
| Flake Nix | **não modificado** |
| Git | **nenhum commit/push** no `~/.config-rag` nem no fork |
| Fork repo | `uv.lock` intacto (`git diff uv.lock` vazio); venv do workspace populado com `--all-packages --all-extras` |
| Artefatos de teste | profile `forktest` e instâncias pg0 `hindsight`/`hindsight-embed-forktest` removidos; cluster isolado parado (dados preservados em `~/.cache/hindsight-migration-test`) |
| Backup | checksums OK; permissões 700/600 aplicadas; restore testado nos dois formatos |

### Riscos / pendências para a autorização

1. **Aura ainda sem commit no fork** — o serviço passaria a rodar código não versionado.
2. **`safetensors>=0.8.0`** precisa entrar no piso do `uv.lock` do fork (hoje `>=0.6.2`).
3. **CPU vs CUDA** para embeddings/reranker (seção 2.4) — decisão de performance.
4. **`UV_NO_SYNC=1` é obrigatório** no wrapper; sem ele o daemon pode matar-se ao re-sincronizar o venv.
5. O serviço do fork passa a depender de um checkout fora do Nix (`/home/ragton/Projetos/hindsight-auradesk`);
   alternativa mais "Nix-first" seria empacotar o fork como input do flake — impossível hoje, pois a
   mudança Aura ainda não está commitada.
