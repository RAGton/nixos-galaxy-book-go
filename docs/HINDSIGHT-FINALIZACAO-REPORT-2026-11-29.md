# Hindsight → hindsight-auradesk — Relatório de Finalização do Ambiente e Preparação da Migração

Data: 2026-11-29 (Amazonas, UTC-04) · Etapas 1–5 concluídas · **Migração de produção NÃO executada.**

Restrições respeitadas: banco de produção não migrado (`kbtok1a2b3c4`, 11 banks, 11797 memory_units),
`hindsight.service` não parado (ativo, API oficial em `:8919`), porta 8919 intacta, `local.env`
inalterado, Hermes intocado, flake Nix intocado, nenhum banco apagado/recriado, nenhum commit,
nenhum push, nenhuma operação destrutiva em produção.

---

## 1. Etapa 1 — Dependências corrigidas

### Origem exata da incompatibilidade

| Camada | Evidência |
|---|---|
| Sintoma | `ImportError: sentence-transformers is required for LocalSTEmbeddings` (`hindsight_api/engine/embeddings.py:390-394`) |
| Causa real | `PackageNotFoundError: No package metadata was found for The 'safetensors>=0.8.0' distribution` — `transformers 5.22.2` exige `safetensors>=0.8.0` (`transformers/utils/versions.py:103-116`, `require_version_core`) |
| Restrição conflitante | `hindsight-api-slim/pyproject.toml:149` fixava `safetensors>=0.6.2` no extra `local-ml` → resolução podia cair abaixo do piso exigido pelo `transformers` |

### Alteração (única, mínima)

`hindsight-api-slim/pyproject.toml:149` — `safetensors>=0.6.2` → `safetensors>=0.8.0`, com comentário
explicando o piso. Nenhuma outra dependência foi tocada.

### Lock

```bash
uv lock        → Resolved 245 packages (Etapa 1) / 266 packages (Etapa 2), exit 0
uv lock --check → Resolved 266 packages in 2ms, exit 0
```

Diff do `uv.lock`: 1 mudança de requisito (`safetensors>=0.6.2` → `>=0.8.0`), bump do formato do
lock (`revision = 3` → `5`, efeito do uv 0.13.9 local) e reordenação de `resolution-markers`.
**Nenhuma versão de pacote foi alterada pela Etapa 1.**

### Verificação da instalação

```
safetensors 0.8.0 | transformers 5.22.2 | sentence-transformers 6.2.0 | tokenizers 0.23.3
torch 2.15.0+cu132 | torchvision 0.29.2+cu132 | einops 0.8.2 | flashrank 0.2.10 | av 18.1.1
numpy 2.3.4 | pg0-embedded 0.17.0 | onnxruntime 1.31.0
```

- `import sentence_transformers` → OK (era exatamente o que falhava).
- Embeddings reais (`intfloat/multilingual-e5-small`): `(2, 384)`, cos(query,passage) = 0.8275.
- Testes do fork com o novo lock: `pytest tests/test_aura_episodes.py tests/test_aura_provenance.py` → **18 passed**.

---

## 2. Etapa 2 — CUDA validado (não assumido)

### Compatibilidade verificada

| Item | Verificação | Resultado |
|---|---|---|
| Driver NVIDIA | `nvidia-smi` | RTX 4060, driver **595.112.07** (suporta CUDA 13.x) |
| torch | `torch.__version__` | **2.15.0+cu132** (`torch.version.cuda = 13.2`) |
| CUDA disponível | `torch.cuda.is_available()` | **True**, `device_count = 1` |
| GPU | `get_device_name(0)` / capability | NVIDIA GeForce RTX 4060, (8, 9) |
| torchvision | `0.29.2+cu132` | instalado do mesmo índice CUDA (ops compiladas contra o mesmo torch) |
| sentence-transformers | 6.2.0 | compatível com torch 2.15 + transformers 5.22.2 |
| multilingual-e5-small | carga real | `device: cuda:0`, dim 384, 3 textos em 0.667 s |
| Cálculo real na GPU | 20 × matmul 4096³ | 0.405 s, 64 MiB alocados |
| Memória da GPU | embeddings | **448.8 MiB** alocados / 464 MiB reservados (peak 450.7 MiB) |

### Como a CUDA foi habilitada (fork, não flake)

`hindsight-api-slim/pyproject.toml` passou a declarar o índice CUDA com marcador de plataforma:

