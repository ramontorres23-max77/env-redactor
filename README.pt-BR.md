<div align="center">

<img src="icon.png" width="128" alt="Ícone do Env Redactor">

# Env Redactor

**Um app para macOS, privado e offline, para os seus arquivos `.env`.**
Mascare segredos antes de compartilhar, preencha comandos com valores reais, filtre logs e corrija URLs de conexão — com tudo criptografado no seu Mac.

[English](README.md) · **Português (Brasil)** · [Español](README.es.md) · [简体中文](README.zh-CN.md)

[Baixar para macOS](https://github.com/ramontorres23-max77/env-redactor/releases/latest) · macOS 13 Ventura ou superior · Apple Silicon e Intel

</div>

![Aba Env](docs/screenshots/env.png)

## Por quê

Colar um `.env` num chat, num ticket ou num assistente de IA vaza todos os segredos que estão nele. O Env Redactor guarda seus envs por projeto e te dá uma **cópia mascarada com um atalho**: chaves de API, senhas, tokens e credenciais dentro de URLs viram `*******`, enquanto valores inofensivos (`PORT`, `NODE_ENV`, URLs públicas) continuam legíveis, para quem te ajuda ainda entender a configuração.

Sem conta, sem nuvem, sem acesso à rede. Seus dados nunca saem do seu Mac.

## ⭐ A função que eu mais uso

> **Mascarar o env para enviar com segurança a agentes de IA e LLMs.**
>
> Foi para isso que eu criei o Env Redactor. Antes de fazer deploy, copio o env mascarado (`⇧⌘C`), colo no Claude, no ChatGPT ou num agente de código e pergunto: *"A estrutura está correta? Falta ou sobra alguma coisa?"*
>
> O assistente vê todas as KEYs, os comentários e os valores inofensivos (`PORT`, `NODE_ENV`, URLs), então consegue apontar uma variável faltando, uma duplicada, um erro de digitação no nome de uma chave ou uma sobra de configuração antiga — **sem nunca ver um segredo de verdade**. Credenciais dentro de URLs também são mascaradas, então o `DATABASE_URL` mantém o formato (`postgres://user:*******@host:5432/db`) e ainda pode ser conferido.
>
> 🔒 **Isso traz segurança na análise sem expor dados na conversa.** Nada sensível fica no histórico do chat, nos logs do provedor ou no contexto do agente.
>
> Se o assistente reorganizar o arquivo, o **Aplicar template** coloca seus valores reais de volta.

## Funcionalidades

### 🗂 Projetos
- Um env por projeto (ex.: *Produção*, *Staging*, *Dev local*) na barra lateral.
- Crie (`⌘N`), renomeie e apague projetos. Tudo é salvo automaticamente.

### 🔑 Env — mascarar e copiar
- Editor nativo com busca (`⌘F`, `⌘G` / `⇧⌘G` para pular entre resultados).
- **Copiar mascarado** (`⇧⌘C`): copia o env com cada segredo trocado por `*******`. Um contador mostra quantos valores serão mascarados.
- **Copiar sem máscara**: copia os valores reais, para colar no seu próprio painel de hospedagem.
- **Modo estrito**: mascara também IDs públicos, usuários, e-mails, telefones e IDs numéricos longos de contas.
- **Duplicatas**: destaca toda linha cuja KEY aparece mais de uma vez.
- Detecção inteligente:
  - chaves com `SECRET`, `PASSWORD`, `PASS`, `TOKEN`, `CREDENTIAL`, `AUTH`, `HASH` ou `DSN`;
  - chaves que contêm `API_KEY`, `PRIVATE_KEY`, `ACCESS_KEY`, `CLIENT_SECRET`, `DATABASE_URL` e similares;
  - credenciais dentro de URLs: `postgres://user:senha@host` → `postgres://user:*******@host`.

### 🧩 Aplicar template — deixe uma IA organizar seu env com segurança
1. Copie o env mascarado e peça a um assistente de IA para agrupar por categoria (o app te dá um prompt pronto).
2. Cole a resposta em **Aplicar template**.
3. O app preserva os comentários e cabeçalhos do assistente e coloca cada valor real de volta no lugar do `*******`. Chaves que o assistente esqueceu podem ser anexadas numa seção **Outros**, então nada se perde.

![Aplicar template](docs/screenshots/merge.png)

### 💻 Comandos — preencha placeholders com valores reais
Cole um comando e o app preenche os valores a partir do env do projeto:

| Placeholder | Exemplo |
|---|---|
| `${KEY}` | `curl -H "Authorization: Bearer ${API_TOKEN}"` |
| `{{KEY}}` | `{{DATABASE_URL}}` |
| `$KEY` | `psql $DATABASE_URL` |
| `<KEY>` | `<STRIPE_SECRET_KEY>` |
| texto livre | `<seu token de sessão>` → associado à chave mais parecida do env |

- Correspondências exatas são preenchidas sozinhas; para o resto, o app sugere as chaves mais próximas.
- Você pode escolher outra chave ou digitar um valor manual, que fica salvo no projeto (útil para JWTs de curta duração).
- **Preencher chaves** troca os valores ao lado dos nomes de chaves num comando que você copiou de outro lugar.

![Comandos](docs/screenshots/commands.png)

### 📜 Logs — encontre as linhas que importam
- Cole um log e filtre por uma ou mais palavras.
- Modo **Qualquer** (OU) ou **Todas** (E), com opção de diferenciar maiúsculas.
- Os resultados ficam destacados, com o número original da linha. Copie só as linhas filtradas.

![Logs](docs/screenshots/logs.png)

### 🔗 Encodar — corrija URLs de conexão
- Senhas com `@`, `$`, `#`, `?`, `/`, `[`, `]` ou `%` quebram strings de conexão como `REDIS_URL` e `DATABASE_URL`.
- O app aplica percent-encoding só na senha e mostra cada caractere alterado (`@ → %40`).
- Atalhos com um clique para cada URL do projeto atual, além de um encoder avulso para qualquer texto.

![Encodar](docs/screenshots/encoder.png)

### 🪙 Tokens — suas chaves num relance
- Todo `KEY=valor` do projeto em lista, oculto por padrão.
- Revele, copie ou apague um token, ou adicione um novo.

![Tokens](docs/screenshots/tokens.png)

## Segurança

| Camada | O que faz |
|---|---|
| **Criptografia em repouso** | Todos os projetos ficam em `vault.enc`, criptografado com **AES-256-GCM** (Apple CryptoKit). Nada é gravado em texto puro. |
| **Chave no Keychain** | Uma chave aleatória de 256 bits é criada na primeira execução e guardada no Keychain do macOS, nunca junto dos dados. |
| **Bloqueio com Touch ID** | O app pede Touch ID (ou a senha do Mac) ao abrir e bloqueia de novo quando vai para segundo plano. |
| **Offline** | Sem código de rede, sem analytics, sem atualização ligando para casa. |
| **À prova de falhas** | Se o cofre não puder ser descriptografado, o app mostra um erro e se recusa a salvar, então seu arquivo nunca é sobrescrito. |

Vindo de uma versão antiga: um `projects.json` em texto puro é criptografado automaticamente na primeira execução. O app relê o arquivo criptografado e confere antes de apagar o antigo.

**O que não protege:** alguém logado na sua conta do macOS consegue destravar o seu Keychain, então a criptografia é tão forte quanto a senha do seu Mac. Ela protege seus dados em backups, pastas sincronizadas, arquivos copiados e contra outros usuários do mesmo Mac.

## Instalação

1. Baixe o `EnvRedactor-1.0.0-macOS.zip` na [última release](https://github.com/ramontorres23-max77/env-redactor/releases/latest) e descompacte.
2. Mova o **EnvRedactor.app** para **Aplicativos**.
3. O app é open source e assinado ad-hoc (não notarizado pela Apple), então o macOS bloqueia na primeira vez:
   - Abra uma vez, vá em **Ajustes do Sistema → Privacidade e Segurança** e clique em **Abrir Mesmo Assim**; ou
   - rode no Terminal:
     ```bash
     xattr -dr com.apple.quarantine /Applications/EnvRedactor.app
     ```
4. Na primeira execução o macOS pode pedir permissão para o app usar o Keychain: clique em **Sempre Permitir**.

## Compilar a partir do código

Só precisa das Command Line Tools do Xcode (`xcode-select --install`):

```bash
git clone https://github.com/ramontorres23-max77/env-redactor.git
cd env-redactor
./build.sh
open EnvRedactor.app
```

O `build.sh` compila um binário universal (Apple Silicon + Intel), inclui as traduções e assina o app ad-hoc. Use `BUNDLE_ID=com.voce.envredactor ./build.sh` para definir seu próprio bundle identifier.

## Teste com dados de demonstração

```bash
open -n EnvRedactor.app --args --demo
```

O modo demo usa uma pasta própria (`EnvRedactor-Demo`) e uma chave própria no Keychain, e pula a tela de bloqueio. Ele não consegue ler seus dados reais.

## Personalize o que é mascarado

Crie `~/Library/Application Support/EnvRedactor/keys.json` com os seus nomes de chave:

```json
{
  "neverRedact": ["MY_PUBLIC_BASE_URL", "FEATURE_FLAG_X"],
  "strictOnly": ["MY_ACCOUNT_ID"]
}
```

- `neverRedact`: sempre exibidas como estão.
- `strictOnly`: mascaradas só com o Modo estrito ligado.

## Seus dados

| O quê | Onde |
|---|---|
| Projetos criptografados | `~/Library/Application Support/EnvRedactor/vault.enc` |
| Chave de criptografia | Acesso às Chaves → item **EnvRedactor** (conta `vault-key`) |
| Listas de chaves personalizadas | `~/Library/Application Support/EnvRedactor/keys.json` |

Para trocar de Mac, use o Assistente de Migração (ele leva o Keychain junto). Copiar só o `vault.enc` não basta sem a chave.

Para desinstalar, apague o app, a pasta acima e o item do Keychain:

```bash
rm -rf ~/Library/Application\ Support/EnvRedactor
security delete-generic-password -s EnvRedactor -a vault-key
```

## Idiomas

O app e este README estão disponíveis em English, Português (Brasil), Español e 简体中文. O app segue o idioma do seu macOS.

## Licença

[MIT](LICENSE)
