import 'package:flutter/material.dart';

const _ink = Color(0xFF0E1116);
const _card = Color(0xFF242B3D);
const _muted = Color(0xFF9AA3B5);
const _cream = Color(0xFFF4F1EA);
const _amber = Color(0xFFE8A838);

class DoorPage extends StatefulWidget {
  const DoorPage({super.key});

  @override
  State<DoorPage> createState() => _DoorPageState();
}

class _DoorPageState extends State<DoorPage> {
  final _nameController = TextEditingController();
  final _guests = <_Guest>[];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _addGuest() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _guests.add(_Guest(name: name));
      _nameController.clear();
    });
  }

  void _toggleVip(int index) {
    setState(() {
      final guest = _guests[index];
      _guests[index] = guest.copyWith(isVip: !guest.isVip);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ink,
      appBar: AppBar(
        title: const Text(
          'Door',
          key: ValueKey('doorTitle'),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Check guests in. Long-press a row to mark VIP.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: _muted),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('guestNameField'),
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Guest name'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addGuest(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('addGuestButton'),
              onPressed: _addGuest,
              child: const Text('Add guest'),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: _guests.isEmpty
                  ? Center(
                      child: Text(
                        'No guests yet',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: _muted),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _guests.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final guest = _guests[index];
                        return _GuestRow(
                          guest: guest,
                          onLongPress: () => _toggleVip(index),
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

class _Guest {
  const _Guest({required this.name, this.isVip = false});

  final String name;
  final bool isVip;

  _Guest copyWith({String? name, bool? isVip}) {
    return _Guest(
      name: name ?? this.name,
      isVip: isVip ?? this.isVip,
    );
  }
}

class _GuestRow extends StatelessWidget {
  const _GuestRow({
    required this.guest,
    required this.onLongPress,
  });

  final _Guest guest;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final slug = guest.name.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
    return Material(
      color: _card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('guestRow_$slug'),
        borderRadius: BorderRadius.circular(14),
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                guest.isVip ? Icons.star_rounded : Icons.person_outline_rounded,
                color: guest.isVip ? _amber : _muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  guest.name,
                  key: ValueKey('guestName_$slug'),
                  style: const TextStyle(
                    color: _cream,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (guest.isVip)
                Container(
                  key: ValueKey('vipBadge_$slug'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _amber.withValues(alpha: 0.45)),
                  ),
                  child: const Text(
                    'VIP',
                    style: TextStyle(
                      color: _amber,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                )
              else
                Text(
                  'Hold for VIP',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: _muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