```toml
[[tool.uv.index]]
name = "pytorch-cu132"
url = "https://download.pytorch.org/whl/cu132"
explicit = true

[tool.uv.sources]
torch = [
  { index = "pytorch-cu132", marker = "sys_platform == 'linux' and platform_machine == 'x86_64'" },
  { index = "pytorch-cpu",    marker = "sys_platform != 'linux' or platform_machine != 'x86_64'" },
]
torchvision = [ ... idem ... ]
```

Resultado no lock: `torch 2.15.0+cu132` e `torchvision 0.29.2+cu132` em Linux/x86_64 (idênticos
à instalação oficial em produção); `torch 2.13.0+cpu` / `torchvision 0.28.0+cpu` nas demais
plataformas (macOS/ARM/Windows seguem como antes). Pacotes CUDA adicionados ao lock:
`nvidia-cublas`, `nvidia-cudnn-cu13`, `nvidia-cuda-runtime`, `nvidia-nccl-cu13`, `triton 3.9.0`, etc.

**Device real no serviço do fork** (log do daemon de teste):
`Reranker: local provider initialized (device: cuda, max_concurrent=4)` e
`Embeddings: local provider initialized (dim: 384, device: cuda)` — igual à produção.

Alternativa CPU (não adotada): manter o índice `pytorch-cpu`; funcionar, mas o reranker
`hs-rerank-1` e os embeddings passam a rodar na CPU, divergindo do comportamento atual.

---

## 3. Etapa 3 — Ambiente virtual definitivo e imutável

**Caminho:** `/home/ragton/.local/share/hindsight-auradesk/service-venv` (6,7 GB com as libs CUDA).

| Requisito | Como foi atendido | Evidência |
|---|---|---|
| Ambiente definitivo do fork | venv próprio, separado do oficial (`~/.cache/uv/archive-v0/*`) e do venv de dev (`<fork>/.venv`) | `provision-service-venv.sh` |
| Dependências governadas pelo lock | `UV_PROJECT_ENVIRONMENT=… uv sync --frozen --all-extras --package hindsight-api-slim --package hindsight-embed` | exit 0 |
| Sem sincronização automática | o serviço **não invoca `uv`** em runtime | `env -i PATH=/usr/bin:/bin … hindsight-embed --help` → exit 0 |
| Sem `uvx` | o embed resolve a API pelo binário local | `api command: <service-venv>/bin/hindsight-api` |
| Executáveis disponíveis antes do start | `bin/hindsight-embed` e `bin/hindsight-api` verificados no preflight | wrapper aborta se ausentes |
| API = checkout local | `hindsight-api-slim` instalado **editável** | `hindsight_api.__file__ = /home/ragton/Projetos/hindsight-auradesk/hindsight-api-slim/hindsight_api/__init__.py` |
| `UV_NO_SYNC=1` / `UV_FROZEN=1` | aplicados no preflight e nas execuções | o `uv run` implícito que podava o venv deixou de ocorrer |

**Ponto central:** o `hindsight-embed` é instalado como wheel **não editável** a partir do
checkout. Assim `hindsight_embed.__file__` fica em `site-packages`, o ramo de "modo dev" do
`_dev_api_command()` **não** dispara e a resolução é:

```
dev mode   : None
api command: /home/ragton/.local/share/hindsight-auradesk/service-venv/bin/hindsight-api
```

Sem `uv run`, sem `uvx`, sem sincronização — e a API executada é a do checkout.

O venv de desenvolvimento do fork (`<fork>/.venv`) continua sendo podado por comandos `uv sync`
de desenvolvimento (foi exatamente o que matou o daemon no teste da etapa anterior) — e é por
isso que o serviço usa um ambiente separado.

---

## 4. Etapa 4 — Wrappers systemd

Arquivos novos (fork, versionados junto do Aura; ainda sem commit):

- `scripts/service/hindsight-fork-lib.sh` — preflight + registro de estado (644)
- `scripts/service/hindsight-start-fork` — start (755)
- `scripts/service/hindsight-stop-fork` — stop (755)
- `scripts/service/provision-service-venv.sh` — provisionamento (755)

### Comportamento do `hindsight-start-fork [profile]`

