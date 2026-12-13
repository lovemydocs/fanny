import 'package:flutter/material.dart';

/// Site contact sheet (formerly Door). Add a contact, long-press for lead.
class DoorPage extends StatefulWidget {
  const DoorPage({super.key});

  @override
  State<DoorPage> createState() => _DoorPageState();
}

class _DoorPageState extends State<DoorPage> {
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
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Site', key: ValueKey('siteTitle'))),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add a contact. Long-press a row to mark the site lead.',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('contactNameField'),
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Contact name'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addContact(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('addContactButton'),
              onPressed: _addContact,
              child: const Text('Add contact'),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: _contacts.isEmpty
                  ? Center(
                      child: Text(
                        'No contacts yet',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _contacts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final contact = _contacts[index];
                        return _ContactRow(
                          contact: contact,
                          onLongPress: () => _toggleLead(index),
                        );
                      },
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
    final muted = theme.colorScheme.onSurfaceVariant;
    final accent = theme.colorScheme.primary;
    final slug = contact.name.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: ValueKey('contactRow_$slug'),
        borderRadius: BorderRadius.circular(8),
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                contact.isLead
                    ? Icons.badge_outlined
                    : Icons.person_outline_rounded,
                color: contact.isLead ? accent : muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  contact.name,
                  key: ValueKey('contactName_$slug'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (contact.isLead)
                Text(
                  'Lead',
                  key: ValueKey('leadBadge_$slug'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else
                Text(
                  'Hold for lead',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
