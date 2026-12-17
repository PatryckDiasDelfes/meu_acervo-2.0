# Etapas 6 e 7 — Perfil, leitura integrada e estabilidade 1.0.1

**Branch:** `fix/v1.0.1-estabilidade-performance`  
**PR:** [#37](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/pull/37)  
**Escopo:** Android e Web. iOS permanece fora desta entrega.

## Etapa 6 — Funcionalidades pendentes e integração

### Livros em destaque
- Seção persistente no perfil, com seleção manual de até quatro obras que estejam no acervo da própria conta.
- Tabela `social.featured_works` com RLS, chave por conta/posição, unicidade por obra e posições válidas de 0 a 3.
- API valida no servidor se todas as obras selecionadas pertencem a um dos acervos da conta e substitui a seleção dentro da transação `Database.asUser`.
- Cliente oferece estado vazio, seleção/edição e limite visual de quatro livros.
- A API não aceita identificadores arbitrários de outras contas; a consulta de candidatos é executada no contexto autenticado.

### Publicações próprias
- Perfil deixou de filtrar apenas o feed comunitário carregado.
- Novo endpoint `GET /social/posts/mine` usa `owner_id` autenticado e paginação por offset, incluindo publicações privadas do próprio titular.
- Cliente mantém cursor, estado de carregamento, erro e prevenção de duplicatas entre páginas.

### Leitura, acervo e Paginômetro
- Detalhes de uma edição do acervo agora oferecem atalho direto para acompanhar capítulos/volumes da obra, usando `workId` e título do catálogo.
- A tela de leitura continua reunindo progresso por capítulos/volumes e o Paginômetro; o registro manual e os totais automáticos permanecem sob o mesmo domínio de leitura.
- A leitura não passa a depender da posse de exemplar: o atalho é uma conveniência de navegação a partir do acervo, não uma nova regra de autorização.
- O comportamento visual e funcional ainda precisa de smoke test em aparelho e navegador reais.

## Etapa 7 — Regressão, segurança e estabilidade

### Verificações adicionadas
- Testes de API para paginação exclusiva das publicações próprias, consulta de candidatos pertencentes ao acervo e rejeição de obras de outra conta antes de apagar a seleção atual.
- Teste SQL pgTAP para tabela, RLS, política por conta, quatro posições e unicidade da obra em destaque.
- Testes Flutter do controller para paginação própria e carregamento/salvamento de destaques.
- OpenAPI atualizado para os novos endpoints e DTOs.
- Build Release Android: a execução anterior identificou ausência de classes dos scripts do ML Kit durante R8. Foram incluídos os artefatos nativos Chinese, Devanagari, Japanese e Korean na configuração Android para satisfazer as classes referenciadas pela ponte Flutter; a correção só pode ser considerada confirmada após novo AAB Release verde.

### Segurança e dados
- Os IDs de conta vêm exclusivamente do contexto autenticado da API; o cliente não envia owner ID.
- A tabela de destaques tem RLS e as operações são feitas com contexto de conta.
- A substituição valida todos os IDs antes do DELETE e usa transação, evitando seleção parcialmente gravada.
- Nenhuma migration foi aplicada ao Supabase hospedado nesta etapa.
- Nenhum deploy, merge ou alteração de secrets foi realizado.

## Critérios ainda pendentes

- [ ] CI verde no HEAD final: API, OpenAPI, Flutter format/analyze/tests, Supabase lint/tests, Android Debug, Android AAB Release e Web Release.
- [ ] Confirmar no CI que o R8 resolve as classes ML Kit ausentes.
- [ ] Validar duas contas reais de teste: não visualizar nem selecionar obras alheias.
- [ ] Testar perfil com mais de 30 publicações e conteúdo privado.
- [ ] Aplicar migrations `20261215003300` e `20261215003400` em homologação e validar readiness/API.
- [ ] Testar Android físico e Web real, incluindo responsividade, teclado, acessibilidade e atualização.
- [ ] Testar a navegação Acervo → capítulos/volumes → Paginômetro em aparelhos reais.
- [ ] Validar EPUBs reais em Android e Web; as limitações já documentadas continuam válidas.
- [ ] Configurar keystore de produção fora do repositório e gerar AAB assinado.

**Regra de fechamento:** a implementação de código não substitui homologação física nem validação do banco hospedado. PR #37 permanece Draft e não deve ser mesclada/publicada até as evidências pendentes serem concluídas.
