import 'package:material_ui/material_ui.dart';

const foodChoices = {
  'Aamupalat ja välipalat': [
    'Kaurapuuro',
    'Ruisleipä',
    'Täysjyväsämpylä',
    'Kananmuna',
    'Jogurtti',
    'Rahka',
    'Mysli',
    'Marjasmoothie',
    'Voileipä',
  ],
  'Hedelmät, marjat ja kasvikset': [
    'Omena',
    'Banaani',
    'Appelsiini',
    'Päärynä',
    'Viinirypäleet',
    'Mustikat',
    'Mansikat',
    'Porkkana',
    'Vihersalaatti',
  ],
  'Pääruoat ja lisukkeet': [
    'Lohikeitto',
    'Kasviskeitto',
    'Makaronilaatikko',
    'Broilerikastike',
    'Lihapullat',
    'Uunilohi',
    'Tofu',
    'Linssipata',
    'Pizza',
    'Tortilla',
    'Keitetty peruna',
    'Riisi',
    'Pasta',
    'Kvinoa',
  ],
  'Juomat ja herkut': [
    'Kahvi',
    'Tee',
    'Maito',
    'Kaurajuoma',
    'Mehu',
    'Virvoitusjuoma',
    'Jäätelö',
    'Suklaa',
    'Pulla',
    'Keksi',
  ],
};

const activityChoices = {
  'Arkiliikunta ja ulkoilu': [
    'Kävely',
    'Reipas kävely',
    'Koiran ulkoilutus',
    'Sauvakävely',
    'Työmatkapyöräily',
    'Portaiden nousu',
    'Puutarhatyöt',
    'Retkeily',
  ],
  'Kuntoilu': [
    'Juoksu',
    'Pyöräily',
    'Uinti',
    'Kuntosali',
    'Kotitreeni',
    'Ryhmäliikunta',
    'Tanssi',
    'Soutu',
  ],
  'Rauhallinen liikunta': [
    'Jooga',
    'Pilates',
    'Venyttely',
    'Liikkuvuusharjoittelu',
    'Vesijumppa',
  ],
  'Pelit ja muut lajit': [
    'Hiihto',
    'Luistelu',
    'Sulkapallo',
    'Tennis',
    'Padel',
    'Jalkapallo',
    'Koripallo',
    'Lentopallo',
    'Frisbeegolf',
    'Kiipeily',
  ],
};

Future<String?> showDiaryChoices(
  BuildContext context, {
  required String title,
  required Map<String, List<String>> groups,
  required String existing,
}) {
  final options = groups.values.expand((items) => items).toSet();
  final existingLines = existing.split('\n');
  final selected = existingLines
      .map((line) => line.trim())
      .where(options.contains)
      .toSet();
  final customLines = existingLines
      .where((line) => line.trim().isNotEmpty && !options.contains(line.trim()))
      .toList();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _ChoiceList(
      title: title,
      groups: groups,
      selected: selected,
      onApply: () =>
          Navigator.pop(context, [...customLines, ...selected].join('\n')),
    ),
  );
}

class _ChoiceList extends StatefulWidget {
  const _ChoiceList({
    required this.title,
    required this.groups,
    required this.selected,
    required this.onApply,
  });

  final String title;
  final Map<String, List<String>> groups;
  final Set<String> selected;
  final VoidCallback onApply;

  @override
  State<_ChoiceList> createState() => _ChoiceListState();
}

class _ChoiceListState extends State<_ChoiceList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = <String, List<String>>{};
    for (final entry in widget.groups.entries) {
      final matches = entry.value
          .where((item) => item.toLowerCase().contains(_query))
          .toList();
      if (matches.isNotEmpty) shown[entry.key] = matches;
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .87,
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 10),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Hae vaihtoehtoja',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      textInputAction: TextInputAction.search,
                      onChanged: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? const Center(
                        child: Text('Hakusanalla ei löytynyt vaihtoehtoja.'),
                      )
                    : ListView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                        children: [
                          for (final group in shown.entries) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 3),
                              child: Text(
                                group.key,
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            for (final item in group.value)
                              CheckboxListTile(
                                dense: true,
                                title: Text(item),
                                value: widget.selected.contains(item),
                                onChanged: (checked) => setState(() {
                                  if (checked == true) {
                                    widget.selected.add(item);
                                  } else {
                                    widget.selected.remove(item);
                                  }
                                }),
                              ),
                          ],
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: FilledButton.icon(
                  onPressed: widget.onApply,
                  icon: const Icon(Icons.check),
                  label: Text(
                    widget.selected.isEmpty
                        ? 'Käytä valintoja'
                        : 'Käytä valintoja (${widget.selected.length})',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
