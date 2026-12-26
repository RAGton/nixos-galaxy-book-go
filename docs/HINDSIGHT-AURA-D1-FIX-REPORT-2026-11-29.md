# CORREÇÃO D1 — PERSISTÊNCIA DOS METADADOS AURA NO RETAIN

**Data:** 2026-11-29
**Repositório:** `hindsight-auradesk` @ `main` (base `ca2ba748f05753d07c5f299fda143a6efb6690ff`)
**Escopo:** exclusivamente o defeito **D1** do [relatório de validação em produção](HINDSIGHT-AURA-PRODUCTION-VALIDATION-REPORT-2026-11-29.md) de 2026-11-29.
**Nenhum commit, push, release, alteração de migration, Nix, Hermes ou configuração de serviço.**

> **Nota de escopo:** a entrega do D1 inclui uma **neutralização** (§2.3). Persistir as chaves
> `aura_*` na coluna que guarda o metadata do documento expõe o bookkeeping do motor como se fosse
> metadata do remetente e quebra a escrita do caminho delta. A neutralização não é um efeito
> colateral tolerado: sem ela, o D1 quebra 4 contratos blackbox já existentes. Nenhum outro
> defeito (D2, D3, D4, D8) foi tocado.

---

## 1. Causa raiz confirmada

O `memory_units.metadata` é serializado **a partir do fato no momento do INSERT**
(`engine/memories/pg/writes.py:91` — `metadata_jsons.append(json.dumps(fact.metadata))`).
O hook Aura, porém, roda **depois** do insert e muta `fact.metadata` **só em memória**:

| Passo | Arquivo:linha | O que acontece |
|---|---|---|
| 1 | `engine/retain/orchestrator.py:919` | `insert_facts_batch(...)` — a linha é criada com o metadata **daquele instante** |
| 2 | `engine/retain/orchestrator.py:990` | `apply_aura_retain_enrichment(...)` — classifica, enriquece proveniência, decide persistência |
| 3 | `engine/aura/retain_hook.py` (antigo) | escreve `aura_*` em `fact.metadata` — **depois** da escrita |
| 4 | `engine/memories/pg/writes.py:198` | único write posterior: `SET episode_id = $1, updated_at = $2` — **só** o vínculo do episódio |

**Resultado medido em produção:** `SELECT count(*) FROM memory_units WHERE metadata ?| array['aura_memory_kind', …]`
→ **0**, sobre 11.802 memórias. Os 9 metadados Aura nunca chegaram a nenhuma linha.

### 1.1 Achado secundário — o metadata do fato é compartilhado

`engine/retain/fact_extraction.py:3595` (e `:3817`) constroem o fato com
`metadata=content.metadata` — **o mesmo objeto `dict`** que o `RetainContent` carrega, compartilhado
por todos os fatos extraídos daquele conteúdo.

Consequência: carimbar `fact.metadata` **in place** daria a **todos** os fatos de um conteúdo o
valor do **último** fato — e despejaria as chaves `aura_*` na metadata do próprio documento.
Por isso a correção copia a bag por fato (`fact.metadata = dict(fact.metadata or {})`).

### 1.2 O que a correção **não** precisou fazer

Não há migration, nem nova tabela, nem novo `UPDATE`, nem nova ida ao banco: o metadata viaja
**no INSERT que já existia**. A correção é **ordem**, não transporte.

---

## 2. Decisão arquitetural

**A correção enriquece os fatos ANTES do insert e mantém o agrupamento de episódios DEPOIS.**

O hook Aura faz duas coisas com requisitos opostos:

| Meia | Precisa de | Quando |
|---|---|---|
| Intake (classificação, proveniência, decisão de persistência) | nada além do fato | **antes** do insert |
| Episódios (agrupar, gravar `episodes`, linkar `memory_units.episode_id`) | os `unit_ids` que o INSERT devolveu | **depois** do insert |

Abstração reutilizada: **a serialização do `fact.metadata` que o próprio INSERT já faz**. Sem SQL
novo, sem ida extra ao banco, sem round-trip — e atomicidade de graça, porque o metadata entra na
mesma transação que a linha.

### 2.1 Por que o caminho passa pela store

O intake é decidido **pela store**, não pelo orchestrator: a store é a fronteira de extensão
(`HINDSIGHT_API_MEMORIES_EXTENSION`) e é quem sabe se o backend carrega o motor Aura. Um store que
não implementa o hook fica com o comportamento **exatamente** como antes — requisito expresso da
missão ("stores sem suporte específico ao Aura continuam funcionando").

