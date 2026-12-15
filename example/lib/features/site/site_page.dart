import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../../l10n/app_strings.dart';

/// Site contacts. Add a contact; long-press a row to mark the site lead.
///
/// Keys here (`siteTitle`, `contactNameField`, `addContactButton`,
/// `contactRow_*`, `leadBadge_*`) are what `check_in_guest` drives, including
/// `ui.longPress`, `ui.back` and `ui.waitUntilGone`.
class SitePage extends StatefulWidget {
  const SitePage({super.key});

  @override
  State<SitePage> createState() => _SitePageState();
}

class _SitePageState extends State<SitePage> {
  final _nameController = TextEditingController();
  final _contacts = <_Contact>[];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _addContact() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _contacts.add(_Contact(name: name));
      _nameController.clear();
    });
  }

  void _toggleLead(int index) {
    setState(() {
      final contact = _contacts[index];
      _contacts[index] = contact.copyWith(isLead: !contact.isLead);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('site.title'), key: const ValueKey('siteTitle')),
      ),
      body: Padding(
        padding: AppTokens.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              title: t('action.addContact'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppField(
                    fieldKey: 'contactNameField',
                    label: t('field.contactName'),
                    controller: _nameController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addContact(),
                  ),
                  const SizedBox(height: AppTokens.gapSmall),
                  AppButton(
                    key: const ValueKey('addContactButton'),
                    label: t('action.addContact'),
                    iconName: 'add',
                    expand: true,
                    onPressed: _addContact,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.gap),
            Expanded(
              child: AppCard(
                padding: EdgeInsets.zero,
                child: _contacts.isEmpty
                    ? AppEmptyState(
                        title: t('site.noContacts'),
                        iconName: 'site',
                      )
                    : ListView.separated(
                        itemCount: _contacts.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final contact = _contacts[index];
                          return _ContactRow(
                            contact: contact,
                            onLongPress: () => _toggleLead(index),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Contact {
  const _Contact({required this.name, this.isLead = false});

  final String name;
  final bool isLead;

  _Contact copyWith({String? name, bool? isLead}) {
    return _Contact(name: name ?? this.name, isLead: isLead ?? this.isLead);
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.contact, required this.onLongPress});

  final _Contact contact;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final slug = contact.name.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
    return InkWell(
      key: ValueKey('contactRow_$slug'),
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: theme.colorScheme.primary.withValues(
                alpha: 0.12,
              ),
              child: Text(
                contact.name.isEmpty ? '?' : contact.name[0].toUpperCase(),
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                contact.name,
                key: ValueKey('contactName_$slug'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (contact.isLead)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  t('site.lead'),
                  key: ValueKey('leadBadge_$slug'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
