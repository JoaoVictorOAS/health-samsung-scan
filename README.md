# Health Samsung Scan

[![Latest Release](https://img.shields.io/github/v/release/JoaoVictorOAS/health-samsung-scan?style=flat-square&color=09090B)](https://github.com/JoaoVictorOAS/health-samsung-scan/releases/latest)
[![APK Release](https://img.shields.io/github/actions/workflow/status/JoaoVictorOAS/health-samsung-scan/release-apk.yml?style=flat-square&label=APK%20Release)](https://github.com/JoaoVictorOAS/health-samsung-scan/actions/workflows/release-apk.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B?style=flat-square&logo=flutter&logoColor=white)
![Android](https://img.shields.io/badge/Android-API%2026%2B-3DDC84?style=flat-square&logo=android&logoColor=white)
[![License: MIT](https://img.shields.io/badge/License-MIT-09090B?style=flat-square)](LICENSE)

Aplicativo Flutter focado em Android para leitura de dados coletados pela pulseira/relógio no **Samsung Health**, consolidação de métricas e automação de envio de relatórios (JSON e CSV) para o **Google Drive**.

---

## Download

Baixe o APK assinado mais recente em [**Releases**](https://github.com/JoaoVictorOAS/health-samsung-scan/releases/latest):

- **`arm64.apk`** *(recomendado)*: celulares Android 64-bit modernos (linha Samsung Galaxy recente).
- **`armeabi-v7a.apk`**: aparelhos Android 32-bit mais antigos.
- **`universal.apk`**: compatível com todas as arquiteturas.

## Principais recursos

- **Atividade:** anel de progresso de passos, distância, calorias e treinos da janela selecionada.
- **Frequência cardíaca:** última leitura, média, mínima/máxima, repouso, gráfico sparkline com preservação de picos e monitoramento **Ao vivo** em primeiro plano.
- **Sono, SpO2, Peso, Altura e IMC:** leitura via **Health Connect** com busca histórica de fallback (peso, altura e gordura corporal) e cálculo automático de **IMC**.
- **Importação Samsung Health (ZIP/CSV/JSON):** lê arquivos de *"Baixar dados pessoais"*, incluindo **Estresse**, `weight`, `height`, `user_profile`, `body_composition` e arquivos contínuos `*.binning_data.json`.
- **Gráficos customizáveis & IA (Gemini):** aba **Gráficos** com múltiplos painéis, especificações declarativas em JSON, renderizadores puros em Flutter (`bar`, `line`, `area`, `donut`, `pie`, `radial_gauge`, `kpi`), catálogo validado com 17 métricas de saúde e geração via linguagem natural pela API do Gemini (chave configurada localmente no aparelho, sem `.env` no Git).
- **Onboarding interativo de primeira instalação:** guia passo a passo estilo storytelling em 5 etapas (boas-vindas, Health Connect, Google Drive, gráficos com IA e meta diária de passos) com ilustrações animadas e botão para rever o tour na barra superior.
- **Automação no Google Drive (zero `.env`):** conexão direta com conta Google (`drive.file`), geração de **JSON normalizado** e **CSV consolidado** (protegido contra *formula injection*) e envio periódico via **WorkManager**.
- **Visual Void:** temas claro e escuro, ícone adaptativo e monocromático (Android 13+ / One UI) alinhado à identidade visual da Void.

---

## Onde o Samsung Health guarda os dados da pulseira

1. **Banco interno criptografado (armazenamento principal no aparelho):**
   - Caminho protegido: `/data/data/com.sec.android.app.shealth/databases/SecureHealthData.db`
   - Criptografado via **Samsung Knox / SQLCipher** e sincronizado com a Samsung Cloud.
   - Não existe API pública em nuvem da Samsung e apps de terceiros não acessam esse banco diretamente sem root.
2. **Sincronização automática oficial via Android Health Connect:**
   - Caminho de ativação: `Samsung Health → Configurações → Health Connect`.
   - Sincroniza automaticamente passos, frequência cardíaca (e repouso), sessões de sono, exercícios, SpO2, pressão arterial, peso, **altura**, gordura corporal, calorias e distância, permitindo leitura periódica em segundo plano.
   - Para **peso**, **altura** e **gordura corporal**, o app busca automaticamente o último registro histórico (até 10 anos com permissão de histórico, ou 30 dias em fallback) caso não exista medição dentro da janela atual, e calcula o **IMC**.
3. **Exportação local completa ("Baixar dados pessoais"):**
   - Caminho no aparelho: `Samsung Health → Configurações → Baixar dados pessoais → Baixar`.
   - O relatório é gerado sob demanda em `Downloads/Samsung Health/samsunghealth_<usuario>_<timestamp>/` contendo arquivos `.csv` (como `com.samsung.shealth.tracker.heart_rate.*.csv`, `com.samsung.shealth.sleep.*.csv`, `com.samsung.shealth.stress.*.csv`, `com.samsung.health.weight.*.csv`, `com.samsung.health.height.*.csv`, `com.samsung.health.user_profile.*.csv`, `com.samsung.health.body_composition.*.csv`) e arquivos detalhados `*.binning_data.json` em `jsons/`.
   - O app suporta importar o `.zip`, `.csv` ou `.json` dessa exportação para incluir métricas que o Health Connect ainda não recebe do Samsung Health (como **Estresse**, inclusive leituras contínuas em `binning_data.json`).

---

## Gráficos customizáveis e geração via Gemini (JSON)

Inspirada na arquitetura de dashboards dinâmicos orientados a JSON do projeto `projeto-final-arandue`, a aba **Gráficos** separa especificação declarativa, resolução determinística dos dados e renderização:

- **Catálogo seguro (`HealthChartMetricRegistry`):** 17 métricas validadas (`steps`, `heart_rate`, `hr_zones`, `sleep_stage`, `sleep_stages`, `stress`, `stress_zones`, `oxygen_saturation`, `calories`, `exercise`, `exercise_types`, `distance`, `weight`, `bmi`, `body_fat`, `blood_pressure`, `weekday_activity`).
- **Editor duplo (Visual + JSON):** alterne entre formulário interativo com preview ao vivo e edição direta do JSON declarativo validado pelo `ChartSpecJsonCodec`.
- **Geração por IA (Gemini):** descreva o gráfico ou painel em português (ex.: *"Crie um gráfico de área dos meus batimentos dos últimos 14 dias"*). A chamada usa `responseMimeType: "application/json"`, `responseSchema` estrito e fallback entre modelos (`gemini-3.8-flash` → `gemini-3.6-flash` → `gemini-3.5-flash-lite`), sempre com a chave do usuário salva apenas localmente em `SharedPreferences` e enviada via cabeçalho `x-goog-api-key`.
- **Zero plugins nativos extras:** todos os gráficos são desenhados com `CustomPainter` puro em Flutter, com paleta harmonizada ao tema claro/escuro Void/One UI e inspeção interativa por toque/arraste.

---

## Arquitetura (Clean Architecture + SOLID)

- `lib/domain/`: entidades imutáveis (`HealthRecord`, `HealthSummary`, `HealthReportBundle`, `SyncConfiguration`, `SyncRunResult`, `ChartWidgetSpec`, `CustomDashboardTab`, `ResolvedChartData`, `AiChartSettings`), exceções tipadas e portas segregadas (`HealthDataSource`, `HealthPermissionGateway`, `SamsungCsvMetricParser`, `ReportSerializer`, `CloudAuthenticator`, `CloudUploader`, `BackgroundSyncScheduler`, `SyncConfigStore`, `SyncHistoryStore`, `ImportedHealthRecordStore`, `CustomDashboardStore`, `AiChartSettingsStore`, `ChartSpecGenerator`).
- `lib/application/`: casos de uso (`CollectHealthDataUseCase`, `ImportSamsungExportUseCase`, `SyncHealthToCloudUseCase`, `ConfigureAutoSyncUseCase`, `ManageCustomDashboardsUseCase`, `GenerateChartWithAiUseCase`) e serviços puros (`SamsungCsvTableReader`, `HealthRecordDeduplicator`, `HealthSummaryCalculator`, `ReportBundleBuilder`, `HealthChartMetricRegistry`, `ChartSpecJsonCodec`, `ChartDataResolver`).
- `lib/infrastructure/`: adaptadores concretos para **Health Connect** (`health`), leitura/parse de exportações **Samsung Health** (`archive` + parsers extensíveis por fluxo + `binning_data.json` de FC e estresse), **Gemini REST** (`http`), serializadores **JSON** e **CSV** (RFC 4180 com proteção contra formula injection), **Google Sign-In / Google Drive API v3** (`google_sign_in`, `googleapis`), **SharedPreferences** e **WorkManager** (`workmanager`).
- `lib/presentation/` & `lib/di/`: `DashboardController`, `CustomChartsController`, páginas Material 3 (`Resumo`, `Gráficos`, `Exportação`, `Automação`, `Histórico`), renderizadores polimórficos (`AutoChartRenderer`) e composição em `AppDependencies`.

---

## Integração com Google Drive (sem `.env` e sem chaves no Git)

Nenhuma chave OAuth, token, `.env`, `google-services.json` ou keystore é armazenado no repositório ou configurado via `--dart-define`.

1. A conexão com a conta Google e a concessão de permissão para criar e salvar arquivos (`drive.file`) acontecem diretamente no app em **Automação → Conectar com Google** (via API nativa `AuthorizationClient` do Google Play Services, sem `serverClientId` e sem `.env`).
2. A pasta destino no Google Drive é configurável na própria tela **Automação** (padrão `Samsung Health Scans`).
3. **Como resolver `UNREGISTERED_ON_API_CONSOLE` no Android:**
   - No Google Cloud Console, ative a **Google Drive API**.
   - Configure a **Tela de consentimento OAuth** e adicione seu e-mail em **Test users** enquanto o app estiver em modo de teste.
   - Em **Credenciais → Criar credenciais → ID do cliente OAuth → Android**, cadastre o package `com.joaovictoroas.health_samsung_scan` e o **SHA-1 fixo** exibido nas notas da release oficial.

---

## Assinatura fixa de releases Android

O workflow `.github/workflows/release-apk.yml` assina todas as builds de release com uma chave fixa armazenada exclusivamente em segredos criptografados do GitHub Actions (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` e `ANDROID_KEY_PASSWORD`), evitando o erro *"App não instalado"* ao atualizar entre versões e mantendo o mesmo SHA-1 para o Google Drive OAuth.

- Em builds locais, `android/app/build.gradle.kts` aceita opcionalmente `android/key.properties` (ignorado pelo Git) ou variáveis de ambiente equivalentes, usando assinatura `debug` apenas como fallback de desenvolvimento.
- Caso esteja migrando das releases antigas (`v1.0.0` ou `v1.1.0`), desinstale o app antigo **uma única vez** antes de instalar a `v1.2.0`. A partir da `v1.2.0`, mantenha a mesma variante (ex.: `arm64.apk`) para atualizar diretamente por cima.

---

## Como habilitar a leitura no Android

1. No app **Samsung Health**, abra **Configurações → Health Connect** e habilite as permissões de escrita/sincronização para passos, frequência cardíaca, sono, exercícios, SpO2, peso, altura e calorias.
2. No **Health Samsung Scan**, toque em **Autorizar Health Connect** na aba **Resumo** (ou diretamente nos cards de **Peso** / **Altura** caso faltem permissões) e aprove também a leitura de histórico e em segundo plano.
3. Para incluir **Estresse**, exporte seus dados em **Samsung Health → Configurações → Baixar dados pessoais** e importe o `.zip` ou CSVs/JSONs na aba **Exportação**.
4. Na aba **Automação**, toque em **Conectar com Google**, conceda a permissão para salvar arquivos no Drive (`drive.file`), defina a pasta destino, formatos (`JSON` e/ou `CSV`) e ative o agendamento periódico.

---

## Verificação, Qualidade e Build

```bash
# Formatação e análise estática estrita (alinhada ao SonarQube)
dart format --output=none --set-exit-if-changed lib test
flutter analyze

# Testes automatizados e geração de cobertura (coverage/lcov.info)
flutter test --coverage

# Build Android APK de debug
flutter build apk --debug
```

O projeto inclui `sonar-project.properties` pronto para execução do SonarScanner sobre `lib/` e `test/` consumindo `coverage/lcov.info`.
