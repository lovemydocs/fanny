import 'package:flutter/widgets.dart';

/// Tiny in-memory localization table.
///
/// Fanny flows can target a control by its translation key instead of the
/// visible string: `{"action": "ui.tap", "params": {"l10n": "action.runAutomations"}}`.
/// [main] wires [lookup] into `UiTextResolver.lookup`, so the same flow runs
/// in every locale the app ships.
abstract final class AppStrings {
  /// Active locale code. The app rebuilds when this changes.
  static final locale = ValueNotifier<String>('en');

  static const supported = <String>['en', 'es'];

  static const _en = <String, String>{
    'app.title': 'Field desk',
    'app.subtitle': 'Field service operations',
    'nav.dashboard': 'Dashboard',
    'nav.board': 'Board',
    'nav.schedule': 'Schedule',
    'nav.inbox': 'Inbox',
    'nav.settings': 'Settings',
    'action.runAutomations': 'Run automations',
    'action.runAutomationsShort': 'Automations',
    'action.breakApp': 'Break the app',
    'action.breakAppShort': 'Break',
    'demo.watchTitle': 'Watch Fanny work',
    'demo.watchSubtitle':
        'Runs the demo flows live on this app — real taps, '
        'drags, and captions, no setup.',
    'demo.watchAction': 'Watch Fanny work',
    'demo.starting': 'Starting demo…',
    'demo.notNow': 'Not now',
    'break.title': 'Break the app',
    'break.subtitle':
        'Pick a real failure mode. Fanny runs it in Follow pace '
        'so you can watch the diagnosis.',
    'break.brokenLayout': 'Broken layout',
    'break.brokenLayoutHint':
        'Overflow the Settings screen and catch it with a layout audit.',
    'break.flakySync': 'Flaky sync',
    'break.flakySyncHint':
        'Fail sync twice, then recover — retry reports the step as flaky.',
    'break.offline': 'Offline',
    'break.offlineHint':
        'Fail job detail on purpose, then clear offline and retry.',
    'break.reset': 'Reset lab switches',
    'break.footer':
        'Same switches as Settings → Automation lab. Reset clears them.',
    'login.fannyLine':
        'Fanny drives this app end to end: taps, drags, dialogs, HTTP and audits.',
    'login.signInHint': 'Or sign in to explore the board yourself.',
    'action.signIn': 'Sign in',
    'action.signOut': 'Sign out',
    'action.markDone': 'Mark done',
    'action.confirm': 'Confirm',
    'action.cancel': 'Cancel',
    'action.refresh': 'Refresh',
    'action.retry': 'Retry',
    'action.complete': 'Complete job',
    'action.addContact': 'Add contact',
    'action.bookVisit': 'Book visit',
    'action.archiveAll': 'Archive all',
    'action.site': 'Site',
    'action.star': 'Star job',
    'field.email': 'Email',
    'field.password': 'Password',
    'field.search': 'Search',
    'field.searchHint': 'Filter open jobs',
    'field.note': 'Note',
    'field.site': 'Site',
    'field.contactName': 'Contact name',
    'field.visitDate': 'Visit date',
    'field.slot': 'Slot',
    'field.reference': 'Reference',
    'dashboard.today': 'Today',
    'dashboard.open': 'Open',
    'dashboard.done': 'Done',
    'dashboard.overdue': 'Overdue',
    'dashboard.recent': 'Recent jobs',
    'dashboard.sync': 'Sync',
    'dashboard.synced': 'All changes synced',
    'dashboard.syncing': 'Syncing…',
    'dashboard.syncFailed': 'Sync failed',
    'dashboard.week': 'This week',
    'dashboard.onTrack': 'On track',
    'dashboard.needsAttention': 'Needs attention',
    'board.open': 'Open',
    'board.done': 'Done',
    'board.empty': 'No open jobs',
    'board.doneEmpty': 'Empty',
    'board.nothingDone': 'Nothing marked done yet',
    'board.confirmTitle': 'Mark done?',
    'job.overview': 'Overview',
    'job.parts': 'Parts',
    'job.history': 'History',
    'job.checklist': 'Checklist',
    'job.photos': 'Photos',
    'job.loading': 'Loading job…',
    'job.completed': 'Job completed',
    'job.offline': 'No connection',
    'schedule.title': 'Schedule a visit',
    'schedule.days': 'Next days',
    'schedule.booked': 'Visit booked',
    'schedule.none': 'No visit booked yet',
    'inbox.title': 'Inbox',
    'inbox.empty': 'Inbox zero',
    'inbox.emptyHint':
        'Nothing waiting. Swipe a row or archive all — inbox_triage does the same with repeat.whileVisible.',
    'inbox.pending': 'pending',
    'site.title': 'Site',
    'site.noContacts': 'No contacts',
    'site.lead': 'Lead',
    'settings.title': 'Settings',
    'settings.language': 'Language',
    'settings.appearance': 'Appearance',
    'settings.darkMode': 'Dark mode',
    'settings.pace': 'Flow pace',
    'settings.lab': 'Automation lab',
    'settings.labIntro':
        'Failure and edge-case switches the demo flows flip on purpose.',
    'settings.labHint':
        'Leave these off unless a flow asks — each one is a scenario, not a preference.',
    'settings.brokenLayout': 'Broken layout',
    'settings.brokenLayoutHint':
        'Forces a RenderFlex overflow so ui.auditScreen can catch it.',
    'settings.flakySync': 'Flaky sync',
    'settings.flakySyncHint':
        'app.flakySync fails twice, then succeeds — retry reports flaky.',
    'settings.offline': 'Simulate offline',
    'settings.offlineHint':
        'Job detail and sync throw until you clear the switch.',
    'settings.hostCatalog': 'Host catalog',
    'settings.hostCatalogHint':
        'Injects host-owned flows (Host badge) beside the bundled catalog.',
    'common.loading': 'Loading…',
    'common.signedInAs': 'Signed in as',
  };