O default da interface é no-op (`memories/base.py`), a implementação Postgres aplica o gate de
backend (`aura_supported_by`), e o orchestrator apenas pede que a store carimbe os fatos.

### 2.2 Semântica de merge (política de conflito)

O `fact.metadata` é uma bag de metadata **do documento** (`dict[str, str]`, valores nulos
descartados por `drop_null_values`). A correção:

- **overlay namespaced**: as chaves `aura_*` são do namespace da Aura e sobrescrevem apenas a si mesmas;
- **nada é removido**: uma chave do usuário (`"source": "crm"`) continua na linha — verificado em teste;
- **idempotente**: reexecutar produz os mesmos valores (as decisões são funções puras do fato);
- **por fato**: cada fato recebe a sua própria bag (§1.1).

### 2.3 O namespace `aura_*` é interno — e o primeiro corte o expôs

Persistir as chaves `aura_*` na **mesma coluna** que guarda o metadata do documento não as torna
metadata da memória. `memory_units.metadata` tem uma semântica já estabelecida: é o **carimbo do
documento** (copiado do `content.metadata`, e substituído wholesale pelo caminho delta). As chaves
`aura_*` são o **bookkeeping do motor** — o que ele descobriu sobre um fato — e não o que o
remetente mandou.

**Como isso foi descoberto:** a correção do D1 passou nos testes que ela adicionou e **quebrou 4
contratos blackbox já existentes**. Cada um medido:

| Story blackbox | Contrato quebrado |
|---|---|
| `test_01_retain_and_recall.py::test_a_retained_memory_comes_back_from_recall` | `berlin.metadata == {}` — um documento sem metadata voltava com 8 chaves `aura_*` |
| `test_46_source_priority.py::test_the_provenance_stamp_reaches_the_model` | `metadata == {"source": "guide"}` — voltava com a bag do motor ao lado |
| `test_46_source_priority.py::test_a_document_with_no_metadata_sends_none` | `metadata` **ausente** no output do reflect — voltava presente |
| `test_11_replace_document.py::test_re_sending_the_same_document_edits_no_fact` | `updated_at` dos fatos mudava (`21:53:06.724973` → `21:53:07.357843`) num re-send sem mudança |

**Causa raiz da regressão (a mesma nos quatro):** as chaves internas foram gravadas na coluna que
tem a semântica de carimbo do documento. Isso produziu dois efeitos distintos:

1. **Vazamento** — as superfícies públicas (recall, reflect, listagem de curadoria) passaram a
   reportar o bookkeeping do motor como se fosse metadata do remetente.
2. **Escrita espúria** — a comparação que decide se um fato "foi editado" (`memories/pg/retain.py:344`)
   comparava a bag inteira contra o carimbo do documento. Com as chaves `aura_*` na linha, a
   comparação era **sempre verdadeira** → o `UPDATE` disparava → `updated_at` mudava → quebrava o
   contrato de #5614 ("re-send de documento inalterado não edita fato"). O mesmo efeito apagava as
   chaves `aura_*` dos sobreviventes no caminho delta (§6.1).

**Neutralização adoptada — uma regra, um lugar, sem migration.** O prefixo `aura_` é o namespace
interno do motor Aura; a regra passou a ser: *o metadata público de uma memória é o que o
remetente anexou; o namespace do motor fica dentro do motor*.

| Peça | Onde | Papel |
|---|---|---|
| `public_metadata()` + `AURA_METADATA_PREFIX` | `engine/metadata_utils.py` (junto de `drop_null_values`/`as_string_metadata`, o ponto canônico das regras de metadata do projeto) | separa o namespace interno do carimbo do remetente |
| `MemoryFact.parse_metadata` | `engine/response_models.py` | recall API e reflect tool devolvem **só** o carimbo |
| `list_memory_units` / `get_memory_unit` | `engine/memory_engine.py` | listagem de curadoria (MCP `list_memories`, control plane, endpoint HTTP) |
| comparação do relabel | `engine/memories/pg/retain.py` e `engine/memories/base.py` | decide "o fato mudou?" pelo **carimbo**, não pela bag inteira |

