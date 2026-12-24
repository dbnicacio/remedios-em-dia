# Plano: controle de remédios para pets

Status: concluído e publicado na versão 1.1.0.

**Requisito: não quebrar quem já usa.** Na implementação, isso mudou três pontos do que está abaixo:

1. O arquivo de troca só é gravado na versão 2 quando tem pet, repetição não diária, pausa ou categoria de pet. Nos outros casos continua na 1, que a versão 1.0.4 e o protótipo abrem.
2. A migração não mexe em categorias. Quem já criou "Vermífugo" continua com a sua, e ela não aparece repetida entre as sugestões de pet.
3. Sem nenhum pet cadastrado, os botões, textos de dose e alarmes são os mesmos de antes.

Conferido antes de publicar: atualização por cima da 1.0.4 no emulador e em aparelho. Sem 1.0.5 separada.

## Ideia central

O pet é um **perfil**, como uma pessoa. Alarmes, doses, estoque, receitas e histórico já são ligados ao perfil e não mudam de estrutura. Entram o tipo do perfil, os textos que dependem dele e algumas categorias.

## Fase 0: correções (feita)

- O arquivo de troca leva repetição, pausa e cor. Antes, tudo chegava diário e ativo.
- A próxima dose de cada remédio é agendada mesmo além de 30 dias.

## Fase 1: versão 2 do arquivo de troca

Convém sair **na mesma versão do app que a fase 0**. Se o arquivo continuar na versão 1, um app 1.0.4 aceita o arquivo novo, ignora a repetição e cadastra tudo como diário. Com a versão 2, ele recusa e pede atualização.

- Gravar `backupVersion = 2` e ler as versões 1 e 2.
- **A versão faz parte da criptografia** (`_aad`, em `lib/data/backup.dart`). A leitura precisa usar a versão escrita no arquivo. Só trocar a constante faria todo arquivo antigo com senha falhar com "Senha incorreta".
- Exigir que a versão de fora e a de dentro do arquivo cifrado sejam iguais.
- Consequência: o protótipo HTML do site só lê a versão 1 e deixa de abrir arquivos novos. O caminho contrário, do protótipo para o app, continua funcionando.

Testes: os dois arquivos de `test/fixtures/` continuam abrindo, e a ida e volta na versão 2 funciona com e sem senha. O teste que hoje usa a versão 2 como "versão mais nova" passa a usar a 3, e o que espera `version` igual a 1 passa a esperar 2.

## Fase 2: tipo do perfil

- `ProfileKind { person, pet }` e o campo `kind` em `Profile`, com `person` como padrão.
- Banco na versão 5: `ALTER TABLE profiles ADD COLUMN kind TEXT NOT NULL DEFAULT 'person'`.
- Leitura, `addProfile`, `updateProfile` e `restore` gravam o tipo.
- Arquivo de troca: `kind` em cada item de `people`. Ausente vale pessoa; desconhecido é arquivo danificado.
- **Editar não pode perder o tipo.** `family_screen.dart` monta um `Profile` novo ao salvar; sem passar o `kind`, renomear um pet o transformaria em pessoa.
- O tipo é escolhido na criação e não muda depois.

Testes: migração da versão 4 para a 5 com dados, edição que mantém o tipo e ida e volta do arquivo com um pet.

## Fase 3: alarme e notificação

Os botões vêm de uma lista fixa (`doseActions`), sem acesso ao perfil.

- `PlannedAlarm` passa a levar o tipo do perfil, e `doseActions` vira uma função do tipo. Os IDs `taken`, `snooze` e `skipped` não mudam.
- O tipo entra no `payload`. O `sync` só reagenda quando título, corpo ou `payload` mudam.
- A tela do alarme usa os mesmos textos.

## Fase 4: telas e textos

Os textos por tipo ficam em **um só lugar** do domínio, para não espalhar condições pelas telas.

| Onde | Pessoa | Pet |
|---|---|---|
| Botão da dose (alarme, notificação, Hoje) | Tomei, Tomei os 3, Tomei só este | Dei, Dei os 3, Dei só este |
| Registro (Hoje, Histórico) | Tomado às | Dado às |
| Cadastro: dose | Quanto tomar | Quanto dar |
| Cadastro: intervalo | Tomar a cada | Dar a cada |
| Cadastro: quem receitou | Médico que receitou | Veterinário que receitou |
| Aviso de antibiótico | Tome até o fim... fale com o médico | Dê até o fim... fale com o veterinário |
| Aviso ao reutilizar um tratamento | orientação médica | orientação do veterinário |
| Ícone (`PersonLabel`, Família) | `Icons.person` | `Icons.pets` |

Onde pessoas e pets aparecem juntos, o texto vale para os dois:

- **Hoje:** o resumo "3 de 5 doses tomadas" passa a "doses registradas como feitas" ou equivalente curto.
- **Buscas e avisos gerais:** "médico ou veterinário".
- **Família:** o título passa a "Família e pets", com "Adicionar pessoa" e "Adicionar pet". A contagem em Ajustes e na importação separa pessoas e pets.
- **Boas-vindas:** a tela exige um primeiro perfil. Precisa oferecer pessoa ou pet; senão, quem só tem pet teria de inventar uma pessoa.
- **Histórico:** `HistoryEntry` só guarda o nome; precisa levar também o tipo.

Nomes repetidos continuam proibidos, também entre pessoa e pet, para o alarme não ficar ambíguo.

### Categorias

Entram "Vermífugo" e "Antipulgas e carrapatos", sugeridas só para pets. A importação e a checagem de nome repetido consideram todas.

Quem já criou uma categoria com um desses nomes, mesmo com outra grafia:

- **No banco:** a migração remove a duplicada e ajusta os remédios para a grafia comum.
- **Na importação:** hoje `categoryProblem` recusaria o arquivo como danificado. A duplicada deve ser absorvida.

## Fase 5: documentos e versão

- Política de privacidade em `lib/legal/privacy_policy.dart`, `docs/politica-de-privacidade.md` e `.html`. Um teste compara as seções do app com o `.md`.
- Site, na branch `gh-pages`: política, manual e página inicial.
- README, tela "Sobre" e capturas de tela.
- `docs/play-console.md` pode esperar: a publicação na Play está suspensa.
- Versão 1.1.0.

## Entregas sugeridas

1. **1.0.5:** fases 0 e 1. Corrige quem usa o app hoje, sem esperar os pets.
2. **1.1.0:** fases 2 a 5.

## Fora desta entrega

- Espécie, raça, peso e dose calculada por peso. O app não indica dose.
- Carteira de vacinação e consultas.
- Unidade nova, como "pipeta": "aplicação" atende.
- Um frasco dividido entre dois pets. O estoque é por remédio de cada perfil, como já acontece com pessoas.

## Verificação

`flutter analyze` e `flutter test` em cada fase. No aparelho: atualização por cima da 1.0.4 com dados, alarme de pet com o app fechado e com a tela bloqueada, botões no relógio e troca de celular com e sem senha. Capturas em 390 px, como pede o `CONTRIBUTING.md`.
