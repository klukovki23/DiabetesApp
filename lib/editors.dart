import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'diary_choices.dart';
import 'health_data.dart';
import 'screens.dart';

Future<String?> showLabKeyDialog(BuildContext context) {
  var key = '';
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Labran tiimiavain'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Avainta käytetään vain tässä haussa.'),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Tiimiavain'),
              onChanged: (value) => setState(() => key = value.trim()),
              onSubmitted: (_) {
                if (key.isNotEmpty) Navigator.pop(context, key);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Peruuta'),
          ),
          FilledButton(
            onPressed: key.isEmpty ? null : () => Navigator.pop(context, key),
            child: const Text('Hae'),
          ),
        ],
      ),
    ),
  );
}

Future<HealthData?> showSettings(BuildContext context, HealthData data) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => _SettingsEditor(data: data)));

Future<Reading?> showReadingEditor(
  BuildContext context,
  DateTime day,
  Reading? reading,
) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => _ReadingEditor(day: day, reading: reading),
  ),
);

Future<DiaryEntry?> showDiaryEditor(
  BuildContext context,
  DateTime day,
  DiarySection section,
  DiaryEntry? entry,
) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => _DiaryEditor(day: day, section: section, entry: entry),
  ),
);

class _FormPage extends StatelessWidget {
  const _FormPage({
    required this.title,
    required this.children,
    required this.onSave,
    this.formKey,
  });
  final String title;
  final List<Widget> children;
  final VoidCallback onSave;
  final GlobalKey<FormState>? formKey;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Form(
              key: formKey,
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 16),
                children: [
                  for (final child in children)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: child,
                    ),
                  FilledButton(
                    onPressed: onSave,
                    child: const Text('Tallenna'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsEditor extends StatefulWidget {
  const _SettingsEditor({required this.data});
  final HealthData data;

  @override
  State<_SettingsEditor> createState() => _SettingsEditorState();
}

class _SettingsEditorState extends State<_SettingsEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.data.name);
  late final _phone = TextEditingController(text: widget.data.phone);
  late final _low = TextEditingController(text: decimal(widget.data.range.low));
  late final _high = TextEditingController(
    text: decimal(widget.data.range.high),
  );
  late bool _dark = widget.data.dark;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _low.dispose();
    _high.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FormPage(
    title: 'Asetukset',
    formKey: _form,
    onSave: () {
      if (!_form.currentState!.validate()) return;
      Navigator.pop(
        context,
        widget.data.copyWith(
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          dark: _dark,
          range: GlucoseRange(
            parseDecimal(_low.text)!,
            parseDecimal(_high.text)!,
          ),
        ),
      );
    },
    children: [
      TextFormField(
        controller: _name,
        decoration: const InputDecoration(labelText: 'Oma nimi'),
        textCapitalization: TextCapitalization.words,
        maxLength: 100,
      ),
      TextFormField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(labelText: 'Läheisen puhelinnumero'),
        maxLength: 40,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Tumma ulkoasu'),
        value: _dark,
        onChanged: (value) => setState(() => _dark = value),
      ),
      Text(
        'Glukoosin tavoitealue',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const Text('Aseta oma tavoitealueesi. Oletusarvo on 3,9–10 mmol/l.'),
      TextFormField(
        controller: _low,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Alaraja',
          suffixText: 'mmol/l',
        ),
        validator: (input) => (parseDecimal(input ?? '') ?? 0) <= 0
            ? 'Syötä nollaa suurempi luku.'
            : null,
      ),
      TextFormField(
        controller: _high,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Yläraja',
          suffixText: 'mmol/l',
        ),
        validator: (input) =>
            (parseDecimal(input ?? '') ?? 0) <= (parseDecimal(_low.text) ?? 0)
            ? 'Syötä alarajaa suurempi luku.'
            : null,
      ),
    ],
  );
}

class _ReadingEditor extends StatefulWidget {
  const _ReadingEditor({required this.day, required this.reading});
  final DateTime day;
  final Reading? reading;

  @override
  State<_ReadingEditor> createState() => _ReadingEditorState();
}

class _ReadingEditorState extends State<_ReadingEditor> {
  final _form = GlobalKey<FormState>();
  late final _value = TextEditingController(
    text: widget.reading == null ? '' : decimal(widget.reading!.value),
  );
  late DateTime _day = widget.day;
  late TimeOfDay _time = TimeOfDay.fromDateTime(
    widget.reading?.time.toLocal() ?? DateTime.now(),
  );
  DateTime? get _original => widget.reading?.time.toLocal();

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  double? get _number => parseDecimal(_value.text);

