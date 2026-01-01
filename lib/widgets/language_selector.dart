import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

class LanguageSelector extends StatefulWidget {
  final Function(String) onLanguageChanged;
  final String? currentLanguage;
  final bool showAsDialog;
  final bool showFlags;

  const LanguageSelector({
    super.key,
    required this.onLanguageChanged,
    this.currentLanguage,
    this.showAsDialog = false,
    this.showFlags = true,
  });

  @override
  State<LanguageSelector> createState() => _LanguageSelectorState();
}

class _LanguageSelectorState extends State<LanguageSelector> {
  String? _selectedLanguage;

  final List<Map<String, dynamic>> _languages = [
    {'code': 'en', 'name': 'English', 'flag': '🇺🇸', 'nativeName': 'English'},
    {'code': 'fa', 'name': 'Persian', 'flag': '🇮🇷', 'nativeName': 'فارسی'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedLanguage = widget.currentLanguage ?? 'en';
  }

  @override
  void didUpdateWidget(LanguageSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentLanguage != oldWidget.currentLanguage) {
      setState(() {
        _selectedLanguage = widget.currentLanguage ?? 'en';
      });
    }
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(Icons.language, color: Colors.blue),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context).t('choose_language'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _languages.length,
              itemBuilder: (context, index) {
                final language = _languages[index];
                final isSelected = _selectedLanguage == language['code'];

                return Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.blue.shade50
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? Colors.blue.shade300
                          : Colors.grey.shade200,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: ListTile(
                    leading: widget.showFlags
                        ? Text(
                            language['flag'],
                            style: const TextStyle(fontSize: 24),
                          )
                        : const Icon(Icons.language, color: Colors.blue),
                    title: Text(
                      language['name'],
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.normal,
                        color: isSelected
                            ? Colors.blue.shade700
                            : Colors.black87,
                      ),
                    ),
                    subtitle: Text(
                      language['nativeName'],
                      style: TextStyle(
                        color: isSelected
                            ? Colors.blue.shade600
                            : Colors.grey.shade600,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(
                            Icons.check_circle,
                            color: Colors.blue.shade600,
                            size: 20,
                          )
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedLanguage = language['code'];
                      });
                      widget.onLanguageChanged(language['code']);
                      Navigator.of(context).pop();
                    },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                AppLocalizations.of(context).t('cancel'),
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLanguage = _languages.firstWhere(
      (lang) => lang['code'] == _selectedLanguage,
      orElse: () => _languages[0],
    );

    if (widget.showAsDialog) {
      return ElevatedButton.icon(
        onPressed: _showLanguageDialog,
        icon: widget.showFlags
            ? Text(
                currentLanguage['flag'],
                style: const TextStyle(fontSize: 20),
              )
            : const Icon(Icons.language, size: 20),
        label: Text(
          currentLanguage['name'],
          style: const TextStyle(fontSize: 16),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue.shade50,
          foregroundColor: Colors.blue.shade700,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.blue.shade200),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: widget.showFlags
            ? Text(
                currentLanguage['flag'],
                style: const TextStyle(fontSize: 24),
              )
            : const Icon(Icons.language, color: Colors.blue),
        title: Text(
          currentLanguage['name'],
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        subtitle: Text(
          currentLanguage['nativeName'],
          style: TextStyle(color: Colors.grey.shade600),
        ),
        trailing: const Icon(Icons.arrow_drop_down, color: Colors.grey),
        onTap: _showLanguageDialog,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
