import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String formatMoney(num amount) => _money.format(amount);
String formatDay(DateTime d) => DateFormat('d MMM yyyy').format(d);
String formatWhen(DateTime d) => DateFormat('d MMM, h:mm a').format(d);

/// "1 box", "2 boxes".
String counted(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

double? positiveNumber(String text) {
  final n = double.tryParse(text.trim());
  return n != null && n.isFinite && n > 0 ? n : null;
}

void showMessage(BuildContext context, String text,
    {bool error = false, SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? AppTheme.dueText : null,
      action: action,
    ));
}

/// From this width on, a form and its list sit side by side.
const _paneWidth = 900.0;

/// The form and the records it makes. Side by side on a computer; on a phone
/// either one below the other, or as two tabs when [tabs] is given.
class FormAndList extends StatefulWidget {
  final Widget form;
  final Widget list;
  final (String, String)? tabs;

  const FormAndList({
    super.key,
    required this.form,
    required this.list,
    this.tabs,
  });

  @override
  State<FormAndList> createState() => FormAndListState();
}

class FormAndListState extends State<FormAndList>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _formKey = GlobalKey();
  final _listKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void showForm() => _tabs.animateTo(0);

  @override
  Widget build(BuildContext context) {
    final form = KeyedSubtree(key: _formKey, child: widget.form);
    final list = KeyedSubtree(key: _listKey, child: widget.list);
    Widget scroll(Widget child, {EdgeInsets? padding}) => SingleChildScrollView(
          padding: padding ?? const EdgeInsets.all(16),
          child: SizedBox(width: double.infinity, child: child),
        );
    return LayoutBuilder(builder: (context, size) {
      if (size.maxWidth >= _paneWidth) {
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1320),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 440,
                  child: scroll(form,
                      padding: const EdgeInsets.fromLTRB(24, 24, 12, 24)),
                ),
                Expanded(
                  child: scroll(list,
                      padding: const EdgeInsets.fromLTRB(12, 24, 24, 24)),
                ),
              ],
            ),
          ),
        );
      }
      final tabs = widget.tabs;
      if (tabs == null) {
        return scroll(Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [form, const SizedBox(height: 20), list],
        ));
      }
      return Column(
        children: [
          ColoredBox(
            color: Colors.white,
            child: TabBar(
              controller: _tabs,
              tabs: [Tab(text: tabs.$1), Tab(text: tabs.$2)],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              // Half-typed entries survive a look at the other tab.
              children: [
                _KeepAlive(child: scroll(form)),
                _KeepAlive(child: scroll(list)),
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark)),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// A titled white card, with its children stretched and evenly spaced.
class FormCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final List<Widget> children;
  const FormCard({
    super.key,
    required this.title,
    this.trailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(title, trailing: trailing),
              ...spaced(children),
            ],
          ),
        ),
      );
}

List<Widget> spaced(List<Widget> children, [double gap = 12]) => [
      for (final (i, c) in children.indexed) ...[
        if (i > 0) SizedBox(height: gap),
        c,
      ],
    ];

/// Two fields next to each other, the most a phone has room for.
class FieldPair extends StatelessWidget {
  final Widget first;
  final Widget second;
  const FieldPair(this.first, this.second, {super.key});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: 10),
          Expanded(child: second),
        ],
      );
}

class EmptyNote extends StatelessWidget {
  final String text;
  const EmptyNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(text, style: const TextStyle(color: AppTheme.textMuted)),
      );
}

/// Digits only, with a decimal point when [decimal]. A phone then shows the
/// right keypad; the plain number keypad on an iPhone has no point.
class NumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool decimal;
  final bool autofocus;
  final String? helper;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;

  const NumberField(
    this.controller,
    this.label, {
    super.key,
    this.decimal = false,
    this.autofocus = false,
    this.helper,
    this.validator,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
              RegExp(decimal ? '[0-9.]' : '[0-9]'))
        ],
        decoration: InputDecoration(labelText: label, helperText: helper),
        validator: validator,
        onChanged: onChanged,
      );
}

typedef PickOption = ({String id, String title, String note});

/// A choice from a list that may be long: opens with a search box.
class PickField extends StatelessWidget {
  final String label;
  final String? value;
  final List<PickOption> options;
  final ValueChanged<String> onPicked;
  final String? errorText;