**O que deliberadamente continua lendo a bag completa:** o motor Aura. `memories/pg/episodes.py`
monta `EpisodeUnit.metadata` a partir da coluna crua, e `aura/recall/episodes.py` lê dali
`aura_provenance_*`/`aura_memory_kind` — é o consumidor legítimo dessas chaves. A **store** também
permanece crua (o filtro é do engine): a leitura interna continua observando exatamente o que está
gravado, e o export/import entre bancos (`transfer/export.py`, `memories/pg/transfer.py`) leva as
chaves junto, para que um banco migrado não perca o estado do motor.

**Por que sem migration:** `memory_units` não tem coluna JSONB livre por unidade além de `metadata`
(`observation_scopes`, `text_signals`, `attachment_ids` são modeladas), e a migration `d8db3b253158`
— "New metadata keys (managed in code, JSONB/CLOB)" — já declara essa intenção de projeto: as chaves
Aura moram no JSONB do metadata, **gerenciadas em código**. Neutralizar em código, sem alterar o
schema, é a menor mudança compatível com essa intenção.

---

## 3. Arquivos alterados

| Arquivo | Mudança |
|---|---|
| `hindsight-api-slim/hindsight_api/engine/aura/retain_hook.py` | **Nova** `enrich_facts_with_aura_metadata()` (pura, idempotente, cópia da bag por fato) e `aura_supported_by()`; `apply_aura_retain_enrichment()` passa a **ler** a decisão de `fact.metadata` em vez de recalcular |
| `hindsight-api-slim/hindsight_api/engine/memories/base.py` | **Novo** `enrich_facts_with_aura()` na interface da store — default no-op; comparação do relabel passa a comparar o metadata do remetente (§2.3) |
| `hindsight-api-slim/hindsight_api/engine/memories/postgres.py` | Implementação: gate de backend + chamada da função pura |
| `hindsight-api-slim/hindsight_api/engine/memories/pg/retain.py` | Comparação do relabel passa a comparar o metadata do remetente (§2.3) — nada mais |
| `hindsight-api-slim/hindsight_api/engine/retain/fact_storage.py` | Fachada de retain sobre a store (mesmo padrão das outras funções do módulo) |
| `hindsight-api-slim/hindsight_api/engine/retain/orchestrator.py` | Chamada **imediatamente antes** do `insert_facts_batch`, dentro da transação da fase 2 |
| `hindsight-api-slim/hindsight_api/engine/metadata_utils.py` | **Novo** `public_metadata()` + `AURA_METADATA_PREFIX` (§2.3) |
| `hindsight-api-slim/hindsight_api/engine/response_models.py` | `MemoryFact.parse_metadata` passa a devolver só o metadata do remetente (§2.3) |
| `hindsight-api-slim/hindsight_api/engine/memory_engine.py` | `list_memory_units` / `get_memory_unit` passam a devolver só o metadata do remetente (§2.3) |
| `hindsight-api-slim/tests/test_aura_metadata_persistence.py` | **Novo** — 21 testes |
| `hindsight-system-tests/tests/test_120_aura_episode_recall.py` | Story blackbox (2 stories) |

Nenhuma migration, nenhum `api/http.py`, nenhum cliente gerado, nenhum controle de plano.

### 3.1 Funções existentes reutilizadas (inalteradas)

`classify_intake`, `enrich_provenance`, `decide_fact_persistence` (intake);
`group_facts_into_episodes`, `insert_episodes`, `update_memory_unit_episode_ids` (episódios);
`drop_null_values`/`as_string_metadata` (semântica de metadata do projeto).

---

## 4. Testes adicionados

### 4.1 `hindsight-api-slim/tests/test_aura_metadata_persistence.py` (21 testes)

| Grupo | Cobre |
|---|---|
| `TestEnrichment` | as 9 chaves são gravadas; classificação; proveniência com confiança em `[0,1]`; **metadata preexistente preservado**; **cada fato com sua própria bag** (o dict compartilhado do content não é tocado); idempotência; conteúdo descartável → `drop`; só Postgres carrega Aura |
| `TestPersistence` | **as chaves chegam ao Postgres**; a metadata que a linha já carregava sobrevive ao lado delas; cada fato gravado com a **sua** classificação; o vínculo do episódio continua; **o endpoint devolve proveniência, confiança e `decisions`**; um banco não é tocado pelo retain de outro; **falha no enriquecimento não deixa memória meio-enriquecida**; store sem suporte Aura escreve as mesmas linhas de antes; o recall clássico continua respondendo |
| `TestPublicSurfaces` | a listagem e o recall mostram **só** o metadata do remetente; um documento sem metadata não ganha nenhum |
| `TestStoreContract` | o default da interface é no-op |

