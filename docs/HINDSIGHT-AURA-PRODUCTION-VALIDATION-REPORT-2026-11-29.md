# RELATÓRIO DE VALIDAÇÃO EM PRODUÇÃO — AURA MEMORY ENGINE (FASES A, B e C.1)

**Data:** 2026-11-29
**Alvo:** `hindsight-auradesk` @ `main`, serviço `hindsight.service`, perfil `local`, `http://127.0.0.1:8919`
**Natureza:** validação funcional em produção (dados reais, serviço real, LLM real).
**Nenhum código, migration, dependência, Nix, Hermes ou configuração foi alterado.** Todos os defeitos
encontrados foram documentados com evidência, sem correção.

---

## 1. Ambiente

| Item | Valor observado |
|---|---|
| Serviço | `hindsight.service` — `active (exited)`, wrapper `hindsight-service-start`, PID do daemon 3948 |
| Porta | `127.0.0.1:8919` (`LISTEN`, `hindsight-api`, pid 3948) |
| Health | `HTTP 200` — `{"status":"healthy","database":"connected","db_pool_idle":5}` |
| Executável | `/home/ragton/.local/share/hindsight-auradesk/service-venv/bin/hindsight-api --idle-timeout 0 --port 8919` |
| Ambiente virtual | `/home/ragton/.local/share/hindsight-auradesk/service-venv` (Python 3.11.18) |
| Origem do código | `/nix/store/i5nxx7p2s465khzi0gklv2iq2ckhsgnx-source/hindsight-api-slim` (snapshot Nix, `flake = false`) |
| `hindsight_api` import | `/nix/store/i5nxx7p2s465khzi0gklv2iq2ckhsgnx-source/hindsight-api-slim/hindsight_api/__init__.py` |
| Versão | `hindsight-api-slim 1.3.0` (editável via `_editable_impl_hindsight_api_slim.pth`) |
| Commit em execução | `ca2ba748f05753d07c5f299fda143a6efb6690ff` ("fix(service): support GitHub source snapshots", 2026-11-29 02:45:05 -0400) |
| Revisão Alembic | `d8db3b253158` (antes e depois dos testes) |
| Banco | PostgreSQL 18.1.0 embutido (pg0), `/home/ragton/.pg0/instances/hindsight-embed-local`, porta 5432, db `hindsight` |

**Pin do fork** (`~/.config-rag/flake.nix`):
`hindsight-auradesk = { url = "github:RAGton/hindsight-auradesk/ca2ba748f05753d07c5f299fda143a6efb6690ff"; flake = false; }`
— o commit fixado é exatamente o `HEAD` do checkout local.

### 1.1 Ressalvas da Etapa 1

- **R1 — `hindsight_api` NÃO é importado do checkout `/home/ragton/Projetos/hindsight-auradesk`.**
  O processo importa do snapshot Nix acima. O conteúdo é byte-idêntico
  (`diff -rq` entre `hindsight_api` do snapshot e do checkout: **sem diferenças**), o commit
  registrado em `~/.hindsight/profiles/local.service-state.json` é `ca2ba748...` e `dirty_files: 0`.
  Consequência operacional: **um commit novo no checkout não entra em vigor sem rebuild/redeploy Nix.**
  O requisito literal da Etapa 1 ("importado do checkout") não é atendido; o fork, o commit e o código, sim.
- **R2 — `~/.hindsight/profiles/local.fork-state.json` não existe.** O estado equivalente do fork está em
  `~/.hindsight/profiles/local.service-state.json` (`commit`, `dirty_files`, `source_root`, `service_venv`,
  `api_command`, `versions`).
- **R3 — Sem fallback.** `grep -c uvx` em `local.env` → `0`; o `cmdline` do processo é o binário do venv;
  o entry point importa `hindsight_api.main` do próprio venv. Nenhuma dependência da distribuição oficial.

---

## 2. Fase A — Estrutura do banco (APROVADA)

Inspeção somente-leitura no PostgreSQL de produção.

