# Plano de implementação — Rodada F3, F4 e F5

**Branch:** `feature/series-collections-f3`  
**Base:** `feature/edicao-massa-f2`  
**Escopo:** séries e coleções; calendário de leitura; empréstimos.  
**Regra de integração:** nenhuma alteração em `main`, nenhum merge ou deploy nesta rodada. APK e homologação física ficam reservados à rodada final.

## Princípios comuns

- Preservar o fluxo compartilhado entre visitante e conta autenticada, e as persistências independentes.
- Não duplicar exemplares físicos nem mover cópias implicitamente.
- Manter Feature-First, regras fora das páginas e cobertura de regressão.
- Não declarar uma fase concluída até CI integral verde e revisão do diff.
- Não transformar metadados editoriais em eventos de aquisição.

## F3 — Séries e coleções

### Modelo semântico

- **Obra/série:** agrupamento lógico de volumes relacionados, identificado pelo `workId` do catálogo.
- **Edição:** publicação comercial específica; preservar `EditorialFormat` (padrão, 2 em 1, 3 em 1, omnibus, remix, especial, box ou outro).
- **Exemplar:** unidade física que pertence a exatamente um acervo por vez.
- **Metadados por exemplar:** série, volume e total persistidos pela F2; não substituir silenciosamente os metadados editoriais da edição.

### Regras de contagem

- Edição padrão conta um volume original quando o intervalo editorial não estiver informado.
- Edições 2 em 1, 3 em 1 e omnibus usam `originalVolumeStart` e `originalVolumeEnd` quando disponíveis; não inferir intervalo apenas pelo rótulo.
- Remix, especial e box não entram na contagem sequencial automaticamente; devem permanecer identificados como formatos especiais.
- Edições da mesma obra são agrupáveis sem fundir exemplares ou apagar edições distintas.
- Valores ausentes/ambíguos são apresentados como pendentes de classificação, nunca inventados.

### Entregas e aceite

1. Projeção de séries por obra e coleção, sem quebrar a listagem atual por edição.
2. Resumo de volumes físicos, intervalos originais cobertos, lacunas e formatos especiais.
3. Filtros/ordenação por série e volume sem alterar o acervo.
4. Testes para One Piece 3 em 1, edição padrão, omnibus, remix, duplicatas de edição, lacunas e exemplares em acervos distintos.
5. Visitante/conta devem exibir os mesmos dados e regras; sincronização não pode criar cópia duplicada.

## F4 — Calendário de leitura

### Entregas

1. Calendário mensal navegável com indicação de dias com páginas registradas.
2. Seleção de dia atualiza o detalhe diário e o histórico sem alterar o dia do dispositivo.
3. Navegação de mês preserva fuso local e trata datas como datas civis, evitando deslocamento por UTC.
4. Estados vazio, carregando, erro e retry.
5. Metas diárias e páginas lidas devem usar a mesma fonte do Paginômetro; releituras não podem inflar páginas únicas.
6. Testes para virada de mês/ano, mês sem registros, dia futuro, fuso local, seleção de dia e consistência com o histórico semanal.

## F5 — Empréstimos

### Entregas

1. Melhorar a visão de empréstimos ativos, aguardando ação, atrasados e histórico.
2. Exibir claramente papel (quem emprestou/recebeu), estado, vencimento e dias de atraso.
3. Filtros por estado e busca por título, com estados vazios e retry.
4. Confirmações explícitas para ações irreversíveis ou que liberam exemplar.
5. Impedir ações incompatíveis com o estado atual; atualizar a interface após sucesso e manter estado anterior em caso de falha.
6. Cobrir transições válidas e inválidas, notificações, vencimento no limite do dia, e garantir que exemplar emprestado não possa ser movido ou emprestado novamente.
7. Não alterar regras de autorização do servidor nem expor dados privados de terceiros.

## Sequência de execução

1. Caracterização dos fluxos atuais e testes de regressão.
2. F3: modelo/projeção e interface por obra.
3. F4: calendário mensal integrado ao Paginômetro existente.
4. F5: estados, filtros e segurança das transições de empréstimo.
5. Rodada consolidada: format, analyze, testes Flutter, API, Supabase, integração, arquitetura, secrets, builds Android AAB e Web.
6. Revisão final dos três escopos e atualização do relatório de auditoria.

## Riscos e bloqueios explícitos

- A cobertura editorial de volumes depende de `originalVolumeStart/End`; não fabricar intervalos.
- A tela atual de empréstimos usa dados remotos autenticados. Não criar modo visitante fictício nem alterar o contrato de autenticação sem auditoria do backend.
- Se a API não fornecer dados necessários para atraso ou estado, ampliar contrato apenas após verificar DTO, SQL, RLS e testes.
- Homologação física e APK não fazem parte desta rodada.