Os testes de persistência leem o estado **gravado** pela **API da store**
(`get_memories().list_memory_units`) — a camada que é dona da coluna — e não por SQL direto; as
superfícies públicas são verificadas pela **API da engine** (`memory.list_memory_units`) e pelo
**endpoint HTTP** de recall.

### 4.2 `hindsight-system-tests/tests/test_120_aura_episode_recall.py` (2 stories)

- `test_a_retained_fact_carries_what_aura_worked_out_about_it` — ponta a ponta, contra um **processo
  `hindsight-api` real**, pelo **cliente publicado**: os eventos do episódio devolvem `provenance`,
  `confidence` e `memory_kind` — ou seja, o que o motor gravou na linha **foi lido de volta**.
- `test_the_aura_keys_stay_out_of_the_callers_metadata` — a mesma memória, pela listagem pública,
  mostra **apenas** `{"source": "crm"}`: o namespace do motor não é o metadata de quem escreveu.

**Verificação de que as stories prendem o contrato:** com as correções em `git stash`, a story de
proveniência fica **vermelha** (o episódio não tem proveniência, porque nada foi gravado); com elas,
fica **verde**.

---

## 5. Comandos executados e resultados

| Comando | Resultado |
|---|---|
| `uv run pytest tests/test_aura_metadata_persistence.py` | **21 passed** |
| `uv run pytest tests/test_aura_*.py` (suíte Aura) | **108 passed** |
| `./scripts/run-aura-baseline-tests.sh` (suíte canônica do projeto) | **10952 passed, 2721 skipped, 4 xfailed, 0 failed** |
| `uv run pytest tests/ -q -k "retain or memories or store"` | 2560 passed, 27 skipped, 2 xfailed, **4 failed, 20 errors** — ver §5.1 |
| `uv run pytest tests/test_120_aura_episode_recall.py` (system-tests) | **5 passed** |
| `uv run pytest tests/ -q` (system-tests, suíte blackbox completa) | **511 passed, 2 skipped, 0 failed** — antes da neutralização: 4 failed, 506 passed, 2 skipped |
| `./scripts/hooks/lint.sh` | **All lints passed ✓** |
| `uv run ruff check .` | All checks passed |
| `uv run ruff format --check` | **1191 files already formatted** |
| `uv run ty check hindsight_api/` | All checks passed |

### 5.1 Verificação A/B da regressão (o que a neutralização prende)

| Cenário | Resultado |
|---|---|
| Árvore **sem** o D1 (correções em `git stash`) | as 4 stories de contrato existente ficam **verdes** — é o baseline do repositório |
| Árvore **com** o D1, **sem** a neutralização | as 4 stories ficam **vermelhas** (`metadata` com chaves `aura_*`; `updated_at` mudando) — regressão medida |
| Árvore **com** D1 **+ neutralização** | as 4 stories ficam **verdes** |

A story nova de proveniência segue o mesmo desenho — verificado com as **mudanças de produção em
stash** e o arquivo de story no lugar:

- `test_a_retained_fact_carries_what_aura_worked_out_about_it` → **FAILED** (`TypeError: 'NoneType'
  object is not subscriptable` — o episódio volta sem proveniência, porque nada foi gravado na linha);
- `test_the_aura_keys_stay_out_of_the_callers_metadata` → **PASSED** nos dois estados (é a metade
  "não vaza", que precisa valer antes e depois).

### 5.2 A seleção ampla (`-k "retain or memories or store"`) — o que é falha de ambiente

Essa seleção **inclui** os marcadores `hs_llm_core`/`hs_llm_mat`, que exigem **chave de provedor
LLM real** — ausente neste ambiente. Resultado: 2560 passed, **4 failed**, **20 errors**, todos
com `ValueError: HINDSIGHT_API_LLM_API_KEY...` ou `ValueError: LLM API key...`.