| Item | Esperado (migration `d8db3b253158`) | Encontrado | Status |
|---|---|---|---|
| Revisão Alembic | `d8db3b253158` | `d8db3b253158` | OK |
| `episodes` | nova | presente, PK `(episode_id, bank_id)` | OK |
| `procedures` | nova | presente, PK `(procedure_id, bank_id)` | OK |
| `procedure_history` | nova | presente, PK `history_id` | OK |
| `working_memory` | nova | presente, PK `(session_id, bank_id)` | OK |
| `memory_unit_history` | nova | presente, PK `history_id` | OK |
| `memory_units.episode_id` | nova, nullable | presente | OK |
| `invalidated_memory_units.episode_id` | nova, nullable | presente | OK |
| Índices | `idx_episodes_bank_id`, `idx_episodes_bank_status`, `idx_episodes_started_at`, `idx_procedures_bank_id`, `idx_procedures_bank_status`, `idx_procedure_history_procedure`, `idx_working_memory_bank_id`, `idx_memory_unit_history_unit`, `idx_memory_unit_history_bank`, `idx_memory_units_episode_id` (parcial, `WHERE episode_id IS NOT NULL`) | **todos os 10 presentes, definições idênticas** | OK |
| FKs | `fk_episodes_bank`, `fk_procedures_bank`, `fk_procedures_episode`, `fk_procedure_history_bank`, `fk_working_memory_bank`, `fk_memory_unit_history_unit`, `fk_memory_unit_history_bank`, `fk_memory_units_episode` | todos presentes, `ON DELETE CASCADE` / `SET NULL` conforme a migration | OK |
| CHECK | `episodes_status_check`, `procedures_status_check` | presentes | OK |

**Isolamento por banco:** todas as consultas de `episodes`/`procedures`/`working_memory`/`memory_unit_history`
são `WHERE bank_id = $1`; as FKs compostas usam `(episode_id, bank_id)` e `(procedure_id, bank_id)` —
um id de outro banco nunca resolve. Confirmado empiricamente na Etapa 5.

**Estado inicial:** 11 bancos, 11.802 `memory_units`, 2 episódios (ambos em `aura-main`, criados pelo
tráfego real do Hermes), 0 `procedures`, 0 `working_memory`, 0 `memory_unit_history`.

**Veredito Fase A: APROVADA.** Estrutura, índices, FKs e isolamento conferem integralmente com a migration.

---

## 3. Fase B — Retain Intelligence (APROVADA COM RESSALVAS)

### 3.1 Caminho do código (inspecionado)

```
HTTP POST /v1/default/banks/{bank_id}/memories
  └─ engine/retain/orchestrator.py
       ├─ Fase 1  — extração de fatos (LLM) + resolução de entidades
       ├─ Fase 2  — fact_storage.insert_facts_batch()      [orchestrator.py:919]  ← INSERT dos memory_units
       │            ├─ unit_entities / links temporais / semânticos / causais
       │            └─ fact_storage.apply_aura_retain_enrichment()  [orchestrator.py:990]
       │                 └─ engine/retain/fact_storage.py:126 → engine/memories/postgres.py:126
       │                      └─ engine/aura/retain_hook.py:apply_aura_retain_enrichment()
       │                           ├─ aura/classifier.py   → classify_intake()
       │                           ├─ aura/provenance.py  → enrich_provenance()
       │                           ├─ aura/promotion.py   → decide_fact_persistence()
       │                           ├─ aura/working_memory.py → save_working_memory()
       │                           ├─ aura/episodes.py    → group_facts_into_episodes()
       │                           └─ aura/store.py:insert_episodes() + pg/writes.py:update_memory_unit_episode_ids()
       └─ Fase 3  — consolidação (LLM) — cria memórias `observation` derivadas
```

A integração está **cabeada e ativa**: o hook roda dentro da transação de retain, e o
`memory_units.episode_id` é gravado por `pg/writes.py:198`.

### 3.2 Teste controlado

Bancos temporários, criados por esta execução, via API pública. Nenhum banco operacional tocado.
Conteúdo claramente artificial, identificador `AURA-VAL-2026`, 5 eventos cronológicos
(2026-11-20 09:00 → 10:00, dentro da janela de 1 h do agrupador), entidade comum.

