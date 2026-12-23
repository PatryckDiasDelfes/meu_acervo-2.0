# Item 5 · Configurações de armazenamento

Implemente uma seção **Configurações → Armazenamento** no app Flutter. Ela deve mostrar o espaço ocupado por capas baixadas e arquivos EPUB locais, permitir limpar o cache de capas baixadas e permitir remover o arquivo de um EPUB por vez, depois de confirmação.

Trabalhe a partir da branch `feature/isbn-relatorio-financeiro`. Leia `AGENTS.md` e as regras de `docs/architecture/` antes de editar. Use os componentes, as cores e a tipografia do app. O item é local ao dispositivo e dispensa novas dependências, alterações na API, migrações e deploy. Faça a implementação em uma branch de trabalho e abra um PR em rascunho.

## 1. Localize os pontos de integração

| Arquivo relativo a `apps/client/lib/` | O que reaproveitar |
| --- | --- |
| `features/settings/presentation/pages/settings_page.dart` | Entrada de armazenamento disponível para conta e visitante. |
| `core/router/app_router.dart` | Mesmo identificador de escopo usado em Leitura. Use o ID da sessão ativa ou `offline-epub-preview` sem sessão. Confira o roteador do modo local também. |
| `features/catalog/data/book_cover_resolver.dart` | O box `public_isbn_covers_v1` guarda as capas de fontes externas. É este cache que a limpeza da primeira versão abrange. |
| `features/guest_library/data/guest_library.dart` | As chaves `cover-*` guardam capas escolhidas pelo usuário. Preserve esses dados. |
| `features/collection/data/local/vault.dart` | A tabela `covers` guarda miniaturas privadas da conta para uso offline. Preserve essas miniaturas nesta rodada. |
| `features/epub/data/epub_library_repository.dart` | Ponto para listar EPUBs do escopo ativo, alterar metadados e verificar se um caminho ainda é usado por outro registro. |
| `features/epub/data/epub_binary_store.dart` e os arquivos `_io.dart` e `_stub.dart` | Abstração existente de arquivos. Acrescente a consulta de tamanho nessa camada. |
| `features/epub/data/epub_open.dart` e `features/epub/controllers/epub_library_operations_controller.dart` | Confira o fluxo de arquivo ausente e reaproveite a opção de restaurar o EPUB original. |
| `features/epub/pages/epub_library_page.dart` | Confira como ações de cada livro são executadas. O `remove` atual exclui o registro e o checkpoint. A remoção apenas do arquivo precisa de uma operação separada. |

## 2. Separe o trabalho em três camadas

1. **Dados.** Acrescente as operações de medição e limpeza ao armazenamento que já conhece os caminhos e boxes. Faça os acessos ao Hive e ao sistema de arquivos nessa camada.
2. **Controller.** Coordene o carregamento dos totais, o estado de cada operação, os erros e a atualização depois de uma limpeza ou remoção. Injete as dependências para testar sem usar os arquivos do aparelho.
3. **Apresentação.** Em Configurações, inclua a entrada **Armazenamento**. A tela deve renderizar os dados e pedir confirmação. Use as rotas e a injeção existentes para entregar o controller ao widget. Ao trocar de conta, recrie o escopo e ignore resultados atrasados da conta anterior.

## 3. Meça o armazenamento sob demanda

- Abra os armazenamentos e calcule os totais ao entrar na tela. Preserve o fluxo de inicialização do app.
- Para **Capas baixadas**, some o `lengthInBytes` dos valores válidos do `LazyBox<Uint8List>` do resolver. Itere as chaves e leia uma imagem por vez. Mostre o tamanho do conteúdo armazenado. O tamanho físico do Hive pode incluir espaço ainda reservado.
- Para **EPUBs neste dispositivo**, percorra somente os registros de livro do `EpubLibraryRepository` ativo. Ignore entradas de preferências, checkpoints e a fila de importação. Se houver `storagePath`, consulte o tamanho com `File.length()` na implementação nativa e trate arquivo ausente. Se o conteúdo estiver no próprio registro, conte os bytes de `bytes`. Conte cada caminho físico uma vez no total, mesmo que dois registros o compartilhem.
- No stub sem sistema de arquivos, mantenha disponível a medição dos bytes armazenados no registro. Preserve os imports condicionais.
- Exiba tamanhos legíveis em B, KiB ou MiB. Exiba a seção vazia quando houver zero arquivos e um estado de erro com **Tentar novamente** quando a medição falhar.

