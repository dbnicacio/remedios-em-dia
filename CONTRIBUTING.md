# Como contribuir

Obrigado pelo interesse em ajudar. Este app cuida de remédios de pessoas reais, então algumas regras são mais rígidas do que em outros projetos.

## Antes de começar

1. Abra uma **issue** descrevendo o problema ou a melhoria. Para mudanças grandes, espere a conversa antes de codar.
2. Leia o **README** (estrutura e comandos) e a **política de privacidade**.

## Regras que não mudam

- **Nenhum dado sai do aparelho.** Não adicione pacote de rede, análise de uso, relatório de falhas, anúncio ou login de terceiros. O teste `test/privacy_guard_test.dart` falha se isso acontecer, e a política de privacidade afirma o contrário.
- **Nada de segredo no repositório.** Chaves de assinatura, senhas, tokens e arquivos `key.properties` nunca entram em commit. O `.gitignore` já cobre os padrões usuais, mas confira com `git status` antes de enviar.
- **Não indique dose nem remédio.** O app lembra e registra. Textos novos não podem orientar tratamento.
- **Dados de saúde são sensíveis.** Qualquer nova coleta ou exibição precisa de justificativa, e o mínimo necessário.

## Fluxo de trabalho

Desenvolvemos com **TDD**: teste primeiro, depois a implementação.

1. Crie uma branch a partir de `main`: `feat/descricao`, `fix/descricao` ou `docs/descricao`.
2. Escreva o teste que descreve o comportamento. Ele deve falhar antes da mudança.
3. Implemente o mínimo para passar.
4. Rode `flutter analyze` e `flutter test`. Os dois precisam estar limpos.
5. Se a mudança afeta a interface, anexe capturas de tela em 390 px de largura.
6. Abra o pull request usando o modelo.

Commits seguem o padrão [Conventional Commits](https://www.conventionalcommits.org/pt-br/): `feat:`, `fix:`, `docs:`, `refactor:`, `test:`.

## Arquitetura

- As regras de negócio ficam em `lib/domain/`, sem dependência de Flutter, banco ou plataforma. Teste-as com `flutter test` puro.
- A interface depende de **portas** (interfaces em `lib/domain/ports.dart` e `lib/domain/alarm_port.dart`), não de implementações concretas.
- Implementações concretas (SQLite, criptografia, alarmes) ficam em `lib/data/` e `lib/services/`. A escolha delas é feita só em `lib/main.dart`.
- Não coloque lógica de negócio em widgets.

## Ambiente

- Flutter canal stable, JDK 21, Android SDK com `compileSdk` 37.
- Os testes de banco usam SQLite em memória (`sqflite_common_ffi`), então rodam sem emulador.
- Testes de alarme e de tela cheia precisam de um aparelho ou emulador Android.

## Chave de assinatura (só para publicar)

Quem publica o APK de release precisa de uma chave própria, que **não** vai para o repositório:

```bash
keytool -genkeypair -v -keystore android/keys/upload-keystore.jks -storetype JKS \
  -alias remedios -keyalg RSA -keysize 2048 -validity 10950
```

Depois crie `android/key.properties` (ignorado pelo git) com `storePassword`, `keyPassword`, `keyAlias` e `storeFile`. Sem esse arquivo, o build de release usa a chave de debug, e esse APK não serve para publicação.

Guarde a chave e a senha em um lugar seguro e fora do computador. Sem elas, não é possível publicar atualizações.

## Dados de exemplo

Os arquivos em `test/fixtures/` são exportações de teste do protótipo. A senha `Café da manhã 8` é pública e só vale para esses arquivos. Não use dados reais em testes.

## Revisão

Pull requests são revisados por privacidade, segurança e clareza, nessa ordem. Mudanças em `lib/data/backup.dart`, `lib/data/receipt_*` ou em permissões do `AndroidManifest.xml` recebem atenção extra.

## Conduta

Seja respeitoso. Este projeto lida com saúde, então erros têm consequência real: revise com cuidado e aponte problemas com clareza.
