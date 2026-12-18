# Health Samsung Scan

Aplicativo Flutter focado em Android para leitura de dados coletados pela pulseira/relógio no **Samsung Health**, consolidação de métricas e automação de envio de relatórios (JSON e CSV) para o **Google Drive**.

---

## Onde o Samsung Health guarda os dados da pulseira

1. **Banco interno criptografado (armazenamento principal no aparelho):**
   - Caminho protegido: `/data/data/com.sec.android.app.shealth/databases/SecureHealthData.db`
   - Criptografado via **Samsung Knox / SQLCipher** e sincronizado com a Samsung Cloud.
   - Não existe API pública em nuvem da Samsung e apps de terceiros não acessam esse banco diretamente sem root.
2. **Sincronização automática oficial via Android Health Connect:**
   - Caminho de ativação: `Samsung Health → Configurações → Health Connect`.
   - Sincroniza automaticamente passos, frequência cardíaca, sessões de sono, exercícios, SpO2, pressão arterial, peso, gordura corporal, calorias e distância, permitindo leitura periódica em segundo plano.
3. **Exportação local completa ("Baixar dados pessoais"):**
   - Caminho no aparelho: `Samsung Health → Configurações → Baixar dados pessoais → Baixar`.
   - O relatório é gerado sob demanda em `Downloads/Samsung Health/samsunghealth_<usuario>_<timestamp>/` contendo arquivos `.csv` (um por métrica, como `com.samsung.shealth.tracker.heart_rate.*.csv`, `com.samsung.shealth.sleep.*.csv`, `com.samsung.shealth.stress.*.csv`) e arquivos detalhados em `jsons/`.
   - O app suporta importar o `.zip` ou os `.csv` dessa exportação para incluir métricas que o Health Connect ainda não sincroniza (como **Estresse**).

---

## Arquitetura (Clean Architecture + SOLID)

- `lib/domain/`: entidades imutáveis (`HealthRecord`, `HealthSummary`, `HealthReportBundle`, `SyncConfiguration`, `SyncRunResult`), exceções tipadas e portas segregadas (`HealthDataSource`, `HealthPermissionGateway`, `SamsungCsvMetricParser`, `ReportSerializer`, `CloudAuthenticator`, `CloudUploader`, `BackgroundSyncScheduler`, `SyncConfigStore`, `SyncHistoryStore`, `ImportedHealthRecordStore`).
- `lib/application/`: casos de uso (`CollectHealthDataUseCase`, `ImportSamsungExportUseCase`, `SyncHealthToCloudUseCase`, `ConfigureAutoSyncUseCase`) e serviços puros (`SamsungCsvTableReader`, `HealthRecordDeduplicator`, `HealthSummaryCalculator`, `ReportBundleBuilder`).
- `lib/infrastructure/`: adaptadores concretos para **Health Connect** (`health`), leitura/parse de exportações **Samsung Health** (`archive` + parsers extensíveis por fluxo), serializadores **JSON** e **CSV** (RFC 4180 com proteção contra formula injection), **Google Sign-In / Google Drive API v3** (`google_sign_in`, `googleapis`), **SharedPreferences** e **WorkManager** (`workmanager`).
- `lib/presentation/` & `lib/di/`: `DashboardController`, páginas Material 3 (`Resumo`, `Exportação`, `Automação`, `Histórico`) e composição em `AppDependencies`.

---

## Integração com Google Drive (sem `.env` e sem chaves no Git)

Nenhuma chave OAuth, token, `.env` ou `google-services.json` é armazenado no repositório ou configurado via `--dart-define`.

1. A conexão com a conta Google e a concessão de permissão para criar e salvar arquivos (`drive.file`) acontecem diretamente no app em **Automação → Conectar com Google** (via API nativa `AuthorizationClient` do Google Play Services, sem `serverClientId` e sem `.env`).
2. A pasta destino no Google Drive é configurável na própria tela **Automação** (padrão `Samsung Health Scans`).
3. Para builds próprios no Android, habilite a **Google Drive API** no Google Cloud Console e cadastre um **OAuth Client ID (Android)** informando o package `com.joaovictoroas.health_samsung_scan` e o SHA-1 da chave de assinatura — nenhuma credencial entra em `.env` ou no código-fonte.

---

## Como habilitar a leitura no Android

1. No app **Samsung Health**, abra **Configurações → Health Connect** e habilite as permissões de escrita/sincronização para passos, frequência cardíaca, sono, exercícios, SpO2, peso e calorias.
2. No **Health Samsung Scan**, toque em **Autorizar Health Connect** na aba **Resumo** e aprove também a leitura de histórico e em segundo plano.
3. Na aba **Automação**, toque em **Conectar com Google**, conceda a permissão para salvar arquivos no Drive (`drive.file`), defina a pasta destino, formatos (`JSON` e/ou `CSV`) e ative o agendamento periódico.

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