**Cenário A — 3ª pessoa, `context: "laboratory incident"`** (banco `aura-production-validation`)
- Retain: `HTTP 200`, `items_count: 5`, LLM real (MiniMax-M3.1-Flash, 15.962 tokens in / 791 out).
- Persistidos: **16** `memory_units` (5 `world` do retain + 11 `observation` da consolidação).
- **Episódios criados: 0.** `episodes` do banco: 0 linhas.

**Cenário B — 1ª pessoa, sem narrador** (banco `aura-production-validation-exp`)
- Persistidos: 16 unidades. Classificação: 2 `experience`, 3 `world`, 11 `observation`.
- **1 episódio**: `ep_3b2fffeb44e55f39`, status `closed`, 09:15 → 10:00, **2 de 5 eventos**.
- 3 eventos (falha inicial, decisão, ação corretiva) ficaram de fora.

**Cenário C — 1ª pessoa com o agente como narrador no `context`** (banco `aura-production-validation-ep2`)
- Persistidos: 18 unidades (5 `experience` + 13 `observation`).
- **1 episódio: `ep_aab3e364590053cd`**, bank `aura-production-validation-ep2`,
  title `Episode: Aura, AURA-VAL-2026`, status `open`, `started_at 2026-11-20 09:00:00+00`,
  `ended_at 2026-11-20 10:00:00+00`, **5 de 5 eventos**.

Eventos persistidos do episódio `ep_aab3e364590053cd` (confirmados por `memory_units.episode_id`):

| # | `memory_id` | occurred_start | Texto (início) |
|---|---|---|---|
| 1 | `8dc7df8a-e7f7-4d59-842d-621f3bb5b323` | 09:00 | *While working on incident AURA-VAL-2026 … aborted with error E-4417 …* (sintoma inicial) |
| 2 | `6acb5fb0-6b81-4b1f-bc78-abf2f925bf87` | 09:15 | *Aura inspected the calibration log … sensor drift exceeded the tolerance threshold* (diagnóstico) |
| 3 | `afcf580e-8dae-45ac-b5d9-dd9d18492f07` | 09:30 | *Aura decided to recalibrate the AURA-VAL-2026 analyzer …* (decisão) |
| 4 | `63458bd1-f962-4849-a59e-8219f1c61737` | 09:45 | *Aura recalibrated the AURA-VAL-2026 analyzer with the reference solution …* (ação corretiva) |
| 5 | `72f7268c-4bd3-434c-b70b-33a2193e8cfc` | 10:00 | *Aura confirmed that the recalibration of AURA-VAL-2026 succeeded …* (resultado) |

### 3.3 Resultado das 10 verificações da Fase B

| # | Verificação | Resultado | Evidência |
|---|---|---|---|
| 1 | Memórias persistidas | **OK** | 18 unidades no cenário C; 5/5 `experience` com `episode_id` preenchido |
| 2 | Classificador identificou os tipos esperados | **PARCIAL** | Classificação do LLM é `world`/`assistant`→`experience`; o classificador Aura produziu `technical`/`decision`/`experience` — mas **nada disso foi persistido** (D1) |
| 3 | Fatos de experiência associados a um episódio | **OK (condicional)** | Somente fatos `experience` entram (D4). Cenário C: 5/5; Cenário B: 2/5; Cenário A: 0/5 |
| 4 | `episode_id` determinístico e persistido | **OK** | SHA-256 determinístico, estável entre execuções e entre bancos diferentes; gravado em `episodes` e `memory_units.episode_id` |
| 5 | Agrupamento idempotente | **OK (no nível do código)** | Ver §3.5 — via API o caminho real de re-retenção é o *delta retain* (§D8) |
| 6 | Metadados de proveniência preservados | **REPROVADO** | **D1** — `memory_units.metadata = {}` em 100% das linhas; `0` chaves `aura_*` em toda a base |
| 7 | Confiança dentro do intervalo válido | **NÃO VALIDADO** | **D1** — a confiança é calculada (0.45–0.98, faixa válida) mas nunca gravada; nenhum registro observável |
| 8 | Categorias de proveniência coerentes com o caminho de entrada | **NÃO VALIDADO** | **D1** — `declared`/`extracted`/`observed`/`inferred`/`verified` nunca chegam ao banco |
| 9 | Working memory não promove conteúdo descartável | **PARCIAL** | A regra está correta (`disposable` → `should_persist=False`, verificado por introspecção), mas `working_memory` = **0 linhas** em toda a base: o caminho público nunca a alimenta (**D3**) |
| 10 | Retenção tradicional continua funcionando | **OK** | Consolidação executou (5/5 processados), recall tradicional retorna 18 resultados, `documents`/`chunks`/`memory_links`/`unit_entities` íntegros |

