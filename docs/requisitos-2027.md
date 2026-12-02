# Requisitos da Play Store a partir de fevereiro de 2027

Fonte: Play Console Help, "Play Console technical quality requirements", consultada em dezembro de 2026.

## Situação do app

| Requisito | Limite publicado | Medição do app | Situação |
|---|---|---|---|
| **Memória (Anon RSS + swap), P90, primeiro plano** | 2 GB (aparelhos de 4 GB) | Cerca de 205 MB de RSS total, 80 MB de PSS | Atende com folga |
| **Memória, segundo plano** | 1 GB (aparelhos de 4 GB) | Cerca de 205 MB de RSS total, 80 MB de PSS | Atende com folga |
| **Bitmap, segundo plano** | 200 MB | Bitmap só existe enquanto a receita é mostrada. Uma foto de 2000 px ocupa cerca de 21 MB ao decodificar. | Atende |
| **Otimização do DEX** (R8 ou equivalente, 25%) | Só vale para apps com DEX acima de 10 MB | DEX total de 1,21 MB | Não se aplica |
| **Login sem toque (Restore Credentials)** | Só vale para apps com login | O app não tem conta nem login | Não se aplica |

## Observações

- **Medição:** feita em um emulador x86_64 com build de release, com 1 perfil cadastrado. A Play usa o percentil 90 de usuários reais em 28 dias. Por isso, o número real pode ser maior, mas a folga é grande: o app está a mais de 10 vezes do limite de segundo plano.
- **Receitas grandes:** a foto é reduzida para no máximo 2000 px antes de guardar, o que limita a memória ao ser mostrada.
- **DEX:** se um dia o app passar de 10 MB de DEX, aí sim a otimização de 25% passa a ser exigida. Hoje o R8 não traz ganho relevante; ativá-lo depois é simples.
- **Revisar antes de cada envio:** o Android Vitals só mostra dados depois que a versão tem usuários. Vale checar o painel nos primeiros 28 dias da versão publicada.
- **Outros requisitos já atendidos:** targetSdk 36, AAB, alinhamento de 16 KB, 64 bits e backup desligado (ver `docs/play-console.md`).