1. **Preflight do ambiente** — falha explícita (exit 1, mensagem em `[hindsight-fork] ERRO:`) se:
   o checkout, o venv de serviço, `hindsight-embed` ou `hindsight-api` não existirem; se
   `hindsight_api` não importar; se `hindsight_api.__file__` estiver **fora** do checkout (o que
   faria a API oficial do PyPI ser executada); se `sentence_transformers`, `transformers`,
   `safetensors`, `torch`, `pg0`, `sqlalchemy` ou `alembic` falharem ao importar; ou se o
   `hindsight-embed` resolver a API para fora do venv de serviço / para `uvx`.
2. **Preflight do perfil** — exige `~/.hindsight/profiles/<profile>.env` e **falha se a porta não
   for 8919** (protege a restrição de porta). O arquivo é aberto somente para leitura.
3. **Registro de estado** — escreve `~/.hindsight/profiles/<profile>.fork-state.json` com commit
   do checkout, nº de arquivos modificados, caminho do venv, comando resolvido da API e versões
   (hindsight-api-slim, hindsight-embed, torch, sentence-transformers, transformers, safetensors,
   pg0-embedded, sqlalchemy, alembic) + timestamp.
4. **Start** — `exec <service-venv>/bin/hindsight-embed -p <profile> daemon start`, que supervisiona
   a instância pg0 `hindsight-embed-<profile>` e a API na porta do perfil.

### Execuções reais dos wrappers (perfil isolado `forktest`, porta 8922)

```
[hindsight-fork] === start (fork) | perfil=forktest ===
[hindsight-fork] API resolvida: /home/ragton/.local/share/hindsight-auradesk/service-venv/bin/hindsight-api
[hindsight-fork] hindsight_api: /home/ragton/Projetos/hindsight-auradesk/hindsight-api-slim/hindsight_api/__init__.py
[hindsight-fork] perfil: forktest | porta: 8922 | env: /home/ragton/.hindsight/profiles/forktest.env
[hindsight-fork] estado registrado em /home/ragton/.hindsight/profiles/forktest.fork-state.json
✓ Daemon Started (forktest @ :8922) — Uvicorn running on http://127.0.0.1:8922
```

- health: `{"status":"healthy","database":"connected"}`
- processo filho: `<service-venv>/bin/python <service-venv>/bin/hindsight-api --idle-timeout 0 --port 8922`
  — **sem `uv`, sem `uvx`**.
- `fork-state.json` gravado com `commit: c828c7e41`, `dirty_files: 67`,
  `api_command: <service-venv>/bin/hindsight-api`, `torch: 2.15.0+cu132`.
- `hindsight-stop-fork` → `✓ Daemon Stopped (forktest)`, processo encerrado, volume preservado.
- Falha explícita validada: com perfil inexistente o wrapper imprime
  `ERRO: perfil 'forktest' sem env: …` e sai com **exit 1**.
- PATH restrito (simulando o systemd: só coreutils/bash/git) → mesmo comportamento correto.

### Proposta de integração Nix (aplicada? **NÃO**)

Documento separado: `docs/HINDSIGHT-FORK-SERVICE-PROPOSAL-2026-11-29.md`, com os diffs prontos:

- `modules/ai/hindsight.nix` → novos wrappers `hindsight-start-fork` / `hindsight-stop-fork`
  (`pkgs.writeShellApplication`, `runtimeInputs = [ bash coreutils git ]`) que apenas expõem os
  scripts do checkout; **os wrappers oficiais permanecem** para rollback.
- `home/ragton/hindsight.nix` → apenas `ExecStart`/`ExecStop` passam a apontar para os wrappers
  do fork. `Description`, `Type=oneshot`, `RemainAfterExit`, `TimeoutStartSec=180s`,
  `ConditionPathExists` e `WantedBy` permanecem iguais.

---

## 5. Etapa 5 — Rollback validado em ambiente isolado

Cenário real executado: fork rodando no perfil `forktest` → stop → restauração da "unit oficial"
(`uvx hindsight-embed@1.3.0` → **API oficial 1.3.0**) sobre o **mesmo banco já migrado**.