  const PickField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onPicked,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final picked = options.where((o) => o.id == value).firstOrNull;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () async {
          final id = await showDialog<String>(
            context: context,
            builder: (_) => _PickDialog(label: label, options: options),
          );
          if (id != null) onPicked(id);
        },
        child: InputDecorator(
          isEmpty: picked == null,
          decoration: InputDecoration(
            labelText: label,
            errorText: errorText,
            suffixIcon: const Icon(Icons.search),
          ),
          child: picked == null
              ? null
              : Text(picked.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}

class _PickDialog extends StatefulWidget {
  final String label;
  final List<PickOption> options;
  const _PickDialog({required this.label, required this.options});

  @override
  State<_PickDialog> createState() => _PickDialogState();
}

class _PickDialogState extends State<_PickDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final found = widget.options
        .where((o) => '${o.title} ${o.note}'.toLowerCase().contains(_query))
        .toList();
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Search ${widget.label}',
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onChanged: (v) =>
                          setState(() => _query = v.trim().toLowerCase()),
                      onSubmitted: (_) {
                        if (found.isNotEmpty) {
                          Navigator.pop(context, found.first.id);
                        }
                      },
                    ),
                  ),
                  const CloseButton(),
                ],
              ),
            ),
            Flexible(
              child: found.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyNote('Nothing found.'),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: found.length,
                      itemBuilder: (_, i) => ListTile(
                        title: Text(found[i].title),
                        subtitle:
                            found[i].note.isEmpty ? null : Text(found[i].note),
                        onTap: () => Navigator.pop(context, found[i].id),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// A list of cards with a search box once it is long. Only part of a long
/// list is drawn until the person asks for more.
class SearchList<T> extends StatefulWidget {
  final List<T> items;
  final String Function(T) searchText;
  final Widget Function(T) itemBuilder;
  final String empty;
  final String hint;

  const SearchList({
    super.key,
    required this.items,
    required this.searchText,
    required this.itemBuilder,
    required this.empty,
    this.hint = 'Search',
  });

  @override
  State<SearchList<T>> createState() => _SearchListState<T>();
}

class _SearchListState<T> extends State<SearchList<T>> {
  static const _page = 30;
  final _query = TextEditingController();
  int _shown = _page;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.text.trim().toLowerCase();
    final found = q.isEmpty
        ? widget.items
        : widget.items
            .where((i) => widget.searchText(i).toLowerCase().contains(q))
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.items.length > 7 || q.isNotEmpty) ...[
          TextField(
            controller: _query,
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_query.clear),
                    ),
            ),
            onChanged: (_) => setState(() => _shown = _page),
          ),
          const SizedBox(height: 10),
        ],
        if (found.isEmpty)
          EmptyNote(q.isEmpty ? widget.empty : 'Nothing found.'),
        for (final item in found.take(_shown))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: widget.itemBuilder(item),
          ),
        if (found.length > _shown)
          TextButton(
            onPressed: () => setState(() => _shown += _page),
            child: Text('Show more (${found.length - _shown} left)'),
          ),
      ],
    );
  }
}

/// A small form in a dialog. [onSave] returns what is wrong, or null when it
/// is saved and the dialog can close. Problems show inside the dialog.
Future<bool> showFormDialog(
  BuildContext context, {
  required String title,
  required List<Widget> Function(StateSetter setState) fields,
  required Future<String?> Function() onSave,
  String save = 'Save',
}) async {
  String? problem;
  var busy = false;
  final done = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        insetPadding: const EdgeInsets.all(20),
        title: Text(title),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            // Room for the label of the first field.
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...spaced(fields(setState)),
                if (problem != null) ...[
                  const SizedBox(height: 12),
                  Text(problem!,
                      style: const TextStyle(
                          color: AppTheme.dueText,
                          fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    String? result;
                    try {
                      result = await onSave();
                    } on StateError catch (e) {
                      result = e.message;
                    }
                    if (!ctx.mounted) return;
                    if (result == null) return Navigator.pop(ctx, true);
                    setState(() {
                      problem = result;
                      busy = false;
                    });
                  },
            child: Text(save),
          ),
        ],
      ),
    ),
  );
  return done ?? false;
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  String no = 'Cancel',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;

/// Small coloured label such as "Commission 6%" or "Received".
class Tag extends StatelessWidget {
  final String text;
  final bool alert;
  const Tag(this.text, {super.key, this.alert = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: alert ? AppTheme.coralTint : AppTheme.tealTint,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: alert ? AppTheme.dueText : AppTheme.deepTeal)),
      );
}