### 3.4 Defeito D1 — CRÍTICO — os metadados Aura nunca são persistidos

`apply_aura_retain_enrichment` roda **depois** do insert:

- `orchestrator.py:919` → `insert_facts_batch(...)` grava `memory_units` com `fact.metadata`
  serializado **no momento do insert** (`engine/memories/pg/writes.py:91`: `json.dumps(fact.metadata)`).
- `orchestrator.py:990` → o hook Aura muta `fact.metadata` **em memória**
  (`retain_hook.py:71-84`: `aura_memory_kind`, `aura_classification_reason`;
  `provenance.py:88-93`: `aura_provenance_kind`, `aura_provenance_confidence`,
  `aura_source_document_id`, `aura_attachment_ids`, `aura_provenance_reason`;
  `retain_hook.py:85-86`: `aura_persistence_decision`, `aura_persistence_reason`).
- Nenhum código regrava `memory_units.metadata` depois. `pg/writes.py:198` grava **apenas**
  `episode_id` e `updated_at`.

**Medida:** `SELECT count(*) FROM memory_units WHERE metadata ? 'aura_memory_kind' OR metadata ? 'aura_provenance_kind' OR metadata ? 'aura_provenance_confidence' OR metadata ? 'aura_persistence_decision'` → **`0`**, sobre as 11.802 memórias de produção
(também `0` nas linhas dos 2 episódios pré-existentes em `aura-main`).

**Cascata no endpoint de recall:** `recall/episodes.py:223-245` (`event_provenance`) e `:248-267`
(`build_event`) leem a proveniência de `metadata`; `assemble_episode` (`:485-486`) filtra
`decisions` por `memory_kind == "decision"` e `outcomes` por `== "state_change"`.
Como nada disso é persistido, **proveniência, confiança, `decisions` e `outcomes` são sempre
vazios/nulos** — ver Etapa 4.

### 3.5 Idempotência do agrupamento (verificada por introspecção, sem escrita no banco)

- `_canonical_episode_id` (`aura/episodes.py:30-40`): SHA-256 sobre `bank_id + session_goal +
  textos ordenados + fact_type + entidades ordenadas`.
  → 5 execuções = **1 único id**; **estável** contra reordenação das entradas;
  **diferente** para outro `bank_id`.
- `group_facts_into_episodes` com os mesmos fatos, 2 execuções → **mesmos episode_ids**.
- `aura/store.py:70` — `INSERT … ON CONFLICT (episode_id, bank_id) DO UPDATE`: reprocessar os
  mesmos fatos converge para a mesma linha, sem duplicar.

### 3.6 Defeito D4 — MÉDIO — episódios cobrem apenas fatos `experience`

`retain_hook.py:116-119`: só entra no agrupamento quem tem `fact_type == "experience"` **ou**
`memory_kind == "experience"`. O classificador mapeia `world` → `technical` (`classifier.py:44-52`),
que persiste mas não vira episódio. Resultado: **fatos `world` — inclusive a falha inicial, a
decisão e a ação corretiva de um incidente escrito em 3ª pessoa — nunca entram em episódio**
(Cenário A: 0 episódios). Em primeira pessoa com o agente identified como narrador no `context`
(Cenário C), o extrator classifica como `assistant` → `experience` e o agrupamento fica completo.

### 3.7 Defeito D3 — MÉDIO — working memory inalcançável pelo caminho público