| Teste | Causa | É do D1? |
|---|---|---|
| `test_retain.py::test_custom_extraction_mode` | sem chave de LLM real | não |
| `test_retain.py::test_verbatim_extraction_mode` | sem chave de LLM real | não |
| `test_retain_reflect_output_language.py::test_retain_configured_output_language_overrides_source_language` | sem chave de LLM real | não |
| `test_admin_backup_restore.py::test_backup_tables_covers_entire_schema@backup_restore` | **defeito pré-existente** — ver §6.3 | não (verificado: falha também na árvore limpa) |

A seleção canônica do projeto (`./scripts/run-aura-baseline-tests.sh`) exclui exatamente os
marcadores `hs_llm_core`/`hs_llm_mat` — e passa integralmente.

### 5.3 Ajustes de ambiente (não são mudanças de repositório)

- O venv do workspace estava **sem os console scripts** (`hindsight-api`), o que impedia a suíte
  blackbox de subir o servidor (`Failed to spawn: hindsight-api`). Resolvido com
  `uv sync --frozen --extra local-ml --extra embedded-db --extra test --reinstall-package
  hindsight-api-slim`, que recriou os scripts a partir do `entry_points.txt` já declarado. O script
  da suíte canônica faz um `uv sync` sem o extra `local-ml` e **remove** o script de novo — o
  sintoma é o mesmo, e o conserto é o mesmo.
- Os 12 testes de persistência do D1 **pulam** sem o extra `local-ml` (o fixture `embeddings`
  exige o modelo local). Verificados com o extra instalado: **21 passed**. O CI, que instala
  `--all-extras`, roda todos.

---

## 6. Limitações e riscos restantes

### 6.1 Risco principal — o *delta retain* apaga as chaves Aura dos sobreviventes