  static const _es = <String, String>{
    'app.title': 'Mesa de campo',
    'app.subtitle': 'Operaciones de servicio en campo',
    'nav.dashboard': 'Panel',
    'nav.board': 'Tablero',
    'nav.schedule': 'Agenda',
    'nav.inbox': 'Bandeja',
    'nav.settings': 'Ajustes',
    'action.runAutomations': 'Ejecutar automatizaciones',
    'action.runAutomationsShort': 'Automatizar',
    'action.breakApp': 'Rompe la app',
    'action.breakAppShort': 'Romper',
    'demo.watchTitle': 'Mira a Fanny trabajar',
    'demo.watchSubtitle':
        'Ejecuta los flujos demo en vivo en esta app — toques, '
        'arrastres y subtítulos reales, sin configuración.',
    'demo.watchAction': 'Mira a Fanny trabajar',
    'demo.starting': 'Iniciando demo…',
    'demo.notNow': 'Ahora no',
    'break.title': 'Rompe la app',
    'break.subtitle':
        'Elige un fallo real. Fanny lo ejecuta en ritmo Follow '
        'para que veas el diagnóstico.',
    'break.brokenLayout': 'Layout roto',
    'break.brokenLayoutHint':
        'Desborda Ajustes y lo captura con una auditoría de layout.',
    'break.flakySync': 'Sync inestable',
    'break.flakySyncHint':
        'Falla el sync dos veces y se recupera — retry lo marca flaky.',
    'break.offline': 'Sin conexión',
    'break.offlineHint':
        'Falla el detalle a propósito, quita offline y reintenta.',
    'break.reset': 'Restaurar laboratorio',
    'break.footer':
        'Los mismos interruptores que Ajustes → Laboratorio. '
        'Restaurar los apaga.',
    'login.fannyLine':
        'Fanny conduce esta app de punta a punta: toques, arrastres, diálogos, HTTP y auditorías.',
    'login.signInHint': 'O entra para explorar el tablero tú mismo.',
    'action.signIn': 'Entrar',
    'action.signOut': 'Salir',
    'action.markDone': 'Marcar hecho',
    'action.confirm': 'Confirmar',
    'action.cancel': 'Cancelar',
    'action.refresh': 'Actualizar',
    'action.retry': 'Reintentar',
    'action.complete': 'Completar trabajo',
    'action.addContact': 'Añadir contacto',
    'action.bookVisit': 'Reservar visita',
    'action.archiveAll': 'Archivar todo',
    'action.site': 'Sitio',
    'action.star': 'Destacar trabajo',
    'field.email': 'Correo',
    'field.password': 'Contraseña',
    'field.search': 'Buscar',
    'field.searchHint': 'Filtrar trabajos abiertos',
    'field.note': 'Nota',
    'field.site': 'Sitio',
    'field.contactName': 'Nombre del contacto',
    'field.visitDate': 'Fecha de visita',
    'field.slot': 'Franja',
    'field.reference': 'Referencia',
    'dashboard.today': 'Hoy',
    'dashboard.open': 'Abiertos',
    'dashboard.done': 'Hechos',
    'dashboard.overdue': 'Vencidos',
    'dashboard.recent': 'Trabajos recientes',
    'dashboard.sync': 'Sincronizar',
    'dashboard.synced': 'Todo sincronizado',
    'dashboard.syncing': 'Sincronizando…',
    'dashboard.syncFailed': 'Fallo al sincronizar',
    'dashboard.week': 'Esta semana',
    'dashboard.onTrack': 'Al día',
    'dashboard.needsAttention': 'Requiere atención',
    'board.open': 'Abiertos',
    'board.done': 'Hechos',
    'board.empty': 'Sin trabajos abiertos',
    'board.doneEmpty': 'Vacío',
    'board.nothingDone': 'Nada marcado como hecho',
    'board.confirmTitle': '¿Marcar como hecho?',
    'job.overview': 'Resumen',
    'job.parts': 'Piezas',
    'job.history': 'Historial',
    'job.checklist': 'Lista de control',
    'job.photos': 'Fotos',
    'job.loading': 'Cargando trabajo…',
    'job.completed': 'Trabajo completado',
    'job.offline': 'Sin conexión',
    'schedule.title': 'Programar una visita',
    'schedule.days': 'Próximos días',
    'schedule.booked': 'Visita reservada',
    'schedule.none': 'Aún no hay visita reservada',
    'inbox.title': 'Bandeja',
    'inbox.empty': 'Bandeja a cero',
    'inbox.emptyHint':
        'Nada pendiente. Desliza una fila o archiva todo — inbox_triage hace lo mismo con repeat.whileVisible.',
    'inbox.pending': 'pendientes',
    'site.title': 'Sitio',
    'site.noContacts': 'Sin contactos',
    'site.lead': 'Responsable',
    'settings.title': 'Ajustes',
    'settings.language': 'Idioma',
    'settings.appearance': 'Apariencia',
    'settings.darkMode': 'Modo oscuro',
    'settings.pace': 'Ritmo de los flujos',
    'settings.lab': 'Laboratorio',
    'settings.labIntro':
        'Interruptores de fallos y casos límite que los flujos del demo activan a propósito.',
    'settings.labHint':
        'Déjalos apagados salvo que un flujo lo pida — cada uno es un escenario, no una preferencia.',
    'settings.brokenLayout': 'Layout roto',
    'settings.brokenLayoutHint':
        'Fuerza un overflow de RenderFlex para que ui.auditScreen lo detecte.',
    'settings.flakySync': 'Sync inestable',
    'settings.flakySyncHint':
        'app.flakySync falla dos veces y luego funciona — retry lo marca flaky.',
    'settings.offline': 'Simular sin conexión',
    'settings.offlineHint':
        'El detalle y el sync fallan hasta que apagues el interruptor.',
    'settings.hostCatalog': 'Catálogo del host',
    'settings.hostCatalogHint':
        'Inyecta flujos del host (badge Host) junto al catálogo embebido.',
    'common.loading': 'Cargando…',
    'common.signedInAs': 'Sesión de',
  };

  static const _tables = <String, Map<String, String>>{'en': _en, 'es': _es};

  /// Translation for [key] in the active locale.
  static String t(String key) => lookup(key);

  /// Host lookup for `UiTextResolver.lookup`. Unknown keys throw so a flow
  /// that mistypes a key fails with a clear message instead of a silent miss.
  static String lookup(String key) {
    final table = _tables[locale.value] ?? _en;
    final value = table[key] ?? _en[key];
    if (value == null) {
      throw ArgumentError('Unknown l10n key "$key"');
    }
    return value;
  }

  /// Reverse of [lookup] for the finder inspector (`UiTextResolver.keyForText`).
  static String? keyForText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    final table = _tables[locale.value] ?? _en;
    for (final entry in table.entries) {
      if (entry.value == trimmed) return entry.key;
    }
    if (!identical(table, _en)) {
      for (final entry in _en.entries) {
        if (entry.value == trimmed) return entry.key;
      }
    }
    return null;
  }

  static String labelFor(String code) => switch (code) {
    'es' => 'Español',
    _ => 'English',
  };
}

/// Shorthand used across the example widgets.
String t(String key) => AppStrings.t(key);