`retain_hook.py:105`: `if working_memory_unit_ids and session_id:` — o orchestrator chama o hook
**sem `session_id`** (`orchestrator.py:990-996`). Logo, nenhum item classificado como
`transient`/`state_change` ever é salvo em `working_memory`. Medida: **0 linhas** em `working_memory`
em toda a base de produção. As regras de promoção estão corretas (verificadas por introspecção:
`"test 1 temp scratch draft todo reminder note to self"` → `disposable` → `should_persist=False`),
mas a feature **não tem caminho de acionamento** a partir da API pública de retain.

### 3.8 Defeito D8 — BAIXO — delta retain curto-circuita antes do hook Aura

Re-retenção de conteúdo idêntico no mesmo `document_id` produz:
`[delta] Chunk diff: 5 unchanged, 0 changed` → `No chunk changes detected — updating document metadata only`.
A extração e o hook Aura **não são executados**. O estado final é idempotente (nenhum episódio novo,
`episodes` inalterado), mas por causa do *delta retain*, não por causa do `ON CONFLICT` do Aura.
Consequência: a idempotência **no nível do hook** não pôde ser exercitada via API pública e foi
verificada por introspecção (§3.5).

---

## 4. Fase C.1 — Episode Recall (REPROVADA)

Endpoint: `POST /v1/default/banks/{bank_id}/aura/recall/episodes` (descoberto no OpenAPI do fork;
`AuraEpisodeRecallRequest`: `query`, `limit`, `max_events_per_episode`, `types`, `tags`, `tags_match`,
`query_timestamp`, `trace`).

### 4.1 Consultas executadas (banco `aura-production-validation-ep2`, `trace=true`)

| # | Query | HTTP | Episódio retornado | Eventos |
|---|---|---|---|---|
| 1 | `Qual foi o sintoma inicial do incidente AURA-VAL-2026 com o erro E-4417?` | **500** | — | — |
| 2 | `Como o analisador AURA-VAL-2026 foi recalibrado e o lote reprocessado?` | 200 | `ep_aab3e364590053cd` | 5 |
| 3 | `Conte o incidente AURA-VAL-2026 completo, do erro ate o encerramento` | 200 | `ep_aab3e364590053cd` | 5 |

### 4.2 Resultado das 13 verificações da Fase C.1

| Verificação | Resultado | Evidência |
|---|---|---|
| Episódio correto entre os resultados | **OK** | `ep_aab3e364590053cd` nas queries 2 e 3 |
| `bank_id` correto | **OK** | `aura-production-validation-ep2` no cabeçalho e em cada episódio |
| Eventos em ordem cronológica | **OK** | 09:00 → 09:15 → 09:30 → 09:45 → 10:00 |
| Cada evento contém `memory_id` | **OK** | 5/5 |
| IDs correspondem às memórias persistidas | **OK** | os 5 `memory_id` conferem com `memory_units.id` do banco |
| Entidades esperadas aparecem | **OK** | 13 entidades do episódio, incluindo `AURA-VAL-2026`, `E-4417`, `sensor drift`, `reference solution` |
| Proveniência retornada | **REPROVADO** | `provenance: null` em todos os eventos e no episódio — **D1** |
| Confiança retornada | **REPROVADO** | `confidence: null` — **D1** |
| `decisions` contém os eventos de decisão | **REPROVADO** | `decisions: []`, embora o evento `afcf580e…` ("Aura **decided** to recalibrate…") seja classificado `decision` pelo classificador — **D1** |
| `outcomes` contém as mudanças de estado | **REPROVADO** | `outcomes: []` — **D1** |
| `event_count` corresponde | **OK** | `event_count: 5` = 5 eventos retornados |
| `events_truncated` reflete a truncagem | **OK** | com `max_events_per_episode=2` → `event_count: 2`, `events_truncated: true`, 2 eventos mais antigos |
| `score_breakdown` com os componentes | **OK** | `{"arm":1.0,"entity":0.1538,"temporal":0.9747,"completeness":1.0}` |
| Trace com os diagnósticos de recuperação | **OK** | `trace.aura`: `mode=episodes`, `candidate_episodes=1`, `selected_episodes=1`, `retrieved_events=5`, braços `semantic=5, bm25=5, graph=0, temporal=0`; `trace.summary.phase_metrics` com `parallel_retrieval`, `episode_expansion`, `episode_recall_total`; `trace.final_results` |

