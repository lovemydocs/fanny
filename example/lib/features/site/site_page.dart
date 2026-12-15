import 'package:flutter/material.dart';

/// Site contacts. Add a contact; long-press a row to mark the site lead.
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
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('contactNameField'),
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Contact name'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addContact(),
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const ValueKey('addContactButton'),
              onPressed: _addContact,
              child: const Text('Add contact'),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _contacts.isEmpty
                  ? Center(
                      child: Text(
                        'No contacts',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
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
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          children: [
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
              Text(
                'Lead',
                key: ValueKey('leadBadge_$slug'),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