**Medido.** O caminho delta (`engine/memories/pg/retain.py:360`, `SET tags = $3, metadata = $4,
observation_scopes = $5` — e o caminho equivalente em `engine/memories/base.py:4004`) substitui
`memory_units.metadata` **pela bag do documento**, que é a semântica documentada dele ("uma
documento cuja metadata foi limpa deve limpá-la nos sobreviventes").

Antes da correção isso não custava nada — nenhuma linha tinha metadata Aura. Agora custa: um
re-retain do **mesmo documento** deixa os sobreviventes **sem** as chaves Aura, enquanto os fatos
reextraídos do chunk que mudou as recebem. Verificado: após um delta retain de conteúdo idêntico,
as 3 memórias passaram de metadata Aura completa para `{}`.

**Por que não foi corrigido aqui:** o caminho delta está **explicitamente fora do escopo** desta
missão ("D8: alteração do delta retain"), e a correção seria em `memories/pg/retain.py` e
`memories/base.py` — alterar a semântica documentada do delta ("set in full") exige uma decisão
própria (preservar só o namespace `aura_*`? como?). **Requer uma missão própria**, naturalmente
junto com D8.

**Efeito parcial da neutralização (§2.3):** a comparação do relabel passou a comparar só o
carimbo do remetente, então um re-send **sem nenhuma mudança** não escreve mais nada — e os
sobreviventes **mantêm** as chaves Aura. O apagamento continua acontecendo **quando o relabel
escreve** (tags/scoping mudaram, ou o documento não tinha metadata): aí o `SET metadata = $4`
substitui a coluna inteira, como sempre.

### 6.2 Outros riscos / notas

- **Observações derivadas não carregam metadata Aura.** São memórias criadas pela **consolidação**,
  não pelo retain — não passam pelo hook. Coerente com o desenho (o episódio é feito dos fatos-fonte),
  mas vale saber que `aura_*` só existe nas memórias `experience`/`world`.
- **Idempotência da enrichização.** O hook pós-insert chama a função pura de novo. É idempotente
  (decisões puras, mesma entrada → mesma saída) e não custa I/O, mas é uma segunda aplicação.
- **Store de terceiro.** A nova interface tem default no-op; uma store externa que implemente
  `apply_aura_retain_enrichment` mas não `enrich_facts_with_aura` continua sem metadata Aura
  (comportamento de antes) — e o episódio, que ela mesma cria, seguirá sem proveniência.
- **O export/import entre bancos leva as chaves `aura_*` junto** (`transfer/export.py`,
  `memories/pg/transfer.py`): o arquivo exportado mostra o que o motor gravou, e o banco de destino
  recebe o estado do motor. Decisão deliberada — o export é artefato de migração de banco, não uma
  visão pública de "o metadata da memória". As **superfícies públicas** (§2.3) são as de leitura do
  dia a dia: recall, reflect, listagem e detalhe de curadoria.
- **Um bloco de testes novo depende do extra `local-ml`.** Na suíte canônica local
  (`./scripts/run-aura-baseline-tests.sh`, que sincroniza sem `local-ml`), os 12 testes de
  persistência **pulam** — o fixture `embeddings` exige o extra — e só os 9 testes puros rodam.
  Os jobs de CI que instalam `--all-extras` rodam todos. Verificado localmente com o extra
  instalado: **21 passed**.

### 6.3 Defeito pré-existente encontrado (documentado, **não** corrigido)

**O backup de um banco perde as tabelas do motor Aura.**
`tests/test_admin_backup_restore.py::test_backup_tables_covers_entire_schema` falha:

```
AssertionError: Tables exist in the schema but are missing from BACKUP_TABLES
(their data would be lost on restore): ['episodes', 'memory_unit_history',
'procedure_history', 'procedures', 'working_memory']
```

O `BACKUP_TABLES` da ferramenta de backup não lista as tabelas criadas pela migration do motor Aura
(`d8db3b253158`). Um `restore` de um banco exportado, portanto, **perde episódios, working memory e
procedimentos**.

**Não é do D1** — verificado: a mesma falha ocorre **na árvore limpa**, sem nenhuma das mudanças
deste trabalho. E o defeito é da **Fase A do Aura** (a migration), não da persistência do metadata
no retain. Aparece mascarado na suíte canônica porque o teste **pula** sem o extra `local-ml`.

**Por que não foi corrigido aqui:** está fora do escopo do D1 e mexeria na ferramenta de backup
(`hindsight-admin`), em código que nada desta missão toca. **Precisa de uma missão própria** —
recomendação: incluir `episodes`, `working_memory`, `procedures`, `procedure_history` e
`memory_unit_history` no `BACKUP_TABLES`.

---

## 7. D2, D3, D4 e D8 — intocados

| Defeito | Status | Verificação |
|---|---|---|
| **D2** — normalização temporal do Episode Recall (`TypeError` offset-naive vs aware → HTTP 500) | **intocado** | `engine/aura/recall/` não aparece no diff |
| **D3** — working memory / `session_id` | **intocado** | `aura/working_memory.py` não aparece no diff; `save_working_memory` continua exigindo `session_id` |
| **D4** — tipos que formam episódios | **intocado** | `aura/episodes.py` não aparece no diff; o filtro `fact_type == "experience" or memory_kind == "experience"` segue igual |
| **D8** — delta retain | **intocado** | a **semântica** do delta não mudou: `SET metadata = $4` ("set in full") segue igual, e o `SET tags/scopes` segue igual. O que mudou no caminho delta foi **apenas a comparação** que decide *se* há escrita — o contrato de #5614 ("re-send inalterado não edita fato"), que a correção do D1 havia quebrado (§2.3). Ver também §6.1 |

O diff completo são **9 arquivos de produção + 1 teste novo + 1 story**, todos no caminho do intake
ou na neutralização do namespace interno.

---

## 8. Critérios de aceite

| # | Critério | Status | Onde está provado |
|---|---|---|---|
| 1 | Os metadados Aura são efetivamente persistidos no PostgreSQL | **OK** | `test_the_aura_keys_reach_the_database`; story blackbox |
| 2 | A proveniência e a confiança podem ser lidas posteriormente | **OK** | `test_the_endpoint_reads_the_provenance_back` (`provenance.kind`, `confidence`), story blackbox |
| 3 | Os metadados preexistentes são preservados | **OK** | `test_the_stored_metadata_keeps_what_it_carried` (coluna) + `test_the_listing_shows_only_the_callers_metadata` (público) |
| 4 | Atomicidade e isolamento comprovados | **OK** | `test_a_failing_enrichment_leaves_nothing_half_written`, `test_a_bank_is_untouched_by_another_banks_retain`; sem escrita fora da transação — o metadata entra no INSERT já existente |
| 5 | O namespace interno não vaza para as superfícies públicas | **OK** | `TestPublicSurfaces` (3 testes) + story `test_the_aura_keys_stay_out_of_the_callers_metadata` |
| 6 | Os testes de regressão passam | **OK** | suíte canônica: **10952 passed / 0 failed**; suíte Aura: **108 passed**; system-tests: **511 passed / 0 failed** |
| 7 | A alteração permanece restrita ao D1 | **OK** | §7 |