### 4.3 Defeito D2 — CRÍTICO — HTTP 500 no Episode Recall

**Sintoma:** consultas cujo texto contém um ano reconhecível pelo dateparser derrubam o endpoint.

```
POST /v1/default/banks/aura-production-validation-ep2/aura/recall/episodes
→ 500 {"detail":"can't compare offset-naive and offset-aware datetimes"}

Traceback:
  engine/aura/recall/episodes.py:331, in temporal_score
    if episode_end is not None and episode_end < window_start:
TypeError: can't compare offset-naive and offset-aware datetimes
```

**Reprodução determinística:**

| Query | HTTP |
|---|---|
| `Qual foi o sintoma inicial do incidente AURA-VAL-2026 com o erro E-4417?` | **500** |
| `o que aconteceu primeiro no incidente AURA-VAL-2026` | **500** |
| `incidente AURA-VAL-2026 erro E-4417` | **500** |
| `erro E-4417 AURA-VAL-2026` | 200 |
| `sintoma inicial` | 200 |
| `Como o analisador AURA-VAL-2026 foi recalibrado e o lote reprocessado?` | 200 |
| `Conte o incidente AURA-VAL-2026 completo, do erro ate o encerramento` | 200 |

**Causa raiz (verificada por introspecção do analisador, sem escrita):**
o analisador temporal resolve o ano de `AURA-VAL-2026` como uma janela e a devolve **naive**:

```
query "incidente AURA-VAL-2026 erro E-4417"
  → temporal_constraint = (datetime(2026,2,1,0,0) tz=None, datetime(2026,2,28,23,59,59,999999) tz=None)
query "erro E-4417 AURA-VAL-2026"
  → temporal_constraint = None
```

Ou seja: o dateparser encontra `2026` como **ano** e produz a janela de fevereiro de 2026 —
**sem timezone**. Em `temporal_score` (`aura/recall/episodes.py:327-336`), `window_start` (naive) é
comparado com `episode_end` (aware, lido de uma coluna `TIMESTAMPTZ`).

**Impacto:** qualquer identificador de incidente com ano — padrão ubíquo (`AURA-VAL-2026`,
`INC-2026-0042`) — derruba `POST /aura/recall/episodes` com HTTP 500, Depending do Token
adjacente. O recall tradicional (`/memories/recall`) não é afetado (o filtro temporal roda em SQL).

### 4.4 Comparação com o recall tradicional

| | Recall tradicional | Episode Recall |
|---|---|---|
| Endpoint | `POST /memories/recall` | `POST /aura/recall/episodes` |
| Semântica | fatos relevantes individualmente | o episódio completo relacionado à query |
| Resultado (mesma query 2) | 18 resultados (5 fatos-fonte + 13 `observation` derivados), sem estrutura de sequência | 1 episódio, 5 eventos ordenados, com `memory_id`, entidades, `score_breakdown` e trace |
| Comportamento | inalterado — segue funcionando | aditivo |

**O recall tradicional não foi quebrado nem substituído** — a implementação episódica é de fato aditiva.

### 4.5 Sobre o critério final de sucesso

> *"uma nova experiência retida pela API em produção deve ser agrupada em um episódio persistido, e uma
> consulta sobre qualquer parte dessa experiência deve conseguir recuperar o episódio completo, com
> eventos cronológicos, IDs de memória e proveniência"*

| Parte do critério | Resultado |
|---|---|
| Experiência agrupada em episódio persistido | **OK** (`ep_aab3e364590053cd`, 5/5 eventos) |
| Consulta sobre qualquer parte recupera o episódio completo | **PARCIAL** — funciona, mas 1 das 3 queries obrigatórias devolveu **HTTP 500** (D2) |
| Eventos cronológicos | **OK** |
| IDs de memória | **OK** |
| **Proveniência** | **REPROVADO** — `null` (D1) |

**O critério final NÃO é atendido**, por causa de D1 e D2.

---

## 5. Fase 5 — Isolamento entre bancos (APROVADA)