## 4. Implemente a limpeza de capas baixadas

1. Mostre **Limpar capas baixadas**, desabilitado durante a operação e quando o cache estiver vazio.
2. Peça confirmação. Informe que as miniaturas de fontes externas poderão ser baixadas novamente. Identifique o total como **Capas baixadas de fontes externas**.
3. Crie a operação pública no resolver para limpar somente o box `public_isbn_covers_v1`. Trate consultas externas em andamento para que uma resposta iniciada antes da limpeza não recoloque bytes automaticamente no box depois dela. Uma consulta iniciada após a limpeza pode salvar normalmente.
4. Atualize o total após o sucesso. Em caso de erro, exiba a falha e ofereça nova tentativa. Preserve capas personalizadas, miniaturas privadas, EPUBs, progresso, anotações, o cofre do acervo e a fila de sincronização.

## 5. Implemente a remoção individual de EPUBs

1. Na seção de EPUBs, mostre o título e o tamanho de cada arquivo local. A ação **Remover arquivo local** deve ficar disponível apenas para registros com conteúdo local. Peça confirmação com o título do livro e explique que o usuário precisará selecionar o EPUB original para voltar a ler.
2. Implemente no repositório uma operação separada, como `removeLocalFile(id)`. Releia o registro antes da alteração e preserve seu ID, título, hash do conteúdo, progresso, checkpoints, notas e destaques. Retire somente a referência `storagePath` ou o campo `bytes` da cópia local. Se a referência mudou durante a operação, recarregue a tela e informe a mudança ao usuário.
3. Para arquivos nativos, verifique se a localização corresponde a um arquivo gerenciado em `epub_books`. Nunca apague um arquivo externo selecionado pelo usuário. Exclua o binário somente depois de persistir o registro sem a referência e conferir que nenhum outro registro ativo depende do caminho. Se a exclusão física falhar, informe o erro e mantenha a possibilidade de tentar novamente. Evite desreferenciar o arquivo de modo que uma falha deixe um binário permanente sem caminho de recuperação.
4. Se um EPUB estiver aberto ou em importação ou restauração, aguarde a operação terminar antes de remover seu arquivo. Desabilite o botão durante a remoção.
5. Depois da remoção, mantenha o livro na biblioteca com estado **Arquivo não disponível neste dispositivo**. Ao abrir esse livro, siga o fluxo existente para restaurar o original. Confira que abrir um arquivo diferente continua dando erro e que restaurar o correto volta ao progresso já salvo.

## 6. Verifique o resultado

| Caso | Resultado esperado |
| --- | --- |
| Limpar com uma capa externa e uma capa personalizada | A externa sai do cache. A personalizada permanece disponível sem internet. |
| Limpar enquanto uma busca de capa está em andamento | O resultado antigo não repopula o cache. A tela informa o total atualizado. |
| Confirmar a remoção de um EPUB com notas e progresso | O arquivo local some e o registro, o progresso e as anotações permanecem. O original pode ser restaurado. |
| Cancelar a remoção | O conteúdo e o registro permanecem. |
| Dois registros referenciam o mesmo binário | Remover o arquivo de um registro preserva o binário necessário ao outro. |
| Falha de leitura, gravação ou exclusão | A tela mostra erro e permite recuperar ou tentar novamente. |
| Visitante e duas contas no mesmo dispositivo | Cada perfil vê e remove apenas seus EPUBs. O cache público de capas é compartilhado no dispositivo. |

Escreva testes focados para os casos acima com arquivos fictícios ou repositórios injetados. Rode os testes existentes de EPUB, capas e configurações. A partir da raiz do repositório, valide também a arquitetura e a suíte completa.

```sh
python3 -m unittest discover -s tooling/dev -p test_check_architecture.py
python3 tooling/dev/check_architecture.py
cd apps/client
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

No PR, registre o que mudou, como testar a tela e o resultado dos comandos. Mantenha o PR em rascunho para revisão.
