# Play Console — material pronto para copiar

Pacote: `br.eng.nicacio.app.remediosemdia` · Versão: 1.0.2 (3) · Formato de envio: `app-release.aab`

## 1. Ficha da loja

**Nome do app:** Remédios em Dia

**Descrição curta (até 80 caracteres):**
> Lembra os horários dos remédios da família e registra as doses, sem enviar dados.

**Descrição completa:**
> Remédios em Dia ajuda a família a não esquecer os horários dos remédios.
>
> - Cadastre cada pessoa e os remédios de cada uma, com dose e horários.
> - Receba um alarme na hora da dose, que repete após 10 e 20 minutos se ninguém responder.
> - Registre a dose como tomada, pulada ou adiada, direto pela notificação.
> - Veja o que está para ser tomado hoje e o histórico dos dias anteriores.
> - Acompanhe o estoque e receba um aviso antes de acabar.
> - Organize remédios por categoria, anexe a receita se quiser e encerre tratamentos terminados.
> - Troque de celular com um arquivo protegido por senha.
>
> Seus dados ficam só no seu celular. Não há conta, não há servidor e nenhum dado é enviado.
>
> O app não indica remédios nem doses. Siga sempre a receita e a orientação do médico.

**Categoria:** Saúde e fitness

**E-mail de contato:** contato@nicacio.eng.br

**Política de privacidade (URL):** https://dbnicacio.github.io/remedios-em-dia/politica-de-privacidade.html

## 2. Conteúdo do app

| Item | Resposta |
|---|---|
| Política de privacidade | URL da página publicada |
| Anúncios | Não |
| Acesso ao app | Todas as funções sem login |
| Público-alvo | 18 anos ou mais (recomendado: o app é usado por adultos que cadastram a família) |
| Classificação de conteúdo | Questionário IARC: sem violência, sem conteúdo sexual, sem apostas, sem compras |
| Notícias | Não |
| Apps de saúde | Declarar que é um app de lembrete e registro de medicamentos, sem diagnóstico nem indicação de dose |

## 3. Segurança dos dados

Declarar exatamente isto:

- **Coleta de dados:** o app **não coleta** dados. Os dados ficam só no aparelho e não são transmitidos ao desenvolvedor.
- **Compartilhamento:** **nenhum** dado é compartilhado com terceiros.
- **Criptografia em trânsito:** não se aplica, porque nada é transmitido. Os dados em repouso são protegidos: receitas cifradas com AES-256-GCM.
- **Exclusão:** o usuário pode apagar todos os dados dentro do app (Ajustes → Seus dados → Apagar tudo) e pode desinstalar o app.
- **Dados de saúde:** o app cadastra informações de medicamentos e doses. Como não há transmissão, a declaração é de processamento apenas no aparelho.

Confira se o Console pede declaração específica para "informações de saúde" mesmo sem coleta. Se pedir, marque que os dados são processados apenas no aparelho.

## 4. Declarações de permissões sensíveis

### 4.1 Tela cheia (`USE_FULL_SCREEN_INTENT`)

Caminho: **Conteúdo do app → Declarações de permissões**.

Justificativa para colar:
> O app é de alarmes de medicamentos. O alarme de cada dose precisa aparecer na tela de bloqueio, mesmo com o aparelho bloqueado, para que a pessoa não perca a dose. A permissão é usada apenas para esse alarme. O usuário pode desativá-la nas configurações do Android, e o app continua funcionando com notificação comum.

### 4.2 Alarmes exatos (`USE_EXACT_ALARM`, Android 13 ou superior)

Caminho: **Conteúdo do app → Declarações de permissões → Alarmes e lembretes**.

Justificativa para colar:
> A função principal do app é tocar um alarme no horário exato de cada dose de medicamento. Sem alarme exato, a dose pode atrasar. O app não usa alarmes para nenhuma outra finalidade.

**Risco:** a Play aceita `USE_EXACT_ALARM` para apps de alarme e calendário. Um app de lembrete de remédio pode ser questionado. Se a declaração for recusada, a alternativa é remover `USE_EXACT_ALARM` e usar apenas `SCHEDULE_EXACT_ALARM`, que o usuário autoriza nas configurações. O app já tem essa tela (Ajustes → Alarmes). Essa troca exige uma nova versão.

### 4.3 Recebimento de inicialização (`RECEIVE_BOOT_COMPLETED`)

Justificativa: recriar os alarmes depois que o celular reinicia. Sem isso, as doses deixam de tocar até o app ser aberto de novo.

## 5. Checklist de publicação

- [ ] Conta de desenvolvedor criada e identidade verificada (taxa única)
- [ ] Declarar status de comerciante (exigido a partir de novembro de 2026)
- [ ] Política de privacidade publicada em URL pública
- [ ] E-mail de contato preenchido
- [ ] Ícone 512 × 512 px (PNG, sem transparência)
- [ ] Gráfico de destaque 1024 × 500 px
- [ ] Pelo menos 2 capturas de tela do celular (recomendado: 4 a 8)
- [ ] Questionário de classificação concluído
- [ ] Formulário de Segurança dos Dados concluído (seção 3)
- [ ] Declaração de tela cheia enviada (seção 4.1)
- [ ] Declaração de alarmes exatos enviada (seção 4.2)
- [ ] Upload do `app-release.aab` no teste interno
- [ ] Se a conta for pessoal e nova: teste fechado com o número de testadores exigido pelo Console, durante o prazo indicado
- [ ] Play App Signing aceito no primeiro envio (a chave de upload já é a deste projeto)

## 6. Requisitos técnicos

| Requisito | Situação |
|---|---|
| targetSdk 36 (a partir de 31/08/2026) | OK: `targetSdk` = 36 |
| Formato AAB | OK: `app-release.aab` gerado |
| Suporte a 16 KB de página | OK: `zipalign -P 16` passou e os segmentos ELF estão alinhados em 16 KB ou mais |
| 64 bits | OK: arm64-v8a incluído |
| Sem permissão de internet | OK: verificado no manifesto final |
| Backup automático desligado | OK: `allowBackup="false"` |

## 7. Requisitos de fevereiro de 2027

Ver `docs/requisitos-2027.md`.