Segundo banco temporário: `aura-production-validation-iso`, identificador distinto `AURA-ISO-2026`,
5 eventos (2026-12-01 08:00 → 09:00) → **1 episódio `ep_abdc7775ea50a854`**, 5/5 eventos.

| Consulta | Banco consultado | Episódios retornados |
|---|---|---|
| `erro E-4417 AURA-VAL-2026` (termo do banco 1) | `…-iso` | apenas `ep_abdc7775ea50a854` — o episódio do banco 1 **não aparece** |
| `fault F-9021 AURA-ISO-2026` (termo do banco 2) | `…-ep2` | apenas `ep_aab3e364590053cd` — o episódio do banco 2 **não aparece** |
| `erro E-4417 AURA-VAL-2026` | `…-ep2` | apenas `ep_aab3e364590053cd` |
| `fault F-9021 AURA-ISO-2026` | `…-iso` | apenas `ep_abdc7775ea50a854` |

Recall tradicional: `…-ep2` → 18 resultados (todos do incidente AURA-VAL-2026);
`…-iso` → 5 resultados (todos do incidente AURA-ISO-2026). Nenhum vazamento cruzado.
**Isolamento por banco: APROVADO.**

---

## 6. Etapa 6 — Integridade e segurança (APROVADA)

| Verificação | Antes | Depois | Status |
|---|---|---|---|
| Health da API | healthy | healthy (`HTTP 200`, `db_pool_idle=8`) | OK |
| Serviço | `active` | `active` | OK |
| Revisão Alembic | `d8db3b253158` | `d8db3b253158` | OK |
| Nº de bancos | 11 | 11 (após limpeza) | OK |
| `memory_units` totais | 11.802 | **11.802** | OK |
| `memory_units` dos bancos operacionais | 11.802 | **11.802** | OK |
| Dados artificiais em bancos operacionais | — | **0** (`AURA-VAL-2026`, `AURA-ISO-2026`, `E-4417`, `F-9021` → nenhuma ocorrência) | OK |
| Episódios | 2 (`aura-main`) | 2 (`aura-main`) | OK |
| `working_memory` / `procedures` | 0 / 0 | 0 / 0 | OK |
| `~/.hindsight/profiles/local.env` | mtime 11:18:07 | mtime 11:18:07 | inalterado |
| `~/.hindsight/profiles/hermes.env` | mtime 2026-11-21 | mtime 2026-11-21 | inalterado |
| `~/.hermes/hindsight/config.json` | mtime 2026-11-24 | mtime 2026-11-24 | inalterado |
| `~/.config/systemd/user/hindsight.service` | mtime 03:00:26 | mtime 03:00:26 | inalterado |
| `~/.config-rag/flake.nix` / `flake.lock` | mtime 02:45 / 11:33 (pré-existentes) | idem | inalterado |
| Repo `hindsight-auradesk` | só `?? AGENTS.md.bak.1795922784` (pré-existente) | idem | **nenhuma alteração de código** |

**Hermes:** `~/.hermes/hindsight/config.json` → `"mode": "local_external"`, `"profile": "local"`,
**`"api_url": "http://127.0.0.1:8919"`**, `"bank_id": "hermes"` — **inalterado** e apontando para a
porta servida pelo fork.