| # | Passo | Resultado real |
|---|---|---|
| 1 | Parar o fork | `✓ Daemon Stopped (forktest)`; processo encerrado |
| 2 | Restaurar a unit oficial | `uvx hindsight-embed@1.3.0 -p forktest daemon start` → API oficial (`~/.cache/uv/archive-v0/cwkFJI1mRv1UbTEH/bin/hindsight-api`) |
| 3 | Reiniciar a API oficial | sobe e responde |
| 4 | Health | `{"status":"healthy","database":"connected"}` |
| — | Log da oficial | `WARNING … Database is at a newer migration revision than this code version knows about … Can't locate revision identified by 'd8db3b253158'` → **pula as migrations e segue servindo** |
| 5 | Leitura (list) | OK — devolve a memória criada pelo fork (`e69aa1e0…`), com `fact_type`, `entities`, `metadata` íntegros |
| 5 | Leitura (recall) | OK — `scores: {semantic: 0.919, reranker: 0.9968, keyword: 0.90, final: 1.096}` |
| 6 | Escrita (retain) | OK — `success: true`, memórias novas gravadas pela oficial no mesmo banco |
| 7 | Compatibilidade | `alembic_version` permanece `d8db3b253158` (a oficial não reverte); `episodes` = 0; `memory_units.episode_id` = NULL em todas as linhas; nenhuma escrita da oficial nas tabelas novas |

O rollback **não apaga nem reverte** dados: a migration é aditiva e a versão oficial apenas
ignora a revisão desconhecida.

Procedimento documentado e verificável na proposta (seção 6), com health + leitura + escrita +
checagem do `alembic_version`.

---

## 6. Estado final verificado

| Item | Estado |
|---|---|
| `hindsight.service` | **ativo**, API oficial em `:8919`, health `healthy` — não tocado |
| Banco de produção | `alembic_version = kbtok1a2b3c4`, 11 banks, 11797 memory_units — **não migrado** |
| Flake Nix (`~/.config-rag`) | **não modificado** (`flake.lock` já estava modificado desde 27/11, antes desta sessão; `flake.nix`, `modules/ai/hindsight.nix` e `home/ragton/hindsight.nix` com mtime de 21/11) |
| `local.env` / perfil `local` | **inalterados** |
| Hermes | **inalterado** (`~/.hermes/hindsight/config.json`, `api_url` 8919) |
| Commits / push | **nenhum** |
| Arquivos alterados no fork | `hindsight-api-slim/pyproject.toml` (2 blocos), `uv.lock` (regenerado), `scripts/service/` (4 arquivos novos, sem commit) |
| Documentos novos em `~/.config-rag` | `docs/HINDSIGHT-MIGRATION-REPORT-2026-11-29.md`, `docs/HINDSIGHT-FORK-SERVICE-PROPOSAL-2026-11-29.md` (sem commit) |
| Resíduos de teste | perfil `forktest` e instâncias pg0 `hindsight`/`hindsight-embed-forktest` removidos; processos encerrados; produção intacta |

---

## 7. Pendências restantes

1. **Commit da Aura no fork** — o working tree tem 67 arquivos modificados (incluindo a migration
   `d8db3b253158` e `engine/aura/`). Sem commit, o serviço passaria a rodar código não versionado
   e o `fork-state.json` registraria `dirty_files: 67`.
2. **Aplicar a proposta Nix** (`modules/ai/hindsight.nix` + `home/ragton/hindsight.nix`) — exige
   autorização explícita; `nh os switch` reconstrói a unit.
3. **Backup fresco** imediatamente antes do cutover (o timer `glacier-backup` roda diariamente, mas
   um dump manual reduz a janela de perda).
4. **Decisão de aplicação da migration**: explícita antes do cutover (recomendado) ou automática
   pelo startup da API do fork (comportamento oficial, já validado).
5. **`safetensors>=0.8.0`** agora está no piso do fork — convém mover o `uv.lock` para dentro do
   repositório com commit, junto da Aura.

---

## 8. Parecer

**PRONTO PARA AUTORIZAÇÃO DE MIGRAÇÃO**, com duas ressalvas explicitamente fora do escopo desta
etapa (não bloqueiam o cutover, mas devem ser tratadas no momento da autorização):

- o código da Aura precisa estar commitado no fork antes de o serviço passar a rodá-lo;
- a proposta Nix precisa ser aplicada (com `nh os switch`) no instante do cutover.

Todos os pré-requisitos técnicos foram validados com evidência de execução: dependências
consistentes e com `uv lock --check` limpo, CUDA comprovadamente ativa no ambiente de serviço
(`device: cuda`, RTX 4060), ambiente imutável e sem `uv`/`uvx` em runtime, wrappers testados com
start/stop e falha explícita, e rollback validado ponta a ponta contra a API oficial sobre o banco
já migrado.
