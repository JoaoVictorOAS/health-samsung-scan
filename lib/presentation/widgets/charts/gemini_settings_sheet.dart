import 'package:health_samsung_scan/domain/entities/chart_spec.dart';
import 'package:health_samsung_scan/presentation/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class GeminiSettingsSheet extends StatefulWidget {
  const GeminiSettingsSheet({
    super.key,
    required this.initialSettings,
    required this.onSave,
    required this.onClearKey,
  });

  final AiChartSettings initialSettings;
  final Future<void> Function(AiChartSettings settings) onSave;
  final Future<void> Function() onClearKey;

  static Future<void> show(
    BuildContext context, {
    required AiChartSettings initialSettings,
    required Future<void> Function(AiChartSettings settings) onSave,
    required Future<void> Function() onClearKey,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => GeminiSettingsSheet(
        initialSettings: initialSettings,
        onSave: onSave,
        onClearKey: onClearKey,
      ),
    );
  }

  @override
  State<GeminiSettingsSheet> createState() => _GeminiSettingsSheetState();
}

class _GeminiSettingsSheetState extends State<GeminiSettingsSheet> {
  late final TextEditingController _apiKeyController;
  late String _selectedModel;
  bool _obscureKey = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _apiKeyController = TextEditingController(
      text: widget.initialSettings.apiKey,
    );
    _selectedModel = widget.initialSettings.preferredModel;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTelemetryColors.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Configurar API Gemini',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Sua chave fica salva apenas localmente neste aparelho e é enviada '
              'diretamente para o Gemini no cabeçalho HTTP (nunca no Git). '
              'Você pode gerar uma chave gratuita em aistudio.google.com/apikey.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: tokens.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('gemini_api_key_field'),
              controller: _apiKeyController,
              obscureText: _obscureKey,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Chave da API Gemini',
                hintText: 'Cole sua chave do Google AI Studio',
                suffixIcon: IconButton(
                  tooltip: _obscureKey ? 'Mostrar chave' : 'Ocultar chave',
                  icon: Icon(
                    _obscureKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () {
                    setState(() => _obscureKey = !_obscureKey);
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Modelo preferencial',
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value:
                      AiChartSettings.supportedModels.contains(_selectedModel)
                      ? _selectedModel
                      : AiChartSettings.defaultModel,
                  isDense: true,
                  isExpanded: true,
                  items: AiChartSettings.supportedModels
                      .map(
                        (model) => DropdownMenuItem<String>(
                          value: model,
                          child: Text(model),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedModel = value);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                if (widget.initialSettings.isConfigured)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving ? null : _handleClear,
                      child: const Text('Remover chave'),
                    ),
                  ),
                if (widget.initialSettings.isConfigured)
                  const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const Key('save_gemini_settings_button'),
                    onPressed: _isSaving ? null : _handleSave,
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Salvar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleSave() async {
    setState(() => _isSaving = true);
    try {
      await widget.onSave(
        AiChartSettings(
          apiKey: _apiKeyController.text.trim(),
          preferredModel: _selectedModel,
        ),
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _handleClear() async {
    setState(() => _isSaving = true);
    try {
      await widget.onClearKey();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}