**Limpeza executada.** Os 4 bancos temporários (`aura-production-validation`,
`…-exp`, `…-ep2`, `…-iso`) foram criados por esta execução (`created_at` 2026-11-29 15:42–15:54 UTC,
inexistentes na lista original de 11) e removidos pela operação pública documentada
`DELETE /v1/default/banks/{bank_id}` ("Delete an entire memory bank … destructive operation that
cannot be undone"), **após** o salvamento das evidências. Nenhum banco preexistente foi excluído.
Estado final: 11 bancos, 11.802 memórias — **idêntico ao estado inicial**.

---

## 7. Resumo dos defeitos

| ID | Severidade | Defeito | Local | Efeito |
|---|---|---|---|---|
| **D1** | **Crítico** | Metadados Aura (`aura_memory_kind`, `aura_provenance_*`, `aura_persistence_decision`) são calculados **depois** do insert e nunca persistidos | `orchestrator.py:919` vs `:990`; `retain_hook.py:71-93`; `pg/writes.py:91` | `memory_units.metadata = {}` (0 chaves `aura_*` em 11.802 linhas); proveniência, confiança, `decisions` e `outcomes` sempre vazios/nulos no recall |
| **D2** | **Crítico** | `TypeError: can't compare offset-naive and offset-aware datetimes` → **HTTP 500** | `aura/recall/episodes.py:331` (`temporal_score`) | Episode Recall quebra com qualquer identificador contendo ano (`AURA-VAL-2026`) |
| **D3** | Médio | Working memory nunca alimentada pelo caminho público (`session_id` não é passado) | `retain_hook.py:105`; `orchestrator.py:990-996` | `working_memory` = 0 linhas; promoção de transitórios inexistente em produção |
| **D4** | Médio | Só fatos `experience` formam episódios; `world` → `technical` e fica de fora | `retain_hook.py:116-119`; `classifier.py:44-52` | Incidentes escritos em 3ª pessoa não geram episódio (0 episódios no Cenário A) |
| **D8** | Baixo | Delta retain curto-circuita antes do hook Aura | `orchestrator` (fase delta) | Idempotência do Aura não é exercitada via API pública |
| R1 | Info | `hindsight_api` vem do snapshot Nix, não do checkout | `flake.nix` pin `ca2ba748…` | Commit novo no checkout exige rebuild Nix |
| R2 | Info | `~/.hindsight/profiles/local.fork-state.json` inexistente | — | Estado real em `local.service-state.json` |

---

## 8. Conclusão por fase

| Fase | Classificação | Justificativa |
|---|---|---|
| **Fase A** | **APROVADA** | Revisão Alembic, 5 tabelas, 2 colunas, 10 índices e 8 FKs conferem integralmente com a migration `d8db3b253158`; isolamento por `bank_id` presente e verificado |
| **Fase B** | **APROVADA COM RESSALVAS** | Agrupamento em episódio funciona (5/5 eventos, `episode_id` determinístico e persistido, span temporal correto, idempotência verificada). Falham os itens 6, 7, 8 (metadados/proveniência/confiança nunca persistidos — D1) e o item 9 fica incompleto (working memory inalcançável — D3); cobertura de episódios limitada a fatos `experience` (D4) |
| **Fase C.1** | **REPROVADA** | O mecanismo central funciona (episódio correto, 5 eventos cronológicos, `memory_id`, entidades, `event_count`, `events_truncated`, `score_breakdown`, trace; recall tradicional intacto e aditivo), **mas**: 1 das 3 consultas obrigatórias devolveu **HTTP 500** (D2) e 4 das 13 verificações falham estruturalmente — proveniência, confiança, `decisions` e `outcomes` — por consequência direta de D1 |

### Distinção entre teste funcional de produção e testes anteriores

Os resultados deste documento são **100% funcionais em produção**: serviço real (`hindsight.service`),
banco real (pg0/PostgreSQL 18.1.0 de produção), **LLM real** (MiniMax-M3.1-Flash via
`openai_compatible_llm`, com consumo de tokens registrado no log do serviço: 15.962 in / 791 out na
retenção, 5.301 in / 560 out na consolidação), dados reais gravados em `memory_units`, `episodes`,
`entities`, `unit_entities`, `memory_links` e `documents`.

**Não** foram executados, nesta validação, os testes unitários do `hindsight-api-slim` (~500 arquivos)
nem a suíte blackbox `hindsight-system-tests`. As únicas execuções de código isolado foram
**introspecções read-only** (sem escrita no banco) para caracterizar com precisão D1, D2 e a
idempotência (§3.5) — executadas com o interpretador do venv de produção, importando o mesmo código
do serviço em execução.

Nenhum arquivo de código do fork foi alterado; nenhum commit foi criado; nenhuma branch foi alterada.

---

*Relatório gerado por validação automatizada em produção. Evidências brutas preservadas em
`~/.config-rag/docs/evidence-aura-validation-2026-11-29/` (dump de `memory_units`/`episodes` por
banco, respostas completas do episode recall e do recall tradicional).*