  void _save() {
    if (!_form.currentState!.validate()) return;
    final chosen = DateTime(
      _day.year,
      _day.month,
      _day.day,
      _time.hour,
      _time.minute,
    );
    final original = _original;
    final time =
        original != null &&
            DateUtils.isSameDay(chosen, original) &&
            original.hour == _time.hour &&
            original.minute == _time.minute
        ? original
        : chosen;
    Navigator.pop(
      context,
      Reading(
        widget.reading?.id ?? newId(),
        time,
        _number!,
        false,
        updated: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _FormPage(
    title: widget.reading == null
        ? 'Lisää glukoosiarvo'
        : 'Muokkaa glukoosiarvoa',
    formKey: _form,
    onSave: _save,
    children: [
      TextFormField(
        controller: _value,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Glukoosiarvo',
          suffixText: 'mmol/l',
          hintText: '6,2',
        ),
        validator: (_) => _number == null || _number! <= 0
            ? 'Syötä nollaa suurempi luku.'
            : null,
      ),
      ListTile(
        leading: const Icon(Icons.calendar_today_outlined),
        title: const Text('Päivämäärä'),
        subtitle: Text(DateFormat('d.M.y').format(_day)),
        onTap: () async {
          final selected = await chooseDay(context, _day);
          if (mounted && selected != null) setState(() => _day = selected);
        },
      ),
      ListTile(
        leading: const Icon(Icons.schedule),
        title: const Text('Kellonaika'),
        subtitle: Text(_time.format(context)),
        onTap: () async {
          final selected = await showTimePicker(
            context: context,
            initialTime: _time,
          );
          if (mounted && selected != null) setState(() => _time = selected);
        },
      ),
    ],
  );
}

class _DiaryEditor extends StatefulWidget {
  const _DiaryEditor({
    required this.day,
    required this.section,
    required this.entry,
  });
  final DateTime day;
  final DiarySection section;
  final DiaryEntry? entry;

  @override
  State<_DiaryEditor> createState() => _DiaryEditorState();
}

class _DiaryEditorState extends State<_DiaryEditor> {
  final _form = GlobalKey<FormState>();
  late final _fields = {
    for (final field in widget.section.fields)
      field: TextEditingController(text: widget.entry?.values[field] ?? ''),
  };
  bool _empty = false;

  Future<void> _choose(String field) async {
    final controller = _fields[field]!;
    final food = field == 'Ateria';
    FocusManager.instance.primaryFocus?.unfocus();
    final choices = await showDiaryChoices(
      context,
      title: food ? 'Valitse ruoat' : 'Valitse aktiviteetit',
      groups: food ? foodChoices : activityChoices,
      existing: controller.text,
    );
    if (!mounted || choices == null) return;
    controller.text = choices;
    if (choices.isNotEmpty && _empty) setState(() => _empty = false);
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final values = <String, String>{
      for (final MapEntry(key: field, value: controller) in _fields.entries)
        if (controller.text.trim().isNotEmpty) field: controller.text.trim(),
    };
    if (values.isEmpty && widget.entry == null) {
      setState(() => _empty = true);
      return;
    }
    Navigator.pop(
      context,
      DiaryEntry(dayKey(widget.day), widget.section, values, DateTime.now()),
    );
  }

  String? _validate(String field, String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) return null;
    if (field == 'Verenpaine') {
      return RegExp(r'^\d+\s*/\s*\d+$').hasMatch(value)
          ? null
          : 'Käytä muotoa 120/80.';
    }
    if (field == 'Pulssi' || field == 'Kesto') {
      return int.tryParse(value) != null && int.parse(value) > 0
          ? null
          : 'Syötä positiivinen kokonaisluku.';
    }
    if (diaryUnits.containsKey(field) && parseDecimal(value) == null) {
      return 'Syötä luku.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => _FormPage(
    title: widget.entry?.values.isNotEmpty == true
        ? 'Muokkaa merkintää'
        : 'Lisää merkintä',
    formKey: _form,
    onSave: _save,
    children: [
      Text(
        '${widget.section.label} · ${DateFormat('d.M.y').format(widget.day)}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      if (_empty)
        Text(
          'Täytä vähintään yksi kenttä.',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      for (final field in widget.section.fields) ...[
        if (field == 'Ateria' || field == 'Liikuntalaji')
          OutlinedButton.icon(
            onPressed: () => _choose(field),
            icon: Icon(
              field == 'Ateria' ? Icons.restaurant : Icons.directions_run,
            ),
            label: Text(
              field == 'Ateria'
                  ? 'Valitse ruoat listasta'
                  : 'Valitse aktiviteetit listasta',
            ),
          ),
        TextFormField(
          controller: _fields[field],
          decoration: InputDecoration(
            labelText: field,
            suffixText: diaryUnits[field],
          ),
          keyboardType: switch (field) {
            'Pulssi' || 'Kesto' => TextInputType.number,
            'Insuliini' || 'Hiilihydraatit' =>
              const TextInputType.numberWithOptions(decimal: true),
            'Verenpaine' => TextInputType.text,
            _ => TextInputType.multiline,
          },
          textCapitalization: TextCapitalization.sentences,
          maxLines: diaryUnits.containsKey(field) ? 1 : 3,
          minLines: 1,
          maxLength: diaryUnits.containsKey(field) ? 20 : 1000,
          validator: (value) => _validate(field, value),
        ),
      ],
    ],
  );
}
